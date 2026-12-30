import Foundation
import MindaCore

public struct RingSector: Equatable, Sendable {
    public let origin: CGPoint
    public let inner: CGFloat
    public let outer: CGFloat
    public let start: CGFloat
    public let extent: CGFloat

    public var midAngle: CGFloat { start + extent / 2 }
    public var center: CGPoint { point(angle: midAngle) }
    public func point(angle: CGFloat, radius: CGFloat? = nil) -> CGPoint {
        let distance = radius ?? (outer + inner) / 2
        return CGPoint(x: origin.x + distance * cos(angle), y: origin.y + distance * sin(angle))
    }
    public func contains(_ position: CGPoint) -> Bool {
        let radius = position.distance(to: origin)
        guard radius >= inner && radius < outer else { return false }
        let angle = atan2(position.y - origin.y, position.x - origin.x) - start
        let turn = 2 * CGFloat.pi
        let normalized = angle - floor(angle / turn) * turn
        return normalized < extent
    }
}

public struct DiagramNode: Equatable, Sendable, Identifiable {
    public enum Shape: Equatable, Sendable { case card, row, group, list, circle, packed, report, wedge }
    public let id: IdeaID
    public let shape: Shape
    public let frame: CGRect
    public let title: CGRect
    public let subtitle: CGRect?
    public let sector: RingSector?
    public let depth: Int
    public var center: CGPoint { sector?.center ?? frame.center }
    public var anchor: CGPoint { shape == .group || shape == .list ? title.center : center }
    public var pickFrame: CGRect { shape == .wedge || shape == .packed ? title : frame }

    init(
        _ id: IdeaID, _ shape: Shape, _ frame: CGRect, title: CGRect? = nil, subtitle: CGRect? = nil,
        sector: RingSector? = nil, depth: Int
    ) {
        self.id = id
        self.shape = shape
        self.frame = frame
        self.title = title ?? frame.insetBy(dx: 12, dy: 10)
        self.subtitle = subtitle
        self.sector = sector
        self.depth = depth
    }

    public func contains(_ point: CGPoint) -> Bool {
        if let sector { return sector.contains(point) }
        if shape == .circle || shape == .packed { return center.distance(to: point) <= frame.width / 2 }
        return frame.contains(point)
    }
}

public struct DiagramLink: Equatable, Sendable {
    public let from: IdeaID
    public let to: IdeaID
    public let points: [CGPoint]
    public let curved: Bool
    public let connection: Connection?
    init(_ from: IdeaID, _ to: IdeaID, _ points: [CGPoint], curved: Bool = false, connection: Connection? = nil) {
        self.from = from
        self.to = to
        self.points = points
        self.curved = curved
        self.connection = connection
    }
}

/// Each diagram derives a forest from the current map projection. Tracking IDs
/// independently of array slots makes focus and filtering safe to combine.
public struct DiagramLayout: Sendable {
    public let kind: DiagramKind
    public let order: [IdeaID]
    public let nodes: [IdeaID: DiagramNode]
    public let bounds: CGRect
    public let links: [DiagramLink]
    public let index: GraphIndex

    public init(_ map: MindMap, kind: DiagramKind, focus: IdeaID? = nil, includeAncestors: Bool = false) throws {
        self.kind = kind
        var graph = try DiagramGraph(map, focus: focus, retainAncestors: includeAncestors)
        switch kind {
        case .brainstorm: graph.arrangeBoard()
        case .web: graph.arrangeWeb()
        case .groups: try graph.packGroups()
        case .organization: graph.arrangeChart()
        case .radial: graph.arrangeRings()
        }
        if kind != .radial && kind != .groups { graph.addRelationships() }
        var frame = CGRect.null
        for node in graph.nodes.values {
            guard node.frame.origin.isMapPoint, node.frame.width < 200_000_000, node.frame.height < 200_000_000
            else { throw MapError.limitExceeded }
            frame = frame.union(node.frame)
        }
        guard !frame.isNull, graph.order.count == graph.nodes.count else { throw MapError.invalidGraph }
        order = graph.order
        index = graph.tree
        nodes = graph.nodes
        bounds = frame
        links = graph.links
    }

    public func hit(_ point: CGPoint) -> IdeaID? {
        order.reversed().first { nodes[$0]?.contains(point) == true }
    }
}

struct DiagramGraph {
    let map: MindMap
    let tree: GraphIndex
    let order: [IdeaID]
    let roots: [IdeaID]
    let children: [IdeaID: [IdeaID]]
    let depth: [IdeaID: Int]
    var nodes = [IdeaID: DiagramNode]()
    var links = [DiagramLink]()

    init(_ map: MindMap, focus: IdeaID?, retainAncestors: Bool) throws {
        self.map = map
        let tree = try map.index()
        self.tree = tree
        let order: [IdeaID]
        if let focus {
            guard tree.visible.contains(focus) else { throw MapError.missingIdea }
            var shown = tree.descendants(of: [focus])
            if retainAncestors { shown.formUnion(tree.ancestors(of: [focus])) }
            order = tree.visible.filter(shown.contains)
        } else {
            order = tree.visible
        }
        self.order = order
        var roots = [IdeaID]()
        var levels = [IdeaID: Int]()
        var lists = [IdeaID: [IdeaID]]()
        for id in order {
            if let parent = tree.parents[id], let level = levels[parent] {
                levels[id] = level + 1
                lists[parent, default: []].append(id)
            } else {
                levels[id] = 0
                roots.append(id)
            }
        }
        self.depth = levels
        self.roots = roots
        children = lists
    }
    func idea(_ id: IdeaID) -> Idea {
        // All IDs in the projection came from this immutable, validated index.
        map.ideas[tree.positions[id]!]
    }
    func card(_ id: IdeaID) -> BoardCard {
        idea(id).diagram.cardType(hasChildren: tree.children[id] != nil, root: depth[id] == 0)
    }

    mutating func addRelationships() {
        for connection in map.connections {
            guard let a = nodes[connection.from], let b = nodes[connection.to] else { continue }
            links.append(DiagramLink(a.id, b.id, [a.anchor, b.anchor], curved: true, connection: connection))
        }
    }
}
