import CoreGraphics
import Foundation
import Testing
@testable import MindaGeometry

struct PaperLayoutTests {
    let area = CGRect(x: -321.7, y: 6.065, width: 1663.4, height: 1028.15)
    @Test func grid() throws {
        var options = PaperSettings()
        let single = try PaperLayout(area, settings: options)
        #expect(single.count == 1 && single.size.width > single.size.height)
        options.format = .letter
        options.direction = .portrait
        options.scale = .grid
        options.columns = 3
        options.rows = 2
        options.header = "Harbor"
        options.footer = "Study"
        let layout = try PaperLayout(area, settings: options)
        #expect(layout.count == 6 && layout.size == CGSize(width: 612, height: 792))
        #expect(layout.content.minY > options.margins.top)
        #expect(layout.content.maxY < layout.size.height - options.margins.bottom)
        let a = try layout.camera(0)
        let b = try layout.camera(1)
        let c = try layout.camera(3)
        let p = CGPoint(x: layout.content.width, y: 14.25)
        #expect(abs(a.world(p).x - b.world(CGPoint(x: 0, y: p.y)).x) < 0.000001)
        #expect(
            abs(a.world(CGPoint(x: 7, y: layout.content.height)).y - c.world(CGPoint(x: 7, y: 0)).y) < 0.000001)
        let top = a.view(area.origin)
        let end = try layout.camera(5).view(CGPoint(x: area.maxX, y: area.maxY))
        #expect(top.x >= -0.00001 && top.y >= -0.00001)
        #expect(end.x <= layout.content.width + 0.00001 && end.y <= layout.content.height + 0.00001)
        #expect(throws: PaperError.page) { try layout.camera(6) }
    }

    @Test func scaling() throws {
        var settings = PaperSettings()
        settings.format = .custom
        settings.custom = CGSize(width: 400, height: 600)
        settings.margins = PageMargins(0)
        settings.numbered = false
        settings.scale = .actual
        settings.direction = .landscape
        let full = try PaperLayout(area, settings: settings)
        #expect(full.rows == 3 && full.columns == 3 && full.scale == 1)
        settings.scale = .half
        let small = try PaperLayout(area, settings: settings)
        #expect(small.rows == 2 && small.columns == 2 && small.scale == 0.5)
        settings.margins.leading = 620
        #expect(throws: PaperError.margins) { try PaperLayout(area, settings: settings) }
        settings.margins = PageMargins(-1)
        #expect(throws: PaperError.margins) { try PaperLayout(area, settings: settings) }
        settings.margins = PageMargins(5)
        #expect(throws: PaperError.pages) {
            try PaperLayout(CGRect(x: 0, y: 0, width: 9e7, height: 400), settings: settings)
        }
        #expect(throws: PaperError.dimensions) { try PaperLayout(.zero, settings: settings) }
        settings.custom = .zero
        #expect(throws: PaperError.dimensions) { try PaperLayout(area, settings: settings) }
        settings.format = .a4; settings.scale = .grid; settings.rows = 0
        #expect(throws: PaperError.pages) { try PaperLayout(area, settings: settings) }
    }

    @Test func pageRanges() throws {
        #expect(try PrintPages.select("", total: 9) == IndexSet(integersIn: 0..<9))
        #expect(try PrintPages.select("1,4-6, 5 , 7–8", total: 9) == IndexSet([0, 3, 4, 5, 6, 7]))
        for text in [
            "9,2-1", "0", "10", "x", "2-3-4", "3,", "--1", "7-", "1,\\", "-1", "999999999999999999999999999",
        ] {
            #expect(throws: PaperError.page) { try PrintPages.select(text, total: 9) }
        }
    }
}
