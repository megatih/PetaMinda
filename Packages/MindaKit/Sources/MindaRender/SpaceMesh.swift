import Foundation
import MindaCore
import MindaGeometry
import simd

typealias V3 = SIMD3<Float>
typealias V2 = SIMD2<Float>
typealias Ink = UInt32

struct SolidVertex {
    var position: SIMD4<Float>
    var normal: SIMD4<Float>
    var color: SIMD4<Float>
}

func spaceInk(_ source: String) -> Ink {
    UInt32(source.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16) ?? 0x39465B
}
func spaceRGB(_ value: Ink) -> V3 {
    V3(Float((value >> 16) & 255), Float((value >> 8) & 255), Float(value & 255)) / 255
}

struct SpaceMesh {
    var vertices = [SolidVertex]()
    var indices = [UInt32]()
    init() {}
    init(_ map: MindMap, layout: SpaceLayout) throws {
        let builder = SolidBuilder()
        let count = layout.nodes.count
        guard count <= 60_000 else { throw MapError.limitExceeded }
        let sides = count > 4000 ? 4 : count > 600 ? 6 : 12
        for rail in layout.rails {
            if builder.mesh.vertices.count > 2_800_000 { throw MapError.limitExceeded }
            builder.owner = rail.to
            builder.other = rail.isLink ? rail.from : rail.to
            builder.spine(rail, sides: sides)
        }
        let segments = count > 4000 ? 5 : count > 600 ? 8 : 16
        var illustrated = 0
        for (index, node) in layout.nodes.enumerated() {
            if index % 64 == 0 { try Task.checkCancellation() }
            guard builder.mesh.vertices.count <= 2_800_000 else { throw MapError.limitExceeded }
            builder.owner = index
            builder.other = index
            let idea = map.ideas[node.slot]
            let ink = spaceInk(idea.style.ink)
            let r = node.radius
            let n = node.depth == 0 ? 32 : segments
            let center = node.center
            builder.orb(center, V3(r, r * 0.84, r), ink, steps: n)
            if node.depth < 2 || node.model != nil {
                builder.orb(center + V3(0, r * 0.32, 0), V3(r * 0.70, r * 0.6, r * 0.7), 0xF1FAFF, steps: n)
            }
            if let model = node.model {
                illustrated += 1
                let scale = node.modelSize
                guard illustrated <= 2048 else { throw MapError.limitExceeded }
                builder.tube(center, node.objectCenter, scale * 0.024, ink, steps: 8)
                builder.origin = node.objectCenter
                builder.size = scale
                builder.basis = simd_float3x3(simd_quatf(angle: idea.spatial.yaw * .pi / 180, axis: V3(0, 1, 0)))
                builder.illustrate(model)
                builder.origin = .zero
                builder.size = 1
                builder.basis = matrix_identity_float3x3
            }
        }
        self = builder.mesh
    }
}

/// Build indexed geometry once per scene revision. W carries an idea index
/// so a single vertex buffer also serves partial slides and selections.
final class SolidBuilder {
    var mesh = SpaceMesh()
    var origin = V3.zero
    var basis = matrix_identity_float3x3
    var size: Float = 1
    var owner = 0
    var other = 0
    var start: UInt32 { UInt32(mesh.vertices.count) }
    func vertex(_ at: V3, _ normal: V3, _ ink: Ink) {
        mesh.vertices.append(
            SolidVertex(
                position: SIMD4(origin + (basis * at) * size, Float(owner)),
                normal: SIMD4(basis * normal, Float(other)), color: SIMD4(spaceRGB(ink), 1)))
    }
    func triangle(_ a: UInt32, _ b: UInt32, _ c: UInt32) {
        mesh.indices.append(a); mesh.indices.append(b); mesh.indices.append(c)
    }
    func quad(_ a: UInt32, _ b: UInt32, _ c: UInt32, _ d: UInt32) {
        triangle(a, b, c); triangle(a, c, d)
    }

    func normalPlane(_ axis: V3) -> (V3, V3) {
        let cross = simd_cross(axis, abs(axis.y) < 0.8 ? V3(0, 1, 0) : V3(0, 0, 1))
        let u = simd_normalize(cross)
        return (u, simd_cross(axis, u))
    }
    func spine(_ rail: SpaceRail, sides: Int) {
        let path = rail.path
        let color = spaceInk(rail.ink)
        var last: Int?
        var right: V3?
        let lastIndex = path.count - 1
        for (i, p) in path.enumerated() {
            let direction = path[min(lastIndex, i + 1)] - path[max(0, i - 1)]
            guard simd_length_squared(direction) > 0.00001 else { continue }
            let axis = simd_normalize(direction)
            var u = normalPlane(axis).0
            if let prev = right {
                let projected = prev - simd_dot(axis, prev) * axis
                if simd_length_squared(projected) > 0.00001 { u = simd_normalize(projected) }
            }
            right = u
            let v = simd_cross(axis, u)
            let r = rail.start + (rail.end - rail.start) * Float(i) / Float(lastIndex)
            let ring = mesh.vertices.count
            for j in 0..<sides {
                let angle = Float(j) * 2 * .pi / Float(sides)
                let n = u * cos(angle) + v * sin(angle)
                vertex(p + n * r, n, color)
                if let last {
                    let k = (j + 1) % sides
                    quad(UInt32(last + j), UInt32(last + k), UInt32(ring + k), UInt32(ring + j))
                }
            }
            last = ring
        }
    }
}
