import SwiftUI

/// Overlays sit on authored paper and images, including white paper in a dark window.
struct CanvasControlStyle {
    let opaque: Bool
    let responds: Bool

    init(contrast: ColorSchemeContrast, reducedTransparency: Bool, reducedMotion: Bool, interactive: Bool) {
        opaque = contrast == .increased || reducedTransparency
        responds = !opaque && !reducedMotion && interactive
    }
}

extension EnvironmentValues {
    /// A still presentation or preview can ask the editor for less motion
    /// without changing macOS preferences or overriding a system request.
    @Entry var limitCanvasMotion = false
}

private struct FloatingControl: ViewModifier {
    @Environment(\.limitCanvasMotion) private var limitMotion
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @Environment(\.accessibilityReduceTransparency) private var reducedTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    let interactive: Bool

    func body(content: Content) -> some View {
        let style = CanvasControlStyle(
            contrast: contrast, reducedTransparency: reducedTransparency,
            reducedMotion: reducedMotion || limitMotion, interactive: interactive)
        if style.opaque {
            content
                .foregroundStyle(.primary)
                .background(Color(nsColor: .windowBackgroundColor), in: .capsule)
                .overlay(Capsule().strokeBorder(.secondary).allowsHitTesting(false))
        } else {
            // A map can be white in a dark window or dark in a light one.
            // Keep an interface-colored layer between the glass and the text.
            content
                .foregroundStyle(Color(nsColor: .labelColor))
                .background(Color(nsColor: .controlBackgroundColor).opacity(0.88), in: .capsule)
                .glassEffect(.regular.interactive(style.responds), in: .capsule)
        }
    }
}

extension View {
    func canvasControl(interactive: Bool = true) -> some View {
        modifier(FloatingControl(interactive: interactive))
    }
}
