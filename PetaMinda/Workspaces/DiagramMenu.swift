import AppKit
import MindaCore
import MindaGeometry
import MindaRender

extension DiagramCanvas: NSMenuItemValidation {
    @objc func copy(_ sender: Any?) { editor.copy() }
    @objc func cut(_ sender: Any?) { editor.cut() }
    @objc func paste(_ sender: Any?) { editor.paste() }
    @objc func pasteAsPlainText(_ sender: Any?) { editor.paste(mode: .text) }
    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(copy(_:)): return editor.ready || editor.pictureID != nil
        case #selector(cut(_:)): return editor.canDelete
        case #selector(paste(_:)), #selector(pasteAsPlainText(_:)):
            return editor.draft == nil
                && NSPasteboard.general.availableType(from: [.mapFragment, .string, .png, .tiff]) != nil
        default: return true
        }
    }
    @objc private func invokeCommand(_ item: NSMenuItem) { (item.representedObject as? CanvasAction)?.action() }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard editor.draft == nil else { return nil }
        pane.takeFocus()
        let world = pane.camera.world(convert(event.locationInWindow, from: nil))
        let menu = NSMenu()
        func add(_ name: String, _ symbol: String, _ action: @escaping @MainActor () -> Void) {
            let item = NSMenuItem(title: name, action: #selector(invokeCommand(_:)), keyEquivalent: "")
            item.target = self
            item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            item.representedObject = CanvasAction(action)
            menu.addItem(item)
        }
        if let target = pane.scene?.layout.hit(world) {
            if !editor.selection.contains(target) || !editor.ready { editor.select(target) }
            add("Edit Idea", "pencil") { [weak editor] in
                editor?.select(target); editor?.rename()
            }
            if editor.canStructure {
                add(pane.kind == .organization ? "Add Report" : "Add Child", "plus") { [weak editor] in
                    editor?.insert()
                }
                add("Add Sibling", "arrow.turn.down.right") { [weak editor] in editor?.insert(peer: true) }
            }
            if pane.kind == .brainstorm {
                add("Make Group", "square.stack") { [weak editor] in
                    editor?.changeCards("Make Group") { $0.card = .group }
                }
                add("Make List", "list.bullet") { [weak editor] in
                    editor?.changeCards("Make List") { $0.card = .list }
                }
            }
            if editor.canFold {
                add(editor.current?.collapsed == true ? "Expand" : "Collapse", "chevron.up.chevron.down") {
                    [weak editor] in editor?.fold()
                }
            }
            add("Focus Here", "scope") { [weak editor, weak pane] in
                if let pane { editor?.focusDiagram(on: target, in: pane) }
            }
            if pane.kind != .radial {
                add("Add Image…", "photo") { [weak editor] in editor?.chooseImage(.attached(target)) }
            }
            add("Show Inspector", "sidebar.right") { [weak editor] in editor?.inspector = true }
            menu.addItem(.separator())
            if editor.canDelete { add("Cut", "scissors") { [weak editor] in editor?.cut() } }
            add("Copy", "doc.on.doc") { [weak editor] in editor?.copy() }
            add("Paste", "doc.on.clipboard") { [weak editor] in editor?.paste() }
            if editor.canDelete { add("Delete", "trash") { [weak editor] in editor?.delete() } }
            menu.addItem(.separator())
        }
        if pane.focus != nil {
            add("Clear Focus", "arrow.up.left.and.down.right.magnifyingglass") { [weak editor, weak pane] in
                if let pane { editor?.focusDiagram(on: nil, in: pane) }
            }
        }
        add("Zoom to Fit", "viewfinder") { [weak pane] in pane?.fit() }
        return menu
    }
}
