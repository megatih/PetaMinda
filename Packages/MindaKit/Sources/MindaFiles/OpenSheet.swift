import Foundation

extension OfficeSheet {
    func ods() throws -> Data {
        let file = OpenPackage("spreadsheet")
        let page = file.layouts.add("style:page-layout", ["style:name": "Sheet"])
        page.add(
            "style:page-layout-properties",
            [
                "fo:page-width": widths.count > 8 ? "42cm" : "29.7cm",
                "fo:page-height": widths.count > 8 ? "29.7cm" : "21cm", "fo:margin": "1.3cm",
                "style:print-orientation": "landscape", "style:scale-to-X": "1",
            ])
        file.masters.add("style:master-page", ["style:name": "Standard", "style:page-layout-name": "Sheet"])
        file.auto.add(
            "style:style", ["style:name": "Data", "style:family": "table", "style:master-page-name": "Standard"])
        let grid = file.body.add("table:table", ["table:name": "Outline", "table:style-name": "Data"])
        for (i, width) in widths.enumerated() {
            let style = "Column\(i)"
            file.auto.add("style:style", ["style:name": style, "style:family": "table-column"])
                .add("style:table-column-properties", ["style:column-width": "\(width*6)pt"])
            grid.add("table:table-column", ["table:style-name": style])
        }
        for (i, color) in ["#FFFFFF", "#E2F3F1", "#11494B"].enumerated() {
            let style = file.auto.add("style:style", ["style:name": "Data\(i)", "style:family": "table-cell"])
            style.add(
                "style:table-cell-properties",
                [
                    "fo:background-color": color, "style:vertical-align": "middle",
                    "fo:wrap-option": "wrap", "fo:padding": "3pt",
                ])
            style.add(
                "style:text-properties",
                [
                    "fo:font-family": i == 0 ? options.bodyFont : options.headingFont,
                    "style:font-family-asian": "Hiragino Sans", "fo:font-size": "11pt",
                    "fo:color": i == 2 ? "#FFFFFF" : "#163749",
                    "fo:font-weight": i == 0 ? "normal" : "bold",
                ])
        }
        var sizes = Set<Int>()
        var containers = [grid]
        for (index, record) in rows.enumerated() {
            try Task.checkCancellation()
            let height = record.height
            if sizes.insert(height).inserted {
                file.auto.add("style:style", ["style:name": "Row\(height)", "style:family": "table-row"])
                    .add(
                        "style:table-row-properties",
                        ["style:row-height": "\(height)pt", "style:use-optimal-row-height": "true"])
            }
            while containers.count > record.level + 1 { containers.removeLast() }
            while containers.count <= record.level {
                let group = containers[containers.count - 1].add("table:table-row-group")
                containers.append(group)
            }
            let parent = index == 0 ? grid.add("table:table-header-rows") : containers[record.level]
            let row = parent.add("table:table-row", ["table:style-name": "Row\(height)"])
            if record.values.isEmpty { row.add("table:table-cell") }
            for value in record.values {
                let style = index == 0 ? "Data2" : (record.section ? "Data1" : "Data0")
                let cell = row.add("table:table-cell", ["table:style-name": style])
                switch value {
                case .text(let text):
                    cell.attributes["office:value-type"] = "string"
                    OpenXML.characters(text, in: cell.add("text:p"))
                case .number(let number):
                    cell.attributes["office:value-type"] = "float"
                    cell.attributes["office:value"] = number
                    cell.add("text:p", text: number)
                }
            }
        }
        return try file.build()
    }
}
