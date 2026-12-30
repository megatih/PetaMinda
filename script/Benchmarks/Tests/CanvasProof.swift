import AppKit
import Foundation
import ImageIO
import MindaCore
import MindaFiles
import MindaGeometry
import MindaRender
import Testing
import UniformTypeIdentifiers
@testable import PetaMinda

/// Offline, opt-in release proof. Only numerical filenames are written.
/// The interchange reader and editor get no reference image data.
@MainActor enum CanvasProof {
    private struct Record: Codable {
        let path: String
        let render: String
        let ideas: Int
    }

    static func run() async throws {
        let env = ProcessInfo.processInfo.environment
        let input = URL(filePath: try #require(env["PM_CANVAS_INPUT"]), directoryHint: .isDirectory)
        let output = URL(filePath: try #require(env["PM_CANVAS_OUTPUT"]), directoryHint: .isDirectory)
        let fm = FileManager.default
        let sources = try fm.contentsOfDirectory(at: input, includingPropertiesForKeys: nil)
            .filter { ["imtx", "imx"].contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        try #require(!sources.isEmpty)
        try fm.createDirectory(
            at: output, withIntermediateDirectories: false,
            attributes: [.posixPermissions: 0o700])
        for name in ["gallery", "standard", "retina", "retina-proof"] {
            try fm.createDirectory(at: output.appending(path: name), withIntermediateDirectories: false)
        }
        var records = [Record]()
        for source in sources {
            let maps: [(String, Data)]
            let bytes = try Data(contentsOf: source)
            if source.pathExtension.lowercased() == "imtx" {
                guard case .catalog(let entries) = try ExchangeContent.read(bytes, type: .imtxTemplates)
                else { throw MapError.invalidFile }
                maps = entries.map { (source.lastPathComponent + "/" + $0.id, $0.data) }
            } else {
                maps = [(source.lastPathComponent, bytes)]
            }
            for (key, data) in maps {
                let serial = records.count + 1
                let name = String(format: "%03d.png", serial)
                let count = try await verify(data, output: output, name: name)
                records.append(Record(path: key, render: name, ideas: count))
                emit("canvas,\(serial),\(count)")
            }
        }
        try #require(!records.isEmpty)
        try JSONEncoder().encode(records).write(to: output.appending(path: "results.json"), options: .atomic)
        emit("Checked \(records.count) editable maps at preview size and two fitted viewport sizes.")
    }

    /// Use just the header dimensions for an additional comparison surface.
    private static func dimensions(_ data: Data?) -> CGSize? {
        guard let data,
            let source = CGImageSourceCreateWithData(
                data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let width = properties[kCGImagePropertyPixelWidth] as? Int,
            let height = properties[kCGImagePropertyPixelHeight] as? Int
        else { return nil }
        return CGSize(width: width, height: height)
    }

    private static func verify(_ bytes: Data, output: URL, name: String) async throws -> Int {
        var entries = try MapArchive.unpack(bytes)
        let surface = dimensions(entries.removeValue(forKey: "thumbnail.png"))
        let stripped = try MapArchive.pack(entries)
        guard case .map(let file) = try ExchangeContent.read(stripped, type: .imxMap) else {
            throw MapError.invalidFile
        }
        try #require(file.resources["thumbnail.png"] == nil)
        let preview = try MapPreview(file)
        let document = MapDocument(file)
        let editor = EditorSession(document: document, options: AuthoringOptions())
        let canvas = MapCanvas(editor: editor)
        let root = try #require(editor.scene?.layout.index.roots.first)
        let undo = UndoManager()
        undo.groupsByEvent = false
        editor.undo = undo
        editor.select(nil)
        let size = surface ?? preview.size
        let baseline = try await paint(canvas, size, camera: preview.camera)
        try baseline.write(to: output.appending(path: name), options: .atomic)
        let retinaCamera = Camera(
            scale: preview.camera.scale * 0.5,
            offset: CGPoint(x: preview.camera.offset.x * 0.5, y: preview.camera.offset.y * 0.5))
        let retina = try await paint(
            canvas, CGSize(width: size.width / 2, height: size.height / 2),
            camera: retinaCamera, backing: 2)
        try retina.write(to: output.appending(path: "retina-proof/" + name), options: .atomic)
        try await paint(canvas, preview.size, camera: preview.camera).write(
            to: output.appending(path: "gallery/" + name), options: .atomic)
        for (folder, size, scale) in [
            ("standard", CGSize(width: 740, height: 490), 1),
            ("retina", CGSize(width: 1280, height: 800), 2),
        ] {
            let fitted = try await paint(canvas, size, backing: scale)
            try fitted.write(to: output.appending(path: folder + "/" + name), options: .atomic)
        }
        editor.select(root)
        undo.beginUndoGrouping()
        editor.rename()
        editor.commit("Review · 編集")
        undo.endUndoGrouping()
        try #require(document.file.map.idea(root)?.title == "Review · 編集")
        try #require(undo.canUndo)
        editor.select(nil)
        let edited = try await paint(canvas, size, camera: preview.camera)
        try #require(edited != baseline)
        let saved = try MapDocument.package(document.file)
        let copy = try NativePackage.decode(saved)
        try #require(copy == document.file && copy.resources == file.resources)
        let reopened = EditorSession(document: MapDocument(copy), options: AuthoringOptions())
        reopened.select(nil)
        let reopenedCanvas = MapCanvas(editor: reopened)
        let reread = try await paint(reopenedCanvas, size, camera: preview.camera)
        try #require(reread == edited)
        undo.undo()
        editor.synchronize()
        editor.select(nil)
        try #require(document.file == file)
        let restored = try await paint(canvas, size, camera: preview.camera)
        try #require(restored == baseline)
        return file.map.ideas.count
    }

    private static func paint(
        _ canvas: MapCanvas, _ size: CGSize, camera: Camera? = nil,
        backing: Int = 1
    ) async throws -> Data {
        let editor = canvas.editor
        let scene = try #require(editor.scene)
        let pixels = size.applying(CGAffineTransform(scaleX: CGFloat(backing), y: CGFloat(backing)))
        guard (1...16384).contains(pixels.width), (1...16384).contains(pixels.height),
            pixels.width * pixels.height <= 12_000_000
        else { throw MapError.limitExceeded }
        canvas.frame = CGRect(origin: .zero, size: size)
        editor.resize(size)
        editor.fit()
        if let camera {
            editor.zoom(camera.scale / editor.camera.scale, around: .zero)
            editor.pan(
                CGSize(
                    width: camera.offset.x - editor.camera.offset.x,
                    height: camera.offset.y - editor.camera.offset.y))
            try #require(abs(editor.camera.scale - camera.scale) < 1e-8)
            try #require(editor.camera.offset.distance(to: camera.offset) < 1e-6)
        } else {
            try #require(canvas.bounds.contains(editor.camera.view(scene.bounds)))
        }
        canvas.refresh(scene: scene, camera: editor.camera, selection: editor.selection, draft: editor.draft)
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let cg = try #require(
            CGContext(
                data: nil, width: Int(pixels.width), height: Int(pixels.height),
                bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        cg.translateBy(x: 0, y: pixels.height)
        cg.scaleBy(x: CGFloat(backing), y: -CGFloat(backing))
        func draw() {
            let old = NSGraphicsContext.current
            defer { NSGraphicsContext.current = old }
            NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: true)
            canvas.draw(canvas.bounds)
            cg.flush()
        }
        draw()
        for _ in 0..<3 {
            guard let job = canvas.preparingPage else { break }
            await job.value
            draw()
        }
        try #require(canvas.preparingPage == nil)
        let result = try #require(cg.makeImage())
        return try MapImage.encode(result)
    }
}
