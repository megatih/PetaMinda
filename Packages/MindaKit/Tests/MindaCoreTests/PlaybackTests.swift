import Foundation
import MindaCore
import Testing

struct PlaybackTests {
    func show() throws -> (MapFile, SlideDeck) {
        var file = MapFile(map: PresentationTests().plan())
        _ = try file.attach(Data([1, 2, 3]), name: "Listen.wav", to: "a", audio: true, seconds: 3.5)
        _ = try file.attach(Data([4]), name: "Listen again.wav", to: "a", audio: true, seconds: 1.25)
        var deck = SlideDeck(name: "Timing", slides: [MapSlide(nil), MapSlide("a"), MapSlide("b")])
        deck.settings.speed = .medium
        deck.settings.sound = .narration
        deck.settings.pause = 2
        deck.slides[2].style.pause = 1
        return (file, deck)
    }

    @Test func exactCuesAndPlayback() throws {
        let (file, deck) = try show()
        let plan = try PlaybackTimeline(deck: deck, map: file.map)
        #expect(plan.slides[1].start == 2 && plan.slides[1].transition == 0.8)
        #expect(plan.slides[1].hold == 4.75)
        #expect(plan.clips.count == 2 && plan.clips[0].start == 2.8 && plan.clips[1].start == 6.3)
        #expect(abs(plan.duration - 9.35) < 0.001)
        #expect(plan.frame(at: 1.99).index == 0)
        let beginning = plan.frame(at: 2)
        #expect(beginning.index == 1 && beginning.previous == 0 && beginning.progress == 0)
        #expect(abs(plan.frame(at: 2.4).progress - 0.5) < 0.001)
        #expect(plan.frame(at: 4).progress == 1 && plan.frame(at: 4).previous == nil)
        #expect(plan.frame(at: 30).index == 2 && plan.frame(at: 30).ended)
        #expect(plan.frame(at: plan.duration, loop: true).index == 0)
        #expect(plan.frame(at: .nan).index == 0)
        #expect(plan.clip(at: 2.6) == nil && plan.clip(at: 2.8)?.duration == 3.5)
        #expect(plan.clip(at: 6.31)?.duration == 1.25 && plan.clip(at: plan.duration) == nil)
        #expect(plan.frame(at: 2.4, reducedMotion: true).progress == 1)
        #expect(throws: PresentationError.empty) {
            try PlaybackTimeline(deck: SlideDeck(name: "Empty"), map: file.map)
        }
    }

    @Test func manualKioskPauseAndJump() throws {
        let (file, deck) = try show()
        let timeline = try PlaybackTimeline(deck: deck, map: file.map)
        var player = PlaybackClock(timeline: timeline, mode: .manual)
        player.start(at: 40)
        #expect(player.position(at: 43).index == 0)
        player.step(1, at: 44)
        #expect(player.position(at: 44.2).previous == 0)
        #expect(player.position(at: 70).index == 1 && !player.position(at: 70).ended)
        player.jump(2, at: 71)
        #expect(player.position(at: 71).index == 2 && player.position(at: 71).previous == nil)
        player.step(-1, at: 72)
        #expect(player.position(at: 72).index == 1)
        player.jump(99, at: 73)
        #expect(player.position(at: 73).index == 1)
        player = PlaybackClock(timeline: timeline, mode: .automatic)
        player.start(at: 0)
        player.pause(at: 2.4)
        let stop = player.position(at: 9)
        #expect(stop == player.position(at: 3) && !player.playing)
        player.resume(at: 10)
        #expect(player.position(at: 15.2).index == 2)
        #expect(player.position(at: 25).ended)
        player.start(at: 27)
        #expect(player.position(at: 27).index == 0)
        player = PlaybackClock(timeline: timeline, mode: .kiosk)
        player.start(at: 0)
        #expect(player.position(at: timeline.duration + 0.2).index == 0)
        player.pause(at: timeline.duration + 2.1)
        #expect(player.position(at: 30).index == 1)
        player.stop()
        #expect(!player.playing && player.position(at: 50).index == 0)
    }

    @Test func soundAndLongShows() throws {
        let (file, base) = try show()
        var deck = base
        let silent = try PlaybackTimeline(deck: deck, map: file.map, sound: false)
        #expect(silent.clips.isEmpty && silent.slides[1].hold == 2)
        deck.settings.sound = .soundtrack
        deck.settings.soundtrack = Soundtrack(key: "media/track", name: "Piano.m4a", seconds: 4)
        let music = try PlaybackTimeline(deck: deck, map: file.map)
        #expect(music.clips.count == 1 && music.clips[0].start == 0)
        deck.settings.sound = .silent
        deck.settings.transition = .cut
        deck.slides = (0..<10_000).map { _ in MapSlide("a") }
        let long = try PlaybackTimeline(deck: deck, map: file.map)
        #expect(long.clips.isEmpty && long.duration == 20_000)
        #expect(long.frame(at: 16_530.5).index == 8265)
        #expect(long.frame(at: 0).progress == 1)
        deck.slides[3].style.pause = 0
        #expect(throws: PresentationError.invalidTiming) { try PlaybackTimeline(deck: deck, map: file.map) }
    }
}
