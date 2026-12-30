import CoreGraphics
import Foundation
import MindaCore

/// A box's stored rectangle measures its content. Curved sides and decorative
/// borders can extend beyond it, while embedded art can reduce the text area.
public struct BoxGeometry: Sendable {
    public let content: CGRect
    public let envelope: CGRect
    public let textArea: CGRect
    public let attachment: CGRect
    public let corner: CGFloat

    public func labelArea(for idea: Idea, legacy: Bool) -> CGRect {
        if let flow = idea.flowSymbol {
            let w = textArea.width, h = textArea.height
            switch flow {
            case .terminal, .data, .predefined: return textArea.insetBy(dx: 0.16 * w, dy: 0.1 * h)
            case .decision: return textArea.insetBy(dx: 0.225 * w, dy: 0.28 * h)
            case .merge: return textArea.insetBy(dx: 0.24 * w, dy: 0.33 * h).offsetBy(dx: 0, dy: -0.22 * h)
            case .database: return textArea.insetBy(dx: 0.06 * w, dy: 0.2 * h).offsetBy(dx: 0, dy: 0.09 * h)
            case .disk: return textArea.insetBy(dx: 0.17 * w, dy: 0.15 * h).offsetBy(dx: w * 0.055, dy: 0)
            case .junction: return textArea.insetBy(dx: 0.19 * w, dy: 0.29 * h)
            case .connector: return textArea.insetBy(dx: 0.14 * w, dy: 0.16 * h)
            case .document: return textArea.insetBy(dx: 0.04 * w, dy: 0.16 * h).offsetBy(dx: 0, dy: -h * 0.09)
            case .process: return textArea
            }
        }
        if legacy, idea.kind == .central, idea.imageKey != nil, idea.richTitle == nil,
            idea.style.spacing == 0
        {
            let descent = min(textArea.height / 10, idea.style.fontSize * 0.22)
            return textArea.insetBy(dx: textArea.width * 0.10, dy: 0).offsetBy(dx: 0, dy: -descent)
        }
        guard legacy, idea.kind == .box else { return textArea }
        var area = textArea
        if idea.style.alignment == "left", area.minX - content.minX < 15 {
            let gutter = min(area.width / 3, 15)
            area.origin.x += gutter
            area.size.width -= gutter
        } else if idea.style.alignment == "right", content.maxX - area.maxX < 15 {
            area.size.width -= min(area.width / 3, 15)
        }
        if idea.style.shape == "boxCallout" {
            area.size.height -= min(area.height / 4, corner / 2)
        }
        return area
    }

    public init(_ idea: Idea) {
        let rect = CGRect(center: idea.position, size: idea.size)
        content = rect
        corner = min(0.075 * max(rect.width, rect.height), min(rect.width, rect.height) / 2)
        let dx: CGFloat
        let dy: CGFloat
        switch idea.style.shape {
        case "boxEllipse": dx = floor(rect.width / 5); dy = floor(rect.height / 5)
        case "boxExplosion": dx = 0.30 * rect.width; dy = 0.50 * rect.height
        case "boxBracket", "boxCurlyBracket": dx = 16 + 2 * idea.style.strokeWidth; dy = 0
        case "boxCloud": dx = 17.5 - min(2.5, rect.width / 2); dy = 17.5
        case "boxWaveRectangle": dx = 0; dy = floor(rect.width / 8)
        case "boxStar", "boxStarFive": dx = rect.width * 0.30; dy = rect.height * 0.36
        default: dx = 0; dy = 0
        }
        var outer = rect.insetBy(dx: -dx, dy: -dy)
        if idea.style.shape == "boxCallout" { outer.size.height += corner / 2 }
        envelope = outer
        switch idea.style.shape {
        case "boxEllipse", "boxBracket", "boxCurlyBracket", "boxArrow": attachment = envelope
        default: attachment = content
        }
        func inset(_ key: String, _ limit: CGFloat) -> CGFloat {
            guard let raw = idea.attributes[key], let value = Double(raw), value.isFinite else { return 0 }
            return max(0, min(value, limit))
        }
        let left = inset("spacingLeft", rect.width)
        let top = inset("spacingTop", rect.height)
        textArea = CGRect(
            x: rect.minX + left, y: rect.minY + top,
            width: max(0, rect.width - left - inset("spacingRight", rect.width)),
            height: max(0, rect.height - top - inset("spacingBottom", rect.height)))
    }
}
