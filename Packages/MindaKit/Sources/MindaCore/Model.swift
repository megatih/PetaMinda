import CoreGraphics
import Foundation

public typealias IdeaID = String

public enum IdeaKind: String, Codable, Sendable {
    case central, branch, box, floating, flow
}

/// Document colors are sRGB. Text sizes and line widths are in unscaled document points.
public struct IdeaStyle: Codable, Equatable, Sendable {
    public var ink = "#287FC6"
    public var text = "#20314A"
    public var fill = "#FFFFFF"
    public var fillOpacity: CGFloat?
    public var fontFamily = ""
    public var fontSize: CGFloat = 17
    public var bold = false
    public var italic = false
    public var underline = false
    public var alignment = "center"
    public var variant = "normal"
    public var shape = "rectangle"
    public var rounded = true
    public var strokeWidth: CGFloat = 2
    public var startWidth: CGFloat?
    public var endWidth: CGFloat?
    public var spacing: CGFloat = 0
    public var layer = 0

    public init() {}
}

public struct MapTheme: Codable, Equatable, Sendable {
    public var name = "Lagoon"
    public var paper = "#FFFFFF"
    public var palette = ["#0C9188", "#E58229", "#5376D5", "#CA5287", "#7A60BE", "#639C42", "#DB5851", "#2196B4"]
    public var widths: [CGFloat] = [18, 7, 3, 1.6]
    public var organic = 2
    public var shadows = false
    public var showIcons = true
    public internal(set) var rules: DesignRules?
    public init() {}
}

/// A single idea carries its incoming branch as a separate, stable interchange identity.
/// Position is the tip for an open branch and the center for a boxed or central idea.
public struct Idea: Codable, Equatable, Identifiable, Sendable {
    public var id: IdeaID
    public var parent: IdeaID?
    public var incomingID: String?
    public var kind: IdeaKind
    public var title: String
    public var position: CGPoint
    public var size: CGSize
    public var style = IdeaStyle()
    public var acceptsFill: Bool { kind != .branch && imageKey == nil }
    public var effectiveFill: CGFloat {
        guard acceptsFill, style.fill != "none" else { return 0 }
        return style.fillOpacity ?? (kind == .floating ? 0 : 1)
    }
    public var order = 0
    public var guides: [CGPoint] = []
    public var sourcePoint: CGPoint?
    public var targetPoint: CGPoint?
    public var imageKey: String?
    public var icons: [String] = []
    public var iconSize: CGFloat?
    public var task: PlanItem?
    private var spatialHint: SpatialIdea?
    public var spatial: SpatialIdea {
        get { spatialHint ?? SpatialIdea() }
        set { spatialHint = newValue == SpatialIdea() ? nil : newValue }
    }
    private var diagramHints: IdeaDiagram?
    public var diagram: IdeaDiagram {
        get { diagramHints ?? IdeaDiagram() }
        set { diagramHints = newValue == IdeaDiagram() ? nil : newValue }
    }
    public var collapsed = false
    public var pinned = false
    public var richTitle: String?
    public var labelRuns: [LabelRun]?
    public var labelOffset: CGPoint?
    public var styledTitle: [LabelRun]? {
        guard let runs = labelRuns, !runs.isEmpty, runs.map(\.text).joined() == title else { return nil }
        return runs
    }
    public var attributes: [String: String] = [:]
    var supplements: IdeaContent?
    public var content: IdeaContent {
        get { supplements ?? IdeaContent() }
        set { supplements = newValue.hasDetails ? newValue : nil }
    }
    public var isHidden: Bool {
        get { attributes["isHidden"] == "true" }
        set { attributes["isHidden"] = newValue ? "true" : nil }
    }

    public init(
        id: IdeaID = UUID().uuidString, parent: IdeaID? = nil,
        kind: IdeaKind? = nil, title: String, position: CGPoint = .zero
    ) {
        self.id = id
        self.parent = parent
        self.incomingID = parent == nil ? nil : UUID().uuidString
        self.kind = kind ?? (parent == nil ? .central : .branch)
        self.title = title
        self.position = position
        switch self.kind {
        case .branch: self.size = .zero
        case .central:
            self.size = CGSize(width: 200, height: 80)
            style.fontSize = 24
            style.bold = true
            style.ink = "#125E65"
            style.fill = "#E3F6F3"
        case .box, .floating, .flow: self.size = CGSize(width: 150, height: 54)
        }
    }
}

public struct Connection: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var from: IdeaID
    public var to: IdeaID
    public var title = ""
    public var ink = "#52677F"
    public var width: CGFloat = 2
    public var dashed = true
    public var arrowhead = "classic"
    public var appearance: LinkAppearance?
    public var points: [CGPoint] = []
    public var relative = false
    public var layer = 0

    public init(id: String = UUID().uuidString, from: IdeaID, to: IdeaID) {
        self.id = id
        self.from = from
        self.to = to
    }
}

public struct Picture: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var owner: IdeaID?
    public var key: String
    public var frame: CGRect
    public var offset = CGPoint.zero
    public var relative = false
    public var rotation: CGFloat = 0
    public var strokeWidth: CGFloat?
    public var layer = 0
    public var caption = ""
    /// Spoken alternative to the picture, independent of the visible caption.
    public var alternateText: String?
    public var editor: String?
    public var workbook: String?
    public var sourceKey: String?
    public var followsBranch: Bool?

    public init(id: String = UUID().uuidString, owner: IdeaID?, key: String, frame: CGRect) {
        self.id = id
        self.owner = owner
        self.key = key
        self.frame = frame
    }
}

