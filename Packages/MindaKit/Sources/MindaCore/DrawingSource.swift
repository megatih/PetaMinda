import CoreGraphics
import Foundation

public enum DrawingKind: String, Sendable, Codable {
    case sketch = "org.petaminda.sketch.v1"
    case table = "org.petaminda.table.v1"
    public static let sizeLimit = 48 * 1024 * 1024
}

extension Picture {
    public var sourceType: DrawingKind? { editor.flatMap(DrawingKind.init(rawValue:)) }
}

extension MapFile {
    public func source(for picture: Picture) throws -> Data {
        guard let key = picture.sourceKey, let data = resources[key] else { throw MapError.missingResource }
        guard data.count <= DrawingKind.sizeLimit else { throw MapError.limitExceeded }
        return data
    }

    @discardableResult
    public mutating func saveDrawing(
        _ type: DrawingKind, source: Data, render: Data, size: CGSize, placement: PicturePlacement
    ) throws -> String {
        guard !source.isEmpty else { throw MapError.invalidFile }
        guard source.count <= DrawingKind.sizeLimit else { throw MapError.limitExceeded }
        let previous: String?
        switch placement {
        case .attached, .floating: previous = nil
        case .replace(let old): previous = type == .table ? map.picture(old)?.workbook : nil
        default: throw MapError.invalidGraph
        }
        guard
            let id = try insertPicture(
                render, size: size, placement: placement, preferredWidth: type == .table ? 360 : 240)
        else {
            throw MapError.invalidGraph
        }
        let key = mediaKey(for: source)
        resources[key] = source
        try map.modifyPicture(id) { item in
            item.sourceKey = key
            item.workbook = previous
            item.editor = type.rawValue
        }
        return id
    }
}
