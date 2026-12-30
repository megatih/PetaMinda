import AVFoundation
import CoreGraphics
import CoreMedia
import CoreVideo
import Foundation
import MindaCore
import MindaRender

nonisolated struct MovieOptions: Sendable {
    enum Format: CaseIterable, Sendable {
        case small, hd, fullHD, ultraHD
        var width: Int {
            switch self {
            case .small: 640;
            case .hd: 1280;
            case .fullHD: 1920;
            case .ultraHD: 3840
            }
        }
        var height: Int { width * 9 / 16 }
        var size: CGSize { CGSize(width: width, height: height) }
        var label: String { "\(width) × \(height)" }
    }
    var format: Format = .fullHD
    var fps = 30
    var sound = true
    var reduceMotion = false
    var delay: Double?
}

/// Produce a complete, validated local copy in a temporary directory. A
/// failure or cancellation before the atomic write leaves the destination intact.
nonisolated enum MovieWriter {
    typealias Progress = @Sendable (Double) -> Void

    @concurrent static func export(
        _ file: MapFile, deck: SlideDeck, options: MovieOptions, to destination: URL,
        progress: @escaping Progress = { _ in }
    ) async throws {
        try Task.checkCancellation()
        guard destination.isFileURL, [24, 25, 30, 50, 60].contains(options.fps) else { throw MapError.invalidFile }
        var projection = deck
        if let delay = options.delay {
            projection.settings.pause = delay
            for i in projection.slides.indices { projection.slides[i].style.pause = nil }
        }
        if !options.sound { projection.settings.sound = .silent }
        let show = try SlideScene(file, deck: projection)
        let length = show.timeline.duration
        guard length > 0, length <= 43_200, show.timeline.clips.count <= 10_000 else {
            throw MapError.limitExceeded
        }
        let manager = FileManager.default
        let folder = manager.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try manager.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: folder) }
        let film = folder.appending(path: "slides.mp4")
        let silent = show.timeline.clips.isEmpty
        try await writeFrames(show, options: options, url: film) { progress($0 * (silent ? 0.98 : 0.80)) }
        let completed: URL
        if silent {
            completed = film
        } else {
            completed = folder.appending(path: "show.mp4")
            try await mix(show, film: film, output: completed, progress: progress)
        }
        try Task.checkCancellation()
        let check = localAsset(completed)
        let seconds = try await check.load(.duration).seconds
        guard seconds.isFinite, abs(seconds - length) < 0.15,
            try await !check.loadTracks(withMediaType: .video).isEmpty
        else { throw MapError.invalidFile }
        if !silent, try await check.loadTracks(withMediaType: .audio).isEmpty {
            throw PresentationError.unavailable
        }
        try Task.checkCancellation()
        let bytes = try Data(contentsOf: completed, options: .alwaysMapped)
        try Task.checkCancellation()
        try LocalFiles.access(destination) { try bytes.write(to: destination, options: .atomic) }
        progress(1)
    }

    private static func localAsset(_ url: URL) -> AVURLAsset {
        AVURLAsset(
            url: url,
            options: [AVURLAssetReferenceRestrictionsKey: AVAssetReferenceRestrictions.forbidAll.rawValue])
    }

    private static func writeFrames(
        _ scene: SlideScene, options: MovieOptions, url: URL,
        progress: Progress
    ) async throws {
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let width = options.format.width, height = options.format.height
        let fps = Int32(options.fps)
        let settings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [
                AVVideoExpectedSourceFrameRateKey: Int(fps),
                AVVideoMaxKeyFrameIntervalKey: Int(fps) * 2, AVVideoAllowFrameReorderingKey: false,
            ],
        ]
        guard writer.canApply(outputSettings: settings, forMediaType: .video) else {
            throw PresentationError.unavailable
        }
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        guard writer.canAdd(input) else { throw PresentationError.unavailable }
        var attrs = CVPixelBufferCreationAttributes(
            pixelFormatType: CVPixelFormatType(rawValue: kCVPixelFormatType_32BGRA),
            size: CVImageSize(width: width, height: height))
        attrs.backing = .ioSurface
        let receiver = writer.inputPixelBufferReceiver(for: input, pixelBufferAttributes: attrs)
        try writer.start()
        defer { if writer.status == .writing { writer.cancelWriting() } }
        writer.startSession(atSourceTime: .zero)
        guard let pool = receiver.pixelBufferPool else { throw PresentationError.unavailable }
        let count = Int(ceil(scene.timeline.duration * Double(fps)))
        var prior: Int?
        var still: CVReadOnlyPixelBuffer?
        for i in 0..<count {
            try Task.checkCancellation()
            let time = CMTime(value: Int64(i), timescale: fps)
            let frame = scene.timeline.frame(at: time.seconds, reducedMotion: options.reduceMotion)
            // A held slide needs just one read-only buffer regardless of duration.
            if frame.previous != nil || prior != frame.index {
                still = try autoreleasepool {
                    try draw(frame, scene: scene, format: options.format, pool: pool)
                }
                prior = frame.previous == nil ? frame.index : nil
            }
            guard let still else { throw MapError.invalidFile }
            try await receiver.append(still, with: time)
            if i % max(1, options.fps / 4) == 0 || i == count - 1 { progress(Double(i + 1) / Double(count)) }
        }
        writer.endSession(atSourceTime: CMTime(value: Int64(count), timescale: fps))
        receiver.finish()
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? MapError.invalidFile }
    }

    private static func draw(
        _ frame: PresentationFrame, scene: SlideScene, format: MovieOptions.Format,
        pool: CVMutablePixelBuffer.Pool
    ) throws -> CVReadOnlyPixelBuffer {
        var buffer = try pool.makeMutablePixelBuffer()
        try buffer.accessUnsafeMutableRawPlaneBytes { planes in
            guard let plane = planes.first, let bytes = plane.bytes.baseAddress,
                plane.properties.size.width == format.width, plane.properties.size.height == format.height,
                let space = CGColorSpace(name: CGColorSpace.sRGB),
                let cg = CGContext(
                    data: bytes, width: format.width, height: format.height, bitsPerComponent: 8,
                    bytesPerRow: plane.properties.bytesPerRow, space: space,
                    bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue
                        | CGImageAlphaInfo.premultipliedFirst.rawValue)
            else { throw MapError.invalidFile }
            cg.translateBy(x: 0, y: CGFloat(format.height))
            cg.scaleBy(x: 1, y: -1)
            try scene.draw(frame, in: cg, size: format.size)
        }
        return CVReadOnlyPixelBuffer(buffer)
    }
}

