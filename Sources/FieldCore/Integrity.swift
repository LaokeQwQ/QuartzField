import Foundation
import zlib

public struct IntegrityResult: Sendable, Equatable {
    public let checked: Int
    public let missing: Int
    public let different: Int
    public let bytes: Int64
    public var healthy: Bool { checked > 0 && missing == 0 && different == 0 }
    public var summary: String {
        healthy ? tr(.allMatched,checked,ByteCountFormatter.string(fromByteCount:bytes,countStyle:.file)) :
            tr(.badFiles,missing,different)
    }
}

// Only the central directory is read. No package content is extracted or executed.
struct OfficialDirectory {
    struct Entry: Equatable {
        let path: String
        let bytes: Int64
        let crc: UInt32
    }
    let entries: [Entry]
    static let cap = 16 * 1024 * 1024
    static func invalid() -> Problem { Problem(tr(.badDirectory)) }

    init(_ tail:Data, archiveSize:Int64) throws {
        let data=[UInt8](tail)
        func word(_ offset:Int,_ size:Int) throws -> UInt64 {
            guard offset >= 0,offset <= data.count-size else { throw Self.invalid() }
            var value:UInt64 = 0
            for i in 0..<size { value |= UInt64(data[i+offset]) << (i*8) }
            return value
        }
        func u16(_ offset:Int) throws -> Int { Int(try word(offset,2)) }
        func u32(_ offset:Int) throws -> Int { Int(try word(offset,4)) }
        guard data.count >= 22, data.count <= Self.cap, archiveSize >= Int64(data.count) else { throw Self.invalid() }
        let eocd=data.count-22
        guard try u32(eocd) == 0x06054b50, try u16(eocd+20) == 0,
              try u32(eocd+4) == 0 else { throw Self.invalid() }
        var end=eocd
        var count=try word(eocd+10,2), length=try word(eocd+12,4), offset=try word(eocd+16,4)
        if eocd >= 76, try u32(eocd-20) == 0x07064b50 {
            end=eocd-76
            guard try u32(end) == 0x06064b50, try word(end+4,8) == 44,
                  try word(end+16,8) == 0, try word(eocd-12,8) == UInt64(archiveSize)-98 else { throw Self.invalid() }
            count = try word(end+32,8)
            length = try word(end+40,8)
            offset = try word(end+48,8)
        }
        guard count > 0, count <= 60000, length <= UInt64(end),
              offset == UInt64(archiveSize)-UInt64(data.count-end)-length else { throw Self.invalid() }
        var pos=end-Int(length), files=[Entry](), seen=Set<String>()
        for _ in 0..<count {
            guard pos <= end-46,try u32(pos)==0x02014b50 else { throw Self.invalid() }
            let nameSize=try u16(pos+28), extra=try u16(pos+30), comment=try u16(pos+32)
            let start=pos+46, next=start+nameSize+extra+comment
            guard next <= end, nameSize>0, nameSize<=2048,
                  let name=String(bytes:data[start..<start+nameSize],encoding:.utf8),
                  !name.contains("\\"), !name.contains(":"),!name.contains("\0"),
                  !name.hasPrefix("/"),!name.split(separator:"/").contains(where: { $0==".." || $0=="." })
            else { throw Self.invalid() }
            if !name.hasSuffix("/") {
                guard !name.contains("//"),seen.insert(name.lowercased()).inserted else { throw Self.invalid() }
                var size=try word(pos+24,4)
                if size == 0xffffffff {
                    var x=start+nameSize
                    while x+4 <= start+nameSize+extra {
                        let kind=try u16(x), len=try u16(x+2)
                        guard x+4+len <= start+nameSize+extra else { throw Self.invalid() }
                        if kind==1 && len>=8 { size=try word(x+4,8); break }
                        x += len+4
                    }
                    guard size != 0xffffffff else { throw Self.invalid() }
                }
                guard size <= 128*1024*1024*1024 else { throw Self.invalid() }
                files.append(Entry(path:name,bytes:Int64(size),crc:UInt32(try u32(pos+16))))
            }
            pos=next
        }
        guard pos==end,!files.isEmpty else { throw Self.invalid() }
        entries=files
    }

    func compare(in folder:URL,progress:@Sendable (Int,Int)->Void) throws -> IntegrityResult {
        let base=folder.resolvingSymlinksInPath().standardizedFileURL
        var missing=0, different=0, total:Int64=0
        for (i,entry) in entries.enumerated() {
            try Task.checkCancellation()
            let file=base.appendingPathComponent(entry.path)
            guard file.resolvingSymlinksInPath().path == base.path+"/"+entry.path else { throw Self.invalid() }
            if i%16==0 { progress(i,entries.count) }
            total += entry.bytes
            guard FileManager.default.fileExists(atPath:file.path) else { missing += 1; continue }
            let attr=try file.resourceValues(forKeys:[.fileSizeKey,.isRegularFileKey])
            guard attr.isRegularFile==true,Int64(attr.fileSize ?? -1)==entry.bytes else { different += 1; continue }
            let h=try FileHandle(forReadingFrom:file)
            defer { try? h.close() }
            var crc:uLong=0
            var length:Int64=0
            while let bytes=try h.read(upToCount:1024*1024),!bytes.isEmpty {
                try Task.checkCancellation()
                length += Int64(bytes.count)
                crc=bytes.withUnsafeBytes { crc32(crc,$0.bindMemory(to:UInt8.self).baseAddress,UInt32($0.count)) }
            }
            if length != entry.bytes || UInt32(truncatingIfNeeded:crc) != entry.crc { different += 1 }
        }
        progress(entries.count,entries.count)
        return IntegrityResult(checked:entries.count,missing:missing,different:different,bytes:total)
    }
}

extension Field {
    public func scan(with net:Transfer,progress:@escaping @Sendable (Int,Int)->Void) throws -> IntegrityResult {
        guard let location = gameFolder else { throw Problem(tr(.noGame)) }
        let active = try processes().values
        guard !active.contains(where:{["endfield.exe","updater.exe","patch.exe"].contains($0)}) else {
            throw Problem(tr(.quit))
        }
        let manifest = try net.plan(channel,local:"0.0.0")
        if let v = localVersion, v != manifest.version { throw Problem(tr(.checkGame)) }
        guard !manifest.delta,let last = manifest.parts.last else { throw OfficialDirectory.invalid() }
        let cache=root.appendingPathComponent("Indexes/\(channel.rawValue)/\(manifest.version)-\(last.md5)")
        try FileManager.default.createDirectory(at:cache,withIntermediateDirectories:true)
        try net.part(last,in:cache)
        let url=cache.appendingPathComponent(last.name)
        let handle=try FileHandle(forReadingFrom:url)
        defer { try? handle.close() }
        try handle.seek(toOffset:UInt64(max(0,last.bytes-Int64(OfficialDirectory.cap))))
        let bytes=try handle.readToEnd() ?? Data()
        let directory=try OfficialDirectory(bytes,archiveSize:manifest.bytes)
        guard directory.entries.contains(where:{$0.path=="Endfield.exe"}),
              directory.entries.contains(where:{$0.path=="UnityPlayer.dll"}) else { throw OfficialDirectory.invalid() }
        let result=try directory.compare(in:location,progress:progress)
        guard try !processes().values.contains(where:{["endfield.exe","updater.exe","patch.exe"].contains($0)}) else {
            throw Problem(tr(.busyScan))
        }
        return result
    }
}
