import Foundation
import Darwin

/// A process is a cleanup candidate only if both its PID and creation time still match.
public struct ChannelProcess: Equatable, Sendable {
    public let pid: Int32
    let born: UInt64
    public static func current(_ pid: Int32) -> Self? {
        guard pid > 1 else { return nil }
        var meta = proc_bsdinfo()
        let n = Int32(MemoryLayout.size(ofValue: meta))
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &meta, n) == n,
              meta.pbi_uid == getuid() else { return nil }
        return Self(pid: pid, born: meta.pbi_start_tvsec * 1_000_000 + meta.pbi_start_tvusec)
    }
}

public enum ExitTarget: String, Sendable {
    case game = "endfield.exe"
    case helper = "platformprocess.exe"
    case launcher = "games.exe"
}

extension Snapshot {
    public var helperPID: Int32? { processes.first(where: { $0.value == ExitTarget.helper.rawValue })?.key }
    public var maintenance: Bool {
        processes.values.contains { name in
            name.contains("updat") || name.contains("patch") || name.contains("install") ||
                name.contains("setup") || name.contains("repair") || name == "7zg.exe" || name == "7z.exe"
        }
    }
    public func permitsExit(_ target: ExitTarget, pid: Int32) -> Bool {
        guard pid > 1, processes[pid] == target.rawValue, !maintenance,
              processes.values.filter({ $0 == target.rawValue }).count == 1 else { return false }
        if target == .game { return true }
        return gamePID == nil && !processes.values.contains("pcgameplatform.exe") &&
            !processes.values.contains("launcher.exe")
    }
}

/// Observe at least two game-free samples after the game disappears. A new game or update
/// cancels cleanup. Seeing a helper for the first time while idle is never sufficient.
public struct ExitWatch: Sendable {
    private var observed: ChannelProcess?
    private var exitedAt: TimeInterval?
    public init() {}
    public mutating func observe(_ state: Snapshot, helper: ChannelProcess?, now: TimeInterval) -> ChannelProcess? {
        guard !state.maintenance, let helper, helper.pid == state.helperPID else {
            self = Self()
            return nil
        }
        if state.gamePID != nil {
            observed = helper
            exitedAt = nil
            return nil
        }
        guard observed == helper else { self = Self(); return nil }
        guard let last = exitedAt else { exitedAt = now; return nil }
        if now - last > 60 { self = Self(); return nil }
        guard now - last >= 5, state.permitsExit(.helper, pid: helper.pid) else { return nil }
        self = Self()
        return helper
    }
}

extension Field {
    /// Signal just one known executable in this prefix, never the server or its process group.
    public func finish(_ target: ExitTarget, process: ChannelProcess, rules: Policy) throws {
        let pid = process.pid
        guard ChannelProcess.current(pid) == process,
              try Snapshot(processes: processes()).permitsExit(target, pid: pid) else { throw Problem(tr(.changedSession)) }
        try rules.checkRuntime(runtime)
        try checkLauncher(rules)
        let matches: Bool
        switch target {
        case .launcher:
            matches = try launcherBelongsToChannel(pid: pid, policy: rules)
        case .helper, .game:
            guard let folder = gameFolder else { throw Problem(tr(.noGame)) }
            let filename = target == .helper ? "PlatformProcess.exe" : "Endfield.exe"
            matches = try matchesExecutable(pid: pid, file: folder.appendingPathComponent(filename))
        }
        guard matches, try Snapshot(processes: processes()).permitsExit(target, pid: pid),
              ChannelProcess.current(pid) == process else { throw Problem(tr(.changedSession)) }
        guard kill(pid, SIGTERM) == 0 || errno == ESRCH else { throw Problem(tr(.closeFailed)) }
        let deadline = ProcessInfo.processInfo.systemUptime + 4
        while ChannelProcess.current(pid) == process && ProcessInfo.processInfo.systemUptime < deadline {
            Thread.sleep(forTimeInterval: 0.12)
        }
        guard ChannelProcess.current(pid) != process else { throw Problem(tr(.closeFailed)) }
    }
}
