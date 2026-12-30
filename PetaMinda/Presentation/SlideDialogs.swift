import MindaCore
import MindaRender
import SwiftUI

enum SlideDialog: String, Identifiable {
    case new, copy, rename, move, jump, insert, details, notes
    var id: Self { self }
    var title: String {
        switch self {
        case .new: "New Presentation"
        case .copy: "Duplicate Presentation"
        case .rename: "Rename Presentation"
        case .move: "Move Slides"
        case .jump: "Go to Slide"
        case .insert: "Insert Ideas at Slide"
        case .details: "Presentation Details"
        case .notes: "Presenter Notes"
        }
    }
}

struct SlideDetailsSheet: View {
    let editor: EditorSession
    let action: SlideDialog
    let revision: Int
    @State private var name: String
    @State private var author: String
    @State private var memo: String
    @State private var empty = false
    @State private var folded = false
    @State private var preset = DeckPreset.standard
    @State private var slot: String
    @FocusState private var focused: Bool

    init(editor: EditorSession, action: SlideDialog) {
        self.editor = editor
        self.action = action
        revision = editor.document.revision
        let pane = editor.presentation
        let title = pane.deck?.name ?? ""
        _name = State(initialValue: action == .new ? "" : action == .copy ? title + " Copy" : title)
        _author = State(initialValue: pane.deck?.author ?? "")
        _memo = State(initialValue: action == .notes ? pane.current?.style.notes ?? "" : pane.deck?.notes ?? "")
        _slot = State(initialValue: String(action == .move ? (pane.indices.first ?? 0) + 1 : pane.index + 1))
    }
    private var limit: Int {
        let pane = editor.presentation
        switch action {
        case .move: return pane.count - pane.selected.count + 1
        case .insert: return pane.count + 1
        default: return pane.count
        }
    }
    private var valid: Bool {
        guard revision == editor.document.revision else { return false }
        switch action {
        case .move, .jump, .insert: return (Int(slot) ?? 0) > 0 && (Int(slot) ?? 0) <= limit
        case .new, .copy, .rename:
            return !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && name.utf8.count <= 8192
        case .details, .notes: return author.utf8.count <= 8192 && memo.utf8.count <= 1_048_576
        }
    }
    private var show: SlideSession { editor.presentation }
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(action.title).font(.headline)
            switch action {
            case .new, .copy, .rename:
                TextField("Presentation name", text: $name)
                    .textFieldStyle(.roundedBorder).focused($focused).accessibilityIdentifier("deck-name")
                if action == .new {
                    Picker("Start with", selection: $empty) {
                        Text("Ideas from this map").tag(false)
                        Text("No slides").tag(true)
                    }.pickerStyle(.radioGroup)
                    Picker("Preset", selection: $preset) {
                        ForEach(DeckPreset.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    if !empty { Toggle("Include folded ideas", isOn: $folded) }
                }
            case .jump, .insert, .move:
                HStack {
                    TextField("Slide number", text: $slot)
                        .textFieldStyle(.roundedBorder).focused($focused).frame(width: 180)
                    Text("1 – \(limit)").foregroundStyle(.secondary).monospacedDigit()
                }
            case .notes, .details:
                if action == .details {
                    TextField("Author", text: $author).textFieldStyle(.roundedBorder)
                } else {
                    Text("Slide \(show.index+1) · " + show.title(at: show.index)).lineLimit(2)
                    Text("Only the presenter sees your notes.").foregroundStyle(.secondary)
                }
                TextEditor(text: $memo).font(.body).padding(6)
                    .background(.background, in: RoundedRectangle(cornerRadius: 7))
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(.quaternary))
                    .focused($focused).frame(height: 155)
                    .accessibilityLabel(action == .details ? "Description" : "Notes").accessibilityIdentifier(
                        "slide-notes-text")
            }
            if revision != editor.document.revision {
                Text("The map changed. Reopen this sheet to make edits.").foregroundStyle(.secondary)
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { show.dialog = nil }.keyboardShortcut(.cancelAction)
                Button(action == .new ? "Create" : action == .jump ? "Go" : "Done", action: save)
                    .keyboardShortcut(.defaultAction).accessibilityIdentifier("save-slide-details")
                    .disabled(!valid)
            }
        }.padding(21).frame(width: action == .notes || action == .details ? 450 : 365)
            .onAppear { focused = true }.onDisappear { editor.focusActive() }
    }
    private func save() {
        guard valid else { return }
        show.dialog = nil
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        switch action {
        case .new: editor.createDeck(name, preset: preset, empty: empty, includingFolded: folded)
        case .copy: editor.duplicateDeck(name)
        case .rename: editor.renameDeck(name)
        case .move: if let i = Int(slot) { editor.moveSlidesToPosition(i) }
        case .jump: if let i = Int(slot) { editor.jumpToSlide(i - 1) }
        case .insert: if let i = Int(slot) { editor.addSlides(.ideas, at: i - 1) }
        case .notes: editor.editSlides("Change Presenter Notes") { $0.style.notes = memo }
        case .details:
            editor.changeDeck("Change Presentation Details") {
                $0.author = author; $0.notes = memo
            }
        }
    }
}
