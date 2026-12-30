import Foundation

public enum PlaybackMode: String, Codable, CaseIterable, Sendable { case manual, automatic, kiosk }

public struct SlideInterval: Equatable, Sendable {
    public let start: Double
    public let transition: Double
    public let hold: Double
    public var arrival: Double { start + transition }
    public var end: Double { arrival + hold }
}

public struct TimedAudio: Equatable, Sendable {
    public let key: String
    public let start: Double
    public let duration: Double
    public let name: String
    public var end: Double { start + duration }
}

public struct PresentationFrame: Equatable, Sendable {
    public let index: Int
    public let previous: Int?
    public let progress: Double
    public let time: Double
    public let ended: Bool
    public init(index: Int, previous: Int? = nil, progress: Double = 1, time: Double = 0, ended: Bool = false) {
        self.index = index
        self.previous = previous
        self.progress = min(1, max(0, progress))
        self.time = time
        self.ended = ended
    }
}

/// Seconds relative to a presentation's first frame. All intervals are
/// half-open except the final still, which also represents the exact end.
public struct PlaybackTimeline: Sendable {
    public let slides: [SlideInterval]
    public let clips: [TimedAudio]
    public let duration: Double
    public init(deck: SlideDeck, map: MindMap, sound: Bool = true) throws {
        guard !deck.slides.isEmpty else { throw PresentationError.empty }
        let tree = try map.index()
        try deck.validate(ideas: tree.positions)
        var times = [SlideInterval]()
        var audio = [TimedAudio]()
        let motion = deck.settings.transition == .cut ? 0 : deck.settings.speed.seconds
        var elapsed: Double = 0
        let narration = sound && deck.settings.sound == .narration
        var voices = [IdeaID: [MapLink]]()
        if narration {
            for idea in map.ideas where !tree.hidden.contains(idea.id) && !idea.content.links.isEmpty {
                voices[idea.id] = idea.content.links.filter { $0.kind == .audio }
            }
        }
        for (index, slide) in deck.slides.enumerated() {
            try Task.checkCancellation()
            let transition = index == 0 ? 0 : motion
            var length: Double = 0
            if narration {
                for link in slide.orderedAudio(slide.targets.flatMap { voices[$0] ?? [] }, includeMuted: false) {
                    guard let key = link.resourceKey, let seconds = link.seconds, seconds > 0 else { continue }
                    audio.append(
                        TimedAudio(
                            key: key, start: elapsed + transition + length, duration: seconds, name: link.name))
                    length += seconds
                    guard audio.count <= 500_000 else { throw MapError.limitExceeded }
                }
            }
            let hold = max(slide.style.pause ?? deck.settings.pause, length)
            let interval = SlideInterval(start: elapsed, transition: transition, hold: hold)
            times.append(interval)
            elapsed = interval.end
        }
        if sound, deck.settings.sound == .soundtrack, let track = deck.settings.soundtrack {
            audio = [TimedAudio(key: track.key, start: 0, duration: min(track.seconds, elapsed), name: track.name)]
        }
        duration = elapsed
        slides = times
        clips = audio
    }
    private func latest<T>(_ entries: [T], by key: KeyPath<T, Double>, at time: Double) -> Int {
        var lower = 0, upper = entries.count
        while lower < upper {
            let mid = (upper + lower) / 2
            if entries[mid][keyPath: key] <= time { lower = mid + 1 } else { upper = mid }
        }
        return lower - 1
    }
    public func frame(at time: Double, loop: Bool = false, reducedMotion: Bool = false) -> PresentationFrame {
        let valid = time.isFinite ? max(0, time) : 0
        let t = loop ? valid.truncatingRemainder(dividingBy: duration) : min(duration, valid)
        let i = max(0, latest(slides, by: \.start, at: t))
        let slide = slides[i]
        let animated = !reducedMotion && slide.transition > 0 && t < slide.arrival
        let progress = animated ? (t - slide.start) / slide.transition : 1
        return PresentationFrame(
            index: i, previous: animated ? i - 1 : nil, progress: progress, time: t, ended: t >= duration)
    }
    public func clip(at time: Double) -> TimedAudio? {
        let i = latest(clips, by: \.start, at: time)
        guard i >= 0, time < clips[i].end else { return nil }
        return clips[i]
    }
}

/// Read the monotonic clock only in the driver. Tests, manual stepping and
/// export can sample the same timeline without timers or accumulated drift.
public struct PlaybackClock: Sendable {
    public let timeline: PlaybackTimeline
    public let mode: PlaybackMode
    public private(set) var playing = false
    private var anchor: Double = 0
    private var offset: Double = 0
    private var manualIndex = 0
    public init(timeline: PlaybackTimeline, mode: PlaybackMode) {
        self.timeline = timeline
        self.mode = mode
    }
    public mutating func start(at now: Double, index: Int = 0) {
        let n = timeline.slides.indices.contains(index) ? index : 0
        manualIndex = n
        offset = timeline.slides[n].arrival
        playing = true
        anchor = now
    }
    public mutating func stop() {
        playing = false
        manualIndex = 0
        anchor = 0
        offset = 0
    }
    public func position(at now: Double, reducedMotion: Bool = false) -> PresentationFrame {
        let current = offset + (playing ? max(0, now - anchor) : 0)
        let end = timeline.slides[manualIndex].end
        let time = mode == .manual ? min(end.nextDown, current) : current
        return timeline.frame(at: time, loop: mode == .kiosk, reducedMotion: reducedMotion)
    }
    public func waiting(at now: Double) -> Bool {
        mode == .manual && offset + max(0, now - anchor) >= timeline.slides[manualIndex].end
    }
    public mutating func pause(at now: Double) {
        guard playing else { return }
        offset = position(at: now).time
        anchor = now
        playing = false
    }
    public mutating func resume(at now: Double) {
        guard !playing else { return }
        if offset >= timeline.duration { start(at: now); return }
        anchor = now
        playing = true
    }
    public mutating func jump(_ index: Int, at now: Double, animated: Bool = false) {
        guard timeline.slides.indices.contains(index) else { return }
        let item = timeline.slides[index]
        manualIndex = index
        offset = animated && playing ? item.start : item.arrival
        anchor = now
    }
    public mutating func step(_ delta: Int, at now: Double) {
        let current = position(at: now).index
        let proposed = current.addingReportingOverflow(delta)
        guard !proposed.overflow else { return }
        var next = proposed.partialValue
        if mode == .kiosk {
            let count = timeline.slides.count
            next = ((next % count) + count) % count
        }
        jump(next, at: now, animated: delta == 1)
    }
}
