import CoreGraphics
import Foundation
import MindaCore

extension BranchLayout {
    public func angle(for picture: Picture, in map: MindMap) -> CGFloat {
        let adjustment = picture.rotation.truncatingRemainder(dividingBy: 360) * .pi / 180
        guard picture.followsBranch == true, let id = picture.owner, let branch = branches[id] else {
            return adjustment
        }
        let fraction = picture.relative ? picture.frame.minX : 0.5
        let placement = map.metadata["model"] == nil ? branch.curve.at(fraction) : branch.curve.onChord(fraction)
        let angle = placement.angle
        return adjustment + (angle > .pi / 2 ? angle - .pi : angle < -.pi / 2 ? angle + .pi : angle)
    }
}

extension MindMap {
    /// Convert between absolute and branch-relative coordinates without moving
    /// the image. The translation remains editable independently of its anchor.
    public mutating func attachPicture(_ id: String, to owner: IdeaID?) throws {
        let layout = try BranchLayout(self)
        guard let slot = pictures.firstIndex(where: { $0.id == id }) else { throw MapError.missingIdea }
        var image = pictures[slot]
        let area = layout.frame(for: image, in: self)
        let angle = layout.angle(for: image, in: self)
        image.owner = owner
        image.relative = false
        image.offset = .zero
        image.frame = area
        if let owner {
            guard let node = idea(owner) else { throw MapError.missingIdea }
            if node.kind == .branch {
                image.relative = true
                image.frame.origin = CGPoint(x: 0.5, y: 0)
                let anchor = layout.frame(for: image, in: self)
                image.offset = CGPoint(x: area.midX - anchor.midX, y: area.midY - anchor.midY)
            } else {
                image.frame.origin.x -= node.position.x - node.size.width / 2
                image.frame.origin.y -= node.position.y - node.size.height / 2
            }
        }
        image.rotation = 0
        image.rotation = (angle - layout.angle(for: image, in: self)) * 180 / .pi
        pictures[slot] = image
    }
}
