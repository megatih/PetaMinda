import CoreGraphics
import Foundation
import MindaCore

private let slideNS = [
    "xmlns:p": "http://schemas.openxmlformats.org/presentationml/2006/main",
    "xmlns:a": OfficeXML.drawing + "main", "xmlns:r": OfficeXML.relationship,
]
private let ppt = "presentationml."
private let colorMap = [
    "bg1": "lt1", "tx1": "dk1", "bg2": "lt2", "tx2": "dk2", "accent1": "accent1", "accent2": "accent2",
    "accent3": "accent3", "accent4": "accent4", "accent5": "accent5", "accent6": "accent6", "hlink": "hlink",
    "folHlink": "folHlink",
]

extension OfficeSlides {
    func powerPoint() throws -> Data {
        let path = "ppt/presentation.xml"
        let package = OfficePackage(main: path)
        let root = XMLTree("p:presentation", slideNS)
        let master = package.link(from: path, to: "slideMasters/slideMaster1.xml", type: "slideMaster")
        root.add("p:sldMasterIdLst").add("p:sldMasterId", ["id": "2147483648", "r:id": master])
        let includeNotes = pages.contains { !$0.notes.isEmpty }
        if includeNotes {
            let id = package.link(from: path, to: "notesMasters/notesMaster1.xml", type: "notesMaster")
            root.add("p:notesMasterIdLst").add("p:notesMasterId", ["r:id": id])
        }
        try masters(package, notes: includeNotes)
        let ids = root.add("p:sldIdLst")
        for (i, page) in pages.enumerated() {
            try Task.checkCancellation()
            let name = "slide\(i+1).xml"
            let owner = "ppt/slides/" + name
            let relation = package.link(from: path, to: "slides/" + name, type: "slide")
            ids.add("p:sldId", ["id": String(256 + i), "r:id": relation])
            package.link(from: owner, to: "../slideLayouts/slideLayout1.xml", type: "slideLayout")
            let slide = XMLTree("p:sld", slideNS)
            let tree = slide.shapes(page.title)
            for (index, box) in try layout(i).enumerated() {
                let id = String(index + 2)
                switch box.content {
                case .color(let color):
                    let shape = tree.shape(id, "Panel")
                    shape.add("p:spPr").geometry(box.frame, color: color)
                case .paragraph(let text):
                    let shape = tree.shape(id, text.title ? "Title" : "Text", text: true)
                    shape.add("p:spPr").geometry(box.frame)
                    shape.textBox(text)
                case .image(let image):
                    let part = "media/image\(i+1).png"
                    try package.add("ppt/" + part, bytes: image.data)
                    let rid = package.link(from: owner, to: "../" + part, type: "image")
                    let picture = tree.add("p:pic")
                    let desc = picture.add("p:nvPicPr")
                    desc.add("p:cNvPr", ["id": id, "name": "Illustration", "descr": image.description])
                    desc.add("p:cNvPicPr").add("a:picLocks", ["noChangeAspect": "1"])
                    desc.add("p:nvPr")
                    let fill = picture.add("p:blipFill")
                    fill.add("a:blip", ["r:embed": rid])
                    fill.add("a:stretch").add("a:fillRect")
                    picture.add("p:spPr").geometry(box.frame)
                }
            }
            slide.add("p:clrMapOvr").add("a:masterClrMapping")
            if options.transition != .none {
                let effect = slide.add("p:transition", ["spd": "med"])
                effect.add("p:" + options.transition.rawValue)
            }
            if !page.notes.isEmpty {
                try notes(page.notes, at: i, package: package, owner: owner, name: name)
            }
            try package.add(owner, slide, type: ppt + "slide")
        }
        root.add("p:sldSz", ["cx": "12192000", "cy": "6858000", "type": "screen16x9"])
        root.add("p:notesSz", ["cx": "6858000", "cy": "9144000"])
        try package.add(path, root, type: ppt + "presentation.main")
        return try package.build()
    }

    private func notes(_ notes: String, at index: Int, package: OfficePackage, owner: String, name: String) throws
    {
        let file = "notesSlides/notesSlide\(index+1).xml"
        package.link(from: owner, to: "../" + file, type: "notesSlide")
        package.link(from: "ppt/" + file, to: "../notesMasters/notesMaster1.xml", type: "notesMaster")
        package.link(from: "ppt/" + file, to: "../slides/" + name, type: "slide")
        let root = XMLTree("p:notes", slideNS)
        let tree = root.shapes("Speaker notes")
        let body = tree.shape("2", "Notes", placeholder: "body")
        body.add("p:spPr").geometry(CGRect(x: 48, y: 350, width: 444, height: 325))
        let block = body.add("p:txBody")
        block.add("a:bodyPr")
        block.add("a:lstStyle")
        for line in notes.components(separatedBy: .newlines) {
            let p = block.add("a:p")
            if !line.isEmpty { p.add("a:r").add("a:t", text: line) }
        }
        root.add("p:clrMapOvr").add("a:masterClrMapping")
        try package.add("ppt/" + file, root, type: ppt + "notesSlide")
    }

