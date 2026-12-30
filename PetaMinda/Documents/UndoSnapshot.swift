import MindaCore

/// Keep each undo action self-contained while sharing unchanged runs of ideas.
/// The file model, serialization and the system's undo depth stay independent.
final class UndoSnapshot {
    static let capacity = 32

    final class Page {
        let ideas: [Idea]

        init(_ slice: ArraySlice<Idea>) {
            // An ArraySlice would keep the whole source graph alive.
            var storage = [Idea]()
            storage.reserveCapacity(slice.count)
            storage.append(contentsOf: slice)
            ideas = storage
        }
    }

    private let stored: MapFile
    let pages: [Page]

    init(_ value: MapFile, sharing previous: UndoSnapshot?) {
        let ideas = value.map.ideas
        let size = Self.capacity
        guard ideas.count > size * 4 else {
            stored = value
            pages = []
            return
        }

        var skeleton = value
        skeleton.map.ideas = []
        stored = skeleton
        var result: [Page] = []
        result.reserveCapacity((ideas.count + size - 1) / size)
        let earlier = previous?.pages ?? []
        for i in stride(from: 0, to: ideas.count, by: size) {
            let section = ideas[i..<min(i + size, ideas.count)]
            let slot = i / size
            if slot < earlier.count, section.elementsEqual(earlier[slot].ideas) {
                result.append(earlier[slot])
            } else {
                result.append(Page(section))
            }
        }
        pages = result
    }

    var file: MapFile {
        guard !pages.isEmpty else { return stored }
        var output = stored
        output.map.ideas.reserveCapacity(pages.count * Self.capacity)
        for page in pages { output.map.ideas.append(contentsOf: page.ideas) }
        return output
    }
}
