import AppKit
import Foundation
import MindaCore
import MindaGeometry
import MindaRender
import PDFKit

nonisolated struct PrintRequest: Equatable, Sendable {
    var drawing = DrawingChoices()
    var paper = PaperSettings()
    var perPage = 1

    @MainActor init(_ editor: EditorSession) {
        if let saved = editor.printChoices {
            self = saved
            return
        }
        self.init(defaultsFor: editor)
    }
    @MainActor init(defaultsFor editor: EditorSession) {
        drawing.deck = editor.document.file.map.presentations.decks.first { !$0.slides.isEmpty }?.id
        drawing.selectActive(editor)
    }

    func available(in file: MapFile) -> Bool {
        if drawing.workspace == .presentation {
            guard let id = drawing.deck, let deck = file.map.deck(id) else { return false }
            return !deck.slides.isEmpty
        }
        if let root = drawing.root { return file.map.idea(root) != nil }
        return true
    }
}

nonisolated struct PrintJob: Sendable {
    let request: PrintRequest
    let revision: Int
    let name: String
    let layout: PaperLayout
    let count: Int
    let pdf: Data

    @concurrent static func prepare(_ request: PrintRequest, file: MapFile, revision: Int) async throws -> Self {
        try Task.checkCancellation()
        let book: PaperBook
        let source = request.drawing
        if source.workspace == .presentation {
            guard let id = source.deck, let deck = file.map.deck(id) else { throw PresentationError.unknownDeck }
            book = try PaperBook(file: file, deck: deck, perPage: request.perPage, settings: request.paper)
        } else {
            book = try PaperBook(source.drawing(file), settings: request.paper)
        }
        let data = try book.pdf()
        try Task.checkCancellation()
        return PrintJob(
            request: request, revision: revision, name: MapOutput.safeTitle(file.map.title),
            layout: book.layout, count: book.count, pdf: data)
    }

    @concurrent func subset(_ range: String) async throws -> Data {
        try Task.checkCancellation()
        let selected = try PrintPages.select(range, total: count)
        if selected.count == count { return pdf }
        guard let doc = PDFDocument(data: pdf), doc.pageCount == count else { throw PaperError.printer }
        for index in (0..<count).reversed() where !selected.contains(index) {
            try Task.checkCancellation()
            doc.removePage(at: index)
        }
        guard let partial = doc.dataRepresentation() else { throw PaperError.printer }
        return partial
    }

    @MainActor func save(to url: URL, pages: String, editor: EditorSession) async throws {
        guard
            MapOutput.valid(
                url, suffix: "pdf", source: editor.sourceURL, importedFrom: editor.document.importedFrom)
        else { throw LocalIssue.overwrite }
        let data = try await subset(pages)
        guard revision == editor.document.revision else { throw LocalIssue.stale }
        try await LocalFiles.write(data, to: url)
        editor.printChoices = request
    }

    @MainActor func present(in window: NSWindow, pages: String, editor: EditorSession) async throws -> Bool {
        let data = try await subset(pages)
        try Task.checkCancellation()
        guard revision == editor.document.revision else { throw LocalIssue.stale }
        guard window.isVisible, window.attachedSheet == nil, NSApp.keyWindow === window else {
            throw CancellationError()
        }
        guard let doc = PDFDocument(data: data) else { throw PaperError.printer }
        let info = NSPrintInfo()
        info.paperSize = layout.size
        info.orientation = layout.size.width > layout.size.height ? .landscape : .portrait
        guard let op = doc.printOperation(for: info, scalingMode: .pageScaleDownToFit, autoRotate: true)
        else { throw PaperError.printer }
        op.jobTitle = name
        op.showsPrintPanel = true
        op.showsProgressPanel = true
        editor.printChoices = request
        let success = await PrintCallback().run(op, in: window)
        withExtendedLifetime(doc) {}
        return success
    }
}

private final class PrintCallback: NSObject {
    private var callback: CheckedContinuation<Bool, Never>?
    func run(_ operation: NSPrintOperation, in window: NSWindow) async -> Bool {
        let result = await withCheckedContinuation { completion in
            callback = completion
            operation.runModal(
                for: window, delegate: self, didRun: #selector(finished(_:success:context:)), contextInfo: nil)
        }
        withExtendedLifetime(self) {}
        return result
    }
    @objc private func finished(_ operation: NSPrintOperation, success: Bool, context: UnsafeMutableRawPointer?) {
        callback?.resume(returning: success)
        callback = nil
    }
}

extension EditorSession {
    var canPrint: Bool {
        draft == nil && contentTool == nil && !exportingMap && !printSetup && !quickPrinting && sketch == nil
            && table == nil
    }
    func quickPrint() {
        guard canPrint, let window = NSApp.keyWindow else { return }
        let request = PrintRequest(self)
        guard request.available(in: document.file) else { printSetup = true; return }
        quickPrinting = true
        Task {
            defer { quickPrinting = false }
            do {
                let job = try await PrintJob.prepare(request, file: document.file, revision: document.revision)
                _ = try await job.present(in: window, pages: "", editor: self)
            } catch is CancellationError {} catch { issue = error.localizedDescription }
        }
    }
}
