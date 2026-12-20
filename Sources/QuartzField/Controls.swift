import SwiftUI
import FieldCore

extension View {
    func panelSurface() -> some View {
        let shape = RoundedRectangle(cornerRadius:18,style:.continuous)
        return self.background(Color(white:0.14),in:shape)
            .overlay(shape.strokeBorder(Color.white.opacity(0.065),lineWidth:1))
    }
}

struct ActionStyle: ButtonStyle {
    var filled = false
    var compact = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration:Configuration) -> some View {
        Surface(label:configuration.label,filled:filled,compact:compact,pressed:configuration.isPressed,
                enabled:enabled,reduced:reduced)
    }
    private struct Surface:View {
        let label: ButtonStyleConfiguration.Label
        let filled: Bool, compact: Bool, pressed: Bool, enabled: Bool, reduced: Bool
        @State private var hovered = false
        var body: some View {
            let shape = RoundedRectangle(cornerRadius:compact ? 10 : 13,style:.continuous)
            label
                .font(.system(size:13,weight:.medium))
                .lineLimit(1).minimumScaleFactor(0.82)
                .padding(.horizontal,compact ? 10 : 14)
                .frame(maxWidth:compact ? nil : .infinity)
                .frame(height:compact ? 32 : 42)
                .foregroundStyle(filled ? Color.black : Color.white.opacity(0.94))
                .background(filled ? gold : Color.white.opacity(hovered && enabled ? 0.14 : 0.072),in:shape)
                .overlay(shape.strokeBorder(Color.white.opacity(hovered && enabled ? 0.16 : 0.04),lineWidth:1))
                .opacity(enabled ? (pressed ? 0.8 : 1) : 0.47)
                .contentShape(shape)
                .scaleEffect(pressed && !reduced ? 0.977 : 1)
                .animation(reduced ? nil : .easeOut(duration:0.12),value:pressed)
                .animation(reduced ? nil : .easeOut(duration:0.10),value:hovered)
                .onHover { hovered = $0 }
        }
    }
}

struct ChannelPicker: View {
    @ObservedObject var model:Model
    @Namespace private var segment
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        HStack(spacing:2) {
            ForEach(FieldCore.Channel.allCases) { c in
                let chosen = model.selected == c
                Button {
                    guard !chosen else { return }
                    withAnimation(reduced || NSApp.currentEvent?.type == .keyDown ? nil : .smooth(duration:0.22)) { model.selected = c }
                } label: {
                    HStack(spacing:7) {
                        if let icon = model.icons[c] {
                            Image(nsImage:icon).resizable().interpolation(.high).frame(width:22,height:22)
                                .clipShape(RoundedRectangle(cornerRadius:6,style:.continuous))
                        } else {
                            Image(systemName:c == .official ? "bird.fill":"tv").frame(width:22,height:22)
                        }
                        Text(c.title).font(.system(size:13,weight:.semibold)).lineLimit(1)
                    }
                    .padding(.horizontal,13).frame(height:35)
                    .foregroundStyle(chosen ? Color.white : .white.opacity(0.63))
                    .background {
                        if chosen {
                            Capsule().fill(Color(white:0.255))
                                .overlay(Capsule().strokeBorder(.white.opacity(0.1)))
                                .matchedGeometryEffect(id:"channel",in:segment)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
        .padding(4).background(Color(white:0.078).opacity(0.94),in:Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.07)))
        .disabled(model.busy || model.closing)
    }
}
