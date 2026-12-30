import Foundation
import MindaCore
import MindaFiles
import MindaRender
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    nonisolated static let petaMinda = UTType(
        exportedAs: "io.github.megatih.petaminda.map", conformingTo: .package
    )
}

/// File coordination, version management, autosave and native document windows are owned by SwiftUI.
@Observable
final class MapDocument: SwiftUI.Document {
    nonisolated static let readableContentTypes: [UTType] = [.petaMinda]
    private(set) var file: MapFile
    private(set) var revision = 0

    nonisolated init(_ file: MapFile = MapFile()) {
        self._file = file
    }

    nonisolated func reader(configuration: sending ReadConfiguration) -> sending FileWrapperDocumentReader<MapFile>
    {
        FileWrapperDocumentReader(configuration) { wrapper in
            try NativePackage.decode(wrapper)
        }
    }

    nonisolated func writer(configuration: sending WriteConfiguration)
        -> sending FileWrapperDocumentWriter<MapFile>
    {
        FileWrapperDocumentWriter(configuration) { value, _ in
            try Self.package(value)
        }
    }

    nonisolated static func package(_ value: MapFile) throws -> FileWrapper {
        let preview: Data?
        do {
            preview = try value.map.metadata["model"] == nil ? MapScene(value).png() : MapPreview(value).png()
        } catch MapError.limitExceeded {
            preview = nil
        }
        return try NativePackage.encode(value, preview: preview)
    }

    func snapshot(contentType: UTType) async throws -> sending MapFile {
        file
    }

    func apply(snapshot: sending MapFile, previous: sending MapFile?) async throws {
        try snapshot.validate()
        file = snapshot
        revision += 1
    }

    func edit(_ name: String, undo: UndoManager?, _ mutation: (inout MapFile) throws -> Void) throws {
        let changed = try file.edited(mutation)
        guard changed != file else { return }
        replace(with: changed, name: name, undo: undo)
    }

    private func replace(with next: MapFile, name: String, undo: UndoManager?) {
        let old = file
        undo?.registerUndo(withTarget: self) { [weak undo] document in
            document.replace(with: old, name: name, undo: undo)
        }
        undo?.setActionName(name)
        file = next
        revision += 1
    }
}
