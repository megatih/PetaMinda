import CommonCrypto
import CryptoKit
import Foundation
import MindaCore
import Security

public enum ProtectionError: LocalizedError, Equatable, Sendable {
    case credentials, password, confirmation, platform, locked
    public var errorDescription: String? {
        switch self {
        case .credentials: "Check the password. If it’s correct, the file may be damaged."
        case .password: "Enter a password of at most 4,096 UTF-8 bytes."
        case .confirmation: "The new passwords don’t match."
        case .platform: "The system couldn’t prepare document protection."
        case .locked: "Unlock this map to continue."
        }
    }
}

/// A key for the live editing session. Only the random salt is serialized.
/// A save uses a new system-generated GCM nonce even if the graph is unchanged.
public struct DocumentKey: Sendable {
    let salt: Data
    let material: SymmetricKey
    static let saltSize = 16

    public init(password: String) throws {
        try Task.checkCancellation()
        var salt = Data(count: Self.saltSize)
        let status = salt.withUnsafeMutableBytes { (buf: UnsafeMutableRawBufferPointer) -> OSStatus in
            guard let base = buf.baseAddress else { return errSecParam }
            return SecRandomCopyBytes(kSecRandomDefault, buf.count, base)
        }
        guard status == errSecSuccess else { throw ProtectionError.platform }
        try self.init(password: password, salt: salt)
    }

    init(password: String, salt: Data) throws {
        try Task.checkCancellation()
        guard salt.count == Self.saltSize else { throw MapError.invalidFile }
        guard !password.isEmpty, password.utf8.count <= 16384 else { throw ProtectionError.password }
        var utf8 = Data(password.precomposedStringWithCanonicalMapping.utf8)
        defer { utf8.resetBytes(in: utf8.startIndex..<utf8.endIndex) }
        guard (1...4096).contains(utf8.count) else { throw ProtectionError.password }
        var derived = Data(count: 32)
        defer { derived.resetBytes(in: derived.startIndex..<derived.endIndex) }
        let code = derived.withUnsafeMutableBytes { (output: UnsafeMutableRawBufferPointer) in
            salt.withUnsafeBytes { (s: UnsafeRawBufferPointer) in
                utf8.withUnsafeBytes { (source: UnsafeRawBufferPointer) in
                    CCKeyDerivationPBKDF(
                        CCPBKDFAlgorithm(kCCPBKDF2), source.bindMemory(to: CChar.self).baseAddress, source.count,
                        s.bindMemory(to: UInt8.self).baseAddress, s.count,
                        CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                        600_000, output.bindMemory(to: UInt8.self).baseAddress, output.count)
                }
            }
        }
        guard code == kCCSuccess else { throw ProtectionError.platform }
        try Task.checkCancellation()
        self.salt = salt
        material = SymmetricKey(data: derived)
    }

    public func verify(_ password: String) throws {
        let candidate = try DocumentKey(password: password, salt: salt)
        guard candidate.material == material else { throw ProtectionError.credentials }
    }
}
