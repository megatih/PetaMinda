import Foundation
import Testing
@testable import MindaCore

struct RenameTests {
    private func mixed() -> Idea {
        var i = Idea(id: "r", title: "Cafe\u{301} 🙂 blue")
        var italic = i.style
        italic.italic = true
        var red = i.style
        red.text = "#AB1742"
        i.labelRuns = [
            LabelRun("Cafe\u{301} ", style: i.style), LabelRun("🙂 ", style: italic), LabelRun("blue", style: red),
        ]
        i.richTitle = "Original"
        return i
    }

    @Test func preserveDuringTyping() throws {
        var item = mixed()
        item.renamePreservingStyle(item.title)
        #expect(item == mixed())
        item.renamePreservingStyle("Cafe\u{301} 👩🏽‍🚀 blue")
        #expect(item.styledTitle?.map(\.text) == ["Cafe\u{301} ", "👩🏽‍🚀 ", "blue"])
        #expect(item.styledTitle?[1].italic == true)
        #expect(item.richTitle == nil)
        item.renamePreservingStyle("Cafe\u{301} 👩🏽‍🚀 blue sky")
        #expect(item.styledTitle?.last?.text == "blue sky")
        item.renamePreservingStyle("Green Cafe\u{301} 👩🏽‍🚀 blue sky")
        #expect(item.styledTitle?.first?.text == "Green Cafe\u{301} ")
        #expect(item.styledTitle?.last?.color == "#AB1742")
        item.renamePreservingStyle("Green Cafe\u{301} blue sky")
        #expect(item.styledTitle?.map(\.text) == ["Green Cafe\u{301} ", "blue sky"])
        item.renamePreservingStyle("")
        #expect(item.styledTitle == nil && item.title.isEmpty)
        item.renamePreservingStyle("Now plain")
        #expect(item.labelRuns == nil && item.title == "Now plain")
    }

    @Test func applyAndCombine() throws {
        var item = mixed()
        var a = LabelRun("A ", style: item.style)
        a.bold = false
        a.family = "Palatino"
        var b = a
        b.text = "house"
        item.setTitleRuns([a, b])
        #expect(item.title == "A house")
        #expect(item.style.fontFamily == "Palatino" && !item.style.bold && item.styledTitle == nil)
        b.italic = true
        item.setTitleRuns([a, b])
        #expect(item.labelRuns == [a, b])
        item.renamePreservingStyle("A boat")
        #expect(item.styledTitle?.last?.italic == true)
        item.renamePreservingStyle("A small boat")
        #expect(item.styledTitle?.last?.text == "boat")
        #expect(item.styledTitle?.first?.text == "A small ")
    }
}
