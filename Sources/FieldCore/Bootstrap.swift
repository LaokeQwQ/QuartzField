import Foundation
import CryptoKit

extension Field {
    public var localVersion: String? {
        guard game != nil else { return nil }
        let folder = local.deletingLastPathComponent()
        let files = ((try? FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil)) ?? [])
            .map { $0.appendingPathComponent("logs/games.log") }
            .filter { FileManager.default.fileExists(atPath:$0.path) }
            .sorted { (try? $0.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate) ?? .distantPast >
                      (try? $1.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate) ?? .distantPast }
        for url in files {
            guard let h = try? FileHandle(forReadingFrom:url) else { continue }
            defer { try? h.close() }
            if let end = try? h.seekToEnd(), end > 2097152 { try? h.seek(toOffset:end-2097152) }
            else { try? h.seek(toOffset:0) }
            let raw = String(decoding:(try? h.read(upToCount:2097152)) ?? Data(),as:UTF8.self)
            let number = channel == .official ? "1" : "2"
            for row in raw.split(whereSeparator:\.isNewline).reversed() where row.contains("strChannel:"+number+",") && row.contains("6LL0KJuqHBVz33WK") {
                if let r = row.range(of:"strGameVersion:") {
                    let v = String(row[r.upperBound...].prefix(while: { $0.isNumber || $0 == "." }))
                    if Transfer.version(v), v != "0.0.0" { return v }
                }
            }
        }
        return nil
    }

    public func checkLauncher(_ rules:Policy? = nil) throws {
        guard let exe = launcher else { throw Problem(tr(.noLauncher)) }
        let base = exe.deletingLastPathComponent()
        let pin = try (rules ?? Policy.bundled()).record(channel)
        let versions = try FileManager.default.contentsOfDirectory(atPath:base.path).filter {
            Transfer.version($0) && FileManager.default.fileExists(atPath:base.path+"/\($0)/Games.exe")
        }
        guard let v = versions.max(by: { $0.compare($1,options:.numeric) == .orderedAscending }) else { throw Problem(tr(.noGames)) }
        guard v == pin.version else { throw Problem(tr(.unknownBuild, v)) }
        guard try Self.hash(exe) == pin.launcher, try Self.hash(base.appendingPathComponent(v+"/Games.exe")) == pin.games else {
            throw Problem(tr(.mismatch))
        }
    }

    public func verifyGame(with net: Transfer, rules: Policy? = nil) throws -> String {
        try gamePreflight(with:net,rules:rules).message
    }
    public func gamePreflight(with net:Transfer,rules:Policy?) throws -> (canPlay:Bool,message:String) {
        guard let game else { return (false,tr(.noGame)) }
        let folder = game.deletingLastPathComponent()
        let version = localVersion ?? "0.0.0"
        let info = try net.gameInfo(channel, local:version)
        guard version == "0.0.0" || info.version == version else { return (false,tr(.updateFound, info.version)) }
        guard let digest = info.pkg?.game_files_md5, digest.count == 32 else { throw Problem(tr(.noDigest)) }
        let bytes = try Data(contentsOf:folder.appendingPathComponent("game_files"))
        let actual = Insecure.MD5.hash(data:bytes).map{String(format:"%02x",$0)}.joined()
        guard digest.lowercased() == actual else { throw Problem(tr(.badList)) }
        for name in ["Endfield.exe","UnityPlayer.dll","GameAssembly.dll","EndfieldBase.dll"] {
            let url = folder.appendingPathComponent(name)
            let handle = try FileHandle(forReadingFrom:url)
            defer { try? handle.close() }
            guard try handle.read(upToCount:2) == Data([77,90]) else { throw Problem(tr(.badHeader, name)) }
        }
        if let pin = rules?.gameBuilds?[channel.rawValue]?[info.version], pin.listMD5 == actual {
            guard try Self.hash(game) == pin.executableSHA256 else { throw Problem(tr(.badHeader,"Endfield.exe")) }
            return (true,tr(.verified, info.version) + " · Endfield.exe SHA-256 ✓")
        }
        return (true,tr(.verified, info.version))
    }
}
extension Transfer {
    struct LauncherInfo: Decodable { let version:String, zip_package_url:URL, package_size:String, md5:String }
    public func installLauncher(_ f: Field, upgrade: Bool = false, rules:Policy? = nil) throws {
        let official = f.channel == .official
        let q = official ? "appcode=abYeZZ16BPluCFyT&channel=1" : "appcode=RhAij5MdwvTWpQ8N&channel=2&sub_channel=2&target_app=EndField"
        let meta: LauncherInfo = try json(URL(string:"https://launcher.hypergryph.com/api/launcher/get_latest?"+q)!)
        let pin = try (rules ?? Policy.bundled()).record(f.channel)
        guard meta.version == pin.version, meta.zip_package_url.host == "launcher-sign.hycdn.cn",
              let size = Int64(meta.package_size), size > 0, size < 400_000_000 else {
            throw Problem(tr(.newLauncher))
        }
        let pinned = pin.archive
        let fm = FileManager.default
        let base = f.standardFolder
        let stage = base.deletingLastPathComponent().appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at:stage,withIntermediateDirectories:true)
        defer { try? fm.removeItem(at:stage) }
        let archive = stage.appendingPathComponent("launcher.zip")
        try fetch(meta.zip_package_url,to:archive,limit:size)
        guard try Field.hash(archive) == pinned else { throw Problem(tr(.archiveMismatch)) }
        let tree = stage.appendingPathComponent("launcher")
        let files = tree.appendingPathComponent(meta.version)
        try fm.createDirectory(at:files,withIntermediateDirectories:true)
        try f.command(URL(fileURLWithPath:"/usr/bin/ditto"),["-x","-k",archive.path,files.path],env:["PATH":"/usr/bin:/bin"])
        for n in ["Launcher.exe","Uninstall.exe"] where fm.fileExists(atPath:files.path+"/"+n) {
            try fm.copyItem(at:files.appendingPathComponent(n),to:tree.appendingPathComponent(n))
        }
        guard try f.processes().isEmpty else { throw Problem(tr(.quit)) }
        if !fm.fileExists(atPath:base.path) {
            try fm.moveItem(at:tree,to:base)
            try f.checkLauncher(rules)
            return
        }
        guard upgrade, let current = f.launcher, current.deletingLastPathComponent().standardizedFileURL.path == base.path,
              current.resolvingSymlinksInPath().path == current.path else {
            throw Problem(tr(.existing))
        }
        let destination = base.appendingPathComponent(meta.version)
        if fm.fileExists(atPath:destination.path) {
            try f.checkLauncher(rules)
            return
        }
        let existing = try fm.contentsOfDirectory(atPath:base.path).filter(Transfer.version)
        guard !existing.isEmpty, existing.allSatisfy({ $0.compare(meta.version,options:.numeric) == .orderedAscending }) else {
            throw Problem(tr(.noUpgrade))
        }
        let backup = base.appendingPathComponent("Launcher-\(UUID().uuidString).bak")
        try fm.copyItem(at:current,to:backup)
        try fm.moveItem(at:files,to:destination)
        do {
            guard rename(tree.appendingPathComponent("Launcher.exe").path,current.path) == 0 else { throw Problem(tr(.entryFailed)) }
            try f.checkLauncher(rules)
        } catch {
            if rename(backup.path,current.path) == 0 { try? fm.moveItem(at:destination,to:files) }
            throw error
        }
    }
}
