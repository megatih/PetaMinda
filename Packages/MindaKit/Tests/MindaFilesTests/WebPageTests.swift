import Foundation
import MindaCore
import Testing
@testable import MindaFiles

struct WebPageTests {
    @Test func localOnly() throws {
        var file = try OfficeDocumentTests().example()
        try file.map.modify("build") {
            $0.content.links.append(
                MapLink(name: "Harbor <script>", kind: .web, address: "https://example.org/reading?q=x&n=y"))
            $0.content.links.append(MapLink(name: "Write", kind: .email, address: "me@example.org"))
            $0.content.note = MapNote("Hello\n</style><a href=\"file:///private/foo\">")
            $0.title = "Note </title><script>test()</script> & 📎"
        }
        var settings = WebOptions()
        let result = try WebPage.write(file, options: settings)
        #expect(result.notices.contains(.localLinks))
        let html = String(decoding: result.data, as: UTF8.self)
        #expect(html.contains("Content-Security-Policy") && html.contains("default-src 'none'"))
        #expect(!html.contains("<script") && !html.contains("href=\"file:"))
        #expect(!html.contains("href=\"http") && !html.contains("href=\"mailto:"))
        #expect(html.contains("Note &lt;/title&gt;") && html.contains("data:image/png;base64,"))
        #expect(html.contains("href=\"#idea-2\"") && html.contains("id=\"idea-2\""))
        #expect(html.contains("<details") && html.contains("Hello"))
        #expect(!html.contains("id=\"build\"") && !html.contains("file://Local"))
        settings.externalLinks = true
        settings.includeNotes = false
        settings.pictures = false
        settings.overview = false
        settings.depth = 0
        let minimal = String(decoding: try WebPage.write(file, options: settings).data, as: UTF8.self)
        #expect(minimal.contains("href=\"https://example.org/reading?q=x&amp;n=y\""))
        #expect(minimal.contains("href=\"mailto:me@example.org\""))
        #expect(!minimal.contains("Hello") && !minimal.contains("<nav") && !minimal.contains("<img"))
    }

    @Test func deepAndInvalid() throws {
        var map = MindMap(title: "Overview", id: "a")
        var parent = "a"
        for i in 0..<350 {
            let key = "a\(i)"
            map.ideas.append(Idea(id: key, parent: parent, title: "Index \(i)"))
            parent = key
        }
        var settings = WebOptions()
        settings.overview = false
        settings.depth = 5
        let file = MapFile(map: map)
        let page = try WebPage.write(file, options: settings)
        #expect(page.notices.contains(.levels))
        let html = String(decoding: page.data, as: UTF8.self)
        #expect(
            html.contains("Index 349")
                && html.components(separatedBy: "<details").count
                    == html.components(separatedBy: "</details>").count
        )
        settings.accent = "</style>"
        #expect(throws: MapError.invalidFile) { try WebPage.write(file, options: settings) }
        settings.accent = "#002211"
        settings.headingFont = "x';}body{background:url(https://example.com)}/*"
        #expect(throws: MapError.invalidFile) { try WebPage.write(file, options: settings) }
        settings.headingFont = "Avenir Next"
        settings.depth = 25
        #expect(throws: MapError.limitExceeded) { try WebPage.write(file, options: settings) }
    }
}
