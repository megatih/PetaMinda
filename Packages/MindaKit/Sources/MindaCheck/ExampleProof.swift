import CoreGraphics
import Foundation
import MindaCore
import MindaExamples
import MindaFiles
import MindaGeometry
import MindaRender

/// Reproducible print and screen proofs. No reference inputs or personal
/// library entries are used or copied into the destination.
func proofExamples(_ topics: [ExampleTopic], output: URL, verifyCopies: Bool) throws {
    let manager = FileManager.default
    guard !manager.fileExists(atPath: output.path) else { throw CheckFailure("Use a new proof folder.") }
    try manager.createDirectory(at: output, withIntermediateDirectories: true)
    let copies = output.appending(path: "Reopened", directoryHint: .isDirectory)
    if verifyCopies {
        try manager.createDirectory(at: copies, withIntermediateDirectories: false)
    }
    var manifest = "Field,Key,Branches,Levels,Pictures,Markers,Tasks,Slides,Width,Height\n"
    let columns = 5
    let rows = (topics.count + columns - 1) / columns
    let width = columns * 380, height = rows * 248
    guard let space = CGColorSpace(name: CGColorSpace.sRGB),
        let contact = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { throw MapError.limitExceeded }
    contact.setFillColor(CGColor(gray: 0.86, alpha: 1))
    contact.fill(CGRect(x: 0, y: 0, width: width, height: height))
    for (position, topic) in topics.enumerated() {
        try autoreleasepool {
            let file = try topic.makeMap()
            let tree = try file.map.index()
            let scene = try MapScene(file)
            guard scene.unresolvedMarkers.isEmpty, scene.unresolvedImages.isEmpty,
                scene.regions.count == topic.branchCount + 1, scene.labelBounds.count == scene.regions.count,
                let root = tree.roots.first
            else { throw CheckFailure("Incomplete \(topic.id)") }
            let base = output.appending(path: topic.id)
            func write(_ data: Data, _ suffix: String) throws {
                try data.write(to: base.appendingPathExtension(suffix), options: .withoutOverwriting)
            }
            let area = scene.bounds.size
            let scale = max(1, 3200 / max(area.width, area.height))
            let size = CGSize(width: ceil(scale * area.width) + 60, height: ceil(scale * area.height) + 60)
            try write(MapImage.encode(scene.image(size: size, padding: 30)), "png")
            let gallery = try scene.image(size: CGSize(width: 376, height: 244), padding: 12)
            try write(MapImage.encode(gallery), "gallery.png")
            contact.draw(
                gallery,
                in: CGRect(
                    x: position % columns * 380 + 2, y: height - (position / columns + 1) * 248 + 2,
                    width: 376, height: 244))
            if verifyCopies {
                try write(topic.art.png(), "art.png")
                try proofWorkspaces(topic, file: file, write: write)
                let preview = try MapPreview(file).png()
                guard MapImage.decode(preview) != nil else {
                    throw CheckFailure("Missing preview for \(topic.id)")
                }
                let url = base.appendingPathExtension("petaminda")
                try NativePackage.write(file, to: url, preview: preview)
                var opened = try NativePackage.open(url)
                guard file == opened else { throw CheckFailure("Native mismatch for \(topic.id)") }
                let inserted = try opened.map.add(to: root, title: "Try this")
                guard file.map.idea(inserted) == nil,
                    try NativePackage.decode(NativePackage.encode(opened)) == opened
                else { throw CheckFailure("Shared edit in \(topic.id)") }
                let exchange = try IMXWriter.write(file) { try MapPreview($0).png() }
                try write(exchange.data, "imx")
                let reading = try IMXReader.read(Data(contentsOf: base.appendingPathExtension("imx")))
                let converted = try MapScene(reading)
                let titles = file.map.ideas.map(\.title).sorted()
                guard reading.map.ideas.map(\.title).sorted() == titles,
                    reading.map.pictures.count == file.map.pictures.count,
                    reading.map.presentations == file.map.presentations,
                    reading.map.boundaries == file.map.boundaries,
                    reading.map.metadata["example"] == topic.id,
                    reading.map.space == file.map.space, reading.map.diagrams == file.map.diagrams,
                    reading.map.scheduleOptions == file.map.scheduleOptions,
                    reading.map.tags == file.map.tags,
                    reading.contentCredits == file.contentCredits,
                    file.map.ideas.allSatisfy({ idea in
                        guard let copy = reading.map.idea(idea.id) else { return false }
                        return copy.content == idea.content && copy.task == idea.task
                            && copy.diagram == idea.diagram && copy.spatial == idea.spatial && copy.parent == idea.parent
                    }),
                    file.map.pictures.allSatisfy({ picture in
                        guard let copy = reading.map.picture(picture.id) else { return false }
                        return copy.sourceKey == picture.sourceKey && copy.sourceType == picture.sourceType
                            && reading.resources[copy.key] == file.resources[picture.key]
                            && copy.alternateText == picture.alternateText
                    }),
                    converted.unresolvedImages.isEmpty, converted.unresolvedMarkers.isEmpty,
                    converted.layout.branches.keys == scene.layout.branches.keys,
                    converted.labelBounds.keys == scene.labelBounds.keys,
                    converted.pictureBounds.keys == scene.pictureBounds.keys
                else { throw CheckFailure("IMX reread for \(topic.id)") }
                // Keep the same canvas and fit policy as the native proof.
                // This makes lost or enlarged content apparent at a glance.
                try MapImage.encode(converted.image(size: size, padding: 30))
                    .write(to: copies.appending(path: topic.id + ".png"), options: .withoutOverwriting)
                let pages = try PaperBook(Artwork(file), settings: PaperSettings())
                let pdf = try pages.pdf()
                guard let input = CGDataProvider(data: pdf as CFData), let document = CGPDFDocument(input),
                    document.numberOfPages == 1
                else { throw CheckFailure("Paper rendering for \(topic.id)") }
                try write(pdf, "pdf")
            }
            let levels = tree.depth.values.max() ?? 0
            let markers = file.map.ideas.reduce(0) { $0 + $1.icons.count }
            let counts = [
                topic.branchCount, levels, file.map.pictures.count, markers,
                topic.taskCount, topic.slideCount, Int(area.width.rounded()), Int(area.height.rounded()),
            ]
            let row =
                topic.field.rawValue + "," + topic.id + "," + counts.map { String($0) }.joined(separator: ",")
            print(row)
            manifest += row + "\n"
        }
    }
    guard let sheet = contact.makeImage() else { throw MapError.invalidFile }
    try MapImage.encode(sheet).write(to: output.appending(path: "gallery.png"), options: .withoutOverwriting)
    try Data(manifest.utf8).write(to: output.appending(path: "index.csv"), options: .withoutOverwriting)
}

