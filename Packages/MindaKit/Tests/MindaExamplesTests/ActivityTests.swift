import CoreGraphics
import Foundation
import MindaCore
import MindaFiles
import MindaRender
import Testing
@testable import MindaExamples

struct ActivityTests {
    // Changed inputs and independent expected answers, addressed as in the editor.
    private let edits: [String: (String, String, String, String)] = [
        "spm": ("C3", "3200", "D3", "-200"),
        "debateTrip": ("B7", "350", "D8", "-250"),
        "calculators": ("B4", "40", "B5", "20"),
        "coaster": ("B4", "23", "B8", "30000"),
        "laptops": ("C4", "550", "D4", "2600"),
        "yearbook": ("B2", "26", "B7", "2"),
        "fieldTrip": ("B4", "1900", "B8", "100"),
        "graduation": ("B3", "9200", "B7", "400"),
        "grant": ("C4", "55", "C7", "115"),
        "trade": ("B6", "4", "C8", "0"),
        "traffic": ("B4", "30", "D7", "405"),
        "rates": ("D2", "6", "D8", "200"),
        "automation": ("C3", "1000", "D4", "20"),
        "championship": ("B3", "4500", "B6", "500"),
        "esports": ("B3", "320", "B5", "470"),
    ]
    // One-based work list position and trial delay in seconds.
    private let trials: [String: (Int, Int)] = [
        "catchup": (2, 86400), "roadshow": (2, 86400), "bookSwap": (4, 259200),
        "offline": (4, 259200), "livestream": (1, 1800), "garden": (7, 604800),
        "support": (3, 86400), "president": (4, 604800), "speech": (8, 86400),
        "yearbook": (3, 259200), "fieldTrip": (3, 86400), "graduation": (1, 259200),
        "grant": (2, 86400), "robotics": (5, 86400), "supplies": (6, 86400),
        "esports": (6, 1200), "channel": (3, 900), "chores": (1, 604800),
    ]

    private func worksheet(_ topic: ExampleTopic, picture: Picture, file: inout MapFile) throws {
        let (input, value, output, result) = try #require(edits[topic.id])
        let cell = try #require(CellAddress(input))
        let answer = try #require(CellAddress(output))
        var book = try TableBook.read(file.source(for: picture))
        var grid = book.sheets[book.active]
        let initial = grid.values()[answer.row][answer.column]
        grid[cell.row, cell.column] = value
        let changed = grid.values()[answer.row][answer.column]
        #expect(changed == result && changed != initial, "\(topic.id) \(output) = \(changed)")
        if topic.id == "debateTrip" {
            var trial = grid
            trial[2, 1] = "19"
            #expect(trial.values()[4][1] == "110")
            #expect(trial.values()[5][1] == "880")
        }
        if topic.id == "yearbook" {
            grid[2, 1] = "18"
            #expect(grid.values()[6][1] == "0")
        }
        book.sheets[book.active] = grid
        let render = try TableRenderer(grid)
        try file.saveDrawing(.table, source: book.encoded(), render: render.png(),
            size: render.size, placement: .replace(picture.id))
        print("Sheet \(topic.id) \(input)=\(value), \(output) \(initial) to \(changed)")
    }

