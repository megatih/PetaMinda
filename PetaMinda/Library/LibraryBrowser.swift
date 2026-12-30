import MindaCore
import MindaFiles
import SwiftUI
import UniformTypeIdentifiers

struct LibraryBrowser: View {
    let editor: EditorSession?
    let create: (MapFile, DocumentKey?) -> Void
    @State private var library: LibrarySession
    @State private var shelf = IllustrationShelf()
    @State private var placement: IllustrationPlacement
    @State private var showingCredits = false
    @State private var snapshot: LibrarySelection?
    @State private var section: LibrarySection?
    @State private var guide: GuideKind?
    @State private var editing: LibraryEdit?
    @State private var selected: UUID?
    @State private var query = ""
    @State private var byName = false
    @State private var busy = false
    @State private var issue: String?
    @State private var removing: LibraryFolder?
    @State private var deleting: LibraryEntry?
    @State private var place: LibraryPlacement = .document
    @State private var password = ""
    @Environment(\.dismiss) private var dismiss

    init(
        editor: EditorSession?, route: LibraryRoute, library: LibrarySession = LibrarySession(),
        create: @escaping (MapFile, DocumentKey?) -> Void
    ) {
        self.editor = editor
        _placement = State(initialValue: IllustrationPlacement.options(for: editor).first ?? .document)
        self.create = create
        _library = State(initialValue: library)
        _snapshot = State(initialValue: editor.map { LibrarySelection($0) })
        let initial: LibrarySection =
            switch route {
            case .guides: .guides
            case .illustrations: .illustrations
            case .images: .personal(.kind(.image))
            case .parts: .personal(.kind(.part))
            default: .personal(.all)
            }
        _section = State(initialValue: initial)
    }

    private var current: LibrarySection { section ?? .personal(.all) }
    private var folder: LibraryFolder? { library.index.folder(current.folder) }
    private var active: LibraryEntry? { selected.flatMap { library.index.entry($0) } }

    var body: some View {
        Group {
            if let guide {
                GuideView(kind: guide, library: library, back: { self.guide = nil }, create: { create($0, nil) })
            } else {
                withDialogs
            }
        }
        .task {
            do { try await library.reload() } catch { issue = error.localizedDescription }
        }
    }

