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
        #expect(sizes.first == 38 && sizes.last == 68 && sizes.reduce(0, +) == 3048)
        #expect(catalog.results(query: "   ").count == 60)
        #expect(catalog.results(query: "MACBETH   guilt").map(\.id) == ["macbeth"])
        #expect(
            catalog.results(in: .science, query: "roller coaster").first?.title == "Energy on a roller coaster")
        #expect(catalog.results(in: .society, query: "lunar").isEmpty)
        #expect(catalog.results(query: "XQZ355X").isEmpty)
    }

    @Test func approvedContent() throws {
        let topics = try ExampleCatalog.bundled().topics
        #expect(Set(topics.map(\.use)).count == 7)
        #expect(Set(topics.flatMap(\.views)).count == 9)
        #expect(Set(topics.map(\.activity)).count == 60)
        #expect(topics.filter { $0.taskCount > 0 }.count == 18)
        #expect(topics.filter(\.hasWorksheet).count == 15)
        #expect(topics.filter { $0.slideCount > 0 }.count == 18)
        for topic in topics {
            let file = try topic.makeMap()
            let map = file.map
            #expect(Set(topic.sections.map(\.note)).count == topic.sections.count)
            #expect(map.ideas.allSatisfy { !$0.title.isEmpty })
            #expect(map.connections.count == 2)
            for (link, edge) in zip(topic.links, map.connections) {
                #expect(map.ideas[link.source].id == edge.from)
                #expect(map.ideas[link.target].id == edge.to)
                #expect(map.ideas[link.source].content.note?.text.contains(link.why) == true)
            }
            #expect(map.ideas.contains { $0.branchFinish != .plain })
            #expect(map.ideas.compactMap(\.task).filter { $0.kind != .lane }.count == topic.taskCount)
            if topic.taskCount > 0 {
                let network = try ScheduleNetwork(map)
                #expect(network.conflicts.isEmpty && !network.successors.isEmpty)
                #expect(map.ideas.contains { $0.task?.kind == .milestone })
            }
            if topic.views.contains("Brainstorm") {
                #expect(!map.boundaries.isEmpty && map.ideas.contains { $0.diagram.card == .group })
            }
            if topic.features.contains("Sketch") {
                let picture = try #require(map.pictures.first { $0.sourceType == .sketch })
                let sketch = try Sketch.read(file.source(for: picture))
                #expect(!sketch.marks.isEmpty)
            }
            if topic.views.contains("3D Map") {
                #expect(map.ideas.contains { $0.spatial.object != nil })
            }
        }
    }

    @Test func revisedActivities() throws {
        let catalog = try ExampleCatalog.bundled()
        let lunch = try #require(catalog.topics.first { $0.id == "lunchAccess" })
        #expect(lunch.art.rawValue == "lunchAccess")
        #expect(ExampleIllustration(rawValue: "canteen") == nil)
        var older = try lunch.makeMap()
        older.map.metadata["example"] = "canteen"
        older.map.metadata["credit"] = "Earlier edition"
        older.map.ideas[0].title = "My original menu"
        let saved = try NativePackage.decode(NativePackage.encode(older))
        #expect(saved.map == older.map && saved.resources == older.resources)
        for item in catalog.topics {
            #expect(item.features.contains("3D objects") == item.sections.contains { $0.object != nil })
            #expect(item.features.contains("Sectors") == item.views.contains("Radial Map"))
        }
        let game = try #require(catalog.topics.first { $0.art == .esports })
        #expect(game.work.suffix(7).allSatisfy {
            $0.starts.hasPrefix("2027-02-06 ") && $0.ends.hasPrefix("2027-02-06 ")
        })
        let rental = try #require(catalog.topics.first { $0.art == .calculators })
        var grid = try #require(try rental.sections.compactMap { try $0.worksheet() }.first)
        #expect(grid.values().suffix(2).map { $0.last } == ["0", "30"])
        grid[3, 1] = "40"
        #expect(grid.values().suffix(2).map { $0.last } == ["20", "30"])
        grid[1, 1] = "61"
        #expect(grid.values().suffix(2).map { $0.last } == ["19", "31"])
        grid[2, 1] = "3"
        #expect(grid.values().suffix(2).map { $0.last } == ["59", "21"])
        grid[2, 1] = "0"
        #expect(grid.values().last?.last == "#DIV/0!")
    }

    @Test func yearbookDeadline() throws {
        let yearbook = try #require(ExampleCatalog.bundled().topics.first { $0.art == .yearbook })
        var map = try yearbook.makeMap().map
        let photos = try #require(map.ideas.first { $0.title == "Photo team" })
        let editors = try #require(map.ideas.first { $0.title == "Section editors" })
        let start = try #require(editors.task?.start)
        let delay = 3 * ScheduleTime.day
        try map.changeTasks([photos.id]) { try $0.shift(delay) }
        #expect(map.idea(editors.id)?.task?.start.seconds == start.seconds + delay)
        #expect(map.ideas.contains { $0.task?.kind == .lane })
        #expect(try ScheduleNetwork(map).conflicts.isEmpty)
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
        try verify("center", "")
        try verify("activity", "")
        try verify("links", [])
        try verify(
            "links",
            [
                ["source": 1, "target": 1, "why": "Loop"],
                ["source": 1, "target": 500, "why": "Missing target"],
            ])
        try verify(
            "work",
            [
                [
                    "node": 2, "starts": "2027-01-04 09:00:00", "ends": "2027-01-04 10:00:00",
                    "owner": "Editor", "resource": "Desk", "notes": "Review", "after": [2],
                ]
            ])
        try verify("alt", "")
        try verify("insight", "")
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
        let answers = ["trade": "1", "traffic": "395", "rates": "100", "automation": "50", "championship": "9000"]
        for sample in topics {
            let file = try sample.makeMap()
            let table = try #require(file.map.pictures.first { $0.sourceType == .table })
            let book = try file.table(for: table)
            var sheet = try #require(book.sheets.first)
            let answer = try #require(answers[sample.id])
            #expect(sheet.values().last?.last == answer, "\(sample.id) calculation")
            #expect(sheet[sheet.rows - 1, sheet.columns - 1].hasPrefix("="))
            let original = sheet.values().last?.last
            switch sample.art {
            case .trade: sheet[5, 1] = "4"
            case .rates: sheet[1, 3] = "6"
            case .championship: sheet[1, 3] = "100"
            default: sheet[1, 1] = "90"
            }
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
                #expect(map.idea(root)?.title.replacingOccurrences(of: "\n", with: " ") == topic.center)
                #expect(map.idea(root)?.content.note?.text.contains(topic.purpose) == true)
                #expect(map.idea(root)?.content.note?.text.contains(topic.insight) == true)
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
                    #expect(
                        network.order.count == jobs.count
                            && jobs.filter { $0.kind != .lane }.count == topic.taskCount)
                    #expect(jobs.allSatisfy { !$0.assignee.isEmpty && !$0.notes.isEmpty })
                    #expect(jobs.contains { $0.kind == .milestone })
                    seenPlans += 1
                }
                if let deck = map.presentations.decks.first {
                    #expect(deck.slides.count == topic.slideCount)
                    #expect(deck.slides.last?.style.notes.contains(topic.insight) == true)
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
