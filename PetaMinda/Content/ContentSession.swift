import Foundation
import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

enum ContentTool: String, Identifiable, CaseIterable {
    case notes, comments, files, tags, icons, audio
    var id: Self { self }
    var title: String {
        switch self {
        case .notes: "Notes"
        case .comments: "Comments"
        case .files: "Links and Files"
        case .tags: "Tags"
        case .icons: "Icon Library"
        case .audio: "Audio Notes"
        }
    }
    var symbol: String {
        switch self {
        case .notes: "note.text"
        case .comments: "bubble.left.and.bubble.right"
        case .files: "paperclip"
        case .tags: "tag"
        case .icons: "face.smiling"
        case .audio: "waveform"
        }
    }
}

extension EditorSession {
    func recordNote() {
        guard draft == nil, let id = primary, contentTool == nil else { return }
        recordRequest = id
        contentTool = .audio
    }

    func takeRecordRequest(for id: IdeaID) -> Bool {
        defer { recordRequest = nil }
        return recordRequest == id && primary == id && contentTool == .audio && !document.isLocked
    }

    func showContent(_ tool: ContentTool) {
        guard draft == nil, primary != nil else { return }
        recordRequest = nil
        contentTool = tool
    }

    func writeNote(_ note: MapNote, to id: IdeaID) {
        edit("Edit Notes") { file in
            try file.map.modify(id) { $0.content.note = note.text.isEmpty ? nil : note }
        }
    }

    var hasComments: Bool {
        document.file.map.ideas.contains { !$0.content.comments.isEmpty }
    }

    func addComment(_ text: String, author: String) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, let primary else { return }
        edit("Add Comment") { file in
            try file.map.modify(primary) { $0.content.comments.append(MapComment(value, author: author)) }
        }
    }

    func deleteComment(_ id: UUID) {
        guard let primary else { return }
        edit("Delete Comment") { file in
            try file.map.modify(primary) { $0.content.comments.removeAll { $0.id == id } }
        }
    }

    func clearComments() {
        edit("Delete All Comments") { file in
            for i in file.map.ideas.indices where !file.map.ideas[i].content.comments.isEmpty {
                file.map.ideas[i].content.comments = []
            }
        }
    }

    func revealIdeas(_ ids: [IdeaID]) {
        guard !ids.isEmpty, draft == nil else { return }
        if focusID != nil { showMap() }
        if let visible = scene?.layout.index.visible, !Set(ids).isSubset(of: Set(visible)) {
            guard edit("Reveal Ideas", { file in try file.map.setHidden(false, ids: Set(ids)) }) else { return }
        }
        setSelection(ids, reveal: true)
    }

    func findComment(backward: Bool) {
        let map = document.file.map
        guard let index = try? map.index() else { return }
        let ids = backward ? Array(index.traversal.reversed()) : index.traversal
        let cut = primary.flatMap { ids.firstIndex(of: $0) }.map { $0 + 1 } ?? 0
        let match = (ids[cut...] + ids[..<cut]).first { id in
            guard let slot = index.positions[id] else { return false }
            return !map.ideas[slot].content.comments.isEmpty
        }
        if let match { revealIdeas([match]) }
    }

    func saveLink(_ link: MapLink, to id: IdeaID) {
        edit("Edit Link") { file in
            try file.map.modify(id) { idea in
                if let i = idea.content.links.firstIndex(where: { $0.id == link.id }) {
                    idea.content.links[i] = link
                } else {
                    idea.content.links.append(link)
                }
            }
        }
    }

    func embed(_ data: Data, name: String, to owner: IdeaID, audio: Bool = false, seconds: Double? = nil) {
        edit(audio ? "Add Audio Note" : "Attach File") { file in
            try file.attach(data, name: name, to: owner, audio: audio, seconds: seconds)
        }
    }

    func deleteLink(_ id: UUID) {
        guard let primary else { return }
        edit("Remove Link") { file in
            try file.map.modify(primary) { $0.content.links.removeAll { $0.id == id } }
        }
    }

    func showTaskBadges(_ choice: TaskBadgeMode) {
        edit("Change Task Badges") { $0.map.taskBadges = choice }
    }
    func toggleDetail(_ detail: DetailKind) {
        edit("Change Visible Content") { file in
            if !file.map.hiddenDetails.insert(detail).inserted {
                file.map.hiddenDetails.remove(detail)
            }
        }
    }
}
