import MindaCore
import SwiftUI

struct DesignSheet: View {
    let editor: EditorSession
    let session: DesignSession
    @State private var store: DesignStore
    @State private var values: DesignValues
    @State private var part: DesignPart?
    @State private var selected: String?
    @State private var query = ""
    @State private var favorites = false
    @State private var preview: DesignPreview?
    @State private var failed: String?
    @State private var issue: String?
    @State private var large = false
    @State private var saving: DesignSave?
    @State private var removing: DesignItem?
    @State private var reset = false
    @Environment(\.dismiss) private var dismiss

    init(editor: EditorSession, session: DesignSession, store: DesignStore = DesignStore()) {
        self.editor = editor
        self.session = session
        _store = State(initialValue: store)
        _values = State(initialValue: session.initial)
    }

    private var item: DesignItem? { store.book.lookup(selected) }
    private var ready: Bool { preview?.values == values && !values.included.isEmpty && failed == nil }
    private var records: [DesignItem] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return store.book.items(part).filter { option in
            (!favorites || store.book.favorites.contains(option.id))
                && (query.isEmpty || option.name.localizedStandardContains(query))
        }
    }

    var body: some View {
        layout
            .sheet(item: $saving) { request in
                SaveDesignSheet(store: store, request: request) { id in
                    query = ""
                    favorites = false
                    selected = id
                    if let item = store.book.lookup(id) { choose(item) }
                }
            }
            .confirmationDialog(
                "Remove this design?",
                isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                titleVisibility: .visible, presenting: removing
            ) { item in
                Button("Remove", role: .destructive) {
                    update {
                        try store.remove(item.id); selected = nil
                    }
                }
            } message: { item in
                Text("“\(item.name)” will be removed. Saved maps keep their appearance.")
            }
            .confirmationDialog("Reset the entire design library?", isPresented: $reset, titleVisibility: .visible)
        {
            Button("Reset Library", role: .destructive) {
                update {
                    try store.reset(); selected = nil; favorites = false
                }
            }
        } message: {
            Text("All custom themes, saved components and favorites will be removed. This can’t be undone.")
        }
            .alert(
                "Couldn’t complete the change",
                isPresented: Binding(get: { issue != nil }, set: { if !$0 { issue = nil } })
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(issue ?? "")
            }
    }

    private var layout: some View {
        VStack(spacing: 0) {
            HStack {
                Label("Map Design", systemImage: "paintpalette").font(.headline)
                Spacer()
                Picker("Category", selection: $part) {
                    Text("Themes").tag(DesignPart?.none)
                    ForEach(DesignPart.allCases) { part in Text(part.rawValue).tag(Optional(part)) }
                }.labelsHidden().pickerStyle(.segmented).fixedSize()
                Spacer()
                Menu("Library Options", systemImage: "ellipsis.circle") {
                    if let last = store.book.lookup(store.book.last) {
                        Button("Use Last Theme (\(last.name))") { show(last) }
                    }
                    if let first = store.book.lookup(store.book.initial) {
                        Button("Use Default (\(first.name))") { show(first) }
                    }
                    Button("Restore Standard New Maps") { update { try store.setDefault(nil) } }.disabled(
                        store.book.initial == nil)
                    Divider()
                    Button("Reset Design Library…", role: .destructive) { reset = true }
                }.labelStyle(.iconOnly).fixedSize().menuIndicator(.hidden).menuStyle(.borderlessButton)
            }.padding(.horizontal, 18).frame(height: 50)
            Divider()
            HStack(spacing: 0) {
                sidebar.frame(width: 238)
                Divider()
                VStack(spacing: 0) {
                    if store.unreadable {
                        Label(
                            "Saved designs can’t be read. You can reset the library in Library Options.",
                            systemImage: "exclamationmark.triangle"
                        )
                        .padding(10)
                    }
                    mapPreview
                    if !large {
                        Divider()
                        ScrollView { settings.padding(.vertical, 15).padding(.horizontal, 20) }.id(part)
                            .frame(minHeight: 133, idealHeight: 188, maxHeight: 258)
                    }
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            footer
        }
        .frame(minWidth: 765, idealWidth: 960, maxWidth: 1480, minHeight: 488, idealHeight: 636, maxHeight: 1000)
        .task(id: values) {
            let request = values
            failed = nil
            do {
                try await Task.sleep(for: .milliseconds(90))
                let image = try await session.preview(request)
                try Task.checkCancellation()
                preview = image
            } catch is CancellationError {} catch { if !Task.isCancelled { failed = error.localizedDescription } }
        }
        .onChange(of: part) { _, _ in
            query = ""; favorites = false; selected = nil; large = false
        }
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                TextField("Search", text: $query, prompt: Text("Search designs"))
                    .textFieldStyle(.roundedBorder).accessibilityIdentifier("theme-search")
                Toggle("Favorites", systemImage: favorites ? "star.fill" : "star", isOn: $favorites)
                    .toggleStyle(.button).labelStyle(.iconOnly).help("Show only favorites")
            }.padding(12)
            if records.isEmpty {
                ContentUnavailableView {
                    Label("No Designs", systemImage: favorites ? "star" : "magnifyingglass")
                } actions: {
                    Button("Show All") {
                        favorites = false; query = ""
                    }
                }
            } else {
                List(
                    selection: Binding(
                        get: { selected },
                        set: { id in
                            if let value = store.book.lookup(id) { choose(value) }
                        })
                ) {
                    ForEach(records) { value in
                        DesignRow(
                            item: value, favorite: store.book.favorites.contains(value.id),
                            initial: value.id == store.book.initial
                        )
                        .tag(value.id)
                        .contextMenu { actions(value) }
                    }
                }.listStyle(.inset).scrollContentBackground(.hidden)
            }
            Divider()
            HStack {
                Button("Save As…", systemImage: "plus") { save(nil) }
                    .disabled(store.unreadable)
                Spacer()
                if let item {
                    let fav = store.book.favorites.contains(item.id)
                    Button(
                        fav ? "Remove from Favorites" : "Add to Favorites", systemImage: fav ? "star.fill" : "star"
                    ) {
                        update { try store.favorite(item.id) }
                    }.labelStyle(.iconOnly).help(fav ? "Remove from Favorites" : "Add to Favorites")
                    Menu("Design Actions", systemImage: "ellipsis.circle") {
                        actions(item)
                    }.labelStyle(.iconOnly).menuIndicator(.hidden).menuStyle(.borderlessButton).fixedSize()
                }
            }.buttonStyle(.borderless).padding(.horizontal, 14).frame(height: 46)
        }.background(.background.secondary)
    }

    @ViewBuilder private func actions(_ option: DesignItem) -> some View {
        let fav = store.book.favorites.contains(option.id)
        Button(fav ? "Remove from Favorites" : "Add to Favorites") { update { try store.favorite(option.id) } }
        if option.part == nil {
            Button("Make Default for New Maps") { update { try store.setDefault(option.id) } }
                .disabled(option.id == store.book.initial)
        }
        if !option.builtin {
            Button("Replace with Current Settings…") { save(option) }
            Button("Remove…", role: .destructive) { removing = option }
        }
    }
    private func save(_ prior: DesignItem?) {
        saving = DesignSave(part: part, draft: values.design, replaces: prior)
    }

    private var mapPreview: some View {
        VStack(spacing: 5) {
            HStack {
                Text(values.design.name).font(.headline).lineLimit(1).accessibilityIdentifier("preview-theme-name")
                if preview?.values != values && failed == nil { ProgressView().controlSize(.small) }
                Spacer()
                Button(
                    large ? "Show Options" : "Enlarge Preview",
                    systemImage: large
                        ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right"
                ) {
                    large.toggle()
                }.buttonStyle(.borderless)
            }.frame(height: 24)
            ZStack {
                if let failed {
                    ContentUnavailableView("No Preview", systemImage: "doc.viewfinder", description: Text(failed))
                } else if let preview {
                    Image(decorative: preview.image, scale: 2).resizable().scaledToFit()
                        .clipShape(.rect(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.quaternary))
                        .accessibilityHidden(true)
                }
            }.frame(maxWidth: .infinity, minHeight: 96, maxHeight: .infinity)
        }.padding(.horizontal, 19).padding(.top, 8).padding(.bottom, 15)
    }

    private func draft<T>(_ key: WritableKeyPath<MapDesign, T>, _ section: DesignPart) -> Binding<T> {
        Binding(
            get: { values.design[keyPath: key] },
            set: { next in
                values.design[keyPath: key] = next
                values.parts.insert(section)
                values.design.name = "Custom"
            })
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let part {
                HStack {
                    Text(values.design.componentName(part)).font(.headline)
                    Spacer()
                    Button("Reset \(part.rawValue)") {
                        values.design.replace(part, from: session.initial.design)
                        values.parts.remove(part)
                        selected = nil
                    }.controlSize(.small)
                }
                if values.scope != .map && part == .layout {
                    Text("Layout settings apply to the entire map.").foregroundStyle(.secondary)
                }
                Group {
                    switch part {
                    case .colors: ColorControls(colors: draft(\.colors, .colors))
                    case .type: TypeControls(type: draft(\.type, .type))
                    case .graphics: GraphicsControls(value: draft(\.graphics, .graphics))
                    case .layout: LayoutControls(value: draft(\.layout, .layout))
                    }
                }.disabled(part == .layout && values.scope != .map)
            } else {
                Text("Apply these settings").font(.headline)
                ForEach(DesignPart.allCases) { option in
                    HStack {
                        Toggle(
                            option.rawValue,
                            isOn: Binding(
                                get: { values.included.contains(option) },
                                set: { enabled in
                                    if enabled { values.parts.insert(option) } else { values.parts.remove(option) }
                                }))
                        Spacer()
                        Text(values.design.componentName(option)).foregroundStyle(.secondary)
                    }.disabled(option == .layout && values.scope != .map)
                }
            }
            if values.included.contains(.layout) && (part == nil || part == .layout) {
                Toggle("Arrange unpinned ideas now", isOn: $values.arrange)
                    .help("This may move branches and reset their bends. Leave off to keep current positions.")
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private var footer: some View {
        HStack {
            Picker("Apply to", selection: $values.scope) {
                ForEach(DesignScope.allCases) { scope in
                    Text(scope.rawValue).tag(scope)
                }
            }.fixedSize().disabled(session.ids.isEmpty)
            Button("Reset All") {
                values = session.initial
                selected = nil
            }.disabled(values == session.initial)
            Spacer()
            Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
            Button("Apply") { apply() }.keyboardShortcut(.defaultAction).disabled(!ready)
                .accessibilityIdentifier("apply-theme")
        }.padding(.horizontal, 18).frame(height: 52)
    }

    private func show(_ option: DesignItem) {
        part = option.part
        query = ""
        favorites = false
        choose(option)
    }
    private func choose(_ option: DesignItem) {
        if let part = option.part {
            values.design.replace(part, from: option.design)
            values.design.name = "Custom"
            values.parts.insert(part)
        } else {
            values.design = option.design
            values.parts = DesignPart.all
        }
        selected = option.id
    }
    private func update(_ body: () throws -> Void) {
        do { try body() } catch { issue = error.localizedDescription }
    }

    private func apply() {
        guard ready, let preview else { return }
        do {
            try session.apply(preview, to: editor)
            if let item, item.part == nil, item.design == values.design {
                try? store.remember(item.id)
            }
            dismiss()
        } catch { issue = error.localizedDescription }
    }
}
