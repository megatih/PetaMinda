import CoreGraphics
import MindaGeometry

extension MapScene {
    /// A sloping branch can occupy just a thin band inside a large bounding
    /// rectangle. Inspect the painted path before rejecting a nearby picture.
    package func acceptsArt(in rect: CGRect) -> Bool {
        let area = CGPath(rect: rect, transform: nil)
        for layer in layers where layer.bounds.intersects(rect) {
            switch layer.geometry {
            case .shape(let path, _, _, let width):
                if path.intersects(area) || path.contains(rect.center) { return false }
                if width > 0
                    && path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 2)
                        .intersects(area)
                {
                    return false
                }
            case .line(let path, _, let width, _), .patterned(let path, _, let width, _):
                if path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 2)
                    .intersects(area)
                {
                    return false
                }
            case .marker, .picture: return false
            }
        }
        return true
    }
}
