import AppKit
import Foundation
import MindaCore
import MindaFiles
import MindaRender

enum LibraryPlacement: String, CaseIterable, Identifiable {
    case document = "New Document"
    case branch = "Under Selection"
    case floating = "Floating"
    case attach = "Attach to Selection"
    case central = "Central Image"
    case background = "Background"
    var id: Self { self }
}

struct LibrarySelection {
    let session: UUID
    let revision: Int
    let ids: [IdeaID]
    let picture: String?
    init(_ editor: EditorSession) {
        session = editor.dragSessionID
        revision = editor.document.revision
        ids = editor.selection
        picture = editor.pictureID
    }

    func check(_ editor: EditorSession) throws {
        guard session == editor.dragSessionID, editor.draft == nil, !editor.document.isLocked,
            ids == editor.selection,
            revision == editor.document.revision, picture == editor.pictureID
        else { throw LocalIssue.stale }
    }

    func capture(_ kind: LibraryKind, editor: EditorSession) async throws -> LibraryCapture {
        try check(editor)
        let value = try await Self.capture(
            kind, file: editor.document.file, ids: Set(ids),
            picture: picture, key: editor.document.key)
        try check(editor)
        return value
    }

    @concurrent private static func capture(
        _ kind: LibraryKind, file: MapFile, ids: Set<IdeaID>,
        picture: String?, key: DocumentKey?
    ) async throws -> LibraryCapture {
        switch kind {
        case .template: return try LibraryCapture(template: file, key: key)
        case .part: return try LibraryCapture(part: file, selection: ids, key: key)
        case .image:
            guard let picture, let target = file.map.picture(picture), let data = file.resources[target.key]
            else { throw MapError.missingResource }
            return try LibraryCapture(image: data, credit: file.map.artworkCredits[target.key], key: key)
        }
    }

    func insert(_ copy: LibraryCopy, as place: LibraryPlacement, editor: EditorSession) throws {
        try check(editor)
        editor.issue = nil
        switch copy.kind {
        case .template: throw LibraryError.wrongKind
        case .part:
            guard place == .floating || (place == .branch && ids.count == 1) else { throw LibraryError.wrongKind }
            let part = try copy.fragment(floating: place == .floating)
            let target = place == .branch ? ids.last : nil
            editor.paste(
                part, into: target, at: target == nil ? editor.defaultImagePoint : nil, name: "Insert Map Part")
        case .image:
            let placement: PicturePlacement
            switch place {
            case .attach:
                guard let id = ids.last, ids.count == 1 else { throw MapError.missingIdea }
                placement = .attached(id)
            case .central:
                guard let id = editor.document.file.map.ideas.first(where: { $0.kind == .central })?.id
                else { throw MapError.missingIdea }
                placement = .idea(id)
            case .floating: placement = .floating(editor.defaultImagePoint)
            case .background: placement = .background
            default: throw LibraryError.wrongKind
            }
            try editor.placeImage(copy.artwork(), as: placement, credit: copy.artworkCredit)
        }
        if let message = editor.issue {
            editor.issue = nil
            throw LibraryActionError(message: message)
        }
    }
}

private struct LibraryActionError: LocalizedError {
    let message: String
    nonisolated var errorDescription: String? { message }
}

@Observable final class LibrarySession {
    private static let personal: MapLibrary = {
        #if DEBUG
            if let value = UserDefaults.standard.string(forKey: "PetaMindaTemporaryLibrary"),
                let id = UUID(uuidString: value)
            {
                return MapLibrary(
                    at: URL.temporaryDirectory.appending(
                        path: "LibraryTests-" + id.uuidString, directoryHint: .isDirectory))
            }
        #endif
        return MapLibrary(
            at: URL.applicationSupportDirectory.appending(path: "PetaMinda/Library", directoryHint: .isDirectory))
    }()
    let store: MapLibrary
    private(set) var index = LibraryIndex()
    @ObservationIgnored private let images = NSCache<NSString, CGImage>()

    init(store: MapLibrary? = nil) {
        self.store = store ?? Self.personal
        images.totalCostLimit = 32 * 1024 * 1024
        images.countLimit = 120
    }

    func reload() async throws { index = try await store.index() }

    func update(_ change: LibraryUpdate) async throws {
        do { index = try await store.update(change, revision: index.revision) } catch LibraryError.stale {
            try await reload(); throw LibraryError.stale
        }
    }

    @discardableResult
    func add(_ value: LibraryCapture, label: LibraryLabel) async throws -> LibraryEntry {
        do { index = try await store.add(value, label: label, revision: index.revision) } catch LibraryError.stale
        { try await reload(); throw LibraryError.stale }
        guard let entry = index.entries.last else { throw LibraryError.missing }
        return entry
    }

    func image(_ entry: LibraryEntry) async throws -> CGImage? {
        guard !entry.locked else { return nil }
        let key = entry.id.uuidString as NSString
        if let cached = images.object(forKey: key) { return cached }
        guard let data = try await store.preview(entry) else { return nil }
        let image = try await Self.decode(data)
        try Task.checkCancellation()
        images.setObject(image, forKey: key, cost: image.bytesPerRow * image.height)
        return image
    }

    @concurrent private static func decode(_ data: Data) async throws -> CGImage {
        guard let image = MapImage.decode(data, longestSide: 1000) else { throw LocalIssue.invalidMedia }
        return image
    }
}

nonisolated struct GuidePreview: Sendable {
    let request: GuidedMap
    let file: MapFile
    let image: CGImage
    let canFinish: Bool

    @concurrent static func prepare(_ guide: GuidedMap) async throws -> Self {
        let file: MapFile
        let valid: Bool
        do {
            file = try guide.build()
            valid = true
        } catch GuideIssue.empty {
            file = try guide.build(preview: true)
            valid = false
        } catch GuideIssue.topic {
            file = try guide.build(preview: true)
            valid = false
        }
        let image = try MapScene(file).image(size: CGSize(width: 1040, height: 800), padding: 65)
        try Task.checkCancellation()
        return Self(request: guide, file: file, image: image, canFinish: valid)
    }
}
