import CoreGraphics
import Foundation
import ImageIO
import MindaCore
import MindaGeometry

public enum IMXWriter {
    /// Build a conventional graph archive from the current document. The
    /// optional renderer receives the *interchange* graph so a thumbnail
    /// can't promise an element the copy does not contain.
    public static func write(_ file: MapFile, thumbnail: ((MapFile) throws -> Data)? = nil) throws -> ExchangeFile
    {
        try Task.checkCancellation()
        guard file.resources[".protected"] == nil else { throw MapError.unsupportedVersion }
        try file.validate()
        let builder = try IMXBuilder(file)
        let members = try builder.members()
        var entries = members
        let reread = try IMXReader.read(members: entries)
        guard reread.map.ideas.count == file.map.ideas.count,
            reread.map.connections.count == file.map.connections.count,
            reread.map.pictures.count >= file.map.pictures.count
        else { throw MapError.invalidGraph }
        if let thumbnail {
            let data = try thumbnail(reread)
            guard data.starts(with: [137, 80, 78, 71, 13, 10, 26, 10]),
                let source = CGImageSourceCreateWithData(data as CFData, nil),
                CGImageSourceGetCount(source) == 1, CGImageSourceGetStatus(source) == .statusComplete
            else { throw MapError.invalidFile }
            entries["thumbnail.png"] = data
        }
        return ExchangeFile(data: try MapArchive.pack(entries), notices: builder.notices)
    }
}

final class IMXBuilder {
    let file: MapFile
    let map: MindMap
    let tree: GraphIndex
    let layout: BranchLayout
    let base: MindMap?
    let original: [IdeaID: Idea]
    let oldCells: [String: XMLTree]
    let layer: String
    let parent: String
    let tags: [UUID: MapTag]
    var notices = Set<ExchangeNotice>()
    var media = [String: Data]()
    var names = [String: String]()
    private var next = 1_000_000_000

    init(_ file: MapFile) throws {
        self.file = file
        map = file.map
        tree = try file.map.index()
        var visible = file.map
        for i in visible.ideas.indices {
            visible.ideas[i].collapsed = false
            if visible.ideas[i].isHidden { visible.ideas[i].isHidden = false }
        }
        layout = try BranchLayout(visible)
        tags = Dictionary(uniqueKeysWithValues: map.tags.map { ($0.id, $0) })
        let legacy = try? IMXReader.read(members: file.resources).map
        base = legacy
        original = Dictionary(uniqueKeysWithValues: (legacy?.ideas ?? []).map { ($0.id, $0) })
        var cells = [String: XMLTree]()
        if legacy != nil, let xml = file.resources["data.xml"],
            let list = try XMLTree.read(xml).child("root")?.children
        {
            for cell in list { cells[try cell.required("id")] = cell }
        }
        oldCells = cells
        let containers = file.map.containerIDs
        parent = containers.first(where: { cells[$0]?["parent"] == nil }) ?? UUID().uuidString
        let container = parent
        layer =
            containers.first(where: { cells[$0]?["parent"] == container }) ?? containers.first(where: {
                $0 != container
            }) ?? UUID().uuidString
        if containers.count > 2 { notices.insert(.metadata) }
        if !file.contentCredits.isEmpty { notices.insert(.credits) }
        if !map.boundaries.isEmpty { notices.insert(.boundary) }
        if map.backdrop != nil { notices.insert(.background) }
        if !map.presentations.decks.isEmpty { notices.insert(.deck) }
        if map.diagrams != DiagramOptions() || map.space != SpatialSettings() || !map.savedFilters.isEmpty {
            notices.insert(.layouts)
        }
        if map.tags.contains(where: { !$0.group.isEmpty }) { notices.insert(.content) }
    }

    func members() throws -> [String: Data] {
        let document = XMLTree("mmGraphModel")
        let root = document.add("root")
        root.add("mxCell", ["id": parent])
        root.add("mxCell", ["id": layer, "parent": parent])
        for node in map.ideas {
            try Task.checkCancellation()
            try write(node, to: root)
        }
        for picture in map.pictures { try write(picture, to: root) }
        for link in map.connections { try write(link, to: root) }
        var files = media
        files["data.xml"] = try document.encoded()
        files["mapmeta.xml"] = try metadata().encoded()
        files["mapappmeta.xml"] = try application().encoded()
        try IMXEdits.append(file, to: &files, notices: &notices)
        return files
    }

    func owner(_ id: IdeaID) throws -> Idea {
        guard let i = tree.positions[id] else { throw MapError.missingIdea }
        return map.ideas[i]
    }
    func propertyOwner(_ id: IdeaID) throws -> String {
        let node = try owner(id)
        return node.kind == .branch ? node.incomingID ?? id : id
    }

