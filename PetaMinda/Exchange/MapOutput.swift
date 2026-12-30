import CoreGraphics
import Foundation
import MindaCore
import MindaFiles
import MindaRender
import UniformTypeIdentifiers

nonisolated enum CopyFormat: String, CaseIterable, Sendable {
    case imx, imtx, opml, txt, petapack, audio, html, png, jpg, pdf, svg, svgz, docx, odt, doc, xlsx, xls, ods,
        pptx, ppt, odp
    var graphic: GraphicFormat? { GraphicFormat(rawValue: rawValue) }
    var office: OfficeFormat? { OfficeFormat(rawValue: rawValue) }
    var group: String {
        switch self {
        case .imx, .imtx, .opml, .txt: "Maps and Outlines"
        case .png, .jpg, .pdf, .svg, .svgz: "Graphics"
        case .petapack, .audio: "Local Archives"
        case .html: "Web"
        case .docx, .odt, .doc: "Documents"
        case .xlsx, .xls, .ods: "Spreadsheets"
        case .pptx, .ppt, .odp: "Presentations"
        }
    }
    static var groups: [String] {
        var found = Set<String>()
        return allCases.map(\.group).filter { found.insert($0).inserted }
    }
    var title: String {
        switch self {
        case .petapack: "Pack & Go (.petapack)"
        case .audio: "Audio Notes (.zip)"
        case .html: "Offline Web Page (.html)"
        case .png: "PNG Image (.png)"
        case .jpg: "JPEG Image (.jpg)"
        case .pdf: "PDF Drawing (.pdf)"
        case .svg: "SVG Drawing (.svg)"
        case .svgz: "Compressed SVG (.svgz)"
        case .docx: "Word Document (.docx)"
        case .odt: "OpenDocument Text (.odt)"
        case .doc: "Word 97–2003 (.doc)"
        case .xlsx: "Excel Workbook (.xlsx)"
        case .xls: "Excel 97–2003 (.xls)"
        case .ods: "OpenDocument Sheet (.ods)"
        case .pptx: "PowerPoint (.pptx)"
        case .ppt: "PowerPoint 97–2003 (.ppt)"
        case .odp: "OpenDocument Slides (.odp)"
        case .opml: "OPML Outline (.opml)"
        case .txt: "Indented Text (.txt)"
        case .imx: "iMindMap Map (.imx)"
        case .imtx: "iMindMap Collection (.imtx)"
        }
    }
    var summary: String {
        switch self {
        case .petapack:
            "An editable copy with all embedded media, notes, and comments. Choose linked files to take with it."
        case .audio: "Numbered recordings in outline order. The original audio in the map stays intact."
        case .html: "One page with an expandable outline and navigation, readable offline in a browser."
        case .png: "A lossless image for sharing or placing on another background."
        case .jpg: "A compact image with an opaque background."
        case .pdf: "A single page sized to the drawing. For paper sizes and tiling, use Print."
        case .svg, .svgz: "Vector paths preserve shapes and lettering without copying fonts."
        case .docx, .odt: "Editable headings, body text and illustrations from this map."
        case .doc: "A styled text outline for older versions of Word."
        case .xlsx, .xls, .ods: "One row per idea with optional task and resource details."
        case .pptx, .ppt, .odp: "Choose editable points or the rendered frames of a saved presentation."
        case .opml: "An ordered outline with one web or email link per idea and optional notes."
        case .txt: "A UTF-8 outline with one idea per line, indented using tabs."
        case .imx: "An editable map with embedded pictures and a freshly drawn preview."
        case .imtx: "A template collection containing this map. Give it a title and choose where it appears."
        }
    }
    var type: UTType {
        switch self {
        case .petapack: .petaPack
        case .audio: .zip
        case .imx: .imxMap
        case .imtx: .imtxTemplates
        default: UTType(filenameExtension: rawValue) ?? .data
        }
    }
}

