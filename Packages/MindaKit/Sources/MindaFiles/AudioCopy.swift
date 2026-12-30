import AudioToolbox
import Foundation
import MindaCore

public enum AudioCopyError: LocalizedError, Equatable {
    case none, invalid
    public var errorDescription: String? {
        switch self {
        case .none: "Select at least one audio note to export."
        case .invalid: "One of the selected audio notes is unreadable. Check the recording or deselect it."
        }
    }
}

/// Extract recorded notes in outline order. Never trust a user-provided
/// filename or extension as an archive path.
public enum AudioCopy {
    public static func write(_ file: MapFile, wave: Bool = false, selection: Set<UUID>? = nil) throws
        -> ExchangeFile
    {
        try file.validate()
        let tree = try file.map.index()
        var entries = [String: Data]()
        var budget = MapArchive.maximumSize
        var missing = selection ?? []
        for id in tree.traversal {
            try Task.checkCancellation()
            guard let i = tree.positions[id] else { throw MapError.invalidGraph }
            let idea = file.map.ideas[i]
            for link in idea.content.links where link.kind == .audio {
                guard selection?.contains(link.id) != false else { continue }
                missing.remove(link.id)
                guard let key = link.resourceKey, let data = file.resources[key] else {
                    throw MapError.missingResource
                }
                guard entries.count < 4096, data.count <= MapFile.attachmentLimit else {
                    throw MapError.limitExceeded
                }
                let result = try AudioBytes.read(data, wave: wave, limit: min(budget, MapFile.attachmentLimit))
                let order = String(format: "%04d", entries.count + 1)
                let ideaName = Self.short(idea.title, fallback: "Idea")
                let label = Self.short((link.name as NSString).deletingPathExtension, fallback: "Note")
                let name = order + " " + ideaName + " - " + label + "." + result.suffix
                entries[name] = result.data
                budget -= result.data.count
                guard budget >= 0 else { throw MapError.limitExceeded }
            }
        }
        guard missing.isEmpty else { throw MapError.missingResource }
        guard !entries.isEmpty else { throw AudioCopyError.none }
        return ExchangeFile(data: try MapArchive.pack(entries))
    }
    private static func short(_ s: String, fallback: String) -> String {
        let value = s.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(
            separator: " ")
        let name = String(value.prefix(40))
        return name.isEmpty || name.utf8.count > 90 ? fallback : name
    }
}

