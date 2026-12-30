import Foundation
import simd

extension SolidBuilder {
    func ball(_ p: V3, _ radius: Float, _ ink: Ink, steps: Int = 14) {
        orb(p, V3(repeating: radius), ink, steps: steps)
    }
    func orb(_ p: V3, _ radii: V3, _ ink: Ink, steps: Int = 16, roll: Float = 0) {
        let base = start
        let bands = max(3, (steps + 1) / 2)
        let spin = simd_quatf(angle: roll, axis: V3(0, 0, 1))
        for i in 0...bands {
            let t = Float(i) * Float.pi / Float(bands)
            let s = sin(t)
            for j in 0..<steps {
                let a = Float(j) * 2 * Float.pi / Float(steps)
                let unit = V3(s * cos(a), cos(t), s * sin(a))
                let n = simd_normalize(unit / radii)
                vertex(p + spin.act(radii * unit), spin.act(n), ink)
                guard i > 0 else { continue }
                let u = base + UInt32((i - 1) * steps + j)
                let v = base + UInt32((i - 1) * steps + (j + 1) % steps)
                let step = UInt32(steps)
                if i > 1 { triangle(u, v, v + step) }
                if i < bands { triangle(u, v + step, u + step) }
            }
        }
    }

    func tube(_ a: V3, _ b: V3, _ r: Float, _ ink: Ink, end: Float? = nil, steps: Int = 14) {
        let length = simd_length(b - a)
        guard length > 0.000001 else { return }
        let axis = (b - a) / length
        let (u, v) = normalPlane(axis)
        let r2 = end ?? r
        let taper = (r - r2) / length
        let base = start
        vertex(a, -axis, ink)
        vertex(b, axis, ink)
        for i in 0..<steps {
            let f = Float(i) * 2 * .pi / Float(steps)
            let delta = u * cos(f) + v * sin(f)
            let n = simd_normalize(delta + axis * taper)
            let first = a + delta * r, second = b + delta * r2
            vertex(first, n, ink); vertex(second, n, ink)
            vertex(first, -axis, ink); vertex(second, axis, ink)
            let j = base + 2 + UInt32(4 * i), k = base + 2 + UInt32(4 * ((i + 1) % steps))
            if r2 > 0 {
                quad(j, k, k + 1, j + 1)
                triangle(base + 1, j + 3, k + 3)
            } else {
                triangle(j, k, j + 1)
            }
            triangle(base, k + 2, j + 2)
        }
    }
    func post(_ center: V3, _ height: Float, _ radius: Float, _ color: Ink, top: Float? = nil, steps: Int = 16) {
        let h = V3(0, height / 2, 0)
        tube(center - h, center + h, radius, color, end: top, steps: steps)
    }
    func wheel(_ center: V3, _ radius: Float, _ depth: Float, _ color: Ink, steps: Int = 24) {
        let z = V3(0, 0, depth / 2)
        tube(center - z, center + z, radius, color, steps: steps)
    }

    func ring(
        _ p: V3, axis raw: V3 = V3(0, 0, 1), radius: Float, width: Float, ink: Ink,
        startAngle: Float = 0, span: Float = Float.pi * 2, steps: Int = 32
    ) {
        let axis = simd_normalize(raw)
        let (u, v) = normalPlane(axis)
        let base = start
        let sides = 7
        for i in 0...steps {
            let angle = startAngle + span * Float(i) / Float(steps)
            let along = u * cos(angle) + v * sin(angle)
            let origin = p + along * radius
            for j in 0..<sides {
                let f = Float(j) * 2 * .pi / Float(sides)
                let n = along * cos(f) + axis * sin(f)
                vertex(origin + n * width, n, ink)
                if i > 0 {
                    let a = base + UInt32((i - 1) * sides + j)
                    let b = base + UInt32((i - 1) * sides + (j + 1) % sides)
                    quad(a, b, b + UInt32(sides), a + UInt32(sides))
                }
            }
        }
    }

    /// Small bevels keep the edge of a box readable when it faces the camera.
    func box(_ p: V3, _ dimensions: V3, _ ink: Ink, roll: Float = 0, yaw: Float = 0) {
        let rotation = simd_quatf(angle: yaw, axis: V3(0, 1, 0)) * simd_quatf(angle: roll, axis: V3(0, 0, 1))
        let half = dimensions * 0.5
        let bevel = min(0.025, half.min() * 0.25)
        let inner = half - bevel
        func face(_ corners: [V3], normal: V3) {
            let n = rotation.act(simd_normalize(normal))
            let first = start
            for c in corners { vertex(p + rotation.act(c), n, ink) }
            triangle(first, first + 1, first + 2)
            if corners.count == 4 { triangle(first, first + 2, first + 3) }
        }
        let axes = [V3(1, 0, 0), V3(0, 1, 0), V3(0, 0, 1)]
        for i in 0..<3 {
            let a = axes[i], b = axes[(i + 1) % 3], c = axes[(i + 2) % 3]
            let dx = b * inner, dy = c * inner
            for t: Float in [-1, 1] {
                let f = a * t
                let z = f * half
                face([z - dx - dy, z + dx - dy, z + dx + dy, z - dx + dy], normal: f)
                for s: Float in [-1, 1] {
                    let g = b * s
                    let e = f * half + g * inner, k = f * inner + g * half
                    face([e - dy, e + dy, k + dy, k - dy], normal: f + g)
                    if i == 0 {
                        for q: Float in [-1, 1] {
                            let h = c * q
                            face(
                                [e + h * inner, k + h * inner, f * inner + g * inner + h * half], normal: f + g + h
                            )
                        }
                    }
                }
            }
        }
    }

    /// Extrude a counterclockwise, star-convex face about its own center.
    func badge(_ p: V3, _ profile: [V2], _ depth: Float, _ color: Ink) {
        let half = V3(0, 0, depth * 0.5)
        let up = V3(0, 0, 1)
        let average = profile.reduce(V2.zero, +) / Float(profile.count)
        let center = p + V3(average, 0)
        for i in profile.indices {
            let a = p + V3(profile[i], 0), b = p + V3(profile[(i + 1) % profile.count], 0)
            guard simd_distance_squared(a, b) > 1e-10 else { continue }
            let n = simd_normalize(simd_cross(b - a, up))
            let k = start
            vertex(a + half, up, color); vertex(b + half, up, color); vertex(center + half, up, color)
            vertex(a - half, -up, color); vertex(b - half, -up, color); vertex(center - half, -up, color)
            vertex(a + half, n, color); vertex(b + half, n, color); vertex(b - half, n, color);
            vertex(a - half, n, color)
            triangle(k, k + 1, k + 2); triangle(k + 3, k + 5, k + 4)
            quad(k + 6, k + 7, k + 8, k + 9)
        }
    }
}
