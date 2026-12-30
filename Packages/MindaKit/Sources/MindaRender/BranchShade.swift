import CoreGraphics
import MindaGeometry

struct BranchShade {
    let offset: CGSize
    let start: CGFloat
    let end: CGFloat
    let path: CGPath

    init(_ branch: Branch, resolution: CGFloat) {
        let unit = 1 / max(0.001, resolution)
        offset = CGSize(width: 2 * unit, height: 3 * unit)
        start = branch.start
        let floor: CGFloat = 1.4 * hypot(2, 3)
        end = branch.start == branch.end ? branch.end : max(branch.end, floor)
        let shape = CGMutablePath()
        let rim = branch.curve.outline(start: start, end: end)
        shape.addLines(between: rim.map { [offset] in $0.offset(by: offset) })
        shape.closeSubpath()
        for (sample, width) in [(branch.curve.at(0), start), (branch.curve.at(1), branch.end)] {
            let rect = CGRect(
                center: sample.position.offset(by: offset), size: CGSize(width: width, height: width))
            shape.addEllipse(in: rect)
        }
        path = shape
    }
}
