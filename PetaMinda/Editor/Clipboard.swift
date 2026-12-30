import AppKit
import MindaCore
import MindaGeometry
import MindaRender

extension NSPasteboard.PasteboardType {
    static let mapFragment = NSPasteboard.PasteboardType("io.github.megatih.petaminda.fragment")
}

enum PasteMode { case best, text, style, separate }

extension EditorSession {
    @discardableResult
    func copy(to board: NSPasteboard = .general, subtrees: Bool = true) -> Bool {
        if pictureID != nil { return copyPicture(to: board) }
        guard ready else { return false }
        do {
            let part = try MapFragment(document.file, ids: Set(selection), subtrees: subtrees)
            let item = NSPasteboardItem()
            guard item.setData(try part.encoded(), forType: .mapFragment),
                item.setString(part.outline, forType: .string)
            else { throw MapError.invalidFile }
            board.clearContents()
            guard board.writeObjects([item]) else {
                issue = "The clipboard could not accept this selection."
                return false
            }
            return true
        } catch { issue = error.localizedDescription; return false }
    }

    func cut(to board: NSPasteboard = .general) {
        guard canDelete, copy(to: board) else { return }
        if pictureID != nil { delete(); return }
        let ids = Set(selection)
        edit("Cut Ideas", reflow: true) { try $0.map.remove(ids) }
    }

    func paste(from board: NSPasteboard = .general, mode: PasteMode = .best) {
        guard draft == nil else { return }
        do {
            let part: MapFragment
            if mode != .text, let data = board.data(forType: .mapFragment) {
                part = try MapFragment.decode(data)
            } else if mode == .best, let bytes = board.data(forType: .png) ?? board.data(forType: .tiff) {
                try placeImage(bytes, as: .floating(defaultImagePoint))
                return
            } else {
                guard mode != .style, let text = board.string(forType: .string) else { return }
                part = try MapFragment(outline: text)
            }
            if mode == .style {
                guard let source = part.map.ideas.first, ready else { return }
                editSelection("Paste Style") { idea in
                    idea.style = source.style
                    idea.labelRuns = nil
                    idea.richTitle = nil
                    idea.attributes["manualStroke"] = "true"
                }
            } else {
                let destination = mode == .separate || current?.kind == .flow ? nil : primary
                paste(part, into: destination)
            }
        } catch { issue = error.localizedDescription }
    }

    func paste(_ part: MapFragment, into parent: IdeaID?, at point: CGPoint? = nil, name: String = "Paste Ideas") {
        var created: [IdeaID] = []
        if parent == nil { showMap() }
        guard edit(name, reflow: point == nil, { file in created = try file.paste(part, into: parent, at: point) })
        else { return }
        setSelection(created, reveal: true)
    }

    func duplicate() {
        guard ready, let tree = scene?.layout.index else { return }
        do {
            let group = Set(selection)
            let roots = tree.topmost(in: group)
            let fragment = try MapFragment(document.file, ids: group)
            if let start = fragment.map.ideas.first {
                let parent = roots.first.flatMap { tree.parents[$0] }
                let places = tree.descendants(of: group).compactMap { scene?.regions[$0] }
                let bounds = places.reduce(CGRect.null) { $0.union($1) }
                let offset = CGSize(width: 18, height: max(68, bounds.height + 38))
                paste(fragment, into: parent, at: start.position.offset(by: offset), name: "Duplicate Ideas")
            }
        } catch { issue = error.localizedDescription }
    }
}
