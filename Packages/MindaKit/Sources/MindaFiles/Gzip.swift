import Foundation
import MindaCore
import zlib

enum Gzip {
    static func encoded(_ data: Data) throws -> Data {
        try transform(data, limit: MapArchive.maximumSize, compress: true)
    }
    static func decoded(_ data: Data, limit: Int = MapArchive.maximumSize) throws -> Data {
        try transform(data, limit: limit, compress: false)
    }
    private static func transform(_ data: Data, limit: Int, compress: Bool) throws -> Data {
        guard data.count <= MapArchive.maximumSize, (0...MapArchive.maximumSize).contains(limit) else {
            throw MapError.limitExceeded
        }
        var stream = z_stream()
        let size = Int32(MemoryLayout<z_stream>.size)
        let status =
            compress
            ? deflateInit2_(
                &stream, Z_DEFAULT_COMPRESSION, Z_DEFLATED, 15 + 16, 8, Z_DEFAULT_STRATEGY, ZLIB_VERSION, size)
            : inflateInit2_(&stream, 15 + 16, ZLIB_VERSION, size)
        guard status == Z_OK else { throw MapError.invalidFile }
        defer { if compress { deflateEnd(&stream) } else { inflateEnd(&stream) } }
        return try data.withUnsafeBytes { source in
            guard let address = source.bindMemory(to: Bytef.self).baseAddress else { throw MapError.invalidFile }
            stream.next_in = UnsafeMutablePointer(mutating: address)
            stream.avail_in = UInt32(source.count)
            var output = Data()
            let blockSize = 64 * 1024
            var buffer = [UInt8](repeating: 0, count: blockSize)
            while true {
                try Task.checkCancellation()
                let status = buffer.withUnsafeMutableBufferPointer { block in
                    stream.next_out = block.baseAddress
                    stream.avail_out = UInt32(blockSize)
                    return compress ? deflate(&stream, Z_FINISH) : inflate(&stream, Z_NO_FLUSH)
                }
                let length = blockSize - Int(stream.avail_out)
                guard length <= limit - output.count else { throw MapError.limitExceeded }
                output.append(contentsOf: buffer.prefix(length))
                if status == Z_STREAM_END, stream.avail_in == 0 { return output }
                guard status == Z_OK, length > 0 else { throw MapError.invalidFile }
            }
        }
    }
}
