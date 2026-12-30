import AVFoundation
import CoreVideo
import CoreGraphics
import CoreMedia
import Foundation
import MindaFiles
import MindaCore
import MindaRender
import Testing
@testable import PetaMinda

@MainActor struct MovieTests {
    func story() throws -> (MapFile, SlideDeck) {
        var map = MindMap(title: "First", id: "a")
        map.ideas[0].style.fill = "#EE4219"
        var second = Idea(id: "b", title: "Last", position: CGPoint(x: 320, y: 30))
        second.style.fill = "#116BCE"
        map.ideas.append(second)
        var file = MapFile(map: map)
        var deck = SlideDeck(name: "Colours", slides: [MapSlide("a"), MapSlide("b")])
        deck.settings.visibility = .current
        deck.settings.sound = .narration
        deck.settings.pause = 0.5
        deck.settings.transition = .cut
        let audio = try AudioTests().silence()
        for id in ["a", "b"] { _ = try file.attach(audio, name: "Note.wav", to: id, audio: true, seconds: 0.25) }
        return (file, deck)
    }
    private func target() -> URL {
        FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".mp4")
    }
    private func error(_ left: CGImage, _ right: CGImage) throws -> Double {
        func preview(_ image: CGImage) throws -> [UInt8] {
            var bytes = [UInt8](repeating: 0, count: 64 * 36 * 4)
            try bytes.withUnsafeMutableBytes { raw in
                let context = try #require(
                    CGContext(
                        data: raw.baseAddress, width: 64, height: 36, bitsPerComponent: 8, bytesPerRow: 256,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                context.interpolationQuality = .high
                context.draw(image, in: CGRect(x: 0, y: 0, width: 64, height: 36))
            }
            return bytes
        }
        let a = try preview(left), b = try preview(right)
        return zip(a, b).reduce(0.0) { $0 + abs(Double($1.0) - Double($1.1)) } / Double(a.count)
    }
    @Test func movieContents() async throws {
        let (file, deck) = try story()
        let url = target()
        defer { try? FileManager.default.removeItem(at: url) }
        for sound in [false, true] {
            let options = MovieOptions(format: .small, fps: 24, sound: sound)
            try await MovieWriter.export(file, deck: deck, options: options, to: url)
            if sound {
                let preview = AttachmentPreview()
                var copy = file
                try copy.attach(Data(contentsOf: url), name: "Opening.mp4", to: "a")
                let show = try SlideScene(copy, deck: deck)
                let cue = try #require(show.links(at: 0).first)
                #expect(cue.offersLocalPreview && preview.url == nil)
                try await preview.present(cue, in: show.file)
                let clip = try #require(preview.url)
                let movie = AVURLAsset(url: clip)
                #expect(try await movie.load(.isPlayable))
                #expect(try await movie.loadTracks(withMediaType: .audio).count == 1)
                #expect(try await movie.loadTracks(withMediaType: .video).count == 1)
                preview.dismiss()
                #expect(!FileManager.default.fileExists(atPath: clip.path))
            }
            let asset = AVURLAsset(url: url)
            let duration = try await asset.load(.duration)
            #expect(abs(duration.seconds - 1) < 0.05)
            let audio = try await asset.loadTracks(withMediaType: .audio)
            #expect(audio.count == (sound ? 1 : 0))
            let videos = try await asset.loadTracks(withMediaType: .video)
            let track = try #require(videos.first)
            let size = try await track.load(.naturalSize)
            #expect(size == CGSize(width: 640, height: 360))
            let reader = try AVAssetReader(asset: asset)
            let output = AVAssetReaderTrackOutput(
                track: track,
                outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
            let provider = reader.outputProvider(for: output)
            try reader.start()
            var count = 0
            while try await provider.next() != nil { count += 1 }
            #expect(count == 24)
            let source = AVAssetImageGenerator(asset: asset)
            source.requestedTimeToleranceBefore = .zero
            source.requestedTimeToleranceAfter = .zero
            let show = try SlideScene(file, deck: deck)
            let first = try await source.image(at: .zero).image
            let last = try await source.image(at: CMTime(value: 23, timescale: 24)).image
            #expect(try error(first, show.image(frame: PresentationFrame(index: 0), size: size)) < 12)
            #expect(try error(last, show.image(frame: PresentationFrame(index: 1), size: size)) < 12)
            #expect(try error(first, last) > 25)
        }
    }
    @Test func spatialMovie() async throws {
        var (file, deck) = try story()
        try file.map.setObject(.balloon, on: ["a"])
        try file.map.setObject(.tree, on: ["b"])
        deck.settings.mode = .spatial
        deck.settings.sky = .dusk
        deck.settings.transition = .glide
        deck.settings.speed = .fast
        let url = target()
        defer { try? FileManager.default.removeItem(at: url) }
        let options = MovieOptions(format: .small, fps: 24, sound: true, reduceMotion: false)
        try await MovieWriter.export(file, deck: deck, options: options, to: url)
        let asset = AVURLAsset(url: url)
        let source = AVAssetImageGenerator(asset: asset)
        source.requestedTimeToleranceBefore = .zero
        source.requestedTimeToleranceAfter = .zero
        let show = try SlideScene(file, deck: deck)
        let duration = try await asset.load(.duration)
        #expect(abs(duration.seconds - show.timeline.duration) < 0.05)
        #expect(try await asset.loadTracks(withMediaType: .audio).count == 1)
        for n in [0, 16, 28] {
            let time = CMTime(value: Int64(n), timescale: 24)
            let frame = try await source.image(at: time).image
            let reference = try show.image(frame: show.timeline.frame(at: time.seconds), size: options.format.size)
            #expect(try error(frame, reference) < 12)
        }
    }
    @Test func slideFiles() async throws {
        let (file, deck) = try story()
        let options = MovieOptions(format: .small)
        let show = try SlideScene(file, deck: deck)
        let chosen = IndexSet([0, 1])
        let zip = try await SlideTransfer.stills(file, deck: deck, options: options, kind: .images, slots: chosen)
        let contents = try MapArchive.unpack(zip)
        #expect(contents.count == 2)
        #expect(try contents["Slide 0001.png"] == show.png(index: 0, size: options.format.size))
        let png = try await SlideTransfer.stills(
            file, deck: deck, options: options, kind: .png, slots: IndexSet(integer: 1))
        #expect(png == contents["Slide 0002.png"])
        let pdf = try await SlideTransfer.stills(file, deck: deck, options: options, kind: .pdf, slots: chosen)
        let binary = try await SlideTransfer.stills(
            file, deck: deck, options: options, kind: .classic, slots: IndexSet(integer: 1))
        #expect(binary.starts(with: [0xd0, 0xcf, 0x11, 0xe0]))
        for format: SlideOutputKind in [.powerPoint, .openSlides] {
            let fileData = try await SlideTransfer.stills(
                file, deck: deck, options: options, kind: format, slots: IndexSet(integer: 1))
            let parts = try MapArchive.unpack(fileData)
            #expect(parts.keys.filter { $0.hasSuffix(".png") }.count == 1)
        }
        let source = try #require(CGDataProvider(data: pdf as CFData))
        #expect(CGPDFDocument(source)?.numberOfPages == 2)
        let dir = FileManager.default.temporaryDirectory
        let root = dir.appending(path: "Local.petaminda")
        #expect(!SlideTransfer.valid(root.appending(path: "Preview.png"), for: .png, source: root))
        #expect(!SlideTransfer.valid(dir.appending(path: "Map.imx"), for: .png, source: nil))
        let original = dir.appending(path: "Presentation.pptx")
        #expect(!SlideTransfer.valid(original, for: .powerPoint, source: root, importedFrom: original))
        #expect(!SlideTransfer.valid(dir.appending(path: "Other.petaminda/Picture.png"), for: .png, source: nil))
        #expect(SlideTransfer.valid(dir.appending(path: "Page.PNG"), for: .png, source: root))
        await #expect(throws: PresentationError.invalidSelection) {
            try await SlideTransfer.stills(
                file, deck: deck, options: options, kind: .images, slots: IndexSet(integer: 20))
        }
    }
    @Test func longHoldsAndCancelledWrite() async throws {
        var (file, deck) = try story()
        let url = target()
        let original = Data([17, 34])
        try original.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        deck.settings.pause = 8
        deck.settings.transition = .glide
        let options = MovieOptions(format: .small, fps: 25, sound: true, reduceMotion: false)
        let export = Task {
            try await MovieWriter.export(file, deck: deck, options: options, to: url) { p in
                if p > 0.42 { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }
        await #expect(throws: CancellationError.self) { try await export.value }
        #expect(try Data(contentsOf: url) == original)
    }

    @Test func destinationSurvivesFailure() async throws {
        var (file, deck) = try story()
        let url = target()
        let original = Data("Other work".utf8)
        try original.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let options = MovieOptions(format: .small, fps: 24, sound: true)
        let task = Task { try await MovieWriter.export(file, deck: deck, options: options, to: url) }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(try Data(contentsOf: url) == original)
        for k in file.resources.keys { file.resources[k] = Data([123, 12]) }
        await #expect(throws: (any Error).self) {
            try await MovieWriter.export(file, deck: deck, options: options, to: url)
        }
        #expect(try Data(contentsOf: url) == original)
        deck.settings.pause = 86400
        await #expect(throws: MapError.limitExceeded) {
            try await MovieWriter.export(file, deck: deck, options: options, to: url)
        }
        #expect(try Data(contentsOf: url) == original)
    }
}
