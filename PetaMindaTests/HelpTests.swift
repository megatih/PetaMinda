import Foundation
import Testing
@testable import PetaMinda

struct HelpTests {
    @Test func coverageAndSearch() throws {
        let book = HelpBook.standard
        #expect(Set(book.topics.map(\.id)).count == book.topics.count)
        for mode in Workspace.allCases {
            let page = try #require(book[mode.rawValue])
            #expect(page.section == .workspaces && page.title == mode.name)
            #expect(page.parts.count >= 2)
            #expect(book.matches(mode.name).first?.id == page.id)
        }
        #expect(book.matches("  \n").count == book.topics.count)
        #expect(book.matches("PINNED   idéas").contains { $0.id == "arrange" })
        #expect(book.matches("movie audio").contains { $0.id == "presentation" })
        #expect(book.matches("imtx").contains { $0.id == "exchange" })
        #expect(book.matches("version password").contains { $0.id == "history" })
        #expect(book.matches("examples worksheets").contains { $0.id == "examples" })
        #expect(book.matches("reconnect").contains { $0.id == "links" })
        #expect(book.matches("zzzmissing123456").isEmpty)
        #expect(book.matches("full keyboard access").contains { $0.id == "map" })
        #expect(book.matches("VoiceOver").contains { $0.id == "map" })
        let pairs = book.topics.flatMap(\.keys)
        #expect(pairs.count >= 70)
        #expect(pairs.first { $0.shortcut == "Tab" }?.action.contains("keyboard access") == true)
        #expect(pairs.contains { $0.shortcut == "⇧⌘B" })
        #expect(Set(pairs.map(\.shortcut)).count == pairs.count)
        for page in book.topics {
            #expect(!page.summary.isEmpty && !page.parts.isEmpty && !page.related.isEmpty)
            for link in page.related { #expect(book[link] != nil && link != page.id) }
        }
    }
    @Test func browsing() {
        var state = HelpLocation()
        state.visit("exchange")
        state.visit("print")
        state.visit("print")
        #expect(state.id == "print" && state.hasBack && !state.hasForward)
        state.back()
        #expect(state.id == "exchange" && state.hasForward)
        state.forward()
        #expect(state.id == "print" && !state.hasForward)
        state.back()
        state.visit("map")
        #expect(!state.hasForward)
        state.back()
        state.back()
        state.back()
        #expect(!state.hasBack && state.id == "start")
    }
    #if !SWIFT_PACKAGE
        @Test func bundledNotices() throws {
            for license in LocalLicense.allCases {
                let text = try license.text()
                #expect(text.count > 900)
                #expect(text.localizedCaseInsensitiveContains(license.reference))
            }
        }
    #endif
}
