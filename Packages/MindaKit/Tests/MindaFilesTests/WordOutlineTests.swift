import AppKit
import MindaCore
import Testing
@testable import MindaFiles

struct WordOutlineTests {
    private let header =
        #"<w:document xmlns:w="urn:word" xmlns:r="urn:relationship" xmlns:a="urn:drawing"><w:body>"#
    private let footer = "</w:body></w:document>"
    private func make(_ content: String, with extras: [String: Data] = [:]) throws -> Data {
        var members = extras
        members["word/document.xml"] = Data((header + content + footer).utf8)
        return try MapArchive.pack(members)
    }

    @Test func stylesAndLinks() throws {
        let styles = Data(
            """
            <w:styles xmlns:w="urn:word">
            <w:style w:styleId="MapTitle"><w:name w:val="Title"/></w:style>
            <w:style w:styleId="First"><w:pPr><w:outlineLvl w:val="0"/></w:pPr></w:style>
            <w:style w:styleId="Blue"><w:basedOn w:val="First"/></w:style>
            </w:styles>
            """.utf8)
        let xml = Data(
            """
            <Relationships>
            <Relationship Id="r1" Target="https://example.org/plan" TargetMode="External"/>
            <Relationship Id="r2" Target="file:///other" TargetMode="External"/>
            <Relationship Id="r3" Target="media/p1.png"/>
            <Relationship Id="r4" Target="https://example.org/picture.png" TargetMode="External"/>
            </Relationships>
            """.utf8)
        let body = """
            <w:p><w:pPr><w:pStyle w:val="MapTitle"/></w:pPr><w:r><w:t>新し</w:t><w:t>い</w:t></w:r></w:p>
            <w:p><w:r><w:t>First </w:t><w:t>note</w:t><w:br/><w:t>second</w:t></w:r>
            <w:del><w:r><w:t>X</w:t></w:r></w:del>
            <w:r><w:rPr><w:vanish/></w:rPr><w:t>hidden</w:t></w:r></w:p>
            <w:p><w:pPr><w:pStyle w:val="Blue"/></w:pPr><w:r><w:t>Design</w:t></w:r></w:p>
            <w:p><w:hyperlink r:id="r1"><w:r><w:t>Review</w:t></w:r></w:hyperlink><w:r><w:tab/></w:r>
            <w:hyperlink r:id="r2"><w:r><w:t>table</w:t></w:r></w:hyperlink></w:p>
            <w:p><w:r><w:drawing><a:blip r:embed="r3"/></w:drawing></w:r></w:p>
            <w:p><w:r><w:drawing><a:blip r:link="r4"/></w:drawing></w:r></w:p>
            <w:p><w:pPr><w:outlineLvl w:val="3"/></w:pPr><w:r><w:t>Nested</w:t></w:r></w:p>
            <w:p><w:pPr><w:pStyle w:val="Heading1"/></w:pPr><w:r><w:t>Deliver</w:t></w:r></w:p>
            <w:p><w:pPr><w:numPr><w:ilvl w:val="0"/></w:numPr></w:pPr><w:r><w:t>Close</w:t></w:r></w:p>
            """
        let picture = ArchiveOutlineTests().image
        let data = try make(
            body,
            with: ["word/styles.xml": styles, "word/_rels/document.xml.rels": xml, "word/media/p1.png": picture])
        let result = try OutlineReader.read(data, pathExtension: "docx")
        let items = result.file.map.ideas
        #expect(result.format == .word && result.notices.contains(.unsafeLink))
        #expect(items.map(\.title) == ["新しい", "Design", "Nested", "Deliver", "Close"])
        try #require(items.count == 5)
        #expect(items[0].content.note?.text == "First note\nsecond")
        #expect(items[1].content.note?.text == "Review\ttable")
        #expect(items[1].content.links.map(\.address) == ["https://example.org/plan"])
        #expect(items[2].parent == items[1].id && items[3].parent == items[0].id && items[4].parent == items[3].id)
        #expect(result.file.map.pictures.first?.owner == items[1].id)
        #expect(Array(result.file.resources.values) == [picture])
    }
    @Test func unstyled() throws {
        let bytes = try make(
            """
            <w:p/><w:p><w:r><w:t>Title</w:t></w:r></w:p>
            <w:p><w:r><w:t>Story</w:t></w:r></w:p>
            <w:tbl><w:tr><w:tc><w:p><w:r><w:t>East</w:t></w:r></w:p></w:tc>
            <w:tc><w:p><w:r><w:t>West</w:t></w:r></w:p></w:tc></w:tr></w:tbl>
            """)
        let file = try OutlineReader.read(bytes, pathExtension: "DOCX").file
        #expect(file.map.title == "Title")
        #expect(file.map.ideas.first?.content.note?.text == "Story\nEast\tWest")
        #expect(throws: (any Error).self) { try OutlineReader.read(make("<w:p/>"), pathExtension: "docx") }
        #expect(throws: (any Error).self) {
            try OutlineReader.read(make("<w:p/>", with: ["word/vbaProject.bin": Data([1])]), pathExtension: "docx")
        }
        #expect(throws: (any Error).self) { try OutlineReader.read(Data([1, 2]), pathExtension: "doc") }
    }
    @Test func legacyWordText() throws {
        let source = NSAttributedString(string: "Observation\nA sample text with 雨")
        let data = try source.data(
            from: NSRange(location: 0, length: source.length),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.docFormat])
        let result = try OutlineReader.read(data, pathExtension: "doc")
        #expect(result.file.map.title == "Observation")
        #expect(result.file.map.ideas.first?.content.note?.text == "A sample text with 雨")
        #expect(result.notices.contains(.labels))
    }
}
