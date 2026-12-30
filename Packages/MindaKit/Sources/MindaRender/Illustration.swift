import Foundation
import MindaCore
import simd

extension SolidBuilder {
    var chalk: Ink { 0xF4F3E9 }
    var shell: Ink { 0xFBE6B9 }
    var navy: Ink { 0x18344E }
    var steel: Ink { 0x566D89 }
    var silver: Ink { 0xBCD3DD }
    var yellow: Ink { 0xFFC34D }
    var amber: Ink { 0xE88933 }
    var coral: Ink { 0xF15F4C }
    var cherry: Ink { 0xAF344C }
    var rose: Ink { 0xF290AC }
    var lilac: Ink { 0x9982E6 }
    var indigo: Ink { 0x5553AC }
    var blue: Ink { 0x418AD4 }
    var ice: Ink { 0xA8E4F3 }
    var sea: Ink { 0x23B5B2 }
    var teal: Ink { 0x16756F }
    var leaf: Ink { 0x62BC74 }
    var lime: Ink { 0xADDD62 }
    var wood: Ink { 0x9A583C }
    var bark: Ink { 0x633B34 }
    func illustrate(_ model: SpatialObject) {
        switch model.category {
        case .nature, .learning: natureAndStudy(model)
        case .workshop, .business: toolsAndOffice(model)
        case .travel, .discovery: travelAndDiscovery(model)
        }
    }
    func spoke(_ i: Int, _ count: Int) -> Float { Float(i) * 2 * .pi / Float(count) }
    func radial(_ n: Int, _ r: Float, _ inner: Float) -> [V2] {
        (0..<(2 * n)).map { i in
            let a = spoke(i, 2 * n) + .pi / 2
            return V2(cos(a), sin(a)) * (i.isMultiple(of: 2) ? r : inner)
        }
    }
}
