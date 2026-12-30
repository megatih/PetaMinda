import AppKit
import CoreGraphics
import MetalKit
import MindaCore
import MindaGeometry
import MindaRender

/// An event-driven view lets macOS coalesce camera movement and leaves
/// the GPU idle while the map is still. The host owns input and focus.
final class SpatialLayer: MTKView {
    var smoothing = true
    weak var canvas: SpatialCanvas?
    init(_ canvas: SpatialCanvas, surface: SpaceRenderer) {
        self.canvas = canvas
        super.init(frame: canvas.bounds, device: surface.device)
        colorPixelFormat = .bgra8Unorm
        depthStencilPixelFormat = .depth32Float
        framebufferOnly = true
        colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        isPaused = true
        enableSetNeedsDisplay = true
        autoResizeDrawable = true
        autoresizingMask = [.width, .height]
        setAccessibilityElement(false)
    }
    @available(*, unavailable) required init(coder: NSCoder) { fatalError() }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func draw(_ dirtyRect: NSRect) {
        guard !bounds.isEmpty, let canvas, let frame = canvas.projection,
            let stage = canvas.scene, let surface = stage.surface
        else { return }
        let targetCount = surface.samples(for: drawableSize, smoothing: smoothing)
        if sampleCount != targetCount { sampleCount = targetCount }
        guard let pass = currentRenderPassDescriptor, let target = currentDrawable else { return }
        do {
            if try !surface.present(
                target, pass: pass, lens: frame.lens, sky: stage.file.map.space.sky, visibility: frame.visibility)
            {
                Task { @MainActor [weak self] in self?.needsDisplay = true }
            }
        } catch {
            Task { @MainActor [weak canvas, weak stage] in
                if let canvas, stage === canvas.scene { canvas.useAlternative() }
            }
        }
    }
}

final class SpatialLabelsLayer: NSView {
    weak var canvas: SpatialCanvas?
    var alternative = false
    var translucent = true
    var moving: [(CGPoint, CGPoint)] = [] { didSet { needsDisplay = true } }
    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func draw(_ dirtyRect: NSRect) {
        guard let canvas, let frame = canvas.projection, let stage = canvas.scene,
            let cg = NSGraphicsContext.current?.cgContext
        else { return }
        cg.saveGState()
        defer { cg.restoreGState() }
        cg.clip(to: bounds)
        if alternative { frame.drawAlternative(in: cg, sky: stage.file.map.space.sky) }
        frame.drawLabels(
            in: cg, highContrast: NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast,
            translucent: translucent && !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency)
        guard !moving.isEmpty else { return }
        cg.setLineWidth(2)
        cg.setStrokeColor(NSColor.controlAccentColor.cgColor)
        cg.setFillColor(NSColor.selectedControlColor.cgColor)
        for (from, to) in moving {
            cg.setLineDash(phase: 0, lengths: [4, 4])
            cg.move(to: from)
            cg.addLine(to: to)
            cg.strokePath()
            cg.setLineDash(phase: 0, lengths: [])
            let mark = CGRect(center: to, size: CGSize(width: 19, height: 19))
            cg.fillEllipse(in: mark)
            cg.strokeEllipse(in: mark)
        }
    }
}
