import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry

func scalar(_ value: CGFloat) -> String {
    if let n = Int(exactly: value) { return String(n) }
    return String(Double(value))
}
private extension XMLTree {
    func point(_ p: CGPoint, as key: String? = nil) {
        let item = add("mxPoint", ["x": scalar(p.x), "y": scalar(p.y)])
        item.attributes["as"] = key
    }
    func geometry(_ rect: CGRect, relative: Bool = false) -> XMLTree {
        let g = add("mxGeometry", ["as": "geometry", "x": scalar(rect.origin.x), "y": scalar(rect.origin.y)])
        if rect.size.width > 0 { g.attributes["width"] = scalar(rect.size.width) }
        if rect.size.height > 0 { g.attributes["height"] = scalar(rect.size.height) }
        if relative { g.attributes["relative"] = "1" }
        return g
    }
    func path(_ values: [CGPoint]) {
        guard !values.isEmpty else { return }
        let group = add("Array", ["as": "points"])
        for p in values { group.point(p) }
    }
}

extension IMXBuilder {
    private func guides(_ points: [CGPoint], relative: Bool, a: CGPoint, b: CGPoint) -> [CGPoint] {
        guard !relative, !points.isEmpty else { return points }
        let d = a.distance(to: b)
        guard d > 0.0001 else { notices.insert(.connections); return [] }
        let u = a.direction(to: b)
        return points.compactMap { p in
            let x = p.x - a.x, y = p.y - a.y
            let handle = CGPoint(x: (x * u.x + y * u.y) / d, y: y * u.x - x * u.y)
            guard handle.isMapPoint else { notices.insert(.connections); return nil }
            return handle
        }
    }

    private func safeStyle(_ fields: [String: String]) -> String {
        fields.keys.sorted().compactMap { key in
            guard let value = fields[key], !key.isEmpty, !key.contains(";"), !key.contains("="),
                !value.contains(";"), value.rangeOfCharacter(from: .controlCharacters) == nil
            else {
                notices.insert(.type); return nil
            }
            return key + "=" + value
        }.joined(separator: ";")
    }
    /// IMX branches use a separate set of values from rectangular labels.
    private func branchAlignment(_ alignment: String) -> String {
        switch alignment {
        case "start", "alignLabelStart": "alignLabelStart"
        case "end", "alignLabelEnd": "alignLabelEnd"
        case "fit", "labelSpaced": "labelSpaced"
        default: "alignLabelMiddle"
        }
    }

    /// Save the control polygon, never a set of samples from the spline.
    /// Both endpoint adjustments for a box have already happened in layout.
    private func lineCopy(_ idea: Idea, _ branch: Branch, from a: CGPoint, to b: CGPoint) throws -> Idea {
        guard map.metadata["model"] == nil else { return idea }
        var line = idea
        line.attributes["manualStroke"] = "true"
        line.style.startWidth = branch.start
        if idea.collapsed, idea.kind == .branch, idea.style.endWidth == nil {
            line.style.endWidth = map.theme.widths.last
        } else {
            line.style.endWidth = branch.end
        }
        notices.insert(.stroke)
        let profile = idea.attributes["organic"].flatMap(Int.init) ?? map.theme.organic
        if (1...3).contains(profile), idea.guides.isEmpty, let parent = idea.parent {
            let hub = try owner(parent)
            let controls = BranchLayout.fan(
                from: a, to: b, center: hub.parent == nil ? hub.size : nil, profile: profile)
            line.guides = Array(controls.dropFirst().dropLast())
            // An oblique short segment with no handles would acquire a default bend.
            if line.guides.isEmpty, abs(a.x - b.x) > 0.01, abs(a.y - b.y) > 0.01 {
                line.guides = [a.interpolate(to: b, fraction: 0.5)]
            }
            line.attributes["relativeControls"] = nil
        }
        return line
    }

