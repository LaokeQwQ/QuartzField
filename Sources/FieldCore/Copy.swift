import Foundation

public enum Language: String, CaseIterable, Sendable {
    case english = "en", chinese = "zh-Hans", japanese = "ja"
    public static var selected: Language {
        UserDefaults.standard.string(forKey: "uiLanguage").flatMap(Self.init) ?? .english
    }
    public var title: String {
        switch self {
        case .english: return "English"
        case .chinese: return "简体中文"
        case .japanese: return "日本語"
        }
    }
}

public func tr(_ key: Copy, _ values: CustomStringConvertible...) -> String {
    key.text(.selected, arguments:values.map { $0.description })
}

public func userMessage(_ error: Error) -> String {
    (error as? Problem)?.errorDescription ?? tr(.ioError)
}

public enum Copy: CaseIterable, Sendable {
    case badDirectory,allMatched,badFiles,multiple
    case noLauncher,noGames,unknownBuild,mismatch,noGame,updateFound
    case noDigest,badList,badHeader,verified,newLauncher,archiveMismatch
    case quit,existing,noUpgrade,entryFailed,proxyFormat,badDestination
    case networkError,inconsistent,partInvalid,current,summary,badVersion
    case badMetadata,checkGame,duplicate,badPart,saveFailed,noDirectory
    case inProgress,noSpace,official,bilibili,pick,switchB
    case otherChannel,runtimeMismatch,incomplete,checkRuntime,exitCode,runtimeFirst
    case displayQuit,missingExe,officialOnly,unverifiedAsset,noRelease,upToDate
    case updateMismatch,saveUpdate,updateSaved,waiting,enumerated,lost
    case incompatible,created,requested,playing,running,updating
    case idle,active,menu,systemFont,game,downloads
    case settings,warning,start,cancel,title,files
    case first,switchWindow,setup,open,dock,channelFiles
    case versions,unavailable,launcher,absent,get,verify
    case link,site,upgrade,checking,upgraded
    case checkUpdates,checkingReleases,folder,network,parallel,proxy
    case refresh,appearance,background,animated,still,font
    case badge,about,repository,process,renderer,pending
    case ace,unverified,cache,graphics,scale,native
    case warmup,conservative,hud,local,installed,importRuntime
    case runtimeInstalled,openDirectory,logs,noCache,preferences,pause
    case mediaMismatch,mediaSave,linked,checkingFiles,launcherVerified,preparing
    case fetchRuntime,stillRunning,installFailed,available,fetching,downloading
    case progress,finished,paused,delta,full,language
    case profile,standard,asynchronous,policy,signed,badSignature
    case badRuntime,blocked,offline,unknown,ioError,cacheStatus
    case gameWarm,cold,driver,launcherReady,refreshRules,badCache
    case repair,repairBusy,repairing,parallelLabel,increase,decrease
    case play,checkingStart,waitingGame,officialWindow,repairGame,fullCheck
    case scanning,scanStopped,repairHint,selectFolder,found,clickAccess
    case oneClick,grant,permissionsOK,manualStart,diagnose,probeACE
    case serviceStopped,serviceActive,servicePending,notQueried,noSession,aceModule
    case moduleSeen,moduleNotSeen,service,fault,lostTitle,safe
    case safeDone,cacheReset,cacheDone,cacheQuestion,history,hudMode
    case off,overview,systemHUD,gpuLoad,memory,indexPrompt
    case scanNow,busyScan,verifiedState
    case changedSession,closeFailed,encoderFault,closeLauncher,closeHelper
    case endGame,endWarning,closeWarning,closing,closed
    case cleanHelper,cleanupDone,displayMode,notchSafe,borderless
    case newSettings,restoreCache,cacheRestored,cacheIncompatible,restorePrompt
    public func text(_ language: Language, arguments: [String] = []) -> String {
        let phrases = translations
        var output: String
        switch language {
        case .english: output = phrases.en
        case .chinese: output = phrases.zh
        case .japanese: output = phrases.ja
        }
        for (index,value) in arguments.enumerated() {
            output = output.replacingOccurrences(of:"{\(index)}",with:value)
        }
        return output
    }

