import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import Testing
@testable import MindaRender

struct SpaceDrawingTests {
    func sample(_ count: Int = 12) throws -> MapFile {
        var map = MindMap(title: "世界旅行", id: "r")
        map.ideas[0].spatial.object = .globe
        for i in 0..<count {
            let angle = Double(i) / Double(count) * 2 * Double.pi
            var idea = Idea(
                id: "k\(i)", parent: "r", title: "次の訪問地 \(i+1)",
                position: CGPoint(x: cos(angle) * 430, y: sin(angle) * 341))
            idea.style.ink = map.theme.palette[i % map.theme.palette.count]
            if i == 1 { idea.icons = [MapMarker.plane.rawValue] }
            if i % 5 == 0 { idea.spatial.object = .mountain }
            map.ideas.append(idea)
        }
        var file = MapFile(map: map)
        let icon = try #require(MapMarker.star.image(side: 120))
        try file.insertPicture(
            MapImage.encode(icon), size: CGSize(width: 120, height: 120), placement: .attached("r"))
        return file
    }
    let size = CGSize(width: 800, height: 520)
    @Test func platesRespectContrast() throws {
        let space = try SpaceScene(sample(2), gpu: false)
        let lens = try Perspective(orbit: Orbit(), size: size)
        let frame = space.project(lens)
        #expect(!frame.labels.isEmpty)
        func render(_ high: Bool, _ translucent: Bool) throws -> Data {
            let ctx = try #require(
                CGContext(
                    data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                    bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            ctx.setFillColor(CGColor(gray: 0, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            frame.drawLabels(in: ctx, highContrast: high, translucent: translucent)
            return try MapImage.encode(#require(ctx.makeImage()))
        }
        #expect(try render(true, true) == render(true, false))
        #expect(try render(false, true) != render(false, false))
    }

    @Test func dimensionAndCamera() throws {
        let file = try sample()
        var deck = SlideDeck(
            name: "Trip", slides: [MapSlide(nil), MapSlide("k0"), MapSlide(group: ["k0", "k2"])])
        let flat = try SlideScene(file, deck: deck)
        #expect(flat.spatial == nil)
        deck.settings.mode = .spatial
        deck.slides[2].style.mode = .flat
        deck.settings.sky = .glacier
        let show = try SlideScene(file, deck: deck)
        #expect(show.spatial != nil)
        #expect(try show.png(index: 2, size: size) == flat.png(index: 2, size: size))
        let surface = try show.png(index: 0, size: size)
        #expect(try flat.png(index: 0, size: size) != surface)
        let wide = try show.orbit(at: 0, size: size)
        let detail = try show.orbit(at: 1, size: size)
        #expect(wide.distance > detail.distance)
        deck.slides[1].style.camera.zoom = 2
        deck.slides[1].style.camera.rotation = 60
        deck.slides[1].style.camera.offset = CGSize(width: 0.1, height: 0.18)
        let framed = try SlideScene(file, deck: deck).orbit(at: 1, size: size)
        #expect(framed.target != detail.target && framed.distance < detail.distance)
        #expect(framed.yaw == detail.yaw + 60)
        #expect(throws: PresentationError.invalidSlide) { try show.orbit(at: -1, size: size) }
        #expect(throws: PresentationError.invalidSlide) {
            try show.image(frame: PresentationFrame(index: 0, previous: 3, progress: 0.4), size: size)
        }
        let pdf = try show.pdf(size: size)
        let source = try #require(CGDataProvider(data: pdf as CFData))
        #expect(CGPDFDocument(source)?.numberOfPages == 3)
    }

    @Test func spatialTransitions() throws {
        var file = try sample(5)
        var deck = SlideDeck(name: "Seasons", slides: [MapSlide(nil), MapSlide("k0"), MapSlide("k1")])
        deck.settings.mode = .spatial
        deck.slides[2].style.mode = .flat
        let pixels = CGSize(width: 400, height: 225)
        let noLogo = try SlideScene(file, deck: deck).png(index: 0, size: pixels)
        let key = try file.map.storeDeck(deck)
        let icon = try MapImage.encode(#require(MapMarker.star.image(side: 96)))
        try file.setDeckMedia(.logo, data: icon, for: key)
        deck = try #require(file.map.deck())
        let logo = try SlideScene(file, deck: deck).png(index: 0, size: pixels)
        #expect(logo != noLogo)
        try file.setDeckMedia(.background, data: icon, for: key)
        deck = try #require(file.map.deck())
        #expect(try SlideScene(file, deck: deck).png(index: 0, size: pixels) != logo)
        for transition in SlideTransition.allCases {
            deck.settings.transition = transition
            for visibility in [SlideVisibility.all, .current] {
                deck.settings.visibility = visibility
                let stage = try SlideScene(file, deck: deck)
                for n in [1, 2, 0] {
                    let frame = PresentationFrame(index: n, previous: (n + 2) % 3, progress: 0.48)
                    let expected = try stage.png(index: n, size: pixels)
                    let actual = try MapImage.encode(stage.image(frame: frame, size: pixels))
                    #expect((transition == .cut) == (expected == actual))
                    #expect(
                        try MapImage.encode(stage.image(frame: frame, size: pixels, reducedMotion: true))
                            == expected)
                }
            }
        }
    }

    @Test func visibleLayoutAndFallback() throws {
        let file = try sample()
        let stage = try SpaceScene(file, gpu: false)
        #expect(stage.surface == nil)
        let lens = try stage.layout.fitted(size: size)
        let screen = stage.project(lens, selected: ["k4"])
        #expect(screen.labels.contains { $0.key == "k4" } && screen.labels.contains { $0.key == "r" })
        #expect(screen.labels.count >= 8)
        for (n, label) in screen.labels.enumerated() {
            #expect(screen.hit(label.frame.center) == label.key)
            #expect(CGRect(origin: .zero, size: size).contains(label.frame))
            for other in screen.labels.dropFirst(n + 1) { #expect(!label.frame.intersects(other.frame)) }
        }
        #expect(screen.visibility.count == 13 && screen.visibility[5] == 2)
        let a = try MapImage.encode(stage.image(lens: lens, selected: ["k4"]))
        let b = try MapImage.encode(stage.image(lens: lens, sky: .aurora))
        #expect(a != b)
        let partial = stage.project(lens, selected: ["k4"], including: ["k1"])
        #expect(partial.labels.map(\.key) == ["k1"])
        #expect(partial.visibility.reduce(0, +) == 1)
        #expect(try MapImage.encode(stage.image(lens: lens, including: ["k1"])) != a)
    }
    @Test func labelsAvoidObjects() throws {
        var map = MindMap(title: "Sky", id: "r")
        try map.setObject(.globe, on: ["r"])
        let orbit = Orbit()
        let lens = try Perspective(orbit: orbit, size: size)
        let globe = try #require(SpaceLayout(map).node("r"))
        let target = try #require(lens.project(globe.objectCenter))
        let center = try #require(lens.floor(target.point.offset(by: CGSize(width: 0, height: 44)), height: -34))
        let child = Idea(
            id: "k", parent: "r", title: "Satellite", position: CGPoint(x: CGFloat(center.x), y: CGFloat(center.z))
        )
        map.ideas.append(child)
        let scene = try SpaceScene(MapFile(map: map), gpu: false)
        let frame = scene.project(lens)
        #expect(!frame.labels.contains { $0.frame.contains(target.point) })
        #expect(frame.labels.count == 2)
        #expect(frame.hit(target.point) == "r")
    }

    @Test func distantLabelsStayUseful() throws {
        var file = try sample(600)
        for i in 2..<file.map.ideas.count {
            file.map.ideas[i].parent = "k0"
            file.map.ideas[i].spatial.object = nil
            let k = CGFloat(i)
            file.map.ideas[i].position = CGPoint(x: sin(k * 2.4) * sqrt(k) * 204, y: cos(k * 2.4) * sqrt(k) * 204)
        }
        let scene = try SpaceScene(file, gpu: false)
        let view = scene.project(try scene.layout.fitted(size: size))
        #expect(view.labels.count > 8)
        #expect(view.labels.count <= 64)
        #expect(view.labels.contains { $0.key == "r" })
    }

    @Test func denseCameraAndSelection() throws {
        var file = try sample(150)
        let first = try SpaceScene(file)
        let projection = try first.layout.fitted(size: size)
        let view = first.project(projection, selected: ["k104"])
        #expect(view.labels.contains { $0.key == "k104" })
        #expect(view.labels.count < 140)
        file.map.space.labels = .selection
        let second = try SpaceScene(file)
        let visible = second.project(projection, selected: ["k30"])
        #expect(visible.labels.map(\.key) == ["k30"])
        #expect(try second.image(lens: projection).width == 800)
        file.map.space.labels = .off
        file.map.space.showImages = false
        let hidden = try SpaceScene(file, gpu: false)
        let result = hidden.project(projection)
        #expect(result.labels.isEmpty)
        let node = try #require(hidden.layout.node("r"))
        let point = try #require(projection.project(node.center))
        #expect(result.hit(point.point) == "r")
    }
}
