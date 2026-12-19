import Foundation
import XCTest
import CryptoKit
@testable import FieldCore

final class PolicyTests: XCTestCase {
    private var signed: Data {
        get throws {
            let root=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            return try Data(contentsOf:root.appendingPathComponent("edge/public/v2/policy.json"))
        }
    }
    private func fixture(_ changes:[String:Any]) throws -> Policy {
        let base = try JSONDecoder().decode(Policy.Signed.self,from:signed)
        var obj = try XCTUnwrap(JSONSerialization.jsonObject(with:base.payload) as? [String:Any])
        obj.merge(changes) { _,new in new }
        let payload = try JSONSerialization.data(withJSONObject:obj)
        let key = Curve25519.Signing.PrivateKey()
        let bytes = try JSONEncoder().encode(Policy.Signed(payload:payload,signature:key.signature(for:payload)))
        XCTAssertThrowsError(try Policy.verify(bytes))
        return try Policy.verify(bytes, publicKey:key.publicKey.rawRepresentation)
    }
    func testPolicyAuthenticityAndStructure() throws {
        let bytes = try signed
        let doc = try JSONDecoder().decode(Policy.Signed.self,from:bytes)
        let p = try Policy.verify(bytes)
        XCTAssertEqual(p.files.count,7)
        XCTAssertNotEqual(try p.record(.official).games,try p.record(.bilibili).games)
        let edited = Policy.Signed(payload:doc.payload+Data([32]),signature:doc.signature)
        XCTAssertThrowsError(try Policy.verify(JSONEncoder().encode(edited)))
        XCTAssertThrowsError(try Policy.verify(Data(repeating:0,count:65536)))
        XCTAssertThrowsError(try fixture(["files":["../../x":String(repeating:"b",count:64)]]))
        XCTAssertThrowsError(try fixture(["runtime":"other"]))
        XCTAssertThrowsError(try fixture(["disabledChannels":["unknown"]]))
    }
    func testScopedPauseAndRollback() throws {
        let a = try fixture(["revision":2,"disabledChannels":["official"],"disabledProfiles":["asynchronous"]])
        let b = try fixture(["revision":3])
        XCTAssertThrowsError(try a.allow(.official,profile:.conservative))
        XCTAssertThrowsError(try a.allow(.bilibili,profile:.asynchronous))
        XCTAssertNoThrow(try a.allow(.bilibili,profile:.standard))
        XCTAssertNoThrow(try b.allow(.official,profile:.conservative))
        XCTAssertThrowsError(try a.validateRevision(after:b))
        XCTAssertNoThrow(try b.validateRevision(after:a))
        XCTAssertThrowsError(try a.validateRevision(after:fixture(["revision":2])))
    }
    func testOfflineAndMirror() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:tmp) }
        let doc=try signed
        let policy=try Policy.verify(doc)
        let url=URL(string:"https://example.org/")!
        let offline = try PolicyStore.resolve(baseline:policy,root:tmp,urls:[url]) { _ in throw URLError(.notConnectedToInternet) }
        XCTAssertFalse(offline.online)
        XCTAssertThrowsError(try PolicyStore.resolve(baseline:policy,root:tmp,urls:[url]) { _ in Data("{}".utf8) })
        let remote = try PolicyStore.resolve(baseline:policy,root:tmp,urls:[url,url.appendingPathComponent("second")]) { u in
            u == url ? Data("{}".utf8) : doc
        }
        XCTAssertTrue(remote.online)
        let cache = tmp.appendingPathComponent("Policies/"+Field.runtimeID+".json")
        XCTAssertEqual(try Data(contentsOf:cache),doc)
        try Data("{}".utf8).write(to:cache)
        XCTAssertThrowsError(try PolicyStore.resolve(baseline:policy,root:tmp,urls:[]) { _ in doc })
    }
    func testRuntimeChangedOnDisk() throws {
        let tmp=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:tmp) }
        var files=[String:String]()
        for name in Policy.components {
            let url=tmp.appendingPathComponent(name)
            try FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true)
            try Data(name.utf8).write(to:url)
            files[name] = try Field.hash(url)
        }
        let p=try fixture(["files":files])
        try p.checkRuntime(tmp)
        try Data("different".utf8).write(to:tmp.appendingPathComponent("lib/libMoltenVK.dylib"))
        XCTAssertThrowsError(try p.checkRuntime(tmp))
    }
    func testVulkanProfilesAndWarmup() {
        let field = Field(.bilibili)
        let base = field.environment(profile:.conservative)
        let driver = field.environment(profile:.standard)
        let asyncMode = field.environment(profile:.asynchronous)
        XCTAssertEqual(base["MVK_CONFIG_FAST_MATH_ENABLED"],"0")
        XCTAssertEqual(driver["MVK_CONFIG_FAST_MATH_ENABLED"],"2")
        XCTAssertEqual(asyncMode["MVK_CONFIG_SYNCHRONOUS_QUEUE_SUBMITS"],"0")
        XCTAssertEqual(driver["MVK_CONFIG_SYNCHRONOUS_QUEUE_SUBMITS"],"1")
        for e in [base,driver,asyncMode] {
            XCTAssertNil(e["FINEWINE_VULKAN_DRIVER"])
            XCTAssertNil(e["MTL_HUD_ENABLED"])
            XCTAssertEqual(e["MVK_CONFIG_USE_METAL_ARGUMENT_BUFFERS"],"1")
        }
        XCTAssertEqual(RenderReport("enablePsoWarmup:1").warmup,tr(.gameWarm))
        XCTAssertEqual(RenderReport("enablePsoWarmup:1\r\nVulkan PSO: cache data not found").warmup,tr(.cold))
    }
    func testLanguages() {
        XCTAssertEqual(Language.allCases.count,3)
        let re = try! NSRegularExpression(pattern:#"\{[0-9]+\}"#)
        for key in Copy.allCases {
            let sets = Language.allCases.map { lang -> [String] in
                let s = key.text(lang)
                XCTAssertFalse(s.isEmpty)
                return re.matches(in:s,range:NSRange(s.startIndex...,in:s)).map{(s as NSString).substring(with:$0.range)}.sorted()
            }
            XCTAssertEqual(sets[0],sets[1])
            XCTAssertEqual(sets[1],sets[2])
        }
        XCTAssertEqual(Copy.settings.text(.english),"Settings")
        XCTAssertEqual(Copy.settings.text(.chinese),"设置")
        XCTAssertEqual(Copy.settings.text(.japanese),"設定")
        XCTAssertEqual(Copy.progress.text(.english,arguments:["2","3"]),"Verified 2 / 3 parts")
        let err=NSError(domain:"local",code:1,userInfo:[NSLocalizedDescriptionKey:"/private/path"])
        XCTAssertFalse(userMessage(err).contains("private"))
    }
}

extension PolicyTests {
    func testUpdaterRejectsLegacyZip() {
        let tag = "v0.2.0-beta.1", name = "QuartzField-0.2.0-beta.1-arm64.zip"
        let asset = Transfer.Release.Asset(name:name,digest:"sha256:"+String(repeating:"a",count:64),
            browser_download_url:Field.repository.appendingPathComponent("releases/download/\(tag)/\(name)"))
        let r = Transfer.Release(tag_name:tag,assets:[asset],draft:false)
        XCTAssertThrowsError(try Transfer.updateAsset([r],installed:"0.1.0-beta.3"))
    }
}
