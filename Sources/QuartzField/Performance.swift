import AppKit
import IOKit
import SwiftUI
import FieldCore

struct Performance:Equatable,Sendable {
    var gpu:Int?
    var resident:UInt64?
    var memoryText:String { resident.map { String(format:"%.1f GiB",Double($0)/1073741824) } ?? "—" }
    var gpuText:String { gpu.map { "\($0)%" } ?? "—" }

    static func read(pid:pid_t) -> Self {
        var result=Self()
        var task=proc_taskinfo()
        let size=Int32(MemoryLayout.size(ofValue:task))
        if proc_pidinfo(pid,PROC_PIDTASKINFO,0,&task,size)==size { result.resident=task.pti_resident_size }
        let service=IOServiceGetMatchingService(kIOMainPortDefault,IOServiceMatching("IOAccelerator"))
        if service != 0 {
            defer {IOObjectRelease(service)}
            if let stats=IORegistryEntryCreateCFProperty(service,"PerformanceStatistics" as CFString,kCFAllocatorDefault,0)?.takeRetainedValue() as? [String:Any],
               let percent=stats["Device Utilization %"] as? Int,(0...100).contains(percent) {
                result.gpu=percent
            }
        }
        return result
    }
}

@MainActor final class PerformancePanel {
    private var panel:NSPanel?
    func hide() { if panel?.isVisible==true {panel?.orderOut(nil)} }
    func update(_ metrics:Performance, pid:pid_t?, enabled:Bool, fault:Bool) {
        guard enabled,let pid,NSWorkspace.shared.frontmostApplication?.processIdentifier==pid,
              let reference=NSScreen.screens.first,LauncherBridge.unlocked(),
              let list=CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements],0) as? [[String:Any]],
              let bounds=list.compactMap({ item -> CGRect? in
                  guard (item["kCGWindowOwnerPID"] as? Int32)==pid,
                        let b=item["kCGWindowBounds"] as? [String:CGFloat],
                        let x=b["X"],let y=b["Y"],let w=b["Width"],let h=b["Height"],w>550,h>300 else { return nil }
                  return CGRect(x:x,y:reference.frame.maxY-y-h,width:w,height:h)
              }).first else { hide();return }
        let frame=CGRect(x:bounds.maxX-242,y:bounds.maxY-118,width:222,height:32)
        let p=panel ?? NSPanel(contentRect:frame,styleMask:[.nonactivatingPanel,.borderless],backing:.buffered,defer:false)
        if panel==nil {
            p.isOpaque=false
            p.backgroundColor = .clear
            p.hasShadow=false
            p.ignoresMouseEvents=true
            p.hidesOnDeactivate=false
            p.level = .floating
            p.collectionBehavior=[.transient,.ignoresCycle,.fullScreenAuxiliary]
            panel=p
        }
        let label=fault ? tr(.lost) : "GPU  \(metrics.gpuText)   ·   RSS  \(metrics.memoryText)"
        if p.title != label {
            p.title=label
            p.contentView=NSHostingView(rootView:
                HStack(spacing:9) {
                    Circle().fill(fault ? Color.red : gold).frame(width:6,height:6)
                    Text(label).font(.system(size:11,weight:.semibold,design:.monospaced)).foregroundStyle(.white)
                }.frame(width:222,height:32).background(.black.opacity(0.8),in:Capsule()))
        }
        if frame != p.frame {p.setFrame(frame,display:true)}
        if !p.isVisible {p.orderFrontRegardless()}
    }
}
