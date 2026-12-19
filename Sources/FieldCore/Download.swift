import Foundation
import CryptoKit
import Darwin

public struct Transfer: Sendable {
    public let proxy: String
    public init(_ proxy: String = "") throws {
        if !proxy.isEmpty {
            guard proxy.range(of: #"^(http|socks5h)://[A-Za-z0-9.-]+:[0-9]{1,5}$"#, options:.regularExpression) != nil,
                  let port = URL(string:proxy)?.port, (1...65535).contains(port) else {
                throw Problem(tr(.proxyFormat))
            }
        }
        self.proxy = proxy
    }

    // Pass transient URLs on stdin. Never put them in ps, a task history, or log files.
    public func fetch(_ url: URL, to output: URL, body: Data? = nil, resume: Bool = false,
                      timeout: Int = 3600, limit: Int64 = 2_147_483_648) throws {
        try Task.checkCancellation()
        guard url.scheme == "https", url.user == nil, url.password == nil, url.port == nil,
              let host = url.host, ["launcher.hypergryph.com","beyond.hycdn.cn","launcher-sign.hycdn.cn",
              "github.com","raw.githubusercontent.com","api.github.com","quartzfield-releases.coqimax.workers.dev","hg-utils-public.hycdn.cn"].contains(host),
              !url.absoluteString.contains(where: { $0 == "\"" || $0 == "\\" || $0.isNewline }),
              (try? output.resourceValues(forKeys:[.isSymbolicLinkKey]).isSymbolicLink) != true
        else { throw Problem(tr(.badDestination)) }
        let p = Process(), input = Pipe()
        p.executableURL = URL(fileURLWithPath:"/usr/bin/curl")
        var args = ["-q","-fsS","--proto","=https","--proto-redir","=https","--max-time",String(timeout),
                    "--connect-timeout","10","--speed-limit","1024","--speed-time","45","--max-filesize",String(limit),
                    "--proxy",proxy,"--output",output.path,"--config","-"]
        if host == "github.com" { args += ["--location","--max-redirs","5"] }
        if resume { args += ["--continue-at","-"] }
        if let body { args += ["-H","Content-Type: application/json","--data-binary",String(decoding:body,as:UTF8.self)] }
        p.arguments = args
        p.environment = ["PATH":"/usr/bin:/bin"]
        p.standardInput = input
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try p.run()
        try input.fileHandleForWriting.write(contentsOf: Data("url = \"\(url.absoluteString)\"\n".utf8))
        try input.fileHandleForWriting.close()
        while p.isRunning {
            if Task.isCancelled { p.terminate(); p.waitUntilExit(); throw CancellationError() }
            Thread.sleep(forTimeInterval:0.1)
        }
        guard p.terminationStatus == 0 else { throw Problem(tr(.networkError, host, p.terminationStatus)) }
    }
    func json<T: Decodable>(_ url: URL, body: Data? = nil, timeout: Int = 16) throws -> T {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tmp) }
        try fetch(url,to:tmp,body:body,timeout:timeout,limit:4_194_304)
        return try JSONDecoder().decode(T.self,from:Data(contentsOf:tmp))
    }
    public struct Catalog: Decodable, Sendable {
        public let channel: String, launcher: String, game: String
        public let bytes: Int64
    }
    public func catalog(_ c: Channel) throws -> Catalog {
        let value: Catalog = try json(URL(string:"https://quartzfield-releases.coqimax.workers.dev/v1/"+c.rawValue)!,timeout:8)
        guard value.channel == c.rawValue, Self.version(value.game), Self.version(value.launcher) else { throw Problem(tr(.inconsistent)) }
        return value
    }
    public static func version(_ v: String) -> Bool {
        v.range(of:#"^[0-9]{1,5}\.[0-9]{1,5}\.[0-9]{1,5}$"#,options:.regularExpression) != nil && !v.contains(where:\.isNewline)
    }
    public struct Part: Decodable, Sendable {
        public let url: URL
        public let md5: String, package_size: String
        public var bytes: Int64 { Int64(package_size) ?? 0 }
        var name: String { url.lastPathComponent }
        public func validate(_ channel: Channel) throws {
            let path = channel == .official ? "/update/1/1/Windows/" : "/update/2/2/Windows/"
            guard url.scheme == "https", url.host == "beyond.hycdn.cn",url.path.hasPrefix("/6LL0KJuqHBVz33WK/"),
                  url.path.contains(path), (1...2_147_483_648).contains(bytes),
                  name.range(of:#"^[A-Za-z0-9_.-]+\.zip\.[0-9]{3,4}$"#,options:.regularExpression) != nil,
                  md5.range(of:"^[0-9a-fA-F]{32}$",options:.regularExpression) != nil else { throw Problem(tr(.partInvalid)) }
        }
    }
    struct Group: Decodable { let packs: [Part]?, patches: [Part]?, game_files_md5:String? }
    struct Response: Decodable {
        struct Entry: Decodable {
            struct Game: Decodable { let version:String, request_version:String, action:Int, pkg:Group?, patch:Group? }
            let get_latest_game_rsp: Game
        }
        let proxy_rsps: [Entry]
    }
    public struct Plan: Sendable, Identifiable {
        public var id: String { channel.rawValue + from + version }
        public let channel: Channel
        public let version: String, from: String
        public let delta: Bool
        public let parts: [Part]
        public var bytes:Int64 { parts.reduce(0){ $0 + $1.bytes } }
        public var summary: String {
            if parts.isEmpty { return tr(.current,version) }
            let size = ByteCountFormatter.string(fromByteCount:bytes,countStyle:.file)
            return tr(.summary, tr(delta ? .delta : .full), version, parts.count, size)
        }
    }
    func gameInfo(_ channel: Channel, local: String) throws -> Response.Entry.Game {
        guard Self.version(local) else { throw Problem(tr(.badVersion)) }
        let c = channel == .official ? "1" : "2"
        let req = ["appcode":"6LL0KJuqHBVz33WK","version":local,"channel":c,"sub_channel":c,"launcher_appcode":"abYeZZ16BPluCFyT"]
        let entry:[String:Any] = ["kind":"get_latest_game","get_latest_game_req":req]
        let body = try JSONSerialization.data(withJSONObject:["seq":"5","proxy_reqs":[entry]] as [String:Any])
        let response: Response = try json(URL(string:"https://launcher.hypergryph.com/api/proxy/batch_proxy")!,body:body)
        guard let g = response.proxy_rsps.first?.get_latest_game_rsp, g.request_version == local,
              Self.version(g.version) else { throw Problem(tr(.badMetadata)) }
        return g
    }
    public func plan(_ channel: Channel, local: String) throws -> Plan {
        let g = try gameInfo(channel,local:local)
        let delta = !(g.patch?.patches?.isEmpty ?? true)
        let parts = delta ? (g.patch?.patches ?? []) : (g.pkg?.packs ?? [])
        guard (g.action == 0 && local == g.version && parts.isEmpty) ||
                (g.action == 1 && !parts.isEmpty && parts.count <= 256) else { throw Problem(tr(.checkGame)) }
        for part in parts { try part.validate(channel) }
        guard Set(parts.map(\.name)).count == parts.count else { throw Problem(tr(.duplicate)) }
        return Plan(channel:channel,version:g.version,from:local,delta:delta,parts:parts)
    }

    public static func matches(_ item: Part, at url: URL) throws -> Bool {
        var statInfo = stat()
        guard lstat(url.path,&statInfo) == 0, (statInfo.st_mode & S_IFMT) == S_IFREG,
              statInfo.st_size == item.bytes else { return false }
        let handle = try FileHandle(forReadingFrom:url)
        defer { try? handle.close() }
        // MD5 is the publisher's transfer checksum. It never authenticates an executable.
        var hash = Insecure.MD5()
        while let b = try handle.read(upToCount:1<<20), !b.isEmpty {
            try Task.checkCancellation()
            hash.update(data:b)
        }
        return hash.finalize().map{String(format:"%02x",$0)}.joined() == item.md5.lowercased()
    }
    func part(_ item: Part, in folder: URL) throws {
        let final = folder.appendingPathComponent(item.name)
        if try Self.matches(item,at:final) { return }
        let partial = final.appendingPathExtension("partial")
        for attempt in 0..<3 {
            try Task.checkCancellation()
            do {
                if try !Self.matches(item,at:partial) {
                    var info = stat()
                    let size = lstat(partial.path,&info) == 0 ? info.st_size : 0
                    if size >= item.bytes || attempt == 2 { try? FileManager.default.removeItem(at:partial) }
                    try fetch(item.url,to:partial,resume:true,limit:item.bytes)
                }
                guard try Self.matches(item,at:partial) else {
                    try? FileManager.default.removeItem(at:partial)
                    throw Problem(tr(.badPart))
                }
                guard rename(partial.path, final.path) == 0 else { throw Problem(tr(.saveFailed)) }
                return
            } catch { if attempt == 2 || Task.isCancelled { throw error } }
        }
    }
    public func download(_ plan: Plan, root: URL, workers: Int,
                         progress: @escaping @Sendable (Int,Int)->Void) async throws -> URL {
        let fm = FileManager.default
        let folder = root.appendingPathComponent("Downloads/\(plan.channel.rawValue)/\(plan.from)-\(plan.version)")
        try fm.createDirectory(at:folder,withIntermediateDirectories:true)
        let lock = open(folder.path,O_RDONLY)
        guard lock >= 0 else { throw Problem(tr(.noDirectory)) }
        defer { close(lock) }
        guard flock(lock, LOCK_EX|LOCK_NB) == 0 else { throw Problem(tr(.inProgress)) }
        let used = plan.parts.reduce(Int64(0)) { sum,item in
            let f = folder.appendingPathComponent(item.name)
            let bytes = [f,f.appendingPathExtension("partial")].compactMap { try? $0.resourceValues(forKeys:[.fileSizeKey]).fileSize }.max() ?? 0
            return sum + min(item.bytes,Int64(bytes))
        }
        let free = try folder.resourceValues(forKeys:[.volumeAvailableCapacityKey]).volumeAvailableCapacity ?? 0
        guard Int64(free) >= plan.bytes-used+2_147_483_648 else { throw Problem(tr(.noSpace)) }
        try await withThrowingTaskGroup(of:Void.self) { group in
            var iterator = plan.parts.makeIterator(), count = 0
            for _ in 0..<max(1,min(workers,6)) {
                if let item = iterator.next() { group.addTask { try part(item,in:folder) } }
            }
            while let _ = try await group.next() {
                count += 1; progress(count,plan.parts.count)
                if let item = iterator.next() { group.addTask { try part(item,in:folder) } }
            }
        }
        return folder
    }
}
