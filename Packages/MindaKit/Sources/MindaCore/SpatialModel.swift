import Foundation

public enum ObjectCategory: String, CaseIterable, Sendable {
    case nature, learning, workshop, business, travel, discovery
    public var title: String { rawValue.capitalized }
}

/// Independent illustrations. Raw values are part of the native format.
public enum SpatialObject: String, Codable, CaseIterable, Sendable {
    case sprout, tree, pine, flower, cactus, mountain, mushroom, cloud
    case book, pencil, diploma, cap, globe, microscope, rocket, atom
    case gear, camera, monitor, speaker, bulb, hammer, brush, palette
    case briefcase, flag, calendar, chart, trophy, clock, envelope, target
    case house, tower, bridge, windmill, boat, plane, train, balloon
    case compass, tent, campfire, telescope, planet, star, moon, crystal

    public var title: String {
        switch self {
        case .cap: "Graduation Cap"
        case .bulb: "Light Bulb"
        case .tower: "Lighthouse"
        case .balloon: "Hot Air Balloon"
        case .boat: "Sailboat"
        default: rawValue.capitalized
        }
    }
    public var category: ObjectCategory {
        switch self {
        case .sprout, .tree, .pine, .flower, .cactus, .mountain, .mushroom, .cloud: .nature
        case .book, .pencil, .diploma, .cap, .globe, .microscope, .rocket, .atom: .learning
        case .gear, .camera, .monitor, .speaker, .bulb, .hammer, .brush, .palette: .workshop
        case .briefcase, .flag, .calendar, .chart, .trophy, .clock, .envelope, .target: .business
        case .house, .tower, .bridge, .windmill, .boat, .plane, .train, .balloon: .travel
        case .compass, .tent, .campfire, .telescope, .planet, .star, .moon, .crystal: .discovery
        }
    }
}

private func bounded(_ vector: SIMD3<Float>) -> Bool {
    abs(vector.x) <= 500_000_000 && abs(vector.y) <= 500_000_000 && abs(vector.z) <= 500_000_000
}

public struct SpatialIdea: Codable, Equatable, Sendable {
    public var object: SpatialObject?
    public var offset: SIMD3<Float> = .zero
    public var yaw: Float = 0
    public var scale: Float = 1
    public init() {}
    var valid: Bool { bounded(offset) && abs(yaw) <= 360 && (0.1...10).contains(scale) }
}

public struct Orbit: Codable, Equatable, Sendable {
    public var target: SIMD3<Float> = .zero
    public var distance: Float = 850
    /// Angles in degrees. The camera turns around the vertical (Y) axis.
    public var yaw: Float = -12
    public var elevation: Float = 54
    public init() {}
    public var valid: Bool {
        bounded(target) && (5...5_000_000_000).contains(distance)
            && abs(yaw) <= 360 && (-88...88).contains(elevation)
    }
}

public enum SpatialLabels: String, Codable, CaseIterable, Sendable {
    case automatic, main, selection, off
    public var title: String {
        switch self {
        case .automatic: "Automatic"
        case .main: "Main Ideas"
        case .selection: "Selection"
        case .off: "Off"
        }
    }
}

public struct SpatialSettings: Codable, Equatable, Sendable {
    public var sky = SkyTheme.studio
    public var labels = SpatialLabels.automatic
    public var zoomLocked = false
    public var showObjects = true
    public var showLinks = true
    public var showImages = true
    public var saved: Orbit?
    public init() {}
    var valid: Bool { saved?.valid != false }
}

extension MindMap {
    public mutating func adjustSpatial(_ ids: Set<IdeaID>, _ change: (inout SpatialIdea) -> Void) throws {
        let tree = try index()
        guard !ids.isEmpty, ids.allSatisfy({ tree.positions[$0] != nil }) else { throw MapError.missingIdea }
        var updates = [(Int, SpatialIdea)]()
        for key in ids {
            guard let slot = tree.positions[key] else { throw MapError.missingIdea }
            var value = ideas[slot].spatial
            change(&value)
            guard value.valid else { throw MapError.invalidGraph }
            updates.append((slot, value))
        }
        for (slot, value) in updates { ideas[slot].spatial = value }
    }
    public mutating func setObject(_ model: SpatialObject?, on ids: Set<IdeaID>) throws {
        try adjustSpatial(ids) { $0.object = model }
    }
    public mutating func shiftSpatial(_ ids: Set<IdeaID>, by delta: SIMD3<Float>) throws {
        try adjustSpatial(ids) { $0.offset += delta }
    }
    public mutating func resetSpace() throws {
        for i in ideas.indices { ideas[i].spatial = SpatialIdea() }
        space = SpatialSettings()
    }
}
