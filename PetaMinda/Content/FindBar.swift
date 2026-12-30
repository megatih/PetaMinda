import SwiftUI
import MindaCore

struct FindBar: View {
    let editor: EditorSession
    @Bindable var state: FindState
    @State private var options = false
    @FocusState private var focused: Bool
    private var position: Int? { state.hits.firstIndex { $0.id == editor.primary } }
    private var status: String {
        if state.completed != editor.findRequest { return "…" }
        if state.query.isEmpty { return "" }
        if let position { return "\(position+1) of \(state.hits.count)" }
        return String(state.hits.count)
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Button(
                    "Find Options",
                    systemImage: state.query.rules.isEmpty
                        ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill"
                ) {
                    options.toggle()
                }.accessibilityIdentifier("find-options").help("Search fields, options and saved filters")
                    .labelStyle(.iconOnly).buttonStyle(.borderless)
                    .popover(isPresented: $options, arrowEdge: .bottom) {
                        FilterOptions(editor: editor, state: state)
                    }
                HStack(spacing: 4) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Find in Map", text: $state.query.text)
                        .textFieldStyle(.plain).focused($focused)
                        .accessibilityIdentifier("map-find")
                        .onSubmit {
                            editor.stepHit(1); focused = true
                        }
                        .onExitCommand { editor.closeFind() }
                    if !state.query.isEmpty {
                        Menu {
                            Button("Select All Matches") { editor.selectMatches() }
                            Divider()
                            ForEach(state.hits.prefix(100)) { hit in
                                Button("\(hit.field.title) · \(String(hit.text.prefix(60)))") {
                                    editor.visitMatches([hit.id])
                                }
                            }
                        } label: {
                            Text(status).monospacedDigit()
                        }
                        .accessibilityLabel("Find Results, \(status)")
                        .disabled(state.hits.isEmpty || state.result != editor.findRequest)
                        .menuStyle(.borderlessButton).fixedSize()
                        Button("Clear", systemImage: "xmark.circle.fill") {
                            state.query.text = ""; focused = true
                        }
                        .buttonStyle(.plain).foregroundStyle(.secondary).labelStyle(.iconOnly)
                        .disabled(state.query.text.isEmpty)
                    }
                }.padding(6).background(.background, in: RoundedRectangle(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6).stroke(
                            focused ? Color.accentColor : Color.secondary.opacity(0.25), lineWidth: focused ? 2 : 1
                        ))
                ControlGroup {
                    Button("Previous", systemImage: "chevron.up") { editor.stepHit(-1) }.help("Previous match")
                    Button("Next", systemImage: "chevron.down") { editor.stepHit(1) }.help("Next match")
                }.labelStyle(.iconOnly).fixedSize().disabled(
                    state.hits.isEmpty || state.result != editor.findRequest)
                Button(
                    "Filter Map",
                    systemImage: state.filtered
                        ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease"
                ) {
                    editor.setFiltered(!state.filtered)
                }.labelStyle(.iconOnly).tint(state.filtered ? .accentColor : nil)
                    .accessibilityIdentifier("filter-results")
                    .accessibilityValue(state.filtered ? "On" : "Off")
                    .disabled(
                        !state.filtered
                            && (state.query.isEmpty || state.result != editor.findRequest || state.hits.isEmpty)
                    )
                    .help(state.filtered ? "Show all ideas" : "Filter the map")
                Button("Done") { editor.closeFind() }.accessibilityIdentifier("close-find")
            }
            if let error = state.error {
                Label(error, systemImage: "exclamationmark.triangle").frame(
                    maxWidth: .infinity, alignment: .leading)
            } else if !state.query.isEmpty, state.completed == editor.findRequest, state.hits.isEmpty {
                Text("No matching ideas").foregroundStyle(.secondary).frame(
                    maxWidth: .infinity, alignment: .leading)
            } else if !state.query.rules.isEmpty || state.filtered || state.query.field != .all
                || state.query.regex || state.query.wholeWord || state.query.matchCase
            {
                HStack {
                    Text(summary).lineLimit(2)
                    Spacer()
                    Button("Reset Options") {
                        state.query = MapSearch(state.query.text)
                        editor.setFiltered(false)
                    }.buttonStyle(.link)
                }.foregroundStyle(.secondary).font(.callout)
            }
            if state.replacing {
                HStack {
                    TextField("Replace in Titles", text: $state.replacement)
                        .accessibilityIdentifier("map-replace")
                    Button("Replace") { editor.replaceTitles(all: false) }
                        .disabled(!editor.canReplace || position == nil)
                    Button("Replace All") { editor.replaceTitles(all: true) }
                        .disabled(!editor.canReplace).accessibilityIdentifier("replace-titles")
                }
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .background(.bar)
        .onChange(of: state.focus, initial: true) { _, _ in focused = true }
        .task(id: editor.findRequest) {
            do { try await Task.sleep(for: .milliseconds(115)) } catch { return }
            await editor.findNow()
        }
    }

    private var summary: String {
        let query = state.query
        var parts = [query.field.title]
        if state.filtered { parts.append(query.mode.title) }
        if query.matchCase { parts.append("Match case") }
        if query.regex { parts.append("Regex") }
        if query.wholeWord { parts.append("Whole words") }
        if !query.rules.isEmpty { parts.append("\(query.rules.count) \(query.rules.count == 1 ? "rule":"rules")") }
        return parts.joined(separator: " · ")
    }
}

