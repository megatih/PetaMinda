import CoreGraphics
import Foundation
import ImageIO
import MindaCore
import UniformTypeIdentifiers

extension Artwork {
    public func image(_ options: ArtworkSize) throws -> CGImage {
        try Task.checkCancellation()
        let size = try dimensions(options)
        guard size.width * size.height <= 64_000_000,
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let cg = CGContext(
                data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw MapError.limitExceeded }
        cg.translateBy(x: 0, y: size.height)
        cg.scaleBy(x: 1, y: -1)
        try draw(in: cg, camera: transform(size), size: size, transparent: options.transparent)
        guard let image = cg.makeImage() else { throw MapError.invalidFile }
        return image
    }
    public func jpeg(_ options: ArtworkSize) throws -> Data {
        guard (0...1).contains(options.quality) else { throw MapError.limitExceeded }
        var opaque = options
        opaque.transparent = false
        let source = try image(opaque)
        let data = NSMutableData()
        guard let writer = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil)
        else { throw MapError.invalidFile }
        CGImageDestinationAddImage(
            writer, source, [kCGImageDestinationLossyCompressionQuality: options.quality] as CFDictionary)
        guard CGImageDestinationFinalize(writer) else { throw MapError.invalidFile }
        return data as Data
    }

    public func pdf(_ options: ArtworkSize) throws -> Data {
        try Task.checkCancellation()
        let size = try dimensions(options)
        var page = CGRect(origin: .zero, size: size)
        let data = NSMutableData()
        guard let consumer = CGDataConsumer(data: data),
            let cg = CGContext(consumer: consumer, mediaBox: &page, [kCGPDFContextTitle: title] as CFDictionary)
        else { throw MapError.invalidFile }
        cg.beginPDFPage(nil)
        do {
            defer { cg.endPDFPage(); cg.closePDF() }
            cg.translateBy(x: 0, y: size.height)
            cg.scaleBy(x: 1, y: -1)
            try draw(in: cg, camera: transform(size), size: size, transparent: options.transparent)
        }
        guard data.length <= 256 * 1024 * 1024 else { throw MapError.limitExceeded }
        return data as Data
    }
}