    private func style(_ idea: Idea) throws -> String {
        let style = idea.style
        var fields = [String: String]()
        for key in [
            "spacingLeft", "spacingRight", "spacingTop", "spacingBottom", "trimEdgeEnd", "whiteSpace",
            "verticalAlign", "rotation", "organic", "manualStroke", "horizontal", "arcSize", "gradientColor",
        ] {
            fields[key] = idea.attributes[key]
        }
        let ordinary = idea.kind == .branch
        fields["strokeColor"] = idea.kind == .box ? idea.attributes["boxBorder"] ?? style.ink : style.ink
        fields["fontColor"] = style.text
        fields["fontSize"] = scalar(style.fontSize)
        if !style.fontFamily.isEmpty { fields["fontFamily"] = style.fontFamily }
        fields["fontStyle"] = String((style.bold ? 1 : 0) + (style.italic ? 2 : 0) + (style.underline ? 4 : 0))
        fields["fontVariant"] = style.variant == "normal" ? "default_case" : style.variant
        fields["zIndex"] = String(style.layer)
        fields["strokeWidth"] = scalar(style.strokeWidth)
        fields[ordinary ? "branchLabelAlign" : "align"] =
            ordinary ? branchAlignment(style.alignment) : style.alignment
        if ordinary {
            fields["spacing"] = scalar(style.spacing)
            fields["edgeStyle"] = "branchEdgeStyle"
            if !idea.guides.isEmpty { fields["noEdgeStyle"] = "0" }
            if idea.branchFinish != .plain { fields["branchArt"] = idea.branchFinish.rawValue }
            fields["startWidth"] = style.startWidth.map(scalar)
            fields["endWidth"] = style.endWidth.map(scalar)
        } else {
            fields["rounded"] = String(style.rounded)
            fields["shape"] = style.shape
            fields["fillColor"] = style.fill
            if idea.acceptsFill && (style.fillOpacity != nil || idea.kind == .floating) {
                fields["fillOpacity"] = scalar(idea.effectiveFill * 100)
                if idea.effectiveFill < 1 { notices.insert(.type) }
            }
            fields["spacing"] = scalar(style.spacing)
            if idea.kind == .box {
                fields["whiteSpace"] = "wrap"
                fields["verticalAlign"] = "middle"
            }
            if let key = idea.imageKey {
                fields["image"] = try store(key)
                if idea.parent == nil { fields["shape"] = "image" }
            }
        }
        return safeStyle(fields)
    }

    func write(_ idea: Idea, to root: XMLTree) throws {
        let open = idea.kind == .branch && idea.parent != nil
        let nodeType = idea.parent == nil ? "floatingIdea" : open ? "branchNode" : "branchBox"
        let node = root.add(nodeType, ["id": idea.id, "parent": layer, "vertex": "1"])
        if idea.kind == .box { node.attributes["connectable"] = "1" }
        if idea.kind == .floating || idea.kind == .flow { notices.insert(.type) }
        if idea.diagram != IdeaDiagram() || idea.spatial != SpatialIdea() { notices.insert(.layouts) }
        if idea.labelOffset != nil || idea.pinned { notices.insert(.placement) }
        if idea.isHidden { node.attributes["visible"] = "0" }
        if idea.collapsed { node.attributes["collapsed"] = "1" }
        let old = original[idea.id]
        let frame =
            open ? CGRect(origin: idea.position, size: idea.size) : CGRect(center: idea.position, size: idea.size)
        if !open {
            node.attributes["style"] = try ideaStyle(idea, original: old, cell: idea.id)
            try properties(idea, cell: node, prior: old)
        }
        _ = node.geometry(frame)
        guard let source = idea.parent, let key = idea.incomingID, let branch = layout.branches[idea.id],
            let a = branch.curve.points.first, let b = branch.curve.points.last
        else {
            if idea.parent != nil { throw MapError.invalidGraph }
            return
        }
        let line = root.add(
            "branch", ["edge": "1", "parent": layer, "source": source, "target": idea.id, "id": key])
        if idea.isHidden { line.attributes["visible"] = "0" }
        let ink = try lineCopy(idea, branch, from: a, to: b)
        if open {
            line.attributes["style"] = try ideaStyle(ink, original: old, cell: key)
            try properties(idea, cell: line, prior: old)
        } else if old?.style == idea.style, old?.kind == idea.kind,
            old?.attributes["branchArt"] == idea.attributes["branchArt"],
            old?.attributes["manualStroke"] == ink.attributes["manualStroke"],
            old?.attributes["organic"] == ink.attributes["organic"], let stored = retainedStyle(key)
        {
            line.attributes["style"] = stored
        } else {
            var values = [
                "edgeStyle": "branchEdgeStyle", "strokeColor": idea.style.ink, "zIndex": String(idea.style.layer),
            ]
            if idea.branchFinish != .plain { values["branchArt"] = idea.branchFinish.rawValue }
            if !ink.guides.isEmpty { values["noEdgeStyle"] = "0" }
            values["startWidth"] = ink.style.startWidth.map(scalar)
            values["endWidth"] = ink.style.endWidth.map(scalar)
            values["manualStroke"] = ink.attributes["manualStroke"]
            values["organic"] = ink.attributes["organic"]
            line.attributes["style"] = safeStyle(values)
        }
        let path = line.geometry(CGRect(x: 0.5, y: 0, width: 0, height: 0), relative: true)
        if let point = idea.sourcePoint { path.point(point, as: "sourcePoint") }
        if let point = idea.targetPoint { path.point(point, as: "targetPoint") }
        path.path(guides(ink.guides, relative: ink.attributes["relativeControls"] == "true", a: a, b: b))
    }

