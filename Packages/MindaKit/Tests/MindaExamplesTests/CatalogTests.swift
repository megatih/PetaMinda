import CoreGraphics
import Foundation
import MindaCore
import MindaFiles
import MindaGeometry
import MindaRender
import Testing
@testable import MindaExamples

struct CatalogTests {
    @Test func census() throws {
        let catalog = try ExampleCatalog.bundled()
        #expect(ExampleField.allCases.count == 12)
        #expect(catalog.topics.count == 60)
        #expect(Set(catalog.topics.map(\.title)).count == 60)
        #expect(Set(catalog.topics.map(\.id)).count == 60)
        #expect(Set(catalog.topics.map(\.purpose)).count == 60)
        for field in ExampleField.allCases {
            let items = catalog.results(in: field)
            #expect(items.count == 5)
            #expect(items.filter(\.featured).count == 1)
            #expect(items.allSatisfy { $0.field == field })
        }
        let sizes = catalog.topics.map(\.branchCount).sorted()
        #expect(sizes.allSatisfy { (18...83).contains($0) })
        let median = (sizes[29] + sizes[30]) / 2
        #expect((40...48).contains(median))
        #expect(sizes.first! <= 24 && sizes.last! >= 72)
        #expect(catalog.results(query: "   ").count == 60)
        #expect(catalog.results(query: "LUNAR   flyby").map(\.id) == ["lunar"])
        #expect(catalog.results(in: .science, query: "around the moon").first?.title == "Around the Moon")
        #expect(catalog.results(in: .society, query: "lunar").isEmpty)
        #expect(catalog.results(query: "XQZ355X").isEmpty)
    }

    @Test func workedCorrections() throws {
        let catalog = try ExampleCatalog.bundled()
        let bulletin = try #require(catalog.topics.first { $0.id == "report" })
        let combined = try #require(bulletin.sections.flatMap(\.items).first { $0.label == "Combined" })
        #expect(combined.children?.map(\.label) == ["1,000 before", "937 now"])
        for topic in catalog.topics {
            let map = try topic.makeMap().map
            for idea in map.ideas {
                #expect(idea.title.count >= 2, "\(topic.id) contains a title fragment")
            }
        }
    }

    @Test func damagedResource() throws {
        let catalog = try ExampleCatalog.bundled()
        let field = ExampleField.learning
        let good = try ExampleCatalog.source(field)
        var rows = try #require(JSONSerialization.jsonObject(with: good) as? [[String: Any]])
        let empty = Data("[]".utf8)
        for data in [Data("bad".utf8), empty, Data(count: 3 * 1024 * 1024)] {
            #expect(throws: (any Error).self) { try ExampleCatalog.decode(data, for: field) }
        }
        func verify(_ key: String, _ bad: Any) throws {
            var copy = rows
            copy[1][key] = bad
            let data = try JSONSerialization.data(withJSONObject: copy)
            #expect(throws: (any Error).self) { try ExampleCatalog.decode(data, for: field) }
        }
        try verify("id", "../moved")
        try verify("id", catalog.topics[0].id)
        try verify("title", "")
        try verify("alt", "")
        try verify("sections", [])
        try verify("art", "../mask.png")
        rows.removeLast()
        let truncated = try JSONSerialization.data(withJSONObject: rows)
        #expect(throws: (any Error).self) { try ExampleCatalog.decode(truncated, for: field) }
        let entry = try #require(catalog.topics.first { $0.featured })
        #expect(throws: (any Error).self) { try entry.makeMap(artwork: { _ in Data([0, 1, 2]) }) }
    }

