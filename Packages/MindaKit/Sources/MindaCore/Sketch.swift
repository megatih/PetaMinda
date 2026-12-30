import CoreGraphics
import Foundation

public enum SketchTool: String, CaseIterable, Codable, Sendable {
    case select, pencil, brush, spray, eraser, line, rectangle, ellipse, polygon, text, image
}

public struct SketchPaint: Codable, Equatable, Sendable {
    public var stroke = "#15557C"
    public var fill: String?
    public var width: CGFloat = 4
    public var opacity: CGFloat = 1
    public var family = ""
    public var fontSize: CGFloat = 32
    public var bold = false
    public var italic = false
    public init() {}
    var isValid: Bool {
        (0.25...128).contains(width) && (0...1).contains(opacity) && (4...512).contains(fontSize)
            && family.utf8.count <= 1024 && stroke.utf8.count <= 16 && (fill?.utf8.count ?? 0) <= 16
    }
}

public struct SketchMark: Codable, Equatable, Sendable, Identifiable {
    public var id = UUID()
    public var tool: SketchTool
    public var points: [CGPoint]
    public var paint: SketchPaint
    public var text = ""
    public var image: Data?
    public var seed: UInt64 = UInt64.random(in: 1...UInt64.max)

    public init(_ tool: SketchTool, points: [CGPoint], paint: SketchPaint = SketchPaint()) {
        self.tool = tool
        self.points = points
        self.paint = paint
    }

    public mutating func move(by amount: CGSize) { points = points.map { $0.offset(by: amount) } }

    var isValid: Bool {
        guard paint.isValid, !points.isEmpty, points.count <= 65536,
            points.allSatisfy({ abs($0.x) <= 20_000 && abs($0.y) <= 20_000 }),
            text.utf8.count <= 16_384, image == nil || tool == .image
        else { return false }
        switch tool {
        case .select: return false
        case .text: return !text.isEmpty && points.count == 2
        case .image: return points.count == 2 && image?.isEmpty == false
        case .line, .rectangle, .ellipse: return points.count == 2
        case .polygon: return points.count >= 3
        default: return true
        }
    }
}

public struct Sketch: Codable, Equatable, Sendable {
    public var size = CGSize(width: 800, height: 500)
    public var marks: [SketchMark] = []
    public var paper: String?
    public init() {}

    public func validate() throws {
        guard (16...4096).contains(size.width), (16...4096).contains(size.height), marks.count <= 4096,
            Set(marks.map(\.id)).count == marks.count, marks.allSatisfy(\.isValid),
            marks.reduce(0, { $0 + $1.points.count }) <= 250_000,
            marks.reduce(0, { $0 + ($1.image?.count ?? 0) }) <= 24 * 1024 * 1024
        else { throw MapError.invalidGraph }
    }

    public func encoded() throws -> Data {
        try validate()
        let value = try JSONEncoder().encode(self)
        guard value.count <= DrawingKind.sizeLimit else { throw MapError.limitExceeded }
        return value
    }
    public static func read(_ data: Data) throws -> Self {
        guard data.count <= DrawingKind.sizeLimit, let result = try? JSONDecoder().decode(Self.self, from: data)
        else { throw MapError.invalidFile }
        try result.validate()
        return result
    }
}

/// A sheet has its own history. Only accepted drawings appear in map history.
public struct SketchDraft {
    public private(set) var current: Sketch
    private var previous = [Sketch]()
    private var future = [Sketch]()
    public var canUndo: Bool { !previous.isEmpty }
    public var canRedo: Bool { !future.isEmpty }

    public init(_ sketch: Sketch) throws {
        try sketch.validate()
        current = sketch
    }
    public init() { current = Sketch() }

    public mutating func apply(_ change: (inout Sketch) -> Void) throws {
        var next = current
        change(&next)
        guard next != current else { return }
        try next.validate()
        previous.append(current)
        if previous.count > 100 { previous.removeFirst() }
        current = next
        future.removeAll()
    }
    public mutating func undo() {
        guard let old = previous.popLast() else { return }
        future.append(current)
        current = old
    }
    public mutating func redo() {
        guard let next = future.popLast() else { return }
        previous.append(current)
        current = next
    }
}
