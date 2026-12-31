import Foundation

private enum FormulaIssue: String, Error {
    case cycle = "#CYCLE!", zero = "#DIV/0!", reference = "#REF!", value = "#VALUE!"
    case name = "#NAME?", invalid = "#NUM!", limit = "#LIMIT!"
}
private enum CellValue {
    case number(Double), text(String), failure(FormulaIssue)
    func display(_ format: CellAppearance.Format) -> String {
        switch self {
        case .failure(let problem): return problem.rawValue
        case .text(let value): return value
        case .number(let n):
            switch format {
            case .general: return String(format: "%.12g", n)
            case .decimal: return String(format: "%.2f", n)
            case .percent: return String(format: "%.10g%%", n * 100)
            }
        }
    }
}

extension GridSheet {
    public func values() -> [[String]] {
        let evaluator = TableEvaluator(sheet: self)
        return cells.indices.map { r in
            cells[r].indices.map { c in
                let spot = CellAddress(r, c)
                return evaluator.value(spot).display(styles[spot.name]?.format ?? .general)
            }
        }
    }
}

/// Local expressions are numeric only. Text, unknown functions, missing
/// references and cycles cannot request a file, process, plug-in or URL.
private final class TableEvaluator {
    let sheet: GridSheet
    var remaining = 300_000
    var depth = 0
    private var visited = Set<CellAddress>()
    private var cache = [CellAddress: CellValue]()

    init(sheet: GridSheet) { self.sheet = sheet }

    func value(_ address: CellAddress) -> CellValue {
        if let value = cache[address] { return value }
        guard sheet.contains(address) else { return .failure(.reference) }
        guard visited.insert(address).inserted else { return .failure(.cycle) }
        defer { visited.remove(address) }
        let raw = sheet[address.row, address.column]
        let value: CellValue
        if raw.hasPrefix("=") {
            do {
                guard raw.utf8.count < 8192 else { throw FormulaIssue.limit }
                let result = try Arithmetic(String(raw.dropFirst()), table: self).calculate()
                value = result.isFinite ? .number(result) : .failure(.invalid)
            } catch let problem as FormulaIssue { value = .failure(problem) } catch { value = .failure(.value) }
        } else if raw.hasPrefix("'") {
            value = .text(String(raw.dropFirst()))
        } else if let n = Double(raw), n.isFinite {
            value = .number(n)
        } else {
            value = .text(raw)
        }
        cache[address] = value
        return value
    }

    func number(_ address: CellAddress, ignoreText: Bool = false) throws -> Double? {
        remaining -= 1
        guard remaining >= 0 else { throw FormulaIssue.limit }
        switch value(address) {
        case .number(let n): return n
        case .failure(let error): throw error
        case .text(let text):
            if ignoreText { return nil }
            if text.isEmpty { return 0 }
            throw FormulaIssue.value
        }
    }
}

private final class Arithmetic {
    private let bytes: [UInt8]
    private var cursor = 0
    private let table: TableEvaluator
    init(_ input: String, table: TableEvaluator) {
        bytes = Array(input.uppercased().utf8)
        self.table = table
    }
    private var next: UInt8 { cursor < bytes.count ? bytes[cursor] : 0 }
    private func skipSpaces() { while next == 32 || next == 9 { cursor += 1 } }
    private func match(_ byte: UInt8) -> Bool {
        skipSpaces()
        guard next == byte else { return false }
        cursor += 1
        return true
    }
    private func identifier() -> String {
        skipSpaces()
        let start = cursor
        while next == 36 || (65...90).contains(next) || (48...57).contains(next) { cursor += 1 }
        return String(decoding: bytes[start..<cursor], as: UTF8.self)
    }

    func calculate() throws -> Double {
        let number = try sum()
        skipSpaces()
        guard cursor == bytes.count else { throw FormulaIssue.value }
        return number
    }
    private func sum() throws -> Double {
        var value = try product()
        while true {
            if match(43) {
                value += try product()
            } else if match(45) {
                value -= try product()
            } else {
                return value
            }
        }
    }
    private func product() throws -> Double {
        var value = try signed()
        while true {
            if match(42) {
                value *= try signed()
            } else if match(47) {
                let denominator = try signed()
                guard denominator != 0 else { throw FormulaIssue.zero }
                value /= denominator
            } else {
                return value
            }
        }
    }
    private func signed() throws -> Double {
        table.remaining -= 1
        guard table.depth < 48, table.remaining > 0 else { throw FormulaIssue.limit }
        table.depth += 1
        defer { table.depth -= 1 }
        if match(43) { return try signed() }
        if match(45) { return -(try signed()) }
        var value = try primary()
        if match(37) { value /= 100 }
        if match(94) { value = try pow(value, signed()) }
        return value
    }

