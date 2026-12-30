import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import Testing
@testable import MindaRender

struct PictureSamplingTests {
    @Test func reducedLineArt() throws {
        // A single dark rule per four white source pixels. Sampling just
        // the central pair of pixels would erase every rule in the grid.
        for horizontal in [false, true] {
            for alpha: UInt8 in [255, 120] {
                var bytes = Data()
                for y in 0..<64 {
                    for x in 0..<64 {
                        let value: UInt8 = (horizontal ? y : x).isMultiple(of: 4) ? 0 : alpha
                        bytes.append(contentsOf: [value, value, value, alpha])
                    }
                }
                let image = try #require(PictureSampler.image(bytes, width: 64, height: 64))
                let full = CGRect(x: 0, y: 0, width: 64, height: 64)
                let actual = try #require(PictureSampler(image, in: full, angle: 0, filterReduction: true))
                #expect(actual.bytes == bytes)
                for angle: CGFloat in [0, .pi / 2] {
                    let small = CGRect(x: 2.375, y: 1.375, width: 16, height: 16)
                    let filtered = try #require(
                        PictureSampler(image, in: small, angle: angle, filterReduction: true))
                    var levels = [Int]()
                    for y in 2..<14 {
                        for x in 2..<14 {
                            let offset = (y * Int(filtered.area.width) + x) * 4
                            levels.append(Int(filtered.bytes[offset]))
                            #expect(abs(Int(filtered.bytes[offset + 3]) - Int(alpha)) <= 1)
                        }
                    }
                    let average = levels.reduce(0, +) / levels.count
                    #expect(abs(average - Int(alpha) * 3 / 4) <= 10)
                    #expect(levels.allSatisfy { $0 < Int(alpha) - 10 })
                }
            }
        }
    }

    @Test func preserveIllustrationEdges() throws {
        // A solid shape begins one source pixel before the destination
        // pixel boundary. Both sides are sampled. Keep the edge crisp.
        for clearPaper in [false, true] {
            var bytes = Data()
            for _ in 0..<64 {
                for x in 0..<64 {
                    let paper: UInt8 = clearPaper ? 0 : 255
                    let pixel: [UInt8] = x < 31 ? [paper, paper, paper, paper] : [32, 64, 128, 255]
                    bytes.append(contentsOf: pixel)
                }
            }
            let image = try #require(PictureSampler.image(bytes, width: 64, height: 64))
            let rect = CGRect(x: 0, y: 0, width: 16, height: 16)
            for angle: CGFloat in [0, .pi / 2] {
                let standard = try #require(PictureSampler(image, in: rect, angle: angle))
                let small = try #require(PictureSampler(image, in: rect, angle: angle, filterReduction: true))
                #expect(small.area == standard.area)
                let errors = zip(small.bytes, standard.bytes).map { abs(Int($0) - Int($1)) }
                #expect(
                    errors.max() ?? 0 <= 1,
                    "error \(errors.max() ?? 0) at \(errors.firstIndex(of: errors.max() ?? 0) ?? 0) angle \(angle)"
                )
            }
        }
    }

    @Test func isolatedTransparentStroke() throws {
        var bytes = Data(count: 64 * 64 * 4)
        for y in 0..<64 {
            let offset = (y * 64 + 24) * 4
            bytes[offset] = 240
            bytes[offset + 1] = 160
            bytes[offset + 2] = 48
            bytes[offset + 3] = 240
        }
        let image = try #require(PictureSampler.image(bytes, width: 64, height: 64))
        for size: CGFloat in [1, 16] {
            let rect = CGRect(x: 0, y: 0, width: size, height: size)
            for angle: CGFloat in [0, .pi / 2, 0.45] {
                let reduced = try #require(PictureSampler(image, in: rect, angle: angle, filterReduction: true))
                #expect(reduced.bytes.count == Int(reduced.area.width * reduced.area.height * 4))
                let pixels = reduced.bytes.withUnsafeBytes { buffer in
                    (0..<(buffer.count / 4)).map {
                        buffer.loadUnaligned(fromByteOffset: $0 * 4, as: SIMD4<UInt8>.self)
                    }
                }
                #expect(pixels.allSatisfy { max($0.x, $0.y, $0.z) <= $0.w })
                let alpha = pixels.reduce(0) { $0 + Int($1.w) }
                #expect(alpha > 0)
                if size == 16, angle == 0 {
                    #expect(abs(alpha - 16 * 60) <= 50, "total \(alpha)")
                }
            }
        }
    }

    @Test func boundedSampling() throws {
        let source = Data(repeating: 240, count: 4096 * 4)
        let strip = try #require(PictureSampler.image(source, width: 4096, height: 1))
        let thin = CGRect(x: 0, y: 0, width: 1, height: 8192)
        #expect(PictureSampler(strip, in: thin, angle: 0, filterReduction: true) == nil)
        let tiny = CGRect(x: 0, y: 0, width: CGFloat.leastNonzeroMagnitude, height: 1)
        #expect(PictureSampler(strip, in: tiny, angle: 0, filterReduction: true) == nil)
        let area = CGRect(x: 0, y: 0, width: 1, height: 3)
        let result = try #require(PictureSampler(strip, in: area, angle: 0, filterReduction: true))
        #expect(result.bytes == Data(repeating: 240, count: 12))
    }

    @Test func cancelledReduction() async throws {
        let result = await Task {
            withUnsafeCurrentTask { $0?.cancel() }
            let bytes = Data(repeating: 255, count: 64 * 64 * 4)
            guard let image = PictureSampler.image(bytes, width: 64, height: 64) else { return false }
            let rect = CGRect(x: 0, y: 0, width: 16, height: 16)
            return PictureSampler(image, in: rect, angle: 0, filterReduction: true) == nil
        }.value
        #expect(result)
    }

    @Test func stableRoundingAtReductionBoundary() throws {
        var bytes = Data()
        for n in 0..<4096 {
            let component = UInt8((n * 17) % 256)
            bytes.append(contentsOf: [component, component, component, 255])
        }
        let image = try #require(PictureSampler.image(bytes, width: 64, height: 64))
        for width: CGFloat in [16, 32] {
            func sampled(_ step: CGFloat) throws -> Data {
                let rect = CGRect(x: 2.25, y: 2.25, width: step, height: step)
                let reduction = try #require(PictureSampler(image, in: rect, angle: 0, filterReduction: true))
                return reduction.bytes
            }
            let exact = try sampled(width)
            let up = try sampled(width.nextUp)
            let down = try sampled(width.nextDown)
            for other in [up, down] {
                let errors = zip(exact, other).map { abs(Int($0) - Int($1)) }
                #expect(errors.max() ?? 0 <= 1)
                #expect(errors.reduce(0, +) <= 24, "total \(errors.reduce(0, +)) at \(width)")
            }
        }
    }

    @Test func linearInPremultipliedColor() throws {
        let pixels = Data([255, 0, 0, 255, 0, 0, 0, 0, 0, 255, 0, 255, 0, 0, 255, 255])
        let source = try #require(PictureSampler.image(pixels, width: 2, height: 2))
        #expect(PictureSampler.image(Data(), width: 1, height: 1) == nil)
        let rect = CGRect(x: 0, y: 0, width: 2, height: 2)
        let original = try #require(PictureSampler(source, in: rect, angle: 0))
        #expect(original.area == rect)
        #expect(original.bytes == pixels)
        let shifted = try #require(PictureSampler(source, in: rect.offsetBy(dx: 0.25, dy: 0), angle: 0))
        #expect(shifted.area.width == 3)
        #expect(shifted.bytes[4] == 64 && shifted.bytes[7] == 64)
        #expect(shifted.bytes[8] == 0 && shifted.bytes[11] == 0)
        let turned = try #require(PictureSampler(source, in: rect, angle: .pi / 2))
        let x = Int(-turned.area.origin.x), y = Int(-turned.area.origin.y)
        let first = 4 * (y * Int(turned.area.width) + x)
        #expect(turned.bytes[first + 1] == 255)
        #expect(PictureSampler(source, in: .zero, angle: 0) == nil)
        #expect(PictureSampler(source, in: rect, angle: .nan) == nil)
        #expect(PictureSampler(source, in: CGRect(x: 0, y: 0, width: 1e9, height: 2), angle: 0) == nil)
    }
}
