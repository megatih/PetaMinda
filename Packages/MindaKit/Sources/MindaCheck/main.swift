import Foundation
import CryptoKit
import CoreGraphics
import MindaCore
import MindaFiles
import MindaRender
import MindaExamples

struct CheckFailure: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

struct Record: Codable {
    var path: String
    var version: String
    var cells: Int
    var branches: Int
    var assets: Int
    var links: Int
    var pictures: Int
    var tasks: [String: PlanItem]?
    var icons: Int
    var frame: CGRect
    var projectedSize: CGSize?
    var projection: CGRect?
    var previewScale: CGFloat?
    var paperOrigin: CGPoint?
    var upperItem: String?
    var lowerItem: String?
    var labelFrames: [String: CGRect]?
    var bodyFrames: [String: CGRect]?
    var markerFrames: [CGRect]?
    var pictureFrames: [String: CGRect]?
    var workbookDigests: [String]?
    var render: String?
}

func verify(_ original: Data, path: String, output: URL?, serial: Int) throws -> Record {
    var members = try MapArchive.unpack(original)
    let file = try IMXReader.read(original)
    let map = file.map
    let index = try map.index()
    let thumbnail = members.removeValue(forKey: "thumbnail.png")
    guard members == file.resources else { throw CheckFailure("Resources changed") }
    let stripped = try IMXReader.read(MapArchive.pack(members))
    var strippedGraph = stripped.map
    strippedGraph.id = map.id
    guard strippedGraph == map else { throw CheckFailure("Preview affected import") }

    var workbookDigests = [String]()
    for item in map.pictures where item.workbook != nil {
        let book = try file.table(for: item)
        guard try TableBook.read(book.encoded()) == book else { throw CheckFailure("Spreadsheet cells changed") }
        var revised = book
        revised.sheets[book.active][0, 0] = "Edited"
        let newImage = try TableRenderer(revised.sheets[revised.active])
        let editedTable = try file.edited { candidate in
            try candidate.saveDrawing(
                .table, source: revised.encoded(), render: newImage.png(), size: newImage.size,
                placement: .replace(item.id))
        }
        let reopened = try NativePackage.decode(NativePackage.encode(editedTable))
        guard let target = reopened.map.picture(item.id),
            try reopened.table(for: target) == revised,
            target.workbook == item.workbook, target.key != item.key,
            let originalSource = item.workbook,
            reopened.resources[originalSource] == file.resources[originalSource]
        else { throw CheckFailure("Editable workbook recovery failed") }
        workbookDigests += book.sheets.map { grid in
            let bytes = Data((grid.name + "\n" + grid.export(separator: "\t")).utf8)
            return SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
        }
    }
    let root = index.roots[0]
    let changed = try file.edited { next in
        try next.map.modify(root) { $0.title += " · 編集" }
    }
    guard changed.map.idea(root)?.title != map.idea(root)?.title,
        try NativePackage.decode(NativePackage.encode(changed)) == changed,
        try NativePackage.decode(NativePackage.encode(file)) == file
    else {
        throw CheckFailure("Native round trip failed")
    }
    let edges = map.ideas.compactMap(\.incomingID).count
    let scene = try MapScene(stripped)
    guard scene.unresolvedImages.isEmpty, scene.unresolvedMarkers.isEmpty,
        scene.regions.count == index.visible.count
    else {
        throw CheckFailure("Missing images, markers or hit regions")
    }
    var render: String?
    var preview: MapPreview?
    if let output {
        // The reference image determines only the comparison surface's dimensions.
        var size = CGSize(width: 1200, height: 800)
        if let thumbnail, let reference = MapImage.decode(thumbnail) {
            size = CGSize(width: reference.width, height: reference.height)
        }
        let measured = try MapPreview(stripped)
        preview = measured
        let tile = try measured.png()
        let png = size == measured.size ? tile : try measured.png(surface: size)
        guard try MapPreview(file).png(surface: size) == png else {
            throw CheckFailure("Changing the supplied preview altered drawing")
        }
        let name = String(format: "%03d.png", serial)
        try png.write(to: output.appending(path: name), options: .atomic)
        try tile.write(to: output.appending(path: "gallery").appending(path: name), options: .atomic)
        for kind in DiagramKind.allCases {
            let drawing = try DiagramScene(stripped, kind: kind)
            guard Set(drawing.layout.nodes.keys) == Set(index.visible) else {
                throw CheckFailure("Incomplete \(kind.rawValue) view")
            }
            let folder = output.appending(path: "diagrams").appending(path: kind.rawValue)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try drawing.png().write(to: folder.appending(path: name), options: .atomic)
        }
        let presentation = output.appending(path: "slides")
        try FileManager.default.createDirectory(at: presentation, withIntermediateDirectories: true)
        let proposal = try stripped.map.suggestedDeck()
        let scene = try SlideScene(stripped, deck: proposal)
        guard proposal.slides.count == index.visible.count + 1, scene.content(at: 0) == Set(index.visible) else {
            throw CheckFailure("Incomplete generated presentation")
        }
        try scene.png(index: 0, size: CGSize(width: 960, height: 540)).write(
            to: presentation.appending(path: name), options: .atomic)
        try scene.png(index: proposal.slides.count - 1, size: CGSize(width: 960, height: 540)).write(
            to: presentation.appending(path: "detail-" + name), options: .atomic)
        try verifySpatial(stripped, proposal: proposal, visible: index.visible, output: output, name: name)
        let planning = output.appending(path: "planning")
        for gantt in [false, true] {
            let folder = planning.appending(path: gantt ? "gantt" : "time")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let schedule = try ScheduleScene(stripped.map, mode: gantt ? .gantt : .time, width: 930)
            let expected = index.visible.filter { key in
                guard let slot = index.positions[key], let item = map.ideas[slot].task else { return false }
                return item.kind != .lane && (!gantt || item.managed)
            }
            guard Set(schedule.layout.bars.keys) == Set(expected) else {
                throw CheckFailure("Missing planned items")
            }
            try schedule.png().write(to: folder.appending(path: name), options: .atomic)
        }
        let report = try ScheduleScene(stripped.map, mode: .gantt, width: ScheduleScene.pageChartWidth)
        let page = planning.appending(path: name).deletingPathExtension()
        try report.report(title: map.idea(root)?.title ?? "Project").write(
            to: page.appendingPathExtension("pdf"), options: .atomic)
        try ScheduleReport.csv(stripped.map).write(to: page.appendingPathExtension("csv"), options: .atomic)
        render = name
    }
    let labels = preview.map { p in p.scene.labelBounds.mapValues { p.camera.view($0) } }
    let pictures = preview.map { p in p.scene.pictureBounds.mapValues { p.camera.view($0) } }
    let bodies = preview.map { p in
        p.scene.regions.filter { id, _ in
            index.positions[id].map { map.ideas[$0].kind != .branch } ?? false
        }.mapValues { p.camera.view($0) }
    }
    let markers = preview.map { p in
        p.scene.badgeBounds.keys.sorted().flatMap { p.scene.badgeBounds[$0] ?? [] }.map { p.camera.view($0) }
    }
    return Record(
        path: path, version: map.metadata["model"] ?? "unknown",
        cells: map.ideas.count + edges + map.containerIDs.count + map.connections.count + map.pictures.count,
        branches: edges, assets: members.keys.filter { $0.hasPrefix("data/") }.count,
        links: map.connections.count, pictures: map.pictures.count,
        tasks: Dictionary(uniqueKeysWithValues: map.ideas.compactMap { idea in idea.task.map { (idea.id, $0) } }),
        icons: map.ideas.reduce(0) { $0 + $1.icons.count }, frame: scene.bounds, projectedSize: preview?.size,
        projection: preview?.unscaledBounds, previewScale: preview?.camera.scale,
        paperOrigin: preview?.camera.offset, upperItem: preview?.scene.upperItem,
        lowerItem: preview?.scene.lowerItem,
        labelFrames: labels, bodyFrames: bodies, markerFrames: markers, pictureFrames: pictures,
        workbookDigests: workbookDigests.isEmpty ? nil : workbookDigests, render: render)
}

