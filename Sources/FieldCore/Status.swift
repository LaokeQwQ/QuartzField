import Foundation

public struct RenderReport: Equatable, Sendable {
    public var api = "等待游戏日志"
    public var surfaces = 0
    public var warning: String?
    public init(_ text: String = "") {
        var sawPSO = false, created = false
        for line in text.lowercased().split(whereSeparator: \.isNewline) {
            if line.contains("vulkan pso:") { sawPSO = true }
            if line.contains("hgcreateswapchain: actual swapchain image count=") { created = true }
            if line.contains("[vulkan init] physical device") { api = "Vulkan · 已枚举设备" }
            if line.contains("attempt:"), line.contains("usewidecolorcolorspace:") { surfaces += 1 }
            if line.contains("direct3d 11.0") || line.hasPrefix("d3d11:") { api = "Direct3D 11" }
            if line.contains("direct3d 12.0") || line.hasPrefix("d3d12:") { api = "Direct3D 12" }
            if line.contains("vk_error_device_lost") { warning = "Vulkan 设备丢失" }
            if line.contains("incompatible header") { warning = "管线缓存不兼容" }
        }
        if !api.hasPrefix("Direct3D") && created && (sawPSO || surfaces > 0) { api = "Vulkan · 已创建交换链" }
        else if api.hasPrefix("Vulkan"), surfaces > 0 { api = "Vulkan · 已请求显示" }
    }
}

public struct Snapshot: Sendable {
    public var processes: [Int32:String]
    public var report: RenderReport
    public var gamePID: Int32? { processes.first(where: { $0.value == "endfield.exe" })?.key }
    public var launcherPID: Int32? { processes.first(where: { $0.value == "games.exe" })?.key }
    public var status: String {
        if gamePID != nil { return "游戏运行中" }
        if launcherPID != nil { return "启动器运行中" }
        if processes.values.contains("updater.exe") { return "启动器更新中" }
        return processes.isEmpty ? "未运行" : "运行时已启动"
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
