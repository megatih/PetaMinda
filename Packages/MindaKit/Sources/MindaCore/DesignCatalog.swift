import Foundation

/// Built-in combinations use installed type and independently chosen colors,
/// strokes and proportions. A preset is copied into the document on use.
public enum DesignCatalog {
    public static let types: [DesignType] = [
        DesignType(),
        fonts("Humanist", "Avenir Next", "Avenir Next", 26, 20, 16),
        fonts("Book Club", "Charter", "Avenir Next", 28, 22, 17),
        fonts("Swiss", "Helvetica Neue", "Helvetica Neue", 24, 19, 16),
        fonts("Journal", "Georgia", "Verdana", 27, 21, 15),
        fonts("Workshop", "Futura", "Avenir Next", 26, 20, 16, light: true),
        fonts("Lettering", "Optima", "Optima", 26, 20, 17),
        fonts("Exhibit", "Didot", "Helvetica Neue", 30, 24, 17),
        fonts("Manuscript", "Palatino", "Palatino", 26, 21, 17),
        fonts("Public Notice", "Trebuchet MS", "Verdana", 25, 20, 15),
        fonts("Field Notes", "American Typewriter", "Avenir", 25, 19, 16, light: true),
        fonts("Terminal", "Menlo", "Menlo", 24, 18, 15),
        fonts("Workshop Notes", "Avenir", "Menlo", 24, 19, 15),
        fonts("Folio", "Charter", "Charter", 29, 23, 18),
        fonts("Gallery", "Baskerville", "Gill Sans", 29, 22, 18),
        fonts("Blueprint", "Gill Sans", "Gill Sans", 26, 20, 17),
        fonts("Report", "Georgia", "Georgia", 25, 19, 16),
        fonts("Draft", "Times New Roman", "Helvetica", 28, 21, 16),
        fonts("Stage", "Avenir Next", "Avenir Next", 34, 26, 20),
        fonts("Headline", "Helvetica Neue", "Georgia", 30, 23, 17),
        fonts("Notebook", "Chalkboard SE", "Chalkboard SE", 25, 20, 16),
        fonts("Screen", "Verdana", "Verdana", 24, 18, 15),
        fonts("Conversation", "Trebuchet MS", "Trebuchet MS", 25, 19, 16),
        fonts("Keepsake", "Hoefler Text", "Baskerville", 30, 24, 19),
        fonts("Ledger", "Courier New", "Courier New", 25, 20, 17),
        fonts("Essay", "Baskerville", "Charter", 29, 22, 17, italic: true),
        fonts("Compact", "Helvetica Neue", "Helvetica Neue", 19, 16, 13),
        fonts("Clear View", "", "", 32, 24, 20),
    ]

    private static func fonts(
        _ name: String, _ heading: String, _ body: String, _ title: CGFloat, _ main: CGFloat,
        _ detail: CGFloat, light: Bool = false, italic: Bool = false
    ) -> DesignType {
        var value = DesignType()
        value.name = name
        value.heading = heading
        value.body = body
        value.titleSize = title
        value.headingSize = main
        value.bodySize = detail
        value.strongHeading = !light
        value.strongTitle = !light
        value.italicHeading = italic
        return value
    }