public struct MindMap: Codable, Equatable, Sendable {
    public var id = UUID()
    public var ideas: [Idea]
    public var connections: [Connection] = []
    private var groups: [Boundary]?
    public var boundaries: [Boundary] {
        get { groups ?? [] }
        set { groups = newValue.isEmpty ? nil : newValue }
    }
    public var pictures: [Picture] = []
    private var artwork: [String: ArtCredit]?
    public package(set) var artworkCredits: [String: ArtCredit] {
        get { artwork ?? [:] }
        set { artwork = newValue.isEmpty ? nil : newValue }
    }
    public var backdrop: MapBackdrop?
    private var stageSpace: SpatialSettings?
    public var space: SpatialSettings {
        get { stageSpace ?? SpatialSettings() }
        set { stageSpace = newValue == SpatialSettings() ? nil : newValue }
    }
    private var diagramOptions: DiagramOptions?
    public var diagrams: DiagramOptions {
        get { diagramOptions ?? DiagramOptions() }
        set { diagramOptions = newValue == DiagramOptions() ? nil : newValue }
    }
    private var arrangementSettings: MapArrangement?
    public var arrangement: MapArrangement {
        get { arrangementSettings ?? MapArrangement() }
        set { arrangementSettings = newValue == MapArrangement() ? nil : newValue }
    }
    private var shows: PresentationLibrary?
    public var presentations: PresentationLibrary {
        get { shows ?? PresentationLibrary() }
        set { shows = newValue == PresentationLibrary() ? nil : newValue }
    }
    public var presentationDefaults: DeckSettings?
    private var project: ScheduleOptions?
    public var scheduleOptions: ScheduleOptions {
        get { project ?? ScheduleOptions() }
        set { project = newValue == ScheduleOptions() ? nil : newValue }
    }
    private var filters: [SavedFilter]?
    public var savedFilters: [SavedFilter] {
        get { filters ?? [] }
        set { filters = newValue.isEmpty ? nil : newValue }
    }
    private var tagLibrary: [MapTag]?
    public var tags: [MapTag] {
        get { tagLibrary ?? [] }
        set { tagLibrary = newValue.isEmpty ? nil : newValue }
    }
    private var timeBadgesOnly: Bool?
    public var taskBadges: TaskBadgeMode {
        get { hiddenDetails.contains(.tasks) ? .hidden : (timeBadgesOnly == true ? .timeMap : .all) }
        set {
            timeBadgesOnly = newValue == .timeMap ? true : nil
            if newValue == .hidden { hiddenDetails.insert(.tasks) } else { hiddenDetails.remove(.tasks) }
        }
    }
    private var hiddenContent: Set<DetailKind>?
    public var hiddenDetails: Set<DetailKind> {
        get { hiddenContent ?? [] }
        set { hiddenContent = newValue.isEmpty ? nil : newValue }
    }
    public var theme = MapTheme()
    public var metadata: [String: String] = [:]
    public var containerIDs: [String] = []

    public var title: String { ideas.first(where: { $0.parent == nil })?.title ?? "" }

    public init(title: String = "Central Idea", id: String = UUID().uuidString) {
        ideas = [Idea(id: id, title: title)]
    }

    public func idea(_ id: IdeaID) -> Idea? { ideas.first { $0.id == id } }
}

/// Binary data lives outside graph JSON. Copies share storage until an edit changes it.
public struct MapFile: Equatable, Sendable {
    public var map: MindMap
    public var resources: [String: Data]

    public init(map: MindMap = MindMap(), resources: [String: Data] = [:]) {
        self.map = map
        self.resources = resources
    }

    public var referencedKeys: Set<String> {
        var keys = Set(
            map.pictures.map(\.key) + map.ideas.compactMap(\.imageKey) + map.pictures.compactMap(\.workbook))
        keys.formUnion(map.presentations.resourceKeys)
        if let key = map.backdrop?.key { keys.insert(key) }
        if let key = map.diagrams.boardBackground?.key { keys.insert(key) }
        if let key = map.diagrams.webBackground?.key { keys.insert(key) }
        keys.formUnion(map.pictures.compactMap(\.sourceKey))
        for idea in map.ideas {
            if !idea.icons.isEmpty { keys.formUnion(idea.icons.compactMap(Idea.customIconKey)) }
            if let content = idea.supplements {
                keys.formUnion(content.links.compactMap(\.resourceKey))
            }
        }
        return keys
    }

    public func validate() throws {
        _ = try map.index()
        for (key, credit) in map.artworkCredits {
            guard ResourceName.valid(key), credit.isValid, resources[key] != nil else {
                throw MapError.invalidFile
            }
        }
        for key in referencedKeys {
            guard resources[key] != nil else { throw MapError.missingResource }
        }
    }

    public func edited(_ change: (inout MapFile) throws -> Void) throws -> MapFile {
        var candidate = self
        try change(&candidate)
        // Keep legacy package members intact. Only collect unreferenced bytes
        // that PetaMinda itself added as user media.
        if !resources.isEmpty {
            for key in referencedKeys.subtracting(candidate.referencedKeys) {
                if key.hasPrefix("media/") { candidate.resources[key] = nil }
                if !candidate.map.artworkCredits.isEmpty { candidate.map.artworkCredits[key] = nil }
            }
        }
        try candidate.validate()
        return candidate
    }
}

package enum ResourceName {
    package static func valid(_ key: String) -> Bool {
        guard key.utf8.count <= 1024, !key.contains("\\"), !key.contains(":"), !key.contains("\0") else {
            return false
        }
        let parts = key.split(separator: "/", omittingEmptySubsequences: false)
        return !parts.isEmpty && parts.allSatisfy { !$0.isEmpty && $0 != ".." && $0 != "." }
    }
}
