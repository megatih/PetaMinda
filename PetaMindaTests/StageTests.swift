import AppKit
import MindaCore
import MindaRender
import Testing
@testable import PetaMinda

@MainActor
private final class TestSpeaker: StageSpeaker {
    var playing: Data?
    var heard: [Double] = []
    var failure = false
    func play(_ bytes: Data, offset: Double) throws {
        if failure { throw LocalIssue.invalidMedia }
        playing = bytes
        heard.append(offset)
    }
    func stop() { playing = nil }
}

@MainActor struct StageTests {
    @Test func displayPlacement() {
        var plan = DisplayRoute(main: 4, available: [4, 6], presenting: true)
        #expect(plan.audience == 6 && plan.speaker == 4)
        plan.swap()
        #expect(plan.audience == 4 && plan.speaker == 6)
        plan.update(main: 6, available: [6])
        #expect(plan.audience == 6 && plan.speaker == nil && !plan.presenting)
        plan.togglePresenter()
        #expect(plan.speaker == nil && plan.presenting)
        plan.update(main: 6, available: [6, 8, 9])
        #expect(plan.audience == 8 && plan.speaker == 6)
        plan.project(on: 9)
        #expect(plan.audience == 9 && plan.speaker == 6)
        plan.project(on: 1)
        #expect(plan.audience == 9)
        plan.togglePresenter()
        #expect(plan.audience == 9 && plan.speaker == nil)
        plan.update(main: 6, available: [])
        #expect(plan.audience == nil && plan.speaker == nil)
    }
    func clipShow() throws -> SlideScene {
        var file = MapFile(map: MindMap(title: "Dawn", id: "r"))
        let id = try file.map.add(to: "r", title: "Birdsong")
        _ = try file.attach(Data([7, 2]), name: "Robin.wav", to: id, audio: true, seconds: 3)
        var deck = SlideDeck(name: "Morning", slides: [MapSlide(nil), MapSlide(id), MapSlide("r")])
        deck.settings.sound = .narration
        deck.settings.pause = 1
        deck.slides[1].style.notes = "Show the nest"
        return try SlideScene(file, deck: deck)
    }
    @Test func manualAndKeys() throws {
        let scene = try clipShow()
        let speaker = TestSpeaker()
        let player = StagePlayer(scene: scene, mode: .manual, speaker: speaker)
        player.start(at: 12)
        #expect(player.frame.index == 0 && player.running && player.next == 1)
        player.refresh(at: 50)
        #expect(player.waiting && player.frame.index == 0 && player.next == 1 && speaker.playing == nil)
        player.step(1, at: 50)
        player.refresh(at: 50.4)
        #expect(player.frame.previous == 0 && speaker.playing == nil)
        player.refresh(at: 50.9)
        #expect(player.notes == "Show the nest" && speaker.playing == Data([7, 2]))
        player.refresh(at: 51.5)
        #expect(speaker.heard.count == 1)
        player.toggle(at: 51.7)
        #expect(!player.running && speaker.playing == nil)
        player.toggle(at: 55)
        #expect(player.running && speaker.heard.count == 2 && abs((speaker.heard.last ?? 0) - 0.9) < 0.01)
        player.step(1, at: 56)
        #expect(speaker.playing == nil && player.frame.index == 2 && player.next == nil)
        player.jump(1, at: 60)
        #expect(speaker.playing != nil)
        player.setMuted(true, at: 60.3)
        #expect(speaker.playing == nil)
        player.setMuted(false, at: 61.3)
        #expect(speaker.playing != nil)
        player.stop()
        #expect(!player.running && speaker.playing == nil && player.frame.index == 0)
    }
    @Test func pauseForLocalCue() throws {
        let stage = StagePlayer(scene: try clipShow(), mode: .automatic, speaker: TestSpeaker())
        stage.start(at: 5)
        stage.pauseForCue(at: 5.2)
        let time = stage.frame.time
        stage.pauseForCue(at: 6)
        stage.refresh(at: 12)
        #expect(!stage.running && stage.frame.time == time)
        stage.toggle(at: 14)
        #expect(stage.running)
    }

    @Test func automaticAndKiosk() throws {
        let scene = try clipShow()
        let speaker = TestSpeaker()
        speaker.failure = true
        let auto = StagePlayer(scene: scene, mode: .automatic, speaker: speaker)
        auto.start(at: 0, index: 1)
        #expect(auto.problem != nil)
        auto.refresh(at: 19)
        #expect(!auto.running && auto.frame.ended)
        auto.toggle(at: 30)
        #expect(auto.running && auto.frame.index == 0)
        auto.stop()
        speaker.failure = false
        let loop = StagePlayer(scene: scene, mode: .kiosk, speaker: speaker)
        loop.start(at: 20)
        loop.step(-1, at: 20.1)
        #expect(loop.frame.index == 2 && loop.next == 0)
        loop.refresh(at: 21.3)
        #expect(loop.frame.index == 0 && loop.running)
        loop.jump(0, at: 40)
        loop.refresh(at: 41.2, reducedMotion: true)
        #expect(loop.frame.index == 1 && loop.frame.previous == nil)
        loop.stop()
    }
}
