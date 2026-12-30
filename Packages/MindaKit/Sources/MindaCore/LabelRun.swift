import CoreGraphics
import Foundation

/// A title run stores typography alone so resizing a branch or changing its
/// fill cannot invalidate inline emphasis. Text is Unicode, never HTML.
public struct LabelRun: Codable, Sendable, Equatable {
    public var text: String
    public var family: String
    public var size: CGFloat
    public var color: String
    public var bold: Bool
    public var italic: Bool
    public var underline: Bool

    public init(_ text: String, style: IdeaStyle) {
        self.text = text
        family = style.fontFamily
        size = style.fontSize
        color = style.text
        bold = style.bold
        italic = style.italic
        underline = style.underline
    }

    public func apply(to style: inout IdeaStyle) {
        style.fontFamily = family
        style.fontSize = size
        style.text = color
        style.bold = bold
        style.italic = italic
        style.underline = underline
    }

    public func sameAttributes(as other: LabelRun) -> Bool {
        color == other.color && family == other.family && size == other.size && bold == other.bold
            && italic == other.italic && underline == other.underline
    }
}

extension Idea {
    /// Apply the requested attributes across mixed runs while preserving
    /// unrelated emphasis and text boundaries in the imported title.
    public mutating func formatTitle(_ change: (inout IdeaStyle) -> Void) {
        let original = style
        change(&style)
        if var segments = labelRuns {
            for i in segments.indices {
                var style = original
                segments[i].apply(to: &style)
                change(&style)
                segments[i] = LabelRun(segments[i].text, style: style)
            }
            labelRuns = segments
        }
        richTitle = nil
    }
}
