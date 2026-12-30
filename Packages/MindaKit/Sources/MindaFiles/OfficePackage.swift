import Foundation
import MindaCore

enum OfficeXML {
    static let document = "http://schemas.openxmlformats.org/officeDocument/2006/"
    static let relationship = document + "relationships"
    static let package = "http://schemas.openxmlformats.org/package/2006/"
    static let drawing = "http://schemas.openxmlformats.org/drawingml/2006/"
    static let types = "application/vnd.openxmlformats-officedocument."
}

/// All part names and relationship targets are constructed locally.
/// Only sanitized images and the generated XML enter the ZIP container.
final class OfficePackage {
    private(set) var parts = [String: Data]()
    private var links = [String: XMLTree]()
    private let types = XMLTree("Types", ["xmlns": OfficeXML.package + "content-types"])
    private var budget = MapArchive.maximumSize

    init(main: String) {
        types.add(
            "Default",
            ["Extension": "rels", "ContentType": "application/vnd.openxmlformats-package.relationships+xml"])
        types.add("Default", ["Extension": "xml", "ContentType": "application/xml"])
        types.add("Default", ["Extension": "png", "ContentType": "image/png"])
        link(from: "", to: main, type: "officeDocument")
    }
    @discardableResult func link(from owner: String, to target: String, type: String) -> String {
        let source = owner as NSString
        let dir = source.deletingLastPathComponent
        let key = (dir.isEmpty ? "" : dir + "/") + "_rels/" + source.lastPathComponent + ".rels"
        let container = links[key] ?? XMLTree("Relationships", ["xmlns": OfficeXML.package + "relationships"])
        let id = "rId" + String(container.children.count + 1)
        container.add("Relationship", ["Id": id, "Type": OfficeXML.relationship + "/" + type, "Target": target])
        links[key] = container
        return id
    }

    func add(_ part: String, _ xml: XMLTree, type: String) throws {
        try add(part, bytes: xml.encoded())
        types.add("Override", ["PartName": "/" + part, "ContentType": OfficeXML.types + type + "+xml"])
    }
    func add(_ part: String, bytes: Data) throws {
        guard parts[part] == nil else { throw MapError.invalidFile }
        budget -= bytes.count
        guard budget >= 0 else { throw MapError.limitExceeded }
        parts[part] = bytes
    }
    func build() throws -> Data {
        for (key, root) in links { try add(key, bytes: root.encoded()) }
        try add("[Content_Types].xml", bytes: types.encoded())
        return try MapArchive.pack(parts)
    }
}

enum OpenXML {
    static let name = "urn:oasis:names:tc:opendocument:xmlns:"
    static let namespaces: [String: String] = {
        var table = ["xmlns:xlink": "http://www.w3.org/1999/xlink", "office:version": "1.3"]
        for key in ["office", "text", "style", "table", "presentation", "number"] {
            table["xmlns:" + key] = name + key + ":1.0"
        }
        for (key, suffix) in [
            "fo": "xsl-fo-compatible", "draw": "drawing", "svg": "svg-compatible", "smil": "smil-compatible",
            "anim": "animation",
        ] {
            table["xmlns:" + key] = name + suffix + ":1.0"
        }
        return table
    }()

    static func characters(_ text: String, in node: XMLTree) {
        // ODF collapses XML whitespace. Explicit text:s, tab and line-break
        // elements keep exact spacing without needing mixed-content output.
        if !text.contains(where: { $0.isNewline || $0 == "\t" }), !text.contains("  "), !text.hasPrefix(" "),
            !text.hasSuffix(" ")
        {
            node.text = text
            return
        }
        var fragment = ""
        var spaces = 0
        func flush() {
            if !fragment.isEmpty { node.add("text:span", text: fragment); fragment = "" }
            if spaces > 0 { node.add("text:s", ["text:c": String(spaces)]); spaces = 0 }
        }
        for c in text {
            if c == " " {
                if !fragment.isEmpty { flush() }
                spaces += 1
            } else if c.isNewline || c == "\t" {
                flush()
                node.add(c == "\t" ? "text:tab" : "text:line-break")
            } else {
                if spaces > 0 { flush() }
                fragment.append(c)
            }
        }
        flush()
    }
}

final class OpenPackage {
    let content = XMLTree("office:document-content", OpenXML.namespaces)
    let styles = XMLTree("office:document-styles", OpenXML.namespaces)
    let auto: XMLTree
    let body: XMLTree
    let definitions: XMLTree
    let layouts: XMLTree
    let masters: XMLTree
    private let manifest = XMLTree(
        "manifest:manifest", ["xmlns:manifest": OpenXML.name + "manifest:1.0", "manifest:version": "1.3"])
    private var files = [String: Data]()
    private var remaining = MapArchive.maximumSize
    private var count = 0
    init(_ category: String) {
        auto = content.add("office:automatic-styles")
        body = content.add("office:body").add("office:" + category)
        definitions = styles.add("office:styles")
        layouts = styles.add("office:automatic-styles")
        masters = styles.add("office:master-styles")
        let type = "application/vnd.oasis.opendocument." + category
        files["mimetype"] = Data(type.utf8)
        manifest.add(
            "manifest:file-entry",
            ["manifest:full-path": "/", "manifest:version": "1.3", "manifest:media-type": type])
    }

    func add(_ name: String, _ bytes: Data, _ type: String) throws {
        remaining -= bytes.count
        guard remaining >= 0 else { throw MapError.limitExceeded }
        files[name] = bytes
        manifest.add("manifest:file-entry", ["manifest:full-path": name, "manifest:media-type": type])
    }

    func picture(_ art: OfficeImage, in owner: XMLTree, position: [String: String]) throws {
        count += 1
        let name = "Pictures/Image\(count).png"
        try add(name, art.data, "image/png")
        let box = owner.add("draw:frame", position)
        box.attributes["draw:name"] = "Image\(count)"
        box.add(
            "draw:image",
            ["xlink:href": name, "xlink:type": "simple", "xlink:show": "embed", "xlink:actuate": "onLoad"])
        box.add("svg:title", text: art.description)
    }

    func build() throws -> Data {
        try add("content.xml", content.encoded(), "text/xml")
        try add("styles.xml", styles.encoded(), "text/xml")
        files["META-INF/manifest.xml"] = try manifest.encoded()
        return try MapArchive.pack(files, storedFirst: "mimetype")
    }
}
