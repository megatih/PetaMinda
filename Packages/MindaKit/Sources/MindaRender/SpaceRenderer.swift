import CoreGraphics
import Foundation
import Metal
import MindaCore
import MindaGeometry
import QuartzCore
import simd

struct SpaceSky {
    let high: Ink
    let mid: Ink
    let low: Ink
    let glow: Float
    init(_ theme: SkyTheme) {
        (high, mid, low, glow) =
            switch theme {
            case .studio: (0xDAE4F3, 0xF3F7FA, 0xBBCFDE, 0.038)
            case .dawn: (0xBDB7DE, 0xFFDFBC, 0xEEBAA3, 0.13)
            case .lagoon: (0x2A9CBB, 0xC0F0E5, 0x5BBBAA, 0.17)
            case .glacier: (0x4C80C4, 0xD5F5FF, 0xBBCCD8, 0.11)
            case .meadow: (0x68B7DF, 0xEFF2CB, 0x8CC196, 0.15)
            case .desert: (0xB88E79, 0xFFDF9D, 0xCE7654, 0.16)
            case .orchid: (0x9764CA, 0xF7DFEE, 0xB1B3F7, 0.12)
            case .dusk: (0x554186, 0xC38CAE, 0x45385B, 0.21)
            case .aurora: (0x122947, 0x296A74, 0x203B62, 0.35)
            case .midnight: (0x0D1531, 0x243651, 0x0A1225, 0.30)
            }
    }
}
private struct SpaceUniforms {
    var projection: simd_float4x4
    var eye: SIMD4<Float>
    var sky: SIMD4<Float>
    var horizon: SIMD4<Float>
    var ground: SIMD4<Float>
    var light: SIMD4<Float>
    init(lens: Perspective, sky style: SkyTheme) {
        let t = SpaceSky(style)
        let angle = lens.orbit.yaw * .pi / 180
        projection = lens.matrix
        eye = SIMD4(lens.eye, 1)
        sky = SIMD4(spaceRGB(t.high), 0)
        horizon = SIMD4(spaceRGB(t.mid), 0)
        ground = SIMD4(spaceRGB(t.low), -0.003 * lens.orbit.elevation)
        light = SIMD4(-0.63 * cos(angle) + 0.36 * sin(angle), 0.30, t.glow, 0)
    }
}

private final class SpacePipeline: Sendable {
    static let shared = Result { try SpacePipeline() }
    let device: any MTLDevice
    let queue: any MTLCommandQueue
    let lit: any MTLRenderPipelineState
    let sky: any MTLRenderPipelineState
    let multisample: (sky: any MTLRenderPipelineState, lit: any MTLRenderPipelineState)?
    let depth: any MTLDepthStencilState
    let inFlight = DispatchSemaphore(value: 3)
    init() throws {
        guard let gpu = MTLCreateSystemDefaultDevice(), let queue = gpu.makeCommandQueue() else {
            throw PresentationError.unavailable
        }
        let library: any MTLLibrary
        if let url = Bundle.main.url(forResource: "default", withExtension: "metallib") {
            library = try gpu.makeLibrary(URL: url)
        } else {
            // Standalone SwiftPM tests embed the same shader bytes as the app's Metal source.
            let source = String(decoding: PackageResources.Space_metal, as: UTF8.self)
            library = try gpu.makeLibrary(source: source, options: nil)
        }
        func pipeline(_ vertex: String, _ fragment: String, samples: Int = 1) throws -> any MTLRenderPipelineState
        {
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.label = vertex
            descriptor.rasterSampleCount = samples
            descriptor.vertexFunction = library.makeFunction(name: vertex)
            descriptor.fragmentFunction = library.makeFunction(name: fragment)
            descriptor.depthAttachmentPixelFormat = .depth32Float
            descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
            return try gpu.makeRenderPipelineState(descriptor: descriptor)
        }
        device = gpu
        self.queue = queue
        sky = try pipeline("environmentVertex", "environmentColor")
        lit = try pipeline("spaceVertex", "spaceColor")
        if gpu.supportsTextureSampleCount(4),
            let sky = try? pipeline("environmentVertex", "environmentColor", samples: 4),
            let lit = try? pipeline("spaceVertex", "spaceColor", samples: 4)
        {
            multisample = (sky, lit)
        } else {
            multisample = nil
        }
        let test = MTLDepthStencilDescriptor()
        test.depthCompareFunction = .greater
        test.isDepthWriteEnabled = true
        guard let depth = gpu.makeDepthStencilState(descriptor: test) else { throw PresentationError.unavailable }
        self.depth = depth
    }
}

