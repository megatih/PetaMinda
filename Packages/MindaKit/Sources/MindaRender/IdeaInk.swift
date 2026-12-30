import CoreGraphics
import MindaCore
import MindaGeometry

/// One idea's paths before global layer order, annotations and collision
/// resolution. Does not retain the previous map or any reference to its owner.
struct IdeaInk {
    let paint: [MapScene.Layer]
    let layer: Int
    let rank: Int?
    let area: CGRect
    let label: CGRect?
    let measure: PreviewMeasure
}

extension MapScene {
    func canShareInk(with next: MindMap) -> Bool {
        !ink.isEmpty && map.id == next.id && map.theme == next.theme
            && map.metadata["model"] == next.metadata["model"]
    }

    /// Branch layout resolves width, endpoints, hidden siblings, fork spacing
    /// and inherited curvature. Equality covers all of those dependencies.
    func ink(for idea: Idea, rank: Int?, in next: BranchLayout) -> IdeaInk? {
        let id = idea.id
        guard let i = layout.index.positions[id], let drawing = ink[i],
            drawing.rank == rank, map.ideas[i] == idea,
            layout.branches[id] == next.branches[id]
        else { return nil }
        return drawing
    }
}

extension SceneBuilder {
    func apply(_ drawing: IdeaInk, to id: IdeaID, slot: Int) {
        ink[slot] = drawing
        layers.append(contentsOf: drawing.paint)
        for item in drawing.paint { bounds = bounds.union(item.bounds) }
        regions[id] = drawing.area
        labelBounds[id] = drawing.label
        ideaLayers[id] = drawing.layer
        measure.include(drawing.measure)
    }
}
