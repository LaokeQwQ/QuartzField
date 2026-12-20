import Foundation
import CryptoKit
import Darwin

public enum GameDisplay: String, CaseIterable, Sendable {
    case borderless, space
    public var title: String { tr(self == .space ? .notchSafe : .borderless) }
}

/// Only moves the generated client cache. The game installation and the Metal system cache
/// are outside this component. Backups from another build never get selected.
extension Field {
    var recovery: URL { root.appendingPathComponent("Recovery/"+channel.rawValue) }
    private var cacheMarker: URL { prefix.appendingPathComponent("QuartzField-cache-key") }

    private static var osVersion: String {
        // A stable OS build string, independent of the launcher's UI locale.
        var size = 0
        if sysctlbyname("kern.osversion", nil, &size, nil, 0) == 0, size > 0, size < 256 {
            var chars = [CChar](repeating: 0, count: size)
            if sysctlbyname("kern.osversion", &chars, &size, nil, 0) == 0 {
                return String(cString: chars)
            }
        }
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
    }

    private func generation() throws -> String {
        let engine = runtime.appendingPathComponent("lib/libMoltenVK.dylib")
        let driver = ready ? try Self.hash(engine) : Self.runtimeID
        let gameList = gameFolder?.appendingPathComponent("game_files")
        let build: String
        if let gameList, FileManager.default.fileExists(atPath:gameList.path) {
            build = try Self.hash(gameList)
        } else { build = "unknown" }
        let stamp = [driver,build,Self.osVersion].joined(separator:"|")
        return SHA256.hash(data:Data(stamp.utf8)).prefix(12).map { String(format:"%02x",$0) }.joined()
    }

    private func name(_ generation:String) -> String {
        let stamp = UInt64(Date().timeIntervalSince1970 * 1000)
        return "\(generation)-\(stamp)-\(UUID().uuidString)-pso.bak"
    }

    private func previous(_ generation:String) -> URL? {
        guard recovery.resolvingSymlinksInPath().path == recovery.path else { return nil }
        let files = (try? FileManager.default.contentsOfDirectory(atPath:recovery.path)) ?? []
        for item in files.sorted(by:>) where item.hasPrefix(generation+"-") && item.hasSuffix("-pso.bak") {
            let url=recovery.appendingPathComponent(item)
            var info=stat()
            if lstat(url.path,&info)==0 && (info.st_mode & S_IFMT)==S_IFREG {return url}
        }
        return nil
    }

    public var hasCacheBackup:Bool {
        guard let files=try? FileManager.default.contentsOfDirectory(atPath:recovery.path) else {return false}
        return files.contains { $0.count > 60 && $0.hasSuffix("-pso.bak") }
    }

    private func archive(_ generation:String) throws {
        let fm=FileManager.default
        guard cache.resolvingSymlinksInPath().path==cache.path,
              recovery.resolvingSymlinksInPath().path==recovery.path,
              (try? cache.resourceValues(forKeys:[.isRegularFileKey]).isRegularFile)==true else {
            throw Problem(tr(.noCache))
        }
        try fm.createDirectory(at:recovery,withIntermediateDirectories:true)
        try fm.moveItem(at:cache,to:recovery.appendingPathComponent(name(generation)))
    }

    public func resetCache() throws {
        guard try processes().isEmpty else {throw Problem(tr(.quit))}
        try archive(generation())
        try? FileManager.default.removeItem(at:cacheMarker)
    }

    public func restoreCache() throws {
        guard try processes().isEmpty else {throw Problem(tr(.quit))}
        let key = try generation()
        guard let saved=previous(key),cache.resolvingSymlinksInPath().path==cache.path else {
            throw Problem(tr(.cacheIncompatible))
        }
        let fm=FileManager.default
        try fm.createDirectory(at:local,withIntermediateDirectories:true)
        if fm.fileExists(atPath:cache.path) {
            guard (try? cache.resourceValues(forKeys:[.isRegularFileKey]).isRegularFile)==true,
                  renamex_np(saved.path,cache.path,UInt32(RENAME_SWAP))==0 else {throw Problem(tr(.ioError))}
        } else {
            try fm.moveItem(at:saved,to:cache)
        }
        try? fm.removeItem(at:cacheMarker)
    }

    public func prepareCache(for profile:VulkanProfile) throws {
        guard game != nil,try processes().isEmpty else {return}
        let build=try generation()
        let mode = profile == .conservative ? "precise" : "default"
        let key=build+"-"+mode
        let previousKey = try? String(contentsOf:cacheMarker,encoding:.utf8)
        if previousKey == key {return}
        if let previousKey,
           previousKey.range(of:"^[0-9a-f]{24}-(precise|default)$",options:.regularExpression) != nil,
           FileManager.default.fileExists(atPath:cache.path) {
            try archive(String(previousKey.prefix(24)))
        }
        try key.write(to:cacheMarker,atomically:true,encoding:.utf8)
    }
}
