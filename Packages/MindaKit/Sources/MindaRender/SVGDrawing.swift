import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry

public struct SVGDocument: Sendable {
    public let data: Data
    public let images: [String: Data]
}

extension Artwork {
    public func svg(_ options: ArtworkSize, embed: Bool = true) throws -> SVGDocument {
        try Task.checkCancellation()
        guard source.supportsPaths else { throw MapError.unsupportedVersion }
        let size = try dimensions(options)
        let writer = SVGWriter(embed: embed)
        let camera = transform(size)
        let page = CGRect(origin: .zero, size: size)
        try writer.begin(title: title, size: size)
        switch content {
        case .map(let scene):
            if !options.transparent { try writer.fill(page, ink: scene.paper) }
            try writer.open(
                camera,
                shadows: scene.map.theme.shadows
                    || scene.map.ideas.contains(where: { $0.attributes["displayShadow"] == "true" }))
            if !options.transparent, let backdrop = scene.backdrop {
                try writer.background(backdrop, in: scene.bounds.insetBy(dx: -32, dy: -32))
            }
            var named = Set<IdeaID>()
            for layer in scene.layers {
                let label = layer.owners.first.flatMap { named.insert($0).inserted ? labels[$0] : nil }
                try writer.draw(layer.geometry, shadow: layer.shadow, label: label)
            }
        case .diagram(let scene):
            if !options.transparent {
                try writer.fill(page, ink: scene.paper)
                try writer.grid(scene.stationery, camera: camera, page: page)
            }
            try writer.open(camera, shadows: false)
            if !options.transparent, let backdrop = scene.backdrop {
                try writer.background(backdrop, in: scene.bounds.insetBy(dx: -40, dy: -40))
            }
            for layer in scene.layers { try writer.draw(layer) }
        default: throw MapError.unsupportedVersion
        }
        return try writer.finish()
    }
}

private final class SVGWriter {
    private let embed: Bool
    private var data = Data()
    private var images = [String: Data]()
    private var references = [ObjectIdentifier: String]()
    private var remaining = 192 * 1024 * 1024
    init(embed: Bool) { self.embed = embed }

