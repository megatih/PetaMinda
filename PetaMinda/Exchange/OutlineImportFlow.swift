import AppKit
import MindaCore
import MindaFiles
import MindaRender
import SwiftUI
import UniformTypeIdentifiers

nonisolated struct PreparedImport: Sendable {
    let transfer: OutlineImport
    let image: CGImage

    @concurrent static func load(_ url: URL) async throws -> PreparedImport {
        let bytes = try await LocalFiles.read(url, limit: MapArchive.maximumSize)
        let title = url.deletingPathExtension().lastPathComponent
        let result = try OutlineReader.read(bytes, pathExtension: url.pathExtension, title: title)
        let image = try MapScene(result.file).image(size: CGSize(width: 960, height: 460), padding: 28)
        try Task.checkCancellation()
        return PreparedImport(transfer: result, image: image)
    }
}

extension FocusedValues {
    @Entry var importOutline: Binding<Bool>?
}

struct OutlineImportFlow: ViewModifier {
    private struct Selection: Identifiable { let id = UUID(); let url: URL }
    @Environment(\.newDocument) private var newDocument
    @State private var selected: Selection?
    @Binding var choosing: Bool
    var complete: () -> Void = {}

    private static let types: [UTType] = {
        var result = [UTType]()
        for ext in OutlineFormat.allCases.flatMap(\.extensions) {
            let candidates = UTType.types(tag: ext, tagClass: .filenameExtension, conformingTo: nil)
            for type in candidates where !result.contains(type) { result.append(type) }
            if let type = UTType(filenameExtension: ext), !result.contains(type) { result.append(type) }
        }
        return result
    }()
    func body(content: Content) -> some View {
        content
            .focusedSceneValue(\.importOutline, $choosing)
            .fileImporter(isPresented: $choosing, allowedContentTypes: Self.types) { response in
                switch response {
                case .success(let url): selected = Selection(url: url)
                case .failure(let error):
                    if (error as? CocoaError)?.code != .userCancelled { NSApp.presentError(error) }
                }
            }
            .sheet(item: $selected) { choice in
                OutlineImportSheet(url: choice.url) { file in
                    selected = nil
                    let url = choice.url
                    newDocument(MapDocument(file, importedFrom: url))
                    complete()
                }
            }
    }
}

private struct OutlineImportSheet: View {
    let url: URL
    let accept: (MapFile) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var prepared: PreparedImport?
    @State private var issue: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Import an Editable Copy").font(.headline)
            if let prepared {
                let result = prepared.transfer
                Image(decorative: prepared.image, scale: 2).resizable().scaledToFit()
                    .clipShape(.rect(cornerRadius: 8)).overlay(
                        RoundedRectangle(cornerRadius: 8).strokeBorder(.quaternary))
                HStack {
                    Text(result.file.map.title).font(.title3.bold()).lineLimit(2)
                    Spacer()
                    Text("\(result.file.map.ideas.count) ideas").monospacedDigit().foregroundStyle(.secondary)
                }
                Text("\(result.format.rawValue) · \(url.lastPathComponent)").foregroundStyle(.secondary).lineLimit(
                    2)
                if !result.notices.isEmpty { DisclosureList(notices: result.notices) }
            } else if let issue {
                ContentUnavailableView(
                    "Couldn’t Import This File", systemImage: "doc.badge.ellipsis", description: Text(issue)
                )
                .frame(height: 204)
            } else {
                ProgressView("Reading \(url.lastPathComponent)…").frame(maxWidth: .infinity, minHeight: 184)
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Import") { if let prepared { accept(prepared.transfer.file) } }
                    .keyboardShortcut(.defaultAction).disabled(prepared == nil).accessibilityIdentifier(
                        "open-outline-copy")
            }
        }.padding(20).frame(width: 520)
            .task(id: url) {
                do { prepared = try await PreparedImport.load(url) } catch is CancellationError {} catch {
                    if !Task.isCancelled { issue = error.localizedDescription }
                }
            }
    }
}
