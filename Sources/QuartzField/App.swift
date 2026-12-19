import SwiftUI
import FieldCore

@main struct QuartzFieldApp: App {
    @StateObject var model = Model()
    var body: some Scene {
        Window("QuartzField", id:"main") {
            Home(model:model)
                .preferredColorScheme(.dark)
                .frame(minWidth:830,minHeight:550)
                .task { await model.monitor() }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width:990,height:625)
        .commands {
            CommandGroup(replacing:.appSettings) {
                Button("QuartzField 设置…"){ model.page = 2 }.keyboardShortcut(",")
            }
        }
    }
}

struct Home: View {
    @ObservedObject var model: Model
    @AppStorage("hud") private var hud = false
    @AppStorage("follow") private var follow = true
    @AppStorage("movie") private var movie = true
    @AppStorage("careful") private var careful = true
    @AppStorage("pixels") private var pixels = 100
    @AppStorage("workers") private var workers = 6
    @AppStorage("parallel") private var parallel = 3
    @AppStorage("useProxy") private var useProxy = false
    @AppStorage("proxy") private var endpoint = "http://127.0.0.1:7897"
    @AppStorage("type") private var typeface = "系统默认"
    @Environment(\.scenePhase) private var phase
    private var field: Field { model.field }
    private var snap: Snapshot { model.snapshot }
    private var proxy: String { useProxy ? endpoint : "" }
    private func face(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        if typeface == "系统默认" { return .system(size:size,weight:weight) }
        return .custom(typeface,size:size).weight(weight)
    }
    var body: some View {
        HStack(spacing:0) {
            VStack(spacing:17) {
                Button { model.page = 0 } label: {
                    VStack(spacing:8) {
                        Emblem(name:"A").frame(width:36,height:36)
                        Text("QuartzField").font(.system(size:11,weight:.semibold)).tracking(-0.25)
                    }
                }.help("QuartzField")
                Divider().padding(.horizontal,19)
                rail("gamecontroller.fill","游戏",0)
                rail("arrow.down.circle.fill","资源",1)
                Spacer()
                rail("gearshape.fill","设置",2)
            }
            .buttonStyle(.plain).padding(.top,53).padding(.bottom,22)
            .frame(width:84).background(Color(white:0.079))
            ZStack {
                if model.page == 0 { launchView } else { preferences }
            }
            .background(Color(white:0.108))
        }
        .font(face(14)).ignoresSafeArea(.container,edges:.top)
        .onReceive(Timer.publish(every:0.4,on:.main,in:.common).autoconnect()) { _ in
            if follow && !model.playing && snap.launcherPID != nil { model.companion.follow(snap,mark:"A") } else { model.companion.hide() }
        }
        .onDisappear { model.companion.hide() }
        .task(id:model.selected) { await model.refresh(proxy) }
        .task { await model.background(proxy:proxy) }
        .alert(item:$model.plan) { plan in
            Alert(title:Text(plan.summary),message:Text("下载至独立目录，仅预下载并校验。官方启动器可能不会复用这些分卷。"),
                  primaryButton:.default(Text("开始下载")){ model.download(plan,proxy:proxy,workers:parallel) },
                  secondaryButton:.cancel(Text("取消")))
        }
    }
    private func rail(_ icon:String,_ title:String,_ id:Int) -> some View {
        let selected = model.page == id
        return Button { model.page = id } label: {
            VStack(spacing:6) {
                Image(systemName:icon).font(.system(size:18)).frame(width:55,height:33)
                    .background(selected ? gold.opacity(0.16) : .clear,in:Capsule())
                Text(title).font(face(12,.medium))
            }.frame(width:70,height:59).contentShape(Rectangle())
        }.foregroundStyle(selected ? gold : Color.white.opacity(0.63))
    }
    private var channels: some View {
        HStack(spacing:5) {
            ForEach(Channel.allCases){ c in
                Button { model.selected = c } label: {
                    HStack(spacing:7) {
                        if let icon = model.icons[c] {
                            Image(nsImage:icon).resizable().interpolation(.high).frame(width:23,height:23)
                        } else {
                            Image(systemName:c == .official ? "bird.fill":"tv").frame(width:23,height:23)
                        }
                        Text(c.title).font(face(14,.semibold))
                    }.padding(.horizontal,13).frame(height:36)
                    .background(c == model.selected ? Color(white:0.23) : .clear,in:Capsule())
                    .foregroundStyle(c == model.selected ? .white : .white.opacity(0.65))
                }.buttonStyle(.plain)
            }
        }.padding(4).background(Color(white:0.074).opacity(0.92),in:Capsule()).disabled(model.busy)
    }
    private var state: some View {
        HStack(spacing:7) {
            Circle().fill(snap.processes.isEmpty ? Color.gray : Color.green).frame(width:7,height:7)
            Text(snap.status)
        }.font(face(12,.medium))
    }
    private var launchView: some View {
        ZStack {
            Backdrop(play:movie && phase == .active && !model.playing && !model.busy,poster:model.poster)
            LinearGradient(stops:[.init(color:.black.opacity(0.5),location:0),.init(color:.clear,location:0.24),
                                  .init(color:.clear,location:0.48),.init(color:.black.opacity(0.92),location:1)],
                           startPoint:.top,endPoint:.bottom)
            VStack(alignment:.leading,spacing:12) {
                HStack(spacing:12) {
                    Spacer()
                    state.padding(.horizontal,14).frame(height:34).background(.black.opacity(0.64),in:Capsule())
                    Button { movie.toggle() } label: {
                        Image(systemName:movie ? "pause.fill":"play.fill").font(.system(size:13))
                            .frame(width:34,height:34).background(.black.opacity(0.64),in:Circle())
                    }.buttonStyle(.plain).help(movie ? "暂停启动器背景":"播放启动器背景")
                }
                Spacer()
                Text("明日方舟：终末地").font(face(34,.bold)).shadow(color:.black.opacity(0.65),radius:8)
                if !model.available.isEmpty { Text(model.available).font(face(13,.medium)).foregroundStyle(.white.opacity(0.86)) }
                HStack(spacing:12) {
                    channels
                    Spacer()
                    Button { model.page = 1 } label: {
                        Image(systemName:"arrow.down.to.line").font(.system(size:17,weight:.medium))
                            .frame(width:48,height:48).background(.white.opacity(0.18),in:Circle())
                    }.buttonStyle(.plain).help("下载与校验")
                    Button { primaryAction() } label: {
                        HStack(spacing:12) {
                            if model.busy { ProgressView().controlSize(.small) }
                            Text(primaryTitle).font(face(16,.bold))
                            Image(systemName:"arrow.up.right").fontWeight(.bold)
                        }.padding(.horizontal,24).frame(height:50).foregroundStyle(.black).background(gold,in:Capsule())
                    }.buttonStyle(.plain).disabled(model.busy)
                }.padding(.top,6)
                Text(model.notice.isEmpty ? hint : model.notice).font(face(12)).lineLimit(2).foregroundStyle(.white.opacity(0.83))
                    .frame(maxWidth:.infinity,alignment:.leading)
            }.padding(.horizontal,32).padding(.top,28).padding(.bottom,23)
        }
    }
    private var hint: String {
        if !field.ready { return "首次准备将下载 FineWine 和渠道启动器，约 345 MB。游戏本体另行下载。" }
        if field.launcher == nil { return "从鹰角获取渠道启动器，或在资源页关联已有安装。" }
        if snap.gamePID != nil { return snap.report.warning ?? snap.report.api }
        return "在渠道窗口点「开始游戏」，保持 DirectX 11 未勾选。"
    }
    private var primaryTitle:String {
        if snap.gamePID != nil || snap.launcherPID != nil { return "切回窗口" }
        return !field.ready || field.launcher == nil ? "一键准备" : "打开启动器"
    }
    private func primaryAction() {
        if let pid = snap.gamePID ?? snap.launcherPID {
            if let app = NSRunningApplication(processIdentifier:pid) {
                NSApp.yieldActivation(to:app)
                app.unhide()
                app.activate(options:[.activateAllWindows])
                model.notice = ""
            } else { model.notice = "请从程序坞恢复渠道窗口。" }
        } else { model.launch(proxy:proxy,hud:hud,scale:pixels,workers:workers,careful:careful) }
    }
    private var resources: some View {
        Group {
            Section("渠道资源") {
                LabeledContent("官方最新版本",value:model.available.isEmpty ? "暂无版本信息" : model.available)
                LabeledContent("启动器",value:field.launcher?.deletingLastPathComponent().lastPathComponent ?? "未安装")
                HStack {
                    Button("获取游戏分卷"){ model.query(proxy:proxy) }
                    Button("启动前校验"){ model.check(proxy) }.disabled(field.launcher == nil)
                    Button("关联 Launcher.exe"){ model.locate() }
                    Link("渠道官网 ↗",destination:model.selected.download)
                }
                Text("已有版本优先获取增量，否则提示完整包大小。分卷只保存到 Downloads，官方程序负责游戏文件安装和更新，可能需要重新下载。").foregroundStyle(.secondary)
                HStack {
                    Button("检查并更新渠道启动器") {
                        let net = proxy, f = field
                        model.notice = "正在检查官方启动器…"
                        model.action {
                            if (try? f.checkLauncher()) != nil { return "已验证本渠道 1.7.4 启动器。" }
                            try Transfer(net).installLauncher(f,upgrade:true)
                            return "渠道启动器已升级并校验。"
                        }
                    }.disabled(!field.ready || !snap.processes.isEmpty || field.launcher == nil)
                    Button("检查 QuartzField 新版") {
                        let net = proxy
                        model.notice = "正在检查 GitHub Releases…"
                        model.action { try Transfer(net).update(installed:release) }
                    }
                }
                Button("显示资源目录"){
                    let path = Field.home.appendingPathComponent("Downloads")
                    try? FileManager.default.createDirectory(at:path,withIntermediateDirectories:true)
                    NSWorkspace.shared.open(path)
                }
            }
            Section("网络") {
                Stepper("并行下载进程    \(parallel)",value:$parallel,in:1...6)
                Toggle("使用下载代理",isOn:$useProxy)
                if useProxy { TextField("HTTP / SOCKS5H",text:$endpoint) }
                Text("仅影响 QuartzField 的请求。关闭时直连原站，不修改系统或游戏的网络设置。").foregroundStyle(.secondary)
                Button("刷新版本与背景"){ Task { await model.refresh(proxy); await model.background(proxy:proxy) } }
            }
        }
    }
    private var settings: some View {
        Group {
            Section("关于与运行状态") {
                LabeledContent("QuartzField",value:"v" + release)
                LabeledContent("项目仓库") { Link("github.com/LaokeQwQ/QuartzField ↗",destination:Field.repository) }
                LabeledContent("渠道进程") { state }
                LabeledContent("游戏渲染",value:snap.gamePID == nil ? "待检测" : snap.report.api)
                LabeledContent("ACE 运行状态",value:"未验证")
                LabeledContent("本地管线缓存",value:cacheSize)
                if let issue = snap.report.warning { Text(issue).foregroundStyle(gold) }
            }
            Section("图形与性能 · 重启渠道后生效") {
                Picker("渲染比例",selection:$pixels) {
                    Text("100%  原分辨率").tag(100)
                    Text("85%  MetalFX").tag(85)
                    Text("75%  MetalFX").tag(75)
                }
                Stepper("后台管线预热线程    \(workers)",value:$workers,in:1...8)
                Toggle("保守着色器数学与同步提交",isOn:$careful)
                Toggle("显示 Metal 性能 HUD",isOn:$hud)
                Text("保守模式用于排查局部黑块，可能降低帧率。低于 100% 时会影响 Wine 窗口缩放。已有管线可在启动时预热，首次遇到的新材质仍需编译。").foregroundStyle(.secondary)
            }
            Section("启动器外观") {
                Picker("系统字体",selection:$typeface) {
                    ForEach(["系统默认","PingFang SC","Hiragino Sans GB","Songti SC"],id:\.self) { Text($0).tag($0) }
                }
                Toggle("播放动态背景",isOn:$movie)
                Toggle("在兼容的渠道窗口显示标志和设置信息",isOn:$follow)
                Text("字体只用于 QuartzField。游戏运行时自动停播动态背景。").foregroundStyle(.secondary)
            }
            Section("本地文件") {
                LabeledContent("FineWine 3.5.1",value:field.ready ? "已安装" : "未安装")
                HStack {
                    if !field.ready {
                        Button("导入运行时 .tar.xz") {
                            if let url = model.pick("xz"){ let f=field; model.action{ try f.install(url); return "已校验并安装运行时" } }
                        }
                    }
                    Button("打开目录"){ NSWorkspace.shared.open(field.root) }.disabled(!FileManager.default.fileExists(atPath:field.root.path))
                    Button("查看日志"){ NSWorkspace.shared.activateFileViewerSelecting([field.log]) }.disabled(!FileManager.default.fileExists(atPath:field.log.path))
                }
            }
        }
    }
    private var cacheSize:String {
        guard let n = try? field.cache.resourceValues(forKeys:[.fileSizeKey]).fileSize else { return "等待游戏生成" }
        return ByteCountFormatter.string(fromByteCount:Int64(n),countStyle:.binary)
    }
    private var preferences: some View {
        VStack(alignment:.leading,spacing:10) {
            HStack { Text(model.page == 1 ? "下载与校验" : "QuartzField 设置").font(face(22,.bold)); Spacer(); channels }
            Form {
                if model.page == 1 { resources } else { settings }
            }.formStyle(.grouped).scrollContentBackground(.hidden).disabled(model.busy).id(model.page)
            HStack {
                if model.busy { ProgressView().controlSize(.small) }
                Text(model.notice).lineLimit(3).foregroundStyle(gold)
                if model.downloading { Spacer(); Button("暂停"){ model.pause() } }
            }
        }.padding(.horizontal,26).padding(.top,28).padding(.bottom,12)
    }
}
