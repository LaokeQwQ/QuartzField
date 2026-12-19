import XCTest
@testable import FieldCore

final class FieldTests: XCTestCase {
    var dir: URL!
    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
    }
    override func tearDownWithError() throws { try FileManager.default.removeItem(at:dir) }

    func testSeparateChannelsAndWindowsPaths() throws {
        let b = Field(.bilibili,at:dir), h = Field(.official,at:dir)
        XCTAssertNotEqual(b.prefix,h.prefix)
        let game = b.standardFolder.appendingPathComponent("games/Arknights Endfield")
        try FileManager.default.createDirectory(at:game,withIntermediateDirectories:true)
        try Data().write(to:b.standardFolder.appendingPathComponent("Launcher.exe"))
        try Data().write(to:game.appendingPathComponent("Endfield.exe"))
        XCTAssertNil(h.launcher)
        XCTAssertEqual(b.windowsPath(try XCTUnwrap(b.game)),#"C:\Program Files\Arknights Endfield bilibili\games\Arknights Endfield\Endfield.exe"#)
        XCTAssertThrowsError(try h.select(XCTUnwrap(b.launcher)))
        XCTAssertThrowsError(try b.launch(XCTUnwrap(b.game)))
        XCTAssertThrowsError(try b.checkLauncher())
    }
    func testEnvironment() {
        let b = Field(.bilibili,at:dir)
        let e = b.environment(scale:75,workers:12,base:["AWS_SECRET_ACCESS_KEY":"sample","DYLD_INSERT_LIBRARIES":"ignore","http_proxy":"ignore"])
        XCTAssertNil(e["AWS_SECRET_ACCESS_KEY"])
        XCTAssertNil(e["DYLD_INSERT_LIBRARIES"])
        XCTAssertNil(e["http_proxy"])
        XCTAssertEqual(e["FINEWINE_FULLSCREEN"],"borderless")
        XCTAssertEqual(e["FINEWINE_RENDER_SCALE"],"75")
        XCTAssertEqual(e["MVK_CONFIG_PIPELINE_CACHE_BACKGROUND_WORKERS"],"8")
        XCTAssertEqual(e["FINEWINE_SHADER_OVERLAY"],"off")
        XCTAssertNil(b.environment()["FINEWINE_RENDER_SCALE"])
        XCTAssertTrue(Field.registry(scale:2).contains("000000c0"))
        XCTAssertFalse(Field.registry(scale:2).contains("Fonts"))
    }
    func testRenderEvidence() {
        XCTAssertEqual(RenderReport("Could not load HGSetupCustomVulkan").api,tr(.waiting))
        XCTAssertEqual(RenderReport("[Vulkan init] Physical Device 0\r\nattempt: 0 useWideColorColorspace: 0").api,tr(.requested))
        let lines = "attempt: 0 useWideColorColorspace: 0\r\nHGCreateSwapchain: actual swapchain image count=3"
        XCTAssertEqual(RenderReport(lines).api,tr(.created))
        XCTAssertEqual(RenderReport(lines+"\r\nD3D11:").api,"Direct3D 11")
        XCTAssertNotNil(RenderReport("VK_ERROR_DEVICE_LOST").warning)
        XCTAssertEqual(Snapshot(processes:[2:"games.exe",3:"endfield.exe"]).gamePID,3)
    }
    func testWindowsLogHistoryAndStaleness() throws {
        let b = Field(.bilibili,at:dir)
        let folder = b.standardFolder.appendingPathComponent("games/Arknights Endfield")
        let logs = b.local.deletingLastPathComponent().appendingPathComponent("folder/logs")
        for d in [folder,logs,b.local] { try FileManager.default.createDirectory(at:d,withIntermediateDirectories:true) }
        try Data().write(to:b.standardFolder.appendingPathComponent("Launcher.exe"))
        try Data().write(to:folder.appendingPathComponent("Endfield.exe"))
        let text = ["1.5.3","1.7.2"].map { "strChannel:2, strGameVersion:\($0), strGameAppCode:6LL0KJuqHBVz33WK" }.joined(separator:"\r\n")
        try Data(text.utf8).write(to:logs.appendingPathComponent("games.log"))
        XCTAssertEqual(b.localVersion,"1.7.2")
        try Data("D3D11:".utf8).write(to:b.player)
        XCTAssertEqual(b.report(since:Date().addingTimeInterval(60)).api,tr(.waiting))
    }
    func testProxyAndVersionValidation() throws {
        XCTAssertEqual(try Transfer().proxy,"")
        XCTAssertNoThrow(try Transfer("http://127.0.0.1:7897"))
        XCTAssertNoThrow(try Transfer("socks5h://localhost:1080"))
        for value in ["http://host:65536","socks5h://abc:0","https://host","http://user:pwd@host:123","file:///tmp"] {
            XCTAssertThrowsError(try Transfer(value))
        }
        XCTAssertTrue(Transfer.version("1.7.2"))
        XCTAssertFalse(Transfer.version("../1.7.2"))
        XCTAssertFalse(Transfer.version("1.7.2\n"))
    }
    func testChecksumsAndOrigin() throws {
        let file = dir.appendingPathComponent("file")
        let original = Data("abc".utf8)
        try original.write(to:file)
        XCTAssertEqual(try Field.hash(file),"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        XCTAssertThrowsError(try Field(.official,at:dir).install(file))
        let item = Transfer.Part(url:URL(string:"https://beyond.hycdn.cn/6LL0KJuqHBVz33WK/1.7/update/1/1/Windows/a/b.zip.001")!,md5:"900150983cd24fb0d6963f7d28e17f72",package_size:"3")
        try item.validate(.official)
        XCTAssertThrowsError(try item.validate(.bilibili))
        XCTAssertTrue(try Transfer.matches(item,at:file))
        try Data("ab".utf8).write(to:file)
        XCTAssertFalse(try Transfer.matches(item,at:file))
        try original.write(to:file)
        XCTAssertTrue(try Transfer.matches(item,at:file))
        XCTAssertThrowsError(try Transfer().fetch(URL(string:"https://example.org/")!,to:file))
    }
}

extension FieldTests {
    func testPrereleaseUpdateRules() throws {
        let name = "QuartzField-0.1.0-beta.10-arm64.dmg"
        let official = URL(string:"https://github.com/LaokeQwQ/QuartzField/releases/download/v0.1.0-beta.10/"+name)!
        let asset = Transfer.Release.Asset(name:name,digest:"sha256:"+String(repeating:"a",count:64),browser_download_url:official)
        let item = Transfer.Release(tag_name:"v0.1.0-beta.10",assets:[asset],draft:false)
        XCTAssertNotNil(try Transfer.updateAsset([item],installed:"0.1.0-beta.2"))
        XCTAssertNil(try Transfer.updateAsset([item],installed:"0.1.0"))
        XCTAssertNil(try Transfer.updateAsset([item],installed:"0.1.0-beta.10"))
        let wrong = Transfer.Release.Asset(name:name,digest:asset.digest,browser_download_url:Field.archive)
        let bad = Transfer.Release(tag_name:item.tag_name,assets:[wrong],draft:false)
        XCTAssertThrowsError(try Transfer.updateAsset([bad],installed:"0.0.9"))
        let stable = Transfer.Release.Asset(name:"QuartzField-0.1.0-arm64.dmg",digest:asset.digest,browser_download_url:URL(string:"https://github.com/LaokeQwQ/QuartzField/releases/download/v0.1.0/QuartzField-0.1.0-arm64.dmg")!)
        XCTAssertNotNil(try Transfer.updateAsset([Transfer.Release(tag_name:"v0.1.0",assets:[stable],draft:false)],installed:"0.1.0-beta.10"))
    }
}
