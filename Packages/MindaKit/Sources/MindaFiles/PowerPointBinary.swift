import CoreGraphics
import Foundation
import MindaCore

/// A single edit in a version 3 compound file. Persist identifiers
/// follow the document, the masters, the slides and then their notes.
struct PowerPointBinary {
    typealias Object = PowerPointDrawing.Object
    let options: OfficeOptions
    let count: Int
    private var drawings = [PowerPointDrawing]()
    private var images = PowerPointImages()
    private let masterID = 0x8000_0000

    init(_ stage: OfficeSlides) throws {
        options = stage.options
        count = stage.pages.count
        guard count > 0, count <= 2046 else { throw MapError.limitExceeded }
        func placeholder(_ kind: Int, _ frame: CGRect, _ value: String = "") -> Object {
            let p = SlideBox.Text(
                value: value, size: 16, color: "172739", family: stage.options.bodyFont, bold: false, title: false)
            return Object(box: SlideBox(frame: frame, content: .paragraph(p)), placeholder: kind)
        }
        let title = CGRect(x: 48, y: 36, width: 864, height: 92)
        let body = CGRect(x: 48, y: 144, width: 864, height: 360)
        let view = CGRect(x: 36, y: 36, width: 468, height: 263.25)
        let notes = CGRect(x: 36, y: 320, width: 468, height: 364)
        drawings.append(PowerPointDrawing(number: 1, objects: [placeholder(1, title), placeholder(2, body)]))
        drawings.append(PowerPointDrawing(number: 2, objects: [placeholder(5, view), placeholder(6, notes)]))
        for i in stage.pages.indices {
            try Task.checkCancellation()
            var objects = [Object]()
            for box in try stage.layout(i) {
                var object = Object(box: box)
                if case .image(let image) = box.content { object.image = images.register(image) }
                objects.append(object)
            }
            drawings.append(PowerPointDrawing(number: drawings.count + 1, objects: objects))
        }
        for page in stage.pages {
            guard page.notes.utf16.count <= 100_000 else { throw MapError.limitExceeded }
            let contents = [placeholder(11, view), placeholder(12, notes, page.notes)]
            drawings.append(PowerPointDrawing(number: drawings.count + 1, objects: contents))
        }
    }

    func file() throws -> Data {
        var out = OfficeBytes()
        var positions = [0]
        try Task.checkCancellation()
        document(&out)
        positions.append(out.count)
        master(&out)
        positions.append(out.count)
        note(nil, into: &out)
        for i in 0..<count {
            try Task.checkCancellation()
            positions.append(out.count)
            slide(i, into: &out)
        }
        for i in 0..<count {
            try Task.checkCancellation()
            positions.append(out.count)
            note(i, into: &out)
        }
        let directory = out.count
        out.atom(6002) { table in
            table.u32(positions.count << 20 | 1)
            for position in positions { table.u32(position) }
        }
        let edit = out.count
        out.atom(4085) { o in
            o.u32(256); o.u16(0); o.u8(0); o.u8(3)
            o.u32(0); o.u32(directory); o.u32(1); o.u32(positions.count + 1)
            o.u16(1); o.u16(0)
        }
        var current = OfficeBytes()
        current.atom(4086) { o in
            let author = "PetaMinda"
            o.u32(20); o.u32(0xe391_c05f); o.u32(edit)
            o.u16(author.utf8.count); o.u16(0x03f4); o.u8(3); o.u8(0); o.u16(0)
            o.bytes(Data(author.utf8)); o.u32(8); o.text(author)
        }
        var streams = ["Current User": current.data, "PowerPoint Document": out.data]
        if images.stream.count > 0 { streams["Pictures"] = images.stream.data }
        return try CompoundWriter.encode(streams)
    }

    private func document(_ out: inout OfficeBytes) {
        out.atom(1000, 15) { doc in
            doc.atom(1001, 1) { o in
                o.u32(960 * 8); o.u32(540 * 8); o.u32(540 * 8); o.u32(720 * 8)
                o.u32(1); o.u32(1); o.u32(3); o.u32(0)
                o.u16(1); o.u16(6); o.zeros(4)
            }
            doc.textCollection(options)
            images.group(drawings, into: &doc)
            doc.atom(4080, 15, 1) { $0.persist(2, id: masterID, master: true) }
            doc.atom(4080, 15) { slides in
                for i in 0..<count { slides.persist(4 + i, id: 256 + i) }
            }
            doc.atom(4080, 15, 2) { notes in
                for i in 0..<count { notes.persist(4 + count + i, id: 256 + i) }
            }
            doc.atom(1002)
        }
    }
    private func scheme(_ out: inout OfficeBytes, instance: Int = 1) {
        out.atom(2032, 0, instance) { o in
            let palette = [
                "FFFFFF", "172739", "949CA7", options.theme.ink, options.theme.tint, options.theme.accent,
                "296597", "713B91",
            ]
            for color in palette { o.u32(OfficeBytes.bgr(color)) }
        }
    }
    private func master(_ out: inout OfficeBytes) {
        out.atom(1016, 15) { page in
            page.atom(1007, 2) { o in
                o.u32(1); o.u8(1); o.u8(2); o.zeros(18)
            }
            scheme(&page, instance: 6)
            for style in 0...2 { page.masterStyle(style) }
            drawings[0].write(to: &page)
            scheme(&page)
        }
    }
    private func slide(_ i: Int, into out: inout OfficeBytes) {
        out.atom(1006, 15) { page in
            page.atom(1007, 2) { o in
                o.u32(16); o.zeros(8); o.u32(masterID); o.u32(256 + i)
                o.u16(0); o.u16(0)
            }
            if options.transition != .none {
                page.atom(1017) { o in
                    let transition: Int =
                        switch options.transition {
                        case .none: 0
                        case .cover: 4
                        case .uncover: 7
                        case .fade: 6
                        case .wipe: 10
                        case .push: 20
                        }
                    o.u32(0); o.u32(0); o.u8(0); o.u8(transition)
                    o.u16(1); o.u8(1); o.zeros(3)
                }
            }
            drawings[2 + i].write(to: &page)
            scheme(&page)
        }
    }
    private func note(_ i: Int?, into out: inout OfficeBytes) {
        out.atom(1008, 15) { page in
            page.atom(1009, 1) { o in
                o.u32(i.map { 256 + $0 } ?? 0); o.u16(i == nil ? 0 : 3); o.u16(0)
            }
            drawings[i.map { 2 + count + $0 } ?? 1].write(to: &page)
            scheme(&page)
        }
    }
}

private extension OfficeBytes {
    mutating func persist(_ ref: Int, id: Int, master: Bool = false) {
        atom(1011) { o in
            o.u32(ref); o.u32(master ? 0 : 4); o.u32(0); o.u32(id); o.u32(0)
        }
    }
}
