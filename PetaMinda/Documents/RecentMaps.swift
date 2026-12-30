import SwiftUI

struct RecentMaps: View {
    @State private var history: RecentHistory
    @State private var selection: URL?
    @State private var search = ""
    @State private var removing: URL?
    @State private var clearing = false
    @State private var opening = false
    @State private var issue: String?
    @Environment(\.openDocument) private var openDocument
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.scenePhase) private var phase

    init(history: RecentHistory = RecentHistory()) {
        _history = State(initialValue: history)
    }
    private var results: [URL] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return history.files.filter {
            query.isEmpty || $0.lastPathComponent.localizedStandardContains(query)
                || $0.deletingLastPathComponent().lastPathComponent.localizedStandardContains(query)
        }
    }
    private var listing: some View {
        List(results, id: \.self, selection: $selection) { url in
            HStack(spacing: 12) {
                Image(systemName: url.pathExtension.lowercased() == "imtx" ? "books.vertical" : "doc")
                    .font(.title2).frame(width: 30).foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(url.lastPathComponent).font(.headline)
                    Text(url.deletingLastPathComponent().path(percentEncoded: false)).foregroundStyle(.secondary)
                }.lineLimit(1).truncationMode(.middle)
            }.padding(.vertical, 4).frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("recent-" + url.lastPathComponent)
        }
        .contextMenu(forSelectionType: URL.self) { ids in
            if let url = ids.first {
                Button("Open") { open(url) }
                Button("Remove from Recents…") { removing = url }
            }
        } primaryAction: { ids in
            if let url = ids.first { open(url) }
        }
        .overlay {
            if history.files.isEmpty {
                ContentUnavailableView(
                    "No Recent Maps", systemImage: "clock",
                    description: Text("Open a map or save a new one to find it here."))
            } else if results.isEmpty {
                ContentUnavailableView.search(text: search)
            }
        }
    }
    private var actions: some View {
        HStack {
            Button("Clear Menu…") { clearing = true }.disabled(history.files.isEmpty)
            if let selection {
                Button("Remove…") { removing = selection }.help("Remove the selected map from recents")
            }
            Spacer()
            if opening { ProgressView().controlSize(.small) }
            Button("Open Other…") { ImportPanel.choose(openDocument, allowNative: true) { dismissWindow() } }
            Button("Open") { if let selection { open(selection) } }
                .keyboardShortcut(.defaultAction).disabled(selection == nil)
        }.padding(14)
    }
    var body: some View {
        VStack(spacing: 0) {
            listing
            Divider()
            actions
        }
        .disabled(opening).frame(minWidth: 490, minHeight: 310)
        .toolbar {
            Button("Refresh", systemImage: "arrow.clockwise") { history.refresh() }.help("Refresh the list")
        }
        .searchable(text: $search, prompt: "Name or folder")
        .onChange(of: results, initial: true) { _, urls in
            if !urls.contains(where: { $0 == selection }) { selection = urls.first }
        }
        .onChange(of: phase, initial: true) { _, value in
            if value == .active, removing == nil, !clearing { history.refresh() }
        }
        .confirmationDialog(
            "Remove this map from Recents?",
            isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
            titleVisibility: .visible, presenting: removing
        ) { url in
            Button("Remove") { do { try history.remove(url) } catch { issue = error.localizedDescription } }
        } message: { url in
            Text("“\(url.lastPathComponent)” will stay on disk.")
        }
        .confirmationDialog("Clear all recent maps?", isPresented: $clearing, titleVisibility: .visible) {
            Button("Clear Recents", role: .destructive) {
                do { try history.clear() } catch { issue = error.localizedDescription }
            }
        } message: {
            Text(
                "This clears PetaMinda’s entire Open Recent menu, including hidden search results. The files stay on disk."
            )
        }
        .alert(
            "Couldn’t complete the action",
            isPresented: Binding(get: { issue != nil }, set: { if !$0 { issue = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(issue ?? "")
        }
    }
    private func open(_ url: URL) {
        guard !opening else { return }
        opening = true
        Task {
            defer { opening = false }
            do {
                try await openDocument(at: url)
                dismissWindow()
            } catch is CancellationError {} catch { issue = error.localizedDescription }
        }
    }
}
