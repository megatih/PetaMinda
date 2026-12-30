import CryptoKit
import Foundation
import MindaCore

/// Version 1 uses a fixed KDF configuration. A file cannot request arbitrary
/// derivation work. The purpose, version and salt are all authenticated.
public struct ProtectedMap: Sendable {
    public struct Unlocked: Sendable {
        public let file: MapFile
        public let key: DocumentKey
    }
    enum Purpose: UInt8 { case native = 1, travel = 2 }
    static let member = "Protected.pmeta"
    static let prefix = Data("PetaMinda".utf8)
    private static let version: UInt8 = 1
    private static let headerSize = prefix.count + 2 + DocumentKey.saltSize
    private static let overhead = 28
    private static let maximum = 532 * 1024 * 1024
    private let purpose: Purpose
    public let bytes: Data

    public init(_ file: MapFile, key: DocumentKey) throws {
        try Task.checkCancellation()
        let contents = try EnclosedPackage(file)
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        try self.init(data: encoder.encode(contents), purpose: .native, key: key)
    }

    public init(travel archive: Data, password: String) throws {
        guard archive.count <= MapArchive.maximumSize else { throw MapError.limitExceeded }
        try self.init(data: archive, purpose: .travel, key: DocumentKey(password: password))
    }

    private init(data: Data, purpose: Purpose, key: DocumentKey) throws {
        try Task.checkCancellation()
        guard !data.isEmpty, data.count <= Self.maximum else { throw MapError.limitExceeded }
        let header = Self.prefix + [Self.version, purpose.rawValue] + key.salt
        let box = try AES.GCM.seal(data, using: key.material, authenticating: header)
        guard let combined = box.combined else { throw ProtectionError.platform }
        try Task.checkCancellation()
        bytes = header + combined
        self.purpose = purpose
    }

    private init(bytes: Data, purpose: Purpose) throws {
        guard bytes.starts(with: Self.prefix), bytes.count > Self.headerSize + Self.overhead,
            bytes.count <= Self.headerSize + Self.overhead + Self.maximum
        else { throw MapError.invalidFile }
        let version = bytes.startIndex + Self.prefix.count
        guard bytes[version] == Self.version else { throw MapError.unsupportedVersion }
        guard bytes[version + 1] == purpose.rawValue else { throw MapError.invalidFile }
        self.bytes = bytes
        self.purpose = purpose
    }

    public init(document bytes: Data) throws {
        try self.init(bytes: bytes, purpose: .native)
    }

    public static func native(in package: FileWrapper) throws -> Self? {
        guard package.isDirectory, let members = package.fileWrappers else { throw MapError.invalidFile }
        guard let entry = members[member] else { return nil }
        guard members.count == 1, entry.isRegularFile, let data = entry.regularFileContents else {
            throw MapError.invalidFile
        }
        return try Self(bytes: data, purpose: .native)
    }

    public static func travel(_ data: Data) throws -> Self? {
        guard data.starts(with: prefix) else { return nil }
        return try Self(bytes: data, purpose: .travel)
    }

    public func package() throws -> FileWrapper {
        guard purpose == .native else { throw MapError.invalidFile }
        return FileWrapper(directoryWithFileWrappers: [Self.member: FileWrapper(regularFileWithContents: bytes)])
    }

    private var header: Data { bytes.prefix(Self.headerSize) }
    private var salt: Data { Data(header.suffix(DocumentKey.saltSize)) }

    public func unlock(password: String) throws -> Unlocked {
        let key = try DocumentKey(password: password, salt: salt)
        let file = try read(key: key)
        // A portable archive becomes a new native document with its own key and salt.
        let editorKey = try purpose == .travel ? DocumentKey(password: password) : key
        return Unlocked(file: file, key: editorKey)
    }

    public func read(key: DocumentKey) throws -> MapFile {
        try Task.checkCancellation()
        guard key.salt == salt else { throw ProtectionError.credentials }
        let data: Data
        do {
            let box = try AES.GCM.SealedBox(combined: bytes.dropFirst(Self.headerSize))
            data = try AES.GCM.open(box, using: key.material, authenticating: header)
        } catch { throw ProtectionError.credentials }
        try Task.checkCancellation()
        switch purpose {
        case .travel: return try TravelPack.read(data)
        case .native:
            guard let payload = try? PropertyListDecoder().decode(EnclosedPackage.self, from: data)
            else { throw MapError.invalidFile }
            return try payload.contents()
        }
    }
}

/// Keep native schema validation and migrations identical to plain packages.
/// The encrypted contents omit the map preview. Never expand URLs or paths.
private struct EnclosedPackage: Codable {
    let manifest: Data
    let graph: Data
    let resources: [Data]

    init(_ file: MapFile) throws {
        let root = try NativePackage.encode(file)
        guard let children = root.fileWrappers, let assets = children["Resources"]?.fileWrappers,
            let manifest = children["Manifest.json"]?.regularFileContents,
            let graph = children["Map.json"]?.regularFileContents
        else { throw MapError.invalidFile }
        self.manifest = manifest
        self.graph = graph
        resources = try (0..<assets.count).map { index in
            guard let data = assets[String(index)]?.regularFileContents else { throw MapError.invalidFile }
            return data
        }
    }

    func contents() throws -> MapFile {
        guard resources.count <= 16_384 else { throw MapError.limitExceeded }
        var items = [String: FileWrapper]()
        for (index, data) in resources.enumerated() {
            items[String(index)] = FileWrapper(regularFileWithContents: data)
        }
        return try NativePackage.decode(
            FileWrapper(directoryWithFileWrappers: [
                "Manifest.json": FileWrapper(regularFileWithContents: manifest),
                "Map.json": FileWrapper(regularFileWithContents: graph),
                "Resources": FileWrapper(directoryWithFileWrappers: items),
            ]))
    }
}