/// The geometry buffers never change after creation. Viewports and exports
/// use the same encoder with independent camera and selection data.
public final class SpaceRenderer {
    private let pipeline: SpacePipeline
    public var device: any MTLDevice { pipeline.device }
    private let vertices: any MTLBuffer
    private let indices: any MTLBuffer
    private let indexCount: Int
    private let ownerCount: Int
    public var triangleCount: Int { indexCount / 3 }
    public var bufferBytes: Int { vertices.length + indices.length }

    init(_ mesh: SpaceMesh) throws {
        let pipeline = try SpacePipeline.shared.get()
        func buffer<T>(_ array: [T]) -> (any MTLBuffer)? {
            array.withUnsafeBytes { bytes in
                guard let base = bytes.baseAddress, bytes.count > 0 else { return nil }
                return pipeline.device.makeBuffer(bytes: base, length: bytes.count, options: .storageModeShared)
            }
        }
        guard let points = buffer(mesh.vertices), let ids = buffer(mesh.indices) else {
            throw PresentationError.unavailable
        }
        self.pipeline = pipeline
        vertices = points
        indices = ids
        indexCount = mesh.indices.count
        ownerCount = 1 + Int(mesh.vertices.reduce(Float(0)) { max($0, $1.position.w, $1.normal.w) })
    }
    /// Bound additional color and depth surfaces to roughly 256 MiB.
    public func samples(for pixels: CGSize, smoothing: Bool) -> Int {
        guard smoothing, pipeline.multisample != nil,
            pixels.width >= 1, pixels.height >= 1, pixels.width * pixels.height <= 8_388_608
        else { return 1 }
        return 4
    }

