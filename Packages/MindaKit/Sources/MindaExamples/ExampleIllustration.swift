import CoreGraphics
import Foundation
import MindaCore
import MindaRender

/// An identifier is shared by the library record and each translated edition.
/// Resources are located by this allowlist, never a document-supplied path.
public enum ExampleIllustration: String, Sendable, Codable, CaseIterable {
    case tutor, voices, eclipse, evidence, visitors
    case repair, harvest, desk, freight, walk
    case lunar, cosmos, ice, shells, cooling
    case grid, robot, signal, phone, power
    case commons, shade, highseas, river, rain
    case club, claims, streets, shift, cycle
    case portfolio, practice, boundaries, mentor, pivot
    case sun, drill, field, archive, canteen
    case film, game, sound, mural, stage
    case coffee, gold, rent, remit, basket
    case report, access, memory, welcome, stadium
    case rail, supper, wardrobe, watch, village

    public var featured: Bool {
        switch self {
        case .tutor, .repair, .lunar, .grid, .commons, .club, .portfolio, .sun, .film, .coffee, .report, .rail:
            true
        default: false
        }
    }

    /// Every copy carries an ordinary PNG. No drawing code or catalog path is
    /// needed to view, replace or resize the picture later.
    public func png() throws -> Data {
        if featured {
            return try ExampleResources.read(rawValue, extension: "png", limit: 4 * 1024 * 1024)
        }
        let studio = try PaperStudio()
        switch self {
        case .voices: studio.voices()
        case .eclipse: studio.eclipse()
        case .evidence: studio.evidence()
        case .visitors: studio.visitors()
        case .harvest: studio.harvest()
        case .desk: studio.desk()
        case .freight: studio.freight()
        case .walk: studio.walk()
        case .cosmos: studio.cosmos()
        case .ice: studio.ice()
        case .shells: studio.shells()
        case .cooling: studio.cooling()
        case .robot: studio.robot()
        case .signal: studio.signal()
        case .phone: studio.phone()
        case .power: studio.power()
        case .shade: studio.shade()
        case .highseas: studio.highseas()
        case .river: studio.river()
        case .rain: studio.rain()
        case .claims: studio.claims()
        case .streets: studio.streets()
        case .shift: studio.shift()
        case .cycle: studio.cycle()
        case .practice: studio.practice()
        case .boundaries: studio.boundaries()
        case .mentor: studio.mentor()
        case .pivot: studio.pivot()
        case .drill: studio.drill()
        case .field: studio.field()
        case .archive: studio.archive()
        case .canteen: studio.canteen()
        case .game: studio.game()
        case .sound: studio.sound()
        case .mural: studio.mural()
        case .stage: studio.stage()
        case .gold: studio.gold()
        case .rent: studio.rent()
        case .remit: studio.remit()
        case .basket: studio.basket()
        case .access: studio.access()
        case .memory: studio.memory()
        case .welcome: studio.welcome()
        case .stadium: studio.stadium()
        case .supper: studio.supper()
        case .wardrobe: studio.wardrobe()
        case .watch: studio.watch()
        case .village: studio.village()
        case .tutor, .repair, .lunar, .grid, .commons, .club, .portfolio, .sun, .film, .coffee, .report, .rail:
            throw MapError.invalidFile
        }
        return try MapImage.encode(studio.proof())
    }
}

enum ExampleResources {
    static func read(_ name: String, extension type: String, limit: Int) throws -> Data {
        guard let url = Bundle.module.url(forResource: name, withExtension: type, subdirectory: "Originals"),
            let bytes = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, (1...limit).contains(bytes)
        else { throw MapError.invalidFile }
        let data = try Data(contentsOf: url)
        guard data.count == bytes else { throw MapError.invalidFile }
        return data
    }
}
