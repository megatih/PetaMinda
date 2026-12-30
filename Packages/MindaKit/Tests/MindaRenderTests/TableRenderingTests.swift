import Foundation
import CoreGraphics
import MindaCore
import Testing
@testable import MindaRender

struct TableRenderingTests {
    @Test func drawnValuesAndAppearance() throws {
        var grid = GridSheet(rows: 4, columns: 3)
        grid[0, 0] = "Garden"
        grid[0, 1] = "Plants"
        grid[1, 0] = "Seedlings"
        grid[1, 1] = "20"
        grid[1, 2] = "=B2*2"
        let first = try TableRenderer(grid)
        let png = try first.png()
        #expect(MapImage.decode(png) != nil)
        grid[1, 2] = "40"
        #expect(try TableRenderer(grid).png() == png)
        var style = CellAppearance()
        style.bold = true
        style.italic = true
        style.text = "#880000"
        style.fill = "#F9E6AA"
        style.alignment = "right"
        style.underline = true
        grid.styles["A2"] = style
        #expect(try TableRenderer(grid).png() != png)
        grid.header = false
        grid.banded = false
        grid[0, 0] = "試験"
        #expect(try TableRenderer(grid).png() != png)
        let long = try TableRenderer(GridSheet(rows: 256, columns: 64))
        #expect(long.scale * max(long.size.width, long.size.height) <= 4096)
    }
}