    private func encode(
        _ pass: MTLRenderPassDescriptor, command: any MTLCommandBuffer, lens: Perspective, sky: SkyTheme,
        visibility: [UInt8], transparent: Bool
    ) throws {
        guard visibility.count >= ownerCount else { throw MapError.invalidGraph }
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, transparent ? 0 : 1)
        let skyState: any MTLRenderPipelineState
        let litState: any MTLRenderPipelineState
        let count = pass.colorAttachments[0].texture?.sampleCount ?? 1
        if count > 1 {
            guard count == 4, let pair = pipeline.multisample, pass.colorAttachments[0].resolveTexture != nil,
                pass.depthAttachment.texture?.sampleCount == count
            else { throw PresentationError.unavailable }
            skyState = pair.sky; litState = pair.lit
            pass.colorAttachments[0].storeAction = .multisampleResolve
        } else {
            skyState = pipeline.sky; litState = pipeline.lit
            pass.colorAttachments[0].storeAction = .store
        }
        pass.depthAttachment.clearDepth = 0
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .dontCare
        guard let encoder = command.makeRenderCommandEncoder(descriptor: pass) else {
            throw PresentationError.unavailable
        }
        defer { encoder.endEncoding() }
        var params = SpaceUniforms(lens: lens, sky: sky)
        let length = MemoryLayout<SpaceUniforms>.stride
        encoder.setVertexBytes(&params, length: length, index: 1)
        encoder.setFragmentBytes(&params, length: length, index: 1)
        if !transparent {
            encoder.setRenderPipelineState(skyState)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        }
        encoder.setRenderPipelineState(litState)
        encoder.setDepthStencilState(pipeline.depth)
        encoder.setVertexBuffer(vertices, offset: 0, index: 0)
        try visibility.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { throw MapError.invalidGraph }
            if raw.count <= 4096 {
                encoder.setVertexBytes(base, length: raw.count, index: 2)
            } else {
                guard let data = device.makeBuffer(bytes: base, length: raw.count, options: .storageModeShared)
                else { throw PresentationError.unavailable }
                encoder.setVertexBuffer(data, offset: 0, index: 2)
            }
        }
        encoder.drawIndexedPrimitives(
            type: .triangle, indexCount: indexCount, indexType: .uint32,
            indexBuffer: indices, indexBufferOffset: 0)
    }

    /// Don't block the main thread if a fast drag gets ahead of the GPU.
    public func present(
        _ drawable: any CAMetalDrawable, pass: MTLRenderPassDescriptor,
        lens: Perspective, sky: SkyTheme, visibility: [UInt8]
    ) throws -> Bool {
        let gate = pipeline.inFlight
        guard gate.wait(timeout: .now()) == .success else { return false }
        do {
            guard let command = pipeline.queue.makeCommandBuffer() else { throw PresentationError.unavailable }
            try encode(pass, command: command, lens: lens, sky: sky, visibility: visibility, transparent: false)
            command.addCompletedHandler { _ in gate.signal() }
            command.present(drawable)
            command.commit()
            return true
        } catch {
            gate.signal()
            throw error
        }
    }

    public func image(
        lens: Perspective, sky: SkyTheme, visibility: [UInt8],
        transparent: Bool = false, scale: CGFloat = 1, smoothing: Bool = false
    ) throws -> CGImage {
        try Task.checkCancellation()
        guard scale > 0, (1...8192).contains(lens.size.width * scale),
            (1...8192).contains(lens.size.height * scale),
            lens.size.width * lens.size.height * scale * scale <= 24_000_000
        else { throw MapError.limitExceeded }
        let w = Int((lens.size.width * scale).rounded()), h = Int((lens.size.height * scale).rounded())
        let count = samples(for: CGSize(width: w, height: h), smoothing: smoothing)
        func target(_ format: MTLPixelFormat, _ storage: MTLStorageMode, samples: Int = 1) throws -> any MTLTexture
        {
            let descriptor = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: format, width: w, height: h, mipmapped: false)
            if samples > 1 {
                descriptor.textureType = .type2DMultisample
                descriptor.sampleCount = samples
            }
            descriptor.usage = .renderTarget
            descriptor.storageMode = storage
            guard let texture = device.makeTexture(descriptor: descriptor) else {
                throw PresentationError.unavailable
            }
            return texture
        }
        let surface = try target(.bgra8Unorm, .shared)
        let pass = MTLRenderPassDescriptor()
        if count > 1 {
            pass.colorAttachments[0].texture = try target(.bgra8Unorm, .private, samples: count)
            pass.colorAttachments[0].resolveTexture = surface
        } else {
            pass.colorAttachments[0].texture = surface
        }
        pass.depthAttachment.texture = try target(.depth32Float, .private, samples: count)
        guard let command = pipeline.queue.makeCommandBuffer() else { throw PresentationError.unavailable }
        try encode(pass, command: command, lens: lens, sky: sky, visibility: visibility, transparent: transparent)
        command.commit()
        command.waitUntilCompleted()
        guard command.status == .completed else { throw command.error ?? PresentationError.unavailable }
        let stride = w * 4
        var bytes = Data(count: stride * h)
        bytes.withUnsafeMutableBytes { raw in
            if let ptr = raw.baseAddress {
                surface.getBytes(ptr, bytesPerRow: stride, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
            }
        }
        let bits = CGBitmapInfo.byteOrder32Little.union(
            CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue))
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let pixels = CGDataProvider(data: bytes as CFData),
            let image = CGImage(
                width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: stride,
                space: space, bitmapInfo: bits, provider: pixels, decode: nil, shouldInterpolate: true,
                intent: .defaultIntent)
        else { throw MapError.invalidFile }
        return image
    }
}