private struct FilterOptions: View {
    let editor: EditorSession
    @Bindable var state: FindState
    @State private var name = ""
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Find Options").font(.headline)
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            Picker("Search", selection: $state.query.field) {
                ForEach(SearchField.allCases, id: \.self) { Text($0.title).tag($0) }
            }.disabled(state.replacing)
            HStack(spacing: 18) {
                Toggle("Match case", isOn: $state.query.matchCase)
                Toggle("Whole words", isOn: $state.query.wholeWord).disabled(state.replacing)
                Toggle("Regular expression", isOn: $state.query.regex).disabled(state.replacing)
            }
            Toggle("Replace in titles", isOn: $state.replacing).onChange(of: state.replacing) { _, on in
                if on { state.query.field = .title; state.query.regex = false; state.query.wholeWord = false }
            }
            Divider()
            HStack {
                Picker("Match", selection: $state.query.matchAny) {
                    Text("All rules").tag(false)
                    Text("Any rule").tag(true)
                }.pickerStyle(.segmented).fixedSize()
                Spacer()
                Button("Add Rule", systemImage: "plus") { state.query.rules.append(SearchRule(.title, .present)) }
                    .disabled(state.query.rules.count >= 32).accessibilityIdentifier("add-filter-rule")
            }
            if !state.query.rules.isEmpty {
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach($state.query.rules) { $rule in
                            HStack {
                                Picker("Field", selection: $rule.field) {
                                    ForEach(SearchField.allCases, id: \.self) { Text($0.title).tag($0) }
                                }.labelsHidden().frame(width: 115)
                                Picker("Condition", selection: $rule.operation) {
                                    ForEach(
                                        SearchOperation.allCases.filter { !$0.ordered || rule.field.comparable },
                                        id: \.self
                                    ) { Text($0.title).tag($0) }
                                }.labelsHidden().frame(width: 120)
                                    .onChange(of: rule.field) { _, field in
                                        if !field.comparable && rule.operation.ordered {
                                            rule.operation = .contains
                                        }
                                    }
                                if rule.operation == .absent || rule.operation == .present {
                                    Spacer()
                                } else {
                                    TextField(rule.field.dateField ? "YYYY-MM-DD" : "Value", text: $rule.value)
                                }
                                Button("Remove Rule", systemImage: "minus.circle") {
                                    state.query.rules.removeAll { $0.id == rule.id }
                                }.labelStyle(.iconOnly).buttonStyle(.borderless)
                            }
                        }
                    }.padding(3)
                }.frame(height: min(146, CGFloat(state.query.rules.count) * 34))
            }
            Picker("Filter map", selection: $state.query.mode) {
                ForEach(FilterMode.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            Divider()
            HStack {
                TextField("Name this search", text: $name)
                Button("Save") {
                    editor.saveFilter(name); name = ""
                }
                .disabled(
                    name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || state.query.isEmpty
                        || state.result != editor.findRequest)
                Menu("Saved") {
                    let filters = editor.document.file.map.savedFilters
                    ForEach(filters) { preset in
                        Button(preset.name) {
                            state.replacing = false; state.query = preset.search
                        }
                    }
                    Divider()
                    Menu("Delete") {
                        ForEach(filters) { preset in
                            Button(preset.name, role: .destructive) { editor.deleteFilter(preset.id) }
                        }
                    }
                }.fixedSize().disabled(editor.document.file.map.savedFilters.isEmpty)
            }
        }.padding(18).frame(width: 475)
    }
}

extension SearchField {
    var title: String {
        switch self {
        case .all: "Everything"
        case .title: "Titles"
        case .web: "Web links"
        case .email: "Email"
        case .startDate: "Start Date"
        case .dueDate: "Finish Date"
        default: rawValue.capitalized
        }
    }
}
extension SearchOperation {
    var title: String {
        switch self {
        case .contains: "contains"
        case .startsWith: "starts with"
        case .equals: "equals"
        case .notEqual: "doesn’t equal"
        case .present: "is present"
        case .atMost: "at most"
        case .atLeast: "at least"
        case .absent: "is absent"
        }
    }
}
extension FilterMode {
    var title: String {
        switch self {
        case .showParents: "Show matches and ancestors"
        case .showChildren: "Show matches and descendants"
        case .hideParents: "Hide matches and ancestors"
        case .hideChildren: "Hide matches and descendants"
        }
    }
}
