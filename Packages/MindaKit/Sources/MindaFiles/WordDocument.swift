import Foundation
import MindaCore

private let wordNS = [
    "xmlns:w": "http://schemas.openxmlformats.org/wordprocessingml/2006/main",
    "xmlns:r": OfficeXML.relationship,
    "xmlns:a": OfficeXML.drawing + "main",
    "xmlns:wp": OfficeXML.drawing + "wordprocessingDrawing",
    "xmlns:pic": OfficeXML.drawing + "picture",
]

extension OfficeReport {
    func wordDocument() throws -> Data {
        let path = "word/document.xml"
        let package = OfficePackage(main: path)
        let root = XMLTree("w:document", wordNS)
        let body = root.add("w:body")
        package.link(from: path, to: "styles.xml", type: "styles")
        try package.add("word/styles.xml", wordStyles(), type: "wordprocessingml.styles")
        if options.numbered {
            package.link(from: path, to: "numbering.xml", type: "numbering")
            try package.add("word/numbering.xml", numbers(), type: "wordprocessingml.numbering")
        }
        var nextPicture = 0
        for row in topics {
            try Task.checkCancellation()
            let center = row.level == 0
            let heading = body.add("w:p")
            let style = heading.add("w:pPr")
            style.value("pStyle", center ? "Title" : "Heading\(row.level)")
            style.add("w:keepNext")
            if !center && options.numbered {
                let list = style.add("w:numPr")
                list.value("ilvl", String(row.level - 1))
                list.value("numId", "1")
            }
            if !center && options.indented {
                style.add("w:ind", ["w:left": String(row.level * 225)])
            }
            let anchor = String(row.serial)
            heading.add("w:bookmarkStart", ["w:id": anchor, "w:name": "Topic" + anchor])
            heading.wordText(row.label)
            heading.add("w:bookmarkEnd", ["w:id": anchor])
            if !row.notes.isEmpty {
                let note = body.add("w:p")
                if options.indented {
                    note.add("w:pPr").add("w:ind", ["w:left": String(row.level * 225)])
                }
                note.wordText(row.notes)
            }
            for picture in row.pictures {
                nextPicture += 1
                let name = "media/picture\(nextPicture).png"
                let relationship = package.link(from: path, to: name, type: "image")
                try package.add("word/" + name, bytes: picture.data)
                body.wordImage(picture, id: nextPicture, relationship: relationship)
            }
            if center, options.contents, topics.count > 1 {
                let caption = body.add("w:p")
                caption.add("w:pPr").value("pStyle", "TOCHeading")
                caption.wordText("Contents")
                for item in topics where (1...3).contains(item.level) {
                    let toc = body.add("w:p")
                    let props = toc.add("w:pPr")
                    props.value("pStyle", "TOC\(item.level)")
                    props.add("w:ind", ["w:left": String((item.level - 1) * 300)])
                    let text = (options.numbered ? item.number + "  " : "") + item.label
                    toc.add("w:hyperlink", ["w:anchor": "Topic\(item.serial)"]).wordText(text)
                }
            }
        }
        let section = body.add("w:sectPr")
        if options.pageNumbers {
            let footer = XMLTree("w:ftr", wordNS)
            let line = footer.add("w:p")
            line.add("w:pPr").value("jc", "right")
            line.add("w:fldSimple", ["w:instr": "PAGE"]).wordText("1")
            try package.add("word/footer1.xml", footer, type: "wordprocessingml.footer")
            let id = package.link(from: path, to: "footer1.xml", type: "footer")
            section.add("w:footerReference", ["w:type": "default", "r:id": id])
        }
        section.add("w:pgSz", ["w:w": "11906", "w:h": "16838"])
        section.add(
            "w:pgMar",
            [
                "w:left": "1200", "w:right": "1200", "w:top": "1280", "w:bottom": "1280",
                "w:header": "620", "w:footer": "620", "w:gutter": "0",
            ])
        try package.add(path, root, type: "wordprocessingml.document.main")
        return try package.build()
    }

