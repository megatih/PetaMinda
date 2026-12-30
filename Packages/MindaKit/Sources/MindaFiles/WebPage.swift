import Foundation
import MindaCore

public struct WebOptions: Sendable, Equatable {
    public var depth = 2
    public var overview = true
    public var includeNotes = true
    public var pictures = true
    public var floating = true
    public var externalLinks = false
    public var headingFont = "Avenir Next"
    public var bodyFont = "Helvetica Neue"
    public var accent = "#087669"
    public init() {}
}

/// Single-file local publication. All structure is authored here. The
/// document supplies only escaped text, link targets and decoded pictures.
public enum WebPage {
    public static func write(_ file: MapFile, options: WebOptions = WebOptions()) throws -> ExchangeFile {
        guard (0...6).contains(options.depth) else { throw MapError.limitExceeded }
        let css = try styles(options)
        var office = OfficeOptions()
        office.overview = options.overview
        office.includeNotes = options.includeNotes
        office.pictures = options.pictures
        office.center = options.pictures
        office.floating = options.floating
        let report = try OfficeReport(file, options: office, includePictures: true)
        var changes = report.notices
        changes.remove(.office); changes.insert(.web)
        var bytes = Data()
        func write(_ s: String) throws {
            guard s.utf8.count <= 192 * 1024 * 1024 - bytes.count else { throw MapError.limitExceeded }
            bytes.append(contentsOf: s.utf8)
        }
        let name = try Markup.escape(report.title)
        try write(
            """
            <!doctype html>
            <html lang="en"><head><meta charset="utf-8">
            <meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src data:; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'">
            <meta name="viewport" content="width=device-width,initial-scale=1">
            <meta name="referrer" content="no-referrer">
            <title>\(name)</title><style>\(css)</style></head>
            <body id="top">
            <a class="skip" href="#ideas">Skip to outline</a>
            <header><div class="count">\(report.topics.count) \(report.topics.count==1 ? "idea":"ideas")</div>
            <h1>\(name)</h1></header>
            """)
        func image(_ picture: OfficeImage, overview: Bool = false) throws {
            let alt = try Markup.escape(picture.description, attribute: true)
            let kind = overview ? "overview" : "picture"
            try write(
                "<figure class=\"\(kind)\"><img alt=\"\(alt)\" width=\"\(Int(picture.size.width))\" height=\"\(Int(picture.size.height))\" src=\"data:image/png;base64,"
            )
            try write(picture.data.base64EncodedString())
            try write("\"></figure>")
        }
        if options.overview, let overview = report.topics.first?.pictures.first {
            try image(overview, overview: true)
        }
        if options.depth > 0, report.topics.count > 1 {
            try write("<div class=\"spread\"><nav aria-label=\"Contents\"><h2>Contents</h2><ol>")
            for topic in report.topics where (1...options.depth).contains(topic.level) {
                try Task.checkCancellation()
                let label = try Markup.escape(topic.label)
                try write(
                    "<li class=\"l\(topic.level)\"><a href=\"#idea-\(topic.serial)\"><span>\(topic.number)</span> \(label)</a></li>"
                )
            }
            try write("</ol></nav>")
        } else {
            try write("<div>")
        }
        try write("<main id=\"ideas\" tabindex=\"-1\">")
        var level = 0
        let topics = report.topics
        for (i, topic) in topics.enumerated() {
            try Task.checkCancellation()
            while level >= topic.level && level > 0 { try write("</details>"); level -= 1 }
            if topic.level > 0 {
                let open = topic.level <= max(1, options.depth) ? " open" : ""
                let label = try Markup.escape(topic.label)
                let number = "<span>\(topic.number)</span>"
                let id = "idea-\(topic.serial)"
                if i + 1 < topics.count, topics[i + 1].level > topic.level {
                    try write("<details id=\"\(id)\"\(open)><summary>\(number) \(label)</summary>")
                    level += 1
                } else {
                    try write("<div class=\"leaf\" id=\"\(id)\">\(number) \(label)</div>")
                }
            }
            if !topic.notes.isEmpty {
                try write("<p class=\"note\">\(Markup.escape(topic.notes))</p>")
            }
            for art in topic.pictures.dropFirst(i == 0 && options.overview ? 1 : 0) { try image(art) }
            for link in topic.idea.content.links {
                guard let url = link.externalURL else { continue }
                let label = try Markup.escape(link.name.isEmpty ? link.address : link.name)
                if options.externalLinks {
                    changes.insert(.publicLinks)
                    let href = try Markup.escape(url.absoluteString, attribute: true)
                    try write(
                        "<p class=\"link\"><a href=\"\(href)\" rel=\"noreferrer noopener\">\(label) ↗</a></p>")
                } else {
                    try write("<p class=\"link\">\(label)</p>")
                }
            }
        }
        while level > 0 { try write("</details>"); level -= 1 }
        try write("</main></div><footer><a href=\"#top\">Back to top ↑</a></footer></body></html>")
        return ExchangeFile(data: bytes, notices: changes)
    }
}
