import CoreGraphics
import Foundation
import MindaCore
import MindaRender

/// Contact sheets contain only original marker drawings from the public catalog.
func writeMarkerSheets(to directory: URL) throws {
    let markers = MapMarker.allCases
    let rows = (markers.count + 9) / 10
    for scale in [1, 2] {
        let box = 44 * scale, w = box * 10, h = box * rows
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw MapError.limitExceeded }
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: w, height: h))
        for (index, marker) in markers.enumerated() {
            let rect = CGRect(
                x: index % 10 * box + 6 * scale, y: h - (index / 10 + 1) * box + 6 * scale, width: 32 * scale,
                height: 32 * scale)
            context.draw(try marker.image(side: 32 * scale), in: rect)
        }
        guard let result = context.makeImage() else { throw MapError.invalidFile }
        try MapImage.encode(result).write(to: directory.appending(path: "markers-\(scale)x.png"), options: .atomic)
    }
}
