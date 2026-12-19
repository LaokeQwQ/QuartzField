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
    @Published var policy: PolicyResult?
    @Published var policyIssue: String?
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
        let preferences = UserDefaults.standard
        if preferences.string(forKey:"type") == "系统默认" { preferences.removeObject(forKey:"type") }
        if preferences.string(forKey:"profile") == nil, preferences.object(forKey:"careful") != nil {
            preferences.set((preferences.bool(forKey:"careful") ? VulkanProfile.conservative : .standard).rawValue,forKey:"profile")
        }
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
            if !Task.isCancelled && selected == f.channel {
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
        do { try field.select(url); notice = tr(.linked,selected.title) }
        catch { notice = userMessage(error) }
    }
    func action(_ operation: @escaping @Sendable () throws -> String) {
        guard !busy else { return }
        busy = true
        Task {
            do { notice = try await Task.detached { try operation() }.value }
            catch { notice = userMessage(error) }
            busy = false
            icons[selected] = Artwork.icon(selected)
        }
    }
    func refreshPolicy(_ proxy:String) async {
        do {
            let result = try await Task.detached { try PolicyStore.resolve(Transfer(proxy)) }.value
            if !Task.isCancelled { policy = result; policyIssue = nil }
        } catch {
            if !Task.isCancelled { policy = nil; policyIssue = userMessage(error) }
        }
    }
    func repair(_ proxy:String) {
        let f = field
        notice = tr(.repairing)
        action {
            let net = try Transfer(proxy)
            let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            defer { try? FileManager.default.removeItem(at:tmp) }
            try net.fetch(Field.archive,to:tmp,limit:220_000_000)
            try f.install(tmp,replacing:true)
            return tr(.runtimeInstalled)
        }
    }
    func check(_ proxy:String,profile:VulkanProfile) {
        let f = field
        notice = tr(.checkingFiles)
        action {
            let net = try Transfer(proxy)
            let result = try PolicyStore.resolve(net)
            try result.policy.allow(f.channel,profile:profile)
            try result.policy.checkRuntime(f.runtime)
            try f.checkLauncher(result.policy)
            return result.label + " · " + tr(.launcherVerified,try f.verifyGame(with:net,rules:result.policy))
        }
    }
    func launch(proxy:String,hud:Bool,scale:Int,workers:Int,profile:VulkanProfile) {
        let f = field
        let dpi = Int(NSScreen.main?.backingScaleFactor ?? 2)
        notice = f.ready ? tr(.preparing, selected.title) : tr(.fetchRuntime)
        action {
            let net = try Transfer(proxy)
            var policy = try PolicyStore.resolve(net)
            try policy.policy.allow(f.channel,profile:profile)
            if !f.ready {
                let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                defer { try? FileManager.default.removeItem(at:tmp) }
                try net.fetch(Field.archive,to:tmp,limit:220_000_000)
                try f.install(tmp)
            }
            guard try f.processes().values.allSatisfy({ !["games.exe","endfield.exe","updater.exe"].contains($0) }) else {
                throw Problem(tr(.stillRunning))
            }
            try policy.policy.checkRuntime(f.runtime)
            try f.prepare(scale:dpi)
            if f.launcher == nil {
                try net.installLauncher(f,rules:policy.policy)
                policy = try PolicyStore.resolve(net)
                try policy.policy.allow(f.channel,profile:profile)
            }
            try f.checkLauncher(policy.policy)
            let result = try f.verifyGame(with:net,rules:policy.policy)
            guard let exe = f.launcher else { throw Problem(tr(.installFailed)) }
            try f.launch(exe,hud:hud,scale:scale,workers:workers,profile:profile,rules:policy.policy)
            return policy.online ? result : policy.label + " · " + result
        }
    }
    func refresh(_ proxy:String) async {
        let c = selected
        available = ""
        let value = await Task.detached { try? Transfer(proxy).catalog(c) }.value
        if !Task.isCancelled, c == selected, let value { available = tr(.available, value.game, value.launcher) }
    }
    func query(proxy:String) {
        let f = field
        busy = true
        notice = tr(.fetching)
        Task {
            defer { busy = false }
            do {
                let value = try await Task.detached {
                    try Transfer(proxy).plan(f.channel,local:f.localVersion ?? "0.0.0")
                }.value
                notice = value.summary
                if !value.parts.isEmpty { plan = value }
            } catch { notice = userMessage(error) }
        }
    }
    func download(_ plan: Transfer.Plan, proxy:String, workers:Int) {
        guard !busy,plan.channel == selected else { return }
        busy = true
        downloading = true
        notice = tr(.downloading, plan.parts.count)
        let task = Task.detached { [weak self] in
            try await Transfer(proxy).download(plan,root:Field.home,workers:workers) { [weak self] n,m in
                Task { @MainActor in self?.notice = tr(.progress, n, m) }
            }
        }
        transfer = task
        Task {
            defer { busy = false; downloading = false; transfer = nil }
            do {
                let path = try await task.value
                notice = tr(.finished)
                NSWorkspace.shared.open(path)
            } catch { notice = task.isCancelled ? tr(.paused) : userMessage(error) }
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
