import CoreGraphics
import MindaCore
import MindaGeometry
import MindaRender

/// Work in document coordinates until the route is clear, then store ordinary
/// chord-relative guides so a student can still drag either end of the link.
struct ExampleRoutes {
    let scene: MapScene
    private let pitch: CGFloat = 10

    func guides(from start: Idea, to end: Idea) throws -> [CGPoint] {
        let a = start.position, b = end.position
        let dx = b.x - a.x, dy = b.y - a.y
        let length = hypot(dx, dy)
        guard length > 1 else { return [] }
        var obstacles = Array(scene.pictureBounds.values)
        obstacles += scene.badgeBounds.values.flatMap { $0 }
        obstacles += scene.details.map(\.frame)
        for item in scene.map.ideas {
            if item.kind != .branch {
                if item.id != start.id && item.id != end.id { obstacles.append(BoxGeometry(item).envelope) }
            } else if let label = scene.labelBounds[item.id] {
                obstacles.append(label)
            }
        }
        let area = scene.bounds.insetBy(dx: -50, dy: -50)
        let columns = Int(ceil(area.width / pitch)) + 1
        let rows = Int(ceil(area.height / pitch)) + 1
        guard columns > 2, rows > 2, columns <= 500_000 / rows else { throw MapError.limitExceeded }
        func x(_ value: CGFloat) -> Int { min(columns - 1, max(0, Int(((value - area.minX) / pitch).rounded()))) }
        func y(_ value: CGFloat) -> Int { min(rows - 1, max(0, Int(((value - area.minY) / pitch).rounded()))) }
        func cell(_ point: CGPoint) -> Int { y(point.y) * columns + x(point.x) }
        func point(_ cell: Int) -> CGPoint {
            CGPoint(x: area.minX + pitch * CGFloat(cell % columns), y: area.minY + pitch * CGFloat(cell / columns))
        }
        let first = cell(a), last = cell(b)
        guard first != last else { return [] }
        var parent = [Int](repeating: -1, count: rows * columns)
        for obstacle in obstacles where !obstacle.isEmpty {
            let rect = obstacle.insetBy(dx: -5, dy: -5)
            for row in y(rect.minY)...y(rect.maxY) {
                for col in x(rect.minX)...x(rect.maxX) { parent[row * columns + col] = -2 }
            }
        }
        // Walk open space in eight directions. Keep one cell free at each
        // endpoint, since a label may end exactly on its branch tip.
        func clear(_ a: CGPoint, _ b: CGPoint) -> Bool {
            let steps = max(1, Int(ceil(hypot(a.x - b.x, a.y - b.y) / (pitch * 0.45))))
            for i in 1..<steps {
                let t = CGFloat(i) / CGFloat(steps)
                if parent[cell(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))] == -2 { return false }
            }
            return true
        }
        let moves = [1, -1, columns, -columns, columns + 1, columns - 1, 1 - columns, -1 - columns]
        parent[first] = first
        parent[last] = -1
        var queue = [first], head = 0
        while head < queue.count && parent[last] == -1 {
            if head.isMultiple(of: 4096) { try Task.checkCancellation() }
            let p = queue[head]
            head += 1
            for move in moves {
                let next = p + move
                guard parent.indices.contains(next), parent[next] == -1,
                    abs(next % columns - p % columns) <= 1
                else { continue }
                parent[next] = p
                queue.append(next)
            }
        }
        guard parent[last] >= 0 else { return [] }
        var path = [b], node = last
        while parent[node] != first {
            node = parent[node]
            path.append(point(node))
        }
        path.append(a)
        // Remove grid steps with a clear sightline. Retain a short tangent on
        // each side of bends to limit curve overshoot on a crowded canvas.
        var corners = [a], index = path.count - 1
        while index > 0 {
            var next = 0
            while next + 1 < index && !clear(path[index], path[next]) { next += 1 }
            corners.append(path[next])
            index = next
        }
        var route = [CGPoint]()
        for (p, q) in zip(corners, corners.dropFirst()) {
            let d = hypot(p.x - q.x, p.y - q.y)
            let t = min(0.33, 14 / max(1, d))
            for f in [t, 1 - t] {
                let u = p.x + (q.x - p.x) * f - a.x, v = p.y + (q.y - p.y) * f - a.y
                route.append(CGPoint(x: (u * dx + v * dy) / (length * length), y: (v * dx - u * dy) / length))
            }
        }
        return route
    }
}
