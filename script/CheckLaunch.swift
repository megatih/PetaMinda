// Launch only the new test copy with state restoration off. Don't touch
// any other running instance, including an installed app with the same ID.
import AppKit
import Foundation

private struct LaunchFailure: Error, CustomStringConvertible {
    let description: String
    init(_ message: String) { description = message }
}

@main @MainActor struct CheckLaunch {
    static func main() async {
        do {
            let args = CommandLine.arguments
            guard args.count == 4 else { throw LaunchFailure("Run this check via test-install.py.") }
            let installer = URL(filePath: args[1])
            let source = URL(filePath: args[2])
            let folder = URL(filePath: args[3], directoryHint: .isDirectory).resolvingSymlinksInPath()
            let app = folder.appending(path: "PetaMinda.app", directoryHint: .isDirectory)
            guard folder.lastPathComponent == "Personal Applications",
                folder.deletingLastPathComponent().lastPathComponent.hasPrefix("Personal build "),
                app.path == app.resolvingSymlinksInPath().path,
                installer.resolvingSymlinksInPath().deletingLastPathComponent().path
                    == folder.deletingLastPathComponent().path
            else { throw LaunchFailure("Expected an isolated test installation.") }
            let running = NSWorkspace.shared.runningApplications
            guard !running.contains(where: { $0.bundleURL?.resolvingSymlinksInPath().path == app.path }) else {
                throw LaunchFailure("This test must use a new installation.")
            }
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = false
            configuration.createsNewApplicationInstance = true
            configuration.allowsRunningApplicationSubstitution = false
            configuration.addsToRecentItems = false
            configuration.hides = true
            configuration.arguments = [
                "-ApplePersistenceIgnoreState", "YES", "-PetaMindaTemporaryLibrary", UUID().uuidString,
            ]
            let launched = try await NSWorkspace.shared.openApplication(at: app, configuration: configuration)
            guard launched.bundleURL?.resolvingSymlinksInPath().path == app.path,
                !running.contains(launched)
            else { throw LaunchFailure("Unexpected application launched.") }
            var failure: Error?
            do {
                for _ in 0..<100 where !launched.isFinishedLaunching && !launched.isTerminated {
                    try await Task.sleep(for: .milliseconds(100))
                }
                guard launched.isFinishedLaunching && !launched.isTerminated else {
                    throw LaunchFailure("The installed app did not finish launching.")
                }
                let output = Pipe()
                let attempt = Process()
                attempt.executableURL = installer
                attempt.arguments = [source.path, folder.path]
                attempt.standardError = output
                try attempt.run()
                let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                attempt.waitUntilExit()
                guard attempt.terminationStatus == 1, text.contains("Save your work"), !launched.isTerminated
                else {
                    throw LaunchFailure("Expected refusal with the app open. \(text)")
                }
            } catch { failure = error }
            if !launched.isTerminated {
                guard launched.terminate() else { throw LaunchFailure("The test copy declined to quit.") }
                for _ in 0..<100 where !launched.isTerminated { try await Task.sleep(for: .milliseconds(100)) }
                guard launched.isTerminated else { throw LaunchFailure("The test copy is still running.") }
            }
            if let failure { throw failure }
            print("Launched the test build, refused replacement and closed only the test copy.")
        } catch {
            FileHandle.standardError.write(Data("\(error)\n".utf8))
            exit(1)
        }
    }
}
