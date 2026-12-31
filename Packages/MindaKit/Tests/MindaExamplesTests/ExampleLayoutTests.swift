import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import MindaFiles
import Testing
@testable import MindaRender
@testable import MindaExamples

struct ExampleLayoutTests {
    @Test func artDirection() throws {
        let topics = try ExampleCatalog.bundled().topics
        let groups = Dictionary(grouping: topics, by: \.composition)
        #expect(groups.count >= 6 && groups.values.allSatisfy { $0.count > 1 })
        var titleShapes = Set<String>(), panels = 0
        var structured = false, organic = false
        for topic in topics {
            let file = try topic.makeMap()
            let map = file.map
            let root = try #require(map.ideas.first)
            let center = try #require(map.pictures.first { $0.owner == root.id })
            #expect(!center.relative)
            #expect(CGRect(origin: .zero, size: root.size).contains(center.frame))
            #expect(abs(center.frame.midX - root.size.width / 2) < 0.1)
            titleShapes.insert(root.style.shape)
            let tree = try map.index()
            let mains = try #require(tree.children[root.id])
            let order = mains.compactMap { map.idea($0) }.sorted { a, b in
                if (a.position.x > 0) != (b.position.x > 0) { return a.position.x < b.position.x }
                return a.position.y < b.position.y
            }
            #expect(order.map(\.id) == mains, "The reading order should match notes, slides and outline.")
            var boxes = 0
            for idea in map.ideas where idea.parent == root.id && idea.kind == .box {
                if let art = map.pictures.first(where: { $0.owner == idea.id }) {
                    #expect(!art.relative)
                    #expect(CGRect(origin: .zero, size: idea.size).contains(art.frame))
                    boxes += 1
                }
            }
            if boxes >= 3 { panels += 1 }
            if map.theme.organic <= 3 { organic = true }
            if map.theme.organic == 4 || map.theme.organic == 5 { structured = true }
        }
        #expect(titleShapes.count >= 3 && panels >= 8 && structured && organic)
    }

    @Test func galleryAndInk() throws {
        try inspect(try ExampleCatalog.bundled().topics)
    }

    @Test func exchangeDrawing() throws {
        for topic in try ExampleCatalog.bundled().topics {
            try autoreleasepool {
                let file = try topic.makeMap()
                let original = try MapScene(file)
                let archive = try IMXWriter.write(file)
                let copy = try MapScene(IMXReader.read(archive.data))
                let key = "IMX \(topic.id)"
                #expect(copy.labelBounds.keys == original.labelBounds.keys, "\(key)")
                #expect(copy.pictureBounds.keys == original.pictureBounds.keys, "\(key)")
                #expect(copy.badgeBounds.mapValues(\.count) == original.badgeBounds.mapValues(\.count), "\(key)")
                #expect(copy.unresolvedImages.isEmpty && copy.unresolvedMarkers.isEmpty, "\(key)")
                #expect(copy.layout.branches.keys == original.layout.branches.keys)
                for (id, before) in original.layout.branches {
                    let after = try #require(copy.layout.branches[id])
                    #expect(abs(before.forkInset - after.forkInset) < 0.1, "\(key)")
                    #expect(abs(before.start - after.start) < 0.01, "\(key)")
                    #expect(abs(before.end - after.end) < 0.01, "\(key)")
                    let movement =
                        (0...64).map { i in
                            let t = CGFloat(i) / 64
                            return before.curve.at(t).position.distance(to: after.curve.at(t).position)
                        }.max() ?? .infinity
                    #expect(movement < 0.1, "\(key)")
                }
                for (id, box) in copy.labelBounds {
                    #expect(copy.bounds.insetBy(dx: -1, dy: -1).contains(box), "\(key)")
                    #expect(box.width > 1 && box.height > 4, "\(key)")
                    #expect(copy.hit(CGPoint(x: box.midX, y: box.midY)) == id, "\(key)")
                }
                // The target reader uses a small fixed set of marker sizes
                // and different callout insets. Allow less than a quarter of
                // a typical body line while keeping every glyph unobscured.
                for (id, rect) in original.labelBounds {
                    let box = try #require(copy.labelBounds[id])
                    let displacement = CGPoint(x: rect.midX, y: rect.midY)
                        .distance(to: CGPoint(x: box.midX, y: box.midY))
                    #expect(displacement < 5, "\(key)")
                }
                for (id, rect) in original.pictureBounds {
                    let box = try #require(copy.pictureBounds[id])
                    #expect(abs(box.minX - rect.minX) < 0.01 && abs(box.minY - rect.minY) < 0.01, "\(key)")
                    #expect(abs(box.width - rect.width) < 0.01 && abs(box.height - rect.height) < 0.01, "\(key)")
                }
                try checkInk(copy, key: key)
            }
        }
    }