    private func schedule(_ topic: ExampleTopic, file: inout MapFile) throws {
        let (number, seconds) = try #require(trials[topic.id])
        let tasks = topic.work.map { file.map.ideas[$0.node] }
        let work = tasks[number - 1]
        let next = try #require(tasks.first { $0.task?.predecessors.contains { $0.source == work.id } == true })
        let start = try #require(next.task?.start)
        let original = try #require(work.task)
        try file.map.changeTasks([work.id]) { task in
            if topic.id == "esports" {
                task.finish = try task.finish.adding(seconds)
            } else {
                try task.shift(seconds)
                if topic.id == "chores" { task.assignee = "Brother" }
            }
        }
        let finish = try #require(file.map.idea(work.id)?.task?.finish)
        let moved = try #require(file.map.idea(next.id)?.task?.start)
        #expect(finish.seconds == original.finish.seconds + seconds)
        #expect(moved == max(finish, start))
        let last = try #require(tasks.last.flatMap { file.map.idea($0.id)?.task?.finish })
        if topic.id == "esports" { #expect(last.stamp == "2027-02-06 13:20:00") }
        print("Plan \(topic.id) \(work.title) to \(finish.stamp), \(next.title) \(start.stamp) to \(moved.stamp), end \(last.stamp)")
        // Exercise the dependency itself, including schedules with deliberate slack.
        try file.map.removeDependency(from: work.id, to: next.id)
        try file.map.addDependency(from: work.id, to: next.id, lag: moved.seconds - finish.seconds + 60)
        #expect(file.map.idea(next.id)?.task?.start.seconds == moved.seconds + 60)
        #expect(try ScheduleNetwork(file.map).conflicts.isEmpty)
    }

    private func draw(_ topic: ExampleTopic, picture: Picture, file: inout MapFile) throws {
        var sketch = try Sketch.read(file.source(for: picture))
        let paint = try #require(sketch.marks.first?.paint)
        switch topic.id {
        case "transit":
            sketch.marks.append(SketchMark(.pencil, points: [
                CGPoint(x: 620, y: 100), CGPoint(x: 676, y: 100), CGPoint(x: 688, y: 282),
                CGPoint(x: 712, y: 282), CGPoint(x: 724, y: 100), CGPoint(x: 770, y: 100),
            ], paint: paint))
        case "campus":
            sketch.marks.append(SketchMark(.ellipse,
                points: [CGPoint(x: 280, y: 270), CGPoint(x: 360, y: 350)], paint: paint))
        case "festival":
            for index in sketch.marks.indices { sketch.marks[index].paint = paint }
        default: throw MapError.invalidFile
        }
        let bytes = try sketch.encoded()
        #expect(try bytes != file.source(for: picture))
        try file.saveDrawing(.sketch, source: bytes, render: SketchArtist.png(sketch),
            size: sketch.size, placement: .replace(picture.id))
    }

    @Test func changedInputs() throws {
        var counts = [0, 0, 0, 0, 0]
        for topic in try ExampleCatalog.bundled().topics {
            try autoreleasepool {
                var file = try topic.makeMap()
                for picture in file.map.pictures {
                    switch picture.sourceType {
                    case .table: try worksheet(topic, picture: picture, file: &file); counts[0] += 1
                    case .sketch: try draw(topic, picture: picture, file: &file); counts[1] += 1
                    case nil: break
                    }
                }
                if !topic.work.isEmpty { try schedule(topic, file: &file); counts[2] += 1 }
                if let deck = file.map.deck() {
                    counts[3] += 1
                    let tree = try file.map.index()
                    for slide in deck.slides {
                        #expect(!slide.title(in: file.map, tree: tree).isEmpty && !slide.style.notes.isEmpty)
                        #expect(slide.targets.allSatisfy { tree.positions[$0] != nil })
                        counts[4] += 1
                    }
                    if topic.id == "cinema" {
                        try file.map.editDeck(deck.id) { $0.slides.swapAt(1, 2) }
                        #expect(file.map.deck()?.slides[1] == deck.slides[2])
                    }
                }
                let native = try NativePackage.decode(NativePackage.encode(file))
                #expect(native == file)
                let reopened = try IMXReader.read(IMXWriter.write(native).data)
                #expect(reopened.map.presentations == file.map.presentations)
                #expect(reopened.map.boundaries == file.map.boundaries)
                #expect(reopened.map.tags == file.map.tags)
                #expect(reopened.map.metadata["example"] == topic.id)
                for idea in file.map.ideas {
                    let after = try #require(reopened.map.idea(idea.id))
                    #expect(after.task == idea.task && after.spatial == idea.spatial)
                    #expect(after.content == idea.content && after.diagram == idea.diagram)
                }
                for image in file.map.pictures {
                    let after = try #require(reopened.map.picture(image.id))
                    #expect(after.alternateText == image.alternateText)
                    #expect(reopened.resources[after.key] == file.resources[image.key])
                    if image.sourceType != nil {
                        #expect(try reopened.source(for: after) == file.source(for: image))
                    }
                }
            }
        }
        #expect(counts == [15, 3, 18, 18, 122])
    }
}
