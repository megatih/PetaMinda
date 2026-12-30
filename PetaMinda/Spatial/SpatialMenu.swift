import AppKit
import MindaCore
import MindaGeometry
import MindaRender

extension SpatialCanvas: NSMenuItemValidation {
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
        let point = convert(event.locationInWindow, from: nil)
        let menu = NSMenu()
        func add(_ name: String, _ symbol: String, _ action: @escaping @MainActor () -> Void) {
            let item = NSMenuItem(title: name, action: #selector(invokeCommand(_:)), keyEquivalent: "")
            item.target = self
            item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            item.representedObject = CanvasAction(action)
            menu.addItem(item)
        }
        if let target = projection?.hit(point) {
            if !editor.selection.contains(target) || !editor.ready { editor.select(target) }
            add("Edit Idea", "pencil") { [weak editor] in
                editor?.select(target); editor?.rename()
            }
            if editor.canStructure {
                add("Add Child", "plus") { [weak editor] in editor?.insert() }
                add("Add Sibling", "arrow.turn.down.right") { [weak editor] in editor?.insert(peer: true) }
            }
            if editor.canFold {
                add(editor.current?.collapsed == true ? "Expand" : "Collapse", "chevron.up.chevron.down") {
                    [weak editor] in editor?.fold()
                }
            }
            add("Choose 3D Object…", "cube") { [weak editor] in editor?.space.library = true }
            add("Fit Selection", "viewfinder.circle") { [weak editor] in
                if let editor { editor.space.fit(on: Set(editor.selection)) }
            }
            add("Focus Here", "scope") { [weak editor] in
                editor?.select(target); editor?.focusSelection(); editor?.space.fit()
            }
            add("Add Image…", "photo") { [weak editor] in editor?.chooseImage(.attached(target)) }
            add("Show Inspector", "sidebar.right") { [weak editor] in editor?.inspector = true }
            menu.addItem(.separator())
            if editor.canDelete { add("Cut", "scissors") { [weak editor] in editor?.cut() } }
            add("Copy", "doc.on.doc") { [weak editor] in editor?.copy() }
            add("Paste", "doc.on.clipboard") { [weak editor] in editor?.paste() }
            if editor.canDelete { add("Delete", "trash") { [weak editor] in editor?.delete() } }
            menu.addItem(.separator())
        }
        if editor.focusID != nil {
            add("Show Everything", "arrow.up.left.and.down.right.magnifyingglass") { [weak editor] in
                editor?.showMap(); editor?.space.fit()
            }
        }
        add("Zoom to Fit", "viewfinder") { [weak editor] in editor?.space.fit() }
        add("Reset Camera", "arrow.counterclockwise") { [weak editor] in editor?.space.reset() }
        return menu
    }
}
