import CoreGraphics
import Foundation
import ImageIO
import MindaCore

struct OutlineImage {
    let data: Data
    let size: CGSize

    init?(_ data: Data) {
        guard data.count <= MapFile.attachmentLimit,
            data.starts(with: [137, 80, 78, 71, 13, 10, 26, 10]) || data.starts(with: [255, 216, 255])
                || data.starts(with: "GIF8".utf8),
            let source = CGImageSourceCreateWithData(data as CFData, nil),
            CGImageSourceGetStatus(source) == .statusComplete,
            let info = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let w = info[kCGImagePropertyPixelWidth] as? Int, let h = info[kCGImagePropertyPixelHeight] as? Int,
            (1...32_768).contains(w), (1...32_768).contains(h), w * h <= 64_000_000
        else { return nil }
        size = CGSize(width: w, height: h)
        self.data = data
    }
}

struct OutlineContainer {
    let plain: Data?
    let files: [String: Data]
    private let index: [String: String]
    init(_ data: Data) throws {
        if data.starts(with: [80, 75]) {
            files = try MapArchive.unpack(data)
            plain = nil
        } else if data.starts(with: [31, 139]) {
            files = try NovaArchive.contents(data)
            plain = nil
        } else {
            guard data.count <= 64 * 1024 * 1024 else { throw MapError.limitExceeded }
            files = [:]
            plain = data
        }
        var names = [String: String]()
        for path in files.keys {
            let key = path.lowercased()
            guard
                ![".protected", "meta-inf/encryption.xml", "encryption.xml", "meta-inf/encryption.json"].contains(
                    key)
            else { throw MapError.unsupportedVersion }
            guard names.updateValue(path, forKey: key) == nil else { throw MapError.invalidFile }
        }
        index = names
    }
    subscript(_ member: String) -> Data? { index[member.lowercased()].flatMap { files[$0] } }

    func document(_ names: String...) throws -> Data {
        if let plain { return plain }
        for name in names {
            if let exact = self[name] { return exact }
            let ending = "/" + name.lowercased()
            let candidates = index.keys.filter { $0.hasSuffix(ending) }
            if candidates.count == 1, let key = candidates.first, let member = self[key] { return member }
        }
        throw MapError.invalidFile
    }
    func image(at address: String) -> OutlineImage? {
        var member = address.removingPercentEncoding ?? address
        if let scheme = ["mmarch://", "mmarch:", "xap:", "xap://"].sorted(by: { $0.count > $1.count }).first(
            where: member.hasPrefix)
        {
            member = String(member.dropFirst(scheme.count))
        }
        guard ArchivePath.valid(member), let bytes = files[member] else { return nil }
        return OutlineImage(bytes)
    }
}

extension OutlineAssembly {
    func image(_ url: String?, in archive: OutlineContainer) -> OutlineImage? {
        guard let url else { return nil }
        guard let image = archive.image(at: url) else { warnings.insert(.incomplete); return nil }
        return image
    }
}
