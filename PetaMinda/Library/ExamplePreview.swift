import AppKit
import MindaExamples
import SwiftUI

extension FocusedValues {
    @Entry var exampleZoom: ExampleZoom?
    @Entry var findExamples: FocusState<Bool>.Binding?
}

final class ExampleZoom {
    weak var view: ExampleScrollView?

    func fit() { view?.fit() }
    func actual() { view?.setScale(1) }
    func multiply(_ factor: CGFloat) {
        if let view { view.setScale(view.magnification * factor) }
    }
}

struct ExamplePreview: NSViewRepresentable {
    let topic: ExampleTopic
    let proof: ExampleProof
    let zoom: ExampleZoom

    func makeNSView(context: Context) -> ExampleScrollView {
        let scroll = ExampleScrollView()
        scroll.display(proof, topic: topic)
        zoom.view = scroll
        return scroll
    }
    func updateNSView(_ view: ExampleScrollView, context: Context) {}
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: ExampleScrollView, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions(by: CGSize(width: 380, height: 220))
    }
}

private final class PaperClip: NSClipView {
    override func constrainBoundsRect(_ proposedBounds: NSRect) -> NSRect {
        var bounds = super.constrainBoundsRect(proposedBounds)
        guard let paper = documentView?.frame else { return bounds }
        if bounds.width > paper.width { bounds.origin.x = paper.midX - bounds.width / 2 }
        if bounds.height > paper.height { bounds.origin.y = paper.midY - bounds.height / 2 }
        return bounds
    }
}

private final class ProofImage: NSImageView {
    override func resetCursorRects() {
        if let scroll = enclosingScrollView, scroll.magnification > scroll.minMagnification {
            addCursorRect(visibleRect, cursor: .openHand)
        }
    }
    override func mouseDown(with event: NSEvent) {
        guard event.clickCount == 2, let view = enclosingScrollView as? ExampleScrollView else { return }
        if view.magnification > view.minMagnification + 0.001 {
            view.fit()
        } else {
            view.setScale(max(1, view.magnification * 2), around: convert(event.locationInWindow, from: nil))
        }
    }
    override func mouseDragged(with event: NSEvent) {
        guard let view = enclosingScrollView, view.magnification > view.minMagnification else { return }
        let clip = view.contentView
        let origin = clip.bounds.origin
        clip.scroll(
            to: CGPoint(
                x: origin.x - event.deltaX / view.magnification, y: origin.y + event.deltaY / view.magnification))
        view.reflectScrolledClipView(clip)
    }
}

final class ExampleScrollView: NSScrollView {
    private var viewport = CGSize.zero
    private var resizing = false

    func display(_ proof: ExampleProof, topic: ExampleTopic) {
        let picture = ProofImage(frame: CGRect(origin: .zero, size: proof.paperSize))
        picture.image = NSImage(cgImage: proof.map, size: proof.paperSize)
        picture.setAccessibilityElement(true)
        picture.setAccessibilityRole(.image)
        picture.setAccessibilityLabel(String(localized: "\(topic.title) map"))
        picture.setAccessibilityValue(topic.purpose)
        picture.setAccessibilityIdentifier("example-preview-" + topic.id)
        picture.setAccessibilityHelp(
            String(localized: "Double-click to zoom in or fit the map. Drag or scroll to pan."))
        contentView = PaperClip()
        backgroundColor = NSColor(cgColor: proof.paper) ?? .white
        drawsBackground = true
        allowsMagnification = true
        minMagnification = 0.02
        maxMagnification = 4
        hasVerticalScroller = true
        hasHorizontalScroller = true
        autohidesScrollers = true
        documentView = picture
        needsLayout = true
    }

    override func layout() {
        super.layout()
        let size = contentView.frame.size
        guard !resizing, let paper = documentView?.frame.size, size.width > 10, size.height > 10,
            viewport != size
        else { return }
        resizing = true
        let shouldFit = viewport == .zero || magnification <= minMagnification + 0.002
        viewport = size
        minMagnification = min(1, size.width / paper.width, size.height / paper.height)
        if shouldFit { fit() }
        resizing = false
    }

    func fit() {
        guard let paper = documentView?.frame else { return }
        setScale(minMagnification, around: CGPoint(x: paper.midX, y: paper.midY))
    }

    func setScale(_ factor: CGFloat, around point: CGPoint? = nil) {
        let visible = contentView.bounds
        setMagnification(
            min(maxMagnification, max(minMagnification, factor)),
            centeredAt: point ?? CGPoint(x: visible.midX, y: visible.midY))
        if let documentView { window?.invalidateCursorRects(for: documentView) }
    }
}
