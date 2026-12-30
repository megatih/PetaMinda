import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import MindaRender

extension EditorSession {
    static func placeIfEnabled(_ file: inout MapFile) throws {
        guard file.map.arrangement.automatic else { return }
        try file.map.arrange(measuring: MapScene.measuredLabels(file.map))
    }

    func arrange(selectionOnly: Bool = false, condensing: Bool = false) {
        guard !selectionOnly || ready else { return }
        let ids = selectionOnly ? Set(selection) : nil
        let title =
            condensing
            ? (selectionOnly ? "Condense Selection" : "Condense Map")
            : (selectionOnly ? "Arrange Subtrees" : "Arrange Map")
        if edit(
            title,
            { file in
                let previous = file
                try file.map.arrange(
                    from: ids, measuring: MapScene.measuredLabels(file.map), condensing: condensing)
                if condensing, let ids, file.map != previous.map {
                    let before = try MapScene(previous)
                    let moving = before.layout.index.descendants(of: ids)
                    if !before.regions.keys.allSatisfy(moving.contains) {
                        try MapScene(file).checkCondensedSelection(moving, before: before)
                    }
                }
            })
        {
            fit()
        }
    }

    func configureArrangement(_ title: String, change: (inout MapArrangement) -> Void) {
        edit(title) { file in
            let before = file.map.arrangement
            change(&file.map.arrangement)
            let after = file.map.arrangement
            if before.automatic != after.automatic || before.spacing != after.spacing
                || before.centered != after.centered || before.balanced != after.balanced
                || before.compact != after.compact
            {
                try Self.placeIfEnabled(&file)
            }
        }
    }

    func align(_ command: ArrangementCommand) {
        guard ready, let frames = scene?.regions else { return }
        let ids = Set(selection)
        edit(command.rawValue) { try $0.map.align(ids, using: command, frames: frames) }
    }

    func nudge(_ direction: Direction, by value: CGFloat) {
        let delta: CGSize =
            switch direction {
            case .left: CGSize(width: -value, height: 0)
            case .right: CGSize(width: value, height: 0)
            case .up: CGSize(width: 0, height: -value)
            case .down: CGSize(width: 0, height: value)
            }
        move(by: delta)
        revealSelection()
    }

    func raise(by step: Int) {
        editSelection(step > 0 ? "Bring Forward" : "Send Backward") {
            $0.style.layer = min(1_000_000, max(-1_000_000, $0.style.layer)) + step
        }
    }

    func addFlow(_ symbol: FlowSymbol, at point: CGPoint? = nil) {
        guard draft == nil else { return }
        showMap()
        useTool(.select)
        let box = scene?.bounds ?? .zero
        let last = current
        let location: CGPoint
        if let point {
            location = point
        } else if let last, last.kind == .flow {
            location = CGPoint(
                x: last.position.x + last.size.width / 2 + symbol.size.width / 2 + 90, y: last.position.y)
        } else {
            location = CGPoint(x: box.midX, y: box.maxY + symbol.size.height / 2 + 90)
        }
        var id = ""
        if edit(
            "Add Flowchart Symbol",
            { file in
                id = try file.map.addFlow(symbol, at: file.map.arrangement.snapped(location))
            })
        {
            select(id, reveal: true)
        }
    }

    func center(on location: CGPoint) {
        let position = camera.view(location)
        let target = navigationCenter()
        pan(CGSize(width: target.x - position.x, height: target.y - position.y))
    }

    func snapped(_ amount: CGSize) -> CGSize {
        let options = document.file.map.arrangement
        guard options.snap, let p = current?.position else { return amount }
        let q = options.snapped(p.offset(by: amount))
        return CGSize(width: q.x - p.x, height: q.y - p.y)
    }

    func addGuide() {
        guard let current, let branch = scene?.layout.branches[current.id], current.guides.count < 4096 else {
            return
        }
        var guides = current.guides.isEmpty ? [] : scene?.layout.handles(for: current) ?? []
        let point: CGPoint
        if let previous = guides.last, let end = branch.curve.points.last {
            point = previous.interpolate(to: end, fraction: 0.5)
        } else {
            point = branch.curve.at(0.5).position
        }
        guides.append(point)
        edit("Add Bend") { try $0.map.setGuides(guides, on: current.id) }
        tool = .reshape
    }

    func deleteLastGuide() {
        guard let current, let layout = scene?.layout, !current.guides.isEmpty else { return }
        let guides = Array(layout.handles(for: current).dropLast())
        edit("Remove Bend") { try $0.map.setGuides(guides, on: current.id) }
    }

    func setBend(_ index: Int, at point: CGPoint) {
        guard let primary else { return }
        commitHandle(.guide(primary, index), to: point, revision: document.revision)
    }

    func swapToward(_ direction: Direction) {
        guard let node = current, !node.pinned, let graph = scene?.layout.index else { return }
        let p = node.position
        var best: (CGFloat, IdeaID)?
        for id in graph.siblings(of: node.id) where id != node.id && scene?.regions[id] != nil {
            guard let i = graph.positions[id] else { continue }
            let other = presentedMap.ideas[i]
            guard !other.pinned else { continue }
            let dx = other.position.x - p.x, dy = other.position.y - p.y
            let score: CGFloat? =
                switch direction {
                case .left where dx < 0: -dx + abs(dy) * 2
                case .right where dx > 0: dx + abs(dy) * 2
                case .up where dy < 0: -dy + abs(dx) * 2
                case .down where dy > 0: dy + abs(dx) * 2
                default: nil
                }
            if let score, score < (best?.0 ?? .infinity) { best = (score, id) }
        }
        guard let id = best?.1 else { return }
        edit("Move Branch") { try $0.map.swapLocations(node.id, id) }
    }
}

extension EditorSession {
    func setPosition(_ point: CGPoint) {
        guard let p = current?.position, point.isMapPoint else { return }
        move(by: CGSize(width: point.x - p.x, height: point.y - p.y))
    }

    func setDimensions(_ size: CGSize) {
        guard size.isMapSize else { return }
        editSelection("Resize Ideas") { idea in
            guard idea.kind != .branch else { return }
            idea.size = CGSize(width: max(32, size.width), height: max(24, size.height))
        }
    }
}
private enum CondenseIssue: LocalizedError {
    case occupied
    var errorDescription: String? {
        "This layout would overlap another idea. Move the nearby idea or include it in your selection."
    }
}

extension MapScene {
    /// Compare the occupied area across the selection boundary. Deliberate
    /// preexisting intersections are fine if they do not grow.
    fileprivate func checkCondensedSelection(_ moving: Set<IdeaID>, before: MapScene) throws {
        let boxes = regions.sorted { $0.value.minY < $1.value.minY }
        for i in boxes.indices {
            let (id, box) = boxes[i]
            let selected = moving.contains(id)
            for (other, area) in boxes[(i + 1)...] {
                if area.minY >= box.maxY { break }
                guard selected != moving.contains(other), area.intersects(box) else { continue }
                let overlap = area.intersection(box)
                guard overlap.width > 1, overlap.height > 1 else { continue }
                let old = (before.regions[id] ?? .null).intersection(before.regions[other] ?? .null)
                if overlap.width * overlap.height > old.width * old.height + 4 { throw CondenseIssue.occupied }
            }
        }
    }
}
