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
            app.typeKey(.tab, modifierFlags: [])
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
        let indicator = app.staticTexts["Linked map on this Mac"].firstMatch
        try #require(indicator.waitForExistence(timeout: 5))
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
        app.typeKey(.tab, modifierFlags: [])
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

    @Test func structureCommands() throws {
        let app = launched()
        defer { app.terminate() }
        let create = app.buttons["welcome-new"].firstMatch
        try #require(create.waitForExistence(timeout: 5))
        create.click()
        let view = canvas(app)
        try #require(view.waitForExistence(timeout: 5))
        app.typeKey(.tab, modifierFlags: [])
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
        app.typeKey(.tab, modifierFlags: [])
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
