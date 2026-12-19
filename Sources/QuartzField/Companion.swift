import SwiftUI
import AppKit
import FieldCore

let gold = Color(red: 1, green: 0.875, blue: 0.286)
let release = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
struct Emblem: View {
    let name: String
    var body: some View {
        if let url = Bundle.main.url(forResource: name, withExtension: "png"),
           let logo = NSImage(contentsOf: url) {
            Image(nsImage: logo).resizable().interpolation(.high).scaledToFit().accessibilityLabel("QuartzField")
        } else { Image(systemName: "hexagon").resizable().scaledToFit() }
    }
}

struct Badge: View {
    var settings: Bool
    var mark: String
    var state: String
    var body: some View {
        if settings {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    Emblem(name: mark).frame(width: 19, height: 19)
                    Text("QuartzField").font(.system(size: 12, weight: .semibold))
                }
                Text("v" + release).font(.system(size: 10, design: .monospaced))
                HStack(spacing: 4) {
                    Circle().fill(.green).frame(width: 5, height: 5)
                    Text(state).font(.system(size: 11)).lineLimit(1).minimumScaleFactor(0.7)
                }
                Link(destination: Field.repository) {
                    Label("GitHub", systemImage: "arrow.up.right").font(.system(size: 11))
                }.foregroundStyle(gold)
            }.foregroundStyle(.white).frame(width: 104, height: 100)
        } else {
            Emblem(name: mark).frame(width: 34, height: 34)
        }
    }
}

// Only a Games.exe PID confirmed by the prefix marker is eligible. Neither pixel access nor
// accessibility permission is needed. Unknown layouts get the regular native settings page.
@MainActor final class Companion {
    private var panel: NSPanel?
    private var last = ""
    func hide() { panel?.orderOut(nil); last = "" }
    func follow(_ snapshot: Snapshot, mark: String) {
        guard let pid = snapshot.launcherPID, snapshot.gamePID == nil,
              let screen = NSScreen.screens.first,
              let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements], 0) as? [[String:Any]] else {
            hide(); return
        }
        let windows = all.compactMap { info -> (Int,CGRect)? in
            guard info[kCGWindowOwnerPID as String] as? Int32 == pid,
                  let number = info[kCGWindowNumber as String] as? Int,
                  let data = info[kCGWindowBounds as String] as? [String:CGFloat],
                  let x = data["X"], let y = data["Y"], let w = data["Width"], let h = data["Height"],
                  w > 200, h > 100 else { return nil }
            return (number, CGRect(x:x,y:screen.frame.maxY-y-h,width:w,height:h))
        }
        guard let main = windows.first(where: { abs($0.1.width-1312)<2 && abs($0.1.height-754)<2 }),
              let top = windows.first else { hide(); return }
        let settings = abs(top.1.width-785)<2 && abs(top.1.height-450)<2 &&
            abs(top.1.midX-main.1.midX)<4 && abs(top.1.midY-main.1.midY)<4
        guard top.0 == main.0 || settings else { hide(); return }
        let frame = settings ? CGRect(x:top.1.minX+3,y:top.1.minY+14,width:104,height:100)
                             : CGRect(x:main.1.minX+55,y:main.1.minY+62,width:34,height:34)
        let key = "\(top.0)-\(frame)-\(mark)-\(snapshot.status)"
        if last == key && panel?.isVisible == true { return }
        last = key
        let p = panel ?? NSPanel(contentRect: frame, styleMask:[.borderless,.nonactivatingPanel], backing:.buffered, defer:false)
        panel = p
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.ignoresMouseEvents = !settings
        p.hidesOnDeactivate = false
        p.isFloatingPanel = false
        p.level = .normal
        p.collectionBehavior = [.ignoresCycle,.transient]
        p.contentView = NSHostingView(rootView: Badge(settings:settings,mark:mark,state:snapshot.status))
        p.setFrame(frame, display:true)
        p.order(.above, relativeTo:top.0)
    }
}
