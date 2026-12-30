// Read the native packages in a fresh copy of the current Swift package.
import Foundation
import MindaCore
import MindaFiles
import MindaRender

private struct Check: Error {
    let file: String
    let problem: String
}

private func migrate(_ path: URL, copies: URL, label: String, version: Int, locked: Bool) throws {
    func verify(_ value: Bool, _ problem: String) throws {
        if !value { throw Check(file: path.lastPathComponent, problem: problem) }
    }
    let password = "Example only 73!"
    func read(_ url: URL) throws -> MapFile {
        let wrapper = try FileWrapper(url: url, options: .immediate)
        let envelope = try ProtectedMap.native(in: wrapper)
        try verify(locked == (envelope != nil), "protection")
        if let envelope {
            return try envelope.unlock(password: password).file
        }
        let expectedVersion = url == path ? 1 : 2
        guard let data = wrapper.fileWrappers?["Manifest.json"]?.regularFileContents,
            let info = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { throw Check(file: url.lastPathComponent, problem: "missing native manifest") }
        try verify(info["version"] as? Int == expectedVersion, "manifest generation")
        return try NativePackage.decode(wrapper)
    }
    let original = try read(path)
    try original.validate()
    let map = original.map
    try verify(map.metadata["generation"] == label && map.title == "旅の準備", "root")
    try verify(map.ideas.map(\.id) == ["root", "a", "b"], "hierarchy")
    let point = map.ideas[1]
    try verify(point.parent == "root" && point.title == "Gare · café", "text")
    try verify(point.style.ink == "#126653" && point.style.bold && point.pinned, "appearance")
    try verify(point.position == CGPoint(x: -224, y: -80) && point.guides == [CGPoint(x: -145, y: -20)], "layout")
    let card = map.ideas[2]
    try verify(card.kind == .box && card.imageKey == "gallery/postcard.png", "picture")
    try verify(original.resources["gallery/postcard.png"]?.isEmpty == false, "resource")
    try verify(map.connections.first?.from == "a" && map.connections.first?.to == "b", "relationship")
    if version >= 6 {
        try verify(point.content.note?.text == "North entrance · 09:00", "note")
        try verify(point.content.comments.first?.text == "Carry a paper map", "comment")
    }
    if version >= 7 { try verify(map.diagrams.compact, "board") }
    if version >= 8 {
        try verify(point.task?.duration == 3600 && point.task?.assignee == "Rail team", "task")
    }
    if version >= 9 {
        try verify(map.deck()?.slides.count == 3 && map.deck()?.name == "The route", "slides")
    }
    let preview = try MapScene(original).png(size: CGSize(width: 460, height: 300))
    var edited = original
    edited.map.ideas[1].renamePreservingStyle("Waterfront · 午前")
    try verify(edited.map.ideas[1].title == "Waterfront · 午前", "edit")
    let refreshed = try MapScene(edited).png(size: CGSize(width: 460, height: 300))
    try verify(preview != refreshed, "unchanged drawing")
    let newFile = copies.appendingPathComponent(path.lastPathComponent)
    if locked {
        let protectedCopy = try ProtectedMap(edited, key: DocumentKey(password: password))
        try protectedCopy.package().write(to: newFile, options: .atomic, originalContentsURL: nil)
    } else {
        try NativePackage.write(edited, to: newFile, preview: refreshed)
    }
    let saved = try read(newFile)
    try verify(saved == edited && saved.resources == original.resources, "reopen")
    print("Upgraded " + path.lastPathComponent)
}

private func check() throws {
    let originals = URL(fileURLWithPath: CommandLine.arguments[1])
    let copies = URL(fileURLWithPath: CommandLine.arguments[2])
    for version in 3...13 {
        let label = String(format: "M%02d", version) + (version == 13 ? "a" : "")
        for locked in (version >= 10 ? [false, true] : [false]) {
            let name = label + (locked ? "-locked" : "") + ".petaminda"
            do {
                try migrate(
                    originals.appendingPathComponent(name), copies: copies, label: label,
                    version: version, locked: locked)
            } catch {
                print("Unable to upgrade \(name). \(error)")
                throw error
            }
        }
    }
}

do { try check() } catch { exit(1) }
