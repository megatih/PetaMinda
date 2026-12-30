import Foundation
import MindaCore
import MindaFiles
import MindaRender
import UniformTypeIdentifiers

nonisolated enum SlideOutputKind: String, CaseIterable, Sendable {
    case movie = "Movie", pdf = "PDF", png = "Slide PNG", images = "All Images"
    var type: UTType {
        switch self {
        case .movie: .mpeg4Movie;
        case .pdf: .pdf;
        case .png: .png;
        case .images: .zip
        }
    }
    var suffix: String {
        switch self {
        case .movie: "mp4";
        case .pdf: "pdf";
        case .png: "png";
        case .images: "zip"
        }
    }
}

nonisolated enum SlideTransfer {
    static func valid(_ destination: URL, for kind: SlideOutputKind, source: URL?) -> Bool {
        guard destination.isFileURL, destination.pathExtension.lowercased() == kind.suffix else { return false }
        guard let source else { return true }
        let file = destination.resolvingSymlinksInPath().standardizedFileURL.pathComponents
        let document = source.resolvingSymlinksInPath().standardizedFileURL.pathComponents
        return !file.starts(with: document, by: { $0.caseInsensitiveCompare($1) == .orderedSame })
    }
    @concurrent static func stills(
        _ file: MapFile, deck: SlideDeck, options: MovieOptions, kind: SlideOutputKind, slots: IndexSet,
        progress: @escaping MovieWriter.Progress = { _ in }
    ) async throws -> Data {
        try Task.checkCancellation()
        guard let first = slots.first, let last = slots.last, first >= 0, last < deck.slides.count else {
            throw PresentationError.invalidSelection
        }
        let scene = try SlideScene(file, deck: deck)
        switch kind {
        case .movie: throw MapError.invalidFile
        case .png: return try scene.png(index: first, size: options.format.size)
        case .pdf: return try scene.pdf(only: slots)
        case .images:
            guard slots.count <= 4096 else { throw MapError.limitExceeded }
            var entries = [String: Data]()
            var left = MapArchive.maximumSize / 2
            for (n, i) in slots.enumerated() {
                try Task.checkCancellation()
                let data = try autoreleasepool { try scene.png(index: i, size: options.format.size) }
                left -= data.count
                guard left >= 0 else { throw MapError.limitExceeded }
                entries[String(format: "Slide %04d.png", i + 1)] = data
                if n % 4 == 0 || n + 1 == slots.count { progress(Double(n + 1) / Double(slots.count) * 0.9) }
            }
            return try MapArchive.pack(entries)
        }
    }
}
