import Foundation

/// The serialized identifiers are also used by the interchange format.
/// Drawings are generated independently along the current branch geometry.
public enum BranchFinish: String, CaseIterable, Sendable {
    case plain
    case outline = "outlineThin"
    case boldOutline = "outlineThick"
    case parallel = "lines"
    case road
    case dots
    case checkered = "tileSquares"
    case lattice = "tileLattice"
    case hatched = "tileSketchy"
    case brush
    case splash
    case sketched = "handDrawn"
    case arrow = "oneArrow"
    case arrows = "threeArrows"
    case crayon = "handDrawnArrow"
    case lightning
    case pencil
    case pointer = "arm"

    public var title: String {
        switch self {
        case .plain: "Regular"
        case .outline: "Fine Outline"
        case .boldOutline: "Bold Outline"
        case .parallel: "Parallel Lines"
        case .road: "Road"
        case .dots: "Dots"
        case .checkered: "Checks"
        case .lattice: "Lattice"
        case .hatched: "Hatching"
        case .brush: "Brush"
        case .splash: "Splashes"
        case .sketched: "Sketch"
        case .arrow: "Arrow"
        case .arrows: "Three Arrows"
        case .crayon: "Crayon Arrow"
        case .lightning: "Lightning"
        case .pencil: "Pencil"
        case .pointer: "Pointing Hand"
        }
    }
}

extension Idea {
    /// Fragment roots lose their parent while on the clipboard, but retain
    /// the appearance of the branch they came from for Paste Style.
    public var storedFinish: BranchFinish {
        attributes["branchArt"].flatMap(BranchFinish.init(rawValue:)) ?? .plain
    }

    public var branchFinish: BranchFinish {
        get {
            return parent == nil ? .plain : storedFinish
        }
        set {
            attributes["branchArt"] = newValue == .plain ? nil : newValue.rawValue
        }
    }
}
