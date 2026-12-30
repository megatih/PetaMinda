import Foundation
import MindaCore
import simd

extension SolidBuilder {
    func natureAndStudy(_ model: SpatialObject) {
        switch model {
        case .sprout:
            post(V3(0, -0.30, 0), 0.35, 0.19, coral, top: 0.27)
            post(V3(0, -0.15, 0), 0.09, 0.29, amber)
            post(V3(0, -0.10, 0), 0.025, 0.238, bark)
            tube(V3(0, -0.1, 0), V3(0, 0.30, 0), 0.028, teal, end: 0.016)
            orb(V3(0.17, 0.27, 0), V3(0.26, 0.12, 0.085), leaf, roll: 0.58)
            orb(V3(-0.17, 0.15, 0), V3(0.235, 0.098, 0.10), lime, roll: -0.55)
            tube(V3(0, 0.14, 0.07), V3(0.28, 0.34, 0.07), 0.013, teal, end: 0.006)
        case .tree:
            post(V3(0, -0.19, 0), 0.56, 0.092, wood, top: 0.044, steps: 9)
            for d: Float in [-1, 1] {
                tube(V3(0, -0.18, 0), V3(0.24 * d, 0.09, -0.06), 0.038, bark, end: 0.019)
                ball(V3(0.20 * d, 0.11, 0.03 * d), 0.239, d > 0 ? leaf : teal)
            }
            ball(V3(-0.04, 0.29, -0.02), 0.258, lime)
            ball(V3(0, 0.14, 0.19), 0.188, leaf)
            for p in [V3(-0.155, 0.19, 0.27), V3(0.07, 0.33, 0.21), V3(0.23, 0.055, 0.263)] {
                ball(p, 0.045, coral)
            }
        case .pine:
            post(V3(0, -0.35, 0), 0.28, 0.079, wood)
            for i in 0..<3 {
                let y = Float(i) * 0.225
                post(
                    V3(0, y - 0.088, 0), 0.42, 0.395 - 0.076 * Float(i), [teal, leaf, lime][i], top: 0, steps: 11)
            }
            post(V3(0, 0.48, 0), 0.19, 0.123, ice, top: 0, steps: 11)
        case .flower:
            tube(V3(0, -0.48, 0), V3(0, 0.15, 0), 0.037, teal, end: 0.021)
            orb(V3(0.13, -0.24, 0), V3(0.197, 0.073, 0.057), leaf, roll: 0.64)
            for i in 0..<8 {
                let a = spoke(i, 8)
                orb(
                    V3(cos(a) * 0.238, 0.127 + sin(a) * 0.238, 0), V3(0.158, 0.09, 0.078),
                    i.isMultiple(of: 2) ? coral : rose, steps: 12, roll: a)
            }
            ball(V3(0, 0.127, 0.058), 0.16, yellow)
            for i in 0..<5 {
                let a = spoke(i, 5)
                ball(V3(0.078 * cos(a), 0.127 + 0.078 * sin(a), 0.197), 0.02, amber, steps: 8)
            }
        case .cactus:
            post(V3(0, -0.374, 0), 0.23, 0.185, wood, top: 0.241)
            post(V3(0, -0.264, 0), 0.07, 0.26, amber)
            post(V3(0, 0.075, 0), 0.65, 0.11, teal)
            ball(V3(0, 0.4, 0), 0.11, teal)
            for d: Float in [-1, 1] {
                let y: Float = d < 0 ? 0.012 : 0.105
                tube(V3(0, y, 0), V3(d * 0.257, y, 0), 0.069, leaf)
                post(V3(d * 0.257, y + 0.11, 0), 0.22, 0.071, leaf)
                ball(V3(d * 0.257, y, 0), 0.071, leaf)
                ball(V3(d * 0.257, y + 0.22, 0), 0.071, leaf)
            }
            ball(V3(-0.235, 0.322, 0), 0.083, rose)
            for i in 0..<4 {
                ball(V3(i % 2 == 0 ? -0.03 : 0.032, -0.16 + Float(i) * 0.16, 0.11), 0.017, shell, steps: 7)
            }
        case .mountain:
            for (x, h, z, r, tone) in [
                (-0.115 as Float, 0.88 as Float, -0.075 as Float, 0.438 as Float, steel),
                (0.235, 0.57, 0.06, 0.325, teal),
            ] {
                post(V3(x, -0.39 + h * 0.5, z), h, r, tone, top: 0, steps: 7)
                post(V3(x, -0.39 + h * 0.845, z), h * 0.32, r * 0.33, ice, top: 0, steps: 7)
            }
            ball(V3(0.28, 0.30, -0.22), 0.138, yellow)
        case .mushroom:
            post(V3(0, -0.19, 0), 0.53, 0.128, shell, top: 0.085)
            orb(V3(0, -0.374, 0), V3(0.145, 0.11, 0.145), shell)
            orb(V3(0, 0.122, 0), V3(0.418, 0.305, 0.418), coral)
            orb(V3(0, 0.015, 0), V3(0.418, 0.123, 0.418), cherry)
            for i in 0..<9 {
                let a = spoke(i, 9)
                let r: Float = i.isMultiple(of: 2) ? 0.317 : 0.235
                ball(V3(r * cos(a), r > 0.3 ? 0.296 : 0.36, r * sin(a)), 0.07, chalk, steps: 10)
            }
            ball(V3(0, 0.402, 0), 0.069, chalk)
        case .cloud:
            ball(V3(0.22, 0.215, -0.20), 0.214, yellow)
            orb(V3(0, -0.02, 0), V3(0.48, 0.16, 0.235), ice)
            for (p, r) in [
                (V3(-0.26, 0.052, 0.02), 0.18 as Float), (V3(-0.053, 0.134, -0.02), 0.25),
                (V3(0.194, 0.076, 0.034), 0.187), (V3(0.314, 0.006, 0.043), 0.135),
            ] { ball(p, r, 0xD7E3ED) }
            for i in 0..<3 {
                let x = Float(i - 1) * 0.222
                orb(V3(x, i == 1 ? -0.394 : -0.294, 0), V3(0.043, 0.094, 0.043), blue, roll: -0.24)
            }
        case .book:
            for d: Float in [-1, 1] {
                box(V3(0.23 * d, -0.015, -0.062), V3(0.476, 0.695, 0.087), indigo, yaw: 0.21 * d)
                box(V3(0.216 * d, 0, 0.014), V3(0.413, 0.611, 0.115), shell, yaw: 0.21 * d)
                for i in 0..<4 {
                    box(
                        V3(0.215 * d, 0.191 - Float(i) * 0.106, 0.075), V3(i == 3 ? 0.191 : 0.293, 0.025, 0.012),
                        steel, yaw: 0.21 * d)
                }
            }
            box(V3(-0.034, -0.256, 0.15), V3(0.074, 0.306, 0.02), coral)
        case .pencil:
            let n = simd_normalize(V3(0.40, 0.85, 0))
            tube(-n * 0.5, -n * 0.365, 0.098, coral)
            tube(-n * 0.38, -n * 0.28, 0.106, silver)
            tube(-n * 0.28, n * 0.3, 0.102, yellow, steps: 6)
            tube(n * 0.3, n * 0.48, 0.102, shell, end: 0.011, steps: 6)
            tube(n * 0.43, n * 0.51, 0.041, navy, end: 0)
        case .diploma:
            let n = simd_normalize(V3(0.78, 0.28, 0))
            tube(-n * 0.48, n * 0.48, 0.16, shell, steps: 24)
            tube(-n * 0.49, n * 0.49, 0.109, chalk, steps: 20)
            tube(-n * 0.5, n * 0.50, 0.045, wood)
            tube(-n * 0.093, n * 0.093, 0.167, coral, steps: 24)
            for d: Float in [-1, 1] {
                box(V3(0.094 * d, -0.209, 0.17), V3(0.095, 0.36, 0.045), cherry, roll: 0.39 * d)
            }
            wheel(V3(0, -0.07, 0.194), 0.134, 0.065, yellow, steps: 12)
            wheel(V3(0, -0.07, 0.238), 0.075, 0.028, amber)
        case .cap:
            post(V3(0, 0.019, 0), 0.298, 0.282, indigo, top: 0.25)
            box(V3(0, 0.19, 0), V3(0.747, 0.052, 0.747), navy, yaw: 0.638)
            ball(V3(0, 0.24, 0), 0.047, yellow)
            tube(V3(0, 0.24, 0), V3(0.373, 0.213, 0.065), 0.016, yellow)
            tube(V3(0.373, 0.213, 0.065), V3(0.406, -0.07, 0.11), 0.016, yellow)
            post(V3(0.406, -0.18, 0.11), 0.202, 0.064, amber, top: 0.02)
        case .globe:
            post(V3(0, -0.41, 0), 0.079, 0.243, navy, top: 0.211)
            post(V3(0, -0.32, 0), 0.19, 0.047, steel)
            let c = V3(0, 0.074, 0)
            ring(c, radius: 0.389, width: 0.022, ink: yellow)
            ball(c, 0.334, blue, steps: 24)
            orb(c + V3(-0.129, 0.08, 0.236), V3(0.146, 0.20, 0.075), leaf, roll: -0.37)
            orb(c + V3(0.164, -0.084, 0.226), V3(0.108, 0.165, 0.077), lime, roll: 0.41)
            orb(c + V3(0.079, 0.161, 0.257), V3(0.065, 0.056, 0.056), lime)
            ring(c, axis: V3(0.32, 1, 0), radius: 0.338, width: 0.009, ink: ice)
        case .microscope:
            box(V3(0, -0.394, 0), V3(0.616, 0.107, 0.432), navy)
            tube(V3(0.142, -0.36, 0), V3(0.272, 0.126, 0), 0.076, blue)
            tube(V3(0.272, 0.126, 0), V3(-0.037, 0.26, 0), 0.074, blue)
            box(V3(-0.099, -0.147, 0), V3(0.463, 0.044, 0.32), steel)
            let axis = V3(0.423, 0.906, 0)
            let c = V3(-0.069, 0.186, 0)
            tube(c - axis * 0.186, c + axis * 0.222, 0.095, chalk)
            tube(c - axis * 0.25, c - axis * 0.187, 0.063, navy)
            tube(c + axis * 0.222, c + axis * 0.31, 0.093, navy)
            wheel(V3(0.213, 0.012, 0.098), 0.085, 0.126, yellow)
            post(V3(-0.176, -0.1, 0), 0.038, 0.057, sea)
        case .rocket:
            post(V3(0, 0.035, 0), 0.55, 0.172, chalk, top: 0.168)
            post(V3(0, 0.407, 0), 0.247, 0.175, coral, top: 0)
            post(V3(0, -0.256, 0), 0.103, 0.135, navy)
            post(V3(0, -0.403, 0), 0.228, 0.006, amber, top: 0.094)
            wheel(V3(0, 0.098, 0.164), 0.105, 0.045, navy)
            wheel(V3(0, 0.098, 0.192), 0.074, 0.028, sea)
            for d: Float in [-1, 1] {
                box(V3(0.213 * d, -0.182, 0), V3(0.12, 0.344, 0.12), coral, roll: d * 0.508)
            }
        case .atom:
            for i in 0..<3 {
                let a = spoke(i, 3)
                let n = V3(cos(a), sin(a), 0.452)
                ring(.zero, axis: n, radius: 0.44, width: 0.017, ink: [sea, blue, indigo][i])
                ball(V3(sin(a) * 0.44, -cos(a) * 0.44, 0), 0.065, yellow)
                ball(V3(cos(a) * 0.082, sin(a) * 0.082, 0), 0.091, i == 1 ? amber : coral)
            }
        default: break
        }
    }
}
