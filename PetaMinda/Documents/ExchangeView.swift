import MindaCore
import MindaFiles
import MindaRender
import SwiftUI

struct ExchangeView: View {
    let document: ExchangeDocument
    @Environment(\.newDocument) private var newDocument
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.documentConfiguration) private var configuration
    @State private var query = ""
    @State private var opened = false
    @State private var issue: String?

    var body: some View {
        let source = configuration?.fileURL
        switch document.contents {
        case .none: ProgressView("Reading map…")
        case .locked(let data):
            UnlockView(archive: true) { value in
                let copy = try await MapSnapshot.open(data, password: value)
                try Task.checkCancellation()
                guard !opened else { return }
                opened = true
                newDocument(MapDocument(copy.file, importedFrom: source, key: copy.key))
                dismissWindow()
            }
        case .map(let file):
            ProgressView("Creating an editable copy…")
                .task {
                    guard !opened else { return }
                    opened = true
                    newDocument(MapDocument(file, importedFrom: source))
                    dismissWindow()
                }
        case .catalog(let entries):
            let results = entries.filter {
                query.isEmpty || $0.title.localizedStandardContains(query)
                    || $0.category.localizedStandardContains(query)
                    || $0.subcategory.localizedStandardContains(query)
                    || $0.summary.localizedStandardContains(query)
            }
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 225, maximum: 350), spacing: 22)], spacing: 24) {
                    ForEach(results) { entry in
                        Button {
                            Task {
                                do {
                                    let file = try await Self.read(entry.data)
                                    newDocument(MapDocument(file, importedFrom: source))
                                } catch is CancellationError {} catch { issue = error.localizedDescription }
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 7) {
                                CatalogPreview(entry: entry)
                                Text(entry.title).font(.headline)
                                Text(
                                    [entry.category, entry.subcategory].filter { !$0.isEmpty }.joined(
                                        separator: " · ")
                                ).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        .help(entry.summary.isEmpty ? "Create a new editable copy" : entry.summary)
                        .accessibilityLabel("New map from \(entry.title)")
                    }
                }.padding(24)
            }
            .frame(minWidth: 450, minHeight: 340)
            .background(.background.secondary)
            .searchable(text: $query, prompt: "Search templates")
            .navigationSubtitle("\(entries.count) templates")
            .overlay { if results.isEmpty { ContentUnavailableView.search(text: query) } }
            .alert(
                "Couldn’t import the template",
                isPresented: Binding(get: { issue != nil }, set: { if !$0 { issue = nil } })
            ) {
                Button("OK", role: .cancel) { issue = nil }
            } message: {
                Text(issue ?? "")
            }
        }
    }

    @concurrent private static func read(_ data: Data) async throws -> MapFile { try IMXReader.read(data) }
}

struct CatalogPreview: View {
    let entry: TemplateEntry
    @State private var picture: CGImage?
    @State private var failed = false

    var body: some View {
        Color.white.aspectRatio(1.5, contentMode: .fit)
            .overlay {
                if let picture {
                    Image(decorative: picture, scale: 2)
                        .resizable().scaledToFit()
                } else if failed {
                    Image(systemName: "exclamationmark.triangle").foregroundStyle(.orange)
                } else {
                    ProgressView().controlSize(.small)
                }
            }
            .clipShape(.rect(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.quaternary))
            .task(id: entry.id) {
                do { picture = try await Self.preview(entry.data) } catch is CancellationError {} catch {
                    failed = true
                }
            }
    }

    @concurrent static func preview(_ data: Data) async throws -> CGImage {
        let file = try IMXReader.read(data)
        return try MapPreview(file).image()
    }
}
