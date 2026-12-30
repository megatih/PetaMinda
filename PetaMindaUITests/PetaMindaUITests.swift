import Foundation
import MindaCore
import MindaFiles
import Testing
import XCUIAutomation

@MainActor
@Suite(.serialized)
struct PetaMindaUITests {
    private func launched() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-ApplePersistenceIgnoreState", "YES"]
        if let path = ProcessInfo.processInfo.environment["PETAMINDA_FIXTURES"] {
            app.launchArguments += ["-LastMapFolder", path, "-NSNavLastRootDirectory", path]
        }
        app.launch()
        return app
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        if app.windows.firstMatch.exists {
            Attachment.record(app.windows.firstMatch.screenshot().pngRepresentation, named: "\(name).png")
        }
    }

    private func edit(_ app: XCUIApplication, title: String, commit: Bool = true) throws {
        let field = app.textFields["edit-title"].firstMatch
        try #require(field.waitForExistence(timeout: 4))
        field.typeKey("a", modifierFlags: .command)
        field.typeText(title)
        field.typeKey(commit ? .return : .escape, modifierFlags: [])
        #expect(field.waitForNonExistence(timeout: 3))
    }

    private func canvas(_ app: XCUIApplication) -> XCUIElement {
        app.windows.firstMatch.descendants(matching: .any)["map-canvas"].firstMatch
    }

    @Test func independentWindows() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        capture(app, "Welcome")
        create.click()
        let view = canvas(app)
        try #require(view.waitForExistence(timeout: 5))
        capture(app, "New map")
        view.doubleClick()
        try edit(app, title: "Research")
        #expect(view.value as? String == "Research")
        app.typeKey(.tab, modifierFlags: [])
        try edit(app, title: "People")
        #expect(view.value as? String == "People")
        app.typeKey(.return, modifierFlags: [])
        try edit(app, title: "Discard", commit: false)
        #expect(view.value as? String == "People")
        app.typeKey("z", modifierFlags: .command)
        #expect(view.value as? String == "Research")
        app.typeKey("z", modifierFlags: [.command, .shift])
        app.typeKey(.rightArrow, modifierFlags: [])
        #expect(view.value as? String == "People")
        app.typeKey("o", modifierFlags: [.command, .option])
        #expect(app.staticTexts["Research"].firstMatch.waitForExistence(timeout: 3))
        app.buttons["show-inspector"].firstMatch.click()
        #expect(app.descendants(matching: .any)["inspector-title"].firstMatch.waitForExistence(timeout: 3))
        capture(app, "Editing")
        app.typeKey("n", modifierFlags: .command)
        #expect(app.windows.element(boundBy: 1).waitForExistence(timeout: 5))
        #expect(canvas(app).value as? String == "Central Idea")
        app.typeKey("w", modifierFlags: .command)
        #expect(canvas(app).value as? String == "People")
    }

    @Test func starterMap() throws {
        let app = launched()
        defer { app.terminate() }
        let sample = app.buttons["welcome-sample"].firstMatch
        try #require(sample.waitForExistence(timeout: 5))
        sample.click()
        let view = canvas(app)
        try #require(view.waitForExistence(timeout: 5))
        #expect(view.value as? String == "A weekend\nby rail")
        capture(app, "Weekend")
        app.typeKey(.space, modifierFlags: [])
        try edit(app, title: "Exploration")
        #expect(view.value as? String == "Exploration")
    }

    private func choosePath(_ url: URL, app: XCUIApplication) {
        app.typeKey("g", modifierFlags: [.command, .shift])
        app.typeText(url.path)
        RunLoop.current.run(until: Date().addingTimeInterval(0.65))
        app.typeKey(.return, modifierFlags: [])
    }

    @Test func exchangeAndSave() throws {
        let app = launched()
        defer { app.terminate() }
        let path = try #require(
            ProcessInfo.processInfo.environment["PETAMINDA_FIXTURES"],
            "Run script/verify.sh --ui to prepare temporary maps.")
        let base = URL(filePath: path, directoryHint: .isDirectory)
        let source = base.appending(path: "NewCity.imx")
        let bytes = try Data(contentsOf: source)
        let opener = app.buttons["welcome-import"].firstMatch
        try #require(opener.waitForExistence(timeout: 5))
        opener.click()
        let sourceRow = app.descendants(matching: .any).matching(
            NSPredicate(format: "value BEGINSWITH %@ OR label BEGINSWITH %@", "NewCity", "NewCity")
        ).firstMatch
        try #require(sourceRow.waitForExistence(timeout: 4))
        try #require(sourceRow.isEnabled)
        choosePath(source, app: app)
        try #require(app.buttons["OKButton"].firstMatch.isEnabled)
        app.typeKey(.return, modifierFlags: [])
        let view = canvas(app)
        try #require(view.waitForExistence(timeout: 6))
        #expect(view.value as? String == "都市計画")
        capture(app, "Imported")
        app.typeKey(.rightArrow, modifierFlags: [])
        #expect(view.value as? String == "Transport")
        app.typeKey(.space, modifierFlags: [])
        try edit(app, title: "Rail")
        app.typeKey("s", modifierFlags: .command)
        choosePath(base, app: app)
        let name = "Copy-\(UUID().uuidString.prefix(6))"
        app.typeKey("a", modifierFlags: .command)
        app.typeText(name)
        app.typeKey(.return, modifierFlags: [])
        let native = base.appending(path: "\(name).petaminda")
        let saved = NSPredicate { _, _ in
            FileManager.default.fileExists(atPath: native.appending(path: "Map.json").path)
        }
        let deadline = Date().addingTimeInterval(4)
        while !saved.evaluate(with: nil), Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        try #require(saved.evaluate(with: nil))
        #expect(try Data(contentsOf: source) == bytes)
        let result = try NativePackage.decode(FileWrapper(url: native))
        #expect(result.map.idea("3")?.title == "Rail")
        #expect(result.resources["data/25"] != nil)
        app.typeKey("w", modifierFlags: .command)
        try #require(view.waitForNonExistence(timeout: 6))
        app.typeKey("o", modifierFlags: .command)
        try #require(app.windows["open-panel"].firstMatch.waitForExistence(timeout: 8))
        choosePath(native, app: app)
        app.typeKey(.return, modifierFlags: [])
        try #require(canvas(app).waitForExistence(timeout: 5))
        app.typeKey(.rightArrow, modifierFlags: [])
        #expect(canvas(app).value as? String == "Rail")
    }

    @Test func templateCopies() throws {
        let app = launched()
        defer { app.terminate() }
        let path = try #require(
            ProcessInfo.processInfo.environment["PETAMINDA_FIXTURES"],
            "Run script/verify.sh --ui to prepare temporary maps.")
        let source = URL(filePath: path, directoryHint: .isDirectory).appending(path: "Maps.imtx")
        let original = try Data(contentsOf: source)
        let opener = app.buttons["welcome-import"].firstMatch
        try #require(opener.waitForExistence(timeout: 5))
        opener.click()
        try #require(app.windows["open-panel"].firstMatch.waitForExistence(timeout: 4))
        app.typeKey(.escape, modifierFlags: [])
        try #require(app.windows["open-panel"].firstMatch.waitForNonExistence(timeout: 6))
        try #require(opener.waitForExistence(timeout: 3))
        opener.click()
        try #require(app.windows["open-panel"].firstMatch.waitForExistence(timeout: 4))
        choosePath(source, app: app)
        app.typeKey(.return, modifierFlags: [])
        let template = app.buttons["New map from New City"].firstMatch
        try #require(template.waitForExistence(timeout: 6))
        capture(app, "Templates")
        template.click()
        try #require(canvas(app).waitForExistence(timeout: 6))
        #expect(canvas(app).value as? String == "都市計画")
        app.typeKey(.space, modifierFlags: [])
        try edit(app, title: "Private copy")
        #expect(canvas(app).value as? String == "Private copy")
        #expect(try Data(contentsOf: source) == original)
    }
}
