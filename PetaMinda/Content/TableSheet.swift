import AppKit
import MindaCore
import MindaRender
import SwiftUI
import UniformTypeIdentifiers

struct TableSheet: View {
    let editor: EditorSession
    @Bindable var grid: TableSession
    @Environment(\.dismiss) private var dismiss
    @FocusState private var typing: Bool
    @State private var renaming = false
    @State private var title = ""

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Table").font(.title2.bold())
                Picker("Sheet", selection: Binding(get: { grid.book.active }, set: { grid.useSheet($0) })) {
                    ForEach(grid.book.sheets.indices, id: \.self) { i in
                        Text(grid.book.sheets[i].name).tag(i)
                    }
                }.labelsHidden().frame(maxWidth: 200)
                Menu("Sheet Options", systemImage: "ellipsis.circle") {
                    Button("Add Sheet", systemImage: "plus") { grid.appendSheet() }.disabled(
                        grid.book.sheets.count >= 16)
                    Button("Rename Sheet…", systemImage: "pencil") {
                        title = grid.sheet.name; renaming = true
                    }
                    Button("Delete Sheet", systemImage: "trash", role: .destructive) { grid.deleteSheet() }
                        .disabled(grid.book.sheets.count < 2)
                }.labelStyle(.iconOnly).fixedSize()
                Spacer()
                Button("Undo", systemImage: "arrow.uturn.backward") { grid.undo() }.disabled(!grid.canUndo)
                Button("Redo", systemImage: "arrow.uturn.forward") { grid.redo() }.disabled(!grid.canRedo)
                Menu("File", systemImage: "doc") {
                    Button("Import CSV, TSV or XLS…", action: load)
                    Button("Save Values as CSV…") { export(separator: ",") }
                    Button("Save Values as TSV…") { export(separator: "\t") }
                    Divider()
                    Button("Copy Table") { copy() }
                    Button("Paste at \(grid.selected.name)") {
                        if let value = NSPasteboard.general.string(forType: .string) { grid.paste(value) }
                    }
                }.fixedSize()
            }
            if let notice = grid.book.notices.first {
                Label(notice, systemImage: "info.circle").font(.callout).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            TableStyleBar(grid: grid)
            HStack {
                Text(grid.selected.name).font(.body.monospaced().weight(.medium)).frame(width: 46)
                Image(systemName: "function").foregroundStyle(.secondary)
                TextField("Value or formula", text: $grid.input)
                    .focused($typing)
                    .accessibilityIdentifier("table-input")
                    .onSubmit {
                        grid.enter(); focusInput()
                    }
                    .onExitCommand {
                        grid.revertInput(); typing = false
                    }
                    .onKeyPress(.tab) {
                        let next = grid.selected.column + 1
                        grid.select(
                            CellAddress(
                                grid.selected.row + (next == grid.sheet.columns ? 1 : 0), next % grid.sheet.columns
                            ))
                        focusInput()
                        return .handled
                    }
                Button("Accept", systemImage: "checkmark") {
                    grid.enter(); focusInput()
                }
                .labelStyle(.iconOnly).help("Enter and select the next row")
            }
            TableGrid(grid: grid, focus: focusInput)
            if let issue = grid.issue {
                HStack {
                    Text(issue).foregroundStyle(.red)
                    Spacer()
                    Button("Dismiss") { grid.issue = nil }
                }
            }
            HStack {
                Text("\(grid.sheet.rows) rows · \(grid.sheet.columns) columns").foregroundStyle(.secondary)
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("table-cancel")
                Button("Apply") { editor.commit(grid) }.keyboardShortcut(.return, modifiers: .command)
                    .buttonStyle(.borderedProminent).accessibilityIdentifier("table-apply")
            }
        }
        .padding(18)
        .frame(minWidth: 700, idealWidth: 810, minHeight: 450, idealHeight: 520)
        .alert("Rename Sheet", isPresented: $renaming) {
            TextField("Sheet name", text: $title)
            Button("Cancel", role: .cancel) {}
            Button("Rename") { grid.rename(title) }
        }
        .interactiveDismissDisabled()
    }

    private func focusInput() {
        Task { @MainActor in
            typing = true
            if let text = NSApp.keyWindow?.firstResponder as? NSTextView, text.isFieldEditor {
                text.selectAll(nil)
            }
        }
    }

    private func load() {
        Task {
            let choices = [UTType.commaSeparatedText, .tabSeparatedText, UTType(filenameExtension: "xls")]
                .compactMap { $0 }
            guard let url = await LocalFiles.choose("Import", types: choices).first else { return }
            do {
                try grid.load(
                    try await LocalFiles.read(url, limit: 64 * 1024 * 1024), extension: url.pathExtension)
            } catch { grid.issue = error.localizedDescription }
        }
    }
    private func export(separator: Character) {
        guard grid.finish() else { return }
        let csv = separator == ","
        let data = Data(grid.sheet.export(separator: separator, calculated: true).utf8)
        Task {
            do {
                try await LocalFiles.save(
                    data, name: csv ? "Table.csv" : "Table.tsv",
                    types: [csv ? .commaSeparatedText : .tabSeparatedText])
            } catch { grid.issue = error.localizedDescription }
        }
    }
    private func copy() {
        guard grid.finish() else { return }
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(grid.sheet.export(separator: "\t"), forType: .string)
    }
}

