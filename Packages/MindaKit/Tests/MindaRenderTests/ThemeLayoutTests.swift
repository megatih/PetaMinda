import CoreGraphics
import MindaCore
import MindaGeometry
import Testing
@testable import MindaRender

struct ThemeLayoutTests {
    private func sample(_ design: MapDesign) throws -> MapFile {
        var map = MindMap(title: "Garden\nfestival", id: "center")
        map.ideas[0].size = CGSize(width: 196, height: 90)
        let topics = [
            ["Space", "Map the beds", "Stall locations", "Water access"],
            ["Grow", "Cuttings", "Seed swaps", "Plant advice"],
            ["Staff", "Guides", "Food stalls", "Face paint"],
            ["Talks", "City gardens", "Saving water", "Bee habitats"],
            ["Sale", "Small pots", "Hand tools", "Herb labels"],
            ["Wrap up", "Count tickets", "Thank guides", "Share seeds"],
        ]
        for (index, row) in topics.enumerated() {
            let sign: CGFloat = index < 3 ? 1 : -1
            let y = CGFloat((index % 3) - 1) * 181
            let parent = try map.add(to: "center", title: row[0], at: CGPoint(x: sign * 300, y: y))
            for (offset, part) in row.dropFirst().enumerated() {
                _ = try map.add(
                    to: parent, title: part, at: CGPoint(x: sign * 465, y: y + CGFloat(offset - 1) * 49))
            }
        }
        try map.apply(design)
        try map.arrange(measuring: MapScene.measuredLabels(map))
        return MapFile(map: map)
    }

    /// Ink intersections are stricter than reading off fitted previews.
    /// Two slanted labels can share a bounding box without touching.
    @Test func presetClearance() throws {
        for preset in DesignCatalog.themes {
            let file = try sample(preset)
            let scene = try MapScene(file)
            #expect(scene.labelBounds.count == 25)
            for layer in scene.layers where layer.title {
                guard case .shape(let path, _, _, _) = layer.geometry,
                    let id = layer.owners.first, file.map.idea(id)?.kind == .branch
                else { continue }
                for other in scene.layers
                where layer.bounds.intersects(other.bounds)
                    && (!other.title || other.owners.first != id)
                {
                    let outline: CGPath
                    switch other.geometry {
                    case .shape(let shape, _, _, _): outline = shape.value
                    case .line(let line, _, let width, _):
                        outline = line.value.copy(
                            strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 2)
                    default: continue
                    }
                    let contact = path.value.intersects(outline)
                    let label = file.map.idea(id)?.title ?? ""
                    #expect(!contact, "\(preset.name), branch \(label)")
                }
            }
        }
    }

    @Test func workspaceArtwork() throws {
        for index in [1, 10, 22, 35, 42] {
            var file = try sample(DesignCatalog.themes[index])
            var size = ArtworkSize()
            size.pixels = 640
            let deck = try file.map.suggestedDeck()
            try file.map.storeDeck(deck)
            let modes: [ArtworkSource] =
                [.map, .time, .project, .space(nil), .slide(deck.id, 0)]
                + DiagramKind.allCases.map { .diagram($0) }
            for mode in modes {
                let image = try Artwork(file, source: mode).image(size)
                #expect(image.width > 0 && image.height > 0)
            }
        }
    }
    @Test func lineClearance() throws {
        for direction: CGFloat in [-1, 1] {
            for number in [false, true] {
                var file = MapFile(map: MindMap(title: "Songbirds", id: "root"))
                let center = try file.map.add(to: "root", title: "Reserve", at: CGPoint(x: 344 * direction, y: 0))
                for (index, text) in ["Sightings", "Habitat quality", "Visitor center"].enumerated() {
                    _ = try file.map.add(
                        to: center, title: text, at: CGPoint(x: 536 * direction, y: CGFloat(index - 1) * 68))
                }
                var design = MapDesign()
                design.graphics.organic = 6
                design.graphics.widths = [3, 3, 2, 2]
                design.graphics.numbering = number
                try file.map.apply(design)
                let scene = try MapScene(file)
                #expect(scene.labelBounds.count == 5)
                for layer in scene.layers where layer.title {
                    guard case .shape(let text, _, _, _) = layer.geometry,
                        let owner = layer.owners.first, owner != "root"
                    else { continue }
                    for other in scene.layers where !other.title && other.bounds.intersects(layer.bounds) {
                        let outline: CGPath
                        switch other.geometry {
                        case .shape(let shape, _, _, _): outline = shape.value
                        case .line(let path, _, let width, _):
                            outline = path.value.copy(
                                strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 2)
                        default: continue
                        }
                        #expect(!text.value.intersects(outline))
                    }
                }
            }
        }
    }
}
