import AppKit
import MindaCore
import MindaGeometry
import MindaRender

final class ProjectTable: NSTableView, NSTableViewDataSource, NSTableViewDelegate {
    private let editor: EditorSession
    private let pane: SchedulePane
    private var scene: ScheduleScene?
    private var currentColumns = Set<PlanColumn>()
    private var applying = false
    private var revision = -1

    init(editor: EditorSession, pane: SchedulePane) {
        self.editor = editor
        self.pane = pane
        super.init(frame: CGRect(x: 0, y: 0, width: 365, height: 380))
        delegate = self
        dataSource = self
        style = .plain
        columnAutoresizingStyle = .noColumnAutoresizing
        usesAutomaticRowHeights = false
        rowSizeStyle = .custom
        rowHeight = ScheduleLayout.rowHeight
        intercellSpacing = NSSize(width: 6, height: 0)
        usesAlternatingRowBackgroundColors = true
        allowsMultipleSelection = true
        allowsColumnReordering = true
        allowsColumnResizing = true
        allowsEmptySelection = true
        target = self
        doubleAction = #selector(editClicked)
        setAccessibilityLabel(String(localized: "Project tasks"))
        setAccessibilityIdentifier("project-table")
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func refresh(scene next: ScheduleScene?, columns: Set<PlanColumn>, selection: [IdeaID], revision: Int) {
        applying = true
        defer { applying = false }
        let changed = columns != currentColumns
        if changed {
            currentColumns = columns
            for item in tableColumns {
                if let field = PlanColumn(rawValue: item.identifier.rawValue), !columns.contains(field) {
                    removeTableColumn(item)
                }
            }
            let existing = Set(tableColumns.map(\.identifier.rawValue))
            for field in PlanColumn.allCases where columns.contains(field) && !existing.contains(field.rawValue) {
                let item = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(field.rawValue))
                item.title = field.name
                item.width = field.width
                item.minWidth = field == .title ? 112 : 54
                item.resizingMask = .userResizingMask
                item.headerToolTip = field.hint
                addTableColumn(item)
            }
        }
        let replaced = changed || self.revision != revision || scene?.rowPositions != next?.rowPositions
        scene = next
        self.revision = revision
        if replaced { reloadData() }
        let ids = IndexSet(selection.compactMap { next?.rowPositions[$0] })
        if selectedRowIndexes != ids { selectRowIndexes(ids, byExtendingSelection: false) }
    }

