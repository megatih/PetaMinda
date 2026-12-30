import CoreGraphics
import Foundation

extension OfficeSlides {
    func openPresentation() throws -> Data {
        let package = OpenPackage("presentation")
        let page = package.layouts.add("style:page-layout", ["style:name": "Wide"])
        page.add(
            "style:page-layout-properties",
            [
                "fo:page-width": "960pt", "fo:page-height": "540pt", "fo:margin": "0pt",
                "style:print-orientation": "landscape",
            ])
        let speaker = package.layouts.add("style:page-layout", ["style:name": "NotesPage"])
        speaker.add(
            "style:page-layout-properties",
            [
                "fo:page-width": "540pt", "fo:page-height": "720pt", "fo:margin": "0pt",
                "style:print-orientation": "portrait",
            ])
        package.masters.add("style:master-page", ["style:name": "Blank", "style:page-layout-name": "Wide"])
        let change = package.auto.add("style:style", ["style:name": "Transfer", "style:family": "drawing-page"])
        let effect: String
        switch options.transition {
        case .none: effect = "none"
        case .fade: effect = "dissolve"
        case .wipe: effect = "fade-from-right"
        case .push: effect = "move-from-left"
        case .cover: effect = "move-from-right"
        case .uncover: effect = "uncover-to-left"
        }
        change.add(
            "style:drawing-page-properties",
            [
                "presentation:transition-style": effect,
                "presentation:transition-type": "manual", "draw:fill": "solid", "draw:fill-color": "#FFFFFF",
            ])

        let base = [
            "draw:stroke": "none", "draw:fill": "none", "fo:padding": "0pt", "draw:auto-grow-height": "false",
            "draw:textarea-vertical-align": "middle",
        ]
        package.auto.add("style:style", ["style:name": "Line", "style:family": "graphic"])
            .add("style:graphic-properties", base)
        package.auto.add("style:style", ["style:name": "Notes", "style:family": "presentation"])
            .add("style:graphic-properties", ["draw:stroke": "none", "draw:fill": "none"])
        var defined = Set<String>()
        func paint(_ ink: String) -> String {
            let key = "Block" + ink
            if defined.insert(key).inserted {
                package.auto.add("style:style", ["style:name": key, "style:family": "graphic"])
                    .add(
                        "style:graphic-properties",
                        ["draw:stroke": "none", "draw:fill": "solid", "draw:fill-color": "#" + ink])
            }
            return key
        }
        func type(_ line: SlideBox.Text) -> String {
            let key = (line.bold ? "Heading" : "Body") + String(line.size) + line.color
            if defined.insert(key).inserted {
                let style = package.auto.add("style:style", ["style:name": key, "style:family": "paragraph"])
                style.add("style:paragraph-properties", ["fo:text-align": "start", "fo:margin": "0pt"])
                let size = "\(line.size)pt"
                let weight = line.bold ? "bold" : "normal"
                style.add(
                    "style:text-properties",
                    [
                        "fo:font-size": size, "fo:color": "#" + line.color, "fo:font-weight": weight,
                        "fo:font-family": line.family, "style:font-family-asian": "Hiragino Sans",
                        "style:font-size-asian": size, "style:font-weight-asian": weight,
                    ])
            }
            return key
        }
        func pt(_ value: CGFloat) -> String { String((value * 100).rounded() / 100) + "pt" }
        for (index, record) in pages.enumerated() {
            try Task.checkCancellation()
            let slide = package.body.add(
                "draw:page",
                [
                    "draw:master-page-name": "Blank", "draw:style-name": "Transfer",
                    "draw:name": "\(index+1) " + String(record.title.prefix(100)),
                ])
            for box in try layout(index) {
                var frame = [
                    "svg:x": pt(box.frame.minX), "svg:y": pt(box.frame.minY),
                    "svg:width": pt(box.frame.width), "svg:height": pt(box.frame.height),
                ]
                switch box.content {
                case .image(let picture):
                    try package.picture(picture, in: slide, position: frame)
                case .color(let ink):
                    frame["draw:style-name"] = paint(ink)
                    slide.add("draw:rect", frame)
                case .paragraph(let line):
                    frame["draw:style-name"] = "Line"
                    let box = slide.add("draw:frame", frame).add("draw:text-box")
                    let paragraph = box.add("text:p", ["text:style-name": type(line)])
                    OpenXML.characters(line.value, in: paragraph)
                }
            }
            if !record.notes.isEmpty {
                let notes = slide.add("presentation:notes", ["style:page-layout-name": "NotesPage"])
                let box = notes.add(
                    "draw:frame",
                    [
                        "svg:x": "48pt", "svg:y": "330pt", "svg:width": "444pt", "svg:height": "330pt",
                        "presentation:class": "notes", "presentation:style-name": "Notes",
                    ]
                ).add("draw:text-box")
                for line in record.notes.components(separatedBy: .newlines) {
                    OpenXML.characters(line, in: box.add("text:p"))
                }
            }
        }
        return try package.build()
    }
}
