// Compile this as the command-line entry point in extracted, pinned old packages.
// The historical document, model and rendering implementations are unchanged.
import Foundation
import MindaCore
import MindaFiles
import MindaRender

private func saveFixture(_ folder: URL, label: String) throws {
    let graphic = try MapScene(MapFile(map: MindMap(title: "A", id: "label"))).png(
        size: CGSize(width: 124, height: 84), padding: 8)
    var map = MindMap(title: "旅の準備", id: "root")
    map.metadata["generation"] = label
    var point = Idea(id: "a", parent: "root", title: "Gare · café", position: CGPoint(x: -224, y: -80))
    point.style.ink = "#126653"
    point.style.bold = true
    point.pinned = true
    point.guides = [CGPoint(x: -145, y: -20)]
    var card = Idea(id: "b", parent: "root", kind: .box, title: "Arrival", position: CGPoint(x: 220, y: 65))
    let image = "gallery/postcard.png"
    card.imageKey = image
    let edge = Connection(id: "sequence", from: "a", to: "b")
    map.connections = [edge]
    #if WITH_NOTES
        point.content.note = MapNote("North entrance · 09:00")
        point.content.comments = [MapComment("Carry a paper map", author: "Guest")]
    #endif
    #if WITH_BOARD
        map.diagrams.compact = true
    #endif
    #if WITH_PLAN
        var task = PlanItem(
            start: ScheduleTime(seconds: 1_740_000_000), finish: ScheduleTime(seconds: 1_740_003_600))
        task.priority = 3
        task.assignee = "Rail team"
        point.task = task
    #endif
    map.ideas += [point, card]
    #if WITH_DECK
        let deck = SlideDeck(name: "The route", slides: [MapSlide("root"), MapSlide("a"), MapSlide("b")])
        try map.storeDeck(deck)
    #endif
    let file = MapFile(map: map, resources: [image: graphic])
    let target = folder.appendingPathComponent(label + ".petaminda")
    let preview = try MapScene(file).png(size: CGSize(width: 460, height: 300))
    try NativePackage.write(file, to: target, preview: preview)
    guard try NativePackage.open(target) == file else { throw CocoaError(.fileReadCorruptFile) }
    #if WITH_PROTECTION
        let key = try DocumentKey(password: "Example only 73!")
        let locked = try ProtectedMap(file, key: key)
        let protectedFile = folder.appendingPathComponent(label + "-locked.petaminda")
        try locked.package().write(to: protectedFile, options: .atomic, originalContentsURL: nil)
    #endif
    print("Wrote " + label)
}

do {
    try saveFixture(URL(fileURLWithPath: CommandLine.arguments[1]), label: CommandLine.arguments[2])
} catch {
    print("Unable to prepare the historical file. \(error)")
    exit(1)
}
