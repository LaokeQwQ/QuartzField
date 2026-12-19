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

    public func checkLauncher() throws {
        guard let exe = launcher else { throw Problem("没有关联启动器。") }
        let base = exe.deletingLastPathComponent()
        let hashes = channel == .official ?
            ["98b4b102edfa9552877df5320dff8072cd2ccb660cfd623366915ab7f2d49f4f","4af324e475d09b4dc5f26bea9efec03726f2041547f7f2de23e9408ebe305e82"] :
            ["87145c09a82740cee7db183b0d256ecb1c229024de8d950ec50451e08215b5c3","be6071d4cdcd853bcf90da5144f1a49f7fc383859b3e534adb66628d7c15c5b0"]
        let versions = try FileManager.default.contentsOfDirectory(atPath:base.path).filter {
            Transfer.version($0) && FileManager.default.fileExists(atPath:base.path+"/\($0)/Games.exe")
        }
        guard let v = versions.max(by: { $0.compare($1,options:.numeric) == .orderedAscending }) else { throw Problem("未找到 Games.exe，请使用渠道安装器修复。") }
        guard v == "1.7.4" else { throw Problem("当前版本 \(v) 未收录 SHA-256，请通过官方启动器继续，或更新 QuartzField。") }
        guard try Self.hash(exe) == hashes[0], try Self.hash(base.appendingPathComponent(v+"/Games.exe")) == hashes[1] else {
            throw Problem("启动器与本渠道官方包不一致，请用官方安装器修复。")
        }
    }

    public func verifyGame(with net: Transfer) throws -> String {
        guard let game else { return "尚未安装游戏，请在渠道启动器中安装。" }
        let folder = game.deletingLastPathComponent()
        let version = localVersion ?? "0.0.0"
        let info = try net.gameInfo(channel, local:version)
        guard version == "0.0.0" || info.version == version else { return "检测到 \(info.version) 更新，请在资源页获取分卷或使用官方更新。" }
        guard let digest = info.pkg?.game_files_md5, digest.count == 32 else { throw Problem("官方未提供列表校验值。") }
        let bytes = try Data(contentsOf:folder.appendingPathComponent("game_files"))
        let actual = Insecure.MD5.hash(data:bytes).map{String(format:"%02x",$0)}.joined()
        guard digest.lowercased() == actual else { throw Problem("game_files 校验不符，请在官方启动器中检查完整性。") }
        for name in ["Endfield.exe","UnityPlayer.dll","GameAssembly.dll","EndfieldBase.dll"] {
            let url = folder.appendingPathComponent(name)
            let handle = try FileHandle(forReadingFrom:url)
            defer { try? handle.close() }
            guard try handle.read(upToCount:2) == Data([77,90]) else { throw Problem("\(name) 文件头异常。") }
        }
        return "\(info.version) · 官方文件列表摘要和 4 个程序文件头已通过"
    }
}
extension Transfer {
    struct LauncherInfo: Decodable { let version:String, zip_package_url:URL, package_size:String, md5:String }
    public func installLauncher(_ f: Field, upgrade: Bool = false) throws {
        let official = f.channel == .official
        let q = official ? "appcode=abYeZZ16BPluCFyT&channel=1" : "appcode=RhAij5MdwvTWpQ8N&channel=2&sub_channel=2&target_app=EndField"
        let meta: LauncherInfo = try json(URL(string:"https://launcher.hypergryph.com/api/launcher/get_latest?"+q)!)
        guard meta.version == "1.7.4", meta.zip_package_url.host == "launcher-sign.hycdn.cn",
              let size = Int64(meta.package_size), size > 0, size < 400_000_000 else {
            throw Problem("官方启动器已换版，请使用官网下载，等待新版摘要。")
        }
        let pinned = official ? "f4d830f129097e5b546b75cce730608e236b9a4ec896a44aa6e3352e5159f99e" :
            "e5610c22983faf11feafaf537220aa0c84f694da43de340e0ccaa16485317aa3"
        let fm = FileManager.default
        let base = f.standardFolder
        let stage = base.deletingLastPathComponent().appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at:stage,withIntermediateDirectories:true)
        defer { try? fm.removeItem(at:stage) }
        let archive = stage.appendingPathComponent("launcher.zip")
        try fetch(meta.zip_package_url,to:archive,limit:size)
        guard try Field.hash(archive) == pinned else { throw Problem("官方启动器压缩包摘要不一致。") }
        let tree = stage.appendingPathComponent("launcher")
        let files = tree.appendingPathComponent(meta.version)
        try fm.createDirectory(at:files,withIntermediateDirectories:true)
        try f.command(URL(fileURLWithPath:"/usr/bin/ditto"),["-x","-k",archive.path,files.path],env:["PATH":"/usr/bin:/bin"])
        for n in ["Launcher.exe","Uninstall.exe"] where fm.fileExists(atPath:files.path+"/"+n) {
            try fm.copyItem(at:files.appendingPathComponent(n),to:tree.appendingPathComponent(n))
        }
        guard try f.processes().isEmpty else { throw Problem("请先退出此渠道。") }
        if !fm.fileExists(atPath:base.path) {
            try fm.moveItem(at:tree,to:base)
            try f.checkLauncher()
            return
        }
        guard upgrade, let current = f.launcher, current.deletingLastPathComponent().standardizedFileURL.path == base.path,
              current.resolvingSymlinksInPath().path == current.path else {
            throw Problem("已有安装目录或关联了外部启动器，未覆盖。请使用官方更新。")
        }
        let destination = base.appendingPathComponent(meta.version)
        if fm.fileExists(atPath:destination.path) {
            try f.checkLauncher()
            return
        }
        let existing = try fm.contentsOfDirectory(atPath:base.path).filter(Transfer.version)
        guard !existing.isEmpty, existing.allSatisfy({ $0.compare(meta.version,options:.numeric) == .orderedAscending }) else {
            throw Problem("当前版本不适合增量升级，已保留原目录。")
        }
        let backup = base.appendingPathComponent("Launcher-\(UUID().uuidString).bak")
        try fm.copyItem(at:current,to:backup)
        try fm.moveItem(at:files,to:destination)
        do {
            guard rename(tree.appendingPathComponent("Launcher.exe").path,current.path) == 0 else { throw Problem("无法更新入口。") }
            try f.checkLauncher()
        } catch {
            if rename(backup.path,current.path) == 0 { try? fm.moveItem(at:destination,to:files) }
            throw error
        }
    }
}
