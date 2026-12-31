import CoreGraphics
import Foundation
import MindaCore
import MindaRender

/// An identifier is shared by the library record and each translated edition.
/// Resources are located by this allowlist, never a document-supplied path.
public enum ExampleIllustration: String, Sendable, Codable, CaseIterable {
    case spm, catchup, macbeth, roadshow, assignments
    case debateTrip, magazine, studio, bookSwap, calculators
    case plates, coaster, transit, ions, lake
    case laptops, campus, browser, offline, livestream
    case beach, corridor, pacific, garden, stargazing
    case sport, sleep, support, bodyImage, lunchAccess
    case president, placement, speech, career, scholarship
    case yearbook, fieldTrip, graduation, grant, robotics
    case memories, mystery, cinema, festival, band
    case trade, traffic, rates, automation, championship
    case groupChat, vote, publicSpace, uniform, supplies
    case moving, esports, channel, chores, studySpace

    public var featured: Bool {
        switch self {
        case .spm, .debateTrip, .plates, .laptops, .beach, .sport, .president, .yearbook, .memories, .trade,
            .groupChat, .moving:
            true
        default: false
        }
    }

    /// Every map embeds a copy of the original drawing.
    public func png() throws -> Data {
        if featured {
            return try ExampleResources.read(rawValue, extension: "png", limit: 4 * 1024 * 1024)
        }
        return try draw()
    }

    package func draw() throws -> Data {
        let studio = try PaperStudio(side: featured ? 1024 : 768)
        switch self {
        case .spm: studio.spm()
        case .catchup: studio.catchup()
        case .macbeth: studio.macbeth()
        case .roadshow: studio.roadshow()
        case .assignments: studio.assignments()
        case .debateTrip: studio.debateTrip()
        case .magazine: studio.magazine()
        case .studio: studio.studio()
        case .bookSwap: studio.bookSwap()
        case .calculators: studio.calculators()
        case .plates: studio.plates()
        case .coaster: studio.coaster()
        case .transit: studio.transit()
        case .ions: studio.ions()
        case .lake: studio.lake()
        case .laptops: studio.laptops()
        case .campus: studio.campus()
        case .browser: studio.browser()
        case .offline: studio.offline()
        case .livestream: studio.livestream()
        case .beach: studio.beach()
        case .corridor: studio.corridor()
        case .pacific: studio.pacific()
        case .garden: studio.garden()
        case .stargazing: studio.stargazing()
        case .sport: studio.sport()
        case .sleep: studio.sleep()
        case .support: studio.support()
        case .bodyImage: studio.bodyImage()
        case .lunchAccess: studio.lunchAccess()
        case .president: studio.president()
        case .placement: studio.placement()
        case .speech: studio.speech()
        case .career: studio.career()
        case .scholarship: studio.scholarship()
        case .yearbook: studio.yearbook()
        case .fieldTrip: studio.fieldTrip()
        case .graduation: studio.graduation()
        case .grant: studio.grant()
        case .robotics: studio.robotics()
        case .memories: studio.memories()
        case .mystery: studio.mystery()
        case .cinema: studio.cinema()
        case .festival: studio.festival()
        case .band: studio.band()
        case .trade: studio.trade()
        case .traffic: studio.traffic()
        case .rates: studio.rates()
        case .automation: studio.automation()
        case .championship: studio.championship()
        case .groupChat: studio.groupChat()
        case .vote: studio.vote()
        case .publicSpace: studio.publicSpace()
        case .uniform: studio.uniform()
        case .supplies: studio.supplies()
        case .moving: studio.moving()
        case .esports: studio.esports()
        case .channel: studio.channel()
        case .chores: studio.chores()
        case .studySpace: studio.studySpace()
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