extension MovieWriter {
    private static func mix(_ scene: SlideScene, film: URL, output: URL, progress: Progress) async throws {
        let source = localAsset(film)
        let composition = AVMutableComposition()
        let duration = try await source.load(.duration)
        guard let video = try await source.loadTracks(withMediaType: .video).first,
            let picture = composition.addMutableTrack(
                withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid),
            let audio = composition.addMutableTrack(
                withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
        else { throw MapError.invalidFile }
        try picture.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: video, at: .zero)
        // The track only weakly references its source asset. Keep each source
        // alive until the last insertion and the asynchronous export finish.
        var tracks = [String: (AVURLAsset, AVAssetTrack, CMTimeRange)]()
        defer { withExtendedLifetime(tracks) {} }
        let cues = scene.timeline.clips
        for (index, cue) in cues.enumerated() {
            try Task.checkCancellation()
            if tracks[cue.key] == nil {
                guard let bytes = scene.file.resources[cue.key], !bytes.isEmpty else {
                    throw PresentationError.unavailable
                }
                let suffix = (cue.name as NSString).pathExtension.lowercased()
                let ext =
                    ["m4a", "mp3", "aac", "wav", "aiff", "aif", "caf", "flac"].contains(suffix) ? suffix : "audio"
                let url = film.deletingLastPathComponent().appending(path: UUID().uuidString + "." + ext)
                try bytes.write(to: url, options: .withoutOverwriting)
                let source = localAsset(url)
                guard let track = try await source.loadTracks(withMediaType: .audio).first else {
                    throw PresentationError.unavailable
                }
                let range = try await track.load(.timeRange)
                guard range.duration.seconds.isFinite, range.duration.seconds > 0 else {
                    throw PresentationError.unavailable
                }
                tracks[cue.key] = (source, track, range)
            }
            guard let (_, track, range) = tracks[cue.key] else { throw PresentationError.unavailable }
            let start = CMTime(seconds: cue.start, preferredTimescale: 48_000)
            let end = CMTime(seconds: cue.end, preferredTimescale: 48_000)
            let span = min(range.duration, end - start)
            guard span.seconds > 0 else { throw PresentationError.invalidTiming }
            try audio.insertTimeRange(CMTimeRange(start: range.start, duration: span), of: track, at: start)
            if index % 25 == 0 { progress(0.80 + 0.10 * Double(index) / Double(cues.count)) }
        }
        guard let session = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality)
        else { throw PresentationError.unavailable }
        progress(0.91)
        try Task.checkCancellation()
        try await session.export(to: output, as: .mp4)
    }
}
