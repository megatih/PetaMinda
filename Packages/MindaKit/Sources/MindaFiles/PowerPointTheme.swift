import Foundation

extension OfficeSlides {
    func slideTheme() -> XMLTree {
        let theme = options.theme
        let name = theme.rawValue.capitalized
        let root = XMLTree("a:theme", ["xmlns:a": OfficeXML.drawing + "main", "name": name])
        let elements = root.add("a:themeElements")
        let palette = elements.add("a:clrScheme", ["name": name])
        let colors = [
            ("dk1", "202E40"), ("lt1", "FFFFFF"), ("dk2", theme.ink), ("lt2", "F2F6F7"),
            ("accent1", theme.accent), ("accent2", theme.tint), ("accent3", "E29049"), ("accent4", "875FC0"),
            ("accent5", "C14C75"),
            ("accent6", "4E7FBD"), ("hlink", "1463A3"), ("folHlink", "6B4E96"),
        ]
        for (key, color) in colors { palette.add("a:" + key).add("a:srgbClr", ["val": color]) }
        let types = elements.add("a:fontScheme", ["name": "PetaMinda"])
        for (category, font) in [("majorFont", options.headingFont), ("minorFont", options.bodyFont)] {
            let item = types.add("a:" + category)
            item.add("a:latin", ["typeface": font])
            item.add("a:ea", ["typeface": "Hiragino Sans"])
            item.add("a:cs", ["typeface": "Arial"])
        }
        let styles = elements.add("a:fmtScheme", ["name": "Plain"])
        let fills = styles.add("a:fillStyleLst")
        let lines = styles.add("a:lnStyleLst")
        let effects = styles.add("a:effectStyleLst")
        let backgrounds = styles.add("a:bgFillStyleLst")
        for thickness in [6350, 12700, 25400] {
            let stroke = lines.add("a:ln", ["w": String(thickness)])
            for list in [fills, stroke, backgrounds] {
                list.add("a:solidFill").add("a:schemeClr", ["val": "phClr"])
            }
            stroke.add("a:prstDash", ["val": "solid"])
            effects.add("a:effectStyle").add("a:effectLst")
        }
        return root
    }
}
