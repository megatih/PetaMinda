// Built against the same earlier readers that wrote the migration inputs.
// Refusal protects fields an earlier writer could otherwise discard.
import Foundation
import MindaCore
import MindaFiles

private func refusal(_ test: () throws -> Void) throws {
    do { try test() } catch MapError.unsupportedVersion { return }
    throw CocoaError(.fileReadCorruptFile)
}

private func check() throws {
    let folder = URL(fileURLWithPath: CommandLine.arguments[1])
    let label = CommandLine.arguments[2]
    try refusal {
        _ = try NativePackage.open(folder.appendingPathComponent(label + ".petaminda"))
    }
    #if WITH_PROTECTION
        let url = folder.appendingPathComponent(label + "-locked.petaminda")
        let wrapped = try FileWrapper(url: url, options: .immediate)
        guard let envelope = try ProtectedMap.native(in: wrapped) else { throw CocoaError(.fileReadCorruptFile) }
        try refusal {
            _ = try envelope.unlock(password: "Example only 73!")
        }
    #endif
    print("Confirmed earlier reader refusal " + label)
}

do {
    try check()
} catch {
    print("Unsafe result from earlier reader. \(error)")
    exit(1)
}
