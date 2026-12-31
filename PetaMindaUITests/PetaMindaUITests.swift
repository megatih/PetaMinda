import AppKit
import Foundation
import MindaCore
import MindaFiles
import Testing
import XCUIAutomation

// XCTest's existence predicates defer even their first observation by a
// second. Read the live element first. Preserve the entire timeout when
// an asynchronous sheet or search is still changing.
@MainActor private extension XCUIElement {
    func present(_ timeout: TimeInterval) -> Bool {
        exists || waitForExistence(timeout: timeout)
    }

    func absent(_ timeout: TimeInterval) -> Bool {
        !exists || waitForNonExistence(timeout: timeout)
    }
}

@MainActor
@Suite(.serialized)
struct PetaMindaUITests {
    private func launched() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-ApplePersistenceIgnoreState", "YES", "-PetaMindaTemporaryLibrary", UUID().uuidString,
        ]
        if let path = ProcessInfo.processInfo.environment["PETAMINDA_FIXTURES"] {
            app.launchArguments += ["-LastMapFolder", path, "-NSNavLastRootDirectory", path]
        }
        launchInForeground(app)
        return app
    }

    private func launchInForeground(_ app: XCUIApplication) {
        app.launch()
        if app.state != .runningForeground { app.activate() }
        #expect(app.wait(for: .runningForeground, timeout: 5))
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        if app.windows.firstMatch.exists {
            Attachment.record(app.windows.firstMatch.screenshot().pngRepresentation, named: "\(name).png")
        }
    }

    private func addChild(_ app: XCUIApplication) {
        if NSApplication.shared.isFullKeyboardAccessEnabled {
            app.typeKey("b", modifierFlags: [.command, .shift])
        } else {
            app.typeKey(.tab, modifierFlags: [])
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

    @Test func ideaContent() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        try #require(canvas(app).waitForExistence(timeout: 4))
        app.typeKey("n", modifierFlags: [.command, .option])
        let note = app.textViews["note-text"].firstMatch
        try #require(note.waitForExistence(timeout: 4))
        note.click()
        note.typeText("Collect local stories")
        note.typeKey("a", modifierFlags: .command)
        app.buttons["note-bold"].firstMatch.click()
        note.typeKey("i", modifierFlags: .command)
        note.typeKey("u", modifierFlags: .command)
        capture(app, "Notes")
        app.buttons["note-apply"].firstMatch.click()
        try #require(note.waitForNonExistence(timeout: 4))
        app.typeKey("n", modifierFlags: [.command, .option])
        try #require(note.waitForExistence(timeout: 3))
        #expect(note.value as? String == "Collect local stories")
        app.typeKey(.escape, modifierFlags: [])
        try #require(note.waitForNonExistence(timeout: 3))
        app.typeKey("k", modifierFlags: [.command, .shift])
        let address = app.textFields["link-address"].firstMatch
        try #require(address.waitForExistence(timeout: 4))
        address.click()
        address.typeText("https://example.org")
        app.buttons["save-link"].firstMatch.click()
        try #require(app.buttons["remove-link"].firstMatch.waitForExistence(timeout: 3))
        let path = try #require(ProcessInfo.processInfo.environment["PETAMINDA_FIXTURES"])
        let reading = URL(filePath: path).appending(path: "Reading.txt")
        let panel = app.descendants(matching: .any)["open-panel"].firstMatch
        for button in ["attach-copy", "link-file"] {
            app.buttons[button].firstMatch.click()
            try #require(panel.waitForExistence(timeout: 4))
            choosePath(reading, app: app)
            app.typeKey(.return, modifierFlags: [])
            try #require(panel.waitForNonExistence(timeout: 5))
            let action = button == "attach-copy" ? "Save As…" : "Show in Finder"
            try #require(app.buttons[action].firstMatch.waitForExistence(timeout: 5))
        }
        capture(app, "Links")
        for name in ["preview-copy", "preview-linked"] {
            let preview = app.buttons[name].firstMatch
            try #require(preview.waitForExistence(timeout: 3))
            preview.click()
            let look = app.windows["Quick Look"].firstMatch
            try #require(look.waitForExistence(timeout: 5))
            Attachment.record(look.screenshot().pngRepresentation, named: name + ".png")
            app.typeKey(.escape, modifierFlags: [])
            try #require(look.waitForNonExistence(timeout: 4))
            try #require(address.exists)
        }
        app.buttons["content-done"].firstMatch.click()
        try #require(address.waitForNonExistence(timeout: 3))
        app.typeKey("c", modifierFlags: [.command, .option, .shift])
        let comment = app.textFields["new-comment"].firstMatch
        try #require(comment.waitForExistence(timeout: 3))
        comment.click()
        comment.typeText("Which places?")
        app.buttons["add-comment"].firstMatch.click()
        try #require(app.staticTexts["Which places?"].firstMatch.waitForExistence(timeout: 3))
        capture(app, "Conversation")
        app.buttons["content-done"].firstMatch.click()
        try #require(comment.waitForNonExistence(timeout: 3))
        capture(app, "Indicators")
    }

    @Test func visualContent() throws {
        let app = launched()
        defer { app.terminate() }
        let root = try #require(ProcessInfo.processInfo.environment["PETAMINDA_FIXTURES"])
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        try #require(canvas(app).waitForExistence(timeout: 4))
        app.typeKey("6", modifierFlags: [.option, .command])
        let search = app.textFields["icon-search"].firstMatch
        try #require(search.waitForExistence(timeout: 4))
        capture(app, "Icon Library")
        search.click()
        search.typeText("Tree")
        let tree = app.buttons["icon-places.nature"].firstMatch
        try #require(tree.waitForExistence(timeout: 3))
        tree.click()
        app.buttons["content-done"].firstMatch.click()
        try #require(search.waitForNonExistence(timeout: 4))
        app.typeKey("t", modifierFlags: [.option, .command, .shift])
        let tag = app.textFields["tag-name"].firstMatch
        try #require(tag.waitForExistence(timeout: 4))
        tag.click()
        tag.typeText("Research")
        app.buttons["save-tag"].firstMatch.click()
        try #require(app.buttons["Research"].firstMatch.waitForExistence(timeout: 4))
        capture(app, "Tags")
        app.buttons["content-done"].firstMatch.click()
        try #require(tag.waitForNonExistence(timeout: 3))
        app.typeKey("i", modifierFlags: [.option, .command, .shift])
        let panel = app.descendants(matching: .any)["open-panel"].firstMatch
        try #require(panel.waitForExistence(timeout: 4))
        choosePath(URL(filePath: root).appending(path: "Badge.png"), app: app)
        app.typeKey(.return, modifierFlags: [])
        try #require(panel.waitForNonExistence(timeout: 4))
        let caption = app.textFields["picture-caption"].firstMatch
        try #require(caption.waitForExistence(timeout: 5))
        caption.click()
        caption.typeText("Forest")
        caption.typeKey(.return, modifierFlags: [])
        let description = app.textFields["picture-description"].firstMatch
        try #require(description.waitForExistence(timeout: 4))
        description.click()
        description.typeText("A tree with colored buds")
        description.typeKey(.return, modifierFlags: [])
        try #require(canvas(app).value as? String == "A tree with colored buds")
        capture(app, "Picture Tools")
        app.buttons["delete-picture"].firstMatch.click()
        try #require(caption.waitForNonExistence(timeout: 3))
        app.typeKey("z", modifierFlags: .command)
        capture(app, "Restored Picture")
    }

    @Test func sketchEditing() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 4))
        create.click()
        try #require(canvas(app).waitForExistence(timeout: 4))
        app.typeKey("7", modifierFlags: [.command, .option])
        let area = app.descendants(matching: .any)["sketch-surface"].firstMatch
        try #require(area.waitForExistence(timeout: 4))
        func draw(_ x: Double, _ y: Double, _ u: Double, _ v: Double) {
            area.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).click(
                forDuration: 0.14,
                thenDragTo: area.coordinate(withNormalizedOffset: CGVector(dx: u, dy: v)))
        }
        app.buttons["sketch-ellipse"].firstMatch.click()
        draw(0.13, 0.12, 0.59, 0.74)
        app.buttons["sketch-line"].firstMatch.click()
        draw(0.48, 0.43, 0.78, 0.29)
        capture(app, "Sketch")
        app.buttons["sketch-apply"].firstMatch.click()
        try #require(area.waitForNonExistence(timeout: 4))
        let edit = app.buttons["edit-sketch"].firstMatch
        try #require(edit.waitForExistence(timeout: 4))
        capture(app, "Embedded Sketch")
        edit.click()
        try #require(area.waitForExistence(timeout: 4))
        capture(app, "Reopened Sketch")
        app.typeKey(.escape, modifierFlags: [])
        #expect(area.waitForNonExistence(timeout: 4))
    }

    @Test func tableEditing() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 4))
        create.click()
        try #require(canvas(app).waitForExistence(timeout: 4))
        app.typeKey("8", modifierFlags: [.command, .option])
        let field = app.textFields["table-input"].firstMatch
        try #require(field.waitForExistence(timeout: 4))
        field.click()
        field.typeText("Copies")
        field.typeKey(.return, modifierFlags: [])
        field.typeText("12")
        field.typeKey(.return, modifierFlags: [])
        field.typeText("=A2*4")
        field.typeKey(.return, modifierFlags: [])
        let value = app.buttons["cell-A3"].firstMatch
        try #require(value.waitForExistence(timeout: 4))
        #expect(value.value as? String == "48")
        capture(app, "Work Table")
        app.buttons["table-apply"].firstMatch.click()
        try #require(field.waitForNonExistence(timeout: 5))
        let edit = app.buttons["edit-table"].firstMatch
        try #require(edit.waitForExistence(timeout: 4))
        capture(app, "Map Table")
        edit.click()
        try #require(value.waitForExistence(timeout: 4))
        value.click()
        #expect(field.value as? String == "=A2*4")
        app.buttons["table-cancel"].firstMatch.click()
        #expect(field.waitForNonExistence(timeout: 4))
    }

    @Test func audioImport() throws {
        let app = launched()
        defer { app.terminate() }
        let path = try #require(ProcessInfo.processInfo.environment["PETAMINDA_FIXTURES"])
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 4))
        create.click()
        try #require(canvas(app).waitForExistence(timeout: 4))
        app.typeKey("9", modifierFlags: [.command, .option])
        let choose = app.buttons["audio-import"].firstMatch
        try #require(choose.waitForExistence(timeout: 4))
        choose.click()
        let panel = app.descendants(matching: .any)["open-panel"].firstMatch
        try #require(panel.waitForExistence(timeout: 4))
        choosePath(URL(filePath: path).appending(path: "Silence.wav"), app: app)
        app.typeKey(.return, modifierFlags: [])
        try #require(panel.waitForNonExistence(timeout: 4))
        let play = app.buttons["play-audio"].firstMatch
        try #require(play.waitForExistence(timeout: 4))
        capture(app, "Audio Notes")
        play.click()
        let pause = app.buttons["pause-audio"].firstMatch
        try #require(pause.waitForExistence(timeout: 2))
        pause.click()
        try #require(play.waitForExistence(timeout: 3))
        app.buttons["delete-audio"].firstMatch.click()
        try #require(play.waitForNonExistence(timeout: 3))
        app.buttons["content-done"].firstMatch.click()
        #expect(choose.waitForNonExistence(timeout: 3))
    }

    @Test func findAndFilter() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        try #require(canvas(app).waitForExistence(timeout: 4))
        app.typeKey(.space, modifierFlags: [])
        try edit(app, title: "Planting")
        for item in ["Seeds", "Saplings"] {
            app.typeKey(item == "Seeds" ? .tab : .return, modifierFlags: [])
            try edit(app, title: item)
        }
        app.typeKey("f", modifierFlags: .command)
        let field = app.textFields["map-find"].firstMatch
        try #require(field.waitForExistence(timeout: 4))
        field.typeText("seed")
        try #require(
            app.descendants(matching: .any).matching(
                NSPredicate(format: "identifier == %@ AND value == %@", "map-canvas", "Seeds")
            ).firstMatch.waitForExistence(timeout: 4))
        app.buttons["filter-results"].firstMatch.click()
        #expect(field.frame.maxY < canvas(app).frame.minY)
        capture(app, "Filtered Map")
        app.buttons["find-options"].firstMatch.click()
        let rule = app.buttons["add-filter-rule"].firstMatch
        try #require(rule.waitForExistence(timeout: 4))
        rule.click()
        if app.popovers.firstMatch.exists {
            Attachment.record(app.popovers.firstMatch.screenshot().pngRepresentation, named: "Options.png")
        }
        capture(app, "Filter Rules")
        app.typeKey(.escape, modifierFlags: [])
        try #require(rule.waitForNonExistence(timeout: 3))
        app.buttons["close-find"].firstMatch.click()
        try #require(field.waitForNonExistence(timeout: 3))
        app.typeKey("f", modifierFlags: [.command, .option])
        let new = app.textFields["map-replace"].firstMatch
        try #require(new.waitForExistence(timeout: 4))
        new.click()
        new.typeText("Bean")
        let replace = app.buttons["replace-titles"].firstMatch
        try #require(replace.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        replace.click()
        app.buttons["close-find"].firstMatch.click()
        try #require(field.waitForNonExistence(timeout: 3))
        #expect(canvas(app).value as? String == "Beans")
        app.typeKey("z", modifierFlags: .command)
        #expect(canvas(app).value as? String == "Seeds")
    }

    @Test func linkedChild() throws {
        let app = launched()
        defer { app.terminate() }
        let base = URL(
            filePath: try #require(ProcessInfo.processInfo.environment["PETAMINDA_FIXTURES"]),
            directoryHint: .isDirectory)
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        try #require(canvas(app).waitForExistence(timeout: 4))
        for title in ["Route", "Trip"] {
            addChild(app)
            try edit(app, title: title)
        }
        app.typeKey(.leftArrow, modifierFlags: [])
        try #require(canvas(app).value as? String == "Route")
        func saveAs(_ title: String) throws -> MapFile {
            let button = app.buttons["OKButton"].firstMatch
            if !button.waitForExistence(timeout: 4) {
                capture(app, "Missing " + title + " Panel")
                let detail = app.windows.firstMatch.staticTexts.allElementsBoundByIndex.compactMap {
                    $0.value as? String
                }
                Issue.record("No save panel for \(title). \(detail)")
                throw MapError.invalidFile
            }
            choosePath(base, app: app)
            let name = "\(title)-\(UUID().uuidString.prefix(6))"
            app.typeKey("a", modifierFlags: .command)
            app.typeText(name)
            app.typeKey(.return, modifierFlags: [])
            let native = base.appending(path: name + ".petaminda")
            let deadline = Date().addingTimeInterval(5)
            while Date() < deadline {
                if let file = try? NativePackage.open(native) { return file }
                RunLoop.current.run(until: Date().addingTimeInterval(0.1))
            }
            capture(app, "Failed " + title + " Save")
            let detail = app.windows.firstMatch.staticTexts.allElementsBoundByIndex.compactMap {
                $0.value as? String
            }
            Issue.record("No output for \(title). \(detail)")
            throw MapError.invalidFile
        }
        app.typeKey("s", modifierFlags: .command)
        #expect(try saveAs("Parent").map.ideas.count == 3)
        app.typeKey("k", modifierFlags: [.command, .control])
        let child = try saveAs("Child")
        #expect(child.map.ideas.count == 2 && child.map.title == "Route")
        #expect(child.map.ideas[0].content.links.last?.kind == .child)
        app.typeKey("k", modifierFlags: [.command, .shift])
        let indicator = app.staticTexts["Linked map"].firstMatch
        try #require(indicator.waitForExistence(timeout: 5))
        #expect(app.buttons["Show in Finder"].firstMatch.exists)
        capture(app, "Child Link")
        app.buttons["content-done"].firstMatch.click()
        try #require(indicator.waitForNonExistence(timeout: 3))
        app.typeKey("z", modifierFlags: .command)
        app.typeKey(.rightArrow, modifierFlags: [])
        #expect(canvas(app).value as? String == "Trip")
    }

    @Test func pairedWorkspaces() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        try #require(canvas(app).waitForExistence(timeout: 4))
        func switchTo(_ code: String, _ name: String) throws -> XCUIElement {
            app.typeKey(code, modifierFlags: [.command, .control])
            let element = app.windows.firstMatch.descendants(matching: .any)[name + "-canvas"].firstMatch
            try #require(element.waitForExistence(timeout: 4))
            return element
        }
        let board = try switchTo("2", "brainstorm")
        app.typeKey(.space, modifierFlags: [])
        try edit(app, title: "Olive grove")
        addChild(app)
        try edit(app, title: "Rainwater")
        try #require(board.value as? String == "Rainwater")
        app.typeKey(.return, modifierFlags: [])
        try edit(app, title: "Fruit")
        capture(app, "Brainstorm")
        let web = try switchTo("3", "web")
        try #require(web.value as? String == "Fruit")
        app.typeKey(.upArrow, modifierFlags: [])
        try #require(web.value as? String == "Rainwater")
        capture(app, "Bubble Web")
        app.typeKey("\\", modifierFlags: [.control, .command])
        try #require(canvas(app).waitForExistence(timeout: 4))
        let left = web.frame
        let right = canvas(app).frame
        #expect(left.maxX <= right.minX + 1)
        capture(app, "Side by Side")
        app.typeKey(.space, modifierFlags: [])
        try edit(app, title: "Harvest")
        #expect(canvas(app).value as? String == "Harvest")
        app.typeKey("z", modifierFlags: .command)
        #expect(canvas(app).value as? String == "Rainwater")
        let groups = try switchTo("4", "groups")
        try #require(groups.value as? String == "Rainwater")
        try #require(canvas(app).exists)
        app.typeKey("\\", modifierFlags: [.command, .control, .shift])
        try #require(groups.waitForExistence(timeout: 4))
        #expect(groups.frame.maxY <= canvas(app).frame.minY + 1)
        capture(app, "Bubble Groups")
        app.buttons["close-map-pane"].firstMatch.click()
        try #require(canvas(app).waitForNonExistence(timeout: 4))
        let chart = try switchTo("5", "organization")
        try #require(chart.value as? String == "Rainwater")
        app.typeKey(.space, modifierFlags: [])
        try edit(app, title: "Water budget")
        capture(app, "Chart")
        let ring = try switchTo("6", "radial")
        try #require(ring.value as? String == "Water budget")
        app.typeKey(.leftArrow, modifierFlags: [])
        try #require(ring.value as? String == "Olive grove")
        ring.doubleClick()
        try edit(app, title: "Cancelled", commit: false)
        capture(app, "Radial Map")
        let map = try switchTo("1", "map")
        #expect(map.value as? String == "Olive grove")
    }

    @Test func timeAndProject() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        try #require(canvas(app).waitForExistence(timeout: 4))
        app.typeKey("7", modifierFlags: [.control, .command])
        let time = app.windows.firstMatch.descendants(matching: .any)["time-canvas"].firstMatch
        try #require(time.waitForExistence(timeout: 4))
        let add = app.buttons["empty-timeline-add"].firstMatch
        try #require(add.waitForExistence(timeout: 3))
        add.click()
        let title = app.textFields["plan-title"].firstMatch
        let save = app.buttons["save-plan"].firstMatch
        try #require(title.waitForExistence(timeout: 4))
        title.click()
        title.typeKey("a", modifierFlags: .command)
        title.typeText("Stage design")
        capture(app, "Task Details")
        save.click()
        try #require(title.waitForNonExistence(timeout: 4))
        try #require((time.value as? String)?.contains("Stage design") == true)
        let task = app.buttons["add-milestone"].firstMatch
        try #require(task.waitForExistence(timeout: 3))
        task.click()
        try #require(title.waitForExistence(timeout: 3))
        title.click()
        title.typeText("Sound check")
        save.click()
        try #require(title.waitForNonExistence(timeout: 4))
        #expect((time.value as? String)?.contains("Sound check") == true)
        capture(app, "Time Map")
        app.typeKey("\\", modifierFlags: [.control, .command])
        try #require(canvas(app).waitForExistence(timeout: 4))
        #expect(canvas(app).value as? String == "Sound check")
        app.typeKey("8", modifierFlags: [.control, .command])
        let project = app.windows.firstMatch.descendants(matching: .any)["project-canvas"].firstMatch
        try #require(project.waitForExistence(timeout: 4))
        let table = app.tables["project-table"].firstMatch
        try #require(table.waitForExistence(timeout: 3))
        #expect(table.descendants(matching: .tableRow).count == 2)
        capture(app, "Project split")
        app.typeKey("t", modifierFlags: [.control, .command])
        try #require(title.waitForExistence(timeout: 4))
        title.click()
        title.typeKey("a", modifierFlags: .command)
        title.typeText("Opening night")
        app.typeKey(.escape, modifierFlags: [])
        try #require(title.waitForNonExistence(timeout: 3))
        #expect(canvas(app).value as? String == "Sound check")
        app.typeKey("z", modifierFlags: .command)
        #expect(table.descendants(matching: .tableRow).count == 1)
        app.typeKey("z", modifierFlags: [.shift, .command])
        #expect(table.descendants(matching: .tableRow).count == 2)
        app.buttons["close-map-pane"].firstMatch.click()
        try #require(canvas(app).waitForNonExistence(timeout: 3))
        capture(app, "Project Management")
    }

    @Test func presentationEditing() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        let map = canvas(app)
        try #require(map.waitForExistence(timeout: 4))
        addChild(app)
        try edit(app, title: "Sail")
        app.typeKey(.return, modifierFlags: [])
        try edit(app, title: "Anchor")
        app.typeKey("9", modifierFlags: [.command, .control])
        let page = app.windows.firstMatch.descendants(matching: .any)["slide-preview"].firstMatch
        try #require(page.waitForExistence(timeout: 4))
        #expect(page.value as? String == "1 of 4, Overview")
        page.click()
        app.typeKey(.rightArrow, modifierFlags: [])
        app.typeKey(.rightArrow, modifierFlags: [])
        #expect(page.value as? String == "3 of 4, Sail")
        capture(app, "Presentation")
        app.typeKey("d", modifierFlags: .command)
        #expect(page.value as? String == "4 of 5, Sail")
        app.typeKey("z", modifierFlags: .command)
        #expect((page.value as? String)?.contains("of 4,") == true)
        page.click()
        app.typeKey(.end, modifierFlags: [])
        #expect(page.value as? String == "4 of 4, Anchor")
        app.buttons["show-inspector"].firstMatch.click()
        let notes = app.buttons["edit-slide-notes"].firstMatch
        try #require(notes.waitForExistence(timeout: 3))
        notes.click()
        let done = app.buttons["save-slide-details"].firstMatch
        try #require(done.waitForExistence(timeout: 3))
        app.typeText("Hand over to Jo")
        done.click()
        try #require(done.waitForNonExistence(timeout: 4))
        capture(app, "Slide Inspector")
        app.typeKey("1", modifierFlags: [.control, .command])
        try #require(map.waitForExistence(timeout: 4))
        #expect(map.value as? String == "Anchor")
    }

    @Test func presentationPlayback() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        try #require(canvas(app).waitForExistence(timeout: 4))
        addChild(app)
        try edit(app, title: "A rehearsal")
        app.typeKey("9", modifierFlags: [.command, .control])
        let launch = app.buttons["play-show"].firstMatch
        try #require(launch.waitForExistence(timeout: 4))
        launch.click()
        let slide = app.descendants(matching: .any)["audience-slide"]
        try #require(slide.waitForExistence(timeout: 4))
        #expect(slide.label == "Slide 1 of 3, Overview")
        app.typeKey(.rightArrow, modifierFlags: [])
        app.typeKey(.rightArrow, modifierFlags: [])
        #expect(slide.label == "Slide 3 of 3, A rehearsal")
        app.typeKey("p", modifierFlags: [])
        let stop = app.buttons["exit-presentation"]
        try #require(stop.waitForExistence(timeout: 4))
        let speaker = app.descendants(matching: .any)["presenter-controls"]
        try #require(speaker.waitForExistence(timeout: 4))
        Attachment.record(speaker.screenshot().pngRepresentation, named: "Presenter Display.png")
        app.typeKey(.escape, modifierFlags: [])
        try #require(stop.waitForNonExistence(timeout: 4))
        #expect(slide.waitForNonExistence(timeout: 4))
        try #require(launch.waitForExistence(timeout: 4))
        app.typeKey("p", modifierFlags: [.command, .shift, .option])
        try #require(slide.waitForExistence(timeout: 4))
        app.typeKey(.escape, modifierFlags: [])
        #expect(slide.waitForNonExistence(timeout: 4))
    }

    @Test func exportMovie() throws {
        let app = launched()
        defer { app.terminate() }
        let base = URL(
            filePath: try #require(ProcessInfo.processInfo.environment["PETAMINDA_FIXTURES"]),
            directoryHint: .isDirectory)
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        try #require(canvas(app).waitForExistence(timeout: 4))
        app.typeKey("9", modifierFlags: [.control, .command])
        try #require(app.buttons["play-show"].firstMatch.waitForExistence(timeout: 4))
        app.menuBars.menuBarItems["Workspace"].click()
        let command = app.menuItems["Export Presentation…"].firstMatch
        try #require(command.waitForExistence(timeout: 3))
        command.click()
        let export = app.buttons["save-slides"].firstMatch
        try #require(export.waitForExistence(timeout: 3))
        capture(app, "Export Movie")
        export.click()
        let ok = app.buttons["OKButton"].firstMatch
        try #require(ok.waitForExistence(timeout: 4))
        choosePath(base, app: app)
        let name = "Movie-\(UUID().uuidString.prefix(6))"
        app.typeKey("a", modifierFlags: .command)
        app.typeText(name)
        app.typeKey(.return, modifierFlags: [])
        try #require(export.waitForNonExistence(timeout: 30))
        let data = try Data(contentsOf: base.appending(path: name + ".mp4"))
        #expect(data.count > 4000 && data[4..<8] == Data("ftyp".utf8))
    }

    @Test func spatialMap() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        let map = canvas(app)
        try #require(map.waitForExistence(timeout: 4))
        app.typeKey("0", modifierFlags: [.command, .control])
        let space = app.windows.firstMatch.descendants(matching: .any)["space-canvas"].firstMatch
        try #require(space.waitForExistence(timeout: 4))
        app.typeKey(.space, modifierFlags: [])
        try edit(app, title: "Orchard")
        let library = app.buttons["space-library"].firstMatch
        try #require(library.waitForExistence(timeout: 4))
        library.click()
        let tree = app.buttons["object-tree"].firstMatch
        try #require(tree.waitForExistence(timeout: 4))
        capture(app, "Object Library")
        tree.click()
        try #require(tree.waitForNonExistence(timeout: 4))
        addChild(app)
        try edit(app, title: "Harvest")
        #expect(space.value as? String == "Harvest")
        app.typeKey(.return, modifierFlags: [])
        try edit(app, title: "Compost")
        let projectedYaw = -12 - 0.13 * space.frame.width * 0.36
        let anchor = space.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.15))
        anchor.click(
            forDuration: 0.25, thenDragTo: space.coordinate(withNormalizedOffset: CGVector(dx: 0.28, dy: 0.23)))
        capture(app, "3D Map")
        func toggle(_ name: String) throws {
            app.menuBars.menuBarItems["Workspace"].firstMatch.click()
            app.menuItems["3D Options"].firstMatch.hover()
            let option = app.menuItems[name].firstMatch
            try #require(option.waitForExistence(timeout: 3))
            try #require(option.isEnabled)
            option.click()
            try #require(space.wait(for: \.isHittable, toEqual: true, timeout: 3))
            #expect(space.value as? String == "Compost")
        }
        try toggle("Smooth Edges")
        try toggle("Translucent Labels")
        capture(app, "3D single sample")
        try toggle("Smooth Edges")
        try toggle("Translucent Labels")
        app.buttons["show-inspector"].firstMatch.click()
        let fit = app.buttons["fit-space"].firstMatch
        try #require(fit.waitForExistence(timeout: 4))
        let angle = app.textFields["space-orbit"].firstMatch
        try #require(angle.waitForExistence(timeout: 3))
        let orbit = try #require(angle.value as? String)
        let degrees = try #require(try? FloatingPointFormatStyle<Double>.number.parseStrategy.parse(orbit))
        #expect(abs(degrees - projectedYaw) < 2)
        fit.click()
        capture(app, "3D Inspector")
        app.typeKey("\\", modifierFlags: [.control, .command])
        try #require(map.waitForExistence(timeout: 4))
        #expect(map.value as? String == "Compost")
        app.typeKey(.space, modifierFlags: [])
        try edit(app, title: "Growth")
        #expect(map.value as? String == "Growth")
        capture(app, "3D Companion")
    }

    @Test func exportMap() throws {
        let app = launched()
        defer { app.terminate() }
        let dir = URL(
            filePath: try #require(ProcessInfo.processInfo.environment["PETAMINDA_FIXTURES"]),
            directoryHint: .isDirectory)
        let source = dir.appending(path: "NewCity.imx")
        let bytes = try Data(contentsOf: source)
        let open = app.buttons["welcome-import"].firstMatch
        try #require(open.waitForExistence(timeout: 5))
        open.click()
        choosePath(source, app: app)
        app.typeKey(.return, modifierFlags: [])
        let view = canvas(app)
        try #require(view.waitForExistence(timeout: 6))
        app.typeKey(.rightArrow, modifierFlags: [])
        app.typeKey(.space, modifierFlags: [])
        try edit(app, title: "Station")
        app.menuBars.menuBarItems["File"].click()
        let export = app.menuItems["Export a Copy…"].firstMatch
        capture(app, "Export Menu")
        try #require(export.waitForExistence(timeout: 3) && export.isEnabled)
        export.click()
        let save = app.buttons["save-copy"].firstMatch
        try #require(save.waitForExistence(timeout: 5))
        capture(app, "Map Export")
        app.typeKey(.escape, modifierFlags: [])
        try #require(save.waitForNonExistence(timeout: 3))
        app.typeKey("e", modifierFlags: [.control, .command])
        try #require(save.waitForExistence(timeout: 5))
        try #require(save.wait(for: \.isEnabled, toEqual: true, timeout: 4))
        save.click()
        try #require(app.buttons["OKButton"].firstMatch.waitForExistence(timeout: 4))
        choosePath(dir, app: app)
        let name = "Export-\(UUID().uuidString.prefix(8))"
        app.typeKey("a", modifierFlags: .command)
        app.typeText(name)
        app.typeKey(.return, modifierFlags: [])
        try #require(save.waitForNonExistence(timeout: 5))
        let result = try Data(contentsOf: dir.appending(path: name + ".imx"))
        #expect(try Data(contentsOf: source) == bytes)
        let map = try IMXReader.read(result).map
        #expect(map.idea("3")?.title == "Station")
        #expect(map.title == "都市計画")
        #expect(view.value as? String == "Station")
        app.typeKey("z", modifierFlags: .command)
        #expect(view.value as? String == "Transport")
    }

    @Test func importOutline() throws {
        let app = launched()
        defer { app.terminate() }
        let dir = URL(
            filePath: try #require(ProcessInfo.processInfo.environment["PETAMINDA_FIXTURES"]),
            directoryHint: .isDirectory)
        let source = dir.appending(path: "Field.opml")
        let bytes = try Data(contentsOf: source)
        let welcome = app.buttons["welcome-other"].firstMatch
        try #require(welcome.waitForExistence(timeout: 5))
        let accept = app.buttons["open-outline-copy"].firstMatch
        for commit in [false, true] {
            if commit { app.typeKey("i", modifierFlags: [.control, .command]) } else { welcome.click() }
            choosePath(source, app: app)
            app.typeKey(.return, modifierFlags: [])
            try #require(accept.waitForExistence(timeout: 5))
            try #require(accept.wait(for: \.isEnabled, toEqual: true, timeout: 5))
            if commit {
                accept.click()
            } else {
                capture(app, "Outline Preview")
                app.typeKey(.escape, modifierFlags: [])
                try #require(accept.waitForNonExistence(timeout: 4))
                #expect(welcome.exists)
            }
        }
        let view = canvas(app)
        try #require(view.waitForExistence(timeout: 5))
        #expect(view.value as? String == "Fieldwork")
        app.typeKey(.rightArrow, modifierFlags: [])
        app.typeKey(.space, modifierFlags: [])
        try edit(app, title: "Paper")
        #expect(view.value as? String == "Paper")
        #expect(try Data(contentsOf: source) == bytes)
    }

    @Test func officeCopy() throws {
        let app = launched()
        defer { app.terminate() }
        let dir = URL(
            filePath: try #require(ProcessInfo.processInfo.environment["PETAMINDA_FIXTURES"]),
            directoryHint: .isDirectory)
        let start = app.buttons["welcome-sample"].firstMatch
        try #require(start.waitForExistence(timeout: 5))
        start.click()
        try #require(canvas(app).waitForExistence(timeout: 5))
        app.typeKey("e", modifierFlags: [.control, .command])
        let picker = app.popUpButtons["map-file-format"].firstMatch
        try #require(picker.waitForExistence(timeout: 5))
        picker.click()
        let item = app.menuItems["Word Document (.docx)"].firstMatch
        try #require(item.waitForExistence(timeout: 4))
        item.click()
        let check = app.checkBoxes["Number headings"].firstMatch
        try #require(check.waitForExistence(timeout: 4))
        check.click()
        let export = app.buttons["save-copy"].firstMatch
        try #require(export.wait(for: \.isEnabled, toEqual: true, timeout: 6))
        capture(app, "Word Copy")
        export.click()
        try #require(app.buttons["OKButton"].firstMatch.waitForExistence(timeout: 4))
        choosePath(dir, app: app)
        let name = "Office-\(UUID().uuidString.prefix(8))"
        app.typeKey("a", modifierFlags: .command)
        app.typeText(name)
        app.typeKey(.return, modifierFlags: [])
        try #require(export.waitForNonExistence(timeout: 6))
        let data = try Data(contentsOf: dir.appending(path: name + ".docx"))
        let copy = try OutlineReader.read(data, pathExtension: "docx")
        #expect(copy.file.map.ideas.count == 25 && copy.file.map.title == "A weekend\nby rail")
    }

    @Test func vectorCopy() throws {
        let app = launched()
        defer { app.terminate() }
        let dir = URL(
            filePath: try #require(ProcessInfo.processInfo.environment["PETAMINDA_FIXTURES"]),
            directoryHint: .isDirectory)
        let start = app.buttons["welcome-sample"].firstMatch
        try #require(start.waitForExistence(timeout: 5))
        start.click()
        try #require(canvas(app).waitForExistence(timeout: 5))
        app.typeKey("e", modifierFlags: [.control, .command])
        let picker = app.popUpButtons["map-file-format"].firstMatch
        try #require(picker.waitForExistence(timeout: 5))
        picker.click()
        let item = app.menuItems["Compressed SVG (.svgz)"].firstMatch
        try #require(item.waitForExistence(timeout: 4))
        item.click()
        let check = app.checkBoxes["Transparent background"].firstMatch
        try #require(check.waitForExistence(timeout: 4))
        check.click()
        let export = app.buttons["save-copy"].firstMatch
        try #require(export.wait(for: \.isEnabled, toEqual: true, timeout: 6))
        capture(app, "Vector Copy")
        export.click()
        try #require(app.buttons["OKButton"].firstMatch.waitForExistence(timeout: 4))
        choosePath(dir, app: app)
        let name = "Vector-\(UUID().uuidString.prefix(8))"
        app.typeKey("a", modifierFlags: .command)
        app.typeText(name)
        app.typeKey(.return, modifierFlags: [])
        try #require(export.waitForNonExistence(timeout: 6))
        let data = try Data(contentsOf: dir.appending(path: name + ".svgz"))
        #expect(data.starts(with: [31, 139, 8]))
    }

    @Test func travelCopy() throws {
        let app = launched()
        defer { app.terminate() }
        let dir = URL(
            filePath: try #require(ProcessInfo.processInfo.environment["PETAMINDA_FIXTURES"]),
            directoryHint: .isDirectory)
        let start = app.buttons["welcome-sample"].firstMatch
        try #require(start.waitForExistence(timeout: 5))
        start.click()
        try #require(canvas(app).waitForExistence(timeout: 5))
        app.typeKey("e", modifierFlags: [.control, .command])
        let picker = app.popUpButtons["map-file-format"].firstMatch
        try #require(picker.waitForExistence(timeout: 5))
        picker.click()
        let item = app.menuItems["Pack & Go (.petapack)"].firstMatch
        try #require(item.waitForExistence(timeout: 4))
        item.click()
        let export = app.buttons["save-copy"].firstMatch
        try #require(export.wait(for: \.isEnabled, toEqual: true, timeout: 6))
        capture(app, "Travel Copy")
        export.click()
        try #require(app.buttons["OKButton"].firstMatch.waitForExistence(timeout: 4))
        choosePath(dir, app: app)
        let name = "Tour-\(UUID().uuidString.prefix(8))"
        app.typeKey("a", modifierFlags: .command)
        app.typeText(name)
        app.typeKey(.return, modifierFlags: [])
        try #require(export.waitForNonExistence(timeout: 6))
        let url = dir.appending(path: name + ".petapack")
        let data = try Data(contentsOf: url)
        #expect(try TravelPack.read(data).map.ideas.count == 25)
        app.terminate()
        launchInForeground(app)
        let open = app.buttons["welcome-open"].firstMatch
        try #require(open.waitForExistence(timeout: 5))
        open.click()
        choosePath(url, app: app)
        app.typeKey(.return, modifierFlags: [])
        let view = canvas(app)
        try #require(view.waitForExistence(timeout: 6))
        app.typeKey(.rightArrow, modifierFlags: [])
        app.typeKey(.space, modifierFlags: [])
        try edit(app, title: "Transit")
        #expect(view.value as? String == "Transit")
        #expect(try Data(contentsOf: url) == data)
    }

    @Test func printPreview() throws {
        let app = launched()
        defer { app.terminate() }
        let dir = URL(
            filePath: try #require(ProcessInfo.processInfo.environment["PETAMINDA_FIXTURES"]),
            directoryHint: .isDirectory)
        let start = app.buttons["welcome-sample"].firstMatch
        try #require(start.waitForExistence(timeout: 5))
        start.click()
        try #require(canvas(app).waitForExistence(timeout: 5))
        app.typeKey("p", modifierFlags: .command)
        let picker = app.popUpButtons["paper-scale"].firstMatch
        try #require(picker.waitForExistence(timeout: 6))
        picker.click()
        let grid = app.menuItems["Poster Grid"].firstMatch
        try #require(grid.waitForExistence(timeout: 3))
        grid.click()
        let next = app.buttons["paper-next"].firstMatch
        try #require(next.wait(for: \.isEnabled, toEqual: true, timeout: 6))
        next.click()
        let save = app.buttons["paper-pdf"].firstMatch
        try #require(save.wait(for: \.isEnabled, toEqual: true, timeout: 6))
        capture(app, "Paper preview")
        save.click()
        try #require(app.buttons["OKButton"].firstMatch.waitForExistence(timeout: 4))
        choosePath(dir, app: app)
        let name = "Print-\(UUID().uuidString.prefix(8))"
        app.typeKey("a", modifierFlags: .command)
        app.typeText(name)
        app.typeKey(.return, modifierFlags: [])
        try #require(save.waitForNonExistence(timeout: 6))
        let data = try Data(contentsOf: dir.appending(path: name + ".pdf"))
        #expect(data.starts(with: Data("%PDF".utf8)))
        app.typeKey("p", modifierFlags: [.control, .command])
        let cancel = app.sheets["PDPrintPanel"].buttons["PDCancel"].firstMatch
        try #require(cancel.waitForExistence(timeout: 18))
        try #require(cancel.wait(for: \.isHittable, toEqual: true, timeout: 15))
        cancel.click()
        try #require(cancel.waitForNonExistence(timeout: 15))
        app.typeKey("p", modifierFlags: .command)
        try #require(next.waitForExistence(timeout: 6))
        try #require(next.wait(for: \.isEnabled, toEqual: true, timeout: 6))
        app.typeKey(.escape, modifierFlags: [])
        #expect(save.waitForNonExistence(timeout: 4))
    }

    @Test func protectMap() throws {
        let app = launched()
        defer { app.terminate() }
        let base = URL(
            filePath: try #require(ProcessInfo.processInfo.environment["PETAMINDA_FIXTURES"]),
            directoryHint: .isDirectory)
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        let surface = canvas(app)
        try #require(surface.waitForExistence(timeout: 5))
        addChild(app)
        try edit(app, title: "Tide patterns")
        app.typeKey("s", modifierFlags: .command)
        try #require(app.buttons["OKButton"].firstMatch.waitForExistence(timeout: 5))
        choosePath(base, app: app)
        let name = "Coast-\(UUID().uuidString.prefix(8))"
        app.typeKey("a", modifierFlags: .command)
        app.typeText(name)
        app.typeKey(.return, modifierFlags: [])
        let url = base.appending(path: name + ".petaminda")
        let end = Date().addingTimeInterval(6)
        while Date() < end && (try? NativePackage.open(url)) == nil {
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        let original = try NativePackage.open(url)
        #expect(original.map.ideas.count == 2)
        func fileMenu(_ title: String) throws {
            app.menuBars.menuBarItems["File"].click()
            let item = app.menuItems[title].firstMatch
            try #require(item.waitForExistence(timeout: 4))
            item.click()
        }
        let phrase = "garden walk test value"
        func enter(_ id: String, _ sample: String) throws {
            let field = app.secureTextFields[id].firstMatch
            try #require(field.waitForExistence(timeout: 6))
            field.click()
            app.typeText(sample)
        }
        try fileMenu("Set Password…")
        try enter("new-map-password", phrase)
        try enter("confirm-map-password", phrase)
        let apply = app.buttons["apply-password"].firstMatch
        try #require(apply.wait(for: \.isEnabled, toEqual: true, timeout: 4))
        capture(app, "Set Password")
        apply.click()
        try #require(apply.waitForNonExistence(timeout: 6))
        app.typeKey("s", modifierFlags: .command)
        func checkOnDisk() throws {
            let deadline = Date().addingTimeInterval(8)
            while Date() < deadline {
                if let box = try? ProtectedMap.native(in: FileWrapper(url: url)) {
                    #expect(try box.unlock(password: phrase).file == original)
                    return
                }
                RunLoop.current.run(until: Date().addingTimeInterval(0.1))
            }
            Issue.record("No protected snapshot")
            throw MapError.invalidFile
        }
        try checkOnDisk()
        try fileMenu("Lock Map")
        try #require(surface.waitForNonExistence(timeout: 6))
        try enter("unlock-password", phrase)
        app.buttons["unlock-map"].firstMatch.click()
        try #require(surface.waitForExistence(timeout: 6))
        app.terminate()
        launchInForeground(app)
        let open = app.buttons["welcome-open"].firstMatch
        try #require(open.waitForExistence(timeout: 6))
        open.click()
        choosePath(url, app: app)
        app.typeKey(.return, modifierFlags: [])
        try enter("unlock-password", phrase)
        #expect(!canvas(app).exists)
        capture(app, "Unlock")
        app.buttons["unlock-map"].firstMatch.click()
        try #require(canvas(app).waitForExistence(timeout: 6))
        app.typeKey(.rightArrow, modifierFlags: [])
        #expect(canvas(app).value as? String == "Tide patterns")
        try checkOnDisk()
    }

    @Test func guidedMap() throws {
        let app = launched()
        defer { app.terminate() }
        let start = app.buttons["welcome-library"].firstMatch
        try #require(start.waitForExistence(timeout: 5))
        start.click()
        let topic = app.buttons["guide-topic"].firstMatch
        try #require(topic.waitForExistence(timeout: 5))
        if app.sheets.firstMatch.exists {
            Attachment.record(app.sheets.firstMatch.screenshot().pngRepresentation, named: "Map Library.png")
        } else {
            capture(app, "Map Library")
        }
        topic.click()
        let field = app.textFields["guide-title"].firstMatch
        try #require(field.waitForExistence(timeout: 4))
        field.click()
        app.typeText("Urban gardens")
        app.buttons["guide-next"].firstMatch.click()
        let lines = app.textViews["guide-lines"].firstMatch
        try #require(lines.waitForExistence(timeout: 5))
        lines.click()
        app.typeText("Soil\nRaised beds\nPlants")
        let create = app.buttons["guide-finish"].firstMatch
        try #require(create.wait(for: \.isEnabled, toEqual: true, timeout: 5))
        if app.sheets.firstMatch.exists {
            Attachment.record(app.sheets.firstMatch.screenshot().pngRepresentation, named: "Guided Map.png")
        } else {
            capture(app, "Guided Map")
        }
        create.click()
        let view = canvas(app)
        try #require(view.waitForExistence(timeout: 5))
        #expect(view.value as? String == "Urban gardens")
        app.typeKey(.rightArrow, modifierFlags: [])
        #expect(view.value as? String != "Urban gardens")
    }

    @Test func personalLibrary() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-ApplePersistenceIgnoreState", "YES", "-PetaMindaTemporaryLibrary", UUID().uuidString,
        ]
        launchInForeground(app)
        defer { app.terminate() }
        let sample = app.buttons["welcome-sample"].firstMatch
        try #require(sample.waitForExistence(timeout: 5))
        sample.click()
        let view = canvas(app)
        try #require(view.waitForExistence(timeout: 5))
        app.typeKey(.rightArrow, modifierFlags: [])
        let title = try #require(view.value as? String)
        app.menuBars.menuBarItems["File"].click()
        let part = app.menuItems["Save Map Part…"].firstMatch
        try #require(part.waitForExistence(timeout: 3))
        part.click()
        let save = app.buttons["save-to-library"].firstMatch
        try #require(save.waitForExistence(timeout: 5))
        try #require(save.wait(for: \.isEnabled, toEqual: true, timeout: 6))
        save.click()
        try #require(save.waitForNonExistence(timeout: 5))
        app.typeKey(.leftArrow, modifierFlags: [])
        app.typeKey("n", modifierFlags: [.shift, .command])
        let item = app.staticTexts[title].firstMatch
        try #require(item.waitForExistence(timeout: 5))
        item.click()
        let insert = app.buttons["use-library-item"].firstMatch
        try #require(insert.wait(for: \.isEnabled, toEqual: true, timeout: 6))
        capture(app, "Saved Part")
        insert.click()
        try #require(insert.waitForNonExistence(timeout: 5))
        #expect(view.value as? String == title)
        app.typeKey("z", modifierFlags: .command)
        #expect(view.exists)
    }

    @Test func protectedTemplate() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-ApplePersistenceIgnoreState", "YES", "-PetaMindaTemporaryLibrary", UUID().uuidString,
        ]
        launchInForeground(app)
        defer { app.terminate() }
        let start = app.buttons["welcome-new"].firstMatch
        try #require(start.waitForExistence(timeout: 5))
        start.click()
        let surface = canvas(app)
        try #require(surface.waitForExistence(timeout: 5))
        surface.doubleClick()
        try edit(app, title: "First draft")
        func fileAction(_ title: String) throws {
            app.menuBars.menuBarItems["File"].click()
            let action = app.menuItems[title].firstMatch
            try #require(action.waitForExistence(timeout: 4))
            action.click()
        }
        let phrase = "map library example phrase"
        func password(_ id: String) throws {
            let input = app.secureTextFields[id].firstMatch
            try #require(input.waitForExistence(timeout: 5))
            input.click()
            app.typeText(phrase)
        }
        try fileAction("Set Password…")
        try password("new-map-password")
        try password("confirm-map-password")
        let confirm = app.buttons["apply-password"].firstMatch
        try #require(confirm.wait(for: \.isEnabled, toEqual: true, timeout: 5))
        confirm.click()
        try #require(confirm.waitForNonExistence(timeout: 5))
        try fileAction("Save as Template…")
        let name = app.textFields["library-name"].firstMatch
        try #require(name.waitForExistence(timeout: 5))
        #expect(name.value as? String == "Template")
        name.click()
        app.typeKey("a", modifierFlags: .command)
        app.typeText("Shared plan")
        let save = app.buttons["save-to-library"].firstMatch
        save.click()
        try #require(save.waitForNonExistence(timeout: 6))
        surface.doubleClick()
        try edit(app, title: "Second draft")
        app.typeKey("n", modifierFlags: [.command, .shift])
        let favorite = app.buttons["library-favorite"].firstMatch
        try #require(favorite.waitForExistence(timeout: 6))
        favorite.click()
        let trash = app.buttons["library-trash"].firstMatch
        try #require(trash.wait(for: \.isEnabled, toEqual: true, timeout: 5))
        trash.click()
        try #require(trash.waitForNonExistence(timeout: 5))
        app.staticTexts["Trash"].firstMatch.click()
        let restore = app.buttons["Restore"].firstMatch
        try #require(restore.waitForExistence(timeout: 5))
        restore.click()
        try #require(restore.waitForNonExistence(timeout: 5))
        app.staticTexts["Favorites"].firstMatch.click()
        let open = app.buttons["use-library-item"].firstMatch
        try #require(open.waitForExistence(timeout: 5))
        #expect(!open.isEnabled)
        capture(app, "Protected Template")
        try password("library-password")
        try #require(open.wait(for: \.isEnabled, toEqual: true, timeout: 5))
        open.click()
        try #require(open.waitForNonExistence(timeout: 6))
        let copy = canvas(app)
        let deadline = Date().addingTimeInterval(6)
        while Date() < deadline && (!copy.exists || copy.value as? String != "First draft") {
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        try #require(copy.exists && copy.value as? String == "First draft")
        try fileAction("Lock Map")
        try #require(app.secureTextFields["unlock-password"].firstMatch.waitForExistence(timeout: 5))
    }

    @Test func themeChooser() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-ApplePersistenceIgnoreState", "YES", "-PetaMindaTemporaryLibrary", UUID().uuidString,
        ]
        launchInForeground(app)
        defer { app.terminate() }
        let sample = app.buttons["welcome-sample"].firstMatch
        try #require(sample.waitForExistence(timeout: 6))
        sample.click()
        let surface = canvas(app)
        try #require(surface.waitForExistence(timeout: 5))
        let title = try #require(surface.value as? String)
        func open() throws {
            app.typeKey("y", modifierFlags: [.command, .control])
            try #require(app.buttons["apply-theme"].firstMatch.waitForExistence(timeout: 6))
        }
        try open()
        let field = app.textFields["theme-search"].firstMatch
        field.click()
        app.typeText("Cobalt")
        let item = app.staticTexts["Cobalt"].firstMatch
        try #require(item.waitForExistence(timeout: 4))
        item.click()
        let apply = app.buttons["apply-theme"].firstMatch
        try #require(apply.wait(for: \.isEnabled, toEqual: true, timeout: 6))
        capture(app, "Theme Preview")
        app.typeKey(.escape, modifierFlags: [])
        try #require(apply.waitForNonExistence(timeout: 5))
        try open()
        let option = app.staticTexts["Harbor"].firstMatch
        try #require(option.waitForExistence(timeout: 6))
        option.click()
        try #require(apply.wait(for: \.isEnabled, toEqual: true, timeout: 6))
        apply.click()
        try #require(apply.waitForNonExistence(timeout: 5))
        #expect(surface.value as? String == title)
        app.menuBars.menuBarItems["Edit"].click()
        let undo = app.menuBars.menuBarItems["Edit"].menuItems.element(boundBy: 0)
        try #require(undo.waitForExistence(timeout: 3))
        try #require(undo.title.hasPrefix("Undo"))
        try #require(undo.isEnabled)
        undo.click()
        try open()
        let current = app.staticTexts["preview-theme-name"].firstMatch
        try #require(current.waitForExistence(timeout: 4))
        #expect(current.label == "Lagoon" || current.value as? String == "Lagoon")
        app.typeKey(.escape, modifierFlags: [])
        try #require(apply.waitForNonExistence(timeout: 5))
        #expect(surface.value as? String == title)
    }

    @Test func preferences() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-ApplePersistenceIgnoreState", "YES", "-PetaMindaTemporaryLibrary", UUID().uuidString,
        ]
        launchInForeground(app)
        defer { app.terminate() }
        let welcome = app.buttons["welcome-new"].firstMatch
        try #require(welcome.waitForExistence(timeout: 6))
        let launch = app.popUpButtons["startup-choice"].firstMatch
        // Settings restores its last pane independently of the temporary
        // library. Navigate through the toolbar and leave that pane selected.
        let settings = app.windows.containing(.button, identifier: "General").firstMatch
        var prior = ""
        func show() throws {
            app.typeKey(",", modifierFlags: .command)
            let general = settings.toolbars.buttons["General"].firstMatch
            try #require(general.waitForExistence(timeout: 6))
            prior = settings.title
            try #require(["General", "Editor", "Proofing"].contains(prior))
            general.click()
            try #require(launch.waitForExistence(timeout: 6))
        }
        func close() throws {
            if prior != "General" {
                settings.toolbars.buttons[prior].firstMatch.click()
                try #require(settings.wait(for: \.title, toEqual: prior, timeout: 5))
            }
            app.typeKey("w", modifierFlags: .command)
            try #require(settings.waitForNonExistence(timeout: 5))
        }
        try show()
        capture(app, "General Settings")
        launch.click()
        app.menuItems["New Mind Map"].firstMatch.click()
        try close()
        try #require(launch.waitForNonExistence(timeout: 4))
        app.terminate()
        launchInForeground(app)
        try #require(canvas(app).waitForExistence(timeout: 6))
        #expect(!welcome.exists)
        try show()
        let reset = app.buttons["reset-options"].firstMatch
        reset.click()
        let apply = app.buttons["Restore Defaults"].firstMatch
        try #require(apply.waitForExistence(timeout: 5))
        apply.click()
        try #require(apply.waitForNonExistence(timeout: 5))
        try close()
        try #require(launch.waitForNonExistence(timeout: 5))
        app.terminate()
        launchInForeground(app)
        try #require(welcome.waitForExistence(timeout: 6))
    }

    @Test func versionCopy() throws {
        let app = launched()
        defer { app.terminate() }
        let base = URL(
            filePath: try #require(ProcessInfo.processInfo.environment["PETAMINDA_FIXTURES"]),
            directoryHint: .isDirectory)
        let begin = app.buttons["welcome-new"].firstMatch
        try #require(begin.waitForExistence(timeout: 6))
        begin.click()
        let surface = canvas(app)
        try #require(surface.waitForExistence(timeout: 4))
        surface.doubleClick()
        try edit(app, title: "First draft")
        app.typeKey("s", modifierFlags: .command)
        try #require(app.buttons["OKButton"].firstMatch.waitForExistence(timeout: 5))
        choosePath(base, app: app)
        let name = "Dunes-\(UUID().uuidString.prefix(6))"
        app.typeKey("a", modifierFlags: .command)
        app.typeText(name)
        app.typeKey(.return, modifierFlags: [])
        let target = base.appending(path: name + ".petaminda")
        let end = Date().addingTimeInterval(6)
        while Date() < end && (try? NativePackage.open(target)) == nil {
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        let first = try NativePackage.open(target)
        let menu = app.menuBars.menuBarItems["File"]
        menu.click()
        for command in ["Open Recent", "Save As…", "Duplicate", "Revert To"] {
            #expect(app.menuItems[command].firstMatch.exists)
        }
        let recent = app.menuItems["Recent Maps…"].firstMatch
        try #require(recent.waitForExistence(timeout: 4))
        recent.click()
        let entry = app.descendants(matching: .any)["recent-" + name + ".petaminda"].firstMatch
        try #require(entry.waitForExistence(timeout: 6))
        app.typeKey("w", modifierFlags: .command)
        try #require(entry.waitForNonExistence(timeout: 5))
        let versions = app.menuItems["Saved Versions…"].firstMatch
        menu.click()
        try #require(versions.isEnabled)
        versions.click()
        let open = app.buttons["open-version-copy"].firstMatch
        try #require(open.waitForExistence(timeout: 5))
        app.typeKey(.escape, modifierFlags: [])
        try #require(open.waitForNonExistence(timeout: 4))
        menu.click()
        versions.click()
        try #require(open.waitForExistence(timeout: 5))
        capture(app, "Local Versions")
        open.click()
        try #require(open.waitForNonExistence(timeout: 5))
        try #require(app.windows.element(boundBy: 1).waitForExistence(timeout: 4))
        #expect(surface.value as? String == "First draft")
        surface.doubleClick()
        try edit(app, title: "Separate draft")
        #expect(surface.value as? String == "Separate draft")
        #expect(try NativePackage.open(target) == first)
    }

    @Test func offlineHelp() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-ApplePersistenceIgnoreState", "YES", "-PetaMindaTemporaryLibrary", UUID().uuidString,
        ]
        launchInForeground(app)
        defer { app.terminate() }
        let welcome = app.buttons["welcome-new"].firstMatch
        try #require(welcome.waitForExistence(timeout: 5))
        app.menuBars.menuBarItems["Help"].click()
        let help = app.menuBars.menuBarItems["Help"].menuItems["PetaMinda Help"].firstMatch
        try #require(help.waitForExistence(timeout: 4))
        help.click()
        let pane = app.windows["PetaMinda Help"].firstMatch
        try #require(pane.waitForExistence(timeout: 6))
        Attachment.record(pane.screenshot().pngRepresentation, named: "Help Topics.png")
        let field = pane.searchFields.firstMatch
        try #require(field.waitForExistence(timeout: 5))
        app.typeKey("f", modifierFlags: .command)
        app.typeText("imtx")
        let topic = pane.descendants(matching: .any)["help-page-exchange"].firstMatch
        try #require(topic.waitForExistence(timeout: 5))
        Attachment.record(pane.screenshot().pngRepresentation, named: "Help Search.png")
        app.typeKey(.return, modifierFlags: [])
        let related = pane.links["related-print"].firstMatch
        try #require(related.waitForExistence(timeout: 5))
        related.click()
        try #require(pane.descendants(matching: .any)["help-page-print"].firstMatch.waitForExistence(timeout: 5))
        pane.buttons["help-back"].firstMatch.click()
        try #require(topic.waitForExistence(timeout: 5))
        app.typeKey("w", modifierFlags: .command)
        try #require(pane.waitForNonExistence(timeout: 4))
        welcome.click()
        try #require(canvas(app).waitForExistence(timeout: 5))
        app.typeKey("/", modifierFlags: [.shift, .command])
        if app.menuBars.menuBarItems["Help"].isSelected {
            app.typeKey(.downArrow, modifierFlags: [])
            app.typeKey(.return, modifierFlags: [])
        }
        try #require(pane.waitForExistence(timeout: 5))
    }

    // XCUI finishes the previous diagnostic recording on the main run
    // loop. A synchronous launch nested in that waiter can hold completion
    // until the recording watchdog interrupts the next test. Suspend the
    // actor at the boundary and between sheets, keeping diagnostics on.
    @Test func exampleBrowser() async throws {
        try await Task.sleep(for: .milliseconds(500))
        let app = launched()
        defer { app.terminate() }
        try browseExamples(in: app)
    }

    // Keep a continuous, full-length exercise as well as the two isolated
    // scenarios. There is no runner teardown between the two galleries.
    @Test func gallerySequence() async throws {
        let app = launched()
        defer { app.terminate() }
        try browseExamples(in: app)
        try #require(app.state == .runningForeground)
        app.typeKey("1", modifierFlags: [.shift, .command])
        try await browseIllustrations(in: app)
    }

    private func browseExamples(in app: XCUIApplication) throws {
        let browse = app.buttons["welcome-examples"].firstMatch
        try #require(browse.waitForExistence(timeout: 5))
        capture(app, "Explore")
        browse.click()
        let window = app.windows["Example Maps"].firstMatch
        try #require(window.waitForExistence(timeout: 5))
        func preview(_ id: String) -> XCUIElement {
            window.descendants(matching: .any)["example-preview-" + id].firstMatch
        }
        try #require(preview("spm").waitForExistence(timeout: 9))
        Attachment.record(window.screenshot().pngRepresentation, named: "Examples.png")
        let activity = window.buttons["example-activity"].firstMatch
        try #require(activity.waitForExistence(timeout: 4))
        activity.click()
        let instructions = app.staticTexts["Make it yours"].firstMatch
        try #require(instructions.waitForExistence(timeout: 4))
        app.typeKey(.escape, modifierFlags: [])
        try #require(instructions.waitForNonExistence(timeout: 4))
        let credit = window.links["example-license"].firstMatch
        try #require(credit.waitForExistence(timeout: 4))
        credit.click()
        let dismiss = app.buttons["Done"].firstMatch
        try #require(dismiss.waitForExistence(timeout: 4))
        Attachment.record(window.screenshot().pngRepresentation, named: "Example credits.png")
        dismiss.click()
        try #require(dismiss.waitForNonExistence(timeout: 4))
        let row = window.staticTexts["Catching up after a missed school term"].firstMatch
        try #require(row.waitForExistence(timeout: 5))
        row.click()
        try #require(preview("catchup").waitForExistence(timeout: 5))
        app.typeKey(.downArrow, modifierFlags: [])
        try #require(preview("macbeth").waitForExistence(timeout: 5))
        app.typeKey("1", modifierFlags: .command)
        Attachment.record(window.screenshot().pngRepresentation, named: "Example detail.png")
        app.typeKey("0", modifierFlags: .command)
        let filter = window.popUpButtons["example-filter"].firstMatch
        try #require(filter.waitForExistence(timeout: 3))
        filter.click()
        app.menuItems["Economics"].firstMatch.click()
        try #require(preview("trade").waitForExistence(timeout: 6))
        app.typeKey("f", modifierFlags: .command)
        app.typeText("unknownxyz")
        let clear = window.buttons["example-clear"].firstMatch
        try #require(clear.waitForExistence(timeout: 4))
        clear.click()
        app.typeKey("f", modifierFlags: .command)
        app.typeText("hidden planet")
        try #require(preview("transit").waitForExistence(timeout: 5))
        Attachment.record(window.screenshot().pngRepresentation, named: "Example search.png")
        app.typeKey(.return, modifierFlags: [])
        try #require(canvas(app).waitForExistence(timeout: 6))
        let original = try #require(canvas(app).value as? String)
        #expect(original.replacingOccurrences(of: "\n", with: " ") == "How do we find a hidden planet?")
        app.typeKey(.space, modifierFlags: [])
        try edit(app, title: "My star chart")
        let file = app.menuBars.menuBarItems["File"]
        file.click()
        file.menuItems["Example Maps…"].firstMatch.click()
        try #require(window.buttons["example-open"].firstMatch.waitForExistence(timeout: 4))
        window.buttons["example-open"].firstMatch.click()
        try #require(canvas(app).waitForExistence(timeout: 6))
        #expect(canvas(app).value as? String == original)
        capture(app, "Fresh example")
        file.click()
        file.menuItems["Example Maps…"].firstMatch.click()
        try #require(preview("transit").waitForExistence(timeout: 5))
        app.typeKey(.escape, modifierFlags: [])
        let count = window.staticTexts["60 examples"].firstMatch
        let reset = count.waitForExistence(timeout: 4)
        capture(app, "Example reset")
        try #require(reset && preview("transit").exists)
        app.typeKey("w", modifierFlags: .command)
        try #require(window.waitForNonExistence(timeout: 4))
    }

    @Test func branchArtwork() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        let view = canvas(app)
        try #require(view.waitForExistence(timeout: 5))
        addChild(app)
        try edit(app, title: "Make it")
        let pencil = app.buttons["branch-art-pencil"].firstMatch
        let regular = app.buttons["branch-art-plain"].firstMatch
        let apply = app.buttons["Apply"].firstMatch
        func openArt() throws {
            app.menuBars.menuBarItems["Draw"].click()
            let action = app.menuItems["Branch Artwork…"].firstMatch
            try #require(action.waitForExistence(timeout: 3) && action.isEnabled)
            action.click()
            try #require(regular.waitForExistence(timeout: 4))
        }
        try openArt()
        #expect(!apply.isEnabled)
        app.typeKey(.rightArrow, modifierFlags: [])
        #expect(apply.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        app.typeKey(.escape, modifierFlags: [])
        try #require(regular.waitForNonExistence(timeout: 4))
        try openArt()
        #expect(regular.isSelected)
        try #require(pencil.waitForExistence(timeout: 3))
        pencil.click()
        #expect(pencil.isSelected)
        capture(app, "Choose artwork")
        app.typeKey(.return, modifierFlags: [])
        try #require(regular.waitForNonExistence(timeout: 4))
        #expect(view.value as? String == "Make it")
        capture(app, "Pencil stroke")
        try openArt()
        #expect(pencil.isSelected)
        app.typeKey(.escape, modifierFlags: [])
        try #require(regular.waitForNonExistence(timeout: 4))
        app.typeKey("z", modifierFlags: .command)
        try openArt()
        #expect(regular.isSelected)
        app.typeKey(.escape, modifierFlags: [])
    }

    @Test func insertPalette() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        let view = canvas(app)
        try #require(view.waitForExistence(timeout: 5))
        app.menuBars.menuBarItems["Draw"].click()
        let palette = app.menuItems["Show Shape Palette"].firstMatch
        try #require(palette.waitForExistence(timeout: 3))
        palette.click()
        let control = app.buttons["stencil-Decision"].firstMatch
        try #require(control.waitForExistence(timeout: 4))
        let source = control.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
        let destination = view.coordinate(withNormalizedOffset: CGVector(dx: 0.77, dy: 0.27))
        source.click(forDuration: 0.55, thenDragTo: destination, withVelocity: .slow, thenHoldForDuration: 0.45)
        let changed = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier == %@ AND value == %@", "map-canvas", "Decision")
        ).firstMatch
        try #require(changed.waitForExistence(timeout: 5))
        try #require(view.value as? String == "Decision")
        capture(app, "Decision Drop")
        app.typeKey("z", modifierFlags: .command)
        #expect(view.value as? String == "Central Idea")
        let text = app.buttons["stencil-Floating Text"].firstMatch
        try #require(text.isHittable)
        text.click()
        try edit(app, title: "Reference")
        #expect(view.value as? String == "Reference")
        app.buttons["stencil-close"].firstMatch.click()
        #expect(control.waitForNonExistence(timeout: 3))
    }

    @Test func formatTitles() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        let view = canvas(app)
        try #require(view.waitForExistence(timeout: 5))
        view.click()
        let format = app.menuBars.menuBarItems["Format"]
        try #require(format.waitForExistence(timeout: 3))
        let restore = app.menuItems["Restore Idea Appearance"].firstMatch
        let italic = app.menuItems["Italic"].firstMatch
        func checkMenu(_ enabled: Bool) throws {
            format.click()
            try #require(restore.waitForExistence(timeout: 3))
            try #require(italic.waitForExistence(timeout: 3))
            #expect(restore.isEnabled == enabled && italic.isEnabled == enabled)
        }
        app.typeKey("b", modifierFlags: .command)
        app.typeKey("i", modifierFlags: .command)
        app.typeKey("u", modifierFlags: .command)
        app.typeKey(".", modifierFlags: [.command, .shift])
        try checkMenu(true)
        app.typeKey(.escape, modifierFlags: [])
        capture(app, "Formatted")
        app.typeKey(.space, modifierFlags: [])
        let field = app.textFields["edit-title"].firstMatch
        try #require(field.waitForExistence(timeout: 4))
        try checkMenu(false)
        app.typeKey(.escape, modifierFlags: [])
        try edit(app, title: "Field", commit: false)
        #expect(view.value as? String == "Central Idea")
        try checkMenu(true)
        restore.click()
        capture(app, "Restored")
        app.typeKey("z", modifierFlags: .command)
        capture(app, "Formatting undone")
        app.buttons["show-inspector"].firstMatch.click()
        let title = app.descendants(matching: .any)["inspector-title"].firstMatch
        try #require(title.waitForExistence(timeout: 3))
        #expect(app.staticTexts["25 pt"].firstMatch.waitForExistence(timeout: 3))
        title.click()
        try checkMenu(false)
        app.typeKey(.escape, modifierFlags: [])
        let percent = app.textFields["fill-percent"].firstMatch
        try #require(percent.waitForExistence(timeout: 3))
        percent.click()
        percent.typeKey("a", modifierFlags: .command)
        percent.typeText("35")
        percent.typeKey(.return, modifierFlags: [])
        #expect(percent.value as? String == "35")
        capture(app, "Transparent Fill")
    }

    @Test func styledTitle() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        let view = canvas(app)
        try #require(view.waitForExistence(timeout: 5))
        let title = app.textViews["styled-title"].firstMatch
        func show() throws {
            app.menuBars.menuBarItems["Format"].click()
            let menu = app.menuItems["Edit Styled Title…"].firstMatch
            try #require(menu.waitForExistence(timeout: 4))
            menu.click()
            try #require(title.waitForExistence(timeout: 4))
        }
        try show()
        title.typeKey("a", modifierFlags: .command)
        title.typeText("Island walks")
        title.typeKey(.leftArrow, modifierFlags: [.option, .shift])
        title.typeKey("i", modifierFlags: .command)
        title.typeKey("u", modifierFlags: .command)
        app.buttons["styled-grow"].firstMatch.click()
        capture(app, "Style selected words")
        app.buttons["styled-apply"].firstMatch.click()
        try #require(title.waitForNonExistence(timeout: 4))
        #expect(view.value as? String == "Island walks")
        capture(app, "Emphasized title")
        try show()
        #expect(title.value as? String == "Island walks")
        title.typeKey("a", modifierFlags: .command)
        title.typeText("Cancel this")
        app.typeKey(.escape, modifierFlags: [])
        try #require(title.waitForNonExistence(timeout: 4))
        #expect(view.value as? String == "Island walks")
        app.typeKey("z", modifierFlags: .command)
        #expect(view.value as? String == "Central Idea")
    }

    @Test func saveAllMaps() throws {
        let app = launched()
        defer { app.terminate() }
        let base = URL(
            filePath: try #require(ProcessInfo.processInfo.environment["PETAMINDA_FIXTURES"]),
            directoryHint: .isDirectory)
        let file = app.menuBars.menuBarItems["File"]
        let saveAll = app.menuItems["Save All"].firstMatch
        func verifyMenu() throws {
            file.click()
            try #require(saveAll.waitForExistence(timeout: 3))
            #expect(app.menuItems.matching(identifier: "Save All").count == 1)
        }
        func create(_ title: String, first: Bool) throws -> URL {
            if first {
                app.buttons["welcome-new"].firstMatch.click()
            } else {
                app.typeKey("n", modifierFlags: .command)
            }
            let map = canvas(app)
            try #require(map.waitForExistence(timeout: 5))
            map.doubleClick()
            try edit(app, title: title)
            if first {
                try verifyMenu()
                app.typeKey(.escape, modifierFlags: [])
            }
            let name = title + "-" + String(UUID().uuidString.prefix(6))
            let url = base.appending(path: name + ".petaminda")
            app.typeKey("s", modifierFlags: .command)
            let save = app.buttons["OKButton"].firstMatch
            try #require(save.waitForExistence(timeout: 5))
            choosePath(base, app: app)
            app.typeKey("a", modifierFlags: .command)
            app.typeText(name)
            app.typeKey(.return, modifierFlags: [])
            try #require(save.waitForNonExistence(timeout: 6))
            let deadline = Date().addingTimeInterval(5)
            while Date() < deadline && (try? NativePackage.open(url)) == nil {
                RunLoop.current.run(until: Date().addingTimeInterval(0.1))
            }
            try #require(try NativePackage.open(url).map.title == title)
            map.doubleClick()
            try edit(app, title: "Revised " + title)
            return url
        }
        try #require(app.buttons["welcome-new"].firstMatch.waitForExistence(timeout: 5))
        let one = try create("Lake", first: true)
        let two = try create("Forest", first: false)
        try verifyMenu()
        try #require(saveAll.isEnabled)
        saveAll.click()
        let end = Date().addingTimeInterval(8)
        while Date() < end {
            if (try? NativePackage.open(one).map.title) == "Revised Lake",
                (try? NativePackage.open(two).map.title) == "Revised Forest"
            {
                break
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        #expect(try NativePackage.open(one).map.title == "Revised Lake")
        #expect(try NativePackage.open(two).map.title == "Revised Forest")
        app.typeKey("n", modifierFlags: .command)
        let surface = canvas(app)
        try #require(surface.waitForExistence(timeout: 4))
        surface.doubleClick()
        try #require(app.textFields["edit-title"].firstMatch.waitForExistence(timeout: 4))
        try verifyMenu()
        #expect(!saveAll.isEnabled)
        app.typeKey(.escape, modifierFlags: [])
        try edit(app, title: "Keep this map open")
        try verifyMenu()
        saveAll.click()
        let confirm = app.buttons["OKButton"].firstMatch
        try #require(confirm.waitForExistence(timeout: 6))
        app.typeKey(.escape, modifierFlags: [])
        try #require(confirm.waitForNonExistence(timeout: 4))
        #expect(surface.value as? String == "Keep this map open")
        #expect(try NativePackage.open(one).map.title == "Revised Lake")
        #expect(try NativePackage.open(two).map.title == "Revised Forest")
    }

    @Test func taskBadges() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        let map = canvas(app)
        try #require(map.waitForExistence(timeout: 4))
        addChild(app)
        try edit(app, title: "Opening day")
        let membership = app.checkBoxes["time-membership"].firstMatch
        let save = app.buttons["save-plan"].firstMatch
        func changeTask(inTimeMap: Bool, toggle: Bool) throws {
            app.typeKey("t", modifierFlags: [.command, .control])
            try #require(save.waitForExistence(timeout: 4))
            if !toggle { capture(app, "Membership") }
            let project = app.checkBoxes["project-membership"].firstMatch
            try #require(project.waitForExistence(timeout: 3))
            #expect((project.value as? NSNumber)?.boolValue == true)
            try #require(membership.waitForExistence(timeout: 4))
            #expect((membership.value as? NSNumber)?.boolValue == inTimeMap)
            if toggle { membership.click() }
            save.click()
            try #require(save.waitForNonExistence(timeout: 4))
        }
        try changeTask(inTimeMap: true, toggle: false)
        app.menuBars.menuBarItems["Content"].click()
        app.menuItems["Show on Map"].firstMatch.hover()
        let badges = app.menuItems["Task Badges"].firstMatch
        try #require(badges.waitForExistence(timeout: 4))
        badges.hover()
        let choice = app.menuItems["Time Map Tasks Only"].firstMatch
        try #require(choice.waitForExistence(timeout: 4))
        choice.click()
        capture(app, "Task Badges")
        #expect(map.value as? String == "Opening day")
        try changeTask(inTimeMap: true, toggle: true)
        app.typeKey("7", modifierFlags: [.command, .control])
        let empty = app.buttons["empty-timeline-add"].firstMatch
        try #require(empty.waitForExistence(timeout: 4))
        app.typeKey("8", modifierFlags: [.command, .control])
        let table = app.tables["project-table"].firstMatch
        try #require(table.waitForExistence(timeout: 4))
        #expect(table.descendants(matching: .tableRow).count == 2)
        let chart = app.windows.firstMatch.descendants(matching: .any)["project-canvas"].firstMatch
        try #require((chart.value as? String)?.contains("Opening day · Task") == true)
        capture(app, "Project membership")
        try changeTask(inTimeMap: false, toggle: true)
        app.typeKey("7", modifierFlags: [.command, .control])
        let time = app.windows.firstMatch.descendants(matching: .any)["time-canvas"].firstMatch
        try #require(time.waitForExistence(timeout: 4))
        #expect(!empty.exists)
        #expect((time.value as? String)?.contains("Opening day") == true)
    }

    @Test func keyboardBranches() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        let map = canvas(app)
        try #require(map.waitForExistence(timeout: 5))
        let title = app.textFields["edit-title"].firstMatch
        addChild(app)
        try #require(title.waitForExistence(timeout: 4))
        title.typeText("Community")
        if NSApplication.shared.isFullKeyboardAccessEnabled {
            title.typeKey(.return, modifierFlags: [])
            try #require(title.waitForNonExistence(timeout: 4))
            addChild(app)
        } else {
            title.typeKey(.tab, modifierFlags: [])
        }
        try edit(app, title: "News")
        #expect(map.value as? String == "News")
        app.typeKey(.return, modifierFlags: .option)
        try edit(app, title: "Music")
        app.typeKey(.return, modifierFlags: [.shift, .option])
        try edit(app, title: "Art")
        #expect(map.value as? String == "Art")
        app.typeKey(.return, modifierFlags: [.shift, .command])
        try edit(app, title: "Opening")
        capture(app, "Keyboard branches")
        addChild(app)
        try #require(title.waitForExistence(timeout: 4))
        title.typeKey(NSApplication.shared.isFullKeyboardAccessEnabled ? .escape : .tab, modifierFlags: [])
        #expect(title.waitForNonExistence(timeout: 4))
        #expect(map.value as? String == "Opening")
        app.typeKey(.leftArrow, modifierFlags: [])
        try #require(map.value as? String == "Art")
        app.menuBars.menuBarItems["Map"].click()
        app.menuItems["Structure"].firstMatch.hover()
        let copy = app.menuItems["Duplicate as Central Idea"].firstMatch
        try #require(copy.waitForExistence(timeout: 3) && copy.isEnabled)
        copy.click()
        try #require(map.value as? String == "Art")
        app.menuBars.menuBarItems["Arrange"].click()
        let condense = app.menuItems["Condense Map"].firstMatch
        try #require(condense.waitForExistence(timeout: 3))
        condense.click()
        capture(app, "Condensed topics")
        app.typeKey(.rightArrow, modifierFlags: [])
        #expect(map.value as? String == "Opening")
    }

    @Test func libraryMenus() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 6))
        create.click()
        let map = canvas(app)
        try #require(map.waitForExistence(timeout: 6))
        let original = try #require(map.value as? String)
        let search = app.textFields["art-search"].firstMatch
        func visit(_ control: XCUIElement) throws {
            try #require(control.waitForExistence(timeout: 4))
            control.click()
            // Menu-bar commands stay in the tree even when a different menu
            // is tracking. Operate the exposed item in the actual pop-up.
            let matches = app.menuItems.matching(identifier: "Illustrations…")
            try #require(matches.firstMatch.waitForExistence(timeout: 4))
            let visible = matches.allElementsBoundByIndex.filter { !$0.frame.isEmpty }
            try #require(visible.count == 1)
            let command = try #require(visible.first)
            try #require(command.isEnabled && command.isHittable)
            let frame = command.frame
            let window = app.windows.firstMatch
            let origin = window.frame.origin
            window.coordinate(withNormalizedOffset: .zero).withOffset(
                CGVector(dx: frame.midX - origin.x, dy: frame.midY - origin.y)
            ).click()
            try #require(search.waitForExistence(timeout: 5))
            let close = app.sheets.buttons["Close"].firstMatch
            try #require(close.waitForExistence(timeout: 4))
            close.click()
            try #require(search.waitForNonExistence(timeout: 5))
        }
        try visit(app.menuButtons["content-tools"].firstMatch)
        try visit(app.menuBars.menuBarItems["Content"].firstMatch)
        try visit(app.menuButtons["content-tools"].firstMatch)
        for (offset, pane) in ["brainstorm", "web", "groups", "organization"].enumerated() {
            app.typeKey(String(offset + 2), modifierFlags: [.command, .control])
            try visit(app.menuButtons["diagram-options-" + pane].firstMatch)
        }
        app.typeKey("1", modifierFlags: [.control, .command])
        try #require(map.waitForExistence(timeout: 4))
        #expect(map.value as? String == original)
        #expect(!app.textFields["edit-title"].firstMatch.exists)
    }

    @Test func illustrations() async throws {
        try await Task.sleep(for: .milliseconds(500))
        let app = launched()
        defer { app.terminate() }
        try await browseIllustrations(in: app)
    }

    private func checkCopy(in app: XCUIApplication) throws {
        let button = app.buttons["Copy Credits"].firstMatch
        try #require(button.isHittable && button.isEnabled)
        button.click()
        try #require(app.staticTexts["Copied"].firstMatch.waitForExistence(timeout: 3))
    }

    private func browseIllustrations(in app: XCUIApplication) async throws {
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.present(5))
        create.click()
        let map = canvas(app)
        try #require(map.present(5))
        try #require(map.value as? String == "Central Idea")
        let search = app.textFields["art-search"].firstMatch
        let apply = app.buttons["art-insert"].firstMatch
        func gallery() throws {
            app.typeKey("j", modifierFlags: [.shift, .command])
            try #require(search.present(5))
            try #require(app.buttons["art-spm"].firstMatch.present(5))
        }
        try gallery()
        search.click()
        search.typeText("zzznothing")
        let clear = app.buttons["art-clear"].firstMatch
        try #require(clear.present(3))
        #expect(!apply.isEnabled)
        clear.click()
        let first = app.buttons["art-spm"].firstMatch
        try #require(first.present(3))
        first.click()
        app.typeKey(.rightArrow, modifierFlags: [])
        #expect(app.buttons["art-catchup"].firstMatch.isSelected)
        capture(app, "Illustration shelf")
        search.click()
        search.typeText("Finding a planet")
        let cosmos = app.buttons["art-transit"].firstMatch
        try #require(cosmos.present(3))
        cosmos.click()
        let license = app.links["art-license"].firstMatch
        try #require(license.present(4))
        license.click()
        let done = app.buttons["Done"].firstMatch
        try #require(done.present(4))
        done.click()
        try #require(done.absent(4))
        capture(app, "Illustration search")
        apply.click()
        try #require(search.absent(5))
        #expect((map.value as? String)?.contains("brightness") == true)
        capture(app, "Attached illustration")
        await Task.yield()
        try gallery()
        let credits = app.sheets.buttons["art-credits"].firstMatch
        try #require(credits.present(3))
        try #require(credits.isHittable || credits.wait(for: \.isHittable, toEqual: true, timeout: 3))
        credits.click()
        try #require(app.buttons["Copy Credits"].firstMatch.present(3))
        try checkCopy(in: app)
        capture(app, "Illustration credits")
        app.typeKey(.escape, modifierFlags: [])
        try #require(app.buttons["Copy Credits"].firstMatch.absent(3))
        app.typeKey(.escape, modifierFlags: [])
        try #require(search.absent(4))
        await Task.yield()
        app.menuBars.menuBarItems["File"].click()
        app.menuItems["Export a Copy…"].firstMatch.click()
        let share = app.buttons["export-credits"].firstMatch
        try #require(share.present(4))
        share.click()
        let copy = app.buttons["Copy Credits"].firstMatch
        try #require(copy.present(3))
        try checkCopy(in: app)
        capture(app, "Export credits")
        app.typeKey(.escape, modifierFlags: [])
        try #require(copy.absent(3))
        try #require(share.exists)
        app.typeKey(.escape, modifierFlags: [])
        try #require(share.absent(3))
        app.typeKey("z", modifierFlags: .command)
        #expect(map.value as? String == "Central Idea")
    }

    @Test func captureAndConnect() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        try #require(canvas(app).waitForExistence(timeout: 4))
        app.typeKey("3", modifierFlags: [.control, .command])
        let web = app.windows.firstMatch.descendants(matching: .any)["web-canvas"].firstMatch
        try #require(web.waitForExistence(timeout: 4))
        app.typeKey(.space, modifierFlags: [])
        try edit(app, title: "Wetlands")
        let field = app.textFields["edit-title"].firstMatch
        for title in ["River", "Count all nesting birds", "Discard"] {
            app.typeText(title)
            try #require(field.waitForExistence(timeout: 3))
            try #require(field.value as? String == title)
            if title == "River" { capture(app, "Bubble entry") }
            app.typeKey(title == "Discard" ? .escape : .return, modifierFlags: [])
            try #require(field.waitForNonExistence(timeout: 3))
            #expect(web.value as? String == "Wetlands")
        }
        app.typeKey(.rightArrow, modifierFlags: [])
        try #require(web.value as? String == "River")
        app.typeKey("2", modifierFlags: [.control, .command])
        let board = app.windows.firstMatch.descendants(matching: .any)["brainstorm-canvas"].firstMatch
        try #require(board.waitForExistence(timeout: 4))
        app.menuBars.menuBarItems["Workspace"].firstMatch.click()
        app.menuItems["Brainstorm Options"].firstMatch.hover()
        let draw = app.menuItems["Draw Connections"].firstMatch
        try #require(draw.waitForExistence(timeout: 3))
        draw.click()
        let stop = app.buttons["stop-connections"].firstMatch
        try #require(stop.waitForExistence(timeout: 3))
        app.typeKey(.return, modifierFlags: [])
        app.typeKey(.rightArrow, modifierFlags: [])
        if board.value as? String == "River" { app.typeKey(.upArrow, modifierFlags: []) }
        try #require(board.value as? String != "River")
        app.typeKey(.return, modifierFlags: [])
        try #require(stop.exists && !field.exists)
        capture(app, "Connected cards")
        app.typeKey(.escape, modifierFlags: [])
        try #require(stop.waitForNonExistence(timeout: 3))
        app.menuBars.menuBarItems["Edit"].firstMatch.click()
        let undo = app.menuBars.menuBarItems["Edit"].menuItems.element(boundBy: 0)
        try #require(undo.waitForExistence(timeout: 3))
        try #require(undo.isEnabled && undo.title.hasPrefix("Undo"))
        undo.click()
        #expect(board.value as? String == "Count all nesting birds")
        capture(app, "Undo relationship")
    }

    @Test func chooseSlideIdeas() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        let map = canvas(app)
        try #require(map.waitForExistence(timeout: 4))
        app.typeKey(.space, modifierFlags: [])
        try edit(app, title: "Watershed")
        addChild(app)
        try edit(app, title: "Reeds")
        app.typeKey(.return, modifierFlags: [])
        try edit(app, title: "Marsh")
        app.typeKey("9", modifierFlags: [.control, .command])
        let slide = app.windows.firstMatch.descendants(matching: .any)["slide-preview"].firstMatch
        try #require(slide.waitForExistence(timeout: 4))
        let sheet = app.sheets.firstMatch
        let insert = app.buttons["add-chosen-slides"].firstMatch
        func open() throws {
            app.menuBars.menuBarItems["Workspace"].firstMatch.click()
            app.menuItems["Presentation Options"].firstMatch.hover()
            app.menuItems["Add Slides"].firstMatch.hover()
            let choose = app.menuItems["Choose on Map…"].firstMatch
            try #require(choose.waitForExistence(timeout: 4))
            choose.click()
            try #require(insert.waitForExistence(timeout: 4))
        }
        try open()
        app.typeKey(.escape, modifierFlags: [])
        try #require(insert.waitForNonExistence(timeout: 3))
        #expect(slide.value as? String == "1 of 4, Overview")
        try open()
        let surface = sheet.descendants(matching: .any)["slide-source"].firstMatch
        try #require(surface.waitForExistence(timeout: 3))
        surface.click()
        app.typeKey("a", modifierFlags: .command)
        let count = sheet.staticTexts["3 ideas selected"].firstMatch
        try #require(count.waitForExistence(timeout: 3))
        Attachment.record(sheet.screenshot().pngRepresentation, named: "Choose on Map.png")
        insert.click()
        try #require(insert.waitForNonExistence(timeout: 3))
        #expect(slide.value as? String == "4 of 7, Marsh")
        capture(app, "Inserted slides")
        app.typeKey("z", modifierFlags: .command)
        try #require((slide.value as? String)?.contains("of 4,") == true)
    }

    @Test func accessibility() throws {
        let app = launched()
        defer { app.terminate() }
        let audit = ScreenAudit(app)
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 6))
        try audit.check("Welcome")
        create.click()
        let map = canvas(app)
        try #require(map.waitForExistence(timeout: 5))
        try #require(map.label == "Mind map" && map.isEnabled)
        capture(app, "First steps")
        try audit.check("Empty map")
        app.typeKey("b", modifierFlags: [.command, .shift])
        try edit(app, title: "Rivers")
        try #require(map.value as? String == "Rivers")
        capture(app, "Keyboard focus")
        try audit.check("Map")
        app.typeKey("o", modifierFlags: [.command, .option])
        app.typeKey("i", modifierFlags: [.command, .option])
        let title = app.descendants(matching: .any)["inspector-title"].firstMatch
        try #require(title.waitForExistence(timeout: 3))
        let filter = app.textFields["outline-filter"].firstMatch
        try #require(filter.waitForExistence(timeout: 3))
        #expect(filter.label == "Filter outline" || filter.title == "Filter outline")
        try audit.check("Outline and inspector")
        app.typeKey(.tab, modifierFlags: [.control])
        capture(app, "Next key view")
        app.typeKey(.tab, modifierFlags: [.control, .shift])
        #expect(!app.textFields["edit-title"].firstMatch.exists)
        #expect(map.value as? String == "Rivers")
        app.typeKey("i", modifierFlags: [.command, .option])
        app.typeKey("o", modifierFlags: [.command, .option])
        let screens = [
            "brainstorm-canvas", "web-canvas", "groups-canvas", "organization-canvas", "radial-canvas",
            "time-canvas", "project-canvas", "slide-preview", "space-canvas",
        ]
        for (index, name) in screens.enumerated() {
            app.typeKey(String((index + 2) % 10), modifierFlags: [.command, .control])
            let surface = app.windows.firstMatch.descendants(matching: .any)[name].firstMatch
            try #require(surface.waitForExistence(timeout: 6))
            #expect(!surface.label.isEmpty)
            #expect(surface.isEnabled)
            capture(app, name)
            try audit.check(name)
        }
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
        addChild(app)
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

    @Test func structureCommands() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        let view = canvas(app)
        try #require(view.waitForExistence(timeout: 5))
        addChild(app)
        try edit(app, title: "Field study")
        app.typeKey(.return, modifierFlags: [.command, .option])
        try edit(app, title: "Method")
        #expect(view.value as? String == "Method")
        app.menuBars.menuBarItems["Map"].click()
        let focus = app.menuItems["Focus on Branch"].firstMatch
        try #require(focus.waitForExistence(timeout: 3))
        focus.click()
        let exit = app.buttons["leave-focus"].firstMatch
        try #require(exit.waitForExistence(timeout: 3))
        capture(app, "Focus")
        exit.click()
        #expect(exit.waitForNonExistence(timeout: 3))
        app.typeKey("d", modifierFlags: .command)
        #expect(view.value as? String == "Method")
        app.typeKey("z", modifierFlags: .command)
        app.typeKey("o", modifierFlags: [.command, .option])
        #expect(app.staticTexts["Method"].firstMatch.waitForExistence(timeout: 3))
        #expect(app.staticTexts["Field study"].firstMatch.exists)
        capture(app, "Hierarchy")
    }

    @Test func drawingTools() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        let view = canvas(app)
        try #require(view.waitForExistence(timeout: 5))
        let center = view.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let tip = view.coordinate(withNormalizedOffset: CGVector(dx: 0.80, dy: 0.28))
        app.typeKey("b", modifierFlags: [.control, .shift])
        center.click(forDuration: 0.3, thenDragTo: tip)
        try edit(app, title: "Literature")
        #expect(view.value as? String == "Literature")
        app.typeKey(.escape, modifierFlags: [])
        app.typeKey("u", modifierFlags: [.command, .shift])
        let caption = app.descendants(matching: .any)["annotation-title"].firstMatch
        try #require(caption.waitForExistence(timeout: 3))
        caption.click()
        caption.typeText("Evidence")
        caption.typeKey(.return, modifierFlags: [])
        capture(app, "Boundary")
        app.buttons["remove-annotation"].firstMatch.click()
        #expect(caption.waitForNonExistence(timeout: 3))
        app.typeKey("z", modifierFlags: .command)
        capture(app, "Restored Boundary")
    }

    @Test func arrangeAndDiagram() throws {
        let app = launched()
        defer { app.terminate() }
        let sample = app.buttons["welcome-sample"].firstMatch
        try #require(sample.waitForExistence(timeout: 5))
        sample.click()
        let view = canvas(app)
        try #require(view.waitForExistence(timeout: 5))
        app.menuBars.menuBarItems["Arrange"].click()
        app.menuItems["Arrange Map"].firstMatch.click()
        app.typeKey("g", modifierFlags: [.option, .command])
        app.typeKey("m", modifierFlags: [.option, .shift, .command])
        try #require(app.descendants(matching: .any)["map-overview"].firstMatch.waitForExistence(timeout: 3))
        capture(app, "Grid and overview")
        app.menuBars.menuBarItems["Draw"].click()
        app.menuItems["Flowchart"].firstMatch.click()
        app.menuItems["Decision"].firstMatch.click()
        #expect(view.value as? String == "Decision")
        app.buttons["show-inspector"].firstMatch.click()
        try #require(app.descendants(matching: .any)["inspector-title"].firstMatch.waitForExistence(timeout: 3))
        capture(app, "Decision")
        app.typeKey("z", modifierFlags: .command)
        #expect(view.value as? String != "Decision")
    }

    @Test func branchTransfer() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        let view = canvas(app)
        try #require(view.waitForExistence(timeout: 5))
        addChild(app)
        try edit(app, title: "Input")
        app.typeKey(.return, modifierFlags: [])
        try edit(app, title: "Archive")
        app.typeKey("o", modifierFlags: [.command, .option])
        let input = app.staticTexts["Input"].firstMatch
        let archive = app.staticTexts["Archive"].firstMatch
        try #require(input.waitForExistence(timeout: 3))
        try #require(archive.waitForExistence(timeout: 3))
        let target = archive.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5))
        let source = input.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5))
        source.click(forDuration: 0.6, thenDragTo: target, withVelocity: .slow, thenHoldForDuration: 0.45)
        capture(app, "Drop")
        #expect(input.frame.minX > archive.frame.minX + 5)
        app.typeKey("z", modifierFlags: .command)
        #expect(archive.waitForExistence(timeout: 3))
        #expect(abs(input.frame.minX - archive.frame.minX) < 3)
        capture(app, "Undo Drop")
        app.typeKey("z", modifierFlags: [.command, .shift])
        try #require(input.waitForExistence(timeout: 3))
        archive.click()
        app.typeKey(.leftArrow, modifierFlags: [])
        try #require(input.waitForNonExistence(timeout: 3))
        app.typeKey(.rightArrow, modifierFlags: [])
        try #require(input.waitForExistence(timeout: 3))
        capture(app, "Expanded")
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