    private func masters(_ package: OfficePackage, notes: Bool) throws {
        let base = "ppt/slideMasters/slideMaster1.xml"
        let blank = "ppt/slideLayouts/slideLayout1.xml"
        let master = XMLTree("p:sldMaster", slideNS)
        _ = master.shapes("PetaMinda")
        master.add("p:clrMap", colorMap)
        let id = package.link(from: base, to: "../slideLayouts/slideLayout1.xml", type: "slideLayout")
        master.add("p:sldLayoutIdLst").add("p:sldLayoutId", ["id": "2147483649", "r:id": id])
        package.link(from: base, to: "../theme/theme1.xml", type: "theme")
        let style = master.add("p:txStyles")
        for key in ["titleStyle", "bodyStyle", "otherStyle"] { style.add("p:" + key) }
        try package.add(base, master, type: ppt + "slideMaster")
        let layout = XMLTree("p:sldLayout", slideNS)
        layout.attributes["type"] = "blank"
        layout.attributes["preserve"] = "1"
        _ = layout.shapes("Blank")
        layout.add("p:clrMapOvr").add("a:masterClrMapping")
        package.link(from: blank, to: "../slideMasters/slideMaster1.xml", type: "slideMaster")
        try package.add(blank, layout, type: ppt + "slideLayout")
        if notes {
            let owner = "ppt/notesMasters/notesMaster1.xml"
            let root = XMLTree("p:notesMaster", slideNS)
            let body = root.shapes("Presenter").shape("2", "Notes", placeholder: "body")
            body.add("p:spPr").geometry(CGRect(x: 48, y: 350, width: 444, height: 325))
            root.add("p:clrMap", colorMap)
            root.add("p:notesStyle")
            package.link(from: owner, to: "../theme/theme1.xml", type: "theme")
            try package.add(owner, root, type: ppt + "notesMaster")
        }
        try package.add("ppt/theme/theme1.xml", slideTheme(), type: "theme")
    }
}

private extension XMLTree {
    func shapes(_ title: String) -> XMLTree {
        let tree = add("p:cSld", ["name": String(title.prefix(128))]).add("p:spTree")
        let header = tree.add("p:nvGrpSpPr")
        header.add("p:cNvPr", ["id": "1", "name": "Slide"])
        header.add("p:cNvGrpSpPr")
        header.add("p:nvPr")
        tree.add("p:grpSpPr")
        return tree
    }

    func shape(_ id: String, _ name: String, text: Bool = false, placeholder: String? = nil) -> XMLTree {
        let item = add("p:sp")
        let metadata = item.add("p:nvSpPr")
        metadata.add("p:cNvPr", ["id": id, "name": name + " " + id])
        metadata.add("p:cNvSpPr", text ? ["txBox": "1"] : [:])
        let props = metadata.add("p:nvPr")
        if let placeholder { props.add("p:ph", ["type": placeholder, "idx": "1"]) }
        return item
    }

    func geometry(_ box: CGRect, color: String? = nil) {
        func length(_ n: CGFloat) -> String { String(Int((n * 12700).rounded())) }
        let frame = add("a:xfrm")
        frame.add("a:off", ["x": length(box.minX), "y": length(box.minY)])
        frame.add("a:ext", ["cx": length(box.width), "cy": length(box.height)])
        add("a:prstGeom", ["prst": "rect"]).add("a:avLst")
        if let color { add("a:solidFill").add("a:srgbClr", ["val": color]) } else { add("a:noFill") }
        add("a:ln").add("a:noFill")
    }

    func textBox(_ line: SlideBox.Text) {
        let box = add("p:txBody")
        box.add("a:bodyPr", ["wrap": "none", "lIns": "0", "tIns": "0", "rIns": "0", "bIns": "0", "anchor": "ctr"])
            .add("a:normAutofit")
        box.add("a:lstStyle")
        let paragraph = box.add("a:p")
        paragraph.add("a:pPr", ["algn": "l"]).add("a:buNone")
        let run = paragraph.add("a:r")
        let props = run.add("a:rPr", ["sz": String(line.size * 100), "b": line.bold ? "1" : "0"])
        props.add("a:solidFill").add("a:srgbClr", ["val": line.color])
        props.add("a:latin", ["typeface": line.family])
        props.add("a:ea", ["typeface": "Hiragino Sans"])
        run.add("a:t", text: line.value)
    }
}
