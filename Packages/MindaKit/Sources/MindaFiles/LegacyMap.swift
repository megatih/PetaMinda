import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry

/// Related tables in an older map may precede the branch rows. Index the
/// bounded XML once, then join them using the adapter's original identifiers.
struct LegacyMap {
    let archive: OutlineContainer
    private var tables = [String: [XMLTree]]()
    init(root: XMLTree, archive: OutlineContainer) {
        self.archive = archive
        var stack = [root]
        while let node = stack.popLast() {
            let row = node.local.replacingOccurrences(of: "_", with: "")
            if !node.attributes.isEmpty {
                if node.field("cloud_id") != nil && node.field("mind_map_object_id") != nil {
                    tables["member", default: []].append(node)
                } else {
                    tables[row, default: []].append(node)
                }
            }
            stack.append(contentsOf: node.children.reversed())
        }
    }
    subscript(_ name: String) -> [XMLTree] { tables[name] ?? [] }

    func place(on map: inout MindMap, ids: [String: IdeaID], warnings: inout Set<ExchangeNotice>) throws -> Bool {
        if let head = self["mindmap"].first {
            map.theme.paper = IMXStyle.color(head.field("mindmap_background_colour"), or: map.theme.paper)
        }
        let tree = try map.index()
        var handles = [String: [CGPoint]]()
        for point in self["graphpoint"] {
            guard let key = point.field("parent_id"), let p = point.coordinate("graph_point") else {
                warnings.insert(.incomplete); continue
            }
            guard (handles[key]?.count ?? 0) < 4096 else { throw MapError.limitExceeded }
            handles[key, default: []].append(p)
        }
        var placed = Set<Int>()
        for node in self["branch"] {
            guard let source = node.field("id"), let key = ids[source], let slot = tree.positions[key] else {
                continue
            }
            if node.field("branch_end_point_x") == nil && node.field("branch_end_point_y") == nil { continue }
            guard let point = node.coordinate("branch_end_point") else { warnings.insert(.incomplete); continue }
            guard placed.insert(slot).inserted else { throw MapError.invalidGraph }
            if map.ideas[slot].parent == nil {
                if let size = node.dimensions("branch") {
                    map.ideas[slot].size = size
                    map.ideas[slot].position = CGRect(origin: point, size: size).center
                } else {
                    map.ideas[slot].position = point
                }
            } else {
                map.ideas[slot].position = point
                map.ideas[slot].guides = handles[source] ?? []
                map.ideas[slot].attributes["relativeControls"] = nil
            }
        }
        let all = map.ideas.count == placed.count
        if !all {
            if !placed.isEmpty { warnings.insert(.incomplete) }
            for slot in placed {
                map.ideas[slot].guides = []
                map.ideas[slot].position = .zero
            }
        }
        try updateArrows(&map, ids: ids, handles: all ? handles : [:])
        return all
    }

    private func updateArrows(_ map: inout MindMap, ids: [String: IdeaID], handles: [String: [CGPoint]]) throws {
        struct Ends: Hashable { let a: IdeaID; let b: IdeaID }
        var indices = [Ends: [Int]]()
        for i in map.connections.indices.reversed() {
            let line = map.connections[i]
            indices[Ends(a: line.from, b: line.to), default: []].append(i)
        }
        for node in self["relationshiparrow"] {
            guard let from = node.field("relationship_arrow_source_id").flatMap({ ids[$0] }),
                let to = node.field("relationship_arrow_target_id").flatMap({ ids[$0] }),
                let slot = indices[Ends(a: from, b: to)]?.popLast()
            else { continue }
            var line = map.connections[slot]
            line.ink = IMXStyle.color(node.field("branch_colour"), or: line.ink)
            if node.flag("relationship_arrow_is_double_ended") { line.paint.start = .classic }
            if let id = node.field("id") { line.points = handles[id] ?? [] }
            map.connections[slot] = line
        }
    }
}

extension XMLTree {
    func flag(_ name: String) -> Bool { ["true", "1"].contains(field(name)?.lowercased() ?? "") }
    func coordinate(_ prefix: String) -> CGPoint? {
        guard let x = field(prefix + "_x").flatMap(Double.init), let y = field(prefix + "_y").flatMap(Double.init)
        else { return nil }
        let point = CGPoint(x: x, y: y)
        return point.isMapPoint ? point : nil
    }
    func dimensions(_ prefix: String) -> CGSize? {
        guard let w = field(prefix + "_width").flatMap(Double.init),
            let h = field(prefix + "_height").flatMap(Double.init), w > 0, h > 0
        else { return nil }
        let size = CGSize(width: w, height: h)
        return size.isMapSize ? size : nil
    }
}
