import MindaCore
import MindaFiles
import SwiftUI

struct LibraryEdit: Identifiable {
    enum Action {
        case folder(LibraryFolder?)
        case details(LibraryEntry)
        case duplicate(LibraryEntry)
        case save(LibraryCapture)
    }
    let id = UUID()
    let action: Action
    let label: LibraryLabel
    var title: String {
        switch action {
        case .folder(let folder): folder == nil ? "New Folder" : "Edit Folder"
        case .details: "Edit Details"
        case .duplicate: "Duplicate"
        case .save(let capture):
            switch capture.kind {
            case .image: "Add Image to Library"
            case .template: "Save as Template"
            case .part: "Save Map Part"
            }
        }
    }
}

struct LibraryEntrySheet: View {
    let library: LibrarySession
    let item: LibraryEdit
    let check: () throws -> Void
    let finish: (UUID?) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var label: LibraryLabel
    @State private var problem: String?
    @State private var busy = false

    init(
        library: LibrarySession, item: LibraryEdit, check: @escaping () throws -> Void = {},
        finish: @escaping (UUID?) -> Void = { _ in }
    ) {
        self.library = library
        self.item = item
        self.check = check
        self.finish = finish
        _label = State(initialValue: item.label)
    }
    private var folderMode: Bool {
        if case .folder = item.action { return true }
        return false
    }
    private var copy: Bool {
        if case .duplicate = item.action { return true }
        return false
    }
    private var folders: [LibraryFolder] {
        if case .folder(let folder) = item.action {
            return library.index.orderedFolders.filter { $0.parent == nil && $0.id != folder?.id }
        }
        return library.index.orderedFolders
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(item.title).font(.title3.bold())
            Form {
                TextField("Name", text: $label.name).accessibilityIdentifier("library-name")
                if !copy {
                    if !folders.isEmpty {
                        Picker(folderMode ? "Parent" : "Folder", selection: $label.folder) {
                            Text(folderMode ? "Top Level" : "No Folder").tag(UUID?.none)
                            ForEach(folders) { folder in
                                Text(library.index.path(folder.id)).tag(Optional(folder.id))
                            }
                        }
                    }
                    if !folderMode {
                        TextField("Description", text: $label.notes, prompt: Text("Optional"), axis: .vertical)
                            .lineLimit(2...5)
                    }
                }
            }
            if case .save(let capture) = item.action {
                Group {
                    if capture.locked {
                        Label(
                            "This copy keeps its password. The library name and description are visible.",
                            systemImage: "lock")
                    }
                    if capture.disconnected {
                        Text("Linked files will need to be reconnected. Embedded files are included.")
                    }
                    if capture.kind != .image {
                        Text("The library keeps a separate copy, including notes and comments.")
                    }
                    Text(capture.count.formatted(.byteCount(style: .file)))
                }.font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if let problem { Text(problem).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
            HStack {
                if busy { ProgressView().controlSize(.small) }
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(copy ? "Duplicate" : "Save") { commit() }
                    .keyboardShortcut(.defaultAction).accessibilityIdentifier("save-to-library")
                    .disabled(label.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }.disabled(busy).interactiveDismissDisabled(busy)
            .frame(width: 382).padding(22)
    }

    private func commit() {
        guard !busy else { return }
        problem = nil
        busy = true
        Task {
            defer { busy = false }
            do {
                try check()
                let selected: UUID?
                switch item.action {
                case .folder(let existing):
                    try await library.update(.folder(existing?.id ?? UUID(), label.name, label.folder))
                    selected = nil
                case .details(let existing):
                    try await library.update(.label(existing.id, label))
                    selected = existing.id
                case .duplicate(let existing):
                    try await library.update(.duplicate(existing.id, label.name))
                    selected = library.index.entries.last?.id
                case .save(let capture):
                    selected = try await library.add(capture, label: label).id
                }
                finish(selected)
                dismiss()
            } catch { problem = error.localizedDescription }
        }
    }
}

struct CaptureSheet: View {
    let editor: EditorSession
    let kind: LibraryKind
    @State private var library = LibrarySession()
    @State private var item: LibraryEdit?
    @State private var snapshot: LibrarySelection?
    @State private var problem: String?
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Group {
            if let item, let snapshot {
                LibraryEntrySheet(library: library, item: item, check: { try snapshot.check(editor) })
            } else {
                VStack(spacing: 12) {
                    if let problem {
                        Text(problem).foregroundStyle(.red)
                    } else {
                        ProgressView("Preparing a copy…")
                    }
                    Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                }.frame(width: 310).padding(20)
            }
        }.task {
            guard item == nil else { return }
            let snapshot = LibrarySelection(editor)
            do {
                try await library.reload()
                let value = try await snapshot.capture(kind, editor: editor)
                let title = kind == .template ? editor.document.file.map.title : editor.current?.title
                let raw = kind == .image ? editor.selectedPicture?.caption : title
                let suggested = (raw ?? "").split(whereSeparator: \.isNewline).joined(separator: " ")
                let name = value.locked || suggested.isEmpty ? kind.title : String(suggested.prefix(120))
                self.snapshot = snapshot
                item = LibraryEdit(action: .save(value), label: LibraryLabel(name))
            } catch is CancellationError {} catch { problem = error.localizedDescription }
        }
    }
}
