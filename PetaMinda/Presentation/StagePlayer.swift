import AVFAudio
import Foundation
import MindaCore
import MindaRender
import Observation

protocol StageSpeaker: AnyObject {
    func play(_ bytes: Data, offset: Double) throws
    func stop()
}

private final class LocalSpeaker: StageSpeaker {
    var source: AVAudioPlayer?
    func play(_ bytes: Data, offset: Double) throws {
        stop()
        let next = try AVAudioPlayer(data: bytes)
        guard offset < next.duration else { throw PresentationError.unavailable }
        next.currentTime = max(0, offset)
        guard next.play() else { throw PresentationError.unavailable }
        source = next
    }
    func stop() { source?.stop(); source = nil }
}

@Observable final class StagePlayer {
    let scene: SlideScene
    let mode: PlaybackMode
    private(set) var frame = PresentationFrame(index: 0)
    private(set) var running = false
    private(set) var waiting = false
    private(set) var muted = false
    private(set) var problem: String?
    private(set) var elapsed: Double = 0
    var blank = false
    var showOutline = false
    var showLinks: Bool
    @ObservationIgnored private var clock: PlaybackClock
    @ObservationIgnored private let speaker: any StageSpeaker
    @ObservationIgnored private var sounding: TimedAudio?
    @ObservationIgnored private var started: Double?
    @ObservationIgnored private var previousDuration: Double = 0
    init(scene: SlideScene, mode: PlaybackMode, speaker: (any StageSpeaker)? = nil) {
        self.scene = scene
        self.mode = mode
        self.showLinks = scene.deck.settings.showLinks
        clock = PlaybackClock(timeline: scene.timeline, mode: mode)
        self.speaker = speaker ?? LocalSpeaker()
    }
    var count: Int { scene.deck.slides.count }
    var next: Int? { if frame.index + 1 < count { return frame.index + 1 }; return mode == .kiosk ? 0 : nil }
    var notes: String { scene.notes(at: frame.index) }
    var title: String { scene.title(at: frame.index) }
    var clip: TimedAudio? { scene.timeline.clip(at: frame.time) }
    var visibility: String { "\(frame.index+1) of \(count), " + title }
    var suggestedInterval: TimeInterval {
        guard running else { return 0.3 }
        if frame.previous != nil { return 1.0 / 60 }
        let timing = scene.timeline.slides[frame.index]
        let nextBoundary = min(timing.end, clip?.end ?? Double.infinity)
        return waiting ? 0.2 : min(0.125, max(1.0 / 60, nextBoundary - frame.time))
    }

    private func silence() {
        speaker.stop()
        sounding = nil
    }
    func start(at now: Double, index: Int = 0) {
        silence()
        previousDuration = 0
        started = now
        problem = nil
        clock.start(at: now, index: index)
        refresh(at: now)
    }
    func stop() {
        silence()
        clock.stop()
        started = nil
        previousDuration = 0
        elapsed = 0
        running = false
        waiting = false
        frame = PresentationFrame(index: 0)
    }
    func refresh(at now: Double, reducedMotion: Bool = false) {
        let next = clock.position(at: now, reducedMotion: reducedMotion)
        if next.time < frame.time { silence() }
        if next != frame { frame = next }
        if let started { elapsed = previousDuration + max(0, now - started) }
        if next.ended, clock.playing {
            clock.pause(at: now)
            previousDuration = elapsed
            started = nil
        }
        if running != clock.playing { running = clock.playing }
        let held = clock.playing && clock.waiting(at: now)
        if waiting != held { waiting = held }
        let desired = running && !muted && !held ? clip : nil
        guard sounding != desired else { return }
        silence()
        guard let desired else { return }
        sounding = desired
        do {
            guard let bytes = scene.file.resources[desired.key] else { throw PresentationError.unavailable }
            try speaker.play(bytes, offset: max(0, next.time - desired.start))
        } catch { problem = "Can’t play “\(desired.name)”. Check the recording and audio output." }
    }
    func pauseForCue(at now: Double) {
        if running { toggle(at: now) }
    }

    func toggle(at now: Double) {
        if clock.playing {
            clock.pause(at: now)
            if let started { previousDuration += max(0, now - started) }
            started = nil
            elapsed = previousDuration
        } else {
            if frame.ended { previousDuration = 0 }
            started = now
            clock.resume(at: now)
        }
        refresh(at: now)
    }
    func setMuted(_ mute: Bool, at now: Double) {
        muted = mute
        refresh(at: now)
    }
    func jump(_ target: Int, at now: Double) {
        guard (0..<count).contains(target) else { return }
        silence()
        clock.jump(target, at: now)
        refresh(at: now)
    }
    func step(_ increment: Int, at now: Double, reducedMotion: Bool = false) {
        guard mode == .kiosk || (increment == 1 && frame.index + 1 < count) || (increment == -1 && frame.index > 0)
        else { return }
        silence()
        clock.step(increment, at: now)
        refresh(at: now, reducedMotion: reducedMotion)
    }
}
