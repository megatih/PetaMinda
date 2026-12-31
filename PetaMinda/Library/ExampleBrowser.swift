import MindaExamples
import SwiftUI

struct ExampleBrowser: View {
    @Environment(\.newDocument) private var newDocument
    @Environment(\.dismissWindow) private var dismissWindow
    @State private var catalog: ExampleCatalog?
    @State private var issue: String?
    @State private var loadingError: String?
    @State private var picker = ExampleSelection()
    @State private var thumbnails = ExampleThumbnails()
    @State private var activityShown = false
    @State private var opening: String?
    @State private var columns: NavigationSplitViewVisibility = .all
    @FocusState private var searching: Bool

    var body: some View {
        let results = catalog.map(picker.results) ?? []
        let current = picker.current(results)
        NavigationSplitView(columnVisibility: $columns) {
            sidebar(results, current)
                .navigationSplitViewColumnWidth(min: 242, ideal: 300, max: 392)
        } detail: {
            if let current {
                ExampleDetail(topic: current, opening: opening != nil, guide: $activityShown) {
                    open(current)
                }.id(current.id)
            } else if let loadingError {
                ContentUnavailableView(
                    "Couldn’t Load Examples", systemImage: "exclamationmark.triangle",
                    description: Text(loadingError))
            } else if catalog != nil {
                ContentUnavailableView {
                    Label("No Matching Examples", systemImage: "magnifyingglass")
                } description: {
                    Text("Try a different search or clear one of the filters.")
                } actions: {
                    Button("Show All Examples") {
                        picker.reset()
                        columns = .all
                    }.accessibilityIdentifier("example-clear")
                }
            } else {
                ProgressView("Loading examples…")
            }
        }
        .frame(minWidth: 760, minHeight: 458)
        .disabled(opening != nil)
        .searchable(text: $picker.query, placement: .toolbar, prompt: "Search Examples")
        .searchFocused($searching)
        .focusedSceneValue(\.findExamples, $searching)
        .onSubmit(of: .search) { if let current { open(current) } }
        .onExitCommand {
            if activityShown {
                activityShown = false
            } else if !picker.query.isEmpty {
                picker.query = ""
            } else if opening != nil {
                opening = nil
            } else {
                dismissWindow()
            }
        }
        .onChange(of: current?.id) { _, _ in activityShown = false }
        .onChange(of: picker.scope) { _, _ in picker.id = nil }
        .task {
            guard catalog == nil else { return }
            do {
                let result = try await ExampleProof.catalog()
                try Task.checkCancellation()
                catalog = result
            } catch is CancellationError {} catch { loadingError = error.localizedDescription }
        }
        .task(id: opening) {
            guard let opening, let topic = catalog?.topics.first(where: { $0.id == opening }) else { return }
            defer { if self.opening == opening { self.opening = nil } }
            do {
                let file = try await ExampleProof.copy(topic)
                try Task.checkCancellation()
                guard self.opening == opening else { return }
                newDocument(MapDocument(file))
                dismissWindow(id: "welcome")
            } catch is CancellationError {} catch { issue = error.localizedDescription }
        }
        .onDisappear { opening = nil }
        .alert(
            "Couldn’t Open a Copy", isPresented: Binding(get: { issue != nil }, set: { if !$0 { issue = nil } })
        ) {
            Button("OK", role: .cancel) { issue = nil }
        } message: {
            Text(issue ?? "")
        }
    }

    private func filter(_ name: String, values: [String], selection: Binding<String?>) -> some View {
        Picker(name, selection: selection) {
            Text("Any").tag(String?.none)
            ForEach(Set(values).sorted(), id: \.self) { value in
                Text(value).tag(Optional(value))
            }
        }.pickerStyle(.menu)
    }

    private func open(_ topic: ExampleTopic) {
        guard opening == nil else { return }
        searching = false
        picker.id = topic.id
        opening = topic.id
    }

