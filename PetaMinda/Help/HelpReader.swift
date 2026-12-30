import SwiftUI

extension FocusedValues {
    @Entry var findHelp: FocusState<Bool>.Binding?
}

struct HelpReader: View {
    private let book = HelpBook.standard
    @State private var location = HelpLocation()
    @State private var query = ""
    @State private var license: LocalLicense?
    @State private var hit: String?
    @State private var columns: NavigationSplitViewVisibility = .all
    @FocusState private var searching: Bool

    private var filtered: Bool { !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private func visit(_ id: String) {
        searching = false
        query = ""
        location.visit(id)
    }
    private var topics: some View {
        let results = book.matches(query)
        let selection = Binding<String?>(
            get: { filtered ? (hit ?? results.first?.id) : location.id },
            set: { value in
                guard let value else { return }
                if filtered { hit = value } else { location.visit(value) }
            })
        return List(selection: selection) {
            if filtered {
                Section("Results") {
                    ForEach(results) { row($0) }
                }
            } else {
                ForEach(HelpSection.allCases, id: \.self) { section in
                    Section(section.rawValue) {
                        ForEach(book.topics.filter { $0.section == section }) { row($0) }
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .overlay { if results.isEmpty { Text("No topics found").foregroundStyle(.secondary) } }
        .accessibilityLabel("Help topics")
        .navigationSplitViewColumnWidth(min: 176, ideal: 223, max: 318)
    }

    private func row(_ page: HelpTopic) -> some View {
        Label(page.title, systemImage: page.symbol).lineLimit(2).tag(page.id)
    }

    private var current: String? {
        if !filtered { return location.id }
        return hit ?? book.matches(query).first?.id
    }
    var body: some View {
        NavigationSplitView(columnVisibility: $columns) {
            topics
        } detail: {
            if let current, let page = book[current] {
                ScrollView {
                    article(page)
                }.id(page.id)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.background)
            } else {
                ContentUnavailableView.search(text: query)
            }
        }
        .frame(minWidth: 640, minHeight: 422)
        .searchable(text: $query, placement: .toolbar, prompt: "Search Help")
        .searchFocused($searching)
        .focusedSceneValue(\.findHelp, $searching)
        .onChange(of: query) { _, _ in hit = nil }
        .onSubmit(of: .search) { if let current { visit(current) } }
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button("Back", systemImage: "chevron.backward") {
                    if filtered { query = "" } else { location.back() }
                }.disabled(!filtered && !location.hasBack).help("Go back").accessibilityIdentifier("help-back")
                Button("Forward", systemImage: "chevron.forward") { location.forward() }
                    .disabled(filtered || !location.hasForward).help("Go forward")
                Button("Home", systemImage: "house") { visit("start") }.help("Go to the first topic")
            }
        }
        .sheet(item: $license) { source in LicenseReader(source: source).presentationSizing(.fitted) }
    }

    private func article(_ page: HelpTopic) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 9) {
                Label(page.section.rawValue, systemImage: page.symbol).font(.headline).foregroundStyle(.tint)
                Text(page.title).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("help-page-" + page.id)
                Text(page.summary).font(.title3).lineSpacing(2)
            }
            Divider()
            ForEach(page.parts.indices, id: \.self) { i in
                let part = page.parts[i]
                VStack(alignment: .leading, spacing: 4) {
                    Text(part.heading).font(.headline).accessibilityAddTraits(.isHeader)
                    Text(part.text).lineSpacing(3)
                }
            }
            if page.id == "credits" {
                ForEach(LocalLicense.allCases) { item in
                    Button(item.rawValue, systemImage: "doc.plaintext") { license = item }
                }
            }
            if page.id == "keys" {
                ForEach(book.topics.filter { !$0.keys.isEmpty }) { section in
                    keys(section, section.title)
                }
            } else if !page.keys.isEmpty {
                keys(page, "Keyboard shortcuts")
            }
            Divider()
            VStack(alignment: .leading, spacing: 10) {
                Text("Related topics").font(.headline).accessibilityAddTraits(.isHeader)
                ForEach(page.related, id: \.self) { id in
                    if let item = book[id] {
                        Button(item.title, systemImage: item.symbol) {
                            if filtered { location.visit(page.id) }
                            visit(item.id)
                        }.buttonStyle(.link).accessibilityIdentifier("related-" + id)
                    }
                }
            }
        }
        .textSelection(.enabled)
        .frame(maxWidth: 618, alignment: .leading)
        .padding(.horizontal, 28).padding(.vertical, 26)
        .frame(maxWidth: .infinity)
    }
    private func keys(_ topic: HelpTopic, _ title: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            ForEach(topic.keys) { key in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(key.action)
                    Spacer(minLength: 4)
                    Text(key.shortcut).font(.body.weight(.medium))
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(.quinary, in: .rect(cornerRadius: 5))
                        .accessibilityLabel(key.spoken)
                }.accessibilityElement(children: .combine)
            }
        }
    }
}

struct LicenseReader: View {
    let source: LocalLicense
    var credit: String? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(source.rawValue).font(.title2.bold())
            if let credit {
                Text(verbatim: credit).textSelection(.enabled)
                    .accessibilityLabel("Attribution. " + credit)
            }
            ScrollView {
                Text(verbatim: text).font(.body.monospaced()).textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
            }
            .background(.background, in: .rect(cornerRadius: 10))
            HStack {
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(minWidth: 545, idealWidth: 692, minHeight: 372, idealHeight: 510)
        .task {
            do { text = try source.text() } catch { text = error.localizedDescription }
        }
    }
}
