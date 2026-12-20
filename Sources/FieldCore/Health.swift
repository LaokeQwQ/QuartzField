import Foundation
import Darwin

public enum GraphicsFailure:String,Sendable {
    case address, lost
    public var description:String { tr(self == .address ? .fault : .lost) }
    public static func detect(_ text:String) -> Self? {
        let latest = text.components(separatedBy:"msync: bootstrapped").last ?? ""
        for line in latest.lowercased().split(whereSeparator:\.isNewline).reversed() {
            if line.contains("lost vkdevice") || line.contains("vk_error_device_lost") {
                return line.contains("pagefault") || line.contains("gpu address fault") ? .address : .lost
            }
        }
        return nil
    }
}

public enum ServiceState:String,Sendable {
    case stopped,active,pending,unknown
    public static func parse(_ text:String) -> Self {
        for line in text.split(whereSeparator:\.isNewline) {
            let pair = line.split(separator:":",maxSplits:1)
            guard pair.count==2, pair[0].trimmingCharacters(in:.whitespaces).uppercased()=="STATE",
                  let token=pair[1].split(whereSeparator:\.isWhitespace).first else {continue}
            switch token {
            case "1": return .stopped
            case "4": return .active
            case "2","3","5","6","7": return .pending
            default: break
            }
        }
        return .unknown
    }
    public var title:String {
        switch self {
        case .active: return tr(.serviceActive)
        case .stopped: return tr(.serviceStopped)
        case .pending: return tr(.servicePending)
        case .unknown: return tr(.unverified)
        }
    }
}

extension Field {
    public func failure(since start:Date? = nil) -> GraphicsFailure? {
        guard let modified=try? log.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate,
              modified >= (start ?? .distantPast),let handle=try? FileHandle(forReadingFrom:log) else {return nil}
        defer {try? handle.close()}
        guard let end=try? handle.seekToEnd() else {return nil}
        try? handle.seek(toOffset:end > 131072 ? end-131072 : 0)
        let content=String(decoding:(try? handle.readToEnd()) ?? Data(),as:UTF8.self)
        if start != nil {return GraphicsFailure.detect(content)}
        for line in content.split(whereSeparator:\.isNewline).reversed() where line.contains("Lost VkDevice") || line.contains("VK_ERROR_DEVICE_LOST") {
            return GraphicsFailure.detect(String(line))
        }
        return nil
    }
    public func resetCache() throws {
        guard try processes().isEmpty else {throw Problem(tr(.quit))}
        let fm=FileManager.default
        guard cache.resolvingSymlinksInPath().path==cache.path,
              (try? cache.resourceValues(forKeys:[.isRegularFileKey]).isRegularFile)==true else {
            throw Problem(tr(.noCache))
        }
        let backups=root.appendingPathComponent("Recovery/"+channel.rawValue)
        try fm.createDirectory(at:backups,withIntermediateDirectories:true)
        try fm.moveItem(at:cache,to:backups.appendingPathComponent(UUID().uuidString+"-pso.bak"))
    }
    // Read-only service query. Never starts or controls the protection service.
    public func serviceState(for pid:Int32,policy:Policy) throws -> ServiceState {
        guard try processes()[pid]=="endfield.exe" else { throw Problem(tr(.noSession)) }
        try policy.checkRuntime(runtime)
        let proc=Process(),pipe=Pipe()
        proc.executableURL=runtime.appendingPathComponent("bin/wine")
        proc.arguments=[#"C:\windows\system32\sc.exe"#,"query","AntiCheatExpert Protection"]
        var env=environment()
        env["WINEDEBUG"]="-all"
        proc.environment=env
        proc.currentDirectoryURL=prefix
        proc.standardInput=FileHandle.nullDevice
        proc.standardOutput=pipe
        proc.standardError=FileHandle.nullDevice
        try proc.run()
        let limit=Date().addingTimeInterval(5)
        while proc.isRunning && Date()<limit { Thread.sleep(forTimeInterval:0.08) }
        guard !proc.isRunning else { proc.terminate(); return .unknown }
        guard proc.terminationStatus==0,try processes()[pid]=="endfield.exe" else {return .unknown}
        let bytes=pipe.fileHandleForReading.availableData
        return ServiceState.parse(String(decoding:bytes,as:UTF8.self))
    }
    public func observedModule(for pid:Int32) -> Bool {
        guard (try? processes()[pid])=="endfield.exe",let game else { return false }
        let module=game.deletingLastPathComponent().appendingPathComponent("AntiCheatExpert/ACE-Base64.dll")
        let p=Process()
        p.executableURL=URL(fileURLWithPath:"/usr/sbin/lsof")
        p.arguments=["-nP","-a","-p",String(pid),module.path]
        p.standardOutput=FileHandle.nullDevice
        p.standardError=FileHandle.nullDevice
        do {try p.run(); p.waitUntilExit(); return p.terminationStatus==0} catch {return false}
    }
}
