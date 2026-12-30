import CoreGraphics
import Foundation
import MindaCore
import MindaFiles
import MindaGeometry
import MindaRender

func officeFixture() throws -> MapFile {
    var map = MindMap(title: "Harbor study", id: "root")
    map.ideas[0].content.note = MapNote("Plan a field visit and share the results.\nInclude notes from 港.")
    let groups = [
        ("Survey", ["Map the shore", "Check tide times", "Select the route"]),
        ("Supplies", ["Rain cover", "Sample log", "Camera & tripod"]),
        ("Members", ["Assign partners", "Confirm access", "Meet on the quay"]),
        ("Results", ["Review observations", "Share the atlas", "=1+2"]),
    ]
    var deck = SlideDeck(name: "Field notes")
    for (i, entry) in groups.enumerated() {
        let main = try map.add(to: "root", title: entry.0)
        for label in entry.1 { _ = try map.add(to: main, title: label) }
        var slide = MapSlide(main)
        slide.style.notes = "Presenter \(i+1)"
        deck.slides.append(slide)
        let start = ScheduleTime(seconds: 1_830_000_000 + 86_400 * i)
        var task = PlanItem(start: start, finish: try start.adding(7200))
        task.progress = Double(i * 25)
        task.resources = [ProjectResource("Transport", cost: "12.50")]
        try map.modify(main) {
            $0.task = task; $0.content.note = MapNote("Record \(entry.0.lowercased()) on the field sheet.")
        }
    }
    _ = try map.storeDeck(deck)
    try map.arrange()
    return MapFile(map: map)
}

func checkOffice(output: URL) throws {
    let file = try officeFixture()
    var settings = OfficeOptions()
    settings.contents = true
    settings.finance = true
    settings.spaced = true
    settings.numbered = true
    settings.indented = true
    try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
    for type in OfficeFormat.allCases {
        let result = try OfficeWriter.document(file, format: type, options: settings)
        let url = output.appending(path: "Harbor-" + type.rawValue + "." + type.rawValue)
        try result.data.write(to: url, options: .atomic)
        print(url.lastPathComponent, result.data.count)
    }
}

/// Re-open each generated package in memory. Keep private examples out
/// of public fixtures and report only an ordinal when something fails.
func checkOfficeCollections(_ originals: URL) throws {
    let archives = try FileManager.default.contentsOfDirectory(at: originals, includingPropertiesForKeys: nil)
        .filter { $0.pathExtension.lowercased() == "imtx" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    var checks = 0, count = 0, failures = 0
    var options = OfficeOptions()
    options.numbered = true; options.contents = true; options.finance = true
    options.transition = .wipe
    for url in archives {
        let templates = try IMXReader.collection(Data(contentsOf: url))
        for entry in templates {
            count += 1
            let file = try IMXReader.read(entry.data)
            let tree = try file.map.index()
            let expected = tree.traversal.compactMap { tree.positions[$0] }.map { file.map.ideas[$0].title }
            for format in OfficeFormat.allCases {
                do {
                    try autoreleasepool {
                        let result = try OfficeWriter.document(file, format: format, options: options)
                        if format == .docx || format == .doc {
                            let imported = try OutlineReader.read(result.data, pathExtension: format.rawValue)
                            if format == .docx {
                                let actual = imported.file.map.ideas.map(\.title)
                                let names = expected.map {
                                    $0.isEmpty ? "Untitled" : $0.trimmingCharacters(in: .whitespacesAndNewlines)
                                }
                                guard actual == names else {
                                    throw CheckFailure("Word text \(actual.count) / \(expected.count)")
                                }
                            }
                        } else {
                            if format == .ppt {
                                let compound = try CompoundFile(result.data)
                                let slides = try compound.read(["PowerPoint Document"])
                                let user = try compound.read(["Current User"])
                                guard slides.starts(with: [15, 0, 232, 3]), user.count >= 28 else {
                                    throw CheckFailure("PowerPoint streams")
                                }
                                checks += 1
                                return
                            }
                            if format == .xls {
                                let sheet = try BinaryTable.read(result.data).sheets.first
                                guard let sheet, sheet.rows == expected.count + 2 else {
                                    throw CheckFailure("Excel rows")
                                }
                                for (index, title) in expected.enumerated() {
                                    let label = title.isEmpty ? "Untitled" : title
                                    let literal =
                                        label.hasPrefix("=") || label.hasPrefix("'") ? "'" + label : label
                                    guard sheet[index + 1, 1] == literal else { throw CheckFailure("Excel label") }
                                }
                                checks += 1
                                return
                            }
                            let package = try MapArchive.unpack(result.data)
                            if package["mimetype"] == nil && package["[Content_Types].xml"] == nil {
                                throw CheckFailure("No types")
                            }
                        }
                        checks += 1
                    }
                } catch {
                    failures += 1
                    print("Example \(count) \(format.rawValue) · \(error)")
                }
            }
        }
    }
    print("\(checks) checks in \(count) maps, \(failures) failures")
    guard count > 0, failures == 0 else { throw CheckFailure("Office transfer check failed") }
}
