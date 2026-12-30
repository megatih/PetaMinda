import CoreGraphics
import Foundation
import MindaCore

/// Delay placement until even the last title and floating picture have
/// been measured. A grid keeps typical collision queries local.
struct DetailPlacement {
    private struct Cell: Hashable {
        let x: Int
        let y: Int
    }
    private var grid = [Cell: [CGRect]]()
    private var large = [CGRect]()
    private func cells(_ rect: CGRect) -> [Cell] {
        guard !rect.isEmpty, rect.width < 2048, rect.height < 2048 else { return [] }
        func index(_ p: CGFloat) -> Int { Int(floor(p / 192)) }
        let x = index(rect.minX)...index(rect.maxX)
        let y = index(rect.minY)...index(rect.maxY)
        return x.flatMap { column in y.map { Cell(x: column, y: $0) } }
    }
    mutating func reserve(_ rect: CGRect) {
        guard !rect.isEmpty else { return }
        let ids = cells(rect)
        if ids.isEmpty { large.append(rect) }
        for id in ids { grid[id, default: []].append(rect) }
    }
    private func available(_ rect: CGRect) -> Bool {
        let box = rect.insetBy(dx: -3, dy: -3)
        guard !large.contains(where: { $0.intersects(box) }) else { return false }
        for id in cells(box) where grid[id]?.contains(where: { $0.intersects(box) }) == true { return false }
        return true
    }
    mutating func locate(for frame: CGRect, width: CGFloat) -> CGPoint {
        let start = frame.midX - width / 2
        let candidates = [
            CGRect(x: start, y: frame.maxY + 10, width: width, height: 20),
            CGRect(x: start, y: frame.minY - 30, width: width, height: 20),
            CGRect(x: frame.maxX + 10, y: frame.midY - 10, width: width, height: 20),
            CGRect(x: frame.minX - 10 - width, y: frame.midY - 10, width: width, height: 20),
        ]
        for attempt in 0...10 {
            let steps = attempt == 0 ? [0] : [attempt, -attempt]
            for (i, base) in candidates.enumerated() {
                for step in steps {
                    let delta = CGFloat(step) * 24
                    let area = base.offsetBy(dx: i < 2 ? delta : 0, dy: i < 2 ? 0 : delta)
                    if available(area) { reserve(area); return area.origin }
                }
            }
        }
        // Keep a control close to its owner on a fully occupied canvas.
        reserve(candidates[0])
        return candidates[0].origin
    }
}
