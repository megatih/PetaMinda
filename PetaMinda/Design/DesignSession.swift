import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import MindaRender

nonisolated enum DesignScope: String, CaseIterable, Identifiable, Sendable {
    case map = "Entire Map", selected = "Selection", trees = "Selected Trees"
    var id: Self { self }
}

nonisolated struct DesignValues: Sendable, Equatable {
    var design: MapDesign
    var parts = DesignPart.all
    var scope: DesignScope = .map
    var arrange = false
    var included: Set<DesignPart> { scope == .map ? parts : parts.subtracting([.layout]) }
}

nonisolated struct DesignPreview: Sendable {
    let session: UUID
    let values: DesignValues
    let file: MapFile
    let image: CGImage
}

nonisolated struct DesignSession: Identifiable, Sendable {
    let id = UUID()
    let initial: DesignValues
    private let file: MapFile
    private let revision: Int
    private let owner: UUID
    let ids: [IdeaID]

    @MainActor init(_ editor: EditorSession) {
        file = editor.document.file
        initial = DesignValues(design: MapDesign.current(editor.document.file.map), parts: [])
        owner = editor.dragSessionID
        revision = editor.document.revision
        ids = editor.selection
    }

    @concurrent func preview(_ values: DesignValues) async throws -> DesignPreview {
        try Task.checkCancellation()
        var next = file
        if !values.included.isEmpty {
            try next.map.apply(
                values.design, parts: values.included,
                to: values.scope == .map ? nil : Set(ids), descendants: values.scope == .trees)
        }
        if values.arrange, values.included.contains(.layout) {
            try next.map.arrange(measuring: MapScene.measuredLabels(next.map))
        }
        try Task.checkCancellation()
        let scene = try MapScene(next)
        let scale = min(1460 / max(1, scene.bounds.width), 900 / max(1, scene.bounds.height))
        let size = CGSize(
            width: max(280, ceil(scene.bounds.width * scale) + 88),
            height: max(190, ceil(scene.bounds.height * scale) + 88))
        let image = try scene.image(size: size, padding: 44)
        try Task.checkCancellation()
        return DesignPreview(session: id, values: values, file: next, image: image)
    }

    @MainActor func apply(_ preview: DesignPreview, to editor: EditorSession) throws {
        guard owner == editor.dragSessionID, preview.session == id, editor.document.revision == revision,
            ids == editor.selection, editor.draft == nil, !editor.document.isLocked
        else { throw LocalIssue.stale }
        guard editor.edit("Apply Theme", { file in file = preview.file }) else { throw MapError.invalidGraph }
        if preview.values.arrange && preview.values.included.contains(.layout) { editor.fit() }
    }
}
