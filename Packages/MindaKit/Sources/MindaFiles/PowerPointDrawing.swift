import CoreGraphics
import Foundation
import OfficeIdentifiers

/// OfficeArt units in PPT are eighths of a point. Each drawing gets
/// its own cluster, a root group, zero or more objects and a background.
struct PowerPointDrawing {
    struct Object {
        var box: SlideBox
        var placeholder: Int?
        var image: Int?
    }
    let number: Int
    let objects: [Object]
    var count: Int { objects.count + 2 }
    var base: Int { number * 1024 }
    var last: Int { base + count - 1 }

    func write(to out: inout OfficeBytes) {
        out.atom(1036, 15) { drawing in
            drawing.atom(0xf002, 15) { layer in
                layer.atom(0xf008, 0, number) {
                    $0.u32(count); $0.u32(last)
                }
                layer.atom(0xf003, 15) { group in
                    group.atom(0xf004, 15) { shape in
                        shape.atom(0xf009, 1) { $0.zeros(16) }
                        shape.atom(0xf00a, 2) {
                            $0.u32(base); $0.u32(5)
                        }
                    }
                    for (i, object) in objects.enumerated() {
                        shape(object, id: base + 1 + i, into: &group)
                    }
                }
                layer.atom(0xf004, 15) { shape in
                    shape.atom(0xf00a, 2, 1) {
                        $0.u32(last); $0.u32(0x0c00)
                    }
                    shape.shapeProperties([
                        (385, 0xff_ffff), (447, 0x0010_0010), (511, 0x0008_0000), (831, 0x0001_0001),
                    ])
                }
            }
        }
    }

    private func shape(_ object: Object, id: Int, into out: inout OfficeBytes) {
        out.atom(0xf004, 15) { shape in
            shape.atom(0xf00a, 2, object.image == nil ? 1 : 75) {
                $0.u32(id); $0.u32(0x0a00)
            }
            let lineOff = (511, 0x0008_0000)
            let fillOff = (447, 0x0010_0000)
            switch object.box.content {
            case .color(let color):
                shape.shapeProperties([(385, OfficeBytes.bgr(color)), (447, 0x0010_0010), lineOff])
            case .image:
                shape.shapeProperties([(0x4104, object.image ?? 0), fillOff, lineOff])
            case .paragraph:
                let wrap = object.placeholder == nil ? 2 : 0
                shape.shapeProperties([
                    (128, id), (129, 0), (130, 0), (131, 0), (132, 0), (133, wrap),
                    (135, object.placeholder == nil ? 1 : 0), (191, 0x0004_0000), fillOff, lineOff,
                ])
            }
            let frame = object.box.frame
            shape.atom(0xf010) { o in
                for position in [frame.minY, frame.minX, frame.maxX, frame.maxY] {
                    o.u16(Int((position * 8).rounded()))
                }
            }
            if let type = object.placeholder {
                shape.atom(0xf011, 15) { client in
                    client.atom(3011) { o in
                        o.u32(0); o.u8(type); o.zeros(3)
                    }
                }
            }
            if case .paragraph(let label) = object.box.content {
                let type: Int
                switch object.placeholder {
                case 1: type = 0
                case 2: type = 1
                case 5, 6, 11, 12: type = 2
                default: type = 4
                }
                shape.clientText(label, type: type)
            }
        }
    }
}

private extension OfficeBytes {
    mutating func shapeProperties(_ fields: [(Int, Int)]) {
        atom(0xf00b, 3, fields.count) { properties in
            for (id, value) in fields { properties.u16(id); properties.u32(value) }
        }
    }
}

struct PowerPointImages {
    private struct Entry {
        let id: Data
        let start: Int
        let count: Int
    }
    private var entries = [Entry]()
    private(set) var stream = OfficeBytes()
    mutating func register(_ image: OfficeImage) -> Int {
        var id = [UInt8](repeating: 0, count: 16)
        image.data.withUnsafeBytes { buffer in
            OfficePNGIdentifier(buffer.baseAddress, UInt32(buffer.count), &id)
        }
        entries.append(Entry(id: Data(id), start: stream.count, count: image.data.count + 25))
        stream.header(0xf01e, 0, 0x6e0, image.data.count + 17)
        stream.bytes(Data(id)); stream.u8(255); stream.bytes(image.data)
        return entries.count
    }
    func group(_ drawings: [PowerPointDrawing], into out: inout OfficeBytes) {
        out.atom(1035, 15) { container in
            container.atom(0xf000, 15) { layer in
                layer.atom(0xf006) { d in
                    d.u32((drawings.last?.last ?? 0) + 1); d.u32(drawings.count + 1)
                    d.u32(drawings.reduce(0) { $0 + $1.count }); d.u32(drawings.count)
                    for item in drawings { d.u32(item.number); d.u32(item.count) }
                }
                if !entries.isEmpty {
                    layer.atom(0xf001, 15, entries.count) { store in
                        for entry in entries {
                            store.atom(0xf007, 2, 6) { o in
                                o.u8(6); o.u8(6); o.bytes(entry.id); o.u16(0xff)
                                o.u32(entry.count); o.u32(1); o.u32(entry.start); o.zeros(4)
                            }
                        }
                    }
                }
            }
        }
    }
}
