// Only the Debug build belonging to this source folder can be asked to quit.
import AppKit

private func stop(_ text: String) -> Never {
    FileHandle.standardError.write(Data((text + "\n").utf8))
    exit(1)
}

let args = CommandLine.arguments
guard (3...4).contains(args.count), ["Debug", "Release"].contains(args[2]) else {
    stop("Expected a local build configuration.")
}
let path = URL.currentDirectory().appending(path: "build/Derived/Build/Products/\(args[2])/PetaMinda.app")
let resolved = path.resolvingSymlinksInPath()
let expected = URL.currentDirectory().resolvingSymlinksInPath().appending(
    path: "build/Derived/Build/Products/\(args[2])/PetaMinda.app")
guard resolved.path == expected.path else { stop("Refusing a link to a different app.") }

func candidates() -> [NSRunningApplication] {
    NSRunningApplication.runningApplications(withBundleIdentifier: "io.github.megatih.PetaMinda")
        .filter { !$0.isTerminated && $0.bundleURL?.resolvingSymlinksInPath().path == resolved.path }
}

func waitFor(_ ready: () -> Bool) -> Bool {
    let end = Date.now.addingTimeInterval(10)
    while Date.now < end {
        if ready() { return true }
        RunLoop.current.run(until: Date.now.addingTimeInterval(0.1))
    }
    return ready()
}

switch args[1] {
case "check":
    guard candidates().isEmpty else { stop("Save and quit this checkout’s \(args[2]) build before continuing.") }
case "launched" where args[2] == "Debug":
    guard waitFor({ candidates().first?.isFinishedLaunching == true }),
        candidates().count == 1, let app = candidates().first
    else {
        stop("Expected a single running development build.")
    }
    print(app.processIdentifier)
case "quit" where args[2] == "Debug":
    let apps = candidates()
    if args.count == 4 {
        guard apps.count == 1, let pid = pid_t(args[3]), apps.first?.processIdentifier == pid else {
            stop("The test process changed.")
        }
    }
    for app in apps {
        guard app.terminate(), waitFor({ app.isTerminated }) else {
            stop("The development copy is still open. Save or cancel unsaved changes before retrying.")
        }
    }
default: stop("Unknown build operation.")
}
