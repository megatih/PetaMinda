import Foundation

/// An author's diagrams share identities, text and hierarchy with the mind map.
/// Per-window zoom and focus never enter this structure.
public enum DiagramKind: String, CaseIterable, Codable, Sendable {
    case brainstorm, web, groups, organization, radial
}

public enum BoardCard: String, CaseIterable, Codable, Sendable {
    case automatic, idea, group, list
}
public enum DiagramPaper: String, CaseIterable, Codable, Sendable {
    case linen, dotted, grid, white, slate
}

public struct DiagramOptions: Codable, Equatable, Sendable {
    public var compact = false
    public var business = false
    public var boardPaper = DiagramPaper.linen
    public var boardBackground: MapBackdrop?
    public var webPaper = DiagramPaper.dotted
    public var webBackground: MapBackdrop?
    public var webCurves = true
    public var webImages = true
    public var webFitText = true
    public var groupImages = true
    public var groupFitText = true
    public var autoExpand = false
    public init() {}

    public func background(for kind: DiagramKind) -> MapBackdrop? {
        switch kind {
        case .brainstorm: boardBackground
        case .web: webBackground
        default: nil
        }
    }

    var valid: Bool { boardBackground?.isValid != false && webBackground?.isValid != false }
}

/// Manual offsets apply to the layout of this view only. Storing offsets on
/// ideas keeps them with their owners through hierarchy changes and transfers.
public struct IdeaDiagram: Codable, Equatable, Sendable {
    public var card = BoardCard.automatic
    public var small = false
    public var boardOffset = CGSize.zero
    public var webOffset = CGSize.zero
    public var fill: String?
    public var textColor: String?
    public var typeface: String?
    public var pointSize: CGFloat?
    public var bold: Bool?
    public var italic: Bool?
    public var subtitle = ""
    public var vertical: Bool?
    public var importance: CGFloat = 1
    public init() {}

    public func cardType(hasChildren: Bool, root: Bool) -> BoardCard {
        if card != .automatic { return card }
        return hasChildren && !root ? .group : .idea
    }

    var valid: Bool {
        let offsets = [boardOffset, webOffset]
        return offsets.allSatisfy { abs($0.width) <= 1_000_000 && abs($0.height) <= 1_000_000 }
            && (0.1...10).contains(importance) && subtitle.utf8.count <= 16384
            && (8...96).contains(pointSize ?? 18) && (typeface?.utf8.count ?? 0) <= 1024
            && (fill?.utf8.count ?? 0) <= 32 && (textColor?.utf8.count ?? 0) <= 32
    }
}

extension MindMap {
    public mutating func applyDiagram(_ ids: Set<IdeaID>, change: (inout IdeaDiagram) -> Void) throws {
        let tree = try index()
        guard !ids.isEmpty else { throw MapError.missingIdea }
        let values = try ids.map { id -> (Int, IdeaDiagram) in
            guard let i = tree.positions[id] else { throw MapError.missingIdea }
            var draft = ideas[i].diagram
            change(&draft)
            guard draft.valid else { throw MapError.invalidGraph }
            return (i, draft)
        }
        for (i, value) in values { ideas[i].diagram = value }
    }

    public mutating func resetDiagramPositions(_ kind: DiagramKind) throws {
        guard [.brainstorm, .web, .radial].contains(kind) else { throw MapError.invalidGraph }
        for i in ideas.indices where ideas[i].diagram != IdeaDiagram() {
            switch kind {
            case .brainstorm: ideas[i].diagram.boardOffset = .zero
            case .web: ideas[i].diagram.webOffset = .zero
            default: ideas[i].diagram.importance = 1
            }
        }
    }
}

extension MapFile {
    public mutating func setDiagramBackdrop(_ data: Data?, for kind: DiagramKind) throws {
        guard kind == .brainstorm || kind == .web else { throw MapError.invalidGraph }
        var backdrop: MapBackdrop?
        if let data {
            guard !data.isEmpty else { throw MapError.invalidFile }
            guard data.count <= Self.attachmentLimit else { throw MapError.limitExceeded }
            let key = mediaKey(for: data)
            resources[key] = data
            backdrop = MapBackdrop(key: key)
        }
        if kind == .brainstorm {
            map.diagrams.boardBackground = backdrop
        } else {
            map.diagrams.webBackground = backdrop
        }
    }
}