    private func append(_ value: String) throws {
        remaining -= value.utf8.count
        guard remaining >= 0 else { throw MapError.limitExceeded }
        data.append(contentsOf: value.utf8)
    }
    private func quote(_ s: String) -> String {
        String(
            s.unicodeScalars.filter {
                $0.value >= 32 && $0.value != 0xfffe && $0.value != 0xffff || $0.value == 10
            }
        )
        .replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
        .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }
    private func n(_ v: CGFloat) -> String { SVGPath.number(v) }
    func begin(title: String, size: CGSize) throws {
        let w = n(size.width), h = n(size.height)
        try append(
            """
            <?xml version="1.0" encoding="UTF-8"?>
            <svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="\(w)" height="\(h)" viewBox="0 0 \(w) \(h)" role="img" stroke-linecap="round" stroke-linejoin="round">
            <title>\(quote(title))</title>
            """)
    }
    func open(_ camera: Camera, shadows: Bool) throws {
        if shadows {
            try append(
                """
                <defs><filter id="shadow" x="-60%" width="250%" y="-60%" height="250%" color-interpolation-filters="sRGB">
                <feDropShadow dx="3" dy="4" stdDeviation="1" flood-color="black" flood-opacity=".22"/>
                </filter></defs>
                """)
        }
        let x = n(camera.offset.x), y = n(camera.offset.y)
        try append("<g transform=\"translate(\(x) \(y)) scale(\(n(camera.scale)))\">")
    }
    func finish() throws -> SVGDocument {
        try append("</g></svg>")
        return SVGDocument(data: data, images: images)
    }
    func fill(_ rect: CGRect, ink: CGColor) throws {
        try append("<rect" + SVGPath.rect(rect) + SVGPath.paint("fill", ink) + "/>")
    }
    func grid(_ surface: DiagramPaper, camera: Camera, page: CGRect) throws {
        guard surface == .grid || surface == .dotted else { return }
        let gap = max(14, min(100, camera.scale * 28))
        let step = n(gap)
        let start = CGRect(x: camera.offset.x - gap / 2, y: camera.offset.y - gap / 2, width: gap, height: gap)
        let mid = n(gap / 2)
        try append("<defs><pattern id=\"grid\" patternUnits=\"userSpaceOnUse\"" + SVGPath.rect(start) + ">")
        if surface == .grid {
            try append(
                "<path stroke=\"#CCDAE5\" stroke-opacity=\".85\" stroke-width=\".6\" d=\"M0 \(mid)H\(step)M\(mid) 0V\(step)\"/>"
            )
        } else {
            let dot = CGRect(x: gap / 2 - 0.85, y: gap / 2 - 0.85, width: 1.7, height: 1.7)
            try fill(dot, ink: .mapColor("#ADC0CF", alpha: 0.72))
        }
        try append("</pattern></defs><rect" + SVGPath.rect(page) + " fill=\"url(#grid)\"/>")
    }
    func background(_ backdrop: BackdropLayer, in area: CGRect) throws {
        let style = backdrop.style
        guard style.opacity > 0 else { return }
        let image = backdrop.image
        let size = CGSize(width: image.width, height: image.height)
        try append("<defs><clipPath id=\"paper\"><rect" + SVGPath.rect(area) + "/></clipPath></defs>")
        try append("<g clip-path=\"url(#paper)\" opacity=\"\(n(style.opacity))\">")
        switch style.mode {
        case .fit: try picture(image, in: MapImage.fit(size, in: area), angle: 0)
        case .stretch: try picture(image, in: area, angle: 0)
        case .fill:
            let factor = max(area.width / size.width, area.height / size.height)
            let frame = CGRect(
                center: area.center, size: CGSize(width: size.width * factor, height: size.height * factor))
            try picture(image, in: frame, angle: 0)
        case .tile:
            let tile = CGSize(width: style.tileSize, height: max(1, style.tileSize * size.height / size.width))
            let rect = CGRect(origin: area.origin, size: tile)
            try append("<defs><pattern id=\"tile\" patternUnits=\"userSpaceOnUse\"" + SVGPath.rect(rect) + ">")
            try picture(image, in: CGRect(origin: .zero, size: tile), angle: 0)
            try append("</pattern></defs><rect" + SVGPath.rect(area) + " fill=\"url(#tile)\"/>")
        }
        try append("</g>")
    }
    private func picture(_ image: CGImage, in rect: CGRect, angle: CGFloat) throws {
        let key = ObjectIdentifier(image)
        let id: String
        if let ref = references[key] {
            id = ref
        } else {
            guard references.count < 8192 else { throw MapError.limitExceeded }
            id = "Picture\(references.count+1)"
            references[key] = id
            let png = try MapImage.encode(image)
            guard png.count <= remaining else { throw MapError.limitExceeded }
            let url: String
            if embed {
                url = "data:image/png;base64," + png.base64EncodedString()
            } else {
                url = "Media/\(id).png"
                remaining -= png.count
                images[url] = png
            }
            try append(
                "<defs><image id=\"\(id)\" width=\"1\" height=\"1\" preserveAspectRatio=\"none\" xlink:href=\"\(url)\"/></defs>"
            )
        }
        let rotation = angle == 0 ? "" : "rotate(\(n(angle*180 / .pi)) \(n(rect.midX)) \(n(rect.midY))) "
        let frame = "translate(\(n(rect.minX)) \(n(rect.minY))) scale(\(n(rect.width)) \(n(rect.height)))"
        try append("<use xlink:href=\"#\(id)\" transform=\"\(rotation)\(frame)\"/>")
    }
    func draw(_ graphic: Graphic, shadow: Bool = false, label: String? = nil) throws {
        try Task.checkCancellation()
        if shadow || label != nil {
            let tag = label.map { " aria-label=\"\(quote($0))\"" } ?? ""
            let fx = shadow ? " filter=\"url(#shadow)\"" : ""
            try append("<g\(tag)\(fx)>")
        }
        switch graphic {
        case .picture(let image, let bounds, let angle): try picture(image, in: bounds, angle: angle)
        case .marker(let marker, let frame):
            try append(
                "<g transform=\"translate(\(n(frame.minX)) \(n(frame.minY))) scale(\(n(frame.width/32)) \(n(frame.height/32)))\">"
            )
            for item in marker.parts { try draw(item) }
            try append("</g>")
        case .shape(let path, let fill, let stroke, let width):
            try append(SVGPath.element(path.value, fill: fill, stroke: stroke, width: width))
        case .line(let path, let stroke, let width, let dashed):
            try append(
                SVGPath.element(
                    path.value, stroke: stroke, width: max(width, 0.1), pattern: dashed ? .dashed : .solid))
        case .patterned(let path, let stroke, let width, let pattern):
            try append(SVGPath.element(path.value, stroke: stroke, width: max(width, 0.1), pattern: pattern))
        }
        if shadow || label != nil { try append("</g>") }
    }
}
