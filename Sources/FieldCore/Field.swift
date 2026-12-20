import Foundation
import CryptoKit

public enum Channel: String, CaseIterable, Identifiable, Sendable {
    case official, bilibili
    public var id: String { rawValue }
    public var title: String { self == .official ? tr(.official) : tr(.bilibili) }
    public var folder: String { self == .official ? "Hypergryph Launcher" : "Arknights Endfield bilibili" }
    public var download: URL {
        URL(string: self == .official ? "https://endfield.hypergryph.com/" : "https://www.biligame.com/detail/?id=108422")!
    }
}

public struct Problem: LocalizedError {
    public let errorDescription: String?
    public init(_ message: String) { errorDescription = message }
}

public struct Field: Sendable {
    public static let repository = URL(string: "https://github.com/LaokeQwQ/QuartzField")!
    public static let runtimeID = "finewine-12.0-rc1-3.5.1"
    public static let archive = URL(string: "https://github.com/stoicswe/FineWine/releases/download/3.5.1/\(runtimeID).tar.xz")!
    public static let digest = "83357526728c6dc203beafd7700986fc67e67f0204cae371af31807e28096820"
    public static let home = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/QuartzField")
    public let root: URL
    public let channel: Channel
    public init(_ channel: Channel, at root: URL = home) { self.channel = channel; self.root = root }
    public var runtime: URL { root.appendingPathComponent("Runtimes/" + Self.runtimeID) }
    public var prefix: URL { root.appendingPathComponent("Prefixes/" + channel.rawValue) }
    public var drive: URL { prefix.appendingPathComponent("drive_c") }
    public var standardFolder: URL { drive.appendingPathComponent("Program Files/" + channel.folder) }
    public var local: URL { drive.appendingPathComponent("users/\(NSUserName())/AppData/LocalLow/Hypergryph/Endfield") }
    public var player: URL { local.appendingPathComponent("Player.log") }
    public var cache: URL { local.appendingPathComponent("vulkan_pso_cache.bin") }
    public var log: URL { root.appendingPathComponent("Logs/\(channel.rawValue).log") }
    public var ready: Bool {
        let fm = FileManager.default
        return fm.isExecutableFile(atPath: runtime.appendingPathComponent("bin/wine").path)
            && fm.isExecutableFile(atPath: runtime.appendingPathComponent("bin/wineserver").path)
            && fm.fileExists(atPath: runtime.appendingPathComponent("lib/libMoltenVK.dylib").path)
    }
    public var launcher: URL? {
        let custom = prefix.appendingPathComponent("launcher.path")
        var folders = [standardFolder, drive.appendingPathComponent("Program Files (x86)/" + channel.folder)]
        if let data = try? String(contentsOf: custom, encoding: .utf8), !data.isEmpty {
            folders.insert(URL(fileURLWithPath: data), at: 0)
        }
        if channel == .official {
            folders += ["Hypergryph", "Arknights Endfield", "Hypergryph Launcher/Launcher"].map {
                drive.appendingPathComponent("Program Files/" + $0)
            }
        }
        for folder in folders {
            let url = folder.appendingPathComponent("Launcher.exe")
            if (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true { return url }
        }
        return nil
    }
    public var game: URL? {
        guard let exe = gameFolder?.appendingPathComponent("Endfield.exe"),
              FileManager.default.fileExists(atPath:exe.path) else { return nil }
        return exe
    }
    public func select(_ launcher: URL) throws {
        let url = launcher.standardizedFileURL.resolvingSymlinksInPath()
        guard url.lastPathComponent.lowercased() == "launcher.exe", FileManager.default.fileExists(atPath: url.path) else {
            throw Problem(tr(.pick))
        }
        if channel == .official && url.path.lowercased().contains("bilibili") { throw Problem(tr(.switchB)) }
        if url.path.hasPrefix(root.appendingPathComponent("Prefixes").path + "/") && !url.path.hasPrefix(drive.path + "/") {
            throw Problem(tr(.otherChannel))
        }
        try FileManager.default.createDirectory(at: prefix, withIntermediateDirectories: true)
        try url.deletingLastPathComponent().path.write(to: prefix.appendingPathComponent("launcher.path"), atomically: true, encoding: .utf8)
    }

    public func windowsPath(_ url: URL) -> String {
        let path = url.standardizedFileURL.path
        let disk = drive.standardizedFileURL.path + "/"
        let result = path.hasPrefix(disk) ? "C:/" + String(path.dropFirst(disk.count)) : "Z:" + path
        return result.replacingOccurrences(of: "/", with: "\\")
    }
    public func environment(hud: Bool = false, scale: Int = 100, workers: Int = 4, profile: VulkanProfile = .conservative, display: GameDisplay = .borderless, base: [String:String] = ProcessInfo.processInfo.environment) -> [String:String] {
        var env = base.filter { ["HOME","USER","LOGNAME","TMPDIR","SHELL"].contains($0.key) }
        env["PATH"] = runtime.path + "/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        env["LANG"] = "zh_CN.UTF-8"
        env["WINEPREFIX"] = prefix.path
        env["WINESERVER"] = runtime.path + "/bin/wineserver"
        env["DYLD_FALLBACK_LIBRARY_PATH"] = runtime.path + "/lib:/usr/lib"
        env["WINEDLLPATH"] = runtime.path + "/lib/dxmt"
        env["WINEDLLOVERRIDES"] = "winemenubuilder.exe=d"
        env["WINEMSYNC"] = "1"
        env["WINEDEBUG"] = "-all,err+all"
        env["FINEWINE_ZERO_PAGES"] = "1"
        env["FINEWINE_FULLSCREEN"] = display.rawValue
        if scale == 100 { env["FINEWINE_METALFX_AUTO"] = "0" }
        env["FINEWINE_SHADER_OVERLAY"] = "off"
        env["MVK_CONFIG_PIPELINE_CACHE_BACKGROUND_WORKERS"] = String(min(8,max(0,workers)))
        env["FINEWINE_DPI_AWARE"] = "1"
        if scale == 75 || scale == 85 {
            env["FINEWINE_RENDER_SCALE"] = String(scale)
            env["FINEWINE_METALFX_AUTO"] = "1"
        }
        profile.configure(&env)
        env["FEX_COMPACTBLOCKRECORDS"] = "1"
        env["QT_ENABLE_HIGHDPI_SCALING"] = "1"
        if hud { env["MTL_HUD_ENABLED"] = "1"; env["FINEWINE_METAL_HUD"] = "1" }
        return env
    }

    public static func registry(scale: Int) -> String {
        let dpi = scale >= 2 ? "c0" : "60"
        return """
        Windows Registry Editor Version 5.00

        [HKEY_CURRENT_USER\\Software\\Wine\\Mac Driver]
        "RetinaMode"="y"
        "OpenGLSurfaceMode"="transparent"

        [HKEY_CURRENT_USER\\Control Panel\\Desktop]
        "LogPixels"=dword:000000\(dpi)

        """.replacingOccurrences(of: "\n", with: "\r\n")
    }

    public static func hash(_ file: URL) throws -> String {
        let input = try FileHandle(forReadingFrom: file)
        defer { try? input.close() }
        var hash = SHA256()
        while let bytes = try input.read(upToCount: 1024 * 1024), !bytes.isEmpty { hash.update(data: bytes) }
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }

    public func install(_ file: URL, replacing:Bool = false) throws {
        guard try Self.hash(file) == Self.digest else { throw Problem(tr(.runtimeMismatch)) }
        let fm = FileManager.default
        let staging = runtime.deletingLastPathComponent().appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: staging) }
        try command(URL(fileURLWithPath: "/usr/bin/tar"), ["-xf",file.path,"-C",staging.path], env: ["PATH":"/usr/bin:/bin"])
        let unpacked = staging.appendingPathComponent(Self.runtimeID)
        guard fm.isExecutableFile(atPath: unpacked.path + "/bin/wine") else { throw Problem(tr(.incomplete)) }
        let policy = try Policy.bundled()
        try policy.checkRuntime(unpacked)
        if (replacing || !ready) && fm.fileExists(atPath:runtime.path) {
            for c in Channel.allCases {
                guard try Field(c,at:root).processes().isEmpty else { throw Problem(tr(.repairBusy)) }
            }
            // Atomic APFS directory exchange, with the validated tree on the same volume.
            guard renamex_np(unpacked.path,runtime.path,UInt32(RENAME_SWAP)) == 0 else { throw Problem(tr(.checkRuntime)) }
        } else if !ready { try fm.moveItem(at: unpacked, to: runtime) }
        guard ready else { throw Problem(tr(.checkRuntime)) }
    }

    func command(_ binary: URL, _ args: [String], env: [String:String], directory: URL? = nil, wait: Bool = true) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: log.deletingLastPathComponent(), withIntermediateDirectories: true)
        if !fm.fileExists(atPath: log.path) { fm.createFile(atPath: log.path, contents: nil, attributes: [.posixPermissions: 0o600]) }
        let handle = try FileHandle(forWritingTo: log)
        defer { try? handle.close() }
        try handle.seekToEnd()
        let task = Process()
        task.executableURL = binary
        task.currentDirectoryURL = directory ?? root
        task.arguments = args
        task.environment = env
        task.standardOutput = handle
        task.standardError = handle
        task.standardInput = FileHandle.nullDevice
        try task.run()
        if wait {
            task.waitUntilExit()
            if task.terminationStatus != 0 { throw Problem(tr(.exitCode, binary.lastPathComponent, task.terminationStatus)) }
        }
    }
    public func prepare(scale: Int) throws {
        let fm = FileManager.default
        guard ready else { throw Problem(tr(.runtimeFirst)) }
        try fm.createDirectory(at: prefix, withIntermediateDirectories: true)
        let reg = drive.appendingPathComponent("QuartzField.reg")
        let text = Self.registry(scale: scale)
        let binary = runtime.appendingPathComponent("bin/wine")
        let fresh = !fm.fileExists(atPath: prefix.path + "/system.reg")
        if !fresh, (try? String(contentsOf: reg, encoding: .utf16)) == text { return }
        guard try processes().isEmpty else { throw Problem(tr(.displayQuit)) }
        let env = environment()
        if fresh {
            var boot = env
            boot["WINEDLLOVERRIDES"] = "winemenubuilder.exe=d;mscoree=d;mshtml=d"
            try command(binary, ["wineboot","--init"], env: boot)
        }
        let file = drive.appendingPathComponent("QuartzField-next.reg")
        try text.write(to: file, atomically: true, encoding: .utf16)
        try command(binary, ["regedit","/S",windowsPath(file)], env: env)
        try command(runtime.appendingPathComponent("bin/wineserver"), ["-w"], env: env)
        try text.write(to: reg, atomically: true, encoding: .utf16)
        try? fm.removeItem(at: file)
    }

    public func launch(_ file: URL, hud: Bool = false, scale: Int = 100, workers: Int = 4, profile: VulkanProfile = .conservative, display: GameDisplay = .borderless, rules:Policy? = nil) throws {
        guard file.pathExtension.lowercased() == "exe", FileManager.default.fileExists(atPath: file.path) else { throw Problem(tr(.missingExe)) }
        guard file.lastPathComponent.lowercased() != "endfield.exe" else { throw Problem(tr(.officialOnly)) }
        guard launcher == file else { throw Problem(tr(.officialOnly)) }
        let signed = try rules ?? Policy.bundled()
        try signed.allow(channel,profile:profile)
        try signed.checkRuntime(runtime)
        try checkLauncher(signed)
        try prepareCache(for:profile)
        var args = [windowsPath(file)]
        if channel == .official && file.lastPathComponent.lowercased() == "launcher.exe" {
            args += ["--game=Endfield", "--reason=4"]
        }
        try command(runtime.appendingPathComponent("bin/wine"), args, env: environment(hud:hud,scale:scale,workers:workers,profile:profile,display:display), directory: file.deletingLastPathComponent(), wait: false)
    }

    public func processes() throws -> [Int32:String] {
        let marker = prefix.appendingPathComponent(".finewine-alive")
        guard FileManager.default.fileExists(atPath: marker.path) else { return [:] }
        let p = Process(), pipe = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/sbin/lsof")
        p.arguments = ["-nP","-Fpc",marker.path]
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        try p.run()
        let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        p.waitUntilExit()
        guard p.terminationStatus==0 || (p.terminationStatus==1 && output.isEmpty) else {
            throw Problem(tr(.changedSession))
        }
        var found = [Int32:String](), id: Int32?
        for row in output.split(separator: "\n") {
            if row.first == "p" { id = Int32(row.dropFirst()) }
            if let id, row.first == "c" { found[id] = row.dropFirst().lowercased() }
        }
        return found
    }

}