    public static let graphics: [DesignGraphics] = [
        DesignGraphics(),
        brush("Sprout", 1, [14, 6, 2.8, 1.6], .cloud, .solid, .curved, .open),
        brush("Paper Cut", 3, [21, 10, 5, 2], .rounded, .solid, .curved, .classic, shade: true),
        brush("Ruler", 6, [3, 3, 2, 2], .rounded, .dashed, .straight, .bar, square: true),
        brush("Blueprint", 4, [4, 3, 2, 1.5], .outline, .solid, .orthogonal, .open, square: true),
        brush("Sketch", 5, [10, 5, 2.5, 1.5], .cloud, .dots, .curved, .open, shape: "boxWaveRectangle"),
        brush("Felt Pen", 2, [11, 9, 7, 4], .ellipse, .solid, .curved, .circle),
        brush("Fine Liner", 1, [4, 2, 1.5, 1], .rounded, .dashed, .curved, .open),
        brush("Plume", 3, [24, 8, 3, 1], .outline, .dashDot, .curved, .diamond, shape: "boxEllipse"),
        brush("Circuit", 4, [5, 5, 3, 2], .rounded, .dots, .orthogonal, .circle, shade: true),
        brush(
            "Storyboard", 5, [12, 7, 4, 2], .cloud, .dashed, .curved, .classic, numbered: true, shape: "boxCallout"
        ),
        brush("Steps", 6, [6, 3, 2, 1.5], .rounded, .solid, .straight, .classic, numbered: true),
        brush("Contour", 2, [8, 4, 2, 1], .outline, .dashed, .curved, .none, shape: "boxBracket"),
        brush("Linen", 1, [13, 5, 3, 2], .rounded, .dots, .straight, .diamond),
        brush("Ribbon", 3, [19, 12, 6, 3], .ellipse, .solid, .curved, .classic, shade: true, shape: "boxCloud"),
        brush("Track", 4, [8, 4, 3, 2], .outline, .dashDot, .orthogonal, .classic, numbered: true, square: true),
    ]

    private static func brush(
        _ name: String, _ profile: Int, _ widths: [CGFloat], _ boundary: BoundaryShape,
        _ line: LinePattern, _ route: LinkRoute, _ end: LinkMarker,
        shade: Bool = false, numbered: Bool = false, square: Bool = false,
        shape: String = "rectangle"
    ) -> DesignGraphics {
        var value = DesignGraphics()
        value.name = name
        value.organic = profile
        value.widths = widths
        value.boundary = boundary
        value.boundaryPattern = line
        value.route = route
        value.end = end
        value.shadows = shade
        value.numbering = numbered
        value.rounded = !square
        value.boxShape = shape
        return value
    }

    public static let layouts: [DesignLayout] = [
        DesignLayout(),
        spacing("Airy", 1.55),
        spacing("Postcard", 1, compact: true),
        spacing("Close", 0.63, compact: true),
        spacing("From the Top", 1.12, centered: false),
        spacing("Keep Sides", 1, balanced: false),
        spacing("Wide Margins", 2.1, balanced: false),
        spacing("Index", 0.75, compact: true, centered: false, balanced: false),
        spacing("Wall Chart", 2.75),
    ]

    private static func spacing(
        _ name: String, _ factor: CGFloat, compact: Bool = false,
        centered: Bool = true, balanced: Bool = true
    ) -> DesignLayout {
        var set = DesignLayout()
        set.name = name
        set.spacing = factor
        set.compact = compact
        set.centered = centered
        set.balanced = balanced
        return set
    }

    public static let themes: [MapDesign] = {
        let pairings: [(Int, Int, Int)] = [
            (0, 0, 0), (2, 1, 1), (7, 2, 0), (1, 7, 5), (6, 8, 1), (10, 5, 0), (15, 0, 2), (5, 3, 5),
            (23, 14, 0), (4, 13, 1), (8, 7, 2), (22, 1, 0), (3, 12, 1), (12, 7, 5), (9, 5, 2), (13, 8, 1),
            (11, 4, 5), (14, 6, 1), (2, 1, 2), (1, 0, 0), (16, 12, 5), (19, 6, 0), (25, 5, 1), (26, 3, 2),
            (20, 10, 0), (6, 14, 1), (8, 1, 0), (17, 11, 4), (15, 5, 6), (7, 2, 0), (21, 0, 1), (22, 8, 0),
            (4, 12, 1), (27, 11, 1), (24, 7, 3), (3, 4, 5), (1, 0, 0), (12, 9, 1), (2, 8, 0), (15, 6, 1),
            (11, 15, 7), (25, 1, 0), (18, 4, 8), (27, 3, 1),
        ]
        return zip(colors, pairings).map { colors, options in
            var design = MapDesign()
            design.name = colors.name
            design.colors = colors
            design.type = types[options.0]
            design.graphics = graphics[options.1]
            design.layout = layouts[options.2]
            return design
        }
    }()
}
