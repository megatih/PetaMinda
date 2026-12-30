import Foundation
import MindaCore
import Testing
@testable import MindaFiles

struct BranchFinishTests {
    @Test func allFinishesOnBoxesAndOpenBranches() throws {
        let styles = BranchFinish.allCases
        #expect(styles.count == 18)
        #expect(Set(styles.map(\.title)).count == styles.count)
        var map = MindMap(title: "Prints", id: "root")
        for (i, finish) in styles.enumerated() {
            for (j, kind) in [IdeaKind.box, .branch].enumerated() {
                var item = Idea(
                    id: "i\(i)-\(j)", parent: "root", kind: kind, title: finish.title,
                    position: CGPoint(x: j == 0 ? 280 : -280, y: i * 72))
                if kind == .box { item.size = CGSize(width: 123, height: 42) }
                item.branchFinish = finish
                map.ideas.append(item)
            }
        }
        let file = MapFile(map: map)
        let native = try NativePackage.decode(NativePackage.encode(file))
        #expect(native == file)
        let first = try IMXWriter.write(native)
        let raw = try #require(MapArchive.unpack(first.data)["data.xml"])
        let xml = String(decoding: raw, as: UTF8.self)
        #expect(xml.components(separatedBy: "branchArt=").count == 35)
        #expect(xml.contains("branchArt=tileLattice"))
        var copy = try IMXReader.read(first.data)
        for item in map.ideas {
            #expect(copy.map.idea(item.id)?.branchFinish == item.branchFinish)
        }
        for i in copy.map.ideas.indices where copy.map.ideas[i].parent != nil {
            copy.map.ideas[i].branchFinish = copy.map.ideas[i].branchFinish == .plain ? .pencil : .plain
        }
        let again = try IMXReader.read(IMXWriter.write(copy).data)
        for item in copy.map.ideas {
            #expect(again.map.idea(item.id)?.branchFinish == item.branchFinish)
        }
    }

    @Test func inertUnfamiliarStyles() {
        var item = Idea(id: "item", parent: "root", title: "Other", position: .zero)
        item.attributes["branchArt"] = "Unknown"
        #expect(item.branchFinish == .plain)
        item.branchFinish = .plain
        #expect(item.attributes["branchArt"] == nil)
        item.branchFinish = .pencil
        item.parent = nil
        #expect(item.branchFinish == .plain)
    }
}
