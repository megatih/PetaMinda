import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

struct MapOutline: View {
    @Bindable var editor: EditorSession

    var body: some View {
        OutlineBridge(editor: editor)
            .safeAreaInset(edge: .top) {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    TextField("Filter outline", text: $editor.search).textFieldStyle(.plain)
                        .accessibilityIdentifier("outline-filter")
                        .accessibilityLabel("Filter outline")
                    if !editor.search.isEmpty {
                        Button("Clear outline filter", systemImage: "xmark.circle.fill") { editor.search = "" }
                            .buttonStyle(.plain).labelStyle(.iconOnly)
                    }
                }.padding(7).background(.quinary, in: RoundedRectangle(cornerRadius: 8)).padding(9)
            }
            .overlay {
                if !editor.search.isEmpty
                    && !editor.presentedMap.ideas.contains(where: {
                        $0.title.localizedStandardContains(editor.search)
                    })
                {
                    ContentUnavailableView.search(text: editor.search)
                }
            }
    }
}

private struct OutlineBridge: NSViewRepresentable {
    let editor: EditorSession
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.documentView = IdeaOutline(editor: editor)
        return scroll
    }
    func updateNSView(_ scroll: NSScrollView, context: Context) {
        (scroll.documentView as? IdeaOutline)?.present(
            map: editor.presentedMap, tree: editor.scene?.layout.index,
            revision: editor.document.revision, focus: editor.focusID, draft: editor.draft?.id,
            filter: editor.search, selection: editor.selection)
    }
}

/// Use stable reference items for AppKit's expansion and drag bookkeeping.
/// The document graph remains the single owner of hierarchy and disclosure state.
private final class IdeaOutline: NSOutlineView, NSOutlineViewDataSource, NSOutlineViewDelegate {
    final class Row: NSObject {
        let key: IdeaID
        init(_ id: IdeaID) { key = id }
    }
    private static let moving = NSPasteboard.PasteboardType("io.github.megatih.petaminda.outline-move")
    private let editor: EditorSession
    private var rows = [IdeaID: Row]()
    private var roots = [Row]()
    private var children = [IdeaID: [Row]]()
    private var items = [IdeaID: Idea]()
    private var applying = false
    private var version = -1
    private var draft: IdeaID?
    private var focus: IdeaID?
    private var query = ""
    private var displayed = [IdeaID]()
    private let key = NSUserInterfaceItemIdentifier("Idea")

