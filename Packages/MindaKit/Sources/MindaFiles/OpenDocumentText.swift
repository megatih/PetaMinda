import Foundation
import MindaCore

extension OfficeReport {
    func openDocumentText() throws -> Data {
        let file = OpenPackage("text")
        let page = file.layouts.add("style:page-layout", ["style:name": "Sheet"])
        page.add(
            "style:page-layout-properties",
            [
                "fo:page-width": "21cm", "fo:page-height": "29.7cm",
                "fo:margin": "2.1cm", "style:print-orientation": "portrait",
            ])
        let master = file.masters.add(
            "style:master-page", ["style:name": "Standard", "style:page-layout-name": "Sheet"])
        if options.pageNumbers {
            master.add("style:footer").add("text:p", ["text:style-name": "Footer"]).add(
                "text:page-number", ["text:select-page": "current"], text: "1")
        }
        func paragraph(
            _ style: String, size: Int, color: String, level: Int = 0, bold: Bool = false,
            alignment: String = "start"
        ) {
            let format = file.definitions.add("style:style", ["style:name": style, "style:family": "paragraph"])
            let indent = options.indented ? level * 12 : 0
            format.add(
                "style:paragraph-properties",
                [
                    "fo:margin-left": "\(indent)pt", "fo:margin-top": bold ? "12pt" : "3pt",
                    "fo:margin-bottom": "5pt", "fo:keep-with-next": bold ? "always" : "auto",
                    "fo:text-align": alignment,
                ])
            format.add(
                "style:text-properties",
                [
                    "fo:font-size": "\(size)pt", "fo:font-weight": bold ? "bold" : "normal",
                    "fo:color": color, "style:font-family-asian": "Hiragino Sans",
                    "fo:font-family": bold ? options.headingFont : options.bodyFont,
                ])
        }
        paragraph("Title", size: 26, color: "#11494B", bold: true)
        paragraph("ContentsTitle", size: 16, color: "#15494B", bold: true)
        paragraph("Index", size: 11, color: "#196780")
        paragraph("Footer", size: 10, color: "#365164", alignment: "end")
        paragraph("Illustration", size: 11, color: "#264561", alignment: "center")
        for i in 0...9 {
            paragraph(
                "Heading\(i)", size: max(12, 20 - 2 * i), color: i <= 1 ? "#0B6F68" : "#244A67", level: i,
                bold: true)
            paragraph("Body\(i)", size: 11, color: "#233445", level: i)
        }
        for topic in topics {
            try Task.checkCancellation()
            let center = topic.level == 0
            let heading =
                topic.level == 0
                ? file.body.add("text:p", ["text:style-name": "Title"])
                : file.body.add(
                    "text:h",
                    ["text:outline-level": String(topic.level), "text:style-name": "Heading\(topic.level)"])
            let key = "Topic\(topic.serial)"
            heading.add("text:bookmark", ["text:name": key])
            let value = (options.numbered && !center ? topic.number + " " : "") + topic.label
            OpenXML.characters(value, in: heading.add("text:span"))
            if !topic.notes.isEmpty {
                let body = file.body.add("text:p", ["text:style-name": "Body\(topic.level)"])
                OpenXML.characters(topic.notes, in: body)
            }
            for art in topic.pictures {
                let isMap = art.description == "Map overview"
                let size = art.fit(width: isMap ? 465 : 312, height: isMap ? 360 : 182)
                let paragraph = file.body.add("text:p", ["text:style-name": "Illustration"])
                try file.picture(
                    art, in: paragraph,
                    position: [
                        "text:anchor-type": "as-char",
                        "svg:width": "\(max(1,Int(size.width)))pt", "svg:height": "\(max(1,Int(size.height)))pt",
                    ])
            }
            if center, options.contents, topics.count > 1 {
                file.body.add("text:p", ["text:style-name": "ContentsTitle"], text: "Contents")
                for item in topics where (1...3).contains(item.level) {
                    let link = file.body.add("text:p", ["text:style-name": "Index"])
                        .add("text:a", ["xlink:type": "simple", "xlink:href": "#Topic\(item.serial)"])
                    let value = (options.numbered ? item.number + " " : "") + item.label
                    OpenXML.characters(value, in: link)
                }
            }
        }
        return try file.build()
    }
}
