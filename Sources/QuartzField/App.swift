import SwiftUI
import FieldCore

@main struct QuartzFieldApp: App {
    @StateObject var model = Model()
    @AppStorage("uiLanguage") private var language = Language.english
    var body: some Scene {
        Window("QuartzField", id:"main") {
            Home(model:model)
                .preferredColorScheme(.dark)
                .environment(\.locale,Locale(identifier:language.rawValue))
                .id(language)
                .frame(minWidth:860,minHeight:550)
                .task { await model.monitor() }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width:990,height:625)
        .onChange(of:language) { _,_ in
            model.notice = ""
            model.companion.hide()
        }
        .commands {
            CommandGroup(replacing:.appSettings) {
                Button(Copy.menu.text(language)){ model.page = 2 }.keyboardShortcut(",")
            }
        }
    }
}

struct Home: View {
    @ObservedObject var model: Model
    @AppStorage("uiLanguage") private var language = Language.english
    @AppStorage("hudMode") private var hudMode = "off"
    @AppStorage("oneClick") private var oneClick = true
    @State private var confirmingScan=false
    @State private var confirmingCache=false
    @State private var confirmingRestore=false
    @AppStorage("cleanHelper") private var cleanHelper=true
    @AppStorage("gameDisplay") private var display=GameDisplay.borderless
    @AppStorage("follow") private var follow = true
    @AppStorage("staticBackground") private var staticBackground = false
    @AppStorage("profile") private var profile = VulkanProfile.conservative
    @AppStorage("pixels") private var pixels = 100
    @AppStorage("workers") private var workers = 4
    @AppStorage("parallel") private var parallel = 3
    @AppStorage("useProxy") private var useProxy = false
    @AppStorage("proxy") private var endpoint = "http://127.0.0.1:7897"
    @AppStorage("type") private var typeface = "system"
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Namespace private var railSelection
    @State private var direction: CGFloat = 1
    private var field: Field { model.field }
    private var snap: Snapshot { model.snapshot }
    private var proxy: String { useProxy ? endpoint : "" }
    private func face(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        if typeface == "system" { return .system(size:size,weight:weight) }
        return .custom(typeface,size:size).weight(weight)
    }
    var body: some View {
        HStack(spacing:0) {
            VStack(spacing:17) {
                Button { navigate(0) } label: {
                    VStack(spacing:8) {
                        Emblem(name:"A").frame(width:36,height:36)
                        Text("QuartzField").font(.system(size:11,weight:.semibold)).tracking(-0.25)
                    }
                }.help("QuartzField")
                Divider().padding(.horizontal,19)
                rail("gamecontroller.fill",tr(.game),0)
                rail("arrow.down.circle.fill",tr(.downloads),1)
                Spacer()
                rail("gearshape.fill",tr(.settings),2)
            }
            .buttonStyle(.plain).padding(.top,53).padding(.bottom,22)
            .frame(width:84).background(Color(white:0.079))
            ZStack {
                if model.page == 0 {
                    launchView.transition(pageTransition)
                } else {
                    preferences.transition(pageTransition)
                }
            }
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(Color(white:0.108))
            .clipShape(RoundedRectangle(cornerRadius:20,style:.continuous))
            .padding([.trailing,.top,.bottom],8)
        }
        .background(Color(white:0.079)).font(face(14)).ignoresSafeArea(.container,edges:.top)
        .onReceive(Timer.publish(every:0.4,on:.main,in:.common).autoconnect()) { _ in
            if follow && !model.playing && snap.launcherPID != nil { model.companion.follow(snap,mark:"A") } else { model.companion.hide() }
        }
        .onDisappear { model.companion.hide(); model.hudPanel.hide() }
        .alert(tr(.repairGame),isPresented:$confirmingScan) {
            Button(tr(.scanNow)){ model.scanGame(proxy) }
            Button(tr(.cancel),role:.cancel){}
        } message: {Text(tr(.indexPrompt))}
        .alert(model.closeRequest?.title ?? "",isPresented:Binding(
            get:{ model.closeRequest != nil }, set:{ if !$0 {model.closeRequest=nil} }
        ),presenting:model.closeRequest) { request in
            Button(request.title,role:.destructive) { model.close(request) }
            Button(tr(.cancel),role:.cancel){}
        } message: { request in
            Text(tr(request.game != nil ? .endWarning : .closeWarning))
        }
        .alert(tr(.restoreCache),isPresented:$confirmingRestore) {
            Button(tr(.restoreCache)) {
                let f=field
                model.action {try f.restoreCache();return tr(.cacheRestored)}
            }
            Button(tr(.cancel),role:.cancel){}
        } message: {Text(tr(.restorePrompt))}
        .alert(tr(.cacheReset),isPresented:$confirmingCache) {
            Button(tr(.cacheReset)) {
                let f=field
                model.action {try f.resetCache();return tr(.cacheDone)}
            }
            Button(tr(.cancel),role:.cancel){}
        } message: {Text(tr(.cacheQuestion))}
        .task(id:model.selected) { model.findLauncher(proxy); await model.refresh(proxy) }
        .task { await model.background(proxy:proxy) }
        .task { await model.refreshPolicy(proxy) }
        .alert(item:$model.plan) { plan in
            Alert(title:Text(plan.summary),message:Text(tr(.warning)),
                  primaryButton:.default(Text(tr(.start))){ model.download(plan,proxy:proxy,workers:parallel) },
                  secondaryButton:.cancel(Text(tr(.cancel))))
        }
    }
    private func navigate(_ page:Int) {
        guard page != model.page else { return }
        direction = page > model.page ? 1 : -1
        let immediate = reduced || NSApp.currentEvent?.type == .keyDown
        withAnimation(immediate ? nil : .timingCurve(0.22,1,0.36,1,duration:0.24)) { model.page = page }
    }
    private var pageTransition: AnyTransition {
        if reduced { return .identity }
        return .asymmetric(insertion:.opacity.combined(with:.offset(y:12*direction)),
                           removal:.opacity.combined(with:.offset(y:-7*direction)))
    }
    private func rail(_ icon:String,_ title:String,_ id:Int) -> some View {
        let selected = model.page == id
        return Button { navigate(id) } label: {
            VStack(spacing:6) {
                Image(systemName:icon).font(.system(size:18)).frame(width:55,height:33)
                    .background {
                        if selected {
                            Capsule().fill(gold.opacity(0.16)).matchedGeometryEffect(id:"rail",in:railSelection)
                        }
                    }
                Text(title).font(face(12,.medium)).lineLimit(1).minimumScaleFactor(0.75)
            }.frame(width:70,height:59).contentShape(Rectangle())
        }.foregroundStyle(selected ? gold : Color.white.opacity(0.63))
    }
    private var channels: some View { ChannelPicker(model:model) }
    private var state: some View {
        HStack(spacing:7) {
            Circle().fill(model.failure != nil ? Color.red : (snap.processes.isEmpty ? Color.gray : Color.green)).frame(width:7,height:7)
            Text(snap.status)
        }.font(face(12,.medium))
    }
    private var launchView: some View {
        ZStack {
            Backdrop(play:!staticBackground && phase != .background && !model.playing,poster:model.poster)
            LinearGradient(stops:[.init(color:.black.opacity(0.5),location:0),.init(color:.clear,location:0.24),
                                  .init(color:.clear,location:0.48),.init(color:.black.opacity(0.92),location:1)],
                           startPoint:.top,endPoint:.bottom)
            VStack(alignment:.leading,spacing:12) {
                HStack(spacing:8) {
                    state.padding(.horizontal,14).frame(height:34).background(.black.opacity(0.64),in:Capsule())
                    if snap.gamePID != nil || snap.launcherPID != nil || snap.helperPID != nil {
                        Button { model.askToClose() } label: {
                            Image(systemName:"power").font(.system(size:15,weight:.medium))
                                .frame(width:34,height:34).background(.black.opacity(0.64),in:Circle())
                        }.buttonStyle(.plain)
                            .accessibilityLabel(closeTitle).help(closeTitle)
                            .disabled(model.busy || model.closing || snap.maintenance)
                    }
                }.frame(maxWidth:.infinity,alignment:.trailing)
                Spacer()
                Text(tr(.title)).font(face(34,.bold)).lineLimit(1).minimumScaleFactor(0.75).shadow(color:.black.opacity(0.65),radius:8)
                if !model.available.isEmpty { Text(model.available).font(face(13,.medium)).foregroundStyle(.white.opacity(0.86)) }
                HStack(spacing:12) {
                    channels
                    Spacer()
                    if field.launcher != nil && snap.gamePID==nil {
                        Button { launchOfficial() } label: {
                            Image(systemName:"macwindow").font(.system(size:17,weight:.medium))
                                .frame(width:48,height:48).background(.black.opacity(0.50),in:Circle())
                        }.buttonStyle(.plain).help(tr(.officialWindow)).disabled(model.busy)
                    }
                    Button { navigate(1) } label: {
                        Image(systemName:"arrow.down.to.line").font(.system(size:17,weight:.medium))
                            .frame(width:48,height:48).background(.white.opacity(0.18),in:Circle())
                    }.buttonStyle(.plain).help(tr(.files))
                    Button { primaryAction() } label: {
                        HStack(spacing:12) {
                            if model.busy { ProgressView().controlSize(.small) }
                            Text(primaryTitle).font(face(16,.bold)).lineLimit(1).minimumScaleFactor(0.8)
                            Image(systemName:"arrow.up.right").fontWeight(.bold)
                        }.padding(.horizontal,24).frame(height:50).foregroundStyle(.black).background(gold,in:Capsule())
                    }.buttonStyle(.plain).disabled(model.busy || model.closing)
                }.padding(.top,6)
                if let message = launchMessage {
                    Text(message).font(face(12)).lineLimit(2).foregroundStyle(.white.opacity(0.9))
                        .frame(maxWidth:.infinity,alignment:.leading)
                }
            }.padding(.horizontal,32).padding(.vertical,28)
        }
    }
    private var launchMessage: String? {
        if model.closing {return tr(.closing)}
        if let failure=model.failure {return failure.description}
        if !model.notice.isEmpty { return model.notice }
        if let info=model.exitInfo {return info}
        if !field.ready { return tr(.first) }
        if snap.gamePID != nil { return snap.report.warning ?? snap.report.api }
        return nil
    }
    private var closeTitle:String {
        tr(snap.gamePID != nil ? .endGame : (snap.launcherPID != nil ? .closeLauncher : .closeHelper))
    }
    private var primaryTitle:String {
        if model.failure != nil {return tr(.diagnose)}
        if snap.gamePID != nil {return tr(.switchWindow)}
        if !field.ready || field.launcher == nil {return tr(.setup)}
        if field.game==nil {return tr(.open)}
        return oneClick ? tr(.play) : tr(.open)
    }
    private func launchOfficial() {
        if let pid=snap.launcherPID {
            LauncherBridge.show(pid)
            model.notice=tr(.repairHint)
        } else {
            model.launch(proxy:proxy,hud:hudMode=="metal",scale:pixels,workers:workers,profile:profile,display:display,automatic:false,maintenance:true)
        }
    }
    private func primaryAction() {
        if model.failure != nil {navigate(1);return}
        if let pid=snap.gamePID {LauncherBridge.show(pid);return}
        model.launch(proxy:proxy,hud:hudMode=="metal",scale:pixels,workers:workers,profile:profile,display:display,automatic:oneClick)
    }
    private func noteRestart() {
        if snap.launcherPID != nil || snap.gamePID != nil { model.notice=tr(.newSettings) }
    }
    private func applyStable() {
        profile = .conservative
        workers = 4
        hudMode = "off"
        model.hudPanel.hide()
        model.notice=tr(.safeDone)
    }
    private func actionButton(_ title: Copy,_ symbol:String,filled:Bool = false, action: @escaping () -> Void) -> some View {
        Button(action:action) {
            HStack(spacing:9) {
                Image(systemName:symbol).font(.system(size:14,weight:.medium)).frame(width:19)
                Text(tr(title))
                Spacer(minLength:0)
            }
        }.buttonStyle(ActionStyle(filled:filled))
    }
    private var resources: some View {
        VStack(spacing:16) {
            if let issue=model.failure ?? (snap.gamePID == nil ? model.previousFault : nil) {
                HStack {
                    Label((model.failure == nil ? tr(.history)+" · " : "")+issue.description,systemImage:"exclamationmark.triangle").foregroundStyle(gold).font(face(12,.medium)).lineLimit(2)
                    Spacer()
                    Button(tr(.safe)){ applyStable() }.buttonStyle(ActionStyle(compact:true))
                }.padding(14).panelSurface()
            }
            VStack(alignment:.leading,spacing:15) {
                HStack(spacing:12) {
                    if let icon=model.icons[model.selected] {
                        Image(nsImage:icon).resizable().interpolation(.high)
                            .frame(width:38,height:38).clipShape(RoundedRectangle(cornerRadius:10,style:.continuous))
                    }
                    VStack(alignment:.leading,spacing:5) {
                        Text(field.launcher?.deletingLastPathComponent().lastPathComponent ?? model.selected.title)
                            .font(face(16,.semibold)).lineLimit(1).truncationMode(.middle)
                        Text(model.available.isEmpty ? tr(.unavailable) : model.available)
                            .font(face(12)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button { NSWorkspace.shared.open(model.selected.download) } label: {
                        Text(tr(.site))
                    }.buttonStyle(ActionStyle(compact:true))
                }.id(model.selected).transition(.opacity)
                Divider()
                Grid(horizontalSpacing:10,verticalSpacing:10) {
                    GridRow {
                        actionButton(.repairGame,"wrench.and.screwdriver",filled:true) { confirmingScan=true }
                            .disabled(field.gameFolder==nil || snap.gamePID != nil)
                        actionButton(.verify,"checkmark.shield") { model.check(proxy,profile:profile) }
                            .disabled(field.launcher == nil)
                    }
                    GridRow {
                        actionButton(.officialWindow,"macwindow") {launchOfficial()}
                            .disabled(field.launcher==nil || snap.gamePID != nil)
                        actionButton(.cacheReset,"arrow.counterclockwise") {confirmingCache=true}
                            .disabled(!snap.processes.isEmpty || !FileManager.default.fileExists(atPath:field.cache.path))
                    }
                }
                if field.hasCacheBackup || snap.gamePID != nil || snap.launcherPID != nil || snap.helperPID != nil {
                    HStack {
                        if field.hasCacheBackup {
                            Button(tr(.restoreCache)) {confirmingRestore=true}
                                .disabled(!snap.processes.isEmpty)
                        }
                        Spacer()
                        if snap.gamePID != nil || snap.launcherPID != nil || snap.helperPID != nil {
                            Button(closeTitle) {
                                model.askToClose()
                            }.disabled(model.closing || snap.maintenance)
                        }
                    }.buttonStyle(ActionStyle(compact:true))
                }
                if let result=model.integrity, !result.healthy {
                    HStack {
                        Label(result.summary,systemImage:"exclamationmark.triangle.fill").foregroundStyle(gold)
                        Spacer()
                        Button(tr(.officialWindow)) { launchOfficial() }.buttonStyle(ActionStyle(filled:true,compact:true))
                    }
                    Text(tr(.repairHint)).font(face(12)).foregroundStyle(.secondary)
                }
                Divider()
                HStack {
                    Button(tr(.selectFolder)){ model.findLauncher(proxy,interactive:true) }
                    Button(tr(.link)){model.locate()}
                    Spacer()
                    Button(tr(.folder)){
                        let path=Field.home.appendingPathComponent("Downloads")
                        try? FileManager.default.createDirectory(at:path,withIntermediateDirectories:true)
                        NSWorkspace.shared.open(path)
                    }
                }.buttonStyle(ActionStyle(compact:true))
            }.padding(18).panelSurface()
            VStack(alignment:.leading,spacing:10) {
                Label(tr(.downloads),systemImage:"arrow.down.circle").font(face(15,.semibold))
                Grid(horizontalSpacing:10,verticalSpacing:10) {
                    GridRow {
                        actionButton(.get,"arrow.down.to.line"){ model.query(proxy:proxy) }
                        actionButton(.upgrade,"arrow.triangle.2.circlepath") {
                            let net = proxy, f = field
                            model.notice = tr(.checking)
                            model.action {
                                let transport = try Transfer(net)
                                let rules = try PolicyStore.resolve(transport).policy
                                if (try? f.checkLauncher(rules)) != nil { return tr(.launcherReady) }
                                try transport.installLauncher(f,upgrade:true,rules:rules)
                                return tr(.upgraded)
                            }
                        }.disabled(!field.ready || !snap.processes.isEmpty || field.launcher == nil)
                    }
                }
                Button(tr(.checkUpdates)) {
                    let net = proxy
                    model.notice = tr(.checkingReleases)
                    model.action { try Transfer(net).update(installed:release) }
                }.buttonStyle(ActionStyle(compact:true))
            }.padding(18).panelSurface()
            VStack(spacing:12) {
                HStack {
                    Label(tr(.network),systemImage:"network").font(face(15,.semibold))
                    Spacer()
                    Button {
                        Task { await model.refresh(proxy); await model.background(proxy:proxy) }
                    } label: {
                        Label(tr(.refresh),systemImage:"arrow.clockwise")
                    }.buttonStyle(ActionStyle(compact:true))
                }
                Divider()
                HStack {
                    Text(tr(.parallelLabel)).font(face(13,.medium))
                    Spacer()
                    HStack(spacing:4) {
                        Button { parallel -= 1 } label: { Image(systemName:"minus").frame(width:18) }
                            .disabled(parallel <= 1).accessibilityLabel(tr(.decrease))
                        Text(String(parallel)).monospacedDigit().frame(width:30)
                            .contentTransition(reduced ? .identity : .numericText())
                            .animation(reduced ? nil : .easeOut(duration:0.16),value:parallel)
                        Button { parallel += 1 } label: { Image(systemName:"plus").frame(width:18) }
                            .disabled(parallel >= 6).accessibilityLabel(tr(.increase))
                    }.buttonStyle(ActionStyle(compact:true))
                }
                HStack {
                    Text(tr(.proxy)).font(face(13,.medium))
                    Spacer()
                    if useProxy {
                        TextField("http://127.0.0.1:7897",text:$endpoint)
                            .textFieldStyle(.plain).padding(.horizontal,10).frame(width:245,height:32)
                            .background(.black.opacity(0.22),in:RoundedRectangle(cornerRadius:9,style:.continuous))
                            .transition(reduced ? .identity : .opacity.combined(with:.offset(x:8)))
                    }
                    Toggle(tr(.proxy),isOn:$useProxy).labelsHidden().toggleStyle(.switch).tint(gold)
                }.frame(height:32).animation(reduced ? nil : .easeOut(duration:0.18),value:useProxy)
            }.padding(.horizontal,18).padding(.vertical,14).panelSurface()
        }
    }
    private var settings: some View {
        Group {
            Section(tr(.appearance)) {
                Picker(tr(.language), selection:$language) {
                    ForEach(Language.allCases,id:\.self) { Text($0.title).tag($0) }
                }.pickerStyle(.menu)

                LabeledContent(tr(.background)) {
                    Picker(tr(.background),selection:$staticBackground) {
                        Text(tr(.animated)).tag(false)
                        Text(tr(.still)).tag(true)
                    }.labelsHidden().pickerStyle(.segmented).frame(width:186)
                }
                Picker(tr(.font),selection:$typeface) {
                    Text(tr(.systemFont)).tag("system")
                    ForEach(["PingFang SC","Hiragino Sans GB","Songti SC"],id:\.self) { Text($0).tag($0) }
                }
                Toggle(tr(.badge),isOn:$follow)
                Toggle(tr(.cleanHelper),isOn:$cleanHelper)
                Toggle(tr(.oneClick),isOn:$oneClick)
                if oneClick {
                    Button(tr(.grant)) {
                        LauncherBridge.requestPermissions()
                        model.notice=LauncherBridge.permitted ? tr(.permissionsOK) : tr(.clickAccess)
                    }
                }
            }
            Section(tr(.about)) {
                LabeledContent("QuartzField",value:"v" + release)
                LabeledContent(tr(.repository)) { Link("github.com/LaokeQwQ/QuartzField ↗",destination:Field.repository) }
                LabeledContent(tr(.process)) { state }
                LabeledContent(tr(.renderer),value:snap.gamePID == nil ? tr(.pending) : snap.report.api)
                LabeledContent(tr(.aceModule),value:snap.gamePID==nil ? tr(.pending) : (model.moduleSeen ? tr(.moduleSeen) : tr(.moduleNotSeen)))
                LabeledContent(tr(.service)) {
                    Text(model.service?.title ?? tr(.notQueried))
                    Button(tr(.probeACE)){model.queryService()}.disabled(snap.gamePID==nil || model.probing || model.policy==nil)
                }
                if let fault=model.failure ?? model.previousFault {
                    LabeledContent(tr(.history),value:fault.description)
                }
                if snap.gamePID != nil {
                    LabeledContent(tr(.gpuLoad),value:model.performance.gpuText)
                    LabeledContent(tr(.memory),value:model.performance.memoryText)
                }
                LabeledContent(tr(.cache),value:cacheSize)
                if snap.gamePID != nil {
                    LabeledContent(tr(.cacheStatus),value:snap.report.warmup)
                }
                LabeledContent(tr(.driver),value:"MoltenVK 1.4.2")
                LabeledContent(tr(.policy)) {
                    Text(model.policyIssue ?? model.policy?.label ?? tr(.pending))
                    Button { Task { await model.refreshPolicy(proxy) } } label: {
                        Image(systemName:"arrow.clockwise")
                    }.help(tr(.refreshRules))
                }
                if let issue = snap.report.warning { Text(issue).foregroundStyle(gold) }
            }
            Section(tr(.graphics)) {
                Picker(tr(.displayMode),selection:$display) {
                    ForEach(GameDisplay.allCases,id:\.self) { mode in Text(mode.title).tag(mode) }
                }
                Picker(tr(.scale),selection:$pixels) {
                    Text(tr(.native)).tag(100)
                    Text("85%  MetalFX").tag(85)
                    Text("75%  MetalFX").tag(75)
                }
                Stepper(tr(.warmup, workers),value:$workers,in:0...8)
                Picker(tr(.profile),selection:$profile) {
                    ForEach(VulkanProfile.allCases,id:\.self) { option in Text(option.title).tag(option) }
                }
                Picker(tr(.hudMode),selection:$hudMode) {
                    Text(tr(.off)).tag("off")
                    Text(tr(.overview)).tag("compact")
                    Text(tr(.systemHUD)).tag("metal")
                }
                Button(tr(.safe)){applyStable()}
            }
            .onChange(of:display) { _,_ in noteRestart() }
            .onChange(of:profile) { _,_ in noteRestart() }
            .onChange(of:workers) { _,_ in noteRestart() }
            .onChange(of:pixels) { _,_ in noteRestart() }
            .onChange(of:hudMode) { old,new in
                if old == "metal" || new == "metal" {noteRestart()}
            }
            Section(tr(.local)) {
                LabeledContent("FineWine 3.5.1",value:field.ready ? tr(.installed) : tr(.absent))
                HStack {
                    if !field.ready {
                        Button(tr(.importRuntime)) {
                            if let url = model.pick("xz"){ let f=field; model.action{ try f.install(url); return tr(.runtimeInstalled) } }
                        }
                    }
                    if field.ready && !model.playing && snap.processes.isEmpty {
                        Button(tr(.repair)){ model.repair(proxy) }
                    }
                    Button(tr(.openDirectory)){ NSWorkspace.shared.open(field.root) }.disabled(!FileManager.default.fileExists(atPath:field.root.path))
                    Button(tr(.logs)){ NSWorkspace.shared.activateFileViewerSelecting([field.log]) }.disabled(!FileManager.default.fileExists(atPath:field.log.path))
                }
            }
        }
    }
    private var cacheSize:String {
        guard let n = try? field.cache.resourceValues(forKeys:[.fileSizeKey]).fileSize else { return tr(.noCache) }
        return ByteCountFormatter.string(fromByteCount:Int64(n),countStyle:.binary)
    }
    private var preferences: some View {
        VStack(alignment:.leading,spacing:10) {
            HStack { Text(model.page == 1 ? tr(.files) : tr(.preferences)).font(face(22,.bold)); Spacer(); channels }
            ZStack {
                if model.page == 1 {
                    ScrollView {
                        resources.padding(.vertical,6)
                    }.scrollIndicators(.hidden).transition(pageTransition)
                } else {
                    Form { settings }.formStyle(.grouped).scrollContentBackground(.hidden)
                        .transition(pageTransition)
                }
            }.disabled(model.busy || model.closing).clipped()
            if model.busy || !model.notice.isEmpty {
                HStack {
                    if model.busy { ProgressView().controlSize(.small) }
                    VStack(alignment:.leading,spacing:5) {
                        Text(model.notice).lineLimit(3).foregroundStyle(gold)
                        if let progress=model.progress {ProgressView(value:progress).tint(gold)}
                    }
                    if model.progress != nil {Spacer();Button(tr(.cancel)){ model.pause() }}
                    if model.downloading { Spacer(); Button(tr(.pause)){ model.pause() } }
                }
            }
        }.padding(.horizontal,24).padding(.top,20).padding(.bottom,14)
    }
}
