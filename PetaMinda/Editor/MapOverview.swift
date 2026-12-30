import AppKit
import SwiftUI
import MindaCore
import MindaGeometry
import MindaRender

/// The viewport and selection can move independently of the small preview.
nonisolated struct OverviewRequest: Equatable, Sendable {
    let revision: UUID
    let camera: Camera
    let viewport: CGRect
    let backing: CGFloat
    let usePage: Bool

    init(_ scene: MapScene, size: CGSize, backing: CGFloat) {
        revision = scene.revision
        camera = Camera.fitted(to: scene.bounds, size: size, padding: 12, maximumScale: 1)
        viewport = CGRect(origin: .zero, size: size)
        self.backing = backing
        usePage = scene.layout.index.visible.count >= 160
    }

    struct Result: Sendable {
        let request: OverviewRequest
        let page: CameraPage?
    }

    @concurrent func render(_ scene: MapScene) async -> Result? {
        guard usePage, scene.revision == revision, !Task.isCancelled else { return nil }
        let page = try? CameraPage(scene: scene, camera: camera, viewport: viewport, backing: backing)
        guard !Task.isCancelled else { return nil }
        return Result(request: self, page: page)
    }
}

struct MapOverview: View {
    @Environment(\.displayScale) private var backing
    @State private var saved: OverviewRequest.Result?
    let editor: EditorSession
    let size = CGSize(width: 188, height: 126)

    var body: some View {
        if let scene = editor.scene {
            let request = OverviewRequest(scene, size: size, backing: backing)
            let miniature = request.camera
            let current = saved?.request == request ? saved : nil
            let camera = editor.camera
            let bounds = CGRect(
                origin: camera.world(.zero),
                size: CGSize(
                    width: editor.viewport.width / camera.scale, height: editor.viewport.height / camera.scale))
            let frame = miniature.view(bounds)
            Canvas { context, size in
                let rect = CGRect(origin: .zero, size: size)
                context.withCGContext { cg in
                    cg.setFillColor(scene.paper)
                    cg.fill(rect)
                    if let page = current?.page {
                        page.draw(in: cg, camera: miniature)
                    } else if request.usePage && current == nil {
                        scene.drawWhilePreparing(in: cg, camera: miniature)
                    } else {
                        scene.draw(in: cg, camera: miniature)
                    }
                }
                let visible = frame.intersection(rect.insetBy(dx: 1, dy: 1))
                if !visible.isNull {
                    let shape = Path(visible)
                    context.fill(shape, with: .color(.accentColor.opacity(0.12)))
                    context.stroke(shape, with: .color(.accentColor), lineWidth: 1.5)
                }
            }
            .frame(width: size.width, height: size.height)
            .task(id: request) {
                guard saved?.request != request else { return }
                let result = await request.render(scene)
                guard !Task.isCancelled else { return }
                saved = result
            }
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { value in
                    editor.center(on: miniature.world(value.location))
                }
            )
            .padding(4)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.quaternary))
            .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier("map-overview")
            .accessibilityLabel("Map overview")
            .accessibilityHint("Click or drag to move around the map. Activate to fit the map.")
            .accessibilityAction { editor.fit() }
            .help("Click or drag to pan")
        }
    }
}

struct MapIndicators: Equatable {
    var grid: Bool
    var order: Bool
    var pins: Bool
    var collapse: Bool
}

extension MapCanvas {
    func drawGrid(in cg: CGContext, rect: CGRect) {
        let camera = editor.camera
        let pitch = camera.scale * editor.displayFile.map.arrangement.displayStep(scale: camera.scale)
        guard pitch >= 10, pitch.isFinite else { return }
        let startX = camera.offset.x.truncatingRemainder(dividingBy: pitch) - pitch
        let startY = camera.offset.y.truncatingRemainder(dividingBy: pitch) - pitch
        cg.saveGState()
        defer { cg.restoreGState() }
        let increase = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        cg.setFillColor(NSColor.systemGray.withAlphaComponent(increase ? 0.6 : 0.3).cgColor)
        for y in stride(from: startY, through: rect.maxY, by: pitch) where y >= rect.minY - 2 {
            let row = stride(from: startX, through: rect.maxX, by: pitch).compactMap { x in
                x >= rect.minX - 2 ? CGRect(x: x - 0.8, y: y - 0.8, width: 1.6, height: 1.6) : nil
            }
            cg.fill(row)
        }
    }

    func foldButton(_ idea: Idea, scene: MapScene) -> CGRect? {
        guard let area = scene.regions[idea.id], scene.layout.index.children[idea.id] != nil else { return nil }
        let rect = editor.camera.view(area)
        let left =
            idea.parent.flatMap { scene.layout.index.positions[$0] }.map {
                scene.map.ideas[$0].position.x > idea.position.x
            } ?? false
        let x = (left ? rect.minX - 16 : rect.maxX + 16)
        return CGRect(center: CGPoint(x: x, y: rect.midY), size: CGSize(width: 18, height: 18))
    }

    func hitFold(at location: CGPoint) -> IdeaID? {
        guard editor.showFolds, let scene = editor.scene else { return nil }
        for id in scene.layout.index.visible.reversed() {
            guard let i = scene.layout.index.positions[id] else { continue }
            let node = scene.map.ideas[i]
            if foldButton(node, scene: scene)?.contains(location) == true { return id }
        }
        return nil
    }

    func drawIndicators(in cg: CGContext, scene: MapScene, dirty: CGRect, options: MapIndicators) {
        guard options.collapse || options.order || options.pins else { return }
        let map = scene.map
        let tree = scene.layout.index
        var ranks = [IdeaID: Int]()
        if options.order {
            for values in tree.children.values {
                for (offset, id) in values.enumerated() { ranks[id] = offset + 1 }
            }
        }
        func badge(_ value: String, box: CGRect) {
            let font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
            let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.white]
            let text = value as NSString
            let size = text.size(withAttributes: attributes)
            cg.setFillColor(NSColor(srgbRed: 0.14, green: 0.24, blue: 0.38, alpha: 0.95).cgColor)
            cg.addPath(CGPath(roundedRect: box, cornerWidth: 9, cornerHeight: 9, transform: nil))
            cg.fillPath()
            text.draw(
                at: CGPoint(x: box.midX - size.width / 2, y: box.midY - size.height / 2),
                withAttributes: attributes)
        }
        for key in tree.visible {
            guard let slot = tree.positions[key], let area = scene.regions[key] else { continue }
            let idea = map.ideas[slot]
            if !options.order && !options.collapse && !idea.pinned { continue }
            let rect = editor.camera.view(area)
            guard rect.insetBy(dx: -35, dy: -35).intersects(dirty) else { continue }
            if options.collapse, let button = foldButton(idea, scene: scene) {
                badge(idea.collapsed ? "+" : "−", box: button)
            }
            if options.pins && idea.pinned {
                let image = NSImage(systemSymbolName: "pin.fill", accessibilityDescription: nil)
                let box = CGRect(x: rect.minX - 14, y: rect.minY - 18, width: 18, height: 18)
                cg.setFillColor(NSColor.systemOrange.cgColor)
                cg.fillEllipse(in: box)
                image?.draw(
                    in: box.insetBy(dx: 3, dy: 3), from: .zero, operation: .sourceOver, fraction: 1,
                    respectFlipped: true, hints: nil)
            }
            if let rank = ranks[key] {
                let value = String(rank)
                badge(
                    value,
                    box: CGRect(
                        x: rect.maxX - 9, y: rect.minY - 20, width: max(18, CGFloat(value.count) * 8 + 6),
                        height: 18))
            }
        }
    }
}
