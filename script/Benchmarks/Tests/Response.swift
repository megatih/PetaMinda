import AppKit
import Darwin
import Foundation
import MindaCore
import MindaFiles
import MindaGeometry
import MindaRender
import Testing
@testable import PetaMinda

private let windowSize = CGSize(width: 1280, height: 800)

private struct Samples {
    let count: Int
    var observations = [String: [Double]]()

    @discardableResult
    mutating func measure<Value>(_ name: String, _ operation: () throws -> Value) rethrows -> Value {
        let start = ProcessInfo.processInfo.systemUptime
        defer {
            let elapsed = (ProcessInfo.processInfo.systemUptime - start) * 1_000
            observations[name, default: []].append(elapsed)
        }
        return try operation()
    }

    func report() {
        for key in observations.keys.sorted() {
            let values = observations[key]!.sorted()
            func percentile(_ p: Double) -> String {
                let ms = values[Int(ceil(Double(values.count) * p)) - 1]
                return String(format: "%.3f", ms)
            }
            emit("metric,\(count),\(key),\(values.count),\(percentile(0.5)),\(percentile(0.95)),\(percentile(1))")
        }
    }
}

func emit(_ value: String) {
    FileHandle.standardOutput.write(Data((value + "\n").utf8))
}

private func memory(_ count: Int, _ phase: String) throws {
    var usage = rusage()
    guard getrusage(RUSAGE_SELF, &usage) == 0 else { throw MapError.invalidFile }
    var info = task_vm_info_data_t()
    var size = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.size)
    let result = withUnsafeMutablePointer(to: &info) { p in
        p.withMemoryRebound(to: integer_t.self, capacity: Int(size)) {
            task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &size)
        }
    }
    guard result == KERN_SUCCESS else { throw MapError.invalidFile }
    let mib = 1048576.0
    let figures = [Double(info.phys_footprint), Double(info.resident_size), Double(usage.ru_maxrss)]
    emit("memory,\(count),\(phase)," + figures.map { String(format: "%.2f", $0 / mib) }.joined(separator: ","))
}

enum DisplayModel: String {
    case native
    case classic = "5.1.0"
    case modern = "6.0.0"
}

func recordModel(_ file: MapFile, expected: DisplayModel, count: Int) throws {
    let model = file.map.metadata["model"] ?? "native"
    try #require(file.map.ideas.count == count && model == expected.rawValue)
    emit("model,\(file.map.ideas.count),\(model)")
}

func sample(_ count: Int, model: DisplayModel) -> MapFile {
    var map = MindMap(title: "Local field notes", id: "0")
    if model != .native { map.metadata["model"] = model.rawValue }
    let palette = map.theme.palette
    let names = ["Meadow", "Seed library", "野鳥", "Millstream", "Observation", "Open canopy"]
    for i in 1..<count {
        let title = "\(names[i % names.count]) \(i)"
        var idea = Idea(
            id: String(i), parent: String((i - 1) / 5), kind: i.isMultiple(of: 11) ? .box : .branch,
            title: title, position: CGPoint(x: i.isMultiple(of: 2) ? -200 : 200, y: (i % 5 - 2) * 60))
        idea.incomingID = "e\(i)"
        idea.order = i
        idea.style.ink = palette[i % palette.count]
        map.ideas.append(idea)
    }
    return MapFile(map: map)
}

/// Includes the AppKit canvas update, accessibility value and selection ink.
/// This measures CPU time to the end of a synchronous draw, before display compositing.
@MainActor private final class DrawingSurface {
    let canvas: MapCanvas
    let target: NSGraphicsContext

    init(_ session: EditorSession, backing: Int) throws {
        canvas = MapCanvas(editor: session)
        canvas.frame = CGRect(origin: .zero, size: windowSize)
        session.resize(windowSize)
        let pixels = windowSize.applying(CGAffineTransform(scaleX: CGFloat(backing), y: CGFloat(backing)))
        let cg = try #require(
            CGContext(
                data: nil, width: Int(pixels.width), height: Int(pixels.height),
                bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        cg.translateBy(x: 0, y: pixels.height)
        cg.scaleBy(x: CGFloat(backing), y: -CGFloat(backing))
        target = NSGraphicsContext(cgContext: cg, flipped: true)
    }

    func draw() {
        let s = canvas.editor
        canvas.refresh(scene: s.scene, camera: s.camera, selection: s.selection, draft: s.draft)
        let old = NSGraphicsContext.current
        defer { NSGraphicsContext.current = old }
        NSGraphicsContext.current = target
        canvas.draw(canvas.bounds)
        target.cgContext.flush()
    }
}

@MainActor
struct EditorBenchmarks {
    let mode = ProcessInfo.processInfo.environment["PM_PROFILE"] ?? "smoke"

