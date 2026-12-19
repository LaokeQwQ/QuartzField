import Foundation

public struct RenderReport: Equatable, Sendable {
    public var api = tr(.waiting)
    public var surfaces = 0
    public var warning: String?
    public var warmup = tr(.pending)
    public init(_ text: String = "") {
        var sawPSO = false, created = false
        for line in text.lowercased().split(whereSeparator: \.isNewline) {
            if line.contains("vulkan pso:") { sawPSO = true }
            if line.contains("enablepsowarmup:1") { warmup = tr(.gameWarm) }
            if line.contains("vulkan pso: cache data not found") { warmup = tr(.cold) }
            if line.contains("hgcreateswapchain: actual swapchain image count=") { created = true }
            if line.contains("[vulkan init] physical device") { api = tr(.enumerated) }
            if line.contains("attempt:"), line.contains("usewidecolorcolorspace:") { surfaces += 1 }
            if line.contains("direct3d 11.0") || line.hasPrefix("d3d11:") { api = "Direct3D 11" }
            if line.contains("direct3d 12.0") || line.hasPrefix("d3d12:") { api = "Direct3D 12" }
            if line.contains("vk_error_device_lost") { warning = tr(.lost) }
            if line.contains("incompatible header") { warning = tr(.incompatible); warmup = tr(.badCache) }
        }
        if !api.hasPrefix("Direct3D") && created && (sawPSO || surfaces > 0) { api = tr(.created) }
        else if api.hasPrefix("Vulkan"), surfaces > 0 { api = tr(.requested) }
    }
}

public struct Snapshot: Sendable {
    public var processes: [Int32:String]
    public var report: RenderReport
    public var gamePID: Int32? { processes.first(where: { $0.value == "endfield.exe" })?.key }
    public var launcherPID: Int32? { processes.first(where: { $0.value == "games.exe" })?.key }
    public var status: String {
        if gamePID != nil { return tr(.playing) }
        if launcherPID != nil { return tr(.running) }
        if processes.values.contains("updater.exe") { return tr(.updating) }
        return processes.isEmpty ? tr(.idle) : tr(.active)
    }
    public init(processes: [Int32:String] = [:], report: RenderReport = RenderReport()) {
        self.processes = processes
        self.report = report
    }
}

extension Field {
    public func report(since date: Date) -> RenderReport {
        guard let modified = try? player.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
              modified >= date.addingTimeInterval(-1), let h = try? FileHandle(forReadingFrom: player) else { return RenderReport() }
        defer { try? h.close() }
        let data = (try? h.read(upToCount: 256 * 1024)) ?? Data()
        return RenderReport(String(decoding: data, as: UTF8.self))
    }
}
