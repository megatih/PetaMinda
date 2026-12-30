import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry

extension SlideScene {
    public func image(frame: PresentationFrame, size: CGSize, reducedMotion: Bool = false) throws -> CGImage {
        guard (1...16384).contains(size.width), (1...16384).contains(size.height),
            size.width * size.height <= 64_000_000,
            let width = Int(exactly: size.width), let height = Int(exactly: size.height),
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw MapError.limitExceeded }
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: 1, y: -1)
        try draw(frame, in: context, size: size, reducedMotion: reducedMotion)
        guard let result = context.makeImage() else { throw MapError.invalidFile }
        return result
    }
    public func png(index: Int, size: CGSize = CGSize(width: 1920, height: 1080)) throws -> Data {
        try MapImage.encode(image(frame: PresentationFrame(index: index), size: size))
    }

    public func pdf(size: CGSize = CGSize(width: 960, height: 540), only: IndexSet? = nil) throws -> Data {
        try Task.checkCancellation()
        let chosen = only ?? IndexSet(integersIn: deck.slides.indices)
        guard let first = chosen.first, let last = chosen.last, first >= 0, last < deck.slides.count else {
            throw PresentationError.invalidSelection
        }
        guard (1...16384).contains(size.width), (1...16384).contains(size.height), chosen.count <= 4096 else {
            throw MapError.limitExceeded
        }
        var area = CGRect(origin: .zero, size: size)
        let data = NSMutableData()
        guard let destination = CGDataConsumer(data: data),
            let context = CGContext(consumer: destination, mediaBox: &area, nil)
        else { throw MapError.invalidFile }
        for index in chosen {
            try Task.checkCancellation()
            try autoreleasepool {
                context.beginPDFPage(nil)
                defer { context.endPDFPage() }
                context.translateBy(x: 0, y: size.height)
                context.scaleBy(x: 1, y: -1)
                try draw(PresentationFrame(index: index), in: context, size: size)
            }
            guard data.length <= 256 * 1024 * 1024 else { throw MapError.limitExceeded }
        }
        context.closePDF()
        return data as Data
    }
}