/// Use the same workspace renderers as the document window and local exports.
private func proofWorkspaces(_ topic: ExampleTopic, file: MapFile, write: (Data, String) throws -> Void) throws {
    let diagrams: [String: DiagramKind] = [
        "Brainstorm": .brainstorm, "Bubble Web": .web, "Bubble Groups": .groups,
        "Organisational Chart": .organization, "Radial Map": .radial,
    ]
    let size = CGSize(width: 2400, height: 1500)
    for view in topic.views {
        if let kind = diagrams[view] {
            try write(DiagramScene(file, kind: kind).png(size: size), kind.rawValue + ".png")
        } else {
            switch view {
            case "Time Map":
                try write(ScheduleScene(file.map, mode: .time, width: 1600).png(), "time.png")
            case "Project Management":
                let work = Set(file.map.ideas.filter { $0.task != nil }.map(\.id))
                try write(ScheduleScene(file.map, mode: .gantt, width: 1400, only: work).png(), "gantt.png")
            case "Presentation":
                guard let deck = file.map.presentations.decks.first else { throw MapError.invalidFile }
                try write(SlideScene(file, deck: deck).pdf(), "slides.pdf")
            case "3D Map":
                let scene = try SpaceScene(file)
                let lens = try scene.layout.fitted(size: size)
                try write(MapImage.encode(scene.image(lens: lens)), "space.png")
            default: throw CheckFailure("Unknown workspace in \(topic.id)")
            }
        }
    }
}
