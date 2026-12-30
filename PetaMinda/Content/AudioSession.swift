import AVFAudio
import AudioToolbox
import Foundation
import MindaCore
import Observation

struct AudioClip: Identifiable {
    let id = UUID()
    let data: Data
    let name: String
    let duration: Double
    init(data: Data, name: String) throws {
        guard !data.isEmpty, data.count <= MapFile.attachmentLimit,
            let player = try? AVAudioPlayer(data: data),
            player.duration.isFinite, player.duration > 0, player.duration <= 604800
        else { throw LocalIssue.invalidMedia }
        self.data = data
        self.name = name
        duration = player.duration
    }
}

protocol AudioInput: AnyObject {
    var active: Bool { get }
    var elapsed: Double { get }
    func start() throws
    func pause()
    func stop() throws -> Data
    func discard()
}

private final class MicrophoneInput: AudioInput {
    let url: URL
    let device: AVAudioRecorder
    var active: Bool { device.isRecording }
    var elapsed: Double { device.currentTime }

    init() throws {
        url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".m4a")
        let format: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44100, AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 96000,
        ]
        device = try AVAudioRecorder(url: url, settings: format)
        guard device.prepareToRecord() else { discard(); throw LocalIssue.unavailable }
    }

    func start() throws {
        guard device.record(forDuration: max(0.1, 3600 - device.currentTime)) else { throw LocalIssue.unavailable }
    }
    func pause() { device.pause() }
    func stop() throws -> Data {
        device.stop()
        return try LocalFiles.bytes(at: url)
    }
    func discard() {
        device.stop()
        try? FileManager.default.removeItem(at: url)
    }
}

@Observable
final class AudioSession {
    enum State { case idle, requesting, recording, paused }
    private(set) var state: State = .idle
    private(set) var time: Double = 0
    private(set) var pending: AudioClip?
    private(set) var playing: UUID?
    private(set) var paused: UUID?
    private(set) var duration: Double = 0
    var issue: String?
    var name = "Voice Note"
    private var request = UUID()
    @ObservationIgnored private var input: (any AudioInput)?
    @ObservationIgnored private var player: AVAudioPlayer?
    private let authorize: @MainActor () async -> Bool
    private let makeInput: @MainActor () throws -> any AudioInput

    init(
        authorize: @escaping @MainActor () async -> Bool = {
            await AVAudioApplication.requestRecordPermission()
        }, makeInput: @escaping @MainActor () throws -> any AudioInput = { try MicrophoneInput() }
    ) {
        self.authorize = authorize
        self.makeInput = makeInput
    }

    func begin() async {
        guard state == .idle, pending == nil else { return }
        stopPlayback()
        issue = nil
        let id = UUID()
        request = id
        state = .requesting
        let allowed = await authorize()
        guard request == id else { return }
        guard !Task.isCancelled else { state = .idle; return }
        guard allowed else { state = .idle; issue = LocalIssue.noPermission.localizedDescription; return }
        do {
            let source = try makeInput()
            input = source
            try source.start()
            state = .recording
        } catch { cancel(); issue = LocalIssue.unavailable.localizedDescription }
    }

    func pause() {
        guard state == .recording else { return }
        input?.pause()
        state = .paused
    }
    func resume() {
        guard state == .paused else { return }
        do { try input?.start(); state = .recording } catch {
            finish(); issue = LocalIssue.unavailable.localizedDescription
        }
    }
    func finish() {
        guard let source = input else { return }
        defer {
            source.discard()
            input = nil
            time = 0
            state = .idle
        }
        do { pending = try AudioClip(data: source.stop(), name: "Voice Note.m4a") } catch {
            issue = error.localizedDescription
        }
    }

    /// A dismissed sheet invalidates even a permission reply that arrives later.
    func cancel() {
        request = UUID()
        input?.discard()
        input = nil
        state = .idle
        clear()
    }
    func clear() {
        stopPlayback()
        pending = nil
        name = "Voice Note"
    }

    func tick() {
        if let input, state == .recording {
            time = input.elapsed
            if !input.active || time >= 3600 {
                let full = time >= 3599
                finish()
                if pending != nil {
                    issue =
                        full
                        ? "The recording reached one hour."
                        : "Recording stopped. Review the captured audio before adding it."
                }
            }
        }
        if let player, playing != nil {
            if player.isPlaying { time = player.currentTime } else { stopPlayback() }
        }
    }

    func togglePlayback(_ id: UUID, bytes: Data) {
        guard state == .idle else { return }
        if playing == id {
            player?.pause()
            paused = id
            playing = nil
            return
        }
        if paused != id {
            stopPlayback()
            player = try? AVAudioPlayer(data: bytes)
        }
        guard let player, player.play() else {
            stopPlayback(); issue = LocalIssue.invalidMedia.localizedDescription; return
        }
        duration = player.duration
        playing = id
        paused = nil
    }
    func seek(_ value: Double) {
        guard let player, value.isFinite else { return }
        player.currentTime = min(max(0, value), player.duration)
        time = player.currentTime
    }
    func stopPlayback() {
        player?.stop()
        player = nil
        playing = nil
        paused = nil
        time = 0
        duration = 0
    }

    static func timestamp(_ seconds: Double?) -> String {
        guard let seconds, seconds.isFinite, (0...604800).contains(seconds) else { return "—" }
        return String(format: "%d:%02d", Int(seconds) / 60, Int(seconds) % 60)
    }
}
