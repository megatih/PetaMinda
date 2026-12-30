import AVFAudio
import Foundation
import MindaCore
import MindaFiles
import Testing
@testable import PetaMinda

@MainActor
private final class FakeInput: AudioInput {
    var active = false
    var destroyed = false
    var elapsed = 0.25
    let sample: Data
    init(_ data: Data = Data()) { sample = data }
    func start() throws { active = true }
    func pause() { active = false }
    func stop() throws -> Data { active = false; return sample }
    func discard() { destroyed = true; active = false }
}

@MainActor
struct AudioTests {
    func silence() throws -> Data {
        let folder = FileManager.default.temporaryDirectory
        let url = folder.appending(path: UUID().uuidString + ".wav")
        defer { try? FileManager.default.removeItem(at: url) }
        do {
            let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 16000, channels: 1))
            let frame = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4000))
            frame.frameLength = 4000
            frame.floatChannelData?[0].update(repeating: 0, count: 4000)
            let file = try AVAudioFile(forWriting: url, settings: format.settings)
            try file.write(from: frame)
        }
        return try Data(contentsOf: url)
    }

    @Test func deniedOrUnavailable() async throws {
        let dummy = FakeInput()
        let denied = AudioSession(authorize: { false }, makeInput: { dummy })
        await denied.begin()
        #expect(
            !dummy.active && denied.state == .idle && denied.issue == LocalIssue.noPermission.localizedDescription)
        let missing = AudioSession(authorize: { true }, makeInput: { throw LocalIssue.unavailable })
        await missing.begin()
        #expect(missing.issue == LocalIssue.unavailable.localizedDescription && missing.state == .idle)
        let broken = AudioSession(authorize: { true }, makeInput: { dummy })
        await broken.begin()
        #expect(broken.state == .recording)
        dummy.active = false
        broken.tick()
        #expect(broken.state == .idle && broken.issue != nil && broken.pending == nil)
        #expect(dummy.destroyed)
        #expect(throws: LocalIssue.invalidMedia) { try AudioClip(data: Data([88, 44]), name: "Test.m4a") }
    }

    @Test func pausedAndInterrupted() async throws {
        let bytes = try silence()
        let dummy = FakeInput(bytes)
        let voice = AudioSession(authorize: { true }, makeInput: { dummy })
        #expect(voice.state == .idle && !dummy.active)
        await voice.begin()
        #expect(voice.state == .recording && dummy.active)
        voice.tick()
        #expect(abs(voice.time - 0.25) < 0.001)
        voice.pause()
        voice.tick()
        #expect(voice.state == .paused && !dummy.active)
        voice.resume()
        #expect(voice.state == .recording && dummy.active)
        dummy.active = false
        voice.tick()
        #expect(voice.state == .idle && voice.pending != nil && voice.issue != nil)
        voice.clear()
        await voice.begin()
        voice.cancel()
        #expect(dummy.destroyed && voice.pending == nil && voice.state == .idle)
    }

    @Test func clipRoundTripAndCancelWhileWaiting() async throws {
        let bytes = try silence()
        let dummy = FakeInput(bytes)
        let voice = AudioSession(authorize: { true }, makeInput: { dummy })
        await voice.begin()
        voice.finish()
        let clip = try #require(voice.pending)
        #expect(abs(clip.duration - 0.25) < 0.001)
        let app = EditorSession(document: MapDocument(MapFile(map: MindMap(id: "r"))))
        app.embed(bytes, name: "Pause.wav", to: "r", audio: true, seconds: clip.duration)
        let file = try NativePackage.decode(MapDocument.package(app.document.file))
        let stored = try #require(file.map.ideas[0].content.links.first)
        #expect(stored.kind == .audio && stored.seconds == clip.duration)
        #expect(file.resources[stored.resourceKey ?? ""] == bytes)
        var permission: CheckedContinuation<Bool, Never>?
        let delayed = AudioSession(
            authorize: { await withCheckedContinuation { permission = $0 } }, makeInput: { dummy })
        let task = Task { await delayed.begin() }
        while permission == nil { await Task.yield() }
        delayed.cancel()
        permission?.resume(returning: true)
        await task.value
        #expect(delayed.state == .idle && !dummy.active)
    }
}
