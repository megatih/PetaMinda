import AppKit
import CoreGraphics
import MindaCore
import MindaGeometry
import SwiftUI
import UniformTypeIdentifiers

struct PrintSheet: View {
    let editor: EditorSession
    @Environment(\.dismiss) private var dismiss
    @State private var request: PrintRequest
    @State private var job: PrintJob?
    @State private var preview: CGPDFDocument?
    @State private var problem: String?
    @State private var page = 0
    @State private var range = ""
    @State private var zoom: CGFloat = 1
    @State private var guides = false
    @State private var busy = false
    @State private var unavailable = false

    init(editor: EditorSession) {
        self.editor = editor
        var request = PrintRequest(editor)
        if !request.available(in: editor.document.file) {
            request.drawing = DrawingChoices()
            _unavailable = State(initialValue: true)
        }
        request.drawing.deck =
            editor.document.file.map.presentations.decks.first { deck in
                deck.id == request.drawing.deck && !deck.slides.isEmpty
            }?.id ?? editor.document.file.map.presentations.decks.first { !$0.slides.isEmpty }?.id
        _request = State(initialValue: request)
    }

    private var ready: PrintJob? {
        guard let job, job.request == request, job.revision == editor.document.revision else { return nil }
        return job
    }
    private var valid: Bool {
        guard let job = ready else { return false }
        return (try? PrintPages.select(range, total: job.count)) != nil
    }
    private struct Generation: Equatable {
        let request: PrintRequest
        let revision: Int
    }

    var body: some View {
        let trigger = Generation(request: request, revision: editor.document.revision)
        VStack(spacing: 0) {
            HStack {
                Text("Print Preview").font(.title3.bold())
                Spacer()
                if let job = ready {
                    Text("\(Int(job.layout.size.width)) × \(Int(job.layout.size.height)) pt")
                        .monospacedDigit().foregroundStyle(.secondary)
                }
            }.padding(.horizontal, 20).frame(height: 48)
            Divider()
            HStack(spacing: 0) {
                ZStack {
                    if let ready, let preview {
                        PrintPreview(job: ready, document: preview, page: $page, zoom: $zoom, guides: $guides)
                    } else if let problem {
                        ContentUnavailableView(
                            "Can’t Preview", systemImage: "doc.viewfinder", description: Text(problem))
                    } else {
                        ProgressView("Preparing pages…")
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
                Divider()
                PaperControls(
                    catalog: DrawingCatalog(editor, including: request.drawing.root), request: $request,
                    range: $range, total: ready?.count, rangeValid: valid
                )
                .frame(width: 342)
            }.disabled(busy)
            Divider()
            if editor.document.hasPassword { UnprotectedCopyNotice().padding(.top, 10) }
            if unavailable {
                Text("The previous print selection is unavailable. Check the range before printing.")
                    .foregroundStyle(.secondary).padding(.top, 10)
            }
            if ready != nil, let problem {
                Text(problem).foregroundStyle(.red).padding(.top, 10).textSelection(.enabled)
            }
            HStack {
                Button("Reset") {
                    request = PrintRequest(defaultsFor: editor); range = ""; page = 0; zoom = 1; guides = false;
                    unavailable = false
                }
                Spacer()
                if busy { ProgressView().controlSize(.small) }
                Button("Save as PDF…") { perform(save: true) }.disabled(!valid)
                    .accessibilityIdentifier("paper-pdf")
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Print…") { perform(save: false) }.keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("paper-print").disabled(!valid)
            }.disabled(busy).padding(16)
        }
        .frame(minWidth: 720, idealWidth: 928, maxWidth: 1500, minHeight: 440, idealHeight: 610, maxHeight: 1200)
        .interactiveDismissDisabled(busy)
        .task(id: trigger) {
            problem = nil
            do {
                try await Task.sleep(for: .milliseconds(160))
                let job = try await PrintJob.prepare(
                    trigger.request, file: editor.document.file, revision: trigger.revision)
                try Task.checkCancellation()
                guard let provider = CGDataProvider(data: job.pdf as CFData),
                    let preview = CGPDFDocument(provider),
                    preview.numberOfPages == job.count
                else { throw PaperError.printer }
                page = min(page, job.count - 1)
                self.preview = preview
                self.job = job
            } catch is CancellationError {} catch {
                if !Task.isCancelled { problem = error.localizedDescription }
            }
        }
    }

    private func perform(save: Bool) {
        guard let job = ready, !busy, valid else { return }
        busy = true
        problem = nil
        Task {
            defer { busy = false }
            do {
                if save {
                    guard let url = await LocalFiles.destination(name: job.name + ".pdf", types: [.pdf]) else {
                        return
                    }
                    try await job.save(to: url, pages: range, editor: editor)
                    dismiss()
                } else if let window = NSApp.keyWindow,
                    try await job.present(in: window, pages: range, editor: editor)
                {
                    dismiss()
                }
            } catch is CancellationError {} catch { problem = error.localizedDescription }
        }
    }
}
