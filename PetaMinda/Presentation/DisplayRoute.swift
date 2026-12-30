import AppKit

/// When there is only one screen, Presenter Display is a private rehearsal
/// window. Losing an external display always returns to the clean slide.
struct DisplayRoute: Equatable {
    private var screens: [UInt32]
    private var primary: UInt32
    private(set) var audience: UInt32?
    private(set) var speaker: UInt32?
    private(set) var presenting: Bool
    var rehearsal: Bool { presenting && speaker == nil }
    init(main: UInt32, available: [UInt32], presenting: Bool) {
        primary = main
        screens = available
        self.presenting = presenting
        chooseDefaults()
    }
    private mutating func chooseDefaults() {
        let here = screens.contains(primary) ? primary : screens.first
        if presenting, let other = screens.first(where: { $0 != here }) {
            speaker = here
            audience = other
        } else {
            audience = here
            speaker = nil
        }
    }
    mutating func update(main: UInt32, available: [UInt32]) {
        let prior = screens
        screens = available
        primary = main
        if prior.contains(where: { !available.contains($0) }) {
            presenting = false; chooseDefaults()
        } else if audience == nil || (prior.count < 2 && available.count >= 2) {
            chooseDefaults()
        }
    }
    mutating func project(on id: UInt32) {
        guard screens.contains(id), id != audience else { return }
        if speaker == id { speaker = audience }
        audience = id
    }
    mutating func togglePresenter() {
        presenting.toggle()
        if presenting {
            if screens.count <= 1 || audience == primary {
                chooseDefaults()
            } else {
                speaker = screens.contains(primary) ? primary : screens.first { $0 != audience }
            }
        } else {
            speaker = nil
        }
    }
    mutating func swap() {
        guard let other = speaker else { return }
        speaker = audience
        audience = other
    }
}

extension NSScreen {
    var displayNumber: UInt32 {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }
}
