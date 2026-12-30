import Foundation
import MindaCore

/// A bottom-up disk packing. A small set of unequal children can exploit
/// tangent gaps. A wide level switches to a bounded, deterministic lattice.
private struct DiskPack {
    struct Disk {
        var center: CGPoint
        let radius: CGFloat
    }
    var disks = [IdeaID: Disk]()
    var radius: CGFloat = 0

    init(_ keys: [IdeaID], sizes: [IdeaID: CGFloat]) throws {
        let gap: CGFloat = 11
        var occupied = [Disk]()
        var box = CGRect.null
        for (i, id) in keys.enumerated() {
            guard let r = sizes[id] else { throw MapError.invalidGraph }
            let center: CGPoint
            if keys.count > 24 {
                let n = Int(ceil(sqrt(Double(keys.count))))
                let pitch = 2 * (sizes[keys[0]] ?? r) + gap
                center = CGPoint(
                    x: pitch * (CGFloat(i % n) + CGFloat((i / n) % 2) / 2), y: CGFloat(i / n) * pitch * 0.87)
            } else {
                center = Self.next(r, among: occupied, gap: gap)
            }
            let disk = Disk(center: center, radius: r)
            occupied.append(disk)
            disks[id] = disk
            box = box.union(CGRect(center: center, size: CGSize(width: r * 2, height: r * 2)))
        }
        let pivot = box.center
        for id in keys {
            guard var disk = disks[id] else { continue }
            disk.center.x -= pivot.x
            disk.center.y -= pivot.y
            radius = max(radius, disk.center.distance(to: .zero) + disk.radius)
            disks[id] = disk
        }
        guard radius < 50_000_000 else { throw MapError.limitExceeded }
    }

    private static func next(_ radius: CGFloat, among disks: [Disk], gap: CGFloat) -> CGPoint {
        guard !disks.isEmpty else { return .zero }
        var choice = CGPoint(x: (disks.map { $0.center.x + $0.radius }.max() ?? 0) + radius + gap, y: 0)
        var best = choice.distance(to: .zero)
        func consider(_ point: CGPoint) {
            let edge = point.distance(to: .zero)
            guard edge < best - 0.0001,
                disks.allSatisfy({ point.distance(to: $0.center) + 0.0001 >= $0.radius + radius + gap })
            else { return }
            choice = point
            best = edge
        }
        for (i, a) in disks.enumerated() {
            let reach = a.radius + radius + gap
            for j in 0..<8 {
                let angle = CGFloat(j) * CGFloat.pi / 4
                consider(CGPoint(x: a.center.x + reach * cos(angle), y: a.center.y + reach * sin(angle)))
            }
            for b in disks.prefix(i) {
                let other = b.radius + radius + gap
                let distance = a.center.distance(to: b.center)
                guard distance > 0, distance < reach + other else { continue }
                let axis = (reach * reach - other * other + distance * distance) / (2 * distance)
                let side = sqrt(max(0, reach * reach - axis * axis))
                let dx = (b.center.x - a.center.x) / distance
                let dy = (b.center.y - a.center.y) / distance
                let x = a.center.x + dx * axis, y = a.center.y + dy * axis
                consider(CGPoint(x: x - dy * side, y: y + dx * side))
                consider(CGPoint(x: x + dy * side, y: y - dx * side))
            }
        }
        return choice
    }
}

extension DiagramGraph {
    mutating func packGroups() throws {
        var sizes = [IdeaID: CGFloat]()
        var relative = [IdeaID: CGPoint]()
        var headers = [IdeaID: CGFloat]()
        for id in order.reversed() {
            try Task.checkCancellation()
            guard let members = children[id] else {
                sizes[id] = map.diagrams.groupFitText ? CGFloat(min(88, 53 + idea(id).title.count)) : 64
                continue
            }
            let sorted = members.sorted { (sizes[$0] ?? 0) > (sizes[$1] ?? 0) }
            let pack = try DiskPack(sorted, sizes: sizes)
            let band = min(78, max(37, pack.radius * 0.08 + 24))
            headers[id] = band
            for (child, disk) in pack.disks {
                relative[child] = disk.center.offset(by: CGSize(width: 0, height: band * 0.38))
            }
            sizes[id] = pack.radius + band * 0.62 + 22
        }
        var x: CGFloat = 0
        for root in roots {
            let radius = sizes[root] ?? 60
            relative[root] = CGPoint(x: x + radius, y: 0)
            x += 2 * radius + 55
        }
        for id in order {
            guard let radius = sizes[id], let local = relative[id] else { continue }
            let parent = tree.parents[id].flatMap { nodes[$0]?.center } ?? .zero
            let center = local.offset(by: CGSize(width: parent.x, height: parent.y))
            let frame = CGRect(center: center, size: CGSize(width: 2 * radius, height: 2 * radius))
            let hasContents = children[id] != nil
            let title: CGRect
            if hasContents {
                let band = headers[id] ?? 37
                let chord = sqrt(max(0, radius * radius - pow(radius - 16, 2)))
                title = CGRect(
                    center: CGPoint(x: center.x, y: frame.minY + 16 + band * 0.4),
                    size: CGSize(width: min(390, chord * 1.82), height: band * 0.8))
            } else {
                title = frame.insetBy(dx: radius * 0.22, dy: radius * 0.36)
            }
            nodes[id] = DiagramNode(
                id, hasContents ? .packed : .circle, frame, title: title, depth: depth[id] ?? 0)
        }
    }
}