    func numberOfRows(in tableView: NSTableView) -> Int { scene?.layout.rows.count ?? 0 }
    private func key(_ row: Int) -> IdeaID? {
        guard let rows = scene?.layout.rows, rows.indices.contains(row) else { return nil }
        return rows[row].id
    }
    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard let scene, let identifier = tableColumn?.identifier,
            let field = PlanColumn(rawValue: identifier.rawValue),
            let id = key(row), let idea = scene.idea(id)
        else { return nil }
        let cell = makeView(withIdentifier: identifier, owner: self) as? ProjectCell ?? ProjectCell(frame: .zero)
        cell.identifier = identifier
        cell.configure(
            editor: editor, idea: idea, field: field, row: scene.layout.rows[row], version: revision,
            conflict: scene.layout.conflicts.contains(id))
        cell.toolTip = scene.map.scheduleOptions.hints ? scene.description(of: id) : nil
        return cell
    }
    func tableViewSelectionDidChange(_ notification: Notification) {
        guard !applying, editor.draft == nil else { return }
        editor.activate(.project)
        let keys = selectedRowIndexes.compactMap(key)
        if pane.linking != nil, let id = keys.last { editor.selectPlanned(id, in: pane); return }
        var ordered = editor.selection.filter(keys.contains)
        ordered.append(contentsOf: keys.filter { !ordered.contains($0) })
        editor.setSelection(ordered, reveal: true)
    }
    override func becomeFirstResponder() -> Bool {
        editor.activate(.project)
        return super.becomeFirstResponder()
    }
    override func mouseDown(with event: NSEvent) {
        editor.activate(.project)
        super.mouseDown(with: event)
    }
    @objc private func editClicked() {
        guard clickedRow >= 0, clickedColumn >= 0,
            let cell = view(atColumn: clickedColumn, row: clickedRow, makeIfNecessary: true) as? ProjectCell
        else { return }
        if !cell.startEditing() { editor.openTask() }
    }

    override func keyDown(with event: NSEvent) {
        if event.modifierFlags.intersection([.command, .control, .option]).isEmpty {
            switch event.keyCode {
            case 36, 49, 76: editor.openTask(); return
            case 51, 117: editor.unplan(); return
            case 123: editor.navigatePlanning(.left, in: pane); return
            case 124: editor.navigatePlanning(.right, in: pane); return
            case 53: pane.cancelLink(); return
            default: break
            }
        }
        super.keyDown(with: event)
    }
    override func menu(for event: NSEvent) -> NSMenu? {
        let hit = row(at: convert(event.locationInWindow, from: nil))
        guard let id = key(hit) else { return nil }
        editor.activate(.project)
        if !editor.selection.contains(id) { editor.select(id) }
        let menu = NSMenu()
        func command(_ name: String, _ action: Selector) {
            menu.addItem(withTitle: name, action: action, keyEquivalent: "").target = self
        }
        command("Task Details…", #selector(details))
        command("New Subtask…", #selector(subtask))
        if editor.hasTaskSelection { command("Remove Schedule", #selector(clearSchedule)) }
        menu.addItem(.separator())
        command("Move Earlier", #selector(earlier))
        command("Move Later", #selector(later))
        command("Indent", #selector(indentTask))
        command("Outdent", #selector(outdentTask))
        return menu
    }
    @objc private func details() { editor.openTask() }
    @objc private func subtask() { editor.newPlan(.task, under: editor.primary) }
    @objc private func clearSchedule() { editor.unplan() }
    @objc private func earlier() { editor.reorder(-1) }
    @objc private func later() { editor.reorder(1) }
    @objc private func indentTask() { editor.indent(out: false) }
    @objc private func outdentTask() { editor.indent(out: true) }
}

private final class ProjectCell: NSTableCellView, NSTextFieldDelegate {
    private weak var editor: EditorSession?
    private let label = NSTextField(labelWithString: "")
    private let toggle = NSButton()
    private let warning = NSImageView()
    private var indent: CGFloat = 0
    private var key = ""
    private var field = PlanColumn.title
    private var original = ""
    private var revision = -1

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        addSubview(label)
        textField = label
        label.delegate = self
        label.lineBreakMode = .byTruncatingTail
        label.usesSingleLineMode = true
        label.focusRingType = .default
        addSubview(toggle)
        toggle.isBordered = false
        toggle.target = self
        toggle.action = #selector(fold)
        toggle.imagePosition = .imageOnly
        addSubview(warning)
        warning.image = NSImage(
            systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: "Dependency conflict")
        warning.contentTintColor = .systemRed
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        let leading = min(indent, max(0, bounds.width - 80))
        toggle.frame = CGRect(x: leading, y: bounds.midY - 9, width: 18, height: 18)
        let x: CGFloat = field == .title ? leading + 19 : 3
        let reserve: CGFloat = warning.isHidden ? 2 : 22
        warning.frame = CGRect(x: bounds.maxX - 19, y: bounds.midY - 8, width: 16, height: 16)
        label.frame = CGRect(x: x, y: bounds.midY - 9, width: max(0, bounds.width - reserve - x), height: 18)
    }
    func configure(
        editor: EditorSession, idea: Idea, field: PlanColumn, row: ProjectRow, version: Int, conflict: Bool
    ) {
        self.editor = editor
        self.field = field
        key = row.id
        revision = version
        indent = min(9, CGFloat(row.depth)) * 11
        toggle.isHidden = field != .title || !row.hasChildren
        let action = idea.collapsed ? String(localized: "Expand") : String(localized: "Collapse")
        toggle.image = NSImage(
            systemSymbolName: idea.collapsed ? "chevron.right" : "chevron.down", accessibilityDescription: action)
        toggle.setAccessibilityLabel(
            String(
                localized: "\(action) \(idea.title)",
                comment: "Expand or collapse a named task in the project table"))
        warning.isHidden = field != .title || !conflict
        original = field.value(idea, range: row.range)
        // An unscheduled row has no editable date. Expose an actual value
        // for sighted and spoken review, even on the alternating row tint.
        let noDate = (field == .start || field == .finish) && original.isEmpty && !field.editable(idea)
        label.stringValue = noDate ? String(localized: "Not scheduled") : original
        label.placeholderString = field == .title ? "Untitled" : ""
        label.textColor = .labelColor
        label.font =
            field == .title
            ? .systemFont(ofSize: 13, weight: row.hasChildren ? .semibold : .regular)
            : .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        label.isEditable = field.editable(idea)
        label.isSelectable = label.isEditable
        label.setAccessibilityLabel(field.name)
        label.setAccessibilityHelp(field.hint)
        label.setAccessibilityIdentifier("project-" + field.rawValue)
        needsLayout = true
    }
    func startEditing() -> Bool {
        guard label.isEditable else { return false }
        label.selectText(nil)
        return true
    }
    func controlTextDidEndEditing(_ obj: Notification) {
        guard let editor, original != label.stringValue else { return }
        if !editor.editCell(key, column: field, text: label.stringValue, revision: revision) {
            label.stringValue = original
        }
    }
    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
        if command == #selector(cancelOperation(_:)) {
            label.abortEditing()
            label.stringValue = original
            window?.makeFirstResponder(superview?.superview)
            return true
        }
        return false
    }
    @objc private func fold() {
        editor?.activate(.project)
        editor?.select(key)
        editor?.fold()
    }
}
