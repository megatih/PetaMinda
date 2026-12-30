import CoreGraphics
import Foundation
import ImageIO
import MindaCore
import MindaGeometry
import Testing
@testable import MindaRender

struct ArtworkOutputTests {
    func sample() throws -> MapFile {
        var map = MindMap(title: "Blue < Green & 木", id: "c")
        var a = Idea(id: "a", parent: "c", title: "Outside", position: CGPoint(x: 1250, y: -20))
        a.icons = ["checkmark"]
        let b = Idea(id: "b", parent: "c", title: "Rain", position: CGPoint(x: -210, y: -330))
        map.ideas += [a, b]
        _ = try map.add(to: "b", title: "Snow")
        map.theme.shadows = true
        _ = try map.storeDeck(SlideDeck(name: "Weather", slides: [MapSlide(nil), MapSlide("b")]))
        return MapFile(map: map)
    }
    @Test func sizesAndTransparency() throws {
        let file = try sample()
        let art = try Artwork(file)
        var options = ArtworkSize()
        options.pixels = 605
        options.transparent = true
        let size = try art.dimensions(options)
        #expect(size.width == 605 && size.height < 605)
        let picture = try art.image(options)
        #expect(picture.width == 605 && picture.height == Int(size.height))
        let data = try #require(picture.dataProvider?.data)
        #expect(CFDataGetBytePtr(data)[3] == 0)
        options.axis = .height
        options.pixels = 150
        options.transparent = false
        let other = try art.image(options)
        #expect(other.height == 150 && other.width > other.height)
        let paper = try #require(other.dataProvider?.data)
        #expect(CFDataGetBytePtr(paper)[3] == 255)
        let jpeg = try art.jpeg(options)
        #expect(jpeg.starts(with: [255, 216]) && MapImage.decode(jpeg)?.height == 150)
        options.axis = .natural
        #expect(try art.dimensions(options).width == ceil(art.area.width))
        let single = try Artwork(file, root: "b")
        #expect(single.area.width < art.area.width && single.title == "Rain")
        #expect(throws: MapError.missingIdea) { try Artwork(file, root: "x") }
        options.axis = .height
        options.pixels = 16384
        #expect(throws: MapError.limitExceeded) { try art.image(options) }
        options.pixels = -1
        #expect(throws: MapError.limitExceeded) { try art.pdf(options) }
        options.pixels = 250
        options.quality = .nan
        #expect(throws: MapError.limitExceeded) { try art.jpeg(options) }
    }

    @Test func workspaces() throws {
        var file = try sample()
        let start = ScheduleTime(seconds: 1_800_000_000)
        file.map.ideas[1].task = PlanItem(start: start, finish: try start.adding(7200))
        let deck = try #require(file.map.presentations.decks.first)
        var options = ArtworkSize()
        options.pixels = 400
        options.axis = .width
        let sources: [ArtworkSource] =
            [.map, .time, .project, .table, .space(nil), .slide(deck.id, 1)]
            + DiagramKind.allCases.map(ArtworkSource.diagram)
        for source in sources {
            let drawing = try Artwork(file, source: source)
            let image = try drawing.image(options)
            #expect(image.width == 400 && image.height > 1)
            let pdf = try drawing.pdf(options)
            let reader = try #require(CGDataProvider(data: pdf as CFData))
            let doc = try #require(CGPDFDocument(reader))
            let page = try #require(doc.page(at: 1))
            #expect(page.getBoxRect(.mediaBox).size == CGSize(width: 400, height: image.height))
        }
        #expect(throws: (any Error).self) { try Artwork(file, source: .slide(UUID(), 1)) }
        #expect(throws: (any Error).self) { try Artwork(file, source: .slide(deck.id, 3)) }
        #expect(throws: (any Error).self) { try Artwork(file, source: .slide(deck.id, 1), root: "c") }
    }

    @Test func interruption() async throws {
        let file = try sample()
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try Artwork(file).pdf(ArtworkSize())
        }
        await #expect(throws: CancellationError.self) { _ = try await task.value }
    }
}
