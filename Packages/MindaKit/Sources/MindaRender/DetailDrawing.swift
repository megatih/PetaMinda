import CoreGraphics
import Foundation
import MindaCore

public struct ContentIndicator: Equatable, Sendable {
    public let owner: IdeaID
    public let kind: DetailKind
    public let frame: CGRect
}

extension MapScene {
    public func detail(at point: CGPoint) -> ContentIndicator? {
        details.last { $0.frame.insetBy(dx: -1, dy: -1).contains(point) }
    }
}

extension SceneBuilder {
    func showContent(for idea: Idea, in frame: CGRect, at layer: Int, positions: inout DetailPlacement) {
        guard idea.content.hasDetails || idea.task != nil else { return }
        let badges = file.map.taskBadges
        let visible = (idea.content.indicators + (badges.includes(idea.task) ? [.tasks] : [])).filter {
            !file.map.hiddenDetails.contains($0)
        }
        guard !visible.isEmpty else { return }
        let pitch: CGFloat = 23
        let start = positions.locate(for: frame, width: CGFloat(visible.count) * pitch - 3)
        for (index, kind) in visible.enumerated() {
            let area = CGRect(x: start.x + CGFloat(index) * pitch, y: start.y, width: 20, height: 20)
            details.append(ContentIndicator(owner: idea.id, kind: kind, frame: area))
            let tag = idea.content.tagIDs.first.flatMap { id in file.map.tags.first { $0.id == id } }
            let ink: String =
                switch kind {
                case .tasks: badges == .timeMap ? "#743F93" : "#136B62"
                case .notes: "#AD630C"
                case .comments: "#255AB6"
                case .links: "#106B98"
                case .attachments: "#506377"
                case .audio: "#90358D"
                case .tags: tag?.color ?? "#057D7E"
                }
            let path = CGPath(roundedRect: area, cornerWidth: 6, cornerHeight: 6, transform: nil)
            add(.shape(path, .mapColor(ink), .mapColor("#FFFFFF"), 0.8), at: layer)
            let mark = CGMutablePath()
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: area.minX + x, y: area.minY + y) }
            func line(_ coordinates: [CGFloat]) {
                for i in stride(from: 0, to: coordinates.count - 1, by: 2) {
                    let p = point(coordinates[i], coordinates[i + 1])
                    if i == 0 { mark.move(to: p) } else { mark.addLine(to: p) }
                }
            }
            switch kind {
            case .tasks:
                if badges == .timeMap {
                    line([4, 10, 16, 10]); line([4, 6, 4, 14]); line([16, 6, 16, 14])
                    line([10, 7, 13, 10, 10, 13, 7, 10, 10, 7])
                } else {
                    line([4, 5, 12, 5]); line([8, 10, 16, 10]); line([6, 15, 13, 15])
                }
            case .notes:
                line([5, 6, 15, 6]); line([5, 10, 15, 10]); line([5, 14, 11, 14])
            case .comments:
                line([4, 5, 16, 5, 16, 13, 11, 13, 7, 16, 7, 13, 4, 13, 4, 5])
                line([7, 9, 13, 9])
            case .links:
                line([7, 13, 13, 7])
                mark.move(to: point(6, 9))
                mark.addCurve(to: point(11, 14), control1: point(0, 14), control2: point(6, 20))
                mark.move(to: point(9, 6))
                mark.addCurve(to: point(14, 11), control1: point(14, 0), control2: point(20, 6))
            case .attachments:
                mark.move(to: point(14, 7)); mark.addLine(to: point(14, 12))
                mark.addCurve(to: point(6, 12), control1: point(14, 18), control2: point(6, 18))
                mark.addLine(to: point(6, 7))
                mark.addCurve(to: point(11, 7), control1: point(6, 3), control2: point(11, 3))
                line([11, 7, 11, 12, 9, 12, 9, 8])
            case .audio:
                for (i, h) in [2, 4, 6, 3, 1].enumerated() {
                    let x = 4 + 3 * CGFloat(i)
                    line([x, 10 - CGFloat(h), x, 10 + CGFloat(h)])
                }
            case .tags:
                line([4, 4, 10, 4, 16, 10, 10, 16, 4, 10, 4, 4])
                mark.addEllipse(in: CGRect(origin: point(6.5, 6.5), size: CGSize(width: 1.6, height: 1.6)))
            }
            add(.line(mark, .mapColor("#FFFFFF"), 1.5, false), at: layer + 1)
            measure.include(area.insetBy(dx: -1, dy: -1), id: idea.id)
        }
    }
}
