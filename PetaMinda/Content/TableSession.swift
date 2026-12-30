import AppKit
import MindaCore
import MindaFiles
import MindaGeometry
import MindaRender
import SwiftUI

@Observable
final class TableSession: Identifiable {
    private struct Snapshot {
        var book: TableBook
        var original: Data?
    }
    let id = UUID()
    let placement: PicturePlacement
    let revision: Int
    private(set) var book: TableBook
    private(set) var original: Data?
    private var undoStack = [Snapshot]()
    private var redoStack = [Snapshot]()
    private(set) var selected = CellAddress(0, 0)
    private(set) var values: [[String]]
    var issue: String?
    var input = ""
    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }
    var sheet: GridSheet { book.sheets[book.active] }
    var appearance: CellAppearance { sheet.styles[selected.name] ?? CellAppearance() }

    init(_ source: TableBook, at placement: PicturePlacement, revision: Int) throws {
        try source.validate()
        self.book = source
        self.placement = placement
        self.revision = revision
        values = source.sheets[source.active].values()
        refresh()
    }

    private func refresh() {
        selected = CellAddress(
            min(max(0, selected.row), sheet.rows - 1), min(max(0, selected.column), sheet.columns - 1))
        input = sheet[selected.row, selected.column]
    }
    private func record(_ next: TableBook, original: Data?) throws {
        guard book != next || original != self.original else { return }
        try next.validate()
        undoStack.append(Snapshot(book: book, original: self.original))
        if undoStack.count > 80 { undoStack.removeFirst() }
        redoStack.removeAll()
        restore(Snapshot(book: next, original: original))
    }
    private func restore(_ source: Snapshot) {
        book = source.book
        original = source.original
        values = sheet.values()
        refresh()
    }

    func undo() {
        guard let prior = undoStack.popLast() else { return }
        redoStack.append(Snapshot(book: book, original: original))
        restore(prior)
    }
    func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(Snapshot(book: book, original: original))
        restore(next)
    }
    func revertInput() { refresh() }
    @discardableResult
    func finish() -> Bool {
        if input == sheet[selected.row, selected.column] { return true }
        guard input.utf8.count <= 32_768 else { issue = "Shorten this cell to at most 32 KB."; return false }
        var copy = book
        copy.sheets[book.active][selected.row, selected.column] = input
        do { try record(copy, original: original); return true } catch {
            issue = error.localizedDescription; return false
        }
    }

    func select(_ address: CellAddress) {
        guard finish() else { return }
        selected = address
        refresh()
    }
    func enter() { select(CellAddress(selected.row + 1, selected.column)) }

    func useSheet(_ index: Int) {
        guard finish(), book.sheets.indices.contains(index) else { return }
        book.active = index
        selected = .init(0, 0)
        values = sheet.values()
        refresh()
    }
    func appendSheet() {
        guard finish(), book.sheets.count < 16 else { return }
        var next = book
        next.sheets.append(GridSheet(name: "Sheet \(book.sheets.count+1)"))
        next.active = next.sheets.count - 1
        do { try record(next, original: original); select(CellAddress(0, 0)) } catch {
            issue = error.localizedDescription
        }
    }
    func deleteSheet() {
        guard book.sheets.count > 1 else { return }
        var next = book
        next.sheets.remove(at: book.active)
        next.active = max(0, book.active - 1)
        do { try record(next, original: original) } catch { issue = error.localizedDescription }
    }
    func rename(_ name: String) {
        let value = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        change { $0.name = value }
    }
    func change(_ body: (inout GridSheet) throws -> Void) {
        guard finish() else { return }
        var next = book
        do { try body(&next.sheets[book.active]); try record(next, original: original) } catch {
            issue = error.localizedDescription
        }
    }
    func style(_ edit: (inout CellAppearance) -> Void) {
        change { grid in
            var next = grid.styles[selected.name] ?? CellAppearance()
            edit(&next)
            grid.styles[selected.name] = next == CellAppearance() ? nil : next
        }
    }
    func structure(_ operation: TableEdit, after: Bool = false) {
        var target = selected
        if after && operation == .insertRow { target.row += 1 }
        if after && operation == .insertColumn { target.column += 1 }
        change { try $0.edit(operation, at: target) }
        select(target)
    }

    func paste(_ text: String) { change { try $0.paste(text, at: selected) } }
    func load(_ data: Data, extension ext: String) throws {
        let value: TableBook
        let keep: Data?
        if ext.lowercased() == "xls" {
            value = try BinaryTable.read(data)
            keep = data
        } else {
            guard var text = String(data: data, encoding: .utf8) else { throw MapError.invalidFile }
            if text.first == "\u{FEFF}" { text.removeFirst() }
            value = try TableBook(GridSheet(delimited: text, separator: ext.lowercased() == "csv" ? "," : "\t"))
            keep = nil
        }
        try record(value, original: keep)
        selected = CellAddress(0, 0)
        refresh()
    }
}

extension EditorSession {
    func startTable(_ picture: MindaCore.Picture? = nil) {
        guard draft == nil else { return }
        do {
            let book = try picture.map { try document.file.table(for: $0) } ?? TableBook()
            let target =
                picture.map { PicturePlacement.replace($0.id) } ?? primary.map(PicturePlacement.attached)
                ?? .floating(defaultImagePoint)
            table = try TableSession(book, at: target, revision: document.revision)
        } catch { issue = error.localizedDescription }
    }
    func commit(_ work: TableSession) {
        guard table === work, work.revision == document.revision else {
            work.issue = LocalIssue.stale.localizedDescription; return
        }
        guard work.finish() else { return }
        var id = ""
        if edit(
            "Edit Table",
            { file in
                let drawing = try TableRenderer(work.sheet)
                id = try file.saveDrawing(
                    .table, source: work.book.encoded(), render: drawing.png(), size: drawing.size,
                    placement: work.placement)
                if let bytes = work.original {
                    let key = file.mediaKey(for: bytes)
                    file.resources[key] = bytes
                    try file.map.modifyPicture(id) { $0.workbook = key }
                }
                if case .replace = work.placement {
                    try file.map.modifyPicture(id) { item in
                        let factor = min(
                            840 / max(drawing.size.width, drawing.size.height),
                            max(1, item.frame.width) / drawing.size.width)
                        item.resize(
                            to: CGSize(width: drawing.size.width * factor, height: drawing.size.height * factor))
                    }
                }
            })
        {
            table = nil
            selectPicture(id)
        } else {
            work.issue = issue; issue = nil
        }
    }
}
