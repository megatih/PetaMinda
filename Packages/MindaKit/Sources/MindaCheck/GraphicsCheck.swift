import CoreGraphics
import Foundation
import MindaCore
import MindaFiles
import MindaGeometry
import MindaRender

func graphicCopies(originals: URL, output: URL) throws {
    let directory = FileManager.default
    try directory.createDirectory(at: output, withIntermediateDirectories: false)
    let archives = try directory.contentsOfDirectory(at: originals, includingPropertiesForKeys: nil)
        .filter { $0.pathExtension.lowercased() == "imtx" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    var id = 0
    var settings = ArtworkSize()
    settings.pixels = 1200
    for url in archives {
        for template in try IMXReader.collection(Data(contentsOf: url)) {
            try autoreleasepool {
                id += 1
                let base = output.appending(path: String(format: "%03d", id))
                var parts = try MapArchive.unpack(template.data)
                parts.removeValue(forKey: "thumbnail.png")
                let file = try IMXReader.read(MapArchive.pack(parts))
                let scene = try Artwork(file)
                let size = try scene.dimensions(settings)
                for format in GraphicFormat.allCases {
                    let copy = try GraphicFile.write(scene, format: format, size: settings)
                    let data = copy.data
                    if format == .png || format == .jpg {
                        guard let decoded = MapImage.decode(data), Int(size.width) == decoded.width,
                            Int(size.height) == decoded.height
                        else { throw CheckFailure("Raster dimensions \(id)") }
                    }
                    if format == .pdf {
                        guard let provider = CGDataProvider(data: data as CFData),
                            let doc = CGPDFDocument(provider),
                            doc.numberOfPages == 1, doc.page(at: 1)?.getBoxRect(.mediaBox).size == size
                        else { throw CheckFailure("PDF dimensions \(id)") }
                    }
                    try data.write(to: base.appendingPathExtension(format.rawValue), options: .withoutOverwriting)
                }
                print("Drawing \(id) · \(Int(size.width)) × \(Int(size.height))")
            }
        }
    }
    guard id > 0 else { throw CheckFailure("No drawings") }
}

func checkPaper(output: URL) throws {
    try FileManager.default.createDirectory(at: output, withIntermediateDirectories: false)
    let file = try officeFixture()
    let art = try Artwork(file)
    var settings = PaperSettings()
    settings.format = .letter
    settings.direction = .portrait
    settings.margins = PageMargins(0)
    settings.scale = .grid
    settings.numbered = false
    let book = try PaperBook(art, settings: settings)
    try book.pdf().write(to: output.appending(path: "poster.pdf"), options: .withoutOverwriting)
    let size = CGSize(width: 1224, height: 1584)
    guard let space = CGColorSpace(name: CGColorSpace.sRGB),
        let cg = CGContext(
            data: nil, width: 1224, height: 1584, bitsPerComponent: 8, bytesPerRow: 0, space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { throw CheckFailure("Bitmap") }
    cg.translateBy(x: 0, y: size.height)
    cg.scaleBy(x: 1, y: -1)
    try art.draw(
        in: cg, camera: Camera.fitted(to: art.area, size: size, padding: 0, maximumScale: 1000), size: size)
    guard let image = cg.makeImage(), let deck = file.map.presentations.decks.first
    else { throw CheckFailure("Presentation") }
    try MapImage.encode(image).write(to: output.appending(path: "full.png"), options: .withoutOverwriting)
    settings = PaperSettings()
    settings.header = "Research group • 港の調査"
    settings.footer = "Harbor study — working session"
    let show = try PaperBook(file: file, deck: deck, perPage: 2, settings: settings)
    try show.pdf().write(to: output.appending(path: "talk.pdf"), options: .withoutOverwriting)
}
