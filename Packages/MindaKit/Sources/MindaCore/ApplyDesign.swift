import Foundation

extension DesignRules {
    mutating func use(_ design: MapDesign, _ parts: Set<DesignPart>) {
        if parts.contains(.colors) { colors = design.colors }
        if parts.contains(.type) { type = design.type }
        if parts.contains(.graphics) { graphics = design.graphics }
        if parts.contains(.layout) { layout = design.layout }
    }

    func style(_ idea: inout Idea, depth: Int, ink: String, paper: String, local: Bool) {
        let central = idea.kind == .central
        if let colors {
            idea.style.ink = ink
            idea.style.fill = central ? colors.central : paper
            let canvas = central ? colors.central : paper
            idea.style.text = DesignColors.readable(colors.matchText && !central ? ink : colors.text, on: canvas)
            idea.attributes.removeValue(forKey: "boxBorder")
        }
        if let type {
            let main = depth == 1
            idea.style.fontFamily = central || main ? type.heading : type.body
            idea.style.fontSize = central ? type.titleSize : main ? type.headingSize : type.bodySize
            idea.style.bold = central ? type.strongTitle : main ? type.strongHeading : type.strongBody
            idea.style.italic = (central || main) && type.italicHeading
        }
        if var runs = idea.labelRuns, (colors != nil || type != nil) {
            for i in runs.indices {
                if colors != nil { runs[i].color = idea.style.text }
                if type != nil {
                    runs[i].family = idea.style.fontFamily
                    runs[i].size = idea.style.fontSize
                    runs[i].bold = idea.style.bold
                    runs[i].italic = idea.style.italic
                }
            }
            idea.labelRuns = runs
            idea.richTitle = nil
        }
        if let graphics {
            if idea.kind == .box && idea.imageKey == nil {
                idea.style.shape = graphics.boxShape
            }
            if idea.kind != .flow {
                idea.style.rounded = graphics.rounded
                idea.style.strokeWidth = graphics.outlineWidth
            }
            idea.attributes["organic"] = local ? String(graphics.organic) : nil
            idea.attributes["displayOrder"] = local ? String(graphics.numbering) : nil
            idea.attributes["displayIcons"] = local ? String(graphics.icons) : nil
            idea.attributes["displayShadow"] = local ? String(graphics.shadows) : nil
            if local && depth > 0 {
                let widths = graphics.widths
                idea.style.startWidth = widths[min(depth - 1, widths.count - 1)]
                idea.style.endWidth = widths[min(depth, widths.count - 1)]
                idea.attributes["manualStroke"] = "true"
            } else {
                idea.style.startWidth = nil
                idea.style.endWidth = nil
                idea.attributes.removeValue(forKey: "manualStroke")
            }
        }
    }

    private func caption(_ style: inout IdeaStyle, paper: String) {
        if let colors { style.text = DesignColors.readable(colors.text, on: paper); style.fill = paper }
        if let type {
            style.fontFamily = type.body
            style.fontSize = type.bodySize
            style.bold = type.strongBody
        }
    }
    func style(_ group: inout Boundary, ink: String, paper: String) {
        if colors != nil {
            group.fill = ink
            group.ink = ink
        }
        if let graphics {
            group.width = graphics.outlineWidth
            group.shape = graphics.boundary
            group.fillOpacity = graphics.opacity
            group.pattern = graphics.boundaryPattern
            group.padding = graphics.padding
        }
        caption(&group.labelStyle, paper: paper)
    }

    func style(_ edge: inout Connection, paper: String) {
        guard graphics != nil || colors != nil || type != nil else { return }
        var style = edge.appearance ?? LinkAppearance()
        if edge.appearance == nil { style.pattern = edge.dashed ? .dashed : .solid }
        if let colors { edge.ink = DesignColors.readable(colors.text, on: paper) }
        if let graphics {
            edge.width = graphics.linkWidth
            edge.arrowhead = graphics.end.rawValue
            edge.dashed = graphics.pattern == .dashed
            style.start = graphics.start
            style.route = graphics.route
            style.pattern = graphics.pattern
            style.startSize = graphics.markerSize
            style.endSize = graphics.markerSize
        }
        caption(&style.labelStyle, paper: paper)
        edge.appearance = style
    }
}