    /// New names are flat, collision-free decimal IDs like those used
    /// in the observed archives. Media is collected by live references.
    func store(_ key: String, wave: Bool = false) throws -> String {
        let suffix = wave ? ".wav" : ""
        let identifier = key + "\0" + suffix
        if let name = names[identifier] { return name }
        guard let bytes = file.resources[key] else { throw MapError.missingResource }
        var name = String(key.dropFirst(5))
        if !key.hasPrefix("data/") || name.isEmpty || name.utf8.count > 32
            || !name.utf8.allSatisfy({ (48...57).contains($0) }) || wave
        {
            repeat {
                name = String(next)
                next += 1
            } while file.resources["data/" + name + suffix] != nil
        }
        names[identifier] = name
        media["data/" + name + suffix] = bytes
        return name
    }

    func metadata() -> XMLTree {
        let version = base?.metadata["model"] == "5.1.0" ? "5.1.0" : "6.0.0"
        let paper = colorCode(map.theme.paper)
        let meta = XMLTree(
            "MapMeta",
            [
                "Background": paper, "MindMapModelVersion": version,
                "iconsVisible": String(map.theme.showIcons),
                "projectAutoSchedule": String(map.scheduleOptions.automatic),
                "collapseIconsVisible": "true", "pinnedVisible": "true", "orderingVisible": "false",
            ])
        if map.taskBadges == .timeMap { notices.insert(.task) }
        for type in DetailKind.allCases {
            meta.attributes[type.rawValue + "Visible"] = String(!map.hiddenDetails.contains(type))
        }
        func set(_ key: String, _ value: String) { meta.add(key, ["value": value]) }
        set("InitialAuthor", "")
        let title = map.title == base?.title ? map.metadata["title"] ?? map.title : map.title
        set("Title", title)
        set("ApplicationVersion", "PetaMinda")
        set("Keywords", "")
        set("Background", paper)
        set("MindMapModelVersion", version)
        set("LayoutState", String(map.arrangement.automatic))
        set("LayoutCenterState", String(map.arrangement.centered))
        set("LayoutCondenseState", String(map.arrangement.compact))
        set("LayoutCondenseAllState", String(map.arrangement.compact))
        set("ThemeUUId", map.id.uuidString)
        func options(_ key: String) -> XMLTree {
            meta.add(key, ["name": map.theme.name, "id": "1", "uuid": UUID().uuidString, "userDefined": "true"])
        }
        let colors = options("ColorOption")
        for (i, code) in map.theme.palette.enumerated() {
            colors.add("Color", ["id": String(i + 1), "code": colorCode(code)])
        }
        let widths = map.theme.widths
        let ink = options("GraphicsOption")
        ink.attributes["branch_thickness"] = [
            widths[0], widths[min(1, widths.count - 1)], widths[widths.count - 1],
        ].map { String(Int($0.rounded())) }.joined(separator: ",")
        ink.attributes["shadows"] = String(map.theme.shadows)
        ink.attributes["branch_icon"] = String(map.theme.showIcons)
        let layout = options("LayoutOption")
        layout.attributes["organicness"] = String(map.theme.organic)
        layout.attributes["padding"] = "2"
        let fonts = options("FontOption")
        var samples = [Int: IdeaStyle]()
        for idea in map.ideas {
            let depth = tree.depth[idea.id] ?? 0
            if samples[depth] == nil { samples[depth] = idea.style }
        }
        var choice = IdeaStyle()
        for i in 0..<8 {
            choice = samples[i] ?? choice
            fonts.add(
                "Font",
                [
                    "id": String(i + 1), "code": choice.fontFamily.isEmpty ? "Dialog" : choice.fontFamily,
                    "style": choice.bold ? "bold" : "normal", "size": String(Int(choice.fontSize.rounded())),
                    "variant": choice.variant == "normal" ? "default_case" : choice.variant,
                ])
        }
        return meta
    }
    func application() -> XMLTree {
        let xml = XMLTree("MapApplicationMeta")
        xml.add("MapView", ["value": "map_view"])
        xml.add("SortOrder", ["value": "default"])
        xml.add("ZoomLevel", ["value": "1.0"])
        xml.add("OrganicLevel", ["value": String(map.theme.organic)])
        xml.add("MapResources")
        for name in ["MapAuthor", "MapComments", "MapEmail"] { xml.add(name, ["value": ""]) }
        if let settings = map.presentationDefaults {
            let state = xml.add("presentation_state")
            state.add("animation_type", text: "BY_BRANCH")
            state.add("view_mode", text: settings.mode == .spatial ? "THREE_D" : "VIEW_MINDMAP")
            state.add("speed", text: settings.speed.rawValue.uppercased())
            state.add("auto_links", text: "false")
            if settings.showLinks || settings.order != .branches { notices.insert(.content) }
        }
        return xml
    }
    func colorCode(_ hex: String) -> String {
        guard hex.count == 7, hex.first == "#", let rgb = UInt32(hex.dropFirst(), radix: 16) else { return "-1" }
        return String(Int32(bitPattern: rgb | 0xFF000000))
    }
}
