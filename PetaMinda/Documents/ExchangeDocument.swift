import Foundation
import MindaCore
import MindaFiles
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    nonisolated static let imxMap = UTType(importedAs: "io.github.megatih.petaminda.imx", conformingTo: .zip)
    nonisolated static let imtxTemplates = UTType(
        importedAs: "io.github.megatih.petaminda.imtx", conformingTo: .zip)
}

nonisolated enum ExchangeContent: Sendable {
    case map(MapFile)
    case catalog([TemplateEntry])

    static func read(_ data: Data, type: UTType) throws -> ExchangeContent {
        if type == .imtxTemplates || type.preferredFilenameExtension?.lowercased() == "imtx" {
            return .catalog(try IMXReader.collection(data))
        }
        guard type == .imxMap || type.preferredFilenameExtension?.lowercased() == "imx" else {
            throw MapError.invalidFile
        }
        return .map(try IMXReader.read(data))
    }
}

/// Legacy files are view-only input sources. Only MapDocument ever provides a writer.
@Observable
final class ExchangeDocument: ReadableDocument {
    // The Open panel classifies a file using the preferred type on this Mac.
    // Another viewer may supply that type. Use all declarations for this exact
    // extension and still validate the archive contents before opening it.
    nonisolated static let readableContentTypes: [UTType] = {
        var types: [UTType] = [.imxMap, .imtxTemplates]
        for ext in ["imx", "imtx"] {
            for type in UTType.types(tag: ext, tagClass: .filenameExtension, conformingTo: nil)
            where type.preferredFilenameExtension?.lowercased() == ext && !types.contains(type) {
                types.append(type)
            }
        }
        return types
    }()
    private(set) var contents: ExchangeContent?

    nonisolated func reader(configuration: sending ReadConfiguration)
        -> sending FileWrapperDocumentReader<ExchangeContent>
    {
        let type = configuration.contentType
        return FileWrapperDocumentReader(configuration) { wrapper in
            guard wrapper.isRegularFile, let data = wrapper.regularFileContents else { throw MapError.invalidFile }
            return try ExchangeContent.read(data, type: type)
        }
    }

    func apply(snapshot: sending ExchangeContent, previous: sending ExchangeContent?) async throws {
        contents = snapshot
    }
}
