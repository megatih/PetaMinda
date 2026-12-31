import Foundation

public struct CellAddress: Hashable, Codable, Sendable {
    public var row: Int
    public var column: Int
    public init(_ row: Int, _ column: Int) { self.row = row; self.column = column }
    public init?(_ input: String) {
        guard input.utf8.count <= 10 else { return nil }
        let bytes = Array(input.uppercased().utf8)
        var offset = 0, value = 0
        while offset < bytes.count, (65...90).contains(bytes[offset]) {
            value = value * 26 + Int(bytes[offset]) - 64
            offset += 1
            if offset > 3 { return nil }
        }
        guard offset > 0, offset < bytes.count, bytes[offset] != 48,
            bytes[offset...].allSatisfy({ (48...57).contains($0) }),
            let number = Int(String(decoding: bytes[offset...], as: UTF8.self)), number > 0
        else { return nil }
        self.init(number - 1, value - 1)
    }
    // Absolute markers affect copying, but structural edits still follow the cell.
    init?(reference: String) {
        guard reference.contains("$") else { self.init(reference); return }
        guard reference.utf8.count <= 12 else { return nil }
        let column = reference.dropFirst(reference.hasPrefix("$") ? 1 : 0).prefix(while: { $0.isLetter })
        let suffix = reference.dropFirst(column.count + (reference.hasPrefix("$") ? 1 : 0))
        let row = suffix.dropFirst(suffix.hasPrefix("$") ? 1 : 0)
        guard !column.isEmpty, row.allSatisfy({ $0.isNumber }) else { return nil }
        self.init(String(column) + String(row))
    }
    func reference(like original: String) -> String {
        let fixed = original.hasPrefix("$")
        let rowFixed = original.dropFirst(fixed ? 1 : 0).contains("$")
        return (fixed ? "$" : "") + Self.columnName(column) + (rowFixed ? "$" : "") + String(row + 1)
    }
    public var name: String { Self.columnName(column) + "\(row+1)" }
    public static func columnName(_ index: Int) -> String {
        guard (0..<18278).contains(index) else { return "?" }
        var answer = "", n = index + 1
        while n > 0 {
            answer = String(UnicodeScalar(UInt8(65 + (n - 1) % 26))) + answer
            n = (n - 1) / 26
        }
        return answer
    }
}

public struct CellAppearance: Codable, Equatable, Sendable {
    public enum Format: String, Codable, Sendable, CaseIterable { case general, decimal, percent }
    public var bold = false
    public var italic = false
    public var underline = false
    public var text: String?
    public var fill: String?
    public var alignment: String?
    public var format = Format.general
    public init() {}
}

public enum TableEdit: Sendable, CaseIterable { case insertRow, deleteRow, insertColumn, deleteColumn }

public struct TableBook: Codable, Equatable, Sendable {
    public var active = 0
    public var sheets: [GridSheet]
    public var notices: [String] = []
    public init(_ sheet: GridSheet = GridSheet()) { sheets = [sheet] }
    public func validate() throws {
        guard sheets.indices.contains(active), sheets.count <= 16, notices.count <= 128 else {
            throw MapError.invalidFile
        }
        try sheets.forEach { try $0.validate() }
        guard sheets.reduce(0, { $0 + $1.rows * $1.columns }) <= 65536 else { throw MapError.limitExceeded }
    }
    public static func read(_ data: Data) throws -> Self {
        guard data.count <= DrawingKind.sizeLimit, let value = try? JSONDecoder().decode(Self.self, from: data)
        else { throw MapError.invalidFile }
        try value.validate()
        return value
    }
    public func encoded() throws -> Data {
        try validate()
        let data = try JSONEncoder().encode(self)
        guard data.count <= DrawingKind.sizeLimit else { throw MapError.limitExceeded }
        return data
    }
}

public struct GridSheet: Codable, Equatable, Sendable {
    public static let maximumRows = 256
    public static let maximumColumns = 64
    public var name: String
    public private(set) var cells: [[String]]
    public var styles: [String: CellAppearance] = [:]
    public var accent = "#136963"
    public var header = true
    public var banded = true
    public var rows: Int { cells.count }
    public var columns: Int { cells.first?.count ?? 0 }

    public init(name: String = "Sheet 1", rows: Int = 6, columns: Int = 4) {
        self.name = name
        cells = Array(
            repeating: Array(repeating: "", count: min(Self.maximumColumns, max(1, columns))),
            count: min(Self.maximumRows, max(1, rows)))
    }

    public func contains(_ address: CellAddress) -> Bool {
        cells.indices.contains(address.row) && cells[address.row].indices.contains(address.column)
    }
    public subscript(_ row: Int, _ column: Int) -> String {
        get { contains(CellAddress(row, column)) ? cells[row][column] : "" }
        set { if contains(CellAddress(row, column)) { cells[row][column] = newValue } }
    }
    public func validate() throws {
        guard (1...Self.maximumRows).contains(rows), (1...Self.maximumColumns).contains(columns),
            name.utf8.count <= 1024, styles.count <= rows * columns
        else { throw MapError.limitExceeded }
        let width = columns
        guard cells.allSatisfy({ $0.count == width && $0.allSatisfy({ $0.utf8.count <= 32_768 }) }),
            styles.keys.allSatisfy({ CellAddress($0).map(contains) == true })
        else { throw MapError.invalidFile }
    }

