import Foundation
import MindaCore

private struct BoardBox {
    var size: CGSize
    var card: CGRect
    var shape: DiagramNode.Shape
    var header: CGFloat
}

extension DiagramGraph {
    /// Measure a subtree bottom-up, then place it once, top-down. A group
    /// encloses its members. A list keeps a single column of smaller rows.
    mutating func arrangeBoard() {
        let compact = map.diagrams.compact
        let gap: CGFloat = compact ? 12 : 28
        let inset: CGFloat = compact ? 13 : 20
        let header: CGFloat = compact ? 40 : 48
        var cells = [IdeaID: BoardBox]()
        var origins = [IdeaID: CGPoint]()
        for id in order.reversed() {
            let item = idea(id)
            let members = children[id] ?? []
            let kind = card(id)
            let isRow = tree.parents[id].map { card($0) == .list } == true && members.isEmpty && kind == .idea
            let small = item.diagram.small
            let base =
                isRow
                ? CGSize(width: 192, height: 42)
                : small ? CGSize(width: 140, height: 74) : CGSize(width: 194, height: 116)
            let container = kind == .list || kind == .group
            let shape: DiagramNode.Shape = kind == .group ? .group : kind == .list ? .list : isRow ? .row : .card
            let columns = kind == .list ? 1 : max(1, Int(ceil(sqrt(Double(members.count) * 0.78))))
            let spacing: CGFloat = kind == .list ? 6 : gap
            let padding: CGFloat = container ? inset : 0
            let top = container ? header : base.height + gap + 12
            var width: CGFloat = base.width, height: CGFloat = 0
            var rows = [(ids: ArraySlice<IdeaID>, width: CGFloat, height: CGFloat)]()
            for first in stride(from: 0, to: members.count, by: columns) {
                let group = members[first..<min(members.count, first + columns)]
                var rowWidth: CGFloat = -spacing, rowHeight: CGFloat = 0
                for key in group {
                    guard let child = cells[key] else { continue }
                    rowWidth += spacing + child.size.width
                    rowHeight = max(rowHeight, child.size.height)
                }
                width = max(width, rowWidth + padding * 2)
                rows.append((group, rowWidth, rowHeight))
            }
            var y = top
            for row in rows {
                var x = (width - row.width) / 2
                for key in row.ids {
                    origins[key] = CGPoint(x: x, y: y)
                    x += (cells[key]?.size.width ?? 0) + spacing
                }
                y += row.height + spacing
            }
            if !rows.isEmpty {
                height = y - spacing + padding
            } else {
                height = container ? header + inset * 2 : base.height
            }
            // Reserve a narrow gutter for a shared spine beside multirow
            // groups. A lower row must never look like a child of the row above.
            if !container && rows.count > 1 {
                width += gap * 2
                for key in members { origins[key]?.x += gap }
            }
            let size = CGSize(width: width, height: height)
            let own =
                container
                ? CGRect(origin: .zero, size: size)
                : CGRect(x: (width - base.width) / 2, y: 0, width: base.width, height: base.height)
            cells[id] = BoardBox(size: size, card: own, shape: shape, header: container ? header : 0)
        }
        var start: CGFloat = 0
        for root in roots {
            origins[root] = CGPoint(x: start, y: 0)
            start += (cells[root]?.size.width ?? 0) + 2 * gap
        }
        for id in order {
            guard let cell = cells[id], let start = origins[id] else { continue }
            let delta = idea(id).diagram.boardOffset
            let position = start.offset(by: delta)
            let frame = cell.card.offsetBy(dx: position.x, dy: position.y)
            let title =
                cell.header > 0
                ? CGRect(x: frame.minX + 12, y: frame.minY + 5, width: frame.width - 24, height: cell.header - 10)
                : nil
            nodes[id] = DiagramNode(id, cell.shape, frame, title: title, depth: depth[id] ?? 0)
            for child in children[id] ?? [] {
                origins[child] = origins[child]?.offset(by: CGSize(width: position.x, height: position.y))
            }
            if let parent = tree.parents[id], let from = nodes[parent], from.shape == .card {
                let a = CGPoint(x: from.frame.midX, y: from.frame.maxY)
                let b = CGPoint(x: frame.midX, y: frame.minY)
                let top = a.y + gap + 12
                if delta != .zero {
                    links.append(DiagramLink(parent, id, [a, b], curved: true))
                } else if b.y <= top + 0.01 {
                    let level = top - gap / 2
                    links.append(
                        DiagramLink(parent, id, [a, CGPoint(x: a.x, y: level), CGPoint(x: b.x, y: level), b]))
                } else {
                    let rail = a.x - (cells[parent]?.size.width ?? 0) / 2 + gap / 2
                    let level = b.y - gap / 2
                    links.append(
                        DiagramLink(
                            parent, id,
                            [
                                a, CGPoint(x: a.x, y: top - gap / 2), CGPoint(x: rail, y: top - gap / 2),
                                CGPoint(x: rail, y: level), CGPoint(x: b.x, y: level), b,
                            ]))
                }
            }
        }
    }
}
