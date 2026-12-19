import Foundation

extension Transfer {
    struct Release: Decodable {
        struct Asset: Decodable { let name: String, digest: String?, browser_download_url: URL }
        let tag_name: String
        let assets: [Asset]
        let draft: Bool
    }

    static func updateAsset(_ releases:[Release], installed:String) throws -> Release.Asset? {
        for release in releases where !release.draft {
            let tag = release.tag_name
            guard tag.range(of:#"^v[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9.-]+)?$"#,options:.regularExpression) != nil else { continue }
            let version = String(tag.dropFirst())
            let core = String(version.prefix(while: { $0 != "-" }))
            let current = String(installed.prefix(while: { $0 != "-" }))
            let order = core.compare(current,options:.numeric)
            guard order == .orderedDescending || (order == .orderedSame && installed.contains("-") &&
                (!version.contains("-") || version.compare(installed,options:.numeric) == .orderedDescending)) else { continue }
            let name = "QuartzField-\(version)-arm64.zip"
            guard let asset = release.assets.first(where: { $0.name == name }),
                  asset.browser_download_url.absoluteString == "https://github.com/LaokeQwQ/QuartzField/releases/download/\(tag)/\(name)",
                  asset.digest?.range(of:"^sha256:[a-f0-9]{64}$",options:.regularExpression) != nil else {
                throw Problem("新版本缺少可核验的安装包。")
            }
            return asset
        }
        return nil
    }
    public func update(installed:String) throws -> String {
        let releases:[Release]
        do {
            releases = try json(URL(string:"https://api.github.com/repos/LaokeQwQ/QuartzField/releases?per_page=10")!,timeout:7)
        } catch {
            releases = try json(URL(string:"https://quartzfield-releases.coqimax.workers.dev/v1/releases")!,timeout:12)
            if releases.isEmpty { throw Problem("暂时无法获取有效的发布清单，请稍后再试。") }
        }
        guard let asset = try Self.updateAsset(releases,installed:installed) else { return "未发现更新的 QuartzField 版本。" }
        let folder = Field.home.appendingPathComponent("Downloads/QuartzField")
        let fm = FileManager.default
        try fm.createDirectory(at:folder,withIntermediateDirectories:true)
        let tmp = folder.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at:tmp) }
        try fetch(asset.browser_download_url,to:tmp,limit:64_000_000)
        guard "sha256:" + (try Field.hash(tmp)) == asset.digest else { throw Problem("QuartzField 更新包校验失败。") }
        let target = folder.appendingPathComponent(asset.name)
        guard rename(tmp.path,target.path) == 0 else { throw Problem("无法保存更新包。") }
        return "已校验并保存至 Downloads/QuartzField/\(asset.name)。请解压后替换应用。"
    }
}
