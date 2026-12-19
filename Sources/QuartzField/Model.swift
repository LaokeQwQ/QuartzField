import SwiftUI
import UniformTypeIdentifiers
import FieldCore

@MainActor final class Model: ObservableObject {
    @Published var selected: Channel {
        didSet {
            UserDefaults.standard.set(selected.rawValue,forKey:"channel")
            snapshot = Snapshot()
            notice = ""
            plan = nil
            companion.hide()
        }
    }
    @Published var snapshot = Snapshot()
    @Published var notice = ""
    @Published var busy = false
    @Published var page = 0
    @Published var plan: Transfer.Plan?
    @Published var available = ""
    @Published var poster: NSImage?
    @Published var playing = false
    @Published var icons = [Channel:NSImage]()
    private var transfer: Task<URL,Error>?
    @Published var downloading = false
    let companion = Companion()
    var field: Field { Field(selected) }
    init() {
        selected = UserDefaults.standard.string(forKey:"channel").flatMap(Channel.init) ??
            (Field(.bilibili).launcher == nil ? .official : .bilibili)
        poster = Artwork.file("webp").flatMap(NSImage.init(contentsOf:))
        for c in Channel.allCases { icons[c] = Artwork.icon(c) }
    }
    func background(proxy:String) async {
        if Artwork.file("mp4") != nil && poster != nil { return }
        _ = try? await Task.detached { try Artwork.load(proxy) }.value
        poster = Artwork.file("webp").flatMap(NSImage.init(contentsOf:))
    }
    func monitor() async {
        while !Task.isCancelled {
            let f = field
            let pair = await Task.detached {
                let ids = (try? f.processes()) ?? [:]
                let other = Field(f.channel == .official ? .bilibili : .official)
                let active = ids.values.contains("endfield.exe") || ((try? other.processes()) ?? [:]).values.contains("endfield.exe")
                return (ids,active)
            }.value
            if selected == f.channel {
                var s = Snapshot(processes:pair.0)
                if let pid = s.gamePID, let start = ProcessDate.start(pid) {
                    s.report = f.report(since:start)
                }
                snapshot = s
                if playing != pair.1 { playing = pair.1 }
            }
            try? await Task.sleep(for:.seconds(playing ? 5 : 2))
        }
    }
    func pick(_ type:String) -> URL? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension:type) ?? .data]
        panel.allowsMultipleSelection = false
        return panel.runModal() == .OK ? panel.url : nil
    }
    func locate() {
        guard let url = pick("exe") else { return }
        do { try field.select(url); notice = "已关联 " + selected.title + " 启动器" }
        catch { notice = error.localizedDescription }
    }
    func action(_ operation: @escaping @Sendable () throws -> String) {
        guard !busy else { return }
        busy = true
        Task {
            do { notice = try await Task.detached { try operation() }.value }
            catch { notice = error.localizedDescription }
            busy = false
            icons[selected] = Artwork.icon(selected)
        }
    }
    func check(_ proxy:String) {
        let f = field
        notice = "正在核对启动器和游戏版本…"
        action {
            let net = try Transfer(proxy)
            try f.checkLauncher()
            return "启动器 SHA-256 已通过 · " + (try f.verifyGame(with:net))
        }
    }
    func launch(proxy:String,hud:Bool,scale:Int,workers:Int,careful:Bool) {
        let f = field
        let dpi = Int(NSScreen.main?.backingScaleFactor ?? 2)
        notice = f.ready ? "正在校验并准备\(selected.title)启动器…" : "正在从 GitHub 获取并校验 FineWine 3.5.1…"
        action {
            let net = try Transfer(proxy)
            if !f.ready {
                let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                defer { try? FileManager.default.removeItem(at:tmp) }
                try net.fetch(Field.archive,to:tmp,limit:220_000_000)
                try f.install(tmp)
            }
            guard try f.processes().values.allSatisfy({ !["games.exe","endfield.exe","updater.exe"].contains($0) }) else {
                throw Problem("该渠道仍在运行。切回现有窗口或从托盘退出后重试。")
            }
            try f.prepare(scale:dpi)
            if f.launcher == nil { try net.installLauncher(f) }
            try f.checkLauncher()
            let result = try f.verifyGame(with:net)
            guard let exe = f.launcher else { throw Problem("启动器安装失败。") }
            try f.launch(exe,hud:hud,scale:scale,workers:workers,careful:careful)
            return result
        }
    }
    func refresh(_ proxy:String) async {
        let c = selected
        available = ""
        let value = await Task.detached { try? Transfer(proxy).catalog(c) }.value
        if c == selected, let value { available = "客户端 \(value.game)   /   启动器 \(value.launcher)" }
    }
    func query(proxy:String) {
        let f = field
        busy = true
        notice = "正在获取官方清单…"
        Task {
            defer { busy = false }
            do {
                let value = try await Task.detached {
                    try Transfer(proxy).plan(f.channel,local:f.localVersion ?? "0.0.0")
                }.value
                notice = value.summary
                if !value.parts.isEmpty { plan = value }
            } catch { notice = error.localizedDescription }
        }
    }
    func download(_ plan: Transfer.Plan, proxy:String, workers:Int) {
        guard !busy,plan.channel == selected else { return }
        busy = true
        downloading = true
        notice = "正在下载并校验 \(plan.parts.count) 个分卷…"
        let task = Task.detached { [weak self] in
            try await Transfer(proxy).download(plan,root:Field.home,workers:workers) { [weak self] n,m in
                Task { @MainActor in self?.notice = "已校验 \(n) / \(m) 个分卷" }
            }
        }
        transfer = task
        Task {
            defer { busy = false; downloading = false; transfer = nil }
            do {
                let path = try await task.value
                notice = "分卷已校验。由官方程序安装或修复，可能需要重新下载。"
                NSWorkspace.shared.open(path)
            } catch { notice = task.isCancelled ? "已暂停。再次获取清单即可续传。" : error.localizedDescription }
        }
    }
    func pause() { transfer?.cancel() }
}
private enum ProcessDate {
    static func start(_ pid:pid_t) -> Date? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout.size(ofValue:info))
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
        return Date(timeIntervalSince1970: Double(info.pbi_start_tvsec))
    }
}
