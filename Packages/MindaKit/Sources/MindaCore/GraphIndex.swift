import CoreGraphics
import Foundation

public enum MapError: LocalizedError, Equatable, Sendable {
    case invalidGraph, missingIdea, lastRoot, invalidFile, unsupportedVersion, limitExceeded, missingResource

    public var errorDescription: String? {
        switch self {
        case .invalidGraph: "This map has invalid connections or geometry."
        case .missingIdea: "Select an idea in the active map."
        case .lastRoot: "Keep at least one central idea in the map."
        case .invalidFile: "The map is incomplete or damaged. Try another copy."
        case .unsupportedVersion: "This document uses an unsupported format version."
        case .limitExceeded: "The document exceeds the supported size."
        case .missingResource: "A referenced file is missing from the document."
        }
    }
}

extension CGPoint {
    public var isMapPoint: Bool { abs(x) <= 100_000_000 && abs(y) <= 100_000_000 }
    public func offset(by amount: CGSize) -> CGPoint {
        CGPoint(x: x + amount.width, y: y + amount.height)
    }
}

extension CGSize {
    public var isMapSize: Bool { (0...1_000_000).contains(width) && (0...1_000_000).contains(height) }
}

/// A derived, throwaway index. Build once per edited revision and share across projections.
public struct GraphIndex: Sendable {
    public let positions: [IdeaID: Int]
    public let children: [IdeaID: [IdeaID]]
    public let roots: [IdeaID]
    public let depth: [IdeaID: Int]
    public let visible: [IdeaID]
    let hidden: Set<IdeaID>
    public let traversal: [IdeaID]
    public let parents: [IdeaID: IdeaID]

    fileprivate init(_ map: MindMap) throws {
        guard map.space.valid, map.diagrams.valid, map.filtersValid, map.backdrop?.isValid != false,
            map.arrangement.isValid, map.theme.rules?.valid != false,
            !map.ideas.isEmpty,
            !map.theme.palette.isEmpty, !map.theme.widths.isEmpty,
            map.theme.widths.allSatisfy({ (0...1000).contains($0) })
        else { throw MapError.invalidGraph }
        guard map.ideas.count <= 200_000,
            map.pictures.count + map.connections.count + map.boundaries.count <= 200_000
        else {
            throw MapError.limitExceeded
        }
        let tagIDs = try map.validTags()
        var used = Set<String>()
        func reserve(_ key: String) throws {
            guard !key.isEmpty, key.utf8.count <= 1024, used.insert(key).inserted else {
                throw MapError.invalidGraph
            }
        }
        try map.containerIDs.forEach(reserve)
        var slots: [IdeaID: Int] = [:]
        var descendants: [IdeaID: [IdeaID]] = [:]
        var first: [IdeaID] = []
        var origin = [IdeaID: IdeaID]()
        for (offset, idea) in map.ideas.enumerated() {
            try reserve(idea.id)
            guard idea.spatial.valid, idea.diagram.valid, idea.supplements?.isValid(tagIDs) != false,
                idea.icons.count <= 128,
                idea.icons.allSatisfy(Idea.validIcon),
                (6...192).contains(idea.iconSize ?? 24), idea.position.isMapPoint, idea.size.isMapSize,
                idea.labelOffset?.isMapPoint != false,
                (0...1).contains(idea.style.fillOpacity ?? 1),
                (1...4096).contains(idea.style.fontSize), (0...1000).contains(idea.style.strokeWidth),
                [idea.style.startWidth, idea.style.endWidth].compactMap({ $0 }).allSatisfy({
                    (0...1000).contains($0)
                }),
                (idea.labelRuns?.count ?? 0) <= 4096,
                idea.labelRuns?.allSatisfy({ (1...4096).contains($0.size) && $0.family.utf8.count <= 1024 })
                    != false,
                idea.guides.allSatisfy(\.isMapPoint), idea.guides.count <= 4096,
                idea.sourcePoint?.isMapPoint != false, idea.targetPoint?.isMapPoint != false
            else { throw MapError.invalidGraph }
            slots[idea.id] = offset
            if let parent = idea.parent {
                guard let edge = idea.incomingID else { throw MapError.invalidGraph }
                try reserve(edge)
                descendants[parent, default: []].append(idea.id)
                origin[idea.id] = parent
            } else {
                guard idea.incomingID == nil else { throw MapError.invalidGraph }
                first.append(idea.id)
            }
        }
        for (parent, ids) in descendants where ids.count > 1 {
            descendants[parent] = ids.sorted {
                map.ideas[slots[$0]!].order < map.ideas[slots[$1]!].order
            }
        }

        // Since every child has at most one parent, unreachable vertices are cycles or orphans.
        var levels: [IdeaID: Int] = [:]
        first.sort { map.ideas[slots[$0]!].order < map.ideas[slots[$1]!].order }
        var shown: [IdeaID] = []
        var excluded = Set<IdeaID>()
        var all: [IdeaID] = []
        var pending = first.reversed().map { ($0, 0, true) }
        while let (id, level, showing) = pending.popLast() {
            levels[id] = level
            all.append(id)
            let node = map.ideas[slots[id]!]
            if node.isHidden || node.parent.map(excluded.contains) == true { excluded.insert(id) }
            let visible = showing && !node.isHidden
            if visible { shown.append(id) }
            let expose = visible && !node.collapsed
            for child in (descendants[id] ?? []).reversed() {
                pending.append((child, level + 1, expose))
            }
        }
        guard levels.count == slots.count else { throw MapError.invalidGraph }
        for link in map.connections {
            try reserve(link.id)
            guard link.from != link.to, slots[link.from] != nil, slots[link.to] != nil,
                (0...1000).contains(link.width), link.points.count <= 4096, link.points.allSatisfy(\.isMapPoint),
                link.appearance?.isValid != false
            else {
                throw MapError.invalidGraph
            }
        }
        var membership = 0
        for group in map.boundaries {
            try reserve(group.id)
            membership += group.members.count
            guard membership <= 500_000 else { throw MapError.limitExceeded }
            guard group.isValid, group.members.allSatisfy({ slots[$0] != nil }) else {
                throw MapError.invalidGraph
            }
        }
        for picture in map.pictures {
            try reserve(picture.id)
            guard picture.owner.map({ slots[$0] != nil }) != false,
                (picture.alternateText?.utf8.count ?? 0) <= 4096,
                picture.frame.origin.isMapPoint, picture.frame.size.isMapSize, picture.rotation.isFinite,
                picture.offset.isMapPoint, (0...1000).contains(picture.strokeWidth ?? 0)
            else { throw MapError.invalidGraph }
        }
        guard map.scheduleOptions.valid else { throw ScheduleError.invalidTime }
        if map.ideas.contains(where: { $0.task != nil }) { _ = try ScheduleNetwork(map) }
        try map.validateDecks(slots)
        hidden = excluded
        positions = slots
        children = descendants
        roots = first
        depth = levels
        visible = shown
        traversal = all
        parents = origin
    }

    public func descendants(of selection: Set<IdeaID>) -> Set<IdeaID> {
        var result = Set<IdeaID>()
        var queue = Array(selection)
        while let id = queue.popLast() {
            guard positions[id] != nil, result.insert(id).inserted else { continue }
            queue.append(contentsOf: children[id] ?? [])
        }
        return result
    }
}

extension MindMap {
    public func index() throws -> GraphIndex { try GraphIndex(self) }
}
