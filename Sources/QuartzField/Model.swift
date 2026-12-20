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
            hudPanel.hide()
            failure=nil; service=nil; moduleSeen=false; integrity=nil; lastProbePID=nil
            previousFault=field.failure()
            exitWatch=ExitWatch(); exitInfo=nil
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
    @Published var failure:GraphicsFailure?
    @Published var previousFault:GraphicsFailure?
    @Published var moduleSeen=false
    @Published var service:ServiceState?
    @Published var probing=false
    @Published var performance=Performance()
    @Published var integrity:IntegrityResult?
    @Published var progress:Double?
    private var lastProbePID:Int32?
    private var lastModuleQuery=Date.distantPast
    private var scanner:Task<IntegrityResult,Error>?
    let hudPanel=PerformancePanel()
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
        if preferences.object(forKey:"hudMode")==nil && preferences.bool(forKey:"hud") {preferences.set("metal",forKey:"hudMode")}
        for c in Channel.allCases { icons[c] = Artwork.icon(c) }
        previousFault = field.failure()
    }
    func background(proxy:String) async {
        if Artwork.file("mp4") != nil && poster != nil { return }
        _ = try? await Task.detached { try Artwork.load(proxy) }.value
        poster = Artwork.file("webp").flatMap(NSImage.init(contentsOf:))
    }
    private var exitWatch=ExitWatch()
    @Published var closing=false
    @Published var exitInfo:String?

    private func afterGame(_ state:Snapshot, field f:Field) async {
        let helper=state.helperPID.flatMap(ChannelProcess.current)
        guard let orphan=exitWatch.observe(state,helper:helper,now:ProcessInfo.processInfo.systemUptime),
              UserDefaults.standard.object(forKey:"cleanHelper") as? Bool ?? true,
              !busy, !closing, let signed=policy?.policy else {return}
        closing=true
        defer { closing=false }
        let result=await Task.detached(priority:.utility) {
            try f.finish(.helper,process:orphan,rules:signed)
        }.result
        guard f.channel==selected else {return}
        if case .success=result {
            exitInfo=tr(.cleanupDone)
            if snapshot.helperPID==orphan.pid { snapshot.processes.removeValue(forKey:orphan.pid) }
        }
    }

    struct CloseRequest:Identifiable {
        let id=UUID()
        let channel:Channel
        let game:ChannelProcess?
        let launcher:ChannelProcess?
        let helper:ChannelProcess?
        var title:String {tr(game != nil ? .endGame : (launcher != nil ? .closeLauncher : .closeHelper))}
    }
    @Published var closeRequest:CloseRequest?
    func askToClose() {
        guard !closing,!busy,!snapshot.maintenance else {return}
        let game=snapshot.gamePID.flatMap(ChannelProcess.current)
        let launcher=snapshot.launcherPID.flatMap(ChannelProcess.current)
        let helper=snapshot.helperPID.flatMap(ChannelProcess.current)
        guard game != nil || launcher != nil || helper != nil else {return}
        closeRequest=CloseRequest(channel:selected,game:game,launcher:launcher,helper:helper)
    }

    func close(_ request:CloseRequest) {
        guard !busy,!closing,request.channel==selected else {return}
        let f=field
        let signed=policy?.policy
        closing=true
        busy=true
        hudPanel.hide()
        companion.hide()
        notice=tr(.closing)
        exitInfo=nil
        Task {
            defer {closing=false;busy=false}
            do {
                let start=ProcessInfo.processInfo.systemUptime
                let state=try await Task.detached {
                    let rules=try signed ?? Policy.bundled()
                    if let game=request.game {
                        // This is only the explicit, confirmed action for an unresponsive game.
                        try f.finish(.game,process:game,rules:rules)
                    } else {
                        if let helper=request.helper,ChannelProcess.current(helper.pid)==helper {
                            try f.finish(.helper,process:helper,rules:rules)
                        }
                        if let launcher=request.launcher {
                            try f.finish(.launcher,process:launcher,rules:rules)
                        }
                    }
                    return Snapshot(processes:try f.processes())
                }.value
                guard f.channel==selected else {return}
                snapshot=state
                if state.gamePID==nil {failure=nil;service=nil;moduleSeen=false}
                notice=tr(.closed,String(format:"%.1f",ProcessInfo.processInfo.systemUptime-start))
            } catch {notice=userMessage(error)}
        }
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
                if s.gamePID != snapshot.gamePID {
                    if snapshot.gamePID != nil && s.gamePID == nil {
                        previousFault=f.failure()
                        hudPanel.hide()
                        if !busy { notice="" }
                    }
                    exitInfo=nil
                    service=nil;moduleSeen=false;failure=nil;lastProbePID=nil;lastModuleQuery = .distantPast
                }
                if let pid=s.gamePID,let start=ProcessDate.start(pid) {
                    let probeModule = !moduleSeen && Date().timeIntervalSince(lastModuleQuery)>10
                    if probeModule { lastModuleQuery=Date() }
                    let details=await Task.detached(priority:.utility) {
                        (f.report(since:start),f.failure(since:start),Performance.read(pid:pid),probeModule && f.observedModule(for:pid))
                    }.value
                    guard f.channel==selected && !Task.isCancelled else {continue}
                    s.report=details.0
                    failure=details.1 ?? failure
                    if let failure { previousFault=failure; s.report.warning=failure.description }
                    performance=details.2
                    moduleSeen=moduleSeen || details.3
                }
                guard !closing else {
                    try? await Task.sleep(for:.milliseconds(200))
                    continue
                }
                snapshot = s
                await afterGame(s,field:f)
                guard f.channel == selected && !Task.isCancelled else {continue}
                if let pid=s.gamePID,pid != lastProbePID, moduleSeen, policy != nil,
                   let start=ProcessDate.start(pid), Date().timeIntervalSince(start)>30,
                   !probing && failure == nil {
                    lastProbePID=pid
                    queryService()
                }
                hudPanel.update(performance,pid:s.gamePID,enabled:UserDefaults.standard.string(forKey:"hudMode")=="compact",fault:failure != nil)
                if playing != pair.1 { playing = pair.1 }
            }
            let cadence = snapshot.helperPID != nil && snapshot.gamePID == nil ? 1 :
                (playing && UserDefaults.standard.string(forKey:"hudMode")=="compact" ? 1 : 3)
            try? await Task.sleep(for:.seconds(cadence))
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
        guard !busy,!closing else { return }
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
    func findLauncher(_ proxy:String,interactive:Bool=false) {
        let f=field
        if !interactive && f.launcher != nil {return}
        Task {
            do {
                let url=try await Task.detached {
                    let rules=try PolicyStore.resolve(Transfer(proxy)).policy
                    return try f.discover(using:rules)
                }.value
                guard selected==f.channel else {return}
                icons[selected]=Artwork.icon(selected)
                if interactive {
                    if url==nil {locate()} else {notice=tr(.found,selected.title)}
                }
            } catch { if selected==f.channel && interactive {notice=userMessage(error)} }
        }
    }

    func scanGame(_ proxy:String) {
        guard !busy else {return}
        let f=field
        busy=true
        notice=tr(.fullCheck)
        progress=0
        integrity=nil
        let task=Task.detached(priority:.utility) { [weak self] in
            let net=try Transfer(proxy)
            let rules=try PolicyStore.resolve(net).policy
            try f.checkLauncher(rules)
            return try f.scan(with:net) { [weak self] n,m in
                Task { @MainActor in
                    guard let self,self.scanner != nil else {return}
                    self.progress=Double(n)/Double(m)
                    self.notice=tr(.scanning,n,m)
                }
            }
        }
        scanner=task
        Task {
            defer { scanner=nil; busy=false; progress=nil }
            do {
                let result=try await task.value
                integrity=result
                notice=result.summary
                if !result.healthy {
                    if let pid=snapshot.launcherPID {LauncherBridge.show(pid)}
                    notice=tr(.repairHint)
                }
            } catch {notice=task.isCancelled ? tr(.scanStopped) : userMessage(error)}
        }
    }

    func queryService() {
        guard let pid=snapshot.gamePID, !probing,let rules=policy?.policy else {return}
        probing=true
        let f=field
        Task {
            let result=await Task.detached(priority:.utility) {
                (try? f.serviceState(for:pid,policy:rules)) ?? .unknown
            }.value
            if f.channel==selected && snapshot.gamePID==pid { service=result }
            probing=false
        }
    }

    func launch(proxy:String,hud:Bool,scale:Int,workers:Int,profile:VulkanProfile,display:GameDisplay,automatic:Bool,maintenance:Bool=false) {
        guard !busy,!closing else {return}
        let f=field
        exitInfo=nil
        let dpi=Int(NSScreen.main?.backingScaleFactor ?? 2)
        notice=f.ready ? tr(.checkingStart) : tr(.fetchRuntime)
        busy=true
        Task {
            defer { busy=false; icons[selected]=Artwork.icon(selected) }
            do {
                let launch=try await Task.detached { () throws -> (PolicyResult,Bool,String) in
                    let net=try Transfer(proxy)
                    var rules=try PolicyStore.resolve(net)
                    try rules.policy.allow(f.channel,profile:profile)
                    if !f.ready {
                        let tmp=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                        defer {try? FileManager.default.removeItem(at:tmp)}
                        try net.fetch(Field.archive,to:tmp,limit:220_000_000)
                        try f.install(tmp)
                    }
                    let state=Snapshot(processes:try f.processes())
                    guard state.gamePID==nil,!state.processes.values.contains("updater.exe"),
                          !state.processes.values.contains("patch.exe") else {throw Problem(tr(.stillRunning))}
                    try rules.policy.checkRuntime(f.runtime)
                    if state.launcherPID==nil {try f.prepare(scale:dpi)}
                    _=try f.discover(using:rules.policy)
                    if f.launcher==nil {
                        try net.installLauncher(f,rules:rules.policy)
                        rules=try PolicyStore.resolve(net)
                        try rules.policy.allow(f.channel,profile:profile)
                    }
                    try f.checkLauncher(rules.policy)
                    var ready=false
                    var message=tr(.repairHint)
                    if !maintenance {
                        let check=try f.gamePreflight(with:net,rules:rules.policy)
                        ready=check.canPlay
                        message=check.message
                    }
                    guard let exe=f.launcher else {throw Problem(tr(.installFailed))}
                    if state.launcherPID==nil {
                        try f.launch(exe,hud:hud,scale:scale,workers:workers,profile:profile,display:display,rules:rules.policy)
                    }
                    return (rules,ready,message)
                }.value
                policy=launch.0
                policyIssue=nil
                notice=launch.2
                guard let pid=await LauncherBridge.waitForLauncher(f) else {
                    notice=tr(.manualStart)
                    return
                }
                if automatic && launch.1 && launch.0.online && !maintenance {
                    notice=tr(.waitingGame)
                    notice=await LauncherBridge.run(f,pid:pid,policy:launch.0.policy)
                } else {
                    LauncherBridge.show(pid)
                    if !launch.0.online {notice=launch.0.label+" · "+tr(.manualStart)}
                }
            } catch { notice=userMessage(error) }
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
    func pause() { transfer?.cancel(); scanner?.cancel() }
}
private enum ProcessDate {
    static func start(_ pid:pid_t) -> Date? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout.size(ofValue:info))
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
        return Date(timeIntervalSince1970: Double(info.pbi_start_tvsec))
    }
}
