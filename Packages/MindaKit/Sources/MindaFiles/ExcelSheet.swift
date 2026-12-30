import Foundation

private let sheetNS = "http://schemas.openxmlformats.org/spreadsheetml/2006/main"

extension OfficeSheet {
    func xlsx() throws -> Data {
        let path = "xl/workbook.xml"
        let package = OfficePackage(main: path)
        let book = XMLTree("workbook", ["xmlns": sheetNS, "xmlns:r": OfficeXML.relationship])
        package.link(from: path, to: "styles.xml", type: "styles")
        let id = package.link(from: path, to: "worksheets/sheet1.xml", type: "worksheet")
        book.add("sheets").add("sheet", ["name": "Outline", "sheetId": "1", "r:id": id])
        book.add("definedNames").add(
            "definedName", ["name": "_xlnm.Print_Titles", "localSheetId": "0"], text: "Outline!$1:$1")
        try package.add(path, book, type: "spreadsheetml.sheet.main")
        try package.add("xl/styles.xml", sheetStyles(), type: "spreadsheetml.styles")
        let sheet = XMLTree("worksheet", ["xmlns": sheetNS])
        let properties = sheet.add("sheetPr")
        properties.add("outlinePr", ["summaryBelow": "0"])
        properties.add("pageSetUpPr", ["fitToPage": "1"])
        let view = sheet.add("sheetViews").add("sheetView", ["workbookViewId": "0", "showGridLines": "0"])
        view.add("pane", ["ySplit": "1", "topLeftCell": "A2", "activePane": "bottomLeft", "state": "frozen"])
        sheet.add("sheetFormatPr", ["defaultRowHeight": "22", "outlineLevelRow": options.nested ? "7" : "0"])
        let columns = sheet.add("cols")
        for (column, width) in widths.enumerated() {
            let key = String(column + 1)
            columns.add("col", ["min": key, "max": key, "width": String(width), "customWidth": "1"])
        }
        let grid = sheet.add("sheetData")
        for (offset, record) in rows.enumerated() {
            try Task.checkCancellation()
            let number = String(offset + 1)
            let row = grid.add("row", ["r": number, "ht": String(record.height), "customHeight": "1"])
            if record.level > 0 { row.attributes["outlineLevel"] = String(record.level) }
            for (column, value) in record.values.enumerated() {
                let address = String(UnicodeScalar(UInt8(65 + column))) + number
                let style = offset == 0 ? "2" : (record.section ? "1" : "0")
                let cell = row.add("c", ["r": address, "s": style])
                switch value {
                case .text(let text):
                    cell.attributes["t"] = "inlineStr"
                    let escaped = text.replacingOccurrences(of: "_x", with: "_x005F_x")
                    cell.add("is").add("t", text: escaped)
                case .number(let number):
                    cell.add("v", text: number)
                }
            }
        }
        sheet.add(
            "pageMargins",
            ["left": "0.35", "right": "0.35", "top": "0.5", "bottom": "0.5", "header": "0.2", "footer": "0.2"])
        sheet.add(
            "pageSetup",
            [
                "orientation": "landscape", "fitToWidth": "1", "fitToHeight": "0",
                "paperSize": widths.count > 8 ? "8" : "9",
            ])
        try package.add("xl/worksheets/sheet1.xml", sheet, type: "spreadsheetml.worksheet")
        return try package.build()
    }

    private func sheetStyles() -> XMLTree {
        let definitions = XMLTree("styleSheet", ["xmlns": sheetNS])
        let fonts = definitions.add("fonts", ["count": "3"])
        for (i, color) in ["FF22354B", "FF154E54", "FFFFFFFF"].enumerated() {
            let font = fonts.add("font")
            if i != 0 { font.add("b") }
            font.add("sz", ["val": "11"])
            font.add("color", ["rgb": color])
            font.add("name", ["val": i == 0 ? options.bodyFont : options.headingFont])
        }
        let fills = definitions.add("fills", ["count": "4"])
        for type in ["none", "gray125"] { fills.add("fill").add("patternFill", ["patternType": type]) }
        for color in ["FFE2F3F1", "FF11494B"] {
            let pattern = fills.add("fill").add("patternFill", ["patternType": "solid"])
            pattern.add("fgColor", ["rgb": color])
            pattern.add("bgColor", ["indexed": "64"])
        }
        let border = definitions.add("borders", ["count": "1"]).add("border")
        for edge in ["left", "right", "top", "bottom", "diagonal"] { border.add(edge) }
        definitions.add("cellStyleXfs", ["count": "1"]).add(
            "xf", ["borderId": "0", "fillId": "0", "fontId": "0", "numFmtId": "0"])
        let formats = definitions.add("cellXfs", ["count": "3"])
        for (i, fill) in ["0", "2", "3"].enumerated() {
            let cell = formats.add(
                "xf",
                [
                    "numFmtId": "0", "borderId": "0", "fontId": String(i), "fillId": fill, "xfId": "0",
                    "applyFont": "1", "applyFill": "1", "applyAlignment": "1",
                ])
            cell.add("alignment", ["vertical": "center", "wrapText": "1"])
        }
        definitions.add("cellStyles", ["count": "1"]).add(
            "cellStyle", ["name": "Normal", "xfId": "0", "builtinId": "0"])
        return definitions
    }
}