    private var translations: (en:String, zh:String, ja:String) {
        switch self {
        case .badDirectory: return ("Could not validate the official file index.", "官方文件索引校验失败。", "公式ファイル一覧を検証できません。")
        case .allMatched: return ("All {0} files match · {1}", "官方包 {0} 个文件全部匹配 · {1}", "{0} ファイルすべて一致 · {1}")
        case .badFiles: return ("Missing {0} · Changed {1}", "缺失 {0} 个 · 不一致 {1} 个", "不足 {0} 件 · 不一致 {1} 件")
        case .multiple: return ("Multiple launchers found. Choose Launcher.exe.", "找到多个启动器，请手动选择 Launcher.exe。", "複数のランチャーが見つかりました。Launcher.exe を選択してください。")
        case .play: return ("Start game", "开始游戏", "ゲームを開始")
        case .checkingStart: return ("Checking files before launch…", "启动前校验中…", "起動前のファイル確認中…")
        case .waitingGame: return ("Waiting for the game…", "等待游戏启动…", "ゲームの起動待ち…")
        case .officialWindow: return ("Show launcher", "显示官方启动器", "ランチャーを表示")
        case .repairGame: return ("Repair game", "修复游戏", "ゲームを修復")
        case .fullCheck: return ("Checking the official file index…", "获取并校验官方文件索引…", "公式ファイル一覧を確認中…")
        case .scanning: return ("Checked {0} of {1} files", "已检查 {0} / {1} 个文件", "{0} / {1} ファイルを確認済み")
        case .scanStopped: return ("Scan cancelled. No files were changed.", "已取消检查，未修改游戏文件。", "検査を中止しました。ゲームファイルは変更されていません。")
        case .repairHint: return ("Use the menu beside Start in the official launcher and choose 游戏完整性检查.", "请在官方启动按钮旁的菜单选择「游戏完整性检查」。", "公式ランチャーの開始ボタン横のメニューで「游戏完整性检查」を選択してください。")
        case .selectFolder: return ("Find launcher", "查找启动器", "ランチャーを検索")
        case .found: return ("Found and verified the {0} launcher.", "已定位并验证{0}启动器。", "{0} ランチャーを確認しました。")
        case .clickAccess: return ("To start automatically, allow Accessibility and Screen Recording for QuartzField. You can also start manually.", "自动启动需要辅助功能和屏幕录制权限，也可在官方窗口手动启动。", "自動起動にはアクセシビリティと画面収録の許可が必要です。手動起動も可能です。")
        case .oneClick: return ("Start through the official launcher", "自动点击官方「开始游戏」", "公式の開始ボタンを自動操作")
        case .grant: return ("Check permissions", "检查权限", "権限を確認")
        case .permissionsOK: return ("Automatic launch is available.", "自动启动权限已就绪。", "自動起動の権限を確認しました。")
        case .manualStart: return ("Continue in the official launcher.", "请在官方启动器中继续。", "公式ランチャーで続けてください。")
        case .diagnose: return ("Diagnostics", "诊断", "診断")
        case .probeACE: return ("Check ACE service", "查询 ACE 服务", "ACE サービスを確認")
        case .serviceStopped: return ("Service stopped", "服务未运行", "サービス停止中")
        case .serviceActive: return ("Service running", "服务运行中", "サービス実行中")
        case .servicePending: return ("Service changing state", "服务状态切换中", "サービス状態変更中")
        case .notQueried: return ("Not checked", "尚未查询", "未確認")
        case .noSession: return ("Start the game to check the service.", "请在游戏运行时查询。", "ゲーム起動中に確認してください。")
        case .aceModule: return ("ACE module", "ACE 模块", "ACE モジュール")
        case .moduleSeen: return ("Loaded", "已加载", "読み込み済み")
        case .moduleNotSeen: return ("Not observed", "未观察到", "未検出")
        case .service: return ("ACE service", "ACE 服务", "ACE サービス")
        case .fault: return ("Metal GPU page fault · Vulkan device lost", "Metal GPU 地址错误 · Vulkan 设备丢失", "Metal GPU ページフォルト · Vulkan デバイス喪失")
        case .lostTitle: return ("Graphics stopped responding", "图形设备已停止响应", "描画が停止しました")
        case .safe: return ("Use stable settings", "使用稳定配置", "安定設定を使用")
        case .safeDone: return ("Synchronous submits, four warm-up workers and no HUD. Restart both game and launcher.", "已改用同步提交、4 个预热线程并关闭 HUD。完全退出游戏和渠道启动器后生效。", "同期送信・事前処理 4 スレッド・HUD オフを設定しました。ゲームとランチャーを再起動してください。")
        case .cacheReset: return ("Back up and reset Vulkan cache", "备份并重建 Vulkan 缓存", "Vulkan キャッシュを退避")
        case .cacheDone: return ("Cache backed up. The game will rebuild it next time.", "缓存已备份，下次启动时由游戏重建。", "キャッシュを退避しました。次回ゲーム起動時に再生成されます。")
        case .cacheQuestion: return ("Rebuilding may cause compilation pauses on the next launch.", "下次启动会重新编译着色器，可能短暂卡顿。", "次回起動時に再コンパイルのため一時停止する場合があります。")
        case .history: return ("Last graphics error", "上次图形异常", "直近の描画エラー")
        case .hudMode: return ("Performance HUD", "性能 HUD", "パフォーマンス HUD")
        case .off: return ("Off", "关闭", "オフ")
        case .overview: return ("Compact", "精简", "コンパクト")
        case .systemHUD: return ("Metal · FPS and frame time", "Metal · 帧率与帧时间", "Metal · FPS とフレーム時間")
        case .gpuLoad: return ("GPU load (system)", "GPU 占用（整机）", "GPU 使用率（システム）")
        case .memory: return ("Game memory", "游戏驻留内存", "ゲームの常駐メモリ")
        case .indexPrompt: return ("Compare the base game against the official archive? The first check downloads the final package part. No game files will be overwritten.", "对比官方基础包？首次需要下载最后一个分卷，不覆盖游戏文件。", "公式配布ファイルと比較しますか？ 初回は最終分割ファイルを取得します。上書きは行いません。")
        case .scanNow: return ("Start scan", "开始检查", "検査を開始")
        case .busyScan: return ("Exit the game and finish any update first.", "请先退出游戏并完成正在进行的更新。", "ゲームを終了し、更新が終わってから実行してください。")
        case .verifiedState: return ("Last full scan", "最近完整检查", "前回の全件検査")
        case .changedSession: return ("The session changed. Nothing was closed.", "会话已变化，未关闭进程。", "セッションが変わったため終了しませんでした。")
        case .closeFailed: return ("The process has not exited. Check the official window.", "进程尚未退出，请检查官方窗口。", "終了していません。公式ウインドウを確認してください。")
        case .encoderFault: return ("Metal encoder error", "Metal 编码器异常", "Metal エンコーダーエラー")
        case .closeLauncher: return ("Close launcher and helpers", "关闭启动器和残留进程", "ランチャーと補助プロセスを終了")
        case .closeHelper: return ("Close leftover helper", "清理残留辅助进程", "残った補助プロセスを終了")
        case .endGame: return ("End unresponsive game", "结束卡住的游戏", "応答しないゲームを終了")
        case .endWarning: return ("Only use this if normal exit is stuck. Unsaved progress may be lost.", "仅在正常退出卡住时使用，未保存的进度可能丢失。", "通常の終了ができない場合のみ使用してください。未保存の進行状況は失われる可能性があります。")
        case .closeWarning: return ("Stop this channel only. Finish any downloads or repairs first.", "仅关闭当前渠道。请先完成下载或修复。", "この配信元だけを終了します。ダウンロードや修復を先に完了してください。")
        case .closing: return ("Closing…", "正在关闭…", "終了中…")
        case .closed: return ("Closed in {0} s", "已关闭，用时 {0} 秒", "終了しました（{0} 秒）")
        case .cleanHelper: return ("Clean up leftover web helper after game exit", "退出游戏后自动清理残留网页进程", "終了後に残った Web 補助プロセスを閉じる")
        case .cleanupDone: return ("Closed the leftover game web helper.", "已关闭残留的游戏网页进程。", "残っていた Web 補助プロセスを終了しました。")
        case .displayMode: return ("Full screen", "全屏模式", "フルスクリーン")
        case .notchSafe: return ("Below camera housing", "避开刘海", "ノッチを避ける")
        case .borderless: return ("Borderless desktop", "同桌面无边框", "ボーダーレス")
        case .newSettings: return ("Restart the channel launcher to apply display settings.", "请退出并重开渠道启动器以应用显示设置。", "表示設定を適用するにはランチャーを再起動してください。")
        case .restoreCache: return ("Restore previous cache", "恢复上次缓存", "直前のキャッシュを復元")
        case .cacheRestored: return ("Restored the previous Vulkan cache.", "已恢复上次 Vulkan 缓存。", "直前の Vulkan キャッシュを復元しました。")
        case .cacheIncompatible: return ("This backup belongs to a different build. Rebuild the cache instead.", "备份属于其他版本，请重建缓存。", "異なるバージョンのバックアップです。再生成してください。")
        case .restorePrompt: return ("The current cache will be backed up before restoring the previous one.", "恢复上次缓存前将先备份当前缓存。", "直前のキャッシュに戻す前に、現在のキャッシュを退避します。")
        case .noLauncher: return ("No launcher linked.", "没有关联启动器。", "ランチャーが未設定です。")
        case .noGames: return ("Games.exe is missing. Repair the launcher.", "未找到 Games.exe，请使用渠道安装器修复。", "Games.exe がありません。ランチャーを修復してください。")
        case .unknownBuild: return ("No SHA-256 record for version {0}. Update QuartzField.", "当前版本 {0} 未收录 SHA-256，请通过官方启动器继续，或更新 QuartzField。", "バージョン {0} の SHA-256 が未登録です。QuartzField を更新してください。")
        case .mismatch: return ("Launcher files do not match this channel. Use the official installer to repair them.", "启动器与本渠道官方包不一致，请用官方安装器修复。", "ランチャーが選択した配信元と一致しません。公式インストーラーで修復してください。")
        case .noGame: return ("Install the game in the publisher’s launcher.", "尚未安装游戏，请在渠道启动器中安装。", "配信元のランチャーでゲームをインストールしてください。")
        case .updateFound: return ("Update {0} available. Preload it in Downloads or use the official updater.", "检测到 {0} 更新，请在资源页获取分卷或使用官方更新。", "更新 {0} があります。ダウンロード画面で事前取得するか、公式ランチャーで更新してください。")
        case .noDigest: return ("No official file list checksum available.", "官方未提供列表校验值。", "公式ファイル一覧の検証値を取得できません。")
        case .badList: return ("File list mismatch. Check integrity in the official launcher.", "game_files 校验不符，请在官方启动器中检查完整性。", "ファイル一覧が一致しません。公式ランチャーで整合性を確認してください。")
        case .badHeader: return ("File check failed for {0}.", "{0} 文件校验失败。", "{0} の検証に失敗しました。")
        case .verified: return ("{0} · File list and four program headers verified", "{0} · 官方文件列表摘要和 4 个程序文件头已通过", "{0} · ファイル一覧と実行ファイル 4 件のヘッダーを確認済み")
        case .newLauncher: return ("Launcher version changed. Check for a QuartzField update.", "官方启动器已换版，请使用官网下载，等待新版摘要。", "ランチャーが更新されました。QuartzField の更新を確認してください。")
        case .archiveMismatch: return ("Launcher archive checksum mismatch.", "官方启动器压缩包摘要不一致。", "ランチャーのアーカイブの検証値が一致しません。")
        case .quit: return ("Quit this channel first.", "请先退出此渠道。", "この配信元のアプリを先に終了してください。")
        case .existing: return ("Existing or external installation left untouched. Use the official updater.", "已有安装目录或关联了外部启动器，未覆盖。请使用官方更新。", "既存のインストール先は変更していません。公式ランチャーで更新してください。")
        case .noUpgrade: return ("This version cannot be upgraded in place. Files were preserved.", "当前版本不适合增量升级，已保留原目录。", "このバージョンは上書き更新できません。ファイルは保持されました。")
        case .entryFailed: return ("Could not update the launcher executable.", "无法更新入口。", "ランチャーの実行ファイルを更新できません。")
        case .proxyFormat: return ("Use http://host:port or socks5h://host:port without credentials.", "代理格式为 http://主机:端口 或 socks5h://主机:端口，不接受账号密码。", "http://ホスト:ポート または socks5h://ホスト:ポート を指定してください。認証情報は使えません。")
        case .badDestination: return ("Unsupported origin or invalid destination.", "已拒绝非官方地址或无效目标路径。", "配信元または保存先が無効です。")
        case .networkError: return ("Could not reach {0} (curl {1}). Refresh or check your proxy.", "连接 {0} 失败（curl {1}），可重新获取清单或检查代理。", "{0} に接続できません（curl {1}）。再取得するかプロキシを確認してください。")
        case .inconsistent: return ("Version data is inconsistent.", "版本信息不一致。", "バージョン情報が一致しません。")
        case .partInvalid: return ("Part does not match the selected channel.", "分卷元数据不符合所选渠道。", "分割ファイルが選択中の配信元と一致しません。")
        case .current: return ("Up to date · {0}", "已是最新版本 {0}", "最新版です · {0}")
        case .summary: return ("{0} {1} · {2} parts · {3}", "{0}包 {1} · {2} 个分卷 · {3}", "{0} {1} · {2} 分割 · {3}")
        case .badVersion: return ("Expected a three-part version number.", "版本号应为三段数字。", "バージョンは数字 3 組で指定してください。")
        case .badMetadata: return ("Invalid version data from publisher.", "官方版本信息无效。", "公式のバージョン情報が無効です。")
        case .checkGame: return ("Check for game updates in the official launcher.", "请通过渠道启动器检查游戏版本。", "公式ランチャーでゲームの更新を確認してください。")
        case .duplicate: return ("Duplicate part name.", "分卷名重复。", "分割ファイル名が重複しています。")
        case .badPart: return ("Part checksum mismatch.", "分卷校验未通过。", "分割ファイルの検証値が一致しません。")
        case .saveFailed: return ("Could not save the downloaded part.", "保存分卷失败。", "分割ファイルを保存できません。")
        case .noDirectory: return ("Download folder unavailable.", "下载目录不可用。", "保存先を使用できません。")
        case .inProgress: return ("This download is already running.", "该任务已在下载。", "すでにダウンロード中です。")
        case .noSpace: return ("Not enough disk space to download.", "磁盘空间不足，尚未开始下载。", "ダウンロードに必要な空き容量が不足しています。")
        case .official: return ("Hypergryph", "官服", "公式")
        case .bilibili: return ("Bilibili", "B 服", "Bilibili")
        case .pick: return ("Choose Launcher.exe in the channel’s root folder.", "请选渠道目录下的 Launcher.exe", "配信元のルートフォルダにある Launcher.exe を選択してください。")
        case .switchB: return ("Bilibili folder detected. Switch channels first.", "检测到 B 服目录，请先切换渠道。", "Bilibili のフォルダです。配信元を切り替えてください。")
        case .otherChannel: return ("This launcher belongs to a different channel.", "该启动器属于另一个渠道。", "別の配信元のランチャーです。")
        case .runtimeMismatch: return ("Runtime SHA-256 mismatch. Extraction cancelled.", "运行时 SHA-256 不匹配，已取消解压。", "ランタイムの SHA-256 が一致しないため展開を中止しました。")
        case .incomplete: return ("Runtime files are incomplete.", "运行时文件不完整。", "ランタイムのファイルが不足しています。")
        case .checkRuntime: return ("Check the runtime installation folder.", "请检查运行时安装目录。", "ランタイムのインストール先を確認してください。")
        case .exitCode: return ("{0} exited with code {1}. See local logs.", "{0} 返回 {1}，请查看本地日志。", "{0} がコード {1} で終了しました。ローカルログを確認してください。")
        case .runtimeFirst: return ("Install FineWine first.", "请先安装 FineWine 运行时。", "FineWine を先にインストールしてください。")
        case .displayQuit: return ("Quit the game and launcher before changing display settings.", "请先退出此渠道的启动器和游戏，再应用显示设置。", "表示設定の変更前にゲームとランチャーを終了してください。")
        case .missingExe: return ("Executable not found.", "未找到可运行的 .exe 文件。", "実行ファイルがありません。")
        case .officialOnly: return ("Please use the official launcher.", "请通过渠道启动器打开游戏。", "公式ランチャーを使用してください。")
        case .unverifiedAsset: return ("No verifiable update package available.", "新版本缺少可核验的安装包。", "検証可能な更新パッケージがありません。")
        case .noRelease: return ("Release catalog unavailable. Try again later.", "暂时无法获取有效的发布清单，请稍后再试。", "リリース情報を取得できません。後でもう一度お試しください。")
        case .upToDate: return ("QuartzField is up to date.", "未发现更新的 QuartzField 版本。", "QuartzField は最新版です。")
        case .updateMismatch: return ("QuartzField update checksum mismatch.", "QuartzField 更新包校验失败。", "QuartzField 更新ファイルの検証値が一致しません。")
        case .saveUpdate: return ("Could not save update.", "无法保存更新包。", "更新ファイルを保存できません。")
        case .updateSaved: return ("Verified Downloads/QuartzField/{0}. Open the disk image and replace the app.", "已校验并保存至 Downloads/QuartzField/{0}。请打开磁盘映像并替换应用。", "Downloads/QuartzField/{0} を検証済みです。ディスクイメージを開いてアプリを置き換えてください。")
        case .waiting: return ("Waiting for game log", "等待游戏日志", "ログ待ち")
        case .enumerated: return ("Vulkan · Device detected", "Vulkan · 已枚举设备", "Vulkan · デバイス検出")
        case .lost: return ("Vulkan device lost", "Vulkan 设备丢失", "Vulkan デバイスが切断されました")
        case .incompatible: return ("Incompatible pipeline cache", "管线缓存不兼容", "パイプラインキャッシュに互換性がありません")
        case .created: return ("Vulkan · Swapchain created", "Vulkan · 已创建交换链", "Vulkan · スワップチェーン作成済み")
        case .requested: return ("Vulkan · Display requested", "Vulkan · 已请求显示", "Vulkan · 表示要求済み")
        case .playing: return ("Game running", "游戏运行中", "ゲーム起動中")
        case .running: return ("Launcher open", "启动器运行中", "ランチャー起動中")
        case .updating: return ("Updating", "启动器更新中", "更新中")
        case .idle: return ("Idle", "未运行", "停止中")
        case .active: return ("Runtime active", "运行时已启动", "ランタイム起動中")
        case .menu: return ("QuartzField Settings…", "QuartzField 设置…", "QuartzField 設定…")
        case .systemFont: return ("System default", "系统默认", "システム標準")
        case .game: return ("Game", "游戏", "ゲーム")
        case .downloads: return ("Downloads", "资源", "ダウンロード")
        case .settings: return ("Settings", "设置", "設定")
        case .warning: return ("Parts are stored separately. The official installer may download them again.", "下载至独立目录，仅预下载并校验。官方启动器可能不会复用这些分卷。", "分割ファイルは別に保存されます。公式ランチャーで再ダウンロードが必要になる場合があります。")
        case .start: return ("Download", "开始下载", "ダウンロード")
        case .cancel: return ("Cancel", "取消", "キャンセル")
        case .title: return ("Arknights: Endfield", "明日方舟：终末地", "アークナイツ：エンドフィールド")
        case .files: return ("Downloads & Verification", "下载与校验", "ダウンロードと検証")
        case .first: return ("Initial download · about 345 MB", "首次下载约 345 MB", "初回ダウンロード · 約 345 MB")
        case .switchWindow: return ("Show window", "切回窗口", "ウインドウを表示")
        case .setup: return ("Set up", "一键准备", "セットアップ")
        case .open: return ("Open launcher", "打开启动器", "ランチャーを開く")
        case .dock: return ("Restore the launcher from the Dock.", "请从程序坞恢复渠道窗口。", "Dock からランチャーを表示してください。")
        case .channelFiles: return ("Channel files", "渠道资源", "配信ファイル")
        case .versions: return ("Latest versions", "官方最新版本", "最新バージョン")
        case .unavailable: return ("Unavailable", "暂无版本信息", "未取得")
        case .launcher: return ("Launcher", "启动器", "ランチャー")
        case .absent: return ("Not installed", "未安装", "未インストール")
        case .get: return ("Get game files", "获取游戏分卷", "ゲームを取得")
        case .verify: return ("Verify files", "启动前校验", "起動前チェック")
        case .link: return ("Link Launcher.exe", "关联 Launcher.exe", "Launcher.exe を指定")
        case .site: return ("Website ↗", "渠道官网 ↗", "公式サイト ↗")
        case .upgrade: return ("Update launcher", "检查并更新渠道启动器", "ランチャーを更新")
        case .checking: return ("Checking launcher…", "正在检查官方启动器…", "ランチャーを確認中…")
        case .upgraded: return ("Launcher updated and verified.", "渠道启动器已升级并校验。", "ランチャーを更新し、検証しました。")
        case .checkUpdates: return ("Check for QuartzField updates", "检查 QuartzField 新版", "QuartzField の更新を確認")
        case .checkingReleases: return ("Checking GitHub Releases…", "正在检查 GitHub Releases…", "GitHub Releases を確認中…")
        case .folder: return ("Show downloads", "显示资源目录", "保存先を表示")
        case .network: return ("Network", "网络", "ネットワーク")
        case .parallelLabel: return ("Parallel downloads", "并行下载进程", "同時ダウンロード数")
        case .increase: return ("Increase", "增加", "増やす")
        case .decrease: return ("Decrease", "减少", "減らす")
        case .parallel: return ("Parallel downloads    {0}", "并行下载进程    {0}", "同時ダウンロード数    {0}")
        case .proxy: return ("Download proxy", "使用下载代理", "ダウンロード用プロキシ")
        case .refresh: return ("Refresh versions and artwork", "刷新版本与背景", "バージョンと背景を再取得")
        case .appearance: return ("Appearance", "启动器外观", "外観")
        case .background: return ("Background", "背景", "背景")
        case .animated: return ("Animated", "动态", "動画")
        case .still: return ("Still", "静态", "静止画")
        case .font: return ("Font", "系统字体", "フォント")
        case .badge: return ("Show branding in launcher", "渠道窗口标志与版本信息", "ランチャーにロゴとバージョンを表示")
        case .about: return ("About & status", "关于与运行状态", "情報と状態")
        case .repository: return ("Repository", "项目仓库", "リポジトリ")
        case .process: return ("Channel status", "渠道进程", "起動状態")
        case .renderer: return ("Game renderer", "游戏渲染", "レンダラー")
        case .pending: return ("Pending", "待检测", "未検出")
        case .ace: return ("ACE status", "ACE 运行状态", "ACE の状態")
        case .unverified: return ("Unverified", "未验证", "未確認")
        case .cache: return ("Local pipeline cache", "本地管线缓存", "ローカルパイプラインキャッシュ")
        case .graphics: return ("Graphics · Restart launcher to apply", "图形与性能 · 重启渠道后生效", "グラフィックス · ランチャー再起動後に適用")
        case .scale: return ("Render scale", "渲染比例", "描画スケール")
        case .native: return ("100%  Native resolution", "100%  原分辨率", "100%  ネイティブ解像度")
        case .warmup: return ("Pipeline warm-up threads    {0}", "管线预热线程    {0}", "パイプライン事前処理スレッド    {0}")
        case .conservative: return ("Conservative rendering", "保守渲染模式", "互換性優先")
        case .hud: return ("Metal performance HUD", "显示 Metal 性能 HUD", "Metal パフォーマンス HUD")
        case .local: return ("Local files", "本地文件", "ローカルファイル")
        case .installed: return ("Installed", "已安装", "インストール済み")
        case .importRuntime: return ("Import runtime .tar.xz", "导入运行时 .tar.xz", "ランタイム .tar.xz を読み込む")
        case .runtimeInstalled: return ("Runtime verified and installed", "已校验并安装运行时", "ランタイムを検証し、インストールしました")
        case .openDirectory: return ("Show folder", "打开目录", "フォルダを開く")
        case .logs: return ("Show logs", "查看日志", "ログを表示")
        case .noCache: return ("Not yet created", "等待游戏生成", "未作成")
        case .preferences: return ("QuartzField Settings", "QuartzField 设置", "QuartzField 設定")
        case .pause: return ("Pause download", "暂停下载", "ダウンロードを一時停止")
        case .mediaMismatch: return ("Background checksum mismatch.", "背景资源校验不符。", "背景の検証値が一致しません。")
        case .mediaSave: return ("Could not save background.", "本地背景保存失败。", "背景を保存できません。")
        case .linked: return ("Linked {0} launcher", "已关联 {0} 启动器", "{0} ランチャーを登録しました")
        case .checkingFiles: return ("Checking launcher and game files…", "正在核对启动器和游戏版本…", "ランチャーとゲームを確認中…")
        case .launcherVerified: return ("Launcher SHA-256 verified · {0}", "启动器 SHA-256 已通过 · {0}", "ランチャー SHA-256 検証済み · {0}")
        case .preparing: return ("Preparing {0} launcher…", "正在校验并准备{0}启动器…", "{0} ランチャーを準備中…")
        case .fetchRuntime: return ("Downloading and verifying FineWine 3.5.1…", "正在从 GitHub 获取并校验 FineWine 3.5.1…", "FineWine 3.5.1 を取得・検証中…")
        case .stillRunning: return ("This channel is running. Switch to it or quit it from the tray.", "该渠道仍在运行。切回现有窗口或从托盘退出后重试。", "起動中です。ウインドウを表示するかトレイから終了してください。")
        case .installFailed: return ("Launcher installation failed.", "启动器安装失败。", "ランチャーのインストールに失敗しました。")
        case .available: return ("Game {0}   /   Launcher {1}", "客户端 {0}   /   启动器 {1}", "ゲーム {0}   /   ランチャー {1}")
        case .fetching: return ("Fetching official catalog…", "正在获取官方清单…", "公式の配信情報を取得中…")
        case .downloading: return ("Downloading and checking {0} parts…", "正在下载并校验 {0} 个分卷…", "{0} 個の分割ファイルを取得・検証中…")
        case .progress: return ("Verified {0} / {1} parts", "已校验 {0} / {1} 个分卷", "{0} / {1} 個を検証済み")
        case .finished: return ("Parts verified. Installation or repair in the official launcher may require another download.", "分卷已校验。由官方程序安装或修复，可能需要重新下载。", "検証済みです。公式ランチャーでのインストールや修復時に再取得が必要な場合があります。")
        case .paused: return ("Paused. Refresh the catalog to resume.", "已暂停。再次获取清单即可续传。", "一時停止しました。再開するには配信情報を再取得してください。")
        case .delta: return ("Patch", "增量", "差分")
        case .full: return ("Full", "完整", "フル")
        case .language: return ("Language", "语言", "言語")
        case .profile: return ("Vulkan profile", "Vulkan 配置", "Vulkan プロファイル")
        case .standard: return ("Driver defaults", "驱动默认", "ドライバ標準")
        case .asynchronous: return ("Async submits · Experimental", "异步提交 · 实验", "非同期送信 · 実験的")
        case .policy: return ("Compatibility policy", "兼容性清单", "互換性ポリシー")
        case .signed: return ("Verified · revision {0}", "签名已验证 · 修订 {0}", "署名検証済み · リビジョン {0}")
        case .badSignature: return ("Invalid compatibility signature. Launch stopped.", "兼容性清单签名无效，已停止启动。", "互換性ポリシーの署名が無効です。起動を中止しました。")
        case .badRuntime: return ("Runtime check failed. Reinstall the matching runtime.", "运行时校验失败，请重新安装对应版本。", "ランタイムを検証できません。対応するバージョンを再インストールしてください。")
        case .blocked: return ("Launch paused for this channel. Check for updates.", "此渠道已暂停启动，请检查更新。", "この配信元の起動は一時停止中です。更新をご確認ください。")
        case .offline: return ("Local policy · revision {0}", "本地清单 · 修订 {0}", "ローカルポリシー · リビジョン {0}")
        case .unknown: return ("No current signed policy available. Refresh or update QuartzField.", "暂无有效签名清单，请刷新或更新 QuartzField。", "有効な署名付きポリシーがありません。再取得または更新してください。")
        case .ioError: return ("File or network error. Check storage and connection.", "文件或网络异常，请检查磁盘与网络。", "ファイルまたはネットワークのエラーです。空き容量と接続を確認してください。")
        case .cacheStatus: return ("Pipeline warm-up", "管线预热", "パイプライン事前処理")
        case .gameWarm: return ("Enabled by game", "游戏已启用", "ゲームが有効化")
        case .cold: return ("No previous cache", "首次生成", "初回生成")
        case .driver: return ("Vulkan driver", "Vulkan 驱动", "Vulkan ドライバ")
        case .launcherReady: return ("Launcher verified", "已验证启动器", "ランチャー検証済み")
        case .refreshRules: return ("Refresh policy", "刷新清单", "ポリシーを再取得")
        case .badCache: return ("Game reported incompatible cache", "游戏报告缓存不兼容", "ゲームがキャッシュの非互換を検出")
        case .repair: return ("Repair runtime", "修复运行时", "ランタイムを修復")
        case .repairBusy: return ("Quit both channels first.", "请先退出两个渠道。", "両方のランチャーとゲームを終了してください。")
        case .repairing: return ("Verifying a new copy of FineWine…", "正在校验新版运行时副本…", "FineWine の新しいコピーを検証中…")
        }
    }
}
