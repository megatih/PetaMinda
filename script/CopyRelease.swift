// Personal source builds only. No elevated access, launch or automatic quit.
import AppKit
import Foundation

private struct Refusal: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

@MainActor private struct LocalCopy {
    let manager = FileManager.default
    let identifier = "io.github.megatih.PetaMinda"

    func kind(_ url: URL) throws -> FileAttributeType? {
        do {
            let attributes = try manager.attributesOfItem(atPath: url.path)
            guard let type = attributes[.type] as? FileAttributeType else { throw Refusal("Unknown item type.") }
            guard type != .typeSymbolicLink else { throw Refusal("Refusing a symbolic link at \(url.path)") }
            return type
        } catch CocoaError.fileReadNoSuchFile { return nil } catch CocoaError.fileNoSuchFile { return nil }
    }

    func verify(_ app: URL) throws {
        let info = app.appending(path: "Contents/Info.plist")
        let binary = app.appending(path: "Contents/MacOS/PetaMinda")
        guard try kind(app) == .typeDirectory, try kind(app.appending(path: "Contents")) == .typeDirectory,
            try kind(app.appending(path: "Contents/MacOS")) == .typeDirectory,
            try kind(info) == .typeRegular,
            try kind(binary) == .typeRegular, manager.isExecutableFile(atPath: binary.path),
            let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: info), format: nil)
                as? [String: Any],
            plist["CFBundleIdentifier"] as? String == identifier,
            plist["CFBundleExecutable"] as? String == "PetaMinda",
            plist["CFBundlePackageType"] as? String == "APPL"
        else { throw Refusal("Expected a complete PetaMinda bundle at \(app.path)") }

        let check = Process()
        check.executableURL = URL(filePath: "/usr/bin/codesign")
        check.arguments = ["--verify", "--strict", app.path]
        try check.run()
        check.waitUntilExit()
        guard check.terminationStatus == 0 else {
            throw Refusal("The code signature did not verify at \(app.path)")
        }
    }

    private func sameItem(_ lhs: URL, _ rhs: URL) throws -> Bool {
        if lhs.resolvingSymlinksInPath().path == rhs.resolvingSymlinksInPath().path { return true }
        let a = try lhs.resourceValues(forKeys: [.fileResourceIdentifierKey])
        let b = try rhs.resourceValues(forKeys: [.fileResourceIdentifierKey])
        guard let first = a.fileResourceIdentifier, let second = b.fileResourceIdentifier else {
            throw Refusal("Cannot identify the destination safely.")
        }
        return first.isEqual(second)
    }

    private func checkPath(_ url: URL) throws {
        guard
            url.pathComponents.allSatisfy({ part in
                !["app", "backup", "bundle", "petaminda", "petapack"].contains(
                    (part as NSString).pathExtension.lowercased())
            })
        else { throw Refusal("Choose a folder outside other packages.") }
    }

    private func destination(_ folder: URL) throws -> URL {
        try checkPath(folder)
        // Resolve existing ancestors before creating anything. Resolving an
        // entire nonexistent path does not necessarily resolve a parent link.
        var ancestor = folder
        var suffix = [String]()
        while !manager.fileExists(atPath: ancestor.path) {
            guard ancestor.path != "/" else { throw Refusal("Expected a local installation folder.") }
            suffix.append(ancestor.lastPathComponent)
            ancestor.deleteLastPathComponent()
        }
        if suffix.isEmpty { _ = try kind(folder) }
        var directory = ancestor.resolvingSymlinksInPath()
        try checkPath(directory)
        guard try kind(directory) == .typeDirectory else { throw Refusal("Choose an installation folder.") }
        for name in suffix.reversed() {
            directory.append(path: name, directoryHint: .isDirectory)
            try manager.createDirectory(at: directory, withIntermediateDirectories: false)
        }
        guard directory.resolvingSymlinksInPath().path == directory.path else {
            throw Refusal("The installation path changed.")
        }
        return directory
    }

    func install(_ source: URL, in folder: URL) throws {
        try verify(source)
        let directory = try destination(folder)
        let target = directory.appending(path: "PetaMinda.app", directoryHint: .isDirectory)
        let replacing = try kind(target) != nil
        if replacing {
            try verify(target)
            if try sameItem(target, source) { throw Refusal("The destination is the same as the built app.") }
        }
        let temporary = directory.appending(path: ".PetaMinda-\(UUID().uuidString)", directoryHint: .isDirectory)
        try manager.createDirectory(
            at: temporary, withIntermediateDirectories: false,
            attributes: [.posixPermissions: 0o700])
        let staging = temporary.appending(path: "PetaMinda.app", directoryHint: .isDirectory)
        var preserve = false
        defer {
            if preserve {
                print("Preserved the staging folder at \(temporary.path) for recovery.")
            } else {
                try? manager.removeItem(at: temporary)
            }
        }
        try manager.copyItem(at: source, to: staging)
        try verify(staging)
        if replacing {
            try verify(target)
            let running = NSRunningApplication.runningApplications(withBundleIdentifier: identifier)
            for app in running where !app.isTerminated {
                if let url = app.bundleURL, manager.fileExists(atPath: url.path), try sameItem(url, target) {
                    throw Refusal("Save your work and quit the installed copy of PetaMinda before updating it.")
                }
            }
            let backup = "PetaMinda-\(UUID().uuidString).backup"
            let previous = directory.appending(path: backup)
            print("Retaining the previous copy at \(previous.path)")
            preserve = true
            _ = try manager.replaceItemAt(
                target, withItemAt: staging, backupItemName: backup,
                options: [.withoutDeletingBackupItem, .usingNewMetadataOnly])
            try verify(previous)
            preserve = false
        } else {
            try manager.moveItem(at: staging, to: target)
        }
        try verify(target)
        print("Verified the installed copy at \(target.path)")
    }
}

do {
    let args = CommandLine.arguments
    guard args.count == 3, !args[1].isEmpty, !args[2].isEmpty else {
        throw Refusal("Supply the local Release app and destination folder.")
    }
    try LocalCopy().install(
        URL(filePath: args[1]).standardizedFileURL,
        in: URL(filePath: args[2]).standardizedFileURL)
} catch {
    FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
    exit(1)
}
