import Foundation

public enum ChildMapError: LocalizedError, Equatable {
    case chooseBranch, saveFirst, crossing
    public var errorDescription: String? {
        switch self {
        case .chooseBranch: "Select one branch with ideas beneath it."
        case .saveFirst: "Save the current map before moving a branch to a linked map."
        case .crossing:
            "A relationship, dependency or boundary spans the two maps. Move its endpoints onto the same map first."
        }
    }
}

/// Prepare both results in memory. The caller must save the child successfully
/// before committing the parent in a single revision-checked edit.
public struct ChildMap: Sendable {
    public let parent: MapFile
    public let child: MapFile
    public let parentID: UUID
    public let childID: UUID

    public init(_ file: MapFile, at branch: IdeaID, parentName: String, childName: String) throws {
        let tree = try file.map.index()
        guard tree.parents[branch] != nil, tree.children[branch] != nil else { throw ChildMapError.chooseBranch }
        let subtree = tree.descendants(of: [branch])
        let moved = subtree.subtracting([branch])
        func spans(_ ids: [IdeaID]) -> Bool {
            !moved.isDisjoint(with: ids) && ids.contains { !subtree.contains($0) }
        }
        guard !file.map.connections.contains(where: { spans([$0.from, $0.to]) }),
            !file.map.ideas.contains(where: { item in
                item.task?.predecessors.contains(where: { spans([item.id, $0.source]) }) == true
            }),
            !file.map.boundaries.contains(where: { spans($0.members) })
        else { throw ChildMapError.crossing }

        let back = UUID(), forward = UUID()
        parentID = back
        childID = forward
        let fragment = try MapFragment(file, ids: [branch])
        var next = MapFile(map: fragment.map, resources: fragment.resources)
        next.map.theme = file.map.theme
        next.map.scheduleOptions = file.map.scheduleOptions
        next.map.arrangement = file.map.arrangement
        next.map.space = file.map.space
        next.map.space.saved = nil
        next.map.hiddenDetails = file.map.hiddenDetails
        try next.map.modify(branch) { idea in
            idea.kind = .central
            idea.collapsed = false
            idea.isHidden = false
            idea.labelOffset = nil
            if idea.size == .zero { idea.size = CGSize(width: 195, height: 84) }
            idea.content.links.append(MapLink(name: parentName, kind: .child, localID: back))
        }
        try next.validate()
        child = next
        parent = try file.edited { result in
            result.map.boundaries.removeAll { !moved.isDisjoint(with: $0.members) }
            result.map.discard(moved)
            try result.map.modify(branch) { idea in
                idea.collapsed = false
                idea.content.links.append(MapLink(name: childName, kind: .child, localID: forward))
            }
        }
    }
}
