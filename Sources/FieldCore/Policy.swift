import Foundation
import CryptoKit

public enum VulkanProfile: String, Sendable, CaseIterable {
    case conservative, standard, asynchronous
    public var title: String {
        switch self {
        case .conservative: return tr(.conservative)
        case .standard: return tr(.standard)
        case .asynchronous: return tr(.asynchronous)
        }
    }
    public func configure(_ env: inout [String:String]) {
        // Keep descriptor layout and driver unchanged when comparing queue modes.
        env["MVK_CONFIG_USE_METAL_ARGUMENT_BUFFERS"] = "1"
        env["MVK_CONFIG_FAST_MATH_ENABLED"] = self == .conservative ? "0" : "2"
        env["MVK_CONFIG_SYNCHRONOUS_QUEUE_SUBMITS"] = self == .asynchronous ? "0" : "1"
    }
}

public struct Policy: Decodable, Sendable, Equatable {
    public struct Launcher: Decodable, Sendable, Equatable {
        public let version, launcher, games, archive: String
    }
    struct GameBuild: Decodable, Sendable, Equatable {
        let listMD5, executableSHA256: String
    }
    let gameBuilds: [String:[String:GameBuild]]?
    struct Signed: Codable { let payload,signature: Data }
    public let revision: Int
    let schema:Int
    let runtime, archiveSHA256:String
    let files:[String:String]
    let launchers:[String:Launcher]
    let disabledChannels,disabledProfiles:[String]
    static let publicKey = "++6jHksxh9bNKHer/Ih8/TLiu/cA2SIzC5eoUxjz5II="
    static let components:Set<String> = [
        "bin/wine","bin/wineserver","lib/libMoltenVK.dylib","lib/wine/aarch64-unix/ntdll.so",
        "lib/wine/aarch64-unix/winemac.so","lib/wine/aarch64-unix/winevulkan.so","lib/wine/aarch64-windows/xtajit64.dll"
    ]
    public static func verify(_ bytes:Data) throws -> Policy {
        try verify(bytes,publicKey:Data(base64Encoded:publicKey) ?? Data())
    }
    static func verify(_ bytes:Data,publicKey:Data) throws -> Policy {
        guard bytes.count < 65536, let doc = try? JSONDecoder().decode(Signed.self,from:bytes),
              let key = try? Curve25519.Signing.PublicKey(rawRepresentation:publicKey),
              key.isValidSignature(doc.signature,for:doc.payload),
              let p = try? JSONDecoder().decode(Self.self,from:doc.payload),
              p.schema == 1, p.revision > 0, p.runtime == Field.runtimeID, p.archiveSHA256 == Field.digest,
              Set(p.files.keys) == components, Set(p.launchers.keys) == Set(Channel.allCases.map(\.rawValue)),
              p.disabledChannels.allSatisfy({ Channel(rawValue:$0) != nil }),
              p.disabledProfiles.allSatisfy({ VulkanProfile(rawValue:$0) != nil }),
              p.launchers.values.allSatisfy({ Transfer.version($0.version) })
        else { throw Problem(tr(.badSignature)) }
        let builds = (p.gameBuilds ?? [:]).values.flatMap { Array($0.values) }
        guard builds.allSatisfy({ $0.listMD5.utf8.count == 32 && $0.listMD5.allSatisfy(\.isHexDigit) }) else {
            throw Problem(tr(.badSignature))
        }
        let hashes = builds.map(\.executableSHA256) + Array(p.files.values) + p.launchers.values.flatMap { [$0.launcher,$0.games,$0.archive] }
        guard hashes.allSatisfy({ $0.utf8.count == 64 && $0.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) } })
        else { throw Problem(tr(.badSignature)) }
        return p
    }
    public static func bundled() throws -> Policy {
        let source: URL
        if let file = Bundle.main.url(forResource:"policy",withExtension:"json") {
            source = file
        } else {
            #if DEBUG
            source = URL(fileURLWithPath:FileManager.default.currentDirectoryPath)
                .appendingPathComponent("edge/public/v2/policy.json")
            #else
            throw Problem(tr(.unknown))
            #endif
        }
        return try verify(Data(contentsOf:source))
    }
    func validateRevision(after other:Policy) throws {
        guard self == other || revision > other.revision else { throw Problem(tr(.badSignature)) }
    }
    public func allow(_ channel:Channel,profile:VulkanProfile) throws {
        guard !disabledChannels.contains(channel.rawValue), !disabledProfiles.contains(profile.rawValue)
        else { throw Problem(tr(.blocked)) }
    }
    func record(_ channel:Channel) throws -> Launcher {
        guard let record = launchers[channel.rawValue] else { throw Problem(tr(.badSignature)) }
        return record
    }
    public func checkRuntime(_ root:URL) throws {
        let base = root.resolvingSymlinksInPath().standardizedFileURL.path
        for (path,digest) in files {
            let file = root.appendingPathComponent(path)
            guard file.resolvingSymlinksInPath().path == base + "/" + path,
                  (try? Field.hash(file)) == digest else { throw Problem(tr(.badRuntime)) }
        }
    }
}

public struct PolicyResult: Sendable {
    public let policy:Policy
    public let online:Bool
    public var label:String { tr(online ? .signed : .offline,policy.revision) }
}

// The signed policy contains data only. No URLs, commands or environment variables come from it.
public enum PolicyStore {
    private static let lock = NSLock()
    private static let urls = [
        "https://quartzfield-releases.coqimax.workers.dev/v2/policy.json",
        "https://raw.githubusercontent.com/LaokeQwQ/QuartzField/main/edge/public/v2/policy.json"
    ].compactMap(URL.init(string:))
    public static func resolve(_ net:Transfer,root:URL = Field.home) throws -> PolicyResult {
        try resolve(baseline:Policy.bundled(),root:root,urls:urls) { url in
            let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            defer { try? FileManager.default.removeItem(at:tmp) }
            try net.fetch(url,to:tmp,timeout:4,limit:65535)
            return try Data(contentsOf:tmp)
        }
    }
    static func resolve(baseline:Policy,root:URL,urls:[URL],fetch:(URL)throws->Data) throws -> PolicyResult {
        lock.lock(); defer { lock.unlock() }
        let cache = root.appendingPathComponent("Policies/"+Field.runtimeID+".json")
        var current = baseline
        var invalid = false
        if FileManager.default.fileExists(atPath:cache.path) {
            do {
                let old = try Policy.verify(Data(contentsOf:cache))
                if old.revision >= current.revision {
                    try old.validateRevision(after:current)
                    current = old
                }
            } catch { invalid = true }
        }
        for url in urls {
            guard let bytes = try? fetch(url) else { continue }
            guard let next = try? Policy.verify(bytes), (try? next.validateRevision(after:current)) != nil else {
                invalid = true
                continue
            }
            if next != current || invalid || !FileManager.default.fileExists(atPath:cache.path) {
                try FileManager.default.createDirectory(at:cache.deletingLastPathComponent(),withIntermediateDirectories:true)
                try bytes.write(to:cache,options:.atomic)
            }
            return PolicyResult(policy:next,online:true)
        }
        if invalid { throw Problem(tr(.badSignature)) }
        return PolicyResult(policy:current,online:false)
    }
}