    private func retainedStyle(_ id: String) -> String? {
        guard let style = oldCells[id]?["style"] else { return nil }
        let fields = IMXStyle(style)
        // Never reintroduce a URL or path through a style owned by the source.
        if let image = fields["image"], media["data/" + image] == nil { return nil }
        guard !style.contains("://"), !style.contains("\\"), !style.contains("file:") else { return nil }
        return style
    }
    private func ideaStyle(_ idea: Idea, original: Idea?, cell: String) throws -> String {
        if let image = idea.imageKey { _ = try store(image) }
        if let original, idea.kind == original.kind, idea.style == original.style,
            idea.attributes == original.attributes,
            idea.imageKey == original.imageKey, let raw = retainedStyle(cell)
        {
            return raw
        }
        return try style(idea)
    }

    func write(_ picture: Picture, to root: XMLTree) throws {
        let key = try store(picture.key)
        let parent = try picture.owner.map(propertyOwner) ?? layer
        let app = picture.workbook != nil || oldCells[picture.id]?.name == "appcell"
        let cell = root.add(
            app ? "appcell" : "image", ["id": picture.id, "parent": parent, "vertex": "1", "connectable": "0"])
        var placement = picture
        if map.metadata["model"] == nil, picture.relative, let owner = picture.owner,
            let branch = layout.branches[owner]
        {
            let value = picture.frame.origin.x
            let actual = layout.frame(for: picture, in: map)
            let anchor = branch.curve.onChord(value).offset(picture.frame.origin.y * (branch.reversed ? -1 : 1))
            placement.offset = CGPoint(x: actual.midX - anchor.x, y: actual.midY - anchor.y)
        }
        if picture.followsBranch == true { placement.rotation = layout.angle(for: picture, in: map) * 180 / .pi }
        if !picture.caption.isEmpty || picture.alternateText != nil || picture.followsBranch == true {
            notices.insert(.labels)
        }
        if picture.sourceKey != nil { notices.insert(.draws) }
        var values = [
            "shape": "image", "image": key, "whiteSpace": "wrap", "rotation": scalar(placement.rotation),
            "zIndex": String(picture.layer),
        ]
        values["strokeWidth"] = picture.strokeWidth.map(scalar)
        cell.attributes["style"] = safeStyle(values)
        if picture.editor != nil || picture.workbook != nil {
            let properties = cell.add("properties", ["as": "value"])
            if let editor = picture.editor, editor.utf8.count < 256,
                editor
                    == oldCells[picture.id]?.child("properties")?.children.first(where: { $0["key"] == "editor" })?
                    .text
            {
                properties.add("property", ["key": "editor"], text: editor)
            }
            if let workbook = picture.workbook {
                properties.add("property", ["key": "com.thinkbuzan.spreadsheet"], text: try store(workbook))
            }
        }
        let geometry = cell.geometry(placement.frame, relative: placement.relative)
        if placement.offset != .zero { geometry.point(placement.offset, as: "offset") }
    }

    func write(_ arrow: Connection, to root: XMLTree) throws {
        let a = try owner(arrow.from), b = try owner(arrow.to)
        if arrow.appearance != nil { notices.insert(.connections) }
        let style = safeStyle([
            "edgeStyle": "arrowEdgeStyle", "shape": "arrow", "strokeColor": arrow.ink,
            "strokeWidth": scalar(arrow.width), "endArrow": arrow.arrowhead, "zIndex": String(arrow.layer),
            "arrowStyle": arrow.dashed ? "dashed" : "solid", "noEdgeStyle": "0",
        ])
        let cell = root.add(
            "arrow",
            [
                "id": arrow.id, "edge": "1", "parent": layer, "source": arrow.from,
                "target": arrow.to, "style": style,
            ])
        if !arrow.title.isEmpty {
            cell.add("properties", ["as": "value"]).add(
                "property", ["key": "com.thinkbuzan.gaia.cell.text"], text: arrow.title)
        }
        let path = cell.geometry(CGRect(x: 0.5, y: 0, width: 0, height: 0), relative: true)
        if let route = arrow.appearance?.route, route != .curved {
            // Standard relative guides also work in readers that don't know
            // about our direction choices. Keep manual bends in the native file.
            let pathInMap = RelationshipPath(arrow, source: a, target: b, center: .zero)
            let stops: [CGFloat]
            switch route {
            case .straight: stops = [0.5]
            case .horizontalCurve, .verticalCurve:
                stops = [0.06, 0.16, 0.32, 0.5, 0.68, 0.84, 0.94]
            default:
                stops = [0.08, 0.18, 0.25, 0.32, 0.42, 0.5, 0.58, 0.68, 0.75, 0.82, 0.92]
            }
            let waypoints = stops.map { pathInMap.curve.at($0).position }
            path.path(guides(waypoints, relative: false, a: a.position, b: b.position))
        } else {
            path.path(guides(arrow.points, relative: arrow.relative, a: a.position, b: b.position))
        }
    }
}
