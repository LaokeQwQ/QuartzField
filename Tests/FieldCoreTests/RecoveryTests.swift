import Foundation
import XCTest
@testable import FieldCore

final class RecoveryTests:XCTestCase {
    private var root:URL!
    override func setUpWithError() throws {
        root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
    }
    override func tearDownWithError() throws {try FileManager.default.removeItem(at:root)}

    func testServiceOutputIsNotAttestation() {
        XCTAssertEqual(ServiceState.parse("SERVICE_NAME: AntiCheatExpert Protection\r\n STATE : 1  STOPPED\r\n WIN32_EXIT_CODE : 1077"),.stopped)
        XCTAssertEqual(ServiceState.parse(" STATE : 4 RUNNING"),.active)
        XCTAssertEqual(ServiceState.parse("STATE : 2 START_PENDING"),.pending)
        XCTAssertEqual(ServiceState.parse("SERVICE_EXIT_CODE : 4"),.unknown)
        XCTAssertEqual(ServiceState.parse(""),.unknown)
    }

    func testGPUFailureIsSessionScoped() {
        let lost="[mvk-error] VK_ERROR_OUT_OF_DEVICE_MEMORY: Lost VkDevice after MTLCommandBuffer execution failed (code 3): Caused GPU Address Fault Error"
        XCTAssertEqual(GraphicsFailure.detect(lost),.address)
        XCTAssertEqual(GraphicsFailure.detect("VK_ERROR_DEVICE_LOST"),.lost)
        XCTAssertNil(GraphicsFailure.detect(lost+"\nmsync: bootstrapped mach port\nCreated 3 swapchain images"))
        XCTAssertNil(GraphicsFailure.detect("VK_ERROR_OUT_OF_DEVICE_MEMORY"))
    }
    func testConsoleSessionCheck() {
        XCTAssertTrue(LaunchGuard.sessionActive(["kCGSSessionOnConsoleKey":true]))
        XCTAssertTrue(LaunchGuard.sessionActive(["kCGSessionOnConsoleKey":true]))
        XCTAssertFalse(LaunchGuard.sessionActive(["kCGSSessionOnConsoleKey":true,"CGSSessionScreenIsLocked":true]))
        XCTAssertFalse(LaunchGuard.sessionActive(["kCGSSessionOnConsoleKey":false]))
        XCTAssertFalse(LaunchGuard.sessionActive([:]))
    }
    func testOnlyHighConfidenceStartText() {
        for name in ["开始游戏","开始 游戏","Start Game"] {
            XCTAssertTrue(LaunchGuard.isStart(name,confidence:0.96))
        }
        for name in ["更新游戏","下载游戏","登录","开始游戏确认","Start","立即修复","Install",""] {
            XCTAssertFalse(LaunchGuard.isStart(name,confidence:1))
        }
        XCTAssertFalse(LaunchGuard.isStart("开始游戏",confidence:0.3))
    }
    func testRecoverableCache() throws {
        let f=Field(.bilibili,at:root),fm=FileManager.default
        try fm.createDirectory(at:f.local,withIntermediateDirectories:true)
        let data=Data("pipeline".utf8)
        try data.write(to:f.cache)
        try f.resetCache()
        XCTAssertFalse(fm.fileExists(atPath:f.cache.path))
        let files=try fm.contentsOfDirectory(at:root.appendingPathComponent("Recovery/bilibili"),includingPropertiesForKeys:nil)
        XCTAssertEqual(files.count,1)
        XCTAssertEqual(try Data(contentsOf:files[0]),data)
        try fm.createSymbolicLink(at:f.cache,withDestinationURL:files[0])
        XCTAssertThrowsError(try f.resetCache())
    }

    func testOfficialIndexAndLocalFiles() throws {
        let data=archive(["game.bin","folder/other.bin"])
        let index=try OfficialDirectory(data,archiveSize:Int64(data.count))
        let file=root.appendingPathComponent("game.bin")
        try Data("abc".utf8).write(to:file)
        var status=try index.compare(in:root) {_,_ in }
        XCTAssertEqual(status.missing,1)
        XCTAssertEqual(status.different,0)
        try Data("abc".utf8).write(to:file)
        try FileManager.default.createDirectory(at:root.appendingPathComponent("folder"),withIntermediateDirectories:true)
        try Data("abd".utf8).write(to:root.appendingPathComponent("folder/other.bin"))
        status=try index.compare(in:root) {_,_ in }
        XCTAssertEqual(status.missing,0)
        XCTAssertEqual(status.different,1)
        XCTAssertFalse(status.healthy)
        try Data("abc".utf8).write(to:root.appendingPathComponent("folder/other.bin"))
        XCTAssertTrue(try index.compare(in:root) {_,_ in }.healthy)
    }
    func testIndex64AndInvalidRecords() throws {
        let data=archive(["abc"],zip64:true)
        XCTAssertEqual(try OfficialDirectory(data,archiveSize:Int64(data.count)).entries.count,1)
        XCTAssertThrowsError(try OfficialDirectory(data,archiveSize:Int64(data.count+1)))
        for names in [["../abc"],["c:/test"],["a//b"],["/etc/x"],["a","A"],["a\\b"],[]] {
            let bytes=archive(names)
            XCTAssertThrowsError(try OfficialDirectory(bytes,archiveSize:Int64(bytes.count)))
        }
        for count in [0,20,22,70] {
            XCTAssertThrowsError(try OfficialDirectory(Data(data.prefix(count)),archiveSize:Int64(count)))
        }
    }
    private func archive(_ names:[String],zip64:Bool=false) -> Data {
        var bytes=Data()
        func add(_ n:Int,_ width:Int=4) {
            for i in 0..<width {bytes.append(UInt8(truncatingIfNeeded:n>>(8*i)))}
        }
        for name in names {
            add(0x02014b50);add(0,12);add(0x352441c2);add(3);add(3)
            add(name.utf8.count,2);add(0,16)
            bytes.append(contentsOf:name.utf8)
        }
        let n=bytes.count
        if zip64 {
            add(0x06064b50);add(44,8);add(0,12);add(names.count,8);add(names.count,8)
            add(n,8);add(0,8);add(0x07064b50);add(0);add(n,8);add(1)
        }
        add(0x06054b50);add(0);add(names.count,2);add(names.count,2);add(n);add(zip64 ? 0xffffffff : 0);add(0,2)
        return bytes
    }
}