    public mutating func edit(_ action: TableEdit, at point: CellAddress) throws {
        let alongRows = action == .insertRow || action == .deleteRow
        let adding = action == .insertRow || action == .insertColumn
        let position = alongRows ? point.row : point.column
        let count = alongRows ? rows : columns
        guard position >= 0, position < count || adding && position == count, adding || count > 1 else {
            throw MapError.invalidFile
        }
        if adding && count == (alongRows ? Self.maximumRows : Self.maximumColumns) { throw MapError.limitExceeded }
        func remap(_ old: CellAddress) -> CellAddress? {
            let index = alongRows ? old.row : old.column
            if !adding, index == position { return nil }
            let shifted = index < position ? index : index + (adding ? 1 : -1)
            return alongRows ? CellAddress(shifted, old.column) : CellAddress(old.row, shifted)
        }
        if alongRows {
            if adding {
                cells.insert(Array(repeating: "", count: columns), at: position)
            } else {
                cells.remove(at: position)
            }
        } else {
            for i in cells.indices {
                if adding { cells[i].insert("", at: position) } else { cells[i].remove(at: position) }
            }
        }
        var moved = [String: CellAppearance]()
        for (key, value) in styles {
            if let address = CellAddress(key), let new = remap(address) { moved[new.name] = value }
        }
        styles = moved
        let pattern = try NSRegularExpression(
            pattern: #"(?i)(?<![A-Z0-9_$])[$]?[A-Z]{1,3}[$]?[1-9][0-9]{0,5}(?![A-Z0-9_$])"#)
        for r in cells.indices {
            for c in cells[r].indices where cells[r][c].hasPrefix("=") {
                let text = cells[r][c] as NSString
                let output = NSMutableString(string: text)
                for result in pattern.matches(in: text as String, range: NSRange(location: 0, length: text.length))
                    .reversed()
                {
                    let source = text.substring(with: result.range)
                    guard let old = CellAddress(reference: source) else { continue }
                    output.replaceCharacters(in: result.range, with: remap(old)?.reference(like: source) ?? "#REF!")
                }
                cells[r][c] = output as String
            }
        }
    }

    public mutating func paste(_ text: String, at point: CellAddress) throws {
        let copied = try GridSheet(delimited: text, separator: "\t")
        guard (0...Self.maximumRows - copied.rows).contains(point.row),
            (0...Self.maximumColumns - copied.columns).contains(point.column)
        else { throw MapError.limitExceeded }
        let width = max(columns, point.column + copied.columns)
        for i in cells.indices { cells[i] += Array(repeating: "", count: width - cells[i].count) }
        while cells.count < point.row + copied.rows { cells.append(Array(repeating: "", count: width)) }
        for row in copied.cells.indices {
            for col in copied.cells[row].indices {
                cells[point.row + row][point.column + col] = copied.cells[row][col]
            }
        }
    }

    public init(delimited text: String, separator: Character) throws {
        guard text.utf8.count <= 8 * 1024 * 1024 else { throw MapError.limitExceeded }
        var grid = [[String]](), row = [String](), field = ""
        var quoted = false, closed = false
        func flush() throws {
            guard row.count < Self.maximumColumns, field.utf8.count <= 32_768 else { throw MapError.limitExceeded }
            row.append(field)
            field = ""
            closed = false
        }
        for character in text {
            if quoted {
                if character == "\"" { quoted = false; closed = true } else { field.append(character) }
            } else if character == separator {
                try flush()
            } else if character.isNewline {
                try flush()
                grid.append(row)
                row = []
                if grid.count > Self.maximumRows { throw MapError.limitExceeded }
            } else if character == "\"", closed || field.isEmpty {
                if closed { field.append(character) }
                quoted = true
                closed = false
            } else {
                if closed { throw MapError.invalidFile }
                field.append(character)
            }
        }
        guard !quoted else { throw MapError.invalidFile }
        if !row.isEmpty || !field.isEmpty || grid.isEmpty || closed {
            try flush()
            grid.append(row)
        }
        self.init(rows: grid.count, columns: grid.map(\.count).max() ?? 1)
        guard rows == grid.count else { throw MapError.limitExceeded }
        for (r, line) in grid.enumerated() {
            for (c, value) in line.enumerated() { cells[r][c] = value }
        }
    }

    public func export(separator: Character, calculated: Bool = false) -> String {
        let content = calculated ? values() : cells
        return content.map { row in
            row.map { field in
                if field.contains(separator) || field.contains("\"") || field.contains(where: \.isNewline) {
                    return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
                }
                return field
            }.joined(separator: String(separator))
        }.joined(separator: "\r\n")
    }
}
