import CoreGraphics
import Foundation

public struct MapArrangement: Codable, Equatable, Sendable {
    public var automatic = false
    public var compact = false
    public var balanced = true
    public var centered = true
    public var spacing: CGFloat = 1
    public var grid: CGFloat = 20
    public var snap = false

    public init() {}

    var isValid: Bool {
        (0.5...4).contains(spacing) && (2...1000).contains(grid)
    }

    public func snapped(_ point: CGPoint) -> CGPoint {
        guard snap, isValid else { return point }
        return CGPoint(x: (point.x / grid).rounded() * grid, y: (point.y / grid).rounded() * grid)
    }

    public func displayStep(scale: CGFloat) -> CGFloat {
        guard isValid, scale > 0, scale.isFinite else { return 0 }
        let ratio = max(1, 12 / (grid * scale))
        return grid * pow(2, ceil(log2(ratio)))
    }
}

public enum FlowSymbol: String, Codable, CaseIterable, Sendable {
    case terminal = "flowTerminal"
    case process = "flowProcess"
    case decision = "flowDecision"
    case data = "flowData"
    case database = "flowDatabase"
    case document = "flowDocument"
    case disk = "flowDisk"
    case merge = "flowMerge"
    case junction = "flowOr"
    case connector = "flowConnector"
    case predefined = "flowPredefined"

    public var name: String {
        switch self {
        case .terminal: "Start or End"
        case .process: "Process"
        case .decision: "Decision"
        case .data: "Data"
        case .database: "Database"
        case .document: "Document"
        case .disk: "Disk"
        case .merge: "Merge"
        case .junction: "Or"
        case .connector: "Connector"
        case .predefined: "Predefined Process"
        }
    }

    public var size: CGSize {
        switch self {
        case .decision: CGSize(width: 180, height: 104)
        case .junction, .connector: CGSize(width: 74, height: 74)
        case .predefined: CGSize(width: 210, height: 70)
        case .database, .disk, .merge: CGSize(width: 140, height: 98)
        default: CGSize(width: 156, height: 70)
        }
    }
}

extension Idea {
    public var flowSymbol: FlowSymbol? {
        get {
            // A decision box can belong to a branch. Standalone flowchart items remain roots.
            if kind == .box && style.shape == FlowSymbol.decision.rawValue { return .decision }
            return kind == .flow ? FlowSymbol(rawValue: style.shape) : nil
        }
        set { if let newValue, kind == .flow { style.shape = newValue.rawValue } }
    }
}

extension MindMap {
    @discardableResult
    public mutating func addFlow(_ symbol: FlowSymbol, at position: CGPoint, title: String? = nil) throws -> IdeaID
    {
        let fallback = symbol == .connector ? "A" : symbol.name
        let id = try addRoot(kind: .flow, title: title ?? fallback, at: position)
        try modify(id) { item in
            item.flowSymbol = symbol
            item.size = symbol.size
            item.style.fontSize = 16
            item.style.ink = "#306E80"
            item.style.fill = "#E7F6F8"
            item.style.strokeWidth = 2
        }
        return id
    }
}
