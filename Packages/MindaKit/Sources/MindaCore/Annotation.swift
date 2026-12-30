import CoreGraphics
import Foundation

public enum MapAnnotation: Hashable, Sendable {
    case connection(String)
    case boundary(String)

    public var id: String {
        switch self {
        case .connection(let id), .boundary(let id): id
        }
    }
}

public enum LinePattern: String, Codable, CaseIterable, Sendable {
    case solid, dashed, dots, dashDot
}

public enum LinkRoute: String, Codable, CaseIterable, Sendable {
    case curved, straight, orthogonal
    case horizontalCurve, verticalCurve, horizontalElbow, verticalElbow

    public var title: String {
        switch self {
        case .curved: "Curve"
        case .straight: "Straight"
        case .orthogonal: "Automatic Elbow"
        case .horizontalCurve: "Horizontal Curve"
        case .verticalCurve: "Vertical Curve"
        case .horizontalElbow: "Horizontal Elbow"
        case .verticalElbow: "Vertical Elbow"
        }
    }
}

public enum LinkMarker: String, Codable, CaseIterable, Sendable {
    case none, classic, open, circle, diamond, bar
}

public struct LinkAppearance: Codable, Equatable, Sendable {
    public var pattern: LinePattern = .solid
    public var route: LinkRoute = .curved
    public var start: LinkMarker = .none
    public var startSize: CGFloat = 12
    public var endSize: CGFloat = 12
    public var opacity: CGFloat = 1
    public var labelStyle = IdeaStyle()

    public init() {}

    var isValid: Bool {
        (0...1).contains(opacity) && (1...512).contains(startSize) && (1...512).contains(endSize)
            && (1...4096).contains(labelStyle.fontSize)
    }
}

public enum BoundaryShape: String, Codable, CaseIterable, Sendable {
    case outline, rounded, cloud, ellipse
}

public struct Boundary: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var members: [IdeaID]
    public var shape: BoundaryShape = .outline
    public var includesDescendants = true
    public var ink = "#38758D"
    public var fill = "#7BCAD9"
    public var fillOpacity: CGFloat = 0.14
    public var width: CGFloat = 2
    public var pattern: LinePattern = .solid
    public var padding: CGFloat = 25
    public var layer: Int = -1
    public var labelStyle = IdeaStyle()
    public init(id: String = UUID().uuidString, members: [IdeaID], title: String = "") {
        self.id = id
        self.members = members
        self.title = title
    }

    var isValid: Bool {
        !members.isEmpty && members.count == Set(members).count && (0...1).contains(fillOpacity)
            && (0...1024).contains(padding) && (0...1000).contains(width)
            && (1...4096).contains(labelStyle.fontSize)
    }
}

extension MindMap {
    @discardableResult
    public mutating func connect(_ a: IdeaID, to b: IdeaID, title: String = "") throws -> String {
        guard a != b else { throw MapError.invalidGraph }
        guard let origin = idea(a), let target = idea(b) else { throw MapError.missingIdea }
        var link = Connection(from: a, to: b)
        link.title = title
        link.relative = true
        link.dashed = false
        var paint = LinkAppearance()
        if origin.kind == .flow || target.kind == .flow { paint.route = .orthogonal }
        link.appearance = paint
        theme.rules?.style(&link, paper: theme.paper)
        connections.append(link)
        return link.id
    }

    @discardableResult
    public mutating func enclose(_ ids: Set<IdeaID>, title: String = "") throws -> String {
        let members = try index().traversal.filter(ids.contains)
        guard !members.isEmpty, members.count == ids.count else { throw MapError.missingIdea }
        var item = Boundary(members: members, title: title)
        if let first = idea(members[0]) {
            item.ink = first.style.ink
            item.fill = first.style.ink
        }
        theme.rules?.style(&item, ink: item.ink, paper: theme.paper)
        boundaries.append(item)
        return item.id
    }

    public mutating func setMembers(_ ids: Set<IdeaID>, of group: String) throws {
        let members = try index().traversal.filter(ids.contains)
        guard !members.isEmpty, members.count == ids.count else { throw MapError.missingIdea }
        try changeBoundary(group) { $0.members = members }
    }

    public mutating func changeBoundary(_ id: String, _ mutation: (inout Boundary) -> Void) throws {
        guard let offset = boundaries.firstIndex(where: { $0.id == id }) else { throw MapError.missingIdea }
        mutation(&boundaries[offset])
    }

    public mutating func changeConnection(_ id: String, _ mutation: (inout Connection) -> Void) throws {
        guard let offset = connections.firstIndex(where: { $0.id == id }) else { throw MapError.missingIdea }
        mutation(&connections[offset])
    }

    public mutating func removeAnnotation(_ annotation: MapAnnotation) throws {
        switch annotation {
        case .connection(let id):
            guard let offset = connections.firstIndex(where: { $0.id == id }) else { throw MapError.missingIdea }
            connections.remove(at: offset)
        case .boundary(let id):
            guard let offset = boundaries.firstIndex(where: { $0.id == id }) else { throw MapError.missingIdea }
            boundaries.remove(at: offset)
        }
    }

    public mutating func adjustTip(_ id: IdeaID, by amount: CGSize) throws {
        try modify(id) { idea in
            guard idea.parent != nil else { throw MapError.invalidGraph }
            idea.position = idea.position.offset(by: amount)
            idea.targetPoint = idea.targetPoint?.offset(by: amount)
        }
        for i in ideas.indices where ideas[i].parent == id {
            ideas[i].sourcePoint = ideas[i].sourcePoint?.offset(by: amount)
        }
    }

    public mutating func setGuides(_ handles: [CGPoint], on id: IdeaID) throws {
        try modify(id) { idea in
            guard idea.parent != nil else { throw MapError.invalidGraph }
            idea.guides = handles
            idea.attributes["relativeControls"] = nil
        }
    }
}

extension Connection {
    public var paint: LinkAppearance {
        get {
            if let appearance { return appearance }
            var fallback = LinkAppearance()
            fallback.pattern = dashed ? .dashed : .solid
            fallback.startSize = max(9, min(512, width * 5))
            fallback.endSize = fallback.startSize
            return fallback
        }
        set {
            appearance = newValue
            dashed = newValue.pattern == .dashed
        }
    }
}
