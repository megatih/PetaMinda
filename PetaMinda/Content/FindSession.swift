import Foundation
import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

@Observable final class FindState {
    struct Request: Equatable {
        let query: MapSearch
        let revision: Int
    }
    var visible = false
    var query = MapSearch()
    var replacing = false
    var replacement = ""
    var hits = [SearchHit]()
    var filtered = false
    var focus = 0
    var error: String?
    var result: Request?
    var completed: Request?
}

extension EditorSession {
    var findRequest: FindState.Request { .init(query: find.query, revision: document.revision) }
    var canReplace: Bool {
        find.visible && find.result == findRequest && !find.hits.isEmpty && !find.query.regex
            && !find.query.wholeWord && !find.query.text.isEmpty
            && (find.query.field == .all || find.query.field == .title) && draft == nil
    }
    func openFind(replace: Bool = false) {
        guard draft == nil else { return }
        find.replacing = replace
        if replace {
            find.query.field = .title
            find.query.regex = false
            find.query.wholeWord = false
        }
        find.visible = true
        find.focus += 1
    }

    func closeFind() {
        find.visible = false
        find.hits.removeAll()
        find.error = nil
        find.result = nil
        find.completed = nil
        find.filtered = false
        revealed = []
        reproject()
        canvas?.focus()
    }

    /// Apply view-only changes before constructing the shared display list.
    /// Results refer to IDs, never to slots in the unfiltered map.
    func projected(_ file: MapFile) throws -> MapFile {
        var view = file
        if find.filtered, let result = find.result {
            do {
                view = try file.filter(Set(find.hits.map(\.id)), mode: result.query.mode)
            } catch SearchError.noResults {
                // Keep an editable canvas and report the empty projection.
                find.error = SearchError.noResults.localizedDescription
            }
        } else if !revealed.isEmpty {
            let valid = revealed.intersection(file.map.ideas.map(\.id))
            view = try file.revealing(valid)
        }
        if let focusID, try !view.map.index().visible.contains(focusID) { self.focusID = nil }
        return try view.focused(on: focusID)
    }
    func reproject() {
        let old = selection
        redraw()
        setSelection(old)
        if !hasSelection { select(scene?.layout.index.visible.first) }
    }

    @concurrent private static func runFind(_ query: MapSearch, in map: MindMap) async throws -> [SearchHit] {
        try map.find(query)
    }

    func findNow() async {
        guard find.visible else { return }
        let request = findRequest
        do {
            let hits = try await Self.runFind(request.query, in: document.file.map)
            guard !Task.isCancelled, find.visible, findRequest == request else { return }
            let newQuery = request.query != find.result?.query
            find.hits = hits
            find.result = request
            find.completed = request
            find.error = nil
            if request.query.isEmpty { find.filtered = false }
            if newQuery, !request.query.isEmpty { focusID = nil; search = "" }
            revealed = []
            if find.filtered || hits.isEmpty || newQuery { reproject() }
            if newQuery, let match = hits.first, scene?.regions[match.id] != nil || !find.filtered {
                visitMatches([match.id])
            }
        } catch {
            guard !Task.isCancelled, find.visible, findRequest == request else { return }
            find.error = error.localizedDescription
            find.completed = request
        }
    }

    func setFiltered(_ value: Bool) {
        guard !value || (find.result == findRequest && !find.query.isEmpty) else { return }
        revealed = []
        focusID = nil
        find.filtered = value
        if find.result == findRequest { find.error = nil }
        reproject()
        fit()
    }

    func visitMatches(_ ids: [IdeaID]) {
        guard !ids.isEmpty, draft == nil else { return }
        if focusID != nil || !Set(ids).isSubset(of: Set(scene?.layout.index.visible ?? [])) {
            focusID = nil
            find.filtered = false
            revealed = Set(ids)
            reproject()
        }
        setSelection(ids, reveal: true)
    }
    func stepHit(_ step: Int) {
        if !find.visible { openFind(); return }
        let count = find.hits.count
        guard count > 0, find.result == findRequest else { return }
        let at = find.hits.firstIndex { $0.id == primary } ?? (step > 0 ? -1 : 0)
        visitMatches([find.hits[(at + step + count) % count].id])
    }
    func selectMatches() { visitMatches(find.hits.map(\.id)) }
    func replaceTitles(all: Bool) {
        guard canReplace else { return }
        let query = find.query
        let ids = Set(find.hits.map(\.id)).filter { all || $0 == primary }
        edit("Replace in Titles", reflow: true) {
            try $0.map.replaceTitles(query.text, with: find.replacement, in: ids, matchCase: query.matchCase)
        }
    }

    func saveFilter(_ name: String) {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, !find.query.isEmpty, find.result == findRequest else { return }
        let value = SavedFilter(name: cleaned, search: find.query)
        edit("Save Filter") { $0.map.savedFilters.append(value) }
    }
    func deleteFilter(_ id: UUID) {
        edit("Delete Filter") { $0.map.savedFilters.removeAll { $0.id == id } }
    }
}