extension MindMap {
    public mutating func apply(
        _ design: MapDesign, parts: Set<DesignPart> = DesignPart.all,
        to ids: Set<IdeaID>? = nil, descendants: Bool = false
    ) throws {
        guard design.valid, !parts.isEmpty, ids == nil || !parts.contains(.layout) else {
            throw MapError.invalidGraph
        }
        let graph = try index()
        if let ids {
            guard !ids.isEmpty, ids.allSatisfy({ graph.positions[$0] != nil }) else { throw MapError.missingIdea }
        }
        var result = self
        try result.paint(
            design, parts: parts, graph: graph,
            targets: ids.map { descendants ? graph.descendants(of: $0) : $0 })
        _ = try result.index()
        self = result
    }

    private mutating func paint(
        _ design: MapDesign, parts: Set<DesignPart>, graph: GraphIndex, targets: Set<IdeaID>?
    ) throws {
        var change = DesignRules()
        change.use(design, parts)
        if targets == nil {
            var rules = theme.rules ?? DesignRules()
            rules.use(design, parts)
            theme.rules = rules
            theme.name = design.name
            if let colors = change.colors {
                theme.palette = colors.branches
                theme.paper = colors.paper
            }
            if let type = change.graphics {
                theme.widths = type.widths
                theme.organic = type.organic
                theme.shadows = type.shadows
                theme.showIcons = type.icons
            }
            if let layout = change.layout {
                arrangement.spacing = layout.spacing
                arrangement.centered = layout.centered
                arrangement.compact = layout.compact
                arrangement.balanced = layout.balanced
            }
        }
        guard parts != [.layout] else { return }
        func included(_ id: IdeaID) -> Bool { targets?.contains(id) != false }
        let palette = design.colors.branches
        var branchColor = [IdeaID: String]()
        for root in graph.roots {
            branchColor[root] = palette[0]
            for (rank, id) in (graph.children[root] ?? []).enumerated() {
                branchColor[id] = palette[rank % palette.count]
            }
        }
        for id in graph.traversal {
            try Task.checkCancellation()
            guard let i = graph.positions[id] else { continue }
            let ink = branchColor[id] ?? graph.parents[id].flatMap { branchColor[$0] } ?? palette[0]
            branchColor[id] = ink
            if included(id) {
                change.style(
                    &ideas[i], depth: graph.depth[id] ?? 0, ink: ink, paper: theme.paper, local: targets != nil)
            }
        }
        var groups = boundaries
        for i in groups.indices where groups[i].members.allSatisfy(included) {
            let ink = groups[i].members.first.flatMap { branchColor[$0] } ?? palette[0]
            change.style(&groups[i], ink: ink, paper: theme.paper)
        }
        boundaries = groups
        for i in connections.indices where included(connections[i].from) && included(connections[i].to) {
            change.style(&connections[i], paper: theme.paper)
        }
    }

    /// Render ranks from sibling order. Keep searchable and exportable source
    /// titles independent of displayed numbering.
    public func branchRanks(in graph: GraphIndex) -> [IdeaID: Int] {
        guard
            theme.rules?.graphics?.numbering == true
                || ideas.contains(where: { $0.attributes["displayOrder"] == "true" })
        else { return [:] }
        var order = [IdeaID: Int]()
        let useNumbers = theme.rules?.graphics?.numbering ?? false
        for siblings in graph.children.values {
            for (rank, id) in siblings.enumerated() {
                guard let i = graph.positions[id], ideas[i].kind == .branch else { continue }
                if ideas[i].attributes["displayOrder"].flatMap(Bool.init) ?? useNumbers { order[id] = rank + 1 }
            }
        }
        return order
    }
}
