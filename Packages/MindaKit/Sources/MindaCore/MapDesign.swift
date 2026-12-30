import Foundation

public enum DesignPart: String, Codable, CaseIterable, Identifiable, Sendable {
    case colors = "Colors", type = "Type", graphics = "Graphics", layout = "Layout"
    public var id: Self { self }
    public static let all = Set(allCases)
}

public struct DesignColors: Codable, Equatable, Sendable {
    public var name = "Lagoon"
    public var paper = "#FFFFFF"
    public var text = "#20314A"
    public var central = "#115D63"
    public var branches = MapTheme().palette
    public var matchText = false
    public init() {}

    static func validColor(_ code: String) -> Bool {
        code.utf8.count == 7 && code.first == "#" && code.dropFirst().allSatisfy({ $0.isASCII && $0.isHexDigit })
    }

    static func light(_ code: String) -> Double {
        guard validColor(code), let rgb = Int(code.dropFirst(), radix: 16) else { return 1 }
        func linear(_ byte: Int) -> Double {
            let c = Double(byte & 255) / 255
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(rgb >> 16) + 0.7152 * linear(rgb >> 8) + 0.0722 * linear(rgb)
    }
    public static func contrast(_ first: String, _ second: String) -> Double {
        let a = light(first) + 0.05, b = light(second) + 0.05
        return max(a, b) / min(a, b)
    }
    public static func readable(_ preferred: String, on background: String) -> String {
        if contrast(preferred, background) >= 4.5 { return preferred }
        return light(background) > 0.179 ? "#000000" : "#FFFFFF"
    }
    public var valid: Bool {
        MapDesign.validName(name) && (1...128).contains(branches.count)
            && [paper, text, central].allSatisfy(Self.validColor)
            && branches.allSatisfy(Self.validColor)
    }
}

public struct DesignType: Codable, Equatable, Sendable {
    public var name = "System"
    public var heading = ""
    public var body = ""
    public var titleSize: CGFloat = 24
    public var headingSize: CGFloat = 20
    public var bodySize: CGFloat = 16
    public var strongTitle = true
    public var strongHeading = true
    public var strongBody = false
    public var italicHeading = false
    public init() {}
    public var valid: Bool {
        MapDesign.validName(name) && [heading, body].allSatisfy { $0.isEmpty || MapDesign.validName($0) }
            && [titleSize, headingSize, bodySize].allSatisfy { (6...240).contains($0) }
    }
}

public struct DesignGraphics: Codable, Equatable, Sendable {
    public var name = "Waterline"
    public var widths: [CGFloat] = [18, 7, 3, 1.6]
    public var organic = 2
    public var shadows = false
    public var icons = true
    public var numbering = false
    public var rounded = true
    public var boxShape = "rectangle"
    public var outlineWidth: CGFloat = 2
    public var boundary: BoundaryShape = .outline
    public var boundaryPattern: LinePattern = .solid
    public var padding: CGFloat = 25
    public var opacity: CGFloat = 0.14
    public var route: LinkRoute = .curved
    public var start: LinkMarker = .none
    public var end: LinkMarker = .classic
    public var markerSize: CGFloat = 12
    public var linkWidth: CGFloat = 2
    public var pattern: LinePattern = .solid
    public init() {}
    public static let shapes = [
        "rectangle", "boxEllipse", "boxCloud", "boxWaveRectangle", "boxCallout", "boxStarFive", "boxStar",
        "boxExplosion", "boxBracket",
    ]
    public var valid: Bool {
        MapDesign.validName(name) && (1...24).contains(widths.count)
            && widths.allSatisfy { (0...1000).contains($0) }
            && (0...6).contains(organic) && Self.shapes.contains(boxShape)
            && (0...100).contains(outlineWidth) && (0...100).contains(padding) && (0...1).contains(opacity)
            && (1...240).contains(markerSize) && (0.1...100).contains(linkWidth)
    }
}

public struct DesignLayout: Codable, Equatable, Sendable {
    public var name = "Balanced"
    public var spacing: CGFloat = 1
    public var compact = false
    public var centered = true
    public var balanced = true
    public init() {}
    public var valid: Bool { MapDesign.validName(name) && (0.5...4).contains(spacing) }
}

/// The rules used for new elements. Missing components keep their normal
/// editing behavior, including in documents saved before themes existed.
public struct DesignRules: Codable, Equatable, Sendable {
    public internal(set) var colors: DesignColors?
    public internal(set) var type: DesignType?
    public internal(set) var graphics: DesignGraphics?
    public internal(set) var layout: DesignLayout?
    public var valid: Bool {
        colors?.valid != false && type?.valid != false && graphics?.valid != false && layout?.valid != false
    }
}

public struct MapDesign: Codable, Equatable, Sendable {
    public var name = "Lagoon"
    public var colors = DesignColors()
    public var type = DesignType()
    public var graphics = DesignGraphics()
    public var layout = DesignLayout()
    public init() {}
    public var valid: Bool {
        Self.validName(name) && colors.valid && type.valid && graphics.valid && layout.valid
    }
    public static func validName(_ value: String) -> Bool {
        !value.isEmpty && value.count <= 120 && value.utf8.count <= 480
            && value.rangeOfCharacter(from: .controlCharacters) == nil
            && value == value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public func componentName(_ part: DesignPart) -> String {
        switch part {
        case .colors: colors.name
        case .type: type.name
        case .graphics: graphics.name
        case .layout: layout.name
        }
    }

    public mutating func replace(_ part: DesignPart, from other: MapDesign) {
        switch part {
        case .colors: colors = other.colors
        case .type: type = other.type
        case .graphics: graphics = other.graphics
        case .layout: layout = other.layout
        }
    }

    public mutating func name(_ part: DesignPart?, _ value: String) {
        switch part {
        case .colors: colors.name = value
        case .type: type.name = value
        case .graphics: graphics.name = value
        case .layout: layout.name = value
        case nil: name = value
        }
    }

    public static func current(_ map: MindMap) -> Self {
        var result = MapDesign()
        let theme = map.theme
        if validName(theme.name) { result.name = theme.name }
        func use(_ source: String, _ fallback: String) -> String {
            DesignColors.validColor(source) ? source : fallback
        }
        let root = map.ideas.first { $0.parent == nil }
        let primary = map.ideas.first { $0.parent == root?.id && $0.parent != nil }
        let detail = map.ideas.first { $0.parent == primary?.id && $0.parent != nil }
        if let active = theme.rules?.colors {
            result.colors = active
        } else {
            result.colors.name = result.name
            if let root { result.colors.central = use(root.style.fill, result.colors.central) }
            if let branch = detail ?? primary { result.colors.text = use(branch.style.text, result.colors.text) }
        }
        result.colors.paper = use(theme.paper, result.colors.paper)
        let palette = theme.palette.prefix(128).filter(DesignColors.validColor)
        if !palette.isEmpty { result.colors.branches = palette }
        if let active = theme.rules?.type {
            result.type = active
        } else {
            var type = DesignType()
            if let root {
                type.titleSize = root.style.fontSize
                type.strongTitle = root.style.bold
                type.heading = root.style.fontFamily
            }
            if let primary {
                type.heading = primary.style.fontFamily
                type.headingSize = primary.style.fontSize
                type.strongHeading = primary.style.bold
                type.italicHeading = primary.style.italic
            }
            if let detail {
                type.body = detail.style.fontFamily
                type.bodySize = detail.style.fontSize
                type.strongBody = detail.style.bold
            }
            if type.valid { result.type = type }
        }
        var graphics = theme.rules?.graphics ?? DesignGraphics()
        graphics.widths = Array(theme.widths.prefix(24))
        graphics.shadows = theme.shadows
        graphics.organic = theme.organic
        graphics.icons = theme.showIcons
        if theme.rules?.graphics == nil {
            if let box = map.ideas.first(where: { $0.kind == .box }) {
                if DesignGraphics.shapes.contains(box.style.shape) { graphics.boxShape = box.style.shape }
                graphics.rounded = box.style.rounded
                graphics.outlineWidth = box.style.strokeWidth
            }
            if let outline = map.boundaries.first {
                graphics.boundary = outline.shape
                graphics.padding = outline.padding
                graphics.opacity = outline.fillOpacity
                graphics.boundaryPattern = outline.pattern
            }
            if let link = map.connections.first {
                graphics.linkWidth = link.width
                graphics.end = LinkMarker(rawValue: link.arrowhead) ?? .classic
                let style = link.appearance ?? LinkAppearance()
                graphics.start = style.start
                graphics.pattern = link.dashed ? .dashed : style.pattern
                graphics.route = style.route
                graphics.markerSize = style.endSize
            }
        }
        if graphics.valid { result.graphics = graphics }
        result.layout = theme.rules?.layout ?? DesignLayout()
        result.layout.spacing = map.arrangement.spacing
        result.layout.balanced = map.arrangement.balanced
        result.layout.compact = map.arrangement.compact
        result.layout.centered = map.arrangement.centered
        return result
    }
}
