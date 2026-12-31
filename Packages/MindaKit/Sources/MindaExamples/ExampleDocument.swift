import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import MindaRender
import Synchronization

extension ExampleTopic {
    public var credit: String {
        "\(title) by PetaMinda contributors\nhttps://github.com/megatih/PetaMinda\nCC BY-SA 4.0 · https://creativecommons.org/licenses/by-sa/4.0/"
    }

    public var illustrationCredit: ArtCredit {
        ArtCredit(title: title, alternative: alt, notice: credit)
    }

    public func makeMap() throws -> MapFile {
        try makeMap(artwork: { try $0.png() })
    }

    func makeMap(artwork: (ExampleIllustration) throws -> Data) throws -> MapFile {
        try Task.checkCancellation()
        guard valid else { throw MapError.invalidFile }
        let root = UUID().uuidString
        var map = MindMap(title: headline, id: root)
        map.metadata = [
            "example": id, "collection": field.title, "license": "CC BY-SA 4.0",
            "credit": credit, "language": "en",
        ]
        var purposeSpan = NoteSpan(purpose)
        purposeSpan.label.bold = true
        map.ideas[0].content.note = MapNote([
            purposeSpan, NoteSpan("\n\n" + intro), NoteSpan("\n\n" + insight), NoteSpan("\n\n" + reuse),
            NoteSpan("\n\n" + credit),
        ])
        map.ideas[0].content.links = refs.map(\.link)
        let main = sections.map { _ in UUID().uuidString }
        for (index, section) in sections.enumerated() {
            var item = Idea(id: main[index], parent: root, title: section.label)
            item.order = index + 1
            item.content.note = MapNote(section.note)
            item.spatial.object = section.object
            if let comment = section.comment {
                item.content.comments = [
                    MapComment(
                        comment, author: "Meeting recorder", date: Date(timeIntervalSince1970: 1_799_049_600))
                ]
            }
            if let tag = section.tag {
                let marker = MapTag(name: tag, group: "Review")
                try map.update(tag: marker)
                item.content.tagIDs = [marker.id]
            }
            map.ideas.append(item)
            append(section.items, to: item.id, in: &map)
        }
        try prepare(&map)
        if let conclusion = presentation {
            var opening = MapSlide(nil)
            opening.style.notes = intro
            var slides = [opening]
            for (i, section) in sections.enumerated() {
                var slide = MapSlide(main[i])
                slide.style.notes = section.note
                let timing = section.label.components(separatedBy: " • ").last?.split(separator: " ") ?? []
                if timing.count == 2, let value = Double(timing[0]),
                    ["minute", "minutes", "seconds"].contains(timing[1])
                {
                    slide.style.pause = timing[1] == "seconds" ? value : value * 60
                }
                slides.append(slide)
            }
            var end = MapSlide(nil)
            end.style.notes = insight + "\n\n" + conclusion
            slides.append(end)
            var deck = SlideDeck(name: title, slides: slides)
            deck.author = "PetaMinda"
            deck.notes = purpose
            try map.storeDeck(deck)
        }
        try style(&map)
        for (index, section) in sections.enumerated() {
            guard let slot = map.ideas.firstIndex(where: { $0.id == main[index] }) else {
                throw MapError.invalidGraph
            }
            if let raw = section.finish, let finish = BranchFinish(rawValue: raw) {
                map.ideas[slot].branchFinish = finish
            }
        }
        var file = MapFile(map: map)
        let bytes = try artwork(art)
        guard let image = MapImage.decode(bytes), image.width == image.height,
            (512...2048).contains(image.width)
        else { throw MapError.invalidFile }
        try file.attach(
            bytes, size: image.width, at: root, width: composition.artWidth, alt: alt, credit: illustrationCredit)
        for (index, section) in sections.enumerated() {
            try Task.checkCancellation()
            if let sheet = try section.worksheet() {
                let table = try TableRenderer(sheet)
                let id = try file.saveDrawing(
                    .table, source: TableBook(sheet).encoded(), render: table.png(),
                    size: table.size, placement: .attached(main[index]))
                let summary = sheet.values().map { $0.joined(separator: " ") }.joined(separator: ". ")
                try file.map.modifyPicture(id) { $0.alternateText = summary }
                continue
            }
            if let drawing = section.sketch {
                let sketch = drawing.make()
                let id = try file.saveDrawing(
                    .sketch, source: sketch.encoded(), render: SketchArtist.png(sketch),
                    size: sketch.size, placement: .attached(main[index]))
                try file.map.modifyPicture(id) { $0.alternateText = drawing.description }
                continue
            }
            guard let subject = section.object else { continue }
            try file.attach(
                try secondaryArt(subject), size: 240, at: main[index], width: composition.panel ? 100 : 94,
                alt: subject.title)
        }
        try frameDrawings(&file.map)
        try position(&file.map)
        try arrangeIllustrations(in: &file)
        let baseScene = try MapScene(file)
        try connect(&file.map, scene: baseScene)
        try file.validate()
        return file
    }

    private func append(_ items: [ExampleBranch], to parent: IdeaID, in map: inout MindMap) {
        for (rank, branch) in items.enumerated() {
            var idea = Idea(parent: parent, kind: branch.box == true ? .box : .branch, title: branch.label)
            idea.order = rank + 1
            if let symbol = branch.icon { idea.icons = [symbol.rawValue]; idea.iconSize = 26 }
            if branch.decision == true { idea.style.shape = FlowSymbol.decision.rawValue }
            if let importance = branch.importance { idea.diagram.importance = importance }
            map.ideas.append(idea)
            if let next = branch.children { append(next, to: idea.id, in: &map) }
        }
    }

