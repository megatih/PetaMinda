import CoreGraphics
import Foundation
import MindaCore

public struct TableRenderer {
    public let size: CGSize
    public let scale: CGFloat
    let sheet: GridSheet
    let values: [[String]]
    let widths: [CGFloat]
    let rowHeight: CGFloat = 31

    public init(_ sheet: GridSheet) throws {
        try sheet.validate()
        self.sheet = sheet
        let rows = sheet.values()
        values = rows
        widths = (0..<sheet.columns).map { c in
            let length = rows.reduce(0) { max($0, $1[c].prefix(42).count) }
            return max(90, min(CGFloat(length) * 9 + 22, 300))
        }
        let width = widths.reduce(0, +)
        let height = rowHeight * CGFloat(sheet.rows)
        size = CGSize(width: width, height: height)
        scale = min(2, 4096 / max(width, height))
    }

    public func png() throws -> Data {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let cg = CGContext(
                data: nil, width: Int(ceil(size.width * scale)), height: Int(ceil(size.height * scale)),
                bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw MapError.limitExceeded }
        cg.translateBy(x: 0, y: size.height * scale)
        cg.scaleBy(x: scale, y: -scale)
        draw(in: cg)
        guard let image = cg.makeImage() else { throw MapError.invalidFile }
        return try MapImage.encode(image)
    }

    public func draw(in cg: CGContext) {
        let writer = TypeLayout()
        cg.saveGState()
        defer { cg.restoreGState() }
        cg.setLineWidth(0.8)
        cg.setStrokeColor(.mapColor("#CDD8DF"))
        for row in values.indices {
            var x: CGFloat = 0
            let header = row == 0 && sheet.header
            let paper = header ? sheet.accent : (sheet.banded && row.isMultiple(of: 2) ? "#F1F6F7" : "#FFFFFF")
            for column in widths.indices {
                let width = widths[column]
                let cell = CGRect(x: x, y: CGFloat(row) * rowHeight, width: width, height: rowHeight)
                x += width
                let cellStyle = sheet.styles[CellAddress(row, column).name] ?? CellAppearance()
                cg.setFillColor(.mapColor(cellStyle.fill ?? paper))
                cg.fill(cell)
                cg.stroke(cell)
                let value = values[row][column]
                guard !value.isEmpty else { continue }
                var style = IdeaStyle()
                style.fontSize = 15
                style.bold = cellStyle.bold || header
                style.italic = cellStyle.italic
                style.underline = cellStyle.underline
                style.alignment = cellStyle.alignment ?? (Double(value) == nil ? "left" : "right")
                let path = writer.box(String(value.prefix(512)), style: style, rect: cell.insetBy(dx: 5, dy: 1)) {
                    $0.graphic.draw(in: cg)
                }
                cg.setFillColor(.mapColor(cellStyle.text ?? (header ? "#FFFFFF" : "#20314A")))
                cg.addPath(path)
                cg.fillPath()
            }
        }
    }
}
