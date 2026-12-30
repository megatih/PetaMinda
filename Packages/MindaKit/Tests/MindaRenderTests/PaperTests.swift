import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import MindaRender
import Testing

struct PaperTests {
    func inspect(_ data: Data, count: Int, size: CGSize) throws {
        let provider = try #require(CGDataProvider(data: data as CFData))
        let doc = try #require(CGPDFDocument(provider))
        #expect(doc.numberOfPages == count)
        for i in 1...count {
            let page = try #require(doc.page(at: i))
            #expect(page.getBoxRect(.mediaBox).size == size)
        }
    }

    @Test func poster() throws {
        let (file, _) = try SlideDrawingTests().sample()
        var options = PaperSettings()
        options.header = "Details • 海辺"
        options.footer = String(repeating: "Review notes ", count: 30)
        options.scale = .grid
        options.columns = 3
        let art = try Artwork(file)
        let book = try PaperBook(art, settings: options)
        #expect(book.count == 6)
        try inspect(book.pdf(), count: 6, size: book.layout.size)
        try inspect(book.pdf(pages: IndexSet([1, 4])), count: 2, size: book.layout.size)
        #expect(throws: PaperError.page) { try book.pdf(pages: []) }
        #expect(throws: PaperError.page) { try book.pdf(pages: IndexSet(integer: 6)) }
    }

    @Test func handouts() throws {
        let (file, deck) = try SlideDrawingTests().sample()
        var options = PaperSettings()
        options.header = "Harbor review"
        options.scale = .actual
        for n in [1, 2, 4, 6] {
            let book = try PaperBook(file: file, deck: deck, perPage: n, settings: options)
            #expect(book.layout.settings.scale == .fit)
            try inspect(book.pdf(), count: (deck.slides.count + n - 1) / n, size: book.layout.size)
        }
        #expect(throws: PaperError.pages) { try PaperBook(file: file, deck: deck, perPage: 0, settings: options) }
    }
}