    private func inspect(_ topics: [ExampleTopic]) throws {
        for topic in topics {
            try autoreleasepool {
                let file = try topic.makeMap()
                let scene = try MapScene(file)
                let map = scene.map
                #expect(scene.labelBounds.count == map.ideas.count, "\(topic.id) missing label")
                #expect(scene.pictureBounds.count == map.pictures.count)
                #expect(scene.unresolvedMarkers.isEmpty && scene.unresolvedImages.isEmpty)
                #expect(
                    scene.badgeBounds.values.map(\.count).reduce(0, +)
                        == map.ideas.reduce(0) { $0 + $1.icons.count })
                #expect(scene.badgeBounds.count >= 2)
                for node in map.ideas {
                    let label = try #require(scene.labelBounds[node.id])
                    let background = node.kind == .branch ? map.theme.paper : node.style.fill
                    let ratio = DesignColors.contrast(node.style.text, background)
                    #expect(ratio >= 4.5, "\(topic.id), \(node.title) contrast \(ratio)")
                    #expect(scene.bounds.insetBy(dx: -1, dy: -1).contains(label))
                    #expect(label.width > 1 && label.height > 4)
                    #expect(
                        scene.hit(CGPoint(x: label.midX, y: label.midY)) == node.id, "\(topic.id), \(node.title)")
                }
                try checkInk(scene, key: topic.id)
                if topic.composition == .columns {
                    let root = map.ideas[0]
                    let hub = BoxGeometry(root).content.insetBy(dx: -4, dy: -4)
                    let mains = scene.layout.index.children[root.id] ?? []
                    for (index, id) in mains.enumerated() {
                        let curve = try #require(scene.layout.branches[id]?.curve)
                        for other in mains.dropFirst(index + 1) {
                            let second = try #require(scene.layout.branches[other]?.curve)
                            let distance =
                                curve.points.filter { !hub.contains($0) }.map { second.distance(to: $0) }.min()
                                ?? 0
                            #expect(distance > 10, "\(topic.id) has touching comparison connectors")
                        }
                    }
                }
                for size in [CGSize(width: 376, height: 244), CGSize(width: 1180, height: 788)] {
                    let image = try scene.image(size: size, padding: 12)
                    #expect(image.width == Int(size.width) && image.height == Int(size.height))
                }
            }
        }
    }

    private func checkInk(_ scene: MapScene, key: String) throws {
        let map = scene.map
        let labels = scene.layers.filter(\.title)
        // A boundary deliberately shades everything inside. Check the
        // perimeter for collisions separately from its translucent fill.
        let outlines = map.boundaries.compactMap { group -> (CGPath, CGPath)? in
            guard let fill = scene.boundaryPaths[group.id] else { return nil }
            return (
                fill,
                fill.copy(
                    strokingWithWidth: max(group.width, 1), lineCap: .round,
                    lineJoin: .round, miterLimit: 2)
            )
        }
        func visiblePath(_ shape: CGPath) -> CGPath {
            outlines.first { $0.0 == shape }?.1 ?? shape
        }
        let art =
            Array(scene.pictureBounds.values) + scene.badgeBounds.values.flatMap { $0 }
            + scene.details.map(\.frame)
        for (index, rect) in art.enumerated() {
            #expect(!art.dropFirst(index + 1).contains(where: { $0.intersects(rect) }), "\(key) picture collision")
            #expect(scene.bounds.insetBy(dx: -1, dy: -1).contains(rect))
        }
        for (id, rect) in scene.pictureBounds {
            let name = map.picture(id)?.alternateText ?? "unknown"
            let image = CGPath(rect: rect, transform: nil)
            if let owner = map.picture(id)?.owner, let node = map.idea(owner), node.kind == .central {
                let box = BoxGeometry(node)
                #expect(box.content.contains(rect), "\(key) artwork within its center")
                #expect(!box.textArea.intersects(rect.insetBy(dx: 0.1, dy: 0.1)), "\(key) separate caption")
                let body = try #require(
                    scene.layers.first { layer in
                        guard layer.owners.first == owner, !layer.title,
                            case .shape(let background, _, _, _) = layer.geometry
                        else { return false }
                        return background.value.contains(CGPoint(x: rect.midX, y: rect.midY))
                    })
                let art = try #require(
                    scene.layers.first { layer in
                        guard layer.owners.first == owner, case .picture = layer.geometry else { return false }
                        return layer.bounds == rect
                    })
                #expect(art.order > body.order, "\(key) visible central illustration")
                // Like the caption, art within the opaque center covers the incoming ends.
                #expect(node.effectiveFill == 1)
                #expect(
                    !scene.layers.contains { layer in
                        layer.order > body.order && layer.order < art.order && !layer.title
                            && layer.bounds.intersects(rect)
                    })
                continue
            }
            for layer in scene.layers where !layer.title && layer.bounds.intersects(rect) {
                // The opaque backing of an illustrated heading encloses its own cutout.
                if let owner = map.picture(id)?.owner, layer.owners.first == owner,
                    let node = map.idea(owner), node.kind == .box, BoxGeometry(node).content.contains(rect),
                    case .shape(let background, _, _, _) = layer.geometry,
                    background.value.contains(CGPoint(x: rect.midX, y: rect.midY))
                {
                    continue
                }
                if case .shape(let line, _, _, _) = layer.geometry, visiblePath(line.value).intersects(image) {
                    let otherName = layer.owners.first.flatMap { map.idea($0)?.title } ?? "art"
                    Issue.record("\(key), \(name) over stroke on \(otherName)")
                }
            }
        }
        for layer in labels {
            guard case .shape(let text, _, _, _) = layer.geometry, let id = layer.owners.first else { continue }
            let label = map.idea(id)?.title ?? id
            let center = map.idea(id).flatMap { $0.kind == .central ? BoxGeometry($0).content : nil }
            if let center { #expect(center.contains(text.value.boundingBoxOfPath)) }
            for rect in art where layer.bounds.intersects(rect) {
                if text.value.intersects(CGPath(rect: rect, transform: nil)) {
                    Issue.record("\(key) picture over \(label)")
                }
            }
            for other in scene.layers where layer.bounds.intersects(other.bounds) {
                if other.title && other.owners.first == id { continue }
                // Primary strokes end under the opaque central fill.
                if !other.title, center != nil, other.order < layer.order { continue }
                if !other.title && other.owners.first == id && map.idea(id)?.kind != .branch { continue }
                let path: CGPath
                switch other.geometry {
                case .shape(let p, _, _, _): path = visiblePath(p.value)
                case .line(let p, _, let width, _):
                    path = p.value.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 2)
                default: continue
                }
                if text.value.intersects(path) {
                    let otherName = other.owners.first.flatMap { map.idea($0)?.title } ?? "art"
                    Issue.record("\(key) \(label) touches \(other.title ? "text":"line") on \(otherName)")
                }
            }
        }
    }
}
