import AppKit
import MindaCore
import MindaGeometry
import MindaRender

extension MapCanvas: NSMenuItemValidation {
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

    @objc private func invokeCommand(_ item: NSMenuItem) {
        (item.representedObject as? CanvasAction)?.action()
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard editor.draft == nil else { return nil }
        focus()
        let at = editor.camera.world(convert(event.locationInWindow, from: nil))
        let hit = editor.scene?.hit(at, tolerance: 7 / editor.camera.scale)
        if let hit, !editor.selection.contains(hit) { editor.select(hit) }
        let menu = NSMenu()
        func add(_ title: String, _ symbol: String, _ action: @escaping @MainActor () -> Void) {
            let item = NSMenuItem(title: title, action: #selector(invokeCommand(_:)), keyEquivalent: "")
            item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            item.target = self
            item.representedObject = CanvasAction(action)
            menu.addItem(item)
        }
        if let id = editor.scene?.picture(at: at), let picture = editor.displayFile.map.picture(id) {
            editor.selectPicture(id, inspect: false)
            add("Show Picture Inspector", "sidebar.right") { [weak editor] in editor?.inspector = true }
            add("Replace Image…", "photo") { [weak editor] in editor?.chooseImage(.replace(id)) }
            add("Save Image…", "square.and.arrow.up") { [weak editor] in editor?.savePicture(picture) }
            add("Copy", "doc.on.doc") { [weak editor] in editor?.copy() }
            add("Delete Picture", "trash") { [weak editor] in editor?.delete() }
            return menu
        }
        if let hit {
            editor.pictureID = nil
            add("Edit Idea", "pencil") { [weak editor] in
                editor?.select(hit); editor?.rename()
            }
            if editor.canStructure {
                add("Add Branch", "plus") { [weak editor] in editor?.insert() }
                add("Add Box", "plus.rectangle") { [weak editor] in editor?.insert(kind: .box) }
            }
            if editor.canSplice, let idea = editor.current,
                idea.kind == .branch || idea.kind == .box && idea.imageKey == nil
            {
                let open = idea.kind == .branch
                add(open ? "Convert to Box" : "Convert to Branch", "arrow.triangle.2.circlepath") {
                    [weak editor] in
                    editor?.convert(open ? .box : .branch)
                }
            }
            if editor.canFold {
                add(
                    editor.current?.collapsed == true ? "Expand Branch" : "Collapse Branch",
                    "chevron.up.chevron.down"
                ) { [weak editor] in editor?.fold() }
            }
            let pin = editor.current?.pinned != true
            add(pin ? "Pin" : "Unpin", pin ? "pin" : "pin.slash") { [weak editor] in editor?.pin(pin) }
            if editor.canSwap {
                add("Swap Locations", "arrow.left.arrow.right") { [weak editor] in editor?.swap() }
            }
            add("Notes…", "note.text") { [weak editor] in editor?.showContent(.notes) }
            add("Links and Files…", "paperclip") { [weak editor] in editor?.showContent(.files) }
            add("Show Inspector", "sidebar.right") { [weak editor] in editor?.inspector = true }
            add("Focus on Branch", "scope") { [weak editor] in editor?.focusSelection() }
            menu.addItem(.separator())
            if editor.canDelete { add("Cut", "scissors") { [weak editor] in editor?.cut() } }
            add("Copy", "doc.on.doc") { [weak editor] in editor?.copy() }
            add("Paste", "doc.on.clipboard") { [weak editor] in editor?.paste() }
            add("Duplicate", "plus.square.on.square") { [weak editor] in editor?.duplicate() }
            if editor.canDelete {
                menu.addItem(.separator())
                if editor.canSplice {
                    add("Delete and Keep Children", "arrow.up.left.and.arrow.down.right") { [weak editor] in
                        editor?.deleteKeepingChildren()
                    }
                }
                add("Delete", "trash") { [weak editor] in editor?.delete() }
            }
        } else {
            add("Add Central Idea", "rectangle") { [weak editor] in editor?.createRoot(.central, at: at) }
            add("Add Floating Text", "textformat") { [weak editor] in editor?.createRoot(.floating, at: at) }
            menu.addItem(.separator())
            add("Show All Ideas", "eye") { [weak editor] in editor?.showAll() }
            add("Zoom to Fit", "viewfinder") { [weak editor] in editor?.fit() }
        }
        return menu
    }
}

private final class CanvasAction {
    let action: @MainActor () -> Void
    init(_ action: @escaping @MainActor () -> Void) { self.action = action }
}