    init(editor: EditorSession) {
        self.editor = editor
        super.init(frame: .zero)
        let column = NSTableColumn(identifier: key)
        column.resizingMask = .autoresizingMask
        column.minWidth = 105
        addTableColumn(column)
        outlineTableColumn = column
        headerView = nil
        style = .sourceList
        backgroundColor = .clear
        indentationPerLevel = 12
        indentationMarkerFollowsCell = true
        rowHeight = 28
        usesAutomaticRowHeights = false
        allowsMultipleSelection = true
        allowsEmptySelection = true
        autoresizesOutlineColumn = true
        columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        setAccessibilityIdentifier("map-outline")
        setAccessibilityLabel(String(localized: "Ideas"))
        setAccessibilityHelp(
            String(
                localized: "Drag an idea onto another to make it a child. Use the Map menu to change its level."))
        target = self
        doubleAction = #selector(renameIdea)
        registerForDraggedTypes([Self.moving])
        setDraggingSourceOperationMask(.move, forLocal: true)
        setDraggingSourceOperationMask([], forLocal: false)
        dataSource = self
        delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func present(
        map: MindMap, tree: GraphIndex?, revision: Int, focus: IdeaID?, draft: IdeaID?, filter: String,
        selection: [IdeaID]
    ) {
        guard let tree else { return }
        applying = true
        defer { applying = false }
        let rebuild =
            version != revision || self.draft != draft || self.focus != focus || filter != query
            || tree.visible != displayed
        if rebuild {
            version = revision
            self.focus = focus
            self.draft = draft
            query = filter
            displayed = tree.visible
            var allowed = Set(tree.visible)
            if !query.isEmpty {
                let matching = allowed.filter { id in
                    guard let i = tree.positions[id] else { return false }
                    return map.ideas[i].title.localizedStandardContains(filter)
                }
                allowed = matching.union(tree.ancestors(of: matching))
            }
            rows = rows.filter { allowed.contains($0.key) }
            items.removeAll(keepingCapacity: true)
            children.removeAll(keepingCapacity: true)
            roots.removeAll(keepingCapacity: true)
            for id in tree.visible where allowed.contains(id) {
                guard let slot = tree.positions[id] else { continue }
                let row = rows[id] ?? Row(id)
                rows[id] = row
                items[id] = map.ideas[slot]
                if let parent = tree.parents[id] {
                    children[parent, default: []].append(row)
                } else {
                    roots.append(row)
                }
            }
            reloadData()
            for id in tree.visible {
                guard let item = rows[id], let idea = items[id] else { continue }
                if idea.collapsed {
                    if isItemExpanded(item) { collapseItem(item) }
                } else if children[id] != nil && !isItemExpanded(item) {
                    expandItem(item)
                }
            }
            sizeLastColumnToFit()
        }
        let ids = selection.compactMap { rows[$0] }.map { row(forItem: $0) }.filter { $0 >= 0 }
        let chosen = IndexSet(ids)
        if selectedRowIndexes != chosen || rebuild {
            selectRowIndexes(chosen, byExtendingSelection: false)
            if let last = ids.last { scrollRowToVisible(last) }
        }
    }

    private func childList(_ item: Any?) -> [Row] {
        guard let row = item as? Row else { return roots }
        return children[row.key] ?? []
    }
    func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
        childList(item).count
    }
    func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
        childList(item)[index]
    }
    func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
        guard let row = item as? Row else { return false }
        return children[row.key] != nil
            || (items[row.key]?.collapsed == true && editor.scene?.layout.index.children[row.key] != nil)
    }

    func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
        guard let row = item as? Row, let idea = items[row.key] else { return nil }
        let cell = makeView(withIdentifier: key, owner: self) as? OutlineLabel ?? OutlineLabel(frame: .zero)
        cell.identifier = key
        cell.configure(idea)
        return cell
    }

    func outlineViewSelectionDidChange(_ notification: Notification) {
        guard !applying, draft == nil else { return }
        let updated = selectedRowIndexes.compactMap { (item(atRow: $0) as? Row)?.key }
        let retained = editor.selection.filter(Set(updated).contains)
        let existing = Set(retained)
        editor.setSelection(retained + updated.filter { !existing.contains($0) }, reveal: true)
    }

    private func disclose(_ notification: Notification, collapsed: Bool) {
        guard !applying, let node = notification.userInfo?["NSObject"] as? Row,
            items[node.key]?.collapsed != collapsed
        else { return }
        editor.select(node.key)
        editor.fold()
    }
    func outlineViewItemDidExpand(_ notification: Notification) { disclose(notification, collapsed: false) }
    func outlineViewItemDidCollapse(_ notification: Notification) { disclose(notification, collapsed: true) }

    func outlineView(_ outlineView: NSOutlineView, pasteboardWriterForItem item: Any) -> (any NSPasteboardWriting)?
    {
        guard let row = item as? Row, draft == nil, items[row.key]?.kind != .flow else { return nil }
        let value = IdeaTransfer(window: editor.dragSessionID, revision: version, ids: [row.key])
        guard let bytes = try? JSONEncoder().encode(value) else { return nil }
        let item = NSPasteboardItem()
        item.setData(bytes, forType: Self.moving)
        return item
    }

    private func moves(_ info: any NSDraggingInfo) -> [IdeaTransfer] {
        guard info.draggingSource as? IdeaOutline === self,
            let values = info.draggingPasteboard.pasteboardItems, values.count <= 20_000
        else { return [] }
        return values.compactMap { entry in
            guard let bytes = entry.data(forType: Self.moving), bytes.count <= 8192 else { return nil }
            return try? JSONDecoder().decode(IdeaTransfer.self, from: bytes)
        }
    }

    func outlineView(
        _ outlineView: NSOutlineView, validateDrop info: any NSDraggingInfo, proposedItem item: Any?,
        proposedChildIndex index: Int
    ) -> NSDragOperation {
        guard let target = item as? Row, editor.allowedTransfer(moves(info), onto: target.key) != nil else {
            return []
        }
        return .move
    }

    func outlineView(
        _ outlineView: NSOutlineView, acceptDrop info: any NSDraggingInfo, item: Any?, childIndex index: Int
    ) -> Bool {
        guard let target = item as? Row else { return false }
        return editor.accept(moves(info), on: target.key, at: index < 0 ? nil : index)
    }

    @objc private func renameIdea() { if clickedRow >= 0 { editor.rename() } }
    @objc private func addIdea() { editor.insert() }
    @objc private func moveEarlier() { editor.reorder(-1) }
    @objc private func moveLater() { editor.reorder(1) }
    @objc private func toggleChildren() { editor.fold() }
    @objc private func focusBranch() { editor.focusSelection() }
    @objc private func detachIdea() { editor.detach() }
    @objc func copy(_ sender: Any?) { editor.copy() }
    @objc func cut(_ sender: Any?) { editor.cut() }
    @objc func paste(_ sender: Any?) { editor.paste() }

    override func menu(for event: NSEvent) -> NSMenu? {
        let index = row(at: convert(event.locationInWindow, from: nil))
        guard index >= 0 else { return nil }
        if !selectedRowIndexes.contains(index) {
            selectRowIndexes(IndexSet(integer: index), byExtendingSelection: false)
        }
        let menu = NSMenu()
        func command(_ text: String, _ selector: Selector) {
            menu.addItem(withTitle: text, action: selector, keyEquivalent: "").target = self
        }
        command("Edit Idea", #selector(editIdea))
        command("Add Branch", #selector(addIdea))
        if editor.canFold {
            command(editor.current?.collapsed == true ? "Expand" : "Collapse", #selector(toggleChildren))
        }
        command("Focus on Branch", #selector(focusBranch))
        menu.addItem(.separator())
        command("Move Earlier", #selector(moveEarlier))
        command("Move Later", #selector(moveLater))
        if editor.canSplice { command("Make Central Idea", #selector(detachIdea)) }
        menu.addItem(.separator())
        command("Copy", #selector(copy(_:)))
        command("Paste", #selector(paste(_:)))
        return menu
    }
    @objc private func editIdea() { editor.rename() }
    override func keyDown(with event: NSEvent) {
        if event.modifierFlags.intersection([.command, .control, .option]).isEmpty {
            switch event.keyCode {
            case 36, 49, 76: editor.rename(); return
            case 51, 117: editor.delete(); return
            default: break
            }
        }
        super.keyDown(with: event)
    }
}

private final class OutlineLabel: NSTableCellView {
    let dot = NSView()
    let label = NSTextField(labelWithString: "")
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        dot.wantsLayer = true
        dot.layer?.cornerRadius = 4.5
        label.lineBreakMode = .byTruncatingTail
        label.maximumNumberOfLines = 1
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        for view in [dot, label] { view.translatesAutoresizingMaskIntoConstraints = false; addSubview(view) }
        textField = label
        NSLayoutConstraint.activate([
            dot.widthAnchor.constraint(equalToConstant: 9), dot.heightAnchor.constraint(equalToConstant: 9),
            dot.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            dot.centerYAnchor.constraint(equalTo: centerYAnchor),
            label.leadingAnchor.constraint(equalTo: dot.trailingAnchor, constant: 7),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -5),
        ])
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }
    func configure(_ idea: Idea) {
        label.stringValue = idea.title.isEmpty ? "Untitled idea" : idea.title
        label.font = .systemFont(ofSize: NSFont.systemFontSize, weight: idea.parent == nil ? .semibold : .regular)
        dot.layer?.backgroundColor = CGColor.mapColor(idea.style.ink)
        label.setAccessibilityIdentifier("outline-\(idea.id)")
        toolTip = label.stringValue
    }
}
