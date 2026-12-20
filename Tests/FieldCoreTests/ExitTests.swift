import XCTest
@testable import FieldCore

final class ExitTests:XCTestCase {
    private let game = Snapshot(processes:[10:"endfield.exe",11:"platformprocess.exe",12:"games.exe"])
    private let idle = Snapshot(processes:[11:"platformprocess.exe",12:"games.exe"])
    private let helper = ChannelProcess(pid:11,born:1001)

    func testGracePeriodAndOneShot() {
        var watch=ExitWatch()
        XCTAssertNil(watch.observe(idle,helper:helper,now:0))
        XCTAssertNil(watch.observe(game,helper:helper,now:1))
        XCTAssertNil(watch.observe(idle,helper:helper,now:2))
        XCTAssertNil(watch.observe(idle,helper:helper,now:6.9))
        XCTAssertEqual(watch.observe(idle,helper:helper,now:7),helper)
        XCTAssertNil(watch.observe(idle,helper:helper,now:17))
    }
    func testNewSessionOrHelperCancelsCleanup() {
        var watch=ExitWatch()
        _=watch.observe(game,helper:helper,now:1)
        _=watch.observe(idle,helper:helper,now:2)
        XCTAssertNil(watch.observe(game,helper:helper,now:7))
        XCTAssertNil(watch.observe(idle,helper:helper,now:10))
        XCTAssertNil(watch.observe(idle,helper:ChannelProcess(pid:11,born:1002),now:16))
        _=watch.observe(game,helper:helper,now:20)
        _=watch.observe(idle,helper:helper,now:21)
        XCTAssertNil(watch.observe(idle,helper:helper,now:122))
    }
    func testUpdatesAndOtherProgramsAreExcluded() {
        for name in ["patch.exe","Updater.exe","7zg.exe","setup.exe","launcher.exe","pcgameplatform.exe"] {
            var state=idle
            state.processes[23]=name.lowercased()
            XCTAssertFalse(state.permitsExit(.helper,pid:11))
            XCTAssertFalse(state.permitsExit(.launcher,pid:12))
        }
        XCTAssertFalse(game.permitsExit(.helper,pid:11))
        XCTAssertFalse(game.permitsExit(.launcher,pid:12))
        XCTAssertTrue(game.permitsExit(.game,pid:10))
        XCTAssertFalse(game.permitsExit(.game,pid:12))
        XCTAssertFalse(idle.permitsExit(.helper,pid:1))
        XCTAssertTrue(idle.permitsExit(.helper,pid:11))
        XCTAssertTrue(idle.permitsExit(.launcher,pid:12))
        XCTAssertFalse(Snapshot(processes:[11:"platformprocess.exe",12:"platformprocess.exe"]).permitsExit(.helper,pid:11))
    }
    func testEncoderAssertionDoesNotBecomeDeviceLoss() {
        let error="-[_MTLCommandEncoder dealloc]:134: failed assertion \u{60}Command encoder released without endEncoding'"
        XCTAssertEqual(GraphicsFailure.detect(error),.encoder)
        XCTAssertNil(GraphicsFailure.detect(error+"\nmsync: bootstrapped\nNew session"))
        XCTAssertNil(GraphicsFailure.detect("Command buffer released"))
        XCTAssertNil(GraphicsFailure.detect(error+"\n[mvk-info] Created 3 swapchain images with size (100, 100)"))
    }
    func testDisplayAndWarmupOptions() {
        let field=Field(.bilibili)
        let safe=field.environment(workers:0,display:.space)
        XCTAssertEqual(safe["FINEWINE_FULLSCREEN"],"space")
        XCTAssertNil(safe["FINEWINE_KEEP_CAMERA_ROWS"])
        XCTAssertEqual(safe["MVK_CONFIG_PIPELINE_CACHE_BACKGROUND_WORKERS"],"0")
        XCTAssertEqual(safe["FINEWINE_METALFX_AUTO"],"0")
        XCTAssertEqual(field.environment(scale:85)["FINEWINE_METALFX_AUTO"],"1")
        XCTAssertEqual(field.environment()["FINEWINE_FULLSCREEN"],"borderless")
        XCTAssertNil(safe["MTL_HUD_ENABLED"])
    }
    func testCacheRestoreAndBuildGuard() throws {
        let fm=FileManager.default
        let root=fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at:root) }
        let f=Field(.official,at:root)
        try fm.createDirectory(at:f.local,withIntermediateDirectories:true)
        try fm.createDirectory(at:f.standardFolder,withIntermediateDirectories:true)
        for name in ["Launcher.exe","Endfield.exe","game_files"] {
            try Data(name.utf8).write(to:f.standardFolder.appendingPathComponent(name))
        }
        let old=Data("old".utf8),fresh=Data("fresh".utf8)
        try old.write(to:f.cache)
        try f.prepareCache(for:.conservative)
        try f.prepareCache(for:.conservative)
        XCTAssertEqual(try Data(contentsOf:f.cache),old)
        try f.prepareCache(for:.standard)
        XCTAssertFalse(fm.fileExists(atPath:f.cache.path))
        XCTAssertTrue(f.hasCacheBackup)
        try fresh.write(to:f.cache)
        try f.restoreCache()
        XCTAssertEqual(try Data(contentsOf:f.cache),old)
        try f.restoreCache()
        XCTAssertEqual(try Data(contentsOf:f.cache),fresh)
        try Data("next".utf8).write(to:f.standardFolder.appendingPathComponent("game_files"))
        XCTAssertThrowsError(try f.restoreCache())
        XCTAssertEqual(try Data(contentsOf:f.cache),fresh)
        XCTAssertFalse(Field(.bilibili,at:root).hasCacheBackup)
    }
}
