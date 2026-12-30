import Foundation
import MindaCore

nonisolated enum DesignIssue: LocalizedError, Equatable {
    case missing, builtin, duplicate, stale, name, damaged, limit
    var errorDescription: String? {
        switch self {
        case .missing: "Choose a saved theme."
        case .builtin: "Built-in designs can’t be changed. Save a new copy."
        case .duplicate: "A design with this name already exists."
        case .stale: "The designs changed in another window. Review them and try again."
        case .name: "Enter a name up to 120 characters on one line."
        case .damaged: "The saved design settings can’t be read. Your documents are unaffected."
        case .limit: "Remove a custom design to make space for another."
        }
    }
}

nonisolated struct DesignItem: Codable, Sendable, Identifiable, Equatable {
    let id: String
    let design: MapDesign
    let part: DesignPart?
    var builtin: Bool { id.hasPrefix("stock/") }
    var name: String { part.map { design.componentName($0) } ?? design.name }
    var key: String {
        name.folding(
            options: [.caseInsensitive, .widthInsensitive, .diacriticInsensitive],
            locale: Locale(identifier: "en_US_POSIX"))
    }
}

nonisolated struct DesignBook: Codable, Sendable, Equatable {
    var version = 1
    var revision = 0
    var custom = [DesignItem]()
    var favorites = Set<String>()
    var initial: String?
    var last: String?
    private static let builtins: [DesignItem] = {
        var catalog = DesignCatalog.themes.map { DesignItem(id: "stock/theme/" + $0.name, design: $0, part: nil) }
        func add(_ part: DesignPart, _ value: MapDesign) {
            let id = "stock/" + part.rawValue + "/" + value.componentName(part)
            catalog.append(DesignItem(id: id, design: value, part: part))
        }
        for value in DesignCatalog.colors { var set = MapDesign(); set.colors = value; add(.colors, set) }
        for value in DesignCatalog.types { var set = MapDesign(); set.type = value; add(.type, set) }
        for value in DesignCatalog.graphics { var set = MapDesign(); set.graphics = value; add(.graphics, set) }
        for value in DesignCatalog.layouts { var set = MapDesign(); set.layout = value; add(.layout, set) }
        return catalog
    }()
    func items(_ part: DesignPart? = nil) -> [DesignItem] {
        custom.filter { $0.part == part } + Self.builtins.filter { $0.part == part }
    }
    func lookup(_ id: String?) -> DesignItem? {
        guard let id else { return nil }
        return custom.first { $0.id == id } ?? Self.builtins.first { $0.id == id }
    }
    func isTheme(_ id: String) -> Bool {
        guard let item = lookup(id) else { return false }
        return item.part == nil
    }

    func validate() throws {
        guard version == 1, revision >= 0, revision < Int.max else { throw DesignIssue.damaged }
        guard custom.count <= 500 else { throw DesignIssue.limit }
        let ids = Set(custom.map(\.id))
        guard ids.count == custom.count, ids.allSatisfy({ UUID(uuidString: $0) != nil }),
            custom.allSatisfy({ $0.design.valid }), initial.map(isTheme) != false,
            last.map(isTheme) != false, favorites.isSubset(of: ids.union(Self.builtins.map(\.id)))
        else {
            throw DesignIssue.damaged
        }
        var names = Set<String>()
        for item in Self.builtins + custom {
            let pair = (item.part?.rawValue ?? "") + "/" + item.key
            guard names.insert(pair).inserted else { throw DesignIssue.duplicate }
        }
    }
}

@Observable final class DesignStore {
    nonisolated static let key = "MapDesignLibrary"
    nonisolated static let limit = 2 * 1024 * 1024
    nonisolated static var domain: UserDefaults {
        #if DEBUG
            if let value = UserDefaults.standard.string(forKey: "PetaMindaTemporaryLibrary"),
                let id = UUID(uuidString: value),
                let defaults = UserDefaults(suiteName: "PetaMinda.Tests." + id.uuidString)
            {
                return defaults
            }
        #endif
        return .standard
    }
    private let defaults: UserDefaults
    private(set) var book = DesignBook()
    private(set) var unreadable = false
    init(_ defaults: UserDefaults = DesignStore.domain) {
        self.defaults = defaults
        reload()
    }

    private nonisolated static func read(_ defaults: UserDefaults) throws -> DesignBook {
        guard let value = defaults.object(forKey: key) else { return DesignBook() }
        guard let data = value as? Data, data.count <= limit,
            let book = try? JSONDecoder().decode(DesignBook.self, from: data)
        else { throw DesignIssue.damaged }
        try book.validate()
        return book
    }

    nonisolated static func newMap(_ defaults: UserDefaults = DesignStore.domain) -> MapFile {
        var file = MapFile()
        if let book = try? read(defaults), let item = book.lookup(book.initial) {
            do { try file.map.apply(item.design) } catch { return MapFile() }
        }
        return file
    }

    func reload() {
        do { book = try Self.read(defaults); unreadable = false } catch { book = DesignBook(); unreadable = true }
    }

    private func change(_ body: (inout DesignBook) throws -> Void) throws {
        let old = book
        reload()
        guard !unreadable else { throw DesignIssue.damaged }
        guard old == book else { throw DesignIssue.stale }
        var next = book
        try body(&next)
        guard next != book else { return }
        next.revision += 1
        try next.validate()
        let bytes = try JSONEncoder().encode(next)
        guard bytes.count <= Self.limit else { throw DesignIssue.limit }
        defaults.set(bytes, forKey: Self.key)
        book = next
    }

    @discardableResult func save(
        _ design: MapDesign, part: DesignPart? = nil, name: String,
        replacing id: String? = nil
    ) throws -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard MapDesign.validName(trimmed) else { throw DesignIssue.name }
        let key = id ?? UUID().uuidString
        try change { value in
            var copy = design
            if let part {
                copy = MapDesign()
                copy.replace(part, from: design)
            }
            copy.name(part, trimmed)
            let item = DesignItem(id: key, design: copy, part: part)
            if let id {
                guard let prior = value.lookup(id), prior.part == part else { throw DesignIssue.missing }
                guard !prior.builtin, let position = value.custom.firstIndex(where: { $0.id == id }) else {
                    throw DesignIssue.builtin
                }
                value.custom[position] = item
            } else {
                value.custom.insert(item, at: 0)
            }
        }
        return key
    }

    func remove(_ id: String) throws {
        try change { value in
            guard let item = value.lookup(id) else { throw DesignIssue.missing }
            guard !item.builtin else { throw DesignIssue.builtin }
            value.custom.removeAll { $0.id == id }
            value.favorites.remove(id)
            if value.initial == id { value.initial = nil }
            if value.last == id { value.last = nil }
        }
    }
    func favorite(_ id: String) throws {
        try change { value in
            guard value.lookup(id) != nil else { throw DesignIssue.missing }
            if !value.favorites.insert(id).inserted { value.favorites.remove(id) }
        }
    }

    func setDefault(_ id: String?) throws {
        try change { value in
            if let id, !value.isTheme(id) { throw DesignIssue.missing }
            value.initial = id
        }
    }
    func remember(_ id: String) throws {
        try change { value in
            guard value.isTheme(id) else { throw DesignIssue.missing }
            value.last = id
        }
    }

    func reset() throws {
        if !unreadable {
            let old = book
            reload()
            guard !unreadable, old == book else { throw DesignIssue.stale }
        } else if (try? Self.read(defaults)) != nil {
            reload()
            throw DesignIssue.stale
        }
        defaults.removeObject(forKey: Self.key)
        reload()
    }
}