    @Test func response() async throws {
        _ = NSApplication.shared
        if mode == "canvas" {
            try await CanvasProof.run()
            return
        }
        let identifier = ProcessInfo.processInfo.environment["PM_DISPLAY_MODEL"] ?? "native"
        let model = try #require(DisplayModel(rawValue: identifier), "Use native, 5.1.0 or 6.0.0")
        if mode == "live" {
            try await LiveWindow.run(model)
            return
        }
        emit("profile,\(mode),ideaBytes,\(MemoryLayout<Idea>.stride)")
        let sampleSizes = [100, 1_000, 10_000]
        emit("metric,ideas,action,samples,median_ms,p95_ms,max_ms")
        emit("memory,ideas,phase,footprint_MiB,resident_MiB,peak_MiB")
        try autoreleasepool {
            let s = EditorSession(document: MapDocument(sample(25, model: model)), options: AuthoringOptions())
            try DrawingSurface(s, backing: 2).draw()
        }
        for count in sampleSizes {
            try memory(count, "before")
            try autoreleasepool {
                var stats = Samples(count: count)
                var file = stats.measure("generate") { sample(count, model: model) }
                try recordModel(file, expected: model, count: count)
                try stats.measure("validate") { try file.validate() }
                let sizes = try stats.measure("measure") { try MapScene.measuredLabels(file.map) }
                try stats.measure("arrange") { try file.map.arrange(measuring: sizes) }
                try stats.measure("geometry") { _ = try BranchLayout(file.map) }
                try stats.measure("displayList") { _ = try MapScene(file) }
                if mode == "overview" {
                    try overview(file, count: count, stats: &stats)
                } else if mode == "retention" {
                    try retention(file, count: count, stats: &stats)
                } else {
                    try interaction(file, count: count, stats: &stats)
                }
                stats.report()
            }
            try memory(count, "released")
        }
    }

    private struct SessionReferences {
        weak let document: MapDocument?
        weak let editor: EditorSession?
        weak let canvas: MapCanvas?
        weak let entry: UndoSnapshot?
    }

