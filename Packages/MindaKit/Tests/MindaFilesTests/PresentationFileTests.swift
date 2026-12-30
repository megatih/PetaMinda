import Foundation
import MindaCore
import MindaFiles
import Testing

struct PresentationFileTests {
    @Test func presentationHintsAndDocument() throws {
        var members = fixture()
        members["mapappmeta.xml"] = Data(
            """
            <MapApplicationMeta><presentation_state>
            <animation_type>BY_BRANCH</animation_type><view_mode>VIEW_MINDMAP</view_mode>
            <speed>SLOW</speed><auto_links>false</auto_links>
            </presentation_state></MapApplicationMeta>
            """.utf8)
        var file = try IMXReader.read(MapArchive.pack(members))
        var deck = try file.map.suggestedDeck()
        #expect(deck.settings.speed == .slow && deck.settings.mode == .flat)
        #expect(deck.settings.order == .branches && !deck.settings.showLinks)
        #expect(file.map.deck() == nil)
        deck.slides[0].style.notes = "幕を開く"
        deck.slides[0].style.camera.offset = CGSize(width: 0.1, height: 0.05)
        let id = try file.map.storeDeck(deck)
        try file.setDeckMedia(.background, data: Data([7, 6]), for: id)
        let duplicate = try file.map.duplicateDeck(id, name: "Other")
        try file.map.setPreferredDeck(duplicate)
        let loaded = try NativePackage.decode(NativePackage.encode(file))
        #expect(loaded == file && loaded.map.deck()?.name == "Other")
        #expect(loaded.map.deck()?.slides.first?.style.notes == "幕を開く")
        var broken = file
        broken.resources[deckKey(loaded)] = nil
        #expect(throws: MapError.missingResource) { try broken.validate() }
        members["mapappmeta.xml"] = Data("<MapApplicationMeta/>".utf8)
        let plain = try IMXReader.read(MapArchive.pack(members))
        #expect(plain.map.presentationDefaults == nil)
    }
    private func deckKey(_ file: MapFile) -> String { file.map.deck()?.settings.background ?? "" }
}