    private var layout: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text("Map Library").font(.headline)
                Spacer()
                if busy { ProgressView().controlSize(.small) }
                if current == .illustrations {
                    if let editor, !editor.document.file.map.artworkCredits.isEmpty {
                        Button("Credits in This Map…", systemImage: "text.book.closed") { showingCredits = true }
                            .accessibilityIdentifier("art-credits")
                    }
                    Text(shelf.results.count == 1 ? "1 illustration" : "\(shelf.results.count) illustrations")
                        .foregroundStyle(.secondary).monospacedDigit()
                } else {
                    Button("Refresh", systemImage: "arrow.clockwise") { request { try await library.reload() } }
                        .labelStyle(.iconOnly).buttonStyle(.borderless).help("Refresh the library")
                    Button("Add Image…", systemImage: "photo.badge.plus") { addImage() }
                        .help("Add a picture from a file")
                }
            }.padding(.horizontal, 20).frame(height: 46)
            Divider()
            HStack(spacing: 0) {
                sidebar.frame(width: 185)
                Divider()
                switch current {
                case .guides: GuideList { guide = $0 }
                case .illustrations:
                    IllustrationView(shelf: shelf)
                        .task {
                            do { try await shelf.load() } catch is CancellationError {} catch {
                                issue = error.localizedDescription
                            }
                        }
                case .personal(let scope): items(scope)
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            HStack {
                Button("Close", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                if current == .illustrations {
                    illustrationActions
                } else if let active {
                    if active.trashed {
                        Button("Delete Permanently…", role: .destructive) { deleting = active }
                        Button("Restore") { update(.trash(active.id, false)) }.keyboardShortcut(.defaultAction)
                    } else {
                        actions(active)
                    }
                }
            }.padding(.horizontal, 18).frame(height: 52)
        }
        .frame(minWidth: 765, idealWidth: 910, maxWidth: 1350, minHeight: 445, idealHeight: 552, maxHeight: 930)
        .disabled(busy).interactiveDismissDisabled(busy)
        .onChange(of: section) { _, _ in
            query = ""
            if case .personal(let scope) = current {
                selected = library.index.results(scope, query: "", byName: byName).first?.id
            } else {
                selected = nil
            }
        }
        .onChange(of: selected) { _, _ in
            password = ""
            place = active.flatMap { placements($0).first } ?? .document
        }
    }
    private var browser: some View {
        layout
            .sheet(isPresented: $showingCredits) {
                if let editor {
                    IllustrationCredits(text: IllustrationShelf.credits(in: editor.document.file))
                        .presentationSizing(.fitted)
                }
            }
            .sheet(item: $editing) { item in
                LibraryEntrySheet(
                    library: library, item: item,
                    finish: { id in
                        guard let id else { return }
                        selected = id
                        if let entry = library.index.entry(id), case .save = item.action {
                            section = .personal(.kind(entry.kind))
                            query = ""
                        }
                    })
            }
            .alert(
                "Couldn’t complete the library action",
                isPresented: Binding(get: { issue != nil }, set: { if !$0 { issue = nil } })
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(issue ?? "")
            }
    }
    private var withDialogs: some View {
        browser
            .confirmationDialog(
                "Delete this item permanently?",
                isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                titleVisibility: .visible, presenting: deleting
            ) { entry in
                Button("Delete Permanently", role: .destructive) { update(.delete(entry.id)) }
            } message: { entry in
                Text("“\(entry.name)” will be removed from this library. You can’t undo this action.")
            }
            .confirmationDialog(
                "Remove this folder?",
                isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                titleVisibility: .visible, presenting: removing
            ) { item in
                Button("Remove Folder", role: .destructive) {
                    request {
                        try await library.update(.removeFolder(item.id))
                        section = .personal(item.parent.map(LibraryScope.folder) ?? .all)
                    }
                }
            } message: { item in
                Text("Everything in “\(item.name)” will move up one level.")
            }
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            List(selection: $section) {
                Label("Guided Maps", systemImage: "sparkles").tag(LibrarySection.guides)
                Label("Illustrations", systemImage: "photo.artframe").tag(LibrarySection.illustrations)
                Label("My Library", systemImage: "books.vertical").tag(LibrarySection.personal(.all))
                Label("Favorites", systemImage: "star").tag(LibrarySection.personal(.favorites))
                Section("Types") {
                    ForEach(LibraryKind.allCases, id: \.self) { kind in
                        Label(kind.plural, systemImage: kind.symbol).tag(LibrarySection.personal(.kind(kind)))
                    }
                }
                if !library.index.folders.isEmpty {
                    Section("Folders") {
                        ForEach(library.index.orderedFolders) { item in
                            Label(item.name, systemImage: "folder").lineLimit(1)
                                .padding(.leading, item.parent == nil ? 0 : 13)
                                .tag(LibrarySection.personal(.folder(item.id)))
                                .help(library.index.path(item.id))
                                .contextMenu { folderActions(item) }
                        }
                    }
                }
                Section {
                    Label("Trash", systemImage: "trash").tag(LibrarySection.personal(.trash))
                }
            }.listStyle(.sidebar).scrollContentBackground(.hidden)
            HStack {
                Button("New Folder", systemImage: "folder.badge.plus") { newFolder(nil) }
                Spacer()
                if let folder {
                    Menu("Folder Actions", systemImage: "ellipsis.circle") { folderActions(folder) }
                        .menuIndicator(.hidden).menuStyle(.borderlessButton).fixedSize().labelStyle(.iconOnly)
                }
            }.buttonStyle(.borderless).padding(14)
        }.background(.background.secondary)
    }

    @ViewBuilder private func folderActions(_ item: LibraryFolder) -> some View {
        if item.parent == nil {
            Button("New Subfolder…") { newFolder(item.id) }
        }
        Button("Edit Folder…") {
            editing = LibraryEdit(action: .folder(item), label: LibraryLabel(item.name, folder: item.parent))
        }
        Button("Remove Folder…", role: .destructive) { removing = item }
    }
    private func newFolder(_ parent: UUID?) {
        editing = LibraryEdit(action: .folder(nil), label: LibraryLabel("", folder: parent))
    }

    private func items(_ scope: LibraryScope) -> some View {
        let results = library.index.results(scope, query: query, byName: byName)
        return VStack(spacing: 0) {
            HStack {
                Text(current.title(library.index)).font(.title3.bold()).lineLimit(1)
                Text(results.count, format: .number).foregroundStyle(.secondary)
                Spacer()
                TextField("Search", text: $query, prompt: Text("Search this list"))
                    .textFieldStyle(.roundedBorder).frame(width: 180)
                    .accessibilityIdentifier("library-search")
                Menu("Sort", systemImage: "arrow.up.arrow.down") {
                    Picker("Sort", selection: $byName) {
                        Text("Last Modified").tag(false)
                        Text("Name").tag(true)
                    }
                }.labelStyle(.iconOnly).fixedSize()
            }.padding(.horizontal, 15).frame(height: 46)
            Divider()
            if results.isEmpty {
                empty(scope)
            } else {
                GeometryReader { size in
                    HStack(spacing: 0) {
                        List(selection: $selected) {
                            ForEach(results) { entry in
                                LibraryRow(library: library, entry: entry)
                                    .tag(entry.id).contextMenu { rowActions(entry) }
                            }
                        }.listStyle(.inset).frame(width: max(226, size.size.width * 0.435))
                        Divider()
                        if let active {
                            LibraryDetails(
                                library: library, entry: active, place: $place, password: $password,
                                choices: placements(active), canReveal: editor?.document.hasPassword == true
                            )
                            .id(active.id)
                        } else {
                            ContentUnavailableView("Select an Item", systemImage: "doc.viewfinder")
                        }
                    }
                }
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
            .onChange(of: results.map(\.id), initial: true) { _, ids in
                if selected.map({ ids.contains($0) }) != true { selected = ids.first }
            }
    }

    @ViewBuilder private func empty(_ scope: LibraryScope) -> some View {
        if !query.isEmpty {
            ContentUnavailableView.search(text: query)
        } else {
            switch scope {
            case .favorites:
                ContentUnavailableView(
                    "No Favorites", systemImage: "star",
                    description: Text("Select an item and click the star to find it here."))
            case .trash: ContentUnavailableView("Trash Is Empty", systemImage: "trash")
            case .kind(.image):
                ContentUnavailableView(
                    "No Images", systemImage: "photo",
                    description: Text("Click Add Image to keep a local copy of a picture."))
            default:
                ContentUnavailableView {
                    Label("Save a Map or Branch", systemImage: "books.vertical")
                } description: {
                    Text(
                        "Open a map and choose File › Save as Template or Save Map Part. You can also add an image here."
                    )
                } actions: {
                    Button("Start a Guided Map") { section = .guides }
                }
            }
        }
    }

    @ViewBuilder private func rowActions(_ item: LibraryEntry) -> some View {
        if item.trashed {
            Button("Restore") { update(.trash(item.id, false)) }
            Button("Delete Permanently…", role: .destructive) { deleting = item }
        } else {
            Button(item.favorite ? "Remove from Favorites" : "Add to Favorites") { favorite(item) }
            Button("Edit Details…", systemImage: "pencil") {
                editing = LibraryEdit(action: .details(item), label: item.label)
            }
            Button("Duplicate…", systemImage: "plus.square.on.square") {
                editing = LibraryEdit(
                    action: .duplicate(item),
                    label: LibraryLabel(String(item.name.prefix(115)) + " copy"))
            }
            Divider()
            Button("Move to Trash", systemImage: "trash", role: .destructive) { update(.trash(item.id, true)) }
        }
    }

    @ViewBuilder private func actions(_ item: LibraryEntry) -> some View {
        Button(
            item.favorite ? "Remove from Favorites" : "Add to Favorites",
            systemImage: item.favorite ? "star.fill" : "star"
        ) {
            favorite(item)
        }.labelStyle(.iconOnly).buttonStyle(.borderless)
            .help(item.favorite ? "Remove from Favorites" : "Add to Favorites")
            .accessibilityIdentifier("library-favorite")
        Button("Move to Trash", systemImage: "trash") { update(.trash(item.id, true)) }
            .labelStyle(.iconOnly).buttonStyle(.borderless).help("Move to Trash")
            .accessibilityIdentifier("library-trash")
        Menu("Actions", systemImage: "ellipsis.circle") { rowActions(item) }.fixedSize()
        if !placements(item).isEmpty {
            Button(place == .document ? "Create Map" : "Insert") { use(item) }
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("use-library-item")
                .disabled(item.locked && password.isEmpty)
        }
    }

    private func placements(_ entry: LibraryEntry) -> [LibraryPlacement] {
        let single = snapshot?.ids.count == 1
        switch entry.kind {
        case .template: return [.document]
        case .part:
            if editor == nil { return [.document] }
            return single ? [.branch, .floating, .document] : [.floating, .document]
        case .image:
            if editor == nil { return [] }
            return single ? [.attach, .central, .floating, .background] : [.central, .floating, .background]
        }
    }

    private func favorite(_ entry: LibraryEntry) { update(.favorite(entry.id, !entry.favorite)) }
    private func update(_ change: LibraryUpdate) { request { try await library.update(change) } }

    private func request(_ work: @escaping () async throws -> Void) {
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            do { try await work() } catch is CancellationError {} catch { issue = error.localizedDescription }
        }
    }
    private func use(_ entry: LibraryEntry) {
        guard placements(entry).contains(place) else { return }
        request {
            let copy = try await library.store.open(entry.id, password: entry.locked ? password : nil)
            if place == .document {
                create(copy.file, copy.key)
            } else if let editor, let snapshot {
                try snapshot.insert(copy, as: place, editor: editor)
                dismiss()
            }
            password = ""
        }
    }

    @ViewBuilder private var illustrationActions: some View {
        if editor != nil {
            Picker("Placement", selection: $placement) {
                ForEach(IllustrationPlacement.options(for: editor)) { item in
                    Text(item.rawValue).tag(item)
                }
            }.frame(width: 238).accessibilityIdentifier("art-placement")
        }
        Button(placement.action) {
            guard let topic = shelf.current else { return }
            let target = placement
            request {
                let art = try await ShelfArtwork.load(topic)
                if target == .document {
                    create(try art.newMap(), nil)
                } else if let snapshot, let editor {
                    try snapshot.insert(art, as: target, editor: editor)
                    dismiss()
                }
            }
        }
        .disabled(shelf.current == nil).keyboardShortcut(.defaultAction)
        .accessibilityIdentifier("art-insert")
    }

    private func addImage() {
        request {
            guard let url = await LocalFiles.choose("Add Image", types: [.image]).first else { return }
            let capture = try await Self.readImage(url)
            let name = String(url.deletingPathExtension().lastPathComponent.prefix(120))
            editing = LibraryEdit(action: .save(capture), label: LibraryLabel(name, folder: folder?.id))
        }
    }
    @concurrent private static func readImage(_ url: URL) async throws -> LibraryCapture {
        try LibraryCapture(image: LocalFiles.bytes(at: url))
    }
}
