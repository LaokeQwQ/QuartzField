import Foundation

extension Field {
    public func launcherBelongsToChannel(pid:Int32,policy:Policy) throws -> Bool {
        guard let base=launcher?.deletingLastPathComponent(),try processes()[pid]=="games.exe" else {return false}
        let version=try policy.record(channel).version
        return try matchesExecutable(pid:pid,file:base.appendingPathComponent(version+"/Games.exe"))
    }
    func matchesExecutable(pid:Int32,file:URL) throws -> Bool {
        let expected=windowsPath(file)
        let p=Process(),pipe=Pipe()
        p.executableURL=URL(fileURLWithPath:"/bin/ps")
        p.arguments=["-p",String(pid),"-o","comm="]
        p.standardOutput=pipe;p.standardError=FileHandle.nullDevice
        try p.run()
        let data=pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return p.terminationStatus==0 && String(decoding:data,as:UTF8.self)
            .trimmingCharacters(in:.whitespacesAndNewlines).caseInsensitiveCompare(expected) == .orderedSame
    }

    // Look only in the chosen channel's Wine drive. Cross-channel and system trees are excluded.
    public var gameFolder:URL? {
        guard let base=launcher?.deletingLastPathComponent() else { return nil }
        let children = (try? FileManager.default.contentsOfDirectory(at:base.appendingPathComponent("games"),
            includingPropertiesForKeys:nil,options:.skipsHiddenFiles)) ?? []
        return (children.sorted { $0.path < $1.path }+[base]).first { url in
            let fm=FileManager.default
            return fm.fileExists(atPath:url.path+"/Endfield.exe") ||
                (fm.fileExists(atPath:url.path+"/Endfield_Data") && fm.fileExists(atPath:url.path+"/game_files"))
        }
    }

    public func discover(using policy:Policy) throws -> URL? {
        if let known=launcher, (try? checkLauncher(policy)) != nil { return known }
        let pin=try policy.record(channel)
        let fm=FileManager.default
        var folders=[(drive,0)], scanned=0
        let skip:Set<String>=["windows","users","programdata","games","common files","system volume information","$recycle.bin"]
        let keys:[URLResourceKey]=[.isDirectoryKey,.isSymbolicLinkKey]
        var matches=[URL]()
        while !folders.isEmpty && scanned<500 {
            let (folder,depth)=folders.removeFirst()
            try Task.checkCancellation()
            scanned += 1
            let entry=folder.appendingPathComponent("Launcher.exe")
            let child=folder.appendingPathComponent(pin.version+"/Games.exe")
            if depth>0, fm.fileExists(atPath:entry.path), fm.fileExists(atPath:child.path),
               entry.resolvingSymlinksInPath().path==entry.path, child.resolvingSymlinksInPath().path==child.path,
               (try? Self.hash(entry)) == pin.launcher, (try? Self.hash(child)) == pin.games {
                matches.append(entry)
                continue
            }
            guard depth<4,let files=try? fm.contentsOfDirectory(at:folder,includingPropertiesForKeys:keys,options:.skipsHiddenFiles) else {continue}
            for file in files.sorted(by:{$0.path<$1.path}) where !skip.contains(file.lastPathComponent.lowercased()) {
                let attributes=try? file.resourceValues(forKeys:Set(keys))
                if attributes?.isDirectory==true && attributes?.isSymbolicLink==false && folders.count<500 {
                    folders.append((file,depth+1))
                }
            }
        }
        guard matches.count<2 else { throw Problem(tr(.multiple)) }
        guard let only=matches.first else { return nil }
        try select(only)
        return only
    }
}

public enum LaunchGuard {
    public static func sessionActive(_ session:[String:Any]) -> Bool {
        let console = session["kCGSSessionOnConsoleKey"] ?? session["kCGSessionOnConsoleKey"]
        return (console as? Bool)==true && (session["CGSSessionScreenIsLocked"] as? Bool) != true
    }

    public static func isStart(_ label:String,confidence:Float) -> Bool {
        guard confidence>=0.75 else {return false}
        let value=label.filter { !$0.isWhitespace }.lowercased()
        return ["开始游戏","startgame"].contains(value)
    }
}