    private func primary() throws -> Double {
        if match(40) {
            let value = try sum()
            guard match(41) else { throw FormulaIssue.value }
            return value
        }
        if next == 35 { throw FormulaIssue.reference }
        if next == 36 || (65...90).contains(next) {
            let word = identifier()
            if let address = CellAddress(reference: word) { return try table.number(address) ?? 0 }
            guard match(40) else { throw FormulaIssue.name }
            return try function(word)
        }
        let start = cursor
        while (48...57).contains(next) || next == 46 { cursor += 1 }
        if next == 69 {
            cursor += 1
            if next == 43 || next == 45 { cursor += 1 }
            while (48...57).contains(next) { cursor += 1 }
        }
        guard let number = Double(String(decoding: bytes[start..<cursor], as: UTF8.self)) else {
            throw FormulaIssue.value
        }
        guard number.isFinite else { throw FormulaIssue.invalid }
        return number
    }

    private func function(_ word: String) throws -> Double {
        guard [
            "SUM", "AVERAGE", "COUNT", "MIN", "MAX", "ROUND", "ABS", "INT", "SQRT",
            "MEDIAN", "PRODUCT", "ROUNDUP", "ROUNDDOWN",
        ].contains(word) else {
            throw FormulaIssue.name
        }
        var values = [Double]()
        repeat {
            let start = cursor
            if let first = CellAddress(reference: identifier()), match(58) {
                guard let last = CellAddress(reference: identifier()), table.sheet.contains(first), table.sheet.contains(last)
                else {
                    throw FormulaIssue.reference
                }
                for row in min(first.row, last.row)...max(first.row, last.row) {
                    for column in min(first.column, last.column)...max(first.column, last.column) {
                        if let number = try table.number(CellAddress(row, column), ignoreText: true) {
                            values.append(number)
                        }
                    }
                }
            } else {
                cursor = start
                let value = try sum()
                guard value.isFinite else { throw FormulaIssue.invalid }
                values.append(value)
            }
        } while match(44)
        guard match(41) else { throw FormulaIssue.value }
        switch word {
        case "SUM": return values.reduce(0, +)
        case "COUNT": return Double(values.count)
        case "MAX": return values.max() ?? 0
        case "MIN": return values.min() ?? 0
        case "AVERAGE":
            guard !values.isEmpty else { throw FormulaIssue.zero }
            return values.reduce(0, +) / Double(values.count)
        case "ABS" where values.count == 1: return abs(values[0])
        case "PRODUCT": return values.isEmpty ? 0 : values.reduce(1, *)
        case "INT" where values.count == 1: return floor(values[0])
        case "SQRT" where values.count == 1:
            guard values[0] >= 0 else { throw FormulaIssue.invalid }
            return sqrt(values[0])
        case "MEDIAN":
            guard !values.isEmpty else { throw FormulaIssue.invalid }
            values.sort()
            let mid = values.count / 2
            return values.count.isMultiple(of: 2) ? values[mid - 1] / 2 + values[mid] / 2 : values[mid]
        case "ROUND", "ROUNDUP", "ROUNDDOWN":
            guard values.count == 2, abs(values[1]) <= 15 else { throw FormulaIssue.value }
            let mode: Decimal.RoundingMode = word == "ROUNDUP" ? .up : word == "ROUNDDOWN" ? .down : .plain
            return try rounded(values[0], places: Int(values[1]), mode: mode)
        default: throw FormulaIssue.value
        }
    }

    private func rounded(_ value: Double, places: Int, mode: Decimal.RoundingMode) throws -> Double {
        // Decide on the decimal amount. Multiplying a binary fraction by
        // a power of ten can put it on the wrong side of a whole cent.
        if value == 0 { return 0 }
        let size = abs(value)
        let sign = value < 0 ? -1.0 : 1.0
        // Outside Decimal's useful range even the finest permitted step
        // dwarfs a tiny value or cannot change a very large Double.
        if size < 1e-100 { return mode == .up ? sign * pow(10.0, -Double(places)) : 0 }
        if size > 1e100 { return value }
        guard var amount = Decimal(string: String(format: "%.15g", size), locale: Locale(identifier: "en_US_POSIX"))
        else { throw FormulaIssue.invalid }
        var result = Decimal()
        NSDecimalRound(&result, &amount, places, mode)
        return result == 0 ? 0 : sign * NSDecimalNumber(decimal: result).doubleValue
    }
}
