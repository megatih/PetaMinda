import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import MindaRender
import Testing

struct SlideDrawingTests {
    func sample() throws -> (MapFile, SlideDeck) {
        var map = MindMap(title: "Assembly", id: "root")
        map.ideas += [
            Idea(id: "river", parent: "root", title: "River", position: CGPoint(x: 320, y: -140)),
            Idea(id: "estuary", parent: "river", title: "Estuary", position: CGPoint(x: 552, y: -70)),
            Idea(id: "hill", parent: "root", title: "Hill", position: CGPoint(x: -330, y: 125)),
            Idea(id: "secret", parent: "root", title: "Budget", position: CGPoint(x: -330, y: -160)),
        ]
        map.ideas[1].collapsed = true
        map.ideas[4].isHidden = true
        map.ideas[2].content.note = MapNote("Pause for questions")
        try map.connect("estuary", to: "hill")
        var file = MapFile(map: map)
        let image = try #require(MapMarker.star.image(side: 96))
        let bytes = try MapImage.encode(image)
        try file.insertPicture(bytes, size: CGSize(width: 96, height: 96), placement: .attached("hill"))
        let deck = SlideDeck(
            name: "Share",
            slides: [MapSlide(nil), MapSlide("river"), MapSlide("estuary"), MapSlide(group: ["river", "hill"])])
        return (file, deck)
    }
    let size = CGSize(width: 480, height: 270)
    @Test func visibilityAndMediaPrivacy() throws {
        var (file, deck) = try sample()
        deck.settings.visibility = .current
        let show = try SlideScene(file, deck: deck)
        #expect(show.content(at: 0) == ["root", "river", "estuary", "hill"])
        #expect(show.content(at: 2) == ["estuary"])
        #expect(show.notes(at: 2) == "Pause for questions")
        #expect(show.title(at: 3) == "River · Hill")
        let a = try show.png(index: 2, size: size)
        file.map.ideas[3].title = "Secret name"
        file.map.ideas[2].content.note = MapNote("Never draw speaker notes")
        deck.slides[2].style.notes = "Confidential"
        let b = try SlideScene(file, deck: deck).png(index: 2, size: size)
        #expect(a == b)
        deck.settings.visibility = .cumulative
        let sequence = try SlideScene(file, deck: deck)
        #expect(sequence.content(at: 2) == ["river", "estuary"])
        #expect(sequence.notes(at: 2).contains("Confidential"))
        deck.settings.visibility = .included
        #expect(try SlideScene(file, deck: deck).content(at: 2) == ["river", "estuary", "hill"])
        deck.settings.visibility = .all
        let complete = try SlideScene(file, deck: deck)
        #expect(complete.content(at: 2) == complete.content(at: 0))
        #expect(try complete.png(index: 2, size: size) != a)
        #expect(throws: PresentationError.invalidSlide) { try show.png(index: 4, size: size) }
        #expect(throws: MapError.limitExceeded) { try show.png(index: 1, size: .zero) }
    }
    @Test func suppressPartialNeighborLabels() throws {
        var map = MindMap(title: "Start", id: "r")
        map.ideas.append(Idea(id: "s", parent: nil, title: "A nearby topic", position: CGPoint(x: 0, y: 115)))
        let deck = SlideDeck(name: "Walk", slides: [MapSlide(nil), MapSlide("r")])
        let show = try SlideScene(MapFile(map: map), deck: deck)
        let camera = try show.viewpoint(at: 1, size: size)
        let label = try #require(show.drawing.labelBounds["s"]).applying(camera.transform)
        var framed = camera
        framed.anchor.y += size.height - label.midY
        let omitted = show.partiallyVisibleLabels(at: 1, camera: framed, size: size)
        #expect(omitted == ["s"])
        framed.anchor.y -= size.height / 2
        #expect(show.partiallyVisibleLabels(at: 1, camera: framed, size: size).isEmpty)
        #expect(show.partiallyVisibleLabels(at: 0, camera: framed, size: size).isEmpty)
    }

    @Test func transitionFramesAndBranding() throws {
        var (file, deck) = try sample()
        let icon = try MapImage.encode(#require(MapMarker.star.image(side: 72)))
        let key = try file.map.storeDeck(deck)
        try file.setDeckMedia(.logo, data: icon, for: key)
        try file.setDeckMedia(.background, data: icon, for: key)
        deck = try #require(file.map.deck())
        deck.settings.visibility = .current
        let still = try SlideScene(file, deck: deck)
        let first = try still.png(index: 1, size: size)
        let last = try still.png(index: 2, size: size)
        #expect(first != last)
        var corners = Set<Data>()
        for corner in LogoCorner.allCases {
            deck.settings.corner = corner
            corners.insert(try SlideScene(file, deck: deck).png(index: 0, size: size))
        }
        #expect(corners.count == 4)
        deck.settings.corner = .bottomRight
        for effect in SlideTransition.allCases {
            deck.settings.transition = effect
            let scene = try SlideScene(file, deck: deck)
            let frame = PresentationFrame(index: 2, previous: 1, progress: 0.45)
            let during = try MapImage.encode(scene.image(frame: frame, size: size))
            if effect == .cut { #expect(during == last) } else { #expect(during != first && during != last) }
            #expect(try MapImage.encode(scene.image(frame: frame, size: size, reducedMotion: true)) == last)
        }
        let pdf = try still.pdf(size: size)
        let provider = try #require(CGDataProvider(data: pdf as CFData))
        let document = try #require(CGPDFDocument(provider))
        #expect(document.numberOfPages == 4)
        #expect(document.page(at: 4)?.getBoxRect(.mediaBox).size == size)
    }
}