    private var headline: String {
        let title = center
        guard title.count > 15 else { return title }
        let words = title.split(separator: " ")
        let choices = words.indices.dropFirst().map { i in
            let first = words[..<i].joined(separator: " ")
            let last = words[i...].joined(separator: " ")
            return (abs(first.count - last.count), first + "\n" + last)
        }
        return choices.min { $0.0 < $1.0 }?.1 ?? title
    }

    private func style(_ map: inout MindMap) throws {
        guard let colors = DesignCatalog.colors.first(where: { $0.name == palette }),
            let type = DesignCatalog.types.first(where: { $0.name == typography })
        else { throw MapError.invalidFile }
        var look = MapDesign()
        look.name = colors.name
        look.colors = colors
        look.type = type
        composition.configure(&look, profile: profile)
        let decisions = map.ideas.indices.filter { map.ideas[$0].style.shape == FlowSymbol.decision.rawValue }
        try map.apply(look)
        for i in decisions { map.ideas[i].style.shape = FlowSymbol.decision.rawValue }
        try composition.finish(&map)
    }

    // Give a workbook or editable sketch its own sized heading. Reserving its
    // actual height before layout also leaves the next pair of branches clear.
    private func frameDrawings(_ map: inout MindMap) throws {
        let sizes = try MapScene.measuredLabels(map)
        for i in map.pictures.indices where map.pictures[i].sourceType != nil {
            let picture = map.pictures[i]
            guard let owner = picture.owner, let slot = map.ideas.firstIndex(where: { $0.id == owner })
            else { throw MapError.invalidGraph }
            let caption = sizes[owner] ?? .zero
            let width = max(caption.width + 52, picture.frame.width + 26)
            let top = ceil(picture.frame.height) + 20
            map.ideas[slot].kind = .box
            map.ideas[slot].size = CGSize(width: width, height: top + max(62, caption.height + 24))
            map.ideas[slot].attributes["spacingTop"] = String(Int(top))
            map.ideas[slot].style.fill = map.theme.paper
            map.ideas[slot].style.alignment = "center"
            map.ideas[slot].style.shape = "rectangle"
            map.pictures[i].relative = false
            map.pictures[i].frame.origin = CGPoint(x: (width - picture.frame.width) / 2, y: 10)
        }
    }

    private func position(_ map: inout MindMap) throws {
        try composition.place(&map)
    }

    /// Place the section drawings on the same curved runs the person will
    /// edit. All tests use actual type outlines. No title or topic overrides.
    private func arrangeIllustrations(in file: inout MapFile) throws {
        var base = file
        base.map.pictures.removeAll(where: { $0.relative })
        let drawing = try MapScene(base)
        var occupied = [CGRect]()
        for i in file.map.pictures.indices where file.map.pictures[i].relative {
            try Task.checkCancellation()
            let item = file.map.pictures[i]
            guard let id = item.owner, let branch = drawing.layout.branches[id],
                let label = drawing.labelBounds[id]
            else { throw MapError.invalidGraph }
            let span = max(1, branch.curve.length)
            let desired = max(0.55, min(0.90, 1 - (label.width + label.height) * 0.5 / span))
            let offsets: [CGFloat] = [0, -0.055, 0.055, -0.11, 0.11, -0.17, -0.24]
            var placed = false
            let original = item.frame.size
            let ratios: [CGFloat] = item.sourceType == .table ? [1, 0.94, 0.86, 0.8] : [1, 0.88, 0.77, 0.65]
            search: for factor in ratios {
                let width = original.width * factor
                let height = original.height * factor
                for gap: CGFloat in [55, 63, 46, 70, 77, -27, -38, -49] {
                    for delta in offsets {
                        let sample = desired + delta
                        guard (0.37...0.94).contains(sample) else { continue }
                        var trial = item
                        let normal = gap > 0 ? gap + height / 2 : gap - height / 2
                        trial.frame = CGRect(x: sample, y: normal, width: width, height: height)
                        let frame = drawing.layout.frame(for: trial, in: drawing.map).insetBy(dx: -5, dy: -5)
                        if !occupied.contains(where: { $0.intersects(frame) }) && drawing.acceptsArt(in: frame) {
                            occupied.append(frame)
                            file.map.pictures[i] = trial
                            placed = true
                            break search
                        }
                    }
                }
            }
            guard placed else { throw MapError.invalidGraph }
        }
    }

    // Cache the spatial objects at a single proof size. Never share an
    // editable graph or a user image between example documents.
    private static let secondary = Mutex<[SpatialObject: Data]>([:])
    private func secondaryArt(_ subject: SpatialObject) throws -> Data {
        if let image = Self.secondary.withLock({ $0[subject] }) { return image }
        let image = try MapImage.encode(subject.preview(side: 240))
        Self.secondary.withLock { $0[subject] = image }
        return image
    }
}

private extension MapFile {
    mutating func attach(
        _ bytes: Data, size: Int, at owner: IdeaID, width: CGFloat, alt: String, credit: ArtCredit? = nil
    ) throws {
        guard
            let id = try insertPicture(
                bytes, size: CGSize(width: size, height: size),
                placement: .attached(owner), preferredWidth: width, credit: credit)
        else { throw MapError.missingResource }
        try map.modifyPicture(id) { $0.alternateText = alt }
    }
}