func check(_ args: [String]) throws {
    guard let directory = args.first else {
        throw CheckFailure("Usage: minda-check <directory-with-imtx-or-imx> [output]")
    }
    if directory == "--paper", args.count == 2 {
        try checkPaper(output: URL(filePath: args[1]))
        return
    }
    if directory == "--graphics", args.count == 3 {
        try graphicCopies(originals: URL(filePath: args[1]), output: URL(filePath: args[2]))
        return
    }
    if directory == "--office-collections", args.count == 2 {
        try checkOfficeCollections(URL(filePath: args[1], directoryHint: .isDirectory))
        return
    }
    if directory == "--office", args.count == 2 {
        try checkOffice(output: URL(filePath: args[1], directoryHint: .isDirectory))
        return
    }
    if directory == "--spatial-bench", args.count == 1 {
        try spatialBench()
        return
    }
    if directory == "--copies", args.count == 3 {
        try checkCopies(originals: URL(filePath: args[1]), output: URL(filePath: args[2]))
        return
    }
    if directory == "--example-field", args.count == 3 {
        guard let field = ExampleField(rawValue: args[1]) else { throw CheckFailure("Unknown field") }
        try proofExamples(
            try ExampleCatalog.decode(ExampleCatalog.source(field), for: field),
            output: URL(filePath: args[2], directoryHint: .isDirectory), verifyCopies: false)
        return
    }
    if directory == "--examples", args.count == 2 {
        try proofExamples(
            try ExampleCatalog.bundled().topics,
            output: URL(filePath: args[1], directoryHint: .isDirectory), verifyCopies: true)
        return
    }
    if directory == "--illustration", args.count == 3 {
        guard let subject = ExampleIllustration(rawValue: args[1]) else {
            throw CheckFailure("Unknown illustration")
        }
        try subject.draw().write(to: URL(filePath: args[2]), options: .atomic)
        return
    }
    if directory == "--illustrations", args.count == 2 {
        try MapImage.encode(illustrationSheet()).write(to: URL(filePath: args[1]), options: .atomic)
        return
    }
    if directory == "--objects", args.count == 2 {
        try MapImage.encode(objectSheet()).write(to: URL(filePath: args[1]), options: .atomic)
        return
    }
    let base = URL(filePath: directory, directoryHint: .isDirectory)
    let output = args.count > 1 ? URL(filePath: args[1], directoryHint: .isDirectory) : nil
    if let output {
        try FileManager.default.createDirectory(
            at: output.appending(path: "gallery"), withIntermediateDirectories: true)
    }
    let urls = try FileManager.default.contentsOfDirectory(at: base, includingPropertiesForKeys: nil)
        .filter { ImportFormat(pathExtension: $0.pathExtension) != nil }
        .sorted { $0.lastPathComponent < $1.lastPathComponent }
    var results: [Record] = []
    var errors = 0
    for url in urls {
        let source = try Data(contentsOf: url)
        let maps: [(String, Data)]
        if url.pathExtension.lowercased() == "imtx" {
            maps = try IMXReader.collection(source).map { (url.lastPathComponent + "/" + $0.id, $0.data) }
        } else {
            maps = [(url.lastPathComponent, source)]
        }
        for (path, bytes) in maps {
            do {
                let record = try autoreleasepool {
                    try verify(bytes, path: path, output: output, serial: results.count + 1)
                }
                results.append(record)
            } catch {
                errors += 1
                print("Failed \(path) · \(error)")
            }
        }
    }
    if let output {
        try writeMarkerSheets(to: output)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(results).write(to: output.appending(path: "results.json"), options: .atomic)
    }
    func total(_ key: KeyPath<Record, Int>) -> Int { results.reduce(0) { $0 + $1[keyPath: key] } }
    print(
        "\(results.count) passed, \(errors) failed · \(total(\.cells)) cells · \(total(\.branches)) branches · \(total(\.assets)) embedded resources · \(total(\.links)) links · \(total(\.icons)) icons"
    )
    guard !results.isEmpty, errors == 0 else { throw CheckFailure("Corpus validation failed") }
}

do { try check(Array(CommandLine.arguments.dropFirst())) } catch {
    FileHandle.standardError.write(Data("\(error)\n".utf8))
    exit(1)
}