    private func wordStyles() -> XMLTree {
        let root = XMLTree("w:styles", wordNS)
        func style(
            _ id: String, _ name: String, _ size: Int, _ color: String, heading: Bool = false, depth: Int? = nil
        ) {
            let box = root.add("w:style", ["w:type": "paragraph", "w:styleId": id])
            box.value("name", name)
            if id == "Normal" {
                box.attributes["w:default"] = "1"
            } else {
                box.value("basedOn", "Normal")
                box.value("next", "Normal")
            }
            let paragraph = box.add("w:pPr")
            if heading { paragraph.add("w:keepNext") }
            paragraph.add("w:spacing", ["w:before": heading ? "230" : "30", "w:after": heading ? "100" : "130"])
            if let depth { paragraph.value("outlineLvl", String(depth)) }
            let run = box.add("w:rPr")
            let font = heading ? options.headingFont : options.bodyFont
            run.add("w:rFonts", ["w:ascii": font, "w:hAnsi": font, "w:eastAsia": "Hiragino Sans"])
            if heading { run.add("w:b") }
            run.value("color", color)
            run.value("sz", String(size))
        }
        style("Normal", "Normal", 22, "233445")
        style("Title", "Title", 52, "11494B", heading: true)
        style("TOCHeading", "TOC Heading", 27, "15494B", heading: true)
        for i in 1...9 {
            style(
                "Heading\(i)", "heading \(i)", max(23, 40 - 5 * i), i == 1 ? "0B6F68" : "244A67", heading: true,
                depth: i - 1)
            if i <= 3 { style("TOC\(i)", "toc \(i)", 22, "196780") }
        }
        return root
    }

    private func numbers() -> XMLTree {
        let root = XMLTree("w:numbering", wordNS)
        let group = root.add("w:abstractNum", ["w:abstractNumId": "0"])
        group.value("multiLevelType", "multilevel")
        for i in 0..<9 {
            let row = group.add("w:lvl", ["w:ilvl": String(i)])
            row.value("start", "1")
            row.value("numFmt", "decimal")
            row.value("suff", "space")
            row.value("lvlText", (1...(i + 1)).map { "%" + String($0) }.joined(separator: "."))
        }
        root.add("w:num", ["w:numId": "1"]).value("abstractNumId", "0")
        return root
    }
}

private extension XMLTree {
    func value(_ key: String, _ value: String) { add("w:" + key, ["w:val": value]) }
    func wordText(_ text: String) {
        let run = add("w:r")
        var fragment = ""
        func flush() {
            if !fragment.isEmpty { run.add("w:t", ["xml:space": "preserve"], text: fragment); fragment = "" }
        }
        for c in text {
            if c.isNewline || c == "\t" {
                flush()
                run.add(c.isNewline ? "w:br" : "w:tab")
            } else {
                fragment.append(c)
            }
        }
        flush()
    }

    func wordImage(_ art: OfficeImage, id: Int, relationship: String) {
        let fitted = art.fit(
            width: art.description == "Map overview" ? 465 : 312,
            height: art.description == "Map overview" ? 365 : 182)
        let dimensions = ["cx": String(Int(fitted.width * 12700)), "cy": String(Int(fitted.height * 12700))]
        let row = add("w:p")
        row.add("w:pPr").value("jc", "center")
        let area = row.add("w:r").add("w:drawing").add("wp:inline")
        area.add("wp:extent", dimensions)
        area.add("wp:docPr", ["id": String(id), "name": art.description, "descr": art.description])
        let graphic = area.add("a:graphic").add("a:graphicData", ["uri": OfficeXML.drawing + "picture"])
        let image = graphic.add("pic:pic")
        let identity = image.add("pic:nvPicPr")
        identity.add("pic:cNvPr", ["id": String(id), "name": "Image \(id)"])
        identity.add("pic:cNvPicPr")
        let fill = image.add("pic:blipFill")
        fill.add("a:blip", ["r:embed": relationship])
        fill.add("a:stretch").add("a:fillRect")
        let shape = image.add("pic:spPr")
        let transform = shape.add("a:xfrm")
        transform.add("a:off", ["x": "0", "y": "0"])
        transform.add("a:ext", dimensions)
        shape.add("a:prstGeom", ["prst": "rect"]).add("a:avLst")
    }
}
