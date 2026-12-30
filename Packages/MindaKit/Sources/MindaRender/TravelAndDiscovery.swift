import Foundation
import MindaCore
import simd

extension SolidBuilder {
    func travelAndDiscovery(_ model: SpatialObject) {
        switch model {
        case .house:
            box(V3(0, -0.121, 0), V3(0.702, 0.511, 0.564), shell)
            badge(V3(0, 0.128, 0), [V2(-0.446, 0), V2(0.446, 0), V2(0, 0.351)], 0.683, coral)
            box(V3(0.219, 0.287, -0.034), V3(0.136, 0.316, 0.134), cherry)
            box(V3(-0.092, -0.186, 0.296), V3(0.157, 0.359, 0.046), teal)
            ball(V3(-0.053, -0.18, 0.327), 0.023, yellow)
            box(V3(0.17, -0.101, 0.31), V3(0.171, 0.176, 0.049), blue)
            wheel(V3(0, 0.247, 0.343), 0.061, 0.023, chalk)
        case .tower:
            post(V3(0, -0.412, 0), 0.119, 0.29, steel, top: 0.245, steps: 9)
            for i in 0..<4 {
                let r = 0.212 - Float(i) * 0.023
                post(V3(0, -0.287 + Float(i) * 0.151, 0), 0.153, r, i % 2 == 0 ? chalk : coral, top: r - 0.023)
            }
            post(V3(0, 0.245, 0), 0.047, 0.213, navy)
            post(V3(0, 0.331, 0), 0.154, 0.113, yellow, steps: 8)
            post(V3(0, 0.46, 0), 0.128, 0.165, coral, top: 0)
            for i in 0..<6 {
                let t = spoke(i, 6)
                post(V3(0.125 * cos(t), 0.341, 0.125 * sin(t)), 0.184, 0.012, navy, steps: 6)
            }
            box(V3(0, -0.278, 0.208), V3(0.091, 0.164, 0.033), steel)
        case .bridge:
            box(V3(0, -0.082, 0), V3(1.04, 0.067, 0.283), wood)
            for d: Float in [-1, 1] {
                let x = 0.327 * d
                box(V3(x, -0.321, 0), V3(0.163, 0.167, 0.36), steel)
                for z: Float in [-0.126, 0.126] {
                    box(V3(x, 0.02, z), V3(0.044, 0.69, 0.048), coral)
                    for i in 0..<3 {
                        tube(V3(x, 0.272, z), V3(x - Float(i + 1) * d * 0.1, -0.05, z), 0.009, amber, steps: 6)
                    }
                    tube(V3(x, 0.272, z), V3(x * 1.53, -0.05, z), 0.012, amber, steps: 6)
                }
                box(V3(x, 0.314, 0), V3(0.045, 0.062, 0.272), cherry)
            }
        case .windmill:
            post(V3(0, -0.17, -0.045), 0.622, 0.237, shell, top: 0.134, steps: 10)
            post(V3(0, 0.257, -0.045), 0.228, 0.208, coral, top: 0, steps: 10)
            box(V3(0, -0.361, 0.177), V3(0.093, 0.192, 0.058), wood)
            let c = V3(0, 0.091, 0.228)
            wheel(c, 0.076, 0.264, navy)
            for i in 0..<4 {
                let a = spoke(i, 4) + 0.768
                let u = V3(cos(a), sin(a), 0)
                tube(c, c + u * 0.477, 0.019, wood)
                box(c + u * 0.315 + V3(-u.y, u.x, 0) * 0.058, V3(0.307, 0.096, 0.023), yellow, roll: a)
            }
        case .boat:
            badge(
                .init(0, -0.172, 0), [V2(-0.475, 0), V2(-0.33, -0.204), V2(0.267, -0.204), V2(0.485, 0)], 0.352,
                blue)
            post(V3(-0.051, 0.145, 0), 0.681, 0.019, wood)
            badge(V3(-0.083, -0.123, 0), [V2(-0.327, 0), V2(0, 0), V2(0, 0.513)], 0.043, yellow)
            badge(V3(-0.01, -0.121, 0), [V2(0, 0), V2(0.38, 0), V2(0, 0.559)], 0.043, ice)
            badge(V3(-0.047, 0.414, 0), [V2(0, 0), V2(0.167, 0.05), V2(0, 0.104)], 0.036, coral)
            for i in 0..<3 { wheel(V3((Float(i) - 1) * 0.185, -0.261, 0.18), 0.036, 0.036, chalk) }
        case .plane:
            orb(.zero, V3(0.569, 0.099, 0.108), 0xBBCEDA, steps: 24, roll: 0.174)
            box(V3(-0.031, 0.007, 0), V3(0.194, 0.05, 1.025), blue)
            box(V3(-0.411, -0.068, 0), V3(0.134, 0.051, 0.388), coral)
            badge(
                V3(-0.387, -0.09, 0), [V2(-0.077, 0), V2(0.068, 0), V2(-0.07, 0.233), V2(-0.177, 0.246)], 0.045,
                coral)
            for d: Float in [-1, 1] {
                tube(V3(-0.037, -0.062, 0.299 * d), V3(0.141, -0.06, 0.299 * d), 0.061, navy)
                for i in 0..<5 {
                    let x = Float(i - 2) * 0.111 + 0.065
                    wheel(V3(x, 0.033 + x * 0.174, 0.097 * d), 0.024, 0.019, teal, steps: 9)
                }
            }
        case .train:
            box(V3(0, -0.228, 0), V3(0.843, 0.098, 0.332), navy)
            box(V3(-0.223, 0.059, 0), V3(0.357, 0.49, 0.379), coral)
            box(V3(-0.214, 0.313, 0), V3(0.45, 0.074, 0.46), cherry)
            box(V3(-0.223, 0.144, 0.194), V3(0.223, 0.187, 0.054), ice)
            tube(V3(-0.072, -0.041, 0), V3(0.365, -0.041, 0), 0.165, teal)
            tube(V3(0.359, -0.041, 0), V3(0.421, -0.041, 0), 0.128, yellow)
            post(V3(0.245, 0.184, 0), 0.187, 0.065, steel, top: 0.097)
            for d: Float in [-1, 1] {
                for i in 0..<3 {
                    let x = Float(i - 1) * 0.282
                    wheel(V3(x, -0.281, 0.174 * d), 0.133, 0.078, navy)
                    wheel(V3(x, -0.281, 0.205 * d), 0.079, 0.041, yellow)
                }
            }
        case .balloon:
            for i in 0..<10 {
                let a = spoke(i, 10)
                let pos = V3(0.186 * cos(a), 0.176, 0.186 * sin(a))
                orb(pos, V3(0.164, 0.307, 0.164), i % 2 == 1 ? coral : yellow)
            }
            post(V3(0, -0.112, 0), 0.226, 0.085, amber, top: 0.258)
            for x: Float in [-0.089, 0.089] { post(V3(x, -0.296, 0), 0.205, 0.012, bark) }
            box(V3(0, -0.415, 0), V3(0.229, 0.164, 0.195), wood)
            box(V3(0, -0.352, 0), V3(0.245, 0.047, 0.209), amber)
        case .compass:
            ring(V3(0, 0.414, 0), radius: 0.078, width: 0.026, ink: amber)
            wheel(.zero, 0.405, 0.138, amber, steps: 32)
            wheel(V3(0, 0, 0.078), 0.36, 0.055, navy, steps: 32)
            badge(V3(0, 0, 0.121), radial(8, 0.326, 0.12), 0.033, silver)
            let a = V2(0.139, 0.302), b = V2(0.079, -0.036)
            badge(V3(0, 0, 0.16), [-b, b, a], 0.04, coral)
            badge(V3(0, 0, 0.16), [b, -b, -a], 0.04, chalk)
            wheel(V3(0, 0, 0.18), 0.047, 0.035, yellow)
        case .tent:
            badge(V3(0, -0.312, 0), [V2(-0.475, 0), V2(0.475, 0), V2(0, 0.69)], 0.578, amber)
            badge(V3(0, -0.312, 0.306), [V2(-0.254, 0), V2(0.254, 0), V2(0, 0.51)], 0.042, navy)
            for d: Float in [-1, 1] { tube(V3(d * 0.468, -0.341, 0.32), V3(-0.047 * d, 0.457, 0.32), 0.025, bark) }
            tube(V3(0, 0.38, -0.383), V3(0, 0.38, 0.382), 0.03, wood)
            box(V3(0, -0.344, 0), V3(1.03, 0.05, 0.713), teal)
        case .campfire:
            for d: Float in [-1, 1] {
                tube(V3(-0.331, -0.316, 0.314 * d), V3(0.331, -0.289, -0.314 * d), 0.089, wood)
                tube(V3(-0.344, -0.316, 0.329 * d), V3(-0.331, -0.314, 0.314 * d), 0.06, shell)
            }
            for i in 0..<7 {
                let a = spoke(i, 7)
                let v = V3(0.151 * cos(a), 0, 0.151 * sin(a))
                tube(
                    v + V3(0, -0.182, 0), v * 1.47 + V3(0, 0.254 + 0.128 * sin(4 * a), 0), 0.128,
                    i % 2 == 0 ? coral : amber, end: 0)
            }
            post(V3(0, 0.193, 0), 0.676, 0.212, yellow, top: 0)
            orb(V3(0, -0.015, 0.187), V3(0.093, 0.156, 0.107), yellow)
        case .telescope:
            let c = V3(0, 0.175, 0)
            for i in 0..<3 {
                let a = spoke(i, 3)
                tube(c, V3(0.347 * cos(a), -0.439, 0.347 * sin(a)), 0.026, wood)
            }
            let n = V3(0.817, 0.419, 0.36)
            tube(c - n * 0.491, c - n * 0.27, 0.068, navy)
            tube(c - n * 0.291, c + n * 0.389, 0.119, amber, end: 0.164)
            tube(c + n * 0.36, c + n * 0.48, 0.175, navy)
            tube(c + n * 0.467, c + n * 0.491, 0.144, ice)
            wheel(c + V3(0, -0.086, 0.105), 0.086, 0.082, steel)
        case .planet:
            ball(.zero, 0.302, lilac, steps: 24)
            let axis = V3(-0.37, 1, 0.12)
            ring(.zero, axis: axis, radius: 0.43, width: 0.045, ink: yellow)
            ring(.zero, axis: axis, radius: 0.511, width: 0.013, ink: shell)
            ring(V3(-0.032, 0.096, 0.011), axis: axis, radius: 0.278, width: 0.022, ink: rose)
            ball(V3(-0.319, 0.287, -0.021), 0.073, blue)
        case .star:
            badge(.zero, radial(5, 0.517, 0.253), 0.167, amber)
            badge(V3(0, 0, 0.094), radial(5, 0.447, 0.222), 0.083, yellow)
            badge(V3(0, 0, 0.147), radial(5, 0.258, 0.13), 0.047, shell)
        case .moon:
            ball(V3(-0.042, -0.05, 0), 0.371, shell, steps: 28)
            for (point, r) in [
                (V3(-0.189, 0.123, 0.276), 0.08 as Float), (V3(0.126, -0.181, 0.292), 0.069),
                (V3(-0.113, -0.201, 0.32), 0.039), (V3(0.129, 0.126, 0.271), 0.046),
            ] {
                ball(point, r, 0xC8AE85, steps: 11)
            }
            badge(V3(0.29, 0.31, 0.27), radial(4, 0.162, 0.062), 0.058, yellow)
        case .crystal:
            for i in 0..<3 {
                let d = Float(i - 1)
                let p = V3(d * 0.111, -0.398, abs(d) * 0.019), q = V3(d * 0.268, 0.224 - abs(d) * 0.232, 0)
                let v = simd_normalize(q - p)
                let r: Float = i == 1 ? 0.167 : 0.137
                tube(p, q, r, [teal, lilac, blue][i], steps: 6)
                tube(q, q + v * (i == 1 ? 0.271 : 0.193), r, [sea, rose, ice][i], end: 0, steps: 6)
            }
        default: break
        }
    }
}