private struct TableStyleBar: View {
    let grid: TableSession
    var body: some View {
        HStack {
            Menu("Rows", systemImage: "rectangle.split.1x2") {
                Button("Insert Above") { grid.structure(.insertRow) }
                Button("Insert Below") { grid.structure(.insertRow, after: true) }
                Button("Delete Row", role: .destructive) { grid.structure(.deleteRow) }.disabled(
                    grid.sheet.rows <= 1)
            }.fixedSize()
            Menu("Columns", systemImage: "rectangle.split.2x1") {
                Button("Insert Left") { grid.structure(.insertColumn) }
                Button("Insert Right") { grid.structure(.insertColumn, after: true) }
                Button("Delete Column", role: .destructive) { grid.structure(.deleteColumn) }.disabled(
                    grid.sheet.columns <= 1)
            }.fixedSize()
            Divider()
            Group {
                Toggle("Bold", systemImage: "bold", isOn: toggle(\.bold)).help("Bold")
                Toggle("Italic", systemImage: "italic", isOn: toggle(\.italic)).help("Italic")
                Toggle("Underline", systemImage: "underline", isOn: toggle(\.underline)).help("Underline")
            }.toggleStyle(.button).labelStyle(.iconOnly)
            ColorPicker("Text Color", selection: color(\.text, default: "#20314A"), supportsOpacity: false)
                .labelsHidden().help("Text color")
            ColorPicker("Fill", selection: color(\.fill, default: "#FFFFFF"), supportsOpacity: false)
                .labelsHidden().help("Cell background")
            Menu("Alignment", systemImage: "text.alignleft") {
                ForEach(["left", "center", "right"], id: \.self) { value in
                    Button(value.capitalized, systemImage: "text.align" + value) {
                        grid.style { $0.alignment = value }
                    }
                }
                Button("Clear Cell Style") { grid.style { $0 = CellAppearance() } }
            }.labelStyle(.iconOnly).fixedSize()
            Picker(
                "Format",
                selection: Binding(
                    get: { grid.appearance.format }, set: { format in grid.style { $0.format = format } })
            ) {
                ForEach(CellAppearance.Format.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
            }.frame(width: 96).labelsHidden()
            Spacer(minLength: 0)
            Menu("Table Style", systemImage: "tablecells") {
                Toggle(
                    "Header Row",
                    isOn: Binding(get: { grid.sheet.header }, set: { value in grid.change { $0.header = value } }))
                Toggle(
                    "Alternating Rows",
                    isOn: Binding(get: { grid.sheet.banded }, set: { value in grid.change { $0.banded = value } }))
                Menu("Header Color") {
                    ForEach(["Lagoon", "Marine", "Berry", "Grape", "Forest"], id: \.self) { name in
                        Button(name) {
                            grid.change {
                                $0.accent =
                                    [
                                        "Lagoon": "#136963", "Marine": "#245591", "Berry": "#A03761",
                                        "Grape": "#62469C", "Forest": "#276447",
                                    ][name] ?? "#136963"
                            }
                        }
                    }
                }
            }.labelStyle(.iconOnly).fixedSize()
        }.frame(height: 26)
    }
    private func toggle(_ path: WritableKeyPath<CellAppearance, Bool>) -> Binding<Bool> {
        Binding(
            get: { grid.appearance[keyPath: path] }, set: { value in grid.style { $0[keyPath: path] = value } })
    }
    private func color(_ path: WritableKeyPath<CellAppearance, String?>, default code: String) -> Binding<Color> {
        Binding(
            get: { Color(cgColor: .mapColor(grid.appearance[keyPath: path] ?? code)) },
            set: { value in grid.style { $0[keyPath: path] = NSColor(value).mapHex } })
    }
}
