import AppKit
import Vision
import ScreenCaptureKit
import ApplicationServices
import FieldCore

/// One bounded action on the publisher's launcher. Never reads the desktop, game or sign-in window.
@MainActor enum LauncherBridge {
    static var permitted:Bool { AXIsProcessTrusted() && CGPreflightScreenCaptureAccess() }

    static func requestPermissions() {
        if !AXIsProcessTrusted() {
            let options=["AXTrustedCheckOptionPrompt":true] as CFDictionary
            _=AXIsProcessTrustedWithOptions(options)
        } else if !CGPreflightScreenCaptureAccess() {
            CGRequestScreenCaptureAccess()
        }
    }

    static func show(_ pid:pid_t) {
        guard let app=NSRunningApplication(processIdentifier:pid) else {return}
        NSApp.yieldActivation(to:app)
        app.unhide()
        app.activate(options:[.activateAllWindows])
    }

    static func unlocked() -> Bool {
        guard let info=CGSessionCopyCurrentDictionary() as? [String:Any],
              info["kCGSessionOnConsoleKey"] as? Bool == true else { return false }
        return info["CGSSessionScreenIsLocked"] as? Bool != true
    }

    static func waitForLauncher(_ field:Field) async -> pid_t? {
        for _ in 0..<50 {
            let s=await snapshot(field)
            if let pid=s.launcherPID { return pid }
            if s.gamePID != nil || Task.isCancelled { return nil }
            try? await Task.sleep(for:.milliseconds(350))
        }
        return nil
    }
    private static func snapshot(_ field:Field) async -> Snapshot {
        await Task.detached { Snapshot(processes:(try? field.processes()) ?? [:]) }.value
    }

    private static func window(_ pid:pid_t) async throws -> SCWindow? {
        let content=try await SCShareableContent.excludingDesktopWindows(true,onScreenWindowsOnly:true)
        let windows=content.windows.filter {
            $0.owningApplication?.processID == pid && $0.frame.width>240 && $0.frame.height>160
        }
        guard windows.count==1,let w=windows.first,
              abs(w.frame.width-1312)<2,abs(w.frame.height-754)<2 else { return nil }
        return w
    }

    // Only the lower right action area is passed to Vision. No images or strings are stored.
    private static func startPoint(_ window:SCWindow) async throws -> CGPoint? {
        let filter=SCContentFilter(desktopIndependentWindow:window)
        let config=SCStreamConfiguration()
        config.showsCursor=false
        config.capturesAudio=false
        config.ignoreShadowsSingleWindow=true
        let roi=CGRect(x:990,y:607,width:246,height:114)
        config.sourceRect=roi
        config.width=492
        config.height=228
        let image=try await SCScreenshotManager.captureImage(contentFilter:filter,configuration:config)
        let request=VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages=["zh-Hans","en-US"]
        request.usesLanguageCorrection=false
        request.customWords=["开始游戏","更新游戏","下载游戏"]
        try VNImageRequestHandler(cgImage:image).perform([request])
        let labels=(request.results ?? []).compactMap { r -> CGPoint? in
            guard let best=r.topCandidates(1).first,
                  LaunchGuard.isStart(best.string,confidence:best.confidence) else { return nil }
            return CGPoint(x:roi.minX+r.boundingBox.midX*roi.width,y:roi.maxY-r.boundingBox.midY*roi.height)
        }
        guard labels.count==1,let p=labels.first,CGRect(x:1040,y:625,width:135,height:53).contains(p) else {return nil}
        return CGPoint(x:p.x+window.frame.minX,y:p.y+window.frame.minY)
    }

    static func run(_ f:Field, pid:pid_t, policy:Policy) async -> String {
        guard let app=NSRunningApplication(processIdentifier:pid),let bundle=app.bundleURL,
              bundle.standardizedFileURL.path.hasPrefix(f.prefix.path+"/.finewine-apps/") else {return tr(.manualStart)}
        guard unlocked() else {return tr(.manualStart)}
        show(pid)
        guard permitted else {return tr(.clickAccess)}
        do {
            var previous:CGPoint?
            for _ in 0..<25 {
                try await Task.sleep(for:.milliseconds(600))
                let current=await snapshot(f)
                if current.gamePID != nil {app.hide();return ""}
                guard current.launcherPID==pid,!app.isTerminated,unlocked() else {return tr(.manualStart)}
                guard app.isActive,let w=try await window(pid),let point=try await startPoint(w) else {
                    previous=nil
                    continue
                }
                guard let last=previous, hypot(last.x-point.x,last.y-point.y)<4 else {
                    previous=point
                    continue
                }
                let verified=try await Task.detached {
                    try f.checkLauncher(policy)
                    return try f.launcherBelongsToChannel(pid:pid,policy:policy)
                }.value
                guard verified else {return tr(.manualStart)}
                let fresh=await snapshot(f)
                guard fresh.gamePID==nil,fresh.launcherPID==pid,app.isActive,unlocked(),permitted,
                      let front=try await window(pid),front.windowID==w.windowID,front.frame==w.frame,
                      let lastPoint=try await startPoint(front),hypot(lastPoint.x-point.x,lastPoint.y-point.y)<4,
                      app.isActive,unlocked(),
                      let down=CGEvent(mouseEventSource:nil,mouseType:.leftMouseDown,mouseCursorPosition:point,mouseButton:.left),
                      let up=CGEvent(mouseEventSource:nil,mouseType:.leftMouseUp,mouseCursorPosition:point,mouseButton:.left)
                else {return tr(.manualStart)}
                try Task.checkCancellation()
                down.postToPid(pid)
                up.postToPid(pid)
                for _ in 0..<40 {
                    try await Task.sleep(for:.milliseconds(500))
                    let after=await snapshot(f)
                    if after.gamePID != nil {
                        if !app.isTerminated {app.hide()}
                        return ""
                    }
                    if after.launcherPID != pid { break }
                }
                break
            }
        } catch {return tr(.manualStart)}
        return tr(.manualStart)
    }
}
