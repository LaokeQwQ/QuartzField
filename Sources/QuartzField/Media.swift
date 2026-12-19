import SwiftUI
import AVFoundation
import FieldCore

struct Movie: NSViewRepresentable {
    final class Screen: NSView {
        let player = AVQueuePlayer()
        let surface = AVPlayerLayer()
        var loop: AVPlayerLooper?
        init(url: URL) {
            super.init(frame:.zero)
            wantsLayer = true
            layer = surface
            surface.videoGravity = .resize
            surface.player = player
            player.isMuted = true
            loop = AVPlayerLooper(player:player,templateItem:AVPlayerItem(url:url))
            player.play()
        }
        required init?(coder:NSCoder) { nil }
    }
    let url:URL
    func makeNSView(context:Context) -> Screen { Screen(url:url) }
    func updateNSView(_ nsView:Screen,context:Context) {}
    static func dismantleNSView(_ nsView:Screen,coordinator:()) { nsView.player.pause(); nsView.loop?.disableLooping() }
}
enum Artwork {
    static let base = Field.home.appendingPathComponent("Media")
    static let assets = [
        ("webp","49/c5/49c5a0738266c0e7a43532278a523aa1.webp","1af6e8afa5b9befb68b76bdd801329264fc6d0e0d089f5cbdd70e5b84fafbc15"),
        ("mp4","11/ee/11eea5bc5e67604f75ae5d3ff16e703e.mp4","d3f9a40b3b5bc18cfa2408aa74b14d4b690daa96eade449fad094c385e884f44")
    ]
    static func file(_ suffix:String) -> URL? {
        if let u = Bundle.main.url(forResource:"Field",withExtension:suffix) { return u }
        let f = base.appendingPathComponent("Field."+suffix)
        return FileManager.default.fileExists(atPath:f.path) ? f : nil
    }
    static func load(_ proxy:String) throws {
        let net = try Transfer(proxy), fm = FileManager.default
        try fm.createDirectory(at:base,withIntermediateDirectories:true)
        for (ext,sub,hash) in assets {
            if let u = file(ext), (try? Field.hash(u)) == hash { continue }
            let url = URL(string:"https://hg-utils-public.hycdn.cn/hg-utils/prod/eppcsuwqpaueijqk/6LL0KJuqHBVz33WK/"+sub)!
            let target = base.appendingPathComponent("Field."+ext)
            let tmp = base.appendingPathComponent(UUID().uuidString)
            defer { try? fm.removeItem(at:tmp) }
            try net.fetch(url,to:tmp,timeout:90,limit:32_000_000)
            guard try Field.hash(tmp) == hash else { throw Problem(tr(.mediaMismatch)) }
            guard rename(tmp.path,target.path) == 0 else { throw Problem(tr(.mediaSave)) }
        }
    }
    static func icon(_ channel: Channel) -> NSImage? {
        let field = Field(channel)
        let source = channel == .official ? field.standardFolder.appendingPathComponent("1.7.4/res/icons/app.ico") :
            field.prefix.appendingPathComponent(".finewine-apps/program/bilibili游戏.app/Contents/Resources/AppIcon.icns")
        if let icon = NSImage(contentsOf:source) { return icon }
        return Bundle.main.url(forResource:channel.rawValue,withExtension:"png").flatMap(NSImage.init(contentsOf:))
    }
}

struct Backdrop: View {
    let play:Bool
    let poster:NSImage?
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        GeometryReader { g in
            let factor = max(g.size.width/2324, g.size.height/1392)
            ZStack(alignment:.topLeading) {
                if let poster {
                    Image(nsImage:poster).resizable().frame(width:2324*factor,height:1392*factor)
                } else { Landscape().frame(width:g.size.width,height:g.size.height) }
                if play && !reduced, let url = Artwork.file("mp4") {
                    Movie(url:url).frame(width:2324*factor,height:1392*factor)
                }
            }.frame(width:g.size.width,height:g.size.height,alignment:.topLeading).clipped()
        }.allowsHitTesting(false)
    }
}
