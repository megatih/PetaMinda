import CoreGraphics
import Foundation

public enum PresentationError: LocalizedError, Equatable, Sendable {
    case invalidName, unknownDeck, invalidSlide, invalidSelection, invalidTiming, invalidFraming, empty,
        unavailable
    public var errorDescription: String? {
        switch self {
        case .invalidName: "Enter a presentation name."
        case .unknownDeck: "This presentation is no longer in the map."
        case .invalidSlide: "Check the selected slide and its referenced ideas."
        case .invalidSelection: "Choose valid slides. Group at least two idea slides without an overview."
        case .invalidTiming: "Check the slide delay and audio duration."
        case .invalidFraming: "Choose a valid slide position, rotation and zoom."
        case .empty: "Add a slide before starting the presentation."
        case .unavailable: "This presentation media can’t be read on this Mac."
        }
    }
}

public enum DeckPreset: String, Codable, CaseIterable, Sendable {
    case standard, briefing, lesson, quick, detailed
    public var title: String {
        switch self {
        case .standard: "Standard"
        case .briefing: "Team Briefing"
        case .lesson: "Lesson"
        case .quick: "Quick Tour"
        case .detailed: "In Depth"
        }
    }
}
public enum SlideOrder: String, Codable, CaseIterable, Sendable {
    case branches, mainFirst, mainGroups, twoLevels
    public var title: String {
        switch self {
        case .branches: "Branch by Branch"
        case .mainFirst: "Main Ideas First"
        case .mainGroups: "Group by Main Idea"
        case .twoLevels: "Two Levels"
        }
    }
}
public enum SlideVisibility: String, Codable, CaseIterable, Sendable {
    case current, cumulative, included, all
    public var title: String {
        switch self {
        case .current: "Current Slide"
        case .cumulative: "Current and Previous"
        case .included: "Presentation Ideas"
        case .all: "Entire Map"
        }
    }
}
public enum SlideTransition: String, Codable, CaseIterable, Sendable {
    case glide, bounce, slide, dissolve, cut
    public var title: String { self == .glide ? "Pan and Zoom" : rawValue.capitalized }
}
public enum SlideSpeed: String, Codable, CaseIterable, Sendable {
    case slow, medium, fast
    public var seconds: Double {
        switch self {
        case .slow: 1.5;
        case .medium: 0.8;
        case .fast: 0.35
        }
    }
}
public enum StageMode: String, Codable, CaseIterable, Sendable { case flat, spatial }
public enum StageSound: String, Codable, CaseIterable, Sendable { case silent, narration, soundtrack }
public enum LogoCorner: String, Codable, CaseIterable, Sendable {
    case topLeft, topRight, bottomLeft, bottomRight
    public var title: String {
        switch self {
        case .topLeft: "Top Left";
        case .topRight: "Top Right";
        case .bottomLeft: "Bottom Left";
        case .bottomRight: "Bottom Right"
        }
    }
}
public enum SkyTheme: String, Codable, CaseIterable, Sendable {
    case studio, dawn, lagoon, glacier, meadow, desert, orchid, dusk, aurora, midnight
}
public enum DeckMedia: Sendable { case logo, background, soundtrack }

public struct Soundtrack: Codable, Equatable, Sendable {
    public var key: String
    public var name: String
    public var seconds: Double
    public init(key: String, name: String, seconds: Double) {
        self.key = key; self.name = name; self.seconds = seconds
    }
}

public struct DeckSettings: Codable, Equatable, Sendable {
    public var preset = DeckPreset.standard
    public var order = SlideOrder.branches
    public var visibility = SlideVisibility.all
    public var transition = SlideTransition.glide
    public var speed = SlideSpeed.medium
    public var mode = StageMode.flat
    public var sound = StageSound.silent
    public var sky = SkyTheme.studio
    public var corner = LogoCorner.bottomRight
    public var logo: String?
    public var background: String?
    public var soundtrack: Soundtrack?
    public var pause: Double = 5
    public var zoom: Double = 1
    public var showLinks = false
    public var useIdeaNotes = true
    public var automaticOnOpen = false
    public init() {}

    /// Change presentation defaults without discarding user-owned media.
    public mutating func apply(_ preset: DeckPreset) {
        self.preset = preset
        order = .branches
        visibility = .all
        transition = .glide
        speed = .medium
        zoom = 1
        pause = 5
        switch preset {
        case .standard: break
        case .briefing: order = .mainGroups; pause = 8; visibility = .included
        case .lesson: order = .mainFirst; pause = 10; visibility = .cumulative; speed = .slow
        case .quick: order = .twoLevels; pause = 3; speed = .fast; transition = .slide
        case .detailed: pause = 12; speed = .slow; transition = .bounce
        }
    }
    public var resourceKeys: [String] { [logo, background, soundtrack?.key].compactMap { $0 } }
    public func validate() throws {
        guard (0.1...86400).contains(pause) else { throw PresentationError.invalidTiming }
        guard (0.05...16).contains(zoom) else { throw PresentationError.invalidFraming }
        guard resourceKeys.allSatisfy(ResourceName.valid) else { throw MapError.invalidFile }
        if let soundtrack {
            guard soundtrack.seconds > 0, soundtrack.seconds <= 86400, MapLink.safe(soundtrack.name) else {
                throw PresentationError.invalidTiming
            }
        }
    }
}

public struct SlideCamera: Codable, Equatable, Sendable {
    public var zoom: Double = 1
    public var rotation: Double = 0
    /// The offset is a fraction of the destination viewport.
    public var offset: CGSize = .zero
    public init() {}
    public func validate() throws {
        guard (0.05...16).contains(zoom), abs(rotation) <= 360, abs(offset.width) <= 4, abs(offset.height) <= 4
        else {
            throw PresentationError.invalidFraming
        }
    }
}

public struct SlideStyle: Codable, Equatable, Sendable {
    public var notes = ""
    public var pause: Double?
    public var camera = SlideCamera()
    public var mode: StageMode?
    public var muted = Set<UUID>()
    public var audioOrder = [UUID]()
    public init() {}
    public func validate() throws {
        try camera.validate()
        if let pause, !(0.1...86400).contains(pause) { throw PresentationError.invalidTiming }
        guard notes.utf8.count <= 1_048_576, muted.count <= 4096, audioOrder.count <= 4096,
            Set(audioOrder).count == audioOrder.count
        else { throw PresentationError.invalidSlide }
    }
}