nonisolated struct MapOutput: Equatable, Sendable {
    let revision: Int
    var kind = CopyFormat.imx
    var includeNotes = true
    var office = OfficeOptions()
    var drawing = DrawingChoices()
    var web = WebOptions()
    var linkedFiles = [UUID: URL]()
    var wave = false
    var recordings = Set<UUID>()
    var title: String
    var category = "My Maps"
    var subcategory = "General"
    var summary = ""
    init(file: MapFile, revision: Int) {
        self.revision = revision
        self.title = Self.safeTitle(file.map.title)
        recordings = Set(file.map.ideas.flatMap { $0.content.links.filter { $0.kind == .audio }.map(\.id) })
        self.drawing.deck = file.map.presentations.decks.first { !$0.slides.isEmpty }?.id
    }
    static func safeTitle(_ value: String) -> String {
        let words = value.components(
            separatedBy: CharacterSet(charactersIn: "/:\\<>|\"?*").union(.newlines).union(.controlCharacters))
        let base = words.joined(separator: " ").trimmingCharacters(
            in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))
        let bounded = String(base.prefix(56))
        return !bounded.isEmpty && bounded.utf8.count <= 210 ? bounded : "Untitled"
    }
    var linked: Bool { kind.graphic?.vector == true && !drawing.embed }
    var type: UTType { linked ? .zip : kind.type }
    var suffix: String { linked || kind == .audio ? "zip" : kind.rawValue }
    var filename: String { Self.safeTitle(title) + "." + suffix }

    @MainActor func valid(_ destination: URL, editor: EditorSession) -> Bool {
        if kind == .petapack,
            linkedFiles.values.contains(where: {
                !Self.valid(destination, suffix: suffix, source: $0, importedFrom: nil)
            })
        {
            return false
        }
        return Self.valid(
            destination, suffix: suffix, source: editor.sourceURL,
            importedFrom: editor.document.importedFrom)
    }
    static func valid(_ destination: URL, suffix: String, source current: URL?, importedFrom: URL?) -> Bool {
        guard destination.isFileURL, destination.pathExtension.lowercased() == suffix else { return false }
        let file = destination.resolvingSymlinksInPath().standardizedFileURL.pathComponents
        // A sandbox's own home path contains the bundle ID, which also
        // happens to end in the native extension. Only inspect components
        // below that verified root. Still check the entire path elsewhere.
        let home = FileManager.default.homeDirectoryForCurrentUser.resolvingSymlinksInPath()
            .standardizedFileURL.pathComponents
        let path = file.dropFirst(file.starts(with: home) ? home.count : 0)
        guard !path.contains(where: { $0.lowercased().hasSuffix(".petaminda") }) else { return false }
        for source in [current, importedFrom].compactMap({ $0 }) {
            let original = source.resolvingSymlinksInPath().standardizedFileURL.pathComponents
            guard !file.starts(with: original, by: { $0.caseInsensitiveCompare($1) == .orderedSame }) else {
                return false
            }
        }
        return true
    }
    @MainActor func save(_ result: PreparedCopy, to url: URL, editor: EditorSession, password: String? = nil)
        async throws
    {
        try Task.checkCancellation()
        guard valid(url, editor: editor) else { throw LocalIssue.overwrite }
        guard self == result.request, editor.document.revision == revision else { throw LocalIssue.stale }
        let bytes: Data
        if let password {
            guard kind == .petapack else { throw MapError.invalidFile }
            bytes = try await OutputWorker.protect(result.file.data, password: password)
        } else {
            bytes = result.file.data
        }
        guard editor.document.revision == revision else { throw LocalIssue.stale }
        try await LocalFiles.write(bytes, to: url)
    }
}

nonisolated struct PreparedCopy: Sendable {
    let request: MapOutput
    let file: ExchangeFile
    let image: CGImage?
    var dimensions: CGSize? = nil
}

enum OutputWorker {
    @concurrent static func protect(_ data: Data, password: String) async throws -> Data {
        try ProtectedMap(travel: data, password: password).bytes
    }
    @concurrent static func prepare(_ request: MapOutput, file: MapFile) async throws -> PreparedCopy {
        try Task.checkCancellation()
        if request.kind == .audio {
            let clips = try AudioCopy.write(file, wave: request.wave, selection: request.recordings)
            return PreparedCopy(request: request, file: clips, image: nil)
        }
        if request.kind == .petapack {
            let pack = try PackFiles.output(file, links: request.linkedFiles)
            let view = try TravelPack.read(pack.data)
            let image = try MapPreview(view).image()
            return PreparedCopy(request: request, file: pack, image: image)
        }
        if request.kind == .html {
            let web = try WebPage.write(file, options: request.web)
            var view = file
            view.map.hiddenDetails = Set(DetailKind.allCases)
            if !request.web.floating {
                let roots = try file.map.index().roots
                if roots.count > 1 { try view.map.remove(Set(roots.dropFirst())) }
            }
            let image = try request.web.overview ? MapPreview(view).image() : nil
            return PreparedCopy(request: request, file: web, image: image)
        }
        if let graphic = request.kind.graphic {
            let drawing = try request.drawing.drawing(file)
            var settings = request.drawing.size
            if graphic == .jpg || !drawing.source.supportsAlpha { settings.transparent = false }
            let size = try drawing.dimensions(settings)
            let result = try GraphicFile.write(
                drawing, format: graphic, size: settings, embed: request.drawing.embed)
            try Task.checkCancellation()
            let image: CGImage?
            if graphic == .png || graphic == .jpg {
                image = MapImage.decode(result.data, longestSide: 720)
            } else {
                settings.axis = .longest
                settings.pixels = 720
                image = try drawing.image(settings)
            }
            return PreparedCopy(request: request, file: result, image: image, dimensions: size)
        }
        if let format = request.kind.office {
            let result = try OfficeWriter.document(file, format: format, options: request.office)
            let picture: CGImage
            if format == .docx {
                let converted = try OutlineReader.read(result.data, pathExtension: "docx")
                picture = try MapPreview(converted.file).image()
            } else if format.presentation, let key = request.office.deck, let deck = file.map.deck(key),
                !deck.slides.isEmpty
            {
                let stage = try SlideScene(file, deck: deck)
                picture = try stage.image(
                    frame: PresentationFrame(index: 0), size: CGSize(width: 960, height: 540))
            } else {
                picture = try MapPreview(file).image()
            }
            try Task.checkCancellation()
            return PreparedCopy(request: request, file: result, image: picture)
        }
        if request.kind == .opml || request.kind == .txt {
            let result =
                try request.kind == .opml
                ? OutlineWriter.opml(file, includeNotes: request.includeNotes) : OutlineWriter.text(file)
            let converted = try OutlineReader.read(
                result.data, pathExtension: request.kind.rawValue, title: request.title)
            let image = try MapPreview(converted.file).image()
            try Task.checkCancellation()
            return PreparedCopy(request: request, file: result, image: image)
        }
        var picture: CGImage?
        let map = try IMXWriter.write(file) { representation in
            let image = try MapPreview(representation).image()
            picture = image
            return try MapImage.encode(image)
        }
        var copy = map
        if request.kind == .imtx {
            let item = CatalogCopy(
                title: request.title, category: request.category, subcategory: request.subcategory,
                summary: request.summary, map: map)
            copy = try IMXWriter.collection([item])
        }
        try Task.checkCancellation()
        return PreparedCopy(request: request, file: copy, image: picture)
    }
}
