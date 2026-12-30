import Foundation
import Testing
import XCUIAutomation

/// Classify the system checks in the context of an actual editor window.
/// Keep every finding in the log, including repeated native control reports.
/// Each reported control that purports to be clickable has to be operated.
@MainActor final class ScreenAudit {
    private let app: XCUIApplication
    private var exercised = Set<String>()

    init(_ app: XCUIApplication) { self.app = app }

    func check(_ name: String) throws {
        let frame = app.windows.firstMatch.frame
        var reviewed = 0
        var systemGroups = 0
        var systemTitles = 0
        var remaining = [String]()
        var checks = [Control]()
        try app.performAccessibilityAudit(for: .all) { issue in
            let description = "\(name) \(issue.auditType.rawValue) \(issue.detailedDescription)"
            guard let element = issue.element else {
                remaining.append(description)
                return true
            }
            let item = try element.snapshot()
            let context =
                "\(description) [\(item.elementType.rawValue), \(item.identifier), \(item.title), \(item.label), \(item.frame)]"
            print("Audit: \(context)")
            switch issue.auditType {
            case .sufficientElementDescription where Self.hostingGroup(item, in: frame):
                systemGroups += 1
            case .contrast where Self.systemTitle(item, in: frame):
                systemTitles += 1
            case .action:
                if let control = Control(item, element: element, in: frame) {
                    checks.append(control)
                    reviewed += 1
                } else {
                    remaining.append(context)
                }
            default: remaining.append(context)
            }
            return true
        }
        print(
            "Audited \(name) with \(remaining.count) open, \(reviewed) control checks, \(systemGroups) containers and \(systemTitles) system title bar findings"
        )
        #expect(remaining.isEmpty)
        #expect(systemGroups <= (name == "Outline and inspector" ? 5 : name == "Welcome" ? 1 : 3))
        #expect(systemTitles <= (name == "Welcome" ? 0 : 2))
        for control in checks {
            // A command may occur on two bars, and in several workspaces.
            // Distinguish each menu and presentation, reusing exact matches.
            guard !exercised.contains(control.key) else { continue }
            try control.verify(in: app)
            exercised.insert(control.key)
        }
    }

    private static func hostingGroup(_ item: any XCUIElementSnapshot, in frame: CGRect) -> Bool {
        item.elementType == .group && !item.isEnabled && item.identifier.isEmpty && item.title.isEmpty
            && item.label.isEmpty && !item.children.isEmpty && abs(item.frame.minY - frame.minY) <= 1
            && abs(item.frame.height - frame.height) <= 1 && item.frame.width >= 170
            && item.frame.minX >= frame.minX - 1 && item.frame.maxX <= frame.maxX + 1
    }

    private static func systemTitle(_ item: any XCUIElementSnapshot, in frame: CGRect) -> Bool {
        guard item.elementType == .staticText, abs(item.frame.minY - frame.minY) < 2, item.frame.height <= 60,
            let value = item.value as? String
        else { return false }
        return (item.identifier == "AX_EDITING_STATE" && value == "Edited")
            || (item.identifier.isEmpty && value == "Untitled")
    }

    @MainActor private struct Control {
        let element: XCUIElement
        let key: String
        let disclosure: Bool

        init?(_ item: any XCUIElementSnapshot, element: XCUIElement, in frame: CGRect) {
            guard item.isEnabled, item.frame.width > 0, item.frame.height > 0 else { return nil }
            let toolbar = item.frame.midY < frame.minY + 56
            switch item.elementType {
            case .menuButton:
                let names = [
                    "Mind Map", "Brainstorm", "Bubble Web", "Bubble Groups", "Organisational Chart",
                    "Radial Map", "Time Map", "Project Management", "Presentation", "3D Map",
                    "Drawing Tools", "Zoom level", "Content", "Add", "Connect", "Export", "Options",
                    "Choose Presentation", "Add Slides", "Slide Options", "Planning", "3D Options",
                    "Brainstorm Options", "Bubble Web Options", "Bubble Groups Options",
                    "Organisational Chart Options",
                    "Radial Map Options", "Presentation Options",
                ]
                guard names.contains(item.title) else { return nil }
            case .popUpButton:
                guard item.identifier == "idea-font", item.value as? String == "System" else { return nil }
            case .disclosureTriangle:
                guard ["Label Options", "Position and Size", "Branch Shape"].contains(item.label) else {
                    return nil
                }
            default: return nil
            }
            self.element = element
            disclosure = item.elementType == .disclosureTriangle
            key = "\(toolbar) \(item.identifier) \(item.title) \(item.label)"
        }

        private func menuNames(_ app: XCUIApplication) throws -> Set<String> {
            var visible = Set<String>()
            func inspect(_ item: any XCUIElementSnapshot) {
                if item.elementType == .menuItem, !item.frame.isEmpty, !item.title.isEmpty {
                    visible.insert(item.title)
                }
                item.children.forEach(inspect)
            }
            inspect(try app.snapshot())
            return visible
        }

        func verify(in app: XCUIApplication) throws {
            print("Verify native control \(key)")
            try #require(element.exists && element.isHittable)
            if disclosure {
                let before = try #require(element.value as? NSNumber)
                element.click()
                #expect((element.value as? NSNumber)?.boolValue == !before.boolValue)
                element.click()
                #expect((element.value as? NSNumber)?.boolValue == before.boolValue)
            } else {
                let before = try menuNames(app)
                element.click()
                let expanded = try menuNames(app)
                let added = expanded.subtracting(before)
                print(
                    "Revealed \(added.count) menu items, previously \(before.count) including \(added.sorted().prefix(3))"
                )
                let title = try #require(added.sorted().first)
                let item = app.menuItems[title].firstMatch
                try #require(item.exists)
                app.typeKey(.downArrow, modifierFlags: [])
                app.typeKey(.escape, modifierFlags: [])
                // The menu bar remains in the accessibility hierarchy.
                // Wait for the pop-up's items to finish disappearing.
                try #require(item.waitForNonExistence(timeout: 4))
                let confirmed = try menuNames(app)
                try #require(confirmed.isDisjoint(with: added))
            }
        }
    }
}
