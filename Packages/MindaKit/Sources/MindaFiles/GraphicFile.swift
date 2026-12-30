import Foundation
import MindaCore
import MindaRender

public enum GraphicFormat: String, Sendable, CaseIterable {
    case png, jpg, pdf, svg, svgz
    public var vector: Bool { self == .svg || self == .svgz }
}

public enum GraphicFile {
    public static func write(_ drawing: Artwork, format: GraphicFormat, size: ArtworkSize, embed: Bool = true)
        throws -> ExchangeFile
    {
        try Task.checkCancellation()
        let bytes: Data
        switch format {
        case .png: bytes = try MapImage.encode(drawing.image(size))
        case .jpg: bytes = try drawing.jpeg(size)
        case .pdf: bytes = try drawing.pdf(size)
        case .svg, .svgz:
            let vector = try drawing.svg(size, embed: embed)
            let data = try format == .svgz ? Gzip.encoded(vector.data) : vector.data
            if embed {
                bytes = data
            } else {
                var files = vector.images
                files["Map." + format.rawValue] = data
                bytes = try MapArchive.pack(files)
            }
        }
        try Task.checkCancellation()
        return ExchangeFile(data: bytes)
    }
}