    private func sidebar(_ topics: [ExampleTopic], _ current: ExampleTopic?) -> some View {
        VStack(spacing: 4) {
            Picker("Collection", selection: $picker.scope) {
                Text("All Examples").tag(ExampleSelection.Scope.all)
                Text("Featured").tag(ExampleSelection.Scope.featured)
                Divider()
                Text("With Slides").tag(ExampleSelection.Scope.slides)
                Text("With Tasks").tag(ExampleSelection.Scope.schedule)
                Text("With Worksheets").tag(ExampleSelection.Scope.worksheets)
                Divider()
                ForEach(ExampleField.allCases) { field in
                    Text(field.title).tag(ExampleSelection.Scope.field(field))
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .controlSize(.large)
            .padding(.horizontal, 14).padding(.vertical, 6)
            .accessibilityIdentifier("example-filter")
            if let catalog {
                HStack {
                    Menu {
                        filter("Purpose", values: catalog.topics.map(\.use), selection: $picker.purpose)
                        filter(
                            "Workspace", values: ["Mind Map"] + catalog.topics.flatMap(\.views),
                            selection: $picker.workspace)
                        filter("Feature", values: catalog.topics.flatMap(\.features), selection: $picker.feature)
                    } label: {
                        Label(
                            picker.filterCount == 0 ? "Filter Examples" : "Filters (\(picker.filterCount))",
                            systemImage: "line.3.horizontal.decrease.circle")
                    }
                    .accessibilityIdentifier("example-features")
                    if picker.filterCount > 0 {
                        Button("Reset") { picker.clearFilters() }.buttonStyle(.link)
                    }
                }.padding(.horizontal, 14)
                if picker.filterCount > 0 {
                    Text(
                        [picker.purpose, picker.workspace, picker.feature].compactMap { $0 }.joined(
                            separator: " · ")
                    )
                    .font(.callout).foregroundStyle(.secondary).padding(.horizontal, 14)
                }
            }
            ScrollViewReader { proxy in
                List(selection: Binding<String?>(get: { current?.id }, set: { if let id = $0 { picker.id = id } }))
                {
                    ForEach(topics) { topic in
                        ExampleRow(topic: topic, worker: thumbnails)
                            .tag(topic.id)
                    }
                }.listStyle(.sidebar)
                    .accessibilityLabel("Example maps")
                    .contextMenu(forSelectionType: String.self) { ids in
                        if let topic = topics.first(where: { ids.contains($0.id) }) {
                            Button("Open a Copy") { open(topic) }
                        }
                    } primaryAction: { ids in
                        if let topic = topics.first(where: { ids.contains($0.id) }) { open(topic) }
                    }
                    .onChange(of: current?.id) { _, id in
                        if let id { proxy.scrollTo(id) }
                    }
                    .onChange(of: topics.map(\.id)) { _, _ in
                        if let id = current?.id { proxy.scrollTo(id) }
                    }
            }
            HStack(spacing: 10) {
                Text(topics.count == 1 ? "1 example" : "\(topics.count) examples")
                    .foregroundStyle(.secondary)
                if !picker.query.isEmpty {
                    Button("Clear Search") {
                        searching = false
                        picker.query = ""
                    }
                    .keyboardShortcut(.cancelAction)
                    .buttonStyle(.link)
                    .accessibilityIdentifier("example-clear-search")
                }
            }
            .font(.callout).padding(.bottom, 10)
        }
    }
}

private struct ExampleRow: View {
    let topic: ExampleTopic
    let worker: ExampleThumbnails
    @State private var thumbnail: CGImage?

    var body: some View {
        HStack(spacing: 11) {
            ZStack {
                if let thumbnail {
                    Image(decorative: thumbnail, scale: 2).resizable().scaledToFit()
                } else {
                    Image(systemName: "point.3.connected.trianglepath.dotted").foregroundStyle(.gray)
                }
            }
            .frame(width: 74, height: 48)
            .background(.white)
            .clipShape(.rect(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.black.opacity(0.10)))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(topic.title).font(.headline).lineLimit(2)
                Text(topic.field.title).font(.callout).lineLimit(1).foregroundStyle(.primary.opacity(0.78))
            }
            Spacer(minLength: 0)
        }.padding(.vertical, 5)
            .contentShape(.rect)
            .task(id: topic.id, priority: .utility) {
                guard thumbnail == nil else { return }
                let result = try? await worker.thumbnail(for: topic)
                if !Task.isCancelled { thumbnail = result }
            }
    }
}
