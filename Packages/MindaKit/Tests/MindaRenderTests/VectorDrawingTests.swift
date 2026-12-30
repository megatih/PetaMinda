import CoreGraphics
import Foundation
import MindaCore
import Testing
@testable import MindaRender

struct VectorDrawingTests {
    @Test func paths() throws {
        let file = try ArtworkOutputTests().sample()
        let settings = ArtworkSize()
        let art = try Artwork(file)
        let plain = try art.svg(settings)
        let text = String(decoding: plain.data, as: UTF8.self)
        #expect(text.contains("<title>Blue &lt; Green &amp; 木</title>") && text.contains("aria-label=\"Rain\""))
        #expect(text.contains("<path ") && text.contains("C") && text.contains("filter="))
        #expect(
            !text.contains("<image") && !text.contains("<script") && !text.contains("<font")
                && !text.contains("<text "))
        let inside = try Artwork(file, root: "b").svg(settings)
        #expect(!String(decoding: inside.data, as: UTF8.self).contains("Outside"))
        #expect(throws: MapError.unsupportedVersion) { try Artwork(file, source: .table).svg(settings) }
        for kind in DiagramKind.allCases {
            let output = try Artwork(file, source: .diagram(kind)).svg(settings)
            #expect(String(decoding: output.data, as: UTF8.self).contains("<path "))
        }
    }

    @Test func pictureMedia() throws {
        var file = try ArtworkOutputTests().sample()
        let tiny = try MapScene(file).png(size: CGSize(width: 100, height: 60))
        file.resources["media/paper.png"] = tiny
        file.map.backdrop = MapBackdrop(key: "media/paper.png")
        var other = Picture(
            owner: "a", key: "media/paper.png", frame: CGRect(x: 80, y: 95, width: 160, height: 48))
        other.rotation = 45
        file.map.pictures.append(other)
        for mode in MapBackdrop.SizeMode.allCases {
            file.map.backdrop?.mode = mode
            let stage = try Artwork(file)
            let bundle = try stage.svg(ArtworkSize(), embed: false)
            let text = String(decoding: bundle.data, as: UTF8.self)
            #expect(text.contains("Media/") && !text.contains("data:") && text.contains("rotate(45"))
            #expect(text.contains("clip-path") && (mode != .tile || text.contains("<pattern")))
            for (name, data) in bundle.images {
                #expect(name.hasSuffix(".png") && text.contains(name))
                #expect(MapImage.decode(data)?.width == 100)
            }
            var size = ArtworkSize()
            size.transparent = true
            let single = try stage.svg(size)
            let xml = String(decoding: single.data, as: UTF8.self)
            #expect(xml.contains("data:image/png;base64,") && !xml.contains("clip-path") && single.images.isEmpty)
        }
    }

    @Test func coordinatesAndColor() throws {
        let path = CGMutablePath()
        path.move(to: .zero)
        path.addQuadCurve(to: CGPoint(x: 1.25758, y: -3), control: CGPoint(x: -0.02, y: -15))
        path.addLine(to: CGPoint(x: 3, y: 5))
        path.closeSubpath()
        let source = try SVGPath.string(path)
        #expect(source.contains("Q") && source.contains("L") && source.contains("Z"))
        #expect(!source.contains("-0 ") && source.contains("-0.02") && !source.contains("e-"))
        #expect(SVGPath.color(.mapColor("#0abc05")) == "#0ABC05")
    }
}