    @Test func workingFigures() throws {
        let topics = try ExampleCatalog.decode(ExampleCatalog.source(.money), for: .money)
        let answers = ["coffee": "50", "gold": "240", "rent": "850", "remit": "396", "basket": "13"]
        for sample in topics {
            let file = try sample.makeMap()
            let table = try #require(file.map.pictures.first { $0.sourceType == .table })
            let book = try file.table(for: table)
            var sheet = try #require(book.sheets.first)
            let answer = try #require(answers[sample.id])
            #expect(sheet.values().last?.last == answer, "\(sample.id) calculation")
            #expect(sheet[sheet.rows - 1, sheet.columns - 1].hasPrefix("="))
            let original = sheet.values().last?.last
            sheet[1, 1] = "9"
            #expect(sheet.values().last?.last != original)
            #expect(table.alternateText?.contains(answer) == true)
            #expect(try NativePackage.decode(NativePackage.encode(file)).table(for: table) == book)
        }
        let bytes = try ExampleCatalog.source(.money)
        var rows = try #require(JSONSerialization.jsonObject(with: bytes) as? [[String: Any]])
        var sections = try #require(rows[0]["sections"] as? [[String: Any]])
        for broken in [[["Cost", "Amount"], ["Sum"]], [["Price", "Value"], ["Error", "=1/0"]]] {
            sections[0]["sheet"] = broken
            rows[0]["sections"] = sections
            let data = try JSONSerialization.data(withJSONObject: rows)
            #expect(throws: (any Error).self) { try ExampleCatalog.decode(data, for: .money) }
        }
    }

    @Test func artAndCopies() throws {
        let catalog = try ExampleCatalog.bundled()
        var seen = Set<Data>()
        var seenPlans = 0
        var presentations = 0
        for topic in catalog.topics {
            try autoreleasepool {
                let file = try topic.makeMap()
                try file.validate()
                let map = file.map
                let tree = try map.index()
                let root = try #require(tree.roots.first)
                #expect(tree.roots.count == 1 && tree.visible.count == topic.branchCount + 1)
                #expect(map.ideas.count == topic.branchCount + 1)
                #expect(map.idea(root)?.title.replacingOccurrences(of: "\n", with: " ") == topic.title)
                #expect(map.idea(root)?.content.note?.text.contains(topic.purpose) == true)
                #expect(map.idea(root)?.content.note?.text.hasSuffix(topic.credit) == true)
                #expect(
                    topic.credit.contains("https://github.com/megatih/PetaMinda")
                        && topic.credit.contains("https://creativecommons.org/licenses/by-sa/4.0/"))
                #expect(map.metadata["license"] == "CC BY-SA 4.0")
                #expect(map.metadata["credit"]?.contains("PetaMinda") == true)
                #expect(file.contentCredits == [topic.credit])
                #expect(topic.credit.hasPrefix(topic.title + " by PetaMinda contributors\n"))
                #expect(map.ideas.allSatisfy { !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
                #expect((tree.children[root] ?? []).allSatisfy { map.idea($0)?.content.note != nil })
                #expect(
                    map.pictures.allSatisfy { picture in
                        picture.alternateText?.isEmpty == false && picture.owner != nil
                    })
                let main = try #require(map.pictures.first { $0.owner == root })
                let art = try #require(file.resources[main.key])
                #expect(seen.insert(art).inserted, "\(topic.id) duplicates another illustration")
                #expect(main.alternateText == topic.alt)
                let decoded = try #require(MapImage.decode(art))
                #expect(decoded.width >= 512 && decoded.height >= 512)
                if topic.field == .projects {
                    #expect(map.ideas.filter { $0.task != nil }.count >= 4)
                    let network = try ScheduleNetwork(map)
                    let jobs = map.ideas.compactMap(\.task)
                    #expect(network.conflicts.isEmpty && !network.successors.isEmpty)
                    #expect(network.order.count == topic.taskCount && jobs.count == topic.taskCount)
                    #expect(jobs.allSatisfy { !$0.assignee.isEmpty && !$0.notes.isEmpty })
                    #expect(jobs.contains { $0.kind == .milestone })
                    seenPlans += 1
                }
                if let deck = map.presentations.decks.first {
                    #expect(deck.slides.count == topic.slideCount)
                    #expect(deck.slides.allSatisfy { !$0.style.notes.isEmpty })
                    presentations += 1
                }
                let other = try topic.makeMap()
                #expect(map.id != other.map.id)
                #expect(Set(map.ideas.map(\.id)).isDisjoint(with: other.map.ideas.map(\.id)))
                #expect(map.ideas.map(\.position) == other.map.ideas.map(\.position))
                var copy = file
                _ = try copy.map.add(to: root, title: "My idea")
                let package = try NativePackage.encode(copy)
                #expect(try NativePackage.decode(package) == copy)
                #expect(other.map.ideas.count == topic.branchCount + 1)
            }
        }
        #expect(seen.count == 60 && seenPlans == 5 && presentations >= 8)
    }
}