/// Decode directly from memory. The callback context lives until both
/// handles close. The originating audio file is never modified.
enum AudioBytes {
    private static let readBytes: AudioFile_ReadProc = { context, offset, requested, out, actual in
        let input = Unmanaged<NSData>.fromOpaque(context).takeUnretainedValue()
        actual.pointee = 0
        guard offset >= 0 else { return kAudioFilePositionError }
        guard offset < input.length else { return noErr }
        let count = min(Int(requested), input.length - Int(offset))
        input.getBytes(out, range: NSRange(location: Int(offset), length: count))
        actual.pointee = UInt32(count)
        return noErr
    }
    private static let length: AudioFile_GetSizeProc = { context in
        Int64(Unmanaged<NSData>.fromOpaque(context).takeUnretainedValue().length)
    }
    static func read(_ data: Data, wave: Bool, limit: Int) throws -> (data: Data, suffix: String, seconds: Double?)
    {
        let value = data as NSData
        defer { withExtendedLifetime(value) {} }
        let context = Unmanaged.passUnretained(value).toOpaque()
        var reference: AudioFileID?
        guard AudioFileOpenWithCallbacks(context, readBytes, nil, length, nil, 0, &reference) == noErr,
            let file = reference
        else { throw AudioCopyError.invalid }
        defer { AudioFileClose(file) }
        var handle: ExtAudioFileRef?
        guard ExtAudioFileWrapAudioFileID(file, false, &handle) == noErr, let audio = handle else {
            throw AudioCopyError.invalid
        }
        defer { ExtAudioFileDispose(audio) }
        var format = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout.size(ofValue: format))
        guard ExtAudioFileGetProperty(audio, kExtAudioFileProperty_FileDataFormat, &size, &format) == noErr,
            (1...32).contains(format.mChannelsPerFrame), (1...768000).contains(format.mSampleRate)
        else { throw AudioCopyError.invalid }
        var duration = 0.0
        size = UInt32(MemoryLayout.size(ofValue: duration))
        let seconds =
            AudioFileGetProperty(file, kAudioFilePropertyEstimatedDuration, &size, &duration) == noErr
                && duration > 0 && duration <= 604800 ? duration : nil
        if !wave {
            var type: AudioFileTypeID = 0
            size = 4
            guard AudioFileGetProperty(file, kAudioFilePropertyFileFormat, &size, &type) == noErr else {
                throw AudioCopyError.invalid
            }
            let suffix: String =
                switch type {
                case kAudioFileWAVEType: "wav"
                case kAudioFileAIFFType: "aiff"
                case kAudioFileAIFCType: "aifc"
                case kAudioFileMPEG4Type, kAudioFileM4AType: "m4a"
                case kAudioFileMP3Type: "mp3"
                case kAudioFileAAC_ADTSType: "aac"
                case kAudioFileCAFType: "caf"
                case kAudioFileFLACType: "flac"
                case kAudioFileNextType: "au"
                default: "audio"
                }
            return (data, suffix, seconds)
        }
        let pcm = try converted(audio, format, limit: limit)
        return (pcm, "wav", seconds)
    }

    private static func converted(_ audio: ExtAudioFileRef, _ format: AudioStreamBasicDescription, limit: Int)
        throws -> Data
    {
        let channels = format.mChannelsPerFrame
        let rate = format.mSampleRate
        guard rate == rate.rounded() else { throw AudioCopyError.invalid }
        let stride = 2 * channels
        var pcm = AudioStreamBasicDescription(
            mSampleRate: rate, mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kLinearPCMFormatFlagIsSignedInteger | kLinearPCMFormatFlagIsPacked,
            mBytesPerPacket: stride,
            mFramesPerPacket: 1, mBytesPerFrame: stride, mChannelsPerFrame: channels, mBitsPerChannel: 16,
            mReserved: 0)
        let size = UInt32(MemoryLayout.size(ofValue: pcm))
        guard ExtAudioFileSetProperty(audio, kExtAudioFileProperty_ClientDataFormat, size, &pcm) == noErr else {
            throw AudioCopyError.invalid
        }
        var file = OfficeBytes()
        file.bytes(Data("RIFF".utf8)); file.u32(0); file.bytes(Data("WAVEfmt ".utf8)); file.u32(16)
        file.u16(1); file.u16(Int(channels)); file.u32(Int(rate)); file.u32(Int(rate) * Int(stride))
        file.u16(Int(stride)); file.u16(16); file.bytes(Data("data".utf8)); file.u32(0)
        var storage = [UInt8](repeating: 0, count: 4096 * Int(stride))
        while true {
            try Task.checkCancellation()
            var frames: UInt32 = 4096
            let status = storage.withUnsafeMutableBytes { bytes in
                let buffer = AudioBuffer(
                    mNumberChannels: channels, mDataByteSize: UInt32(bytes.count), mData: bytes.baseAddress)
                var list = AudioBufferList(mNumberBuffers: 1, mBuffers: buffer)
                return ExtAudioFileRead(audio, &frames, &list)
            }
            guard status == noErr, frames <= 4096 else { throw AudioCopyError.invalid }
            if frames == 0 { break }
            let count = Int(frames * stride)
            guard count <= limit - file.count else { throw MapError.limitExceeded }
            file.data.append(contentsOf: storage.prefix(count))
        }
        guard file.count > 44 else { throw AudioCopyError.invalid }
        file.patch32(at: 4, with: file.count - 8); file.patch32(at: 40, with: file.count - 44)
        return file.data
    }
}
