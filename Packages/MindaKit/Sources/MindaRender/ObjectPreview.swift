import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry

extension SpatialObject {
    public func preview(side: Int = 176) throws -> CGImage {
        guard (16...2048).contains(side) else { throw MapError.limitExceeded }
        let craft = SolidBuilder()
        craft.size = 10
        craft.illustrate(self)
        let surface = try SpaceRenderer(craft.mesh)
        var orbit = Orbit()
        orbit.yaw = -18
        orbit.elevation = 18
        orbit.distance = 18.8
        let camera = try Perspective(orbit: orbit, size: CGSize(width: side, height: side))
        return try surface.image(lens: camera, sky: .studio, visibility: [1], transparent: true)
    }
}

package func objectSheet() throws -> CGImage {
    let width = 1440, height = 1152
    guard let space = CGColorSpace(name: CGColorSpace.sRGB),
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { throw MapError.invalidFile }
    context.setFillColor(CGColor.mapColor("#EDF1F7"))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    context.translateBy(x: 0, y: CGFloat(height))
    context.scaleBy(x: 1, y: -1)
    let text = TypeLayout()
    var style = IdeaStyle()
    style.fontSize = 16
    style.bold = true
    for (i, item) in SpatialObject.allCases.enumerated() {
        let x = CGFloat((i % 8) * 180 + 5), y = CGFloat((i / 8) * 192 + 5)
        let site = CGRect(x: x, y: y, width: 170, height: 182)
        Graphic.shape(
            CGPath(roundedRect: site, cornerWidth: 15, cornerHeight: 15, transform: nil), .mapColor("#FFFFFF")
        ).draw(in: context)
        let img = try item.preview(side: 300)
        Graphic.picture(img, CGRect(x: x + 4, y: y - 1, width: 162, height: 162), 0).draw(in: context)
        let glyphs = text.box(item.title, style: style, rect: CGRect(x: x + 3, y: y + 146, width: 164, height: 28))
        Graphic.shape(glyphs, .mapColor("#29384D")).draw(in: context)
    }
    guard let result = context.makeImage() else { throw MapError.invalidFile }
    return result
}
