import Foundation
import MindaCore
import simd

extension SolidBuilder {
    func toolsAndOffice(_ model: SpatialObject) {
        switch model {
        case .gear:
            ring(.zero, radius: 0.273, width: 0.084, ink: blue, steps: 36)
            for i in 0..<10 {
                let angle = spoke(i, 10)
                box(V3(cos(angle), sin(angle), 0) * 0.364, V3(0.174, 0.105, 0.138), teal, roll: angle)
            }
            ring(.zero, radius: 0.178, width: 0.048, ink: ice)
        case .camera:
            box(V3(0, -0.044, 0), V3(0.868, 0.488, 0.246), navy)
            box(V3(0, 0.166, 0), V3(0.869, 0.125, 0.254), silver)
            box(V3(0.047, 0.242, -0.02), V3(0.286, 0.123, 0.177), steel)
            post(V3(-0.276, 0.243, 0), 0.054, 0.062, coral)
            let c = V3(0.032, -0.036, 0.182)
            wheel(c, 0.241, 0.177, steel)
            wheel(c + V3(0, 0, 0.087), 0.194, 0.067, navy)
            wheel(c + V3(0, 0, 0.133), 0.147, 0.032, teal)
            ball(c + V3(-0.04, 0.053, 0.142), 0.045, ice)
            box(V3(0.315, 0.144, 0.135), V3(0.112, 0.067, 0.03), shell)
        case .monitor:
            post(V3(0, -0.375, 0), 0.055, 0.238, steel)
            box(V3(0, -0.239, 0), V3(0.142, 0.284, 0.083), silver)
            box(V3(0, 0.089, 0), V3(0.945, 0.609, 0.102), navy)
            box(V3(0, 0.102, 0.058), V3(0.86, 0.493, 0.021), blue)
            box(V3(-0.056, 0.13, 0.076), V3(0.572, 0.317, 0.017), ice)
            box(V3(-0.056, 0.25, 0.087), V3(0.572, 0.075, 0.018), teal)
            for i in 0..<3 { box(V3(-0.086, 0.162 - Float(i) * 0.066, 0.09), V3(0.41, 0.025, 0.011), chalk) }
            badge(
                V3(0.222, -0.023, 0.104),
                [V2(-0.074, 0.105), V2(-0.01, -0.093), V2(0.047, -0.016), V2(0.13, 0.016)], 0.031, yellow)
        case .speaker:
            box(V3.zero, V3(0.596, 0.846, 0.392), wood)
            box(V3(0, 0, 0.194), V3(0.527, 0.771, 0.036), navy)
            for (y, r) in [(0.207 as Float, 0.114 as Float), (-0.132, 0.20)] {
                wheel(V3(0, y, 0.23), r, 0.059, steel)
                ring(V3(0, y, 0.257), radius: r * 0.79, width: 0.02, ink: amber)
                orb(V3(0, y, 0.26), V3(r * 0.47, r * 0.47, r * 0.241), silver)
            }
        case .bulb:
            orb(V3(0, 0.162, 0), V3(0.318, 0.337, 0.318), yellow, steps: 24)
            post(V3(0, -0.112, 0), 0.258, 0.126, amber, top: 0.27)
            post(V3(0, -0.34, 0), 0.222, 0.114, steel, top: 0.143)
            for i in 0..<3 { post(V3(0, -0.259 - 0.063 * Float(i), 0), 0.031, 0.149, silver) }
            ball(V3(0, -0.45, 0), 0.062, navy)
            orb(V3(-0.149, 0.31, 0.202), V3(0.046, 0.094, 0.071), shell, roll: -0.49)
        case .hammer:
            let n = V3(0.515, 0.857, 0)
            tube(-n * 0.54, n * 0.311, 0.079, wood, end: 0.069, steps: 10)
            tube(-n * 0.55, -n * 0.219, 0.097, coral)
            for i in 0..<3 {
                let c = -n * (0.263 + Float(i) * 0.111); tube(c - n * 0.01, c + n * 0.01, 0.10, cherry)
            }
            box(n * 0.288, V3(0.68, 0.211, 0.227), steel, roll: -0.541)
            box(n * 0.288 + V3(-0.275, 0.161, 0), V3(0.153, 0.259, 0.26), silver, roll: -0.541)
        case .brush:
            let n = V3(-0.351, 0.936, 0)
            tube(-n * 0.50, n * 0.067, 0.09, indigo, end: 0.065, steps: 12)
            ball(-n * 0.50, 0.09, lilac)
            box(n * 0.122, V3(0.359, 0.18, 0.149), silver, roll: 0.361)
            for i in 0..<7 {
                let x = (Float(i) - 3) * 0.046
                let offset = V3(0.936 * x, 0.351 * x, 0)
                tube(n * 0.193 + offset, n * 0.41 + offset, 0.049, shell, steps: 8)
                tube(
                    n * (0.33 + 0.014 * Float(i % 3)) + offset, n * (0.479 + 0.013 * Float(i % 2)) + offset, 0.052,
                    sea, steps: 8)
            }
        case .palette:
            orb(.zero, V3(0.503, 0.372, 0.065), shell, steps: 26, roll: 0.31)
            wheel(V3(0.236, -0.072, 0.05), 0.079, 0.04, bark)
            for (i, color) in [coral, yellow, leaf, sea, blue, indigo].enumerated() {
                let a = Float(i) * 0.804 + 0.382
                orb(V3(0.34 * cos(a), 0.248 * sin(a) + 0.05 * cos(a), 0.059), V3(0.08, 0.075, 0.055), color)
            }
            tube(V3(-0.168, -0.432, 0.126), V3(0.412, 0.369, 0.135), 0.029, wood)
            tube(V3(0.285, 0.188, 0.135), V3(0.45, 0.415, 0.135), 0.056, rose, end: 0)
        case .briefcase:
            box(.zero, V3(0.858, 0.593, 0.254), wood)
            box(V3(0, 0.11, 0.134), V3(0.873, 0.317, 0.05), bark)
            for d: Float in [-1, 1] {
                box(V3(0.127 * d, 0.355, 0), V3(0.047, 0.164, 0.086), bark)
                box(V3(0.256 * d, 0, 0.165), V3(0.072, 0.584, 0.046), amber)
                box(V3(0.256 * d, -0.01, 0.188), V3(0.132, 0.127, 0.035), yellow)
            }
            box(V3(0, 0.412, 0), V3(0.285, 0.052, 0.086), bark)
        case .flag:
            post(V3(-0.26, -0.44, 0), 0.072, 0.169, navy, top: 0.118)
            post(V3(-0.26, 0, 0), 0.936, 0.023, steel)
            ball(V3(-0.26, 0.48, 0), 0.049, yellow)
            for i in 0..<14 {
                let x = Float(i) * 0.046
                let t = x * 9.7
                box(
                    V3(x - 0.217, 0.228 + 0.033 * sin(t), sin(t) * 0.069), V3(0.058, 0.334, 0.034),
                    i > 9 ? amber : coral, yaw: -0.56 * cos(t))
            }
        case .calendar:
            box(.zero, V3(0.802, 0.719, 0.124), chalk)
            box(V3(0, 0.251, 0.012), V3(0.81, 0.22, 0.147), coral)
            for d: Float in [-1, 1] {
                ring(V3(0.226 * d, 0.352, 0), axis: V3(1, 0, 0), radius: 0.109, width: 0.022, ink: navy)
            }
            for i in 0..<12 {
                let x = (Float(i % 4) - 1.5) * 0.17, y = 0.025 - Float(i / 4) * 0.138
                box(V3(x, y, 0.07), V3(0.118, 0.093, 0.039), i == 5 ? amber : i % 4 == 3 ? rose : silver)
            }
        case .chart:
            box(V3(0, -0.375, 0), V3(0.951, 0.063, 0.386), navy)
            for i in 0..<4 {
                let h: [Float] = [0.348, 0.555, 0.402, 0.752]
                let x = (Float(i) - 1.5) * 0.218
                box(V3(x, h[i] / 2 - 0.351, 0), V3(0.162, h[i], 0.232), [blue, sea, amber, coral][i])
                if i > 0 {
                    let a = V3(x - 0.218, h[i - 1] - 0.25, 0.021)
                    tube(a, V3(x, h[i] - 0.25, 0.021), 0.018, indigo)
                }
                ball(V3(x, h[i] - 0.25, 0.021), 0.04, indigo)
            }
        case .trophy:
            box(V3(0, -0.395, 0), V3(0.451, 0.153, 0.352), navy)
            box(V3(0, -0.392, 0.189), V3(0.262, 0.084, 0.021), yellow)
            post(V3(0, -0.238, 0), 0.175, 0.156, amber, top: 0.052)
            post(V3(0, -0.097, 0), 0.196, 0.064, yellow, top: 0.085)
            for d: Float in [-1, 1] { ring(V3(0.269 * d, 0.221, 0), radius: 0.142, width: 0.033, ink: amber) }
            orb(V3(0, 0.102, 0), V3(0.246, 0.201, 0.246), amber)
            post(V3(0, 0.278, 0), 0.322, 0.246, yellow, top: 0.317, steps: 24)
            post(V3(0, 0.44, 0), 0.023, 0.284, amber)
            badge(V3(0, 0.247, 0.287), radial(5, 0.108, 0.055), 0.041, chalk)
        case .clock:
            wheel(.zero, 0.443, 0.185, teal, steps: 36)
            wheel(V3(0, 0, 0.09), 0.387, 0.048, chalk, steps: 36)
            for i in 0..<12 {
                let a = spoke(i, 12)
                box(V3(0.327 * cos(a), 0.327 * sin(a), 0.133), V3(0.055, 0.021, 0.026), navy, roll: a)
            }
            let c = V3(0, 0, 0.152)
            tube(c, c + V3(-0.133, 0.124, 0), 0.026, navy)
            tube(c, c + V3(0.171, 0.201, 0), 0.017, navy)
            wheel(c, 0.052, 0.09, coral)
        case .envelope:
            box(V3(0, -0.09, 0), V3(0.867, 0.537, 0.081), yellow)
            box(V3(0, 0.17, -0.073), V3(0.742, 0.51, 0.035), shell)
            for i in 0..<2 { box(V3(-0.027, 0.329 - Float(i) * 0.078, -0.045), V3(0.514, 0.027, 0.024), steel) }
            badge(V3(0, 0, 0.058), [V2(-0.422, 0.178), V2(0, -0.125), V2(0.422, 0.178)], 0.057, amber)
            wheel(V3(0, -0.1, 0.117), 0.082, 0.061, coral)
        case .target:
            for i in 0..<5 {
                wheel(
                    V3(0, 0, Float(i) * 0.027), 0.437 - Float(i) * 0.086, 0.048, i % 2 == 0 ? coral : chalk,
                    steps: 32)
            }
            let a = V3(0, 0, 0.126), b = V3(0.347, 0.391, 0.35)
            tube(a, b, 0.021, navy)
            box(b, V3(0.121, 0.186, 0.05), teal, roll: -0.765)
        default: break
        }
    }
}
