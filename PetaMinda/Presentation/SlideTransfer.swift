import Foundation
import MindaCore
import MindaFiles
import MindaRender
import UniformTypeIdentifiers

nonisolated enum SlideOutputKind: String, CaseIterable, Sendable {
    case movie = "Movie", pdf = "PDF", png = "Slide PNG", images = "All Images", powerPoint = "PowerPoint",
        classic = "PowerPoint 97–2003", openSlides = "OpenDocument Slides"
    var office: Bool { self == .powerPoint || self == .classic || self == .openSlides }
    var type: UTType {
        switch self {
        case .movie: .mpeg4Movie;
        case .pdf: .pdf;
        case .png: .png;
        case .images: .zip
        case .powerPoint, .classic, .openSlides: UTType(filenameExtension: suffix) ?? .data
        }
    }
    var suffix: String {
        switch self {
        case .movie: "mp4";
        case .pdf: "pdf";
        case .png: "png";
        case .images: "zip"
        case .powerPoint: "pptx"
        case .classic: "ppt"
        case .openSlides: "odp"
        }
    }
}

nonisolated enum SlideTransfer {
    static func valid(_ destination: URL, for kind: SlideOutputKind, source: URL?, importedFrom: URL? = nil)
        -> Bool
    {
        MapOutput.valid(destination, suffix: kind.suffix, source: source, importedFrom: importedFrom)
    }
    @concurrent static func stills(
        _ file: MapFile, deck: SlideDeck, options: MovieOptions, kind: SlideOutputKind, slots: IndexSet,
        office: OfficeOptions = OfficeOptions(),
        progress: @escaping MovieWriter.Progress = { _ in }
    ) async throws -> Data {
        try Task.checkCancellation()
        guard let first = slots.first, let last = slots.last, first >= 0, last < deck.slides.count else {
            throw PresentationError.invalidSelection
        }
        let scene = try SlideScene(file, deck: deck)
        switch kind {
        case .movie: throw MapError.invalidFile
        case .powerPoint, .classic, .openSlides:
            return try OfficeWriter.presentation(
                file, deck: deck, format: kind == .powerPoint ? .pptx : (kind == .classic ? .ppt : .odp),
                selection: slots, options: office
            ).data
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
