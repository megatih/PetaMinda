import MindaCore
import MindaFiles
import MindaRender
import SwiftUI

struct ExchangeView: View {
    let document: ExchangeDocument
    @Environment(\.newDocument) private var newDocument
    @Environment(\.dismissWindow) private var dismissWindow
    @State private var query = ""
    @State private var opened = false
    @State private var issue: String?

    var body: some View {
        switch document.contents {
        case .none: ProgressView("Reading map…")
        case .map(let file):
            ProgressView("Creating an editable copy…")
                .task {
                    guard !opened else { return }
                    opened = true
                    newDocument(MapDocument(file))
                    dismissWindow()
                }
        case .catalog(let entries):
            let results = entries.filter {
                query.isEmpty || $0.title.localizedStandardContains(query)
                    || $0.category.localizedStandardContains(query)
            }
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 225, maximum: 350), spacing: 22)], spacing: 24) {
                    ForEach(results) { entry in
                        Button {
                            Task {
                                do {
                                    let file = try await Self.read(entry.data)
                                    newDocument(MapDocument(file))
                                } catch is CancellationError {} catch { issue = error.localizedDescription }
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 7) {
                                CatalogPreview(entry: entry)
                                Text(entry.title).font(.headline)
                                Text(entry.category).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        .help("Create a new editable copy")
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

    @concurrent private static func preview(_ data: Data) async throws -> CGImage {
        let file = try IMXReader.read(data)
        return try MapScene(file).image(size: CGSize(width: 660, height: 440), padding: 20)
    }
}