    private func retention(_ file: MapFile, count: Int, stats: inout Samples) throws {
        let manager = FileManager.default
        let folder = manager.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try manager.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: folder) }
        let path = folder.appending(path: "Test.petaminda")
        try stats.measure("writeWithPreview") {
            try MapDocument.package(file).write(to: path, options: .atomic, originalContentsURL: nil)
        }
        for n in 1...20 {
            let refs = try autoreleasepool {
                let copy = try stats.measure("diskRead") { try NativePackage.open(path) }
                try #require(copy == file)
                let document = MapDocument(copy)
                let editor = stats.measure("reopen") {
                    EditorSession(document: document, options: AuthoringOptions())
                }
                let undo = UndoManager()
                undo.groupsByEvent = false
                undo.levelsOfUndo = 20
                editor.undo = undo
                let screen = try DrawingSurface(editor, backing: 2)
                let window = NSWindow(
                    contentRect: CGRect(origin: .zero, size: windowSize),
                    styleMask: .borderless, backing: .buffered, defer: false)
                window.isReleasedWhenClosed = false
                window.contentView = screen.canvas
                editor.zoom(1 / editor.camera.scale)
                editor.select(String(count - 1), reveal: true)
                undo.beginUndoGrouping()
                editor.rename()
                editor.commit("Visit \(n)")
                undo.endUndoGrouping()
                screen.draw()
                try #require(undo.canUndo)
                undo.undo()
                editor.synchronize()
                try #require(document.file == file)
                let references = SessionReferences(
                    document: document, editor: editor, canvas: screen.canvas,
                    entry: document.recentUndo)
                window.contentView = nil
                window.close()
                return references
            }
            try #require(refs.canvas == nil)
            try #require(refs.editor == nil)
            try #require(refs.document == nil)
            try #require(refs.entry == nil)
            if n == 1 || n.isMultiple(of: 5) { try memory(count, "closed\(n)") }
        }
    }

    private func overview(_ file: MapFile, count: Int, stats: inout Samples) throws {
        let scene = try MapScene(file)
        let size = CGSize(width: 188, height: 126)
        let bounds = CGRect(origin: .zero, size: size)
        let camera = Camera.fitted(to: scene.bounds, size: size, padding: 12, maximumScale: 1)
        let cg = try #require(
            CGContext(
                data: nil, width: 376, height: 252, bitsPerComponent: 8,
                bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        cg.translateBy(x: 0, y: 252)
        cg.scaleBy(x: 2, y: -2)
        let page = try stats.measure("miniBuild") {
            try CameraPage(scene: scene, camera: camera, viewport: bounds, backing: 2)
        }
        for i in 0..<60 {
            for detailed in [true, false] {
                autoreleasepool {
                    stats.measure(detailed ? "miniDirect" : "miniPage") {
                        cg.setFillColor(scene.paper)
                        cg.fill(bounds)
                        if detailed {
                            scene.draw(in: cg, camera: camera)
                        } else {
                            page.draw(in: cg, camera: camera)
                        }
                        cg.setStrokeColor(CGColor(gray: 0.2, alpha: 1))
                        cg.stroke(CGRect(x: i + 7, y: 14, width: 53, height: 32))
                    }
                }
            }
        }
    }

    private func interaction(_ file: MapFile, count: Int, stats: inout Samples) throws {
        let editor = stats.measure("editor") {
            EditorSession(document: MapDocument(file), options: AuthoringOptions())
        }
        let undo = UndoManager()
        undo.groupsByEvent = false
        editor.undo = undo
        let target = String(count - 1)
        try #require(editor.scene?.layout.index.visible.count == count)
        let surface = try DrawingSurface(editor, backing: 2)
        let scene = try #require(editor.scene)
        emit("size,\(count),\(Int(scene.bounds.width)),\(Int(scene.bounds.height)),\(editor.camera.scale)")
        try memory(count, "open")
        let frames = mode == "full" ? 60 : (count == 10_000 ? 2 : 5)
        for scale in ["fit", "actual"] {
            editor.fit()
            if scale == "actual" { editor.zoom(1 / editor.camera.scale) }
            editor.select(target, reveal: scale == "actual")
            stats.measure(scale + "Cold") { surface.draw() }
            for i in 0..<frames {
                autoreleasepool {
                    stats.measure(scale + "Pan") {
                        editor.pan(CGSize(width: 2, height: -3))
                        surface.draw()
                    }
                    stats.measure(scale + "Zoom") {
                        editor.zoom(i % 20 < 10 ? 1.035 : 1 / 1.035)
                        surface.draw()
                    }
                }
            }
        }
        for i in 0..<frames {
            let name = String((i * 37 + 1) % count)
            let point = try #require(editor.scene?.regions[name]).center
            _ = stats.measure("hit") { editor.scene?.hit(point) }
            _ = stats.measure("miss") { editor.scene?.hit(CGPoint(x: -100_000, y: -500_000)) }
            stats.measure("selection") { editor.select(name, reveal: true) }
            stats.measure("navigate") { editor.navigate(i.isMultiple(of: 2) ? .up : .down) }
        }
        let repeats = mode == "full" ? 30 : (count == 10_000 ? 1 : 3)
        for i in 0..<repeats {
            try autoreleasepool {
                editor.select(target, reveal: true)
                let before = editor.document.revision
                @MainActor func transaction(_ name: String, _ action: () -> Void) {
                    undo.beginUndoGrouping()
                    stats.measure(name, action)
                    undo.endUndoGrouping()
                }
                transaction("rename") {
                    editor.rename()
                    editor.commit("Wildflower \(i)")
                }
                try #require(editor.current?.title == "Wildflower \(i)")
                stats.measure("paintAfterEdit") { surface.draw() }
                transaction("move") { editor.move(by: CGSize(width: 1, height: -1)) }
                transaction("style") { editor.editSelection("Type") { $0.style.bold.toggle() } }
                transaction("newDraft") { editor.insert() }
                try #require(editor.draft != nil)
                transaction("commit") { editor.commit("Survey \(i)") }
                try #require(editor.document.file.map.ideas.count == count + 1)
                stats.measure("undo") {
                    undo.undo(); editor.synchronize()
                }
                try #require(editor.document.revision == before + 5)
                try #require(editor.scene?.layout.index.visible.count == count)
                try #require(editor.issue == nil)
                if mode != "full" { undo.removeAllActions() }
            }
        }
        try memory(count, "history")
        undo.removeAllActions()
    }
}
