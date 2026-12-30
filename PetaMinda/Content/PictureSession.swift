import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import UniformTypeIdentifiers

enum PictureAction { case move, resize, rotate }

struct PictureGrip {
    var start: CGPoint
    var end: CGPoint
    init(area: CGRect, caption: CGRect?) {
        start = CGPoint(x: area.midX, y: area.minY)
        end = CGPoint(x: area.midX, y: area.minY - 22)
        if let caption, caption.intersects(CGRect(x: end.x - 8, y: end.y - 8, width: 16, height: 30)) {
            start = CGPoint(x: area.maxX, y: area.midY)
            end = CGPoint(x: area.maxX + 22, y: area.midY)
        }
    }
}

extension EditorSession {
    var selectedPicture: MindaCore.Picture? { pictureID.flatMap { displayFile.map.picture($0) } }
    var defaultImagePoint: CGPoint {
        let center = camera.world(CGPoint(x: viewport.width / 2, y: viewport.height / 2))
        return current.map { CGPoint(x: $0.position.x, y: $0.position.y - max(140, $0.size.height / 2 + 104)) }
            ?? center
    }

    func selectPicture(_ id: String, inspect: Bool = true) {
        guard draft == nil, let picture = displayFile.map.picture(id), scene?.pictureBounds[id] != nil else {
            return
        }
        tool = .select
        select(picture.owner)
        pictureID = id
        if inspect { inspector = true }
    }

    func chooseImage(_ placement: PicturePlacement) {
        Task {
            guard let url = await LocalFiles.choose("Insert", types: [.image]).first else { return }
            await addImage(url, as: placement)
        }
    }

    func dropImage(_ data: Data, at point: CGPoint, target: IdeaID?) throws {
        if let target { return try placeImage(data, as: .attached(target)) }
        guard options.imageAsIdea else { return try placeImage(data, as: .floating(point)) }
        guard let image = MapImage.decode(data) else { throw LocalIssue.invalidMedia }
        var id: IdeaID?
        if edit(
            "Insert Picture Idea",
            { file in
                let root = try file.map.addRoot(at: point)
                try file.insertPicture(
                    data, size: CGSize(width: image.width, height: image.height), placement: .idea(root))
                id = root
            })
        {
            if focusID != nil { showMap() }
            select(id)
        }
    }

    func addImage(_ url: URL, as placement: PicturePlacement) async {
        do {
            let data = try await LocalFiles.read(url)
            try placeImage(data, as: placement)
        } catch is CancellationError {} catch { issue = error.localizedDescription }
    }

    func placeImage(_ data: Data, as placement: PicturePlacement, credit: ArtCredit? = nil) throws {
        guard let image = MapImage.decode(data) else { throw LocalIssue.invalidMedia }
        let size = CGSize(width: image.width, height: image.height)
        var id: String?
        if case .floating = placement, focusID != nil { showMap() }
        let existing = scene
        try document.edit("Insert Image", undo: undo) { file in
            id = try file.insertPicture(data, size: size, placement: placement, credit: credit)
            if let id, let existing, credit != nil {
                switch placement {
                case .attached, .floating:
                    try file.makeSpace(for: id, near: existing)
                default: break
                }
            }
        }
        synchronize()
        if let id { selectPicture(id) }
        if case .background = placement { inspector = true }
    }

    func adjustPicture(_ name: String, _ operation: (inout MindaCore.Picture) -> Void) {
        guard let id = pictureID else { return }
        edit(name) { file in try file.map.modifyPicture(id, operation) }
    }

    func adjusted(_ id: String, action: PictureAction, start: CGPoint, end: CGPoint) throws -> MapFile {
        let file = displayFile
        guard let image = file.map.picture(id), let geometry = scene?.layout else { throw MapError.missingIdea }
        let rect = geometry.frame(for: image, in: file.map)
        return try file.edited { value in
            try value.map.modifyPicture(id) { picture in
                switch action {
                case .move: picture.move(by: snapped(CGSize(width: end.x - start.x, height: end.y - start.y)))
                case .resize:
                    let factor = end.distance(to: rect.center) / max(1, start.distance(to: rect.center))
                    let limited = min(
                        10_000 / max(1, max(rect.width, rect.height)),
                        max(6 / max(1, min(rect.width, rect.height)), factor))
                    picture.resize(to: CGSize(width: rect.width * limited, height: rect.height * limited))
                case .rotate:
                    let delta =
                        atan2(end.y - rect.midY, end.x - rect.midX)
                        - atan2(start.y - rect.midY, start.x - rect.midX)
                    picture.rotation = (picture.rotation + delta * 180 / .pi).truncatingRemainder(dividingBy: 360)
                }
            }
        }
    }

    func savePicture(_ picture: MindaCore.Picture) {
        guard let bytes = displayFile.resources[picture.key],
            let image = MapImage.decode(bytes, legacy: displayFile.map.metadata["model"] != nil)
        else {
            issue = LocalIssue.invalidMedia.localizedDescription
            return
        }
        Task {
            do { try await LocalFiles.save(MapImage.encode(image), name: "Picture.png", types: [.png]) } catch {
                issue = error.localizedDescription
            }
        }
    }

    func copyPicture(to board: NSPasteboard) -> Bool {
        guard let picture = selectedPicture, let data = displayFile.resources[picture.key],
            let image = MapImage.decode(data, legacy: displayFile.map.metadata["model"] != nil),
            let png = try? MapImage.encode(image)
        else { return false }
        board.clearContents()
        return board.setData(png, forType: .png)
    }
}
private extension MapFile {
    /// A new illustration should leave its owner and earlier pictures readable.
    /// Search nearby first. Retain the attachment's original coordinate system.
    mutating func makeSpace(for id: String, near scene: MapScene) throws {
        guard let picture = map.picture(id) else { throw MapError.missingResource }
        let bounds = scene.layout.frame(for: picture, in: map).insetBy(dx: -8, dy: -8)
        let occupied = Array(scene.regions.values) + scene.pictureBounds.values
        func clear(_ offset: CGSize) -> Bool {
            let area = bounds.offsetBy(dx: offset.width, dy: offset.height)
            return !occupied.contains { $0.intersects(area) }
        }
        if clear(.zero) { return }
        for ring in 1...4 {
            for (dx, dy) in [(0, -1), (1, 0), (-1, 0), (0, 1), (1, -1), (-1, -1), (1, 1), (-1, 1)] {
                let delta = CGSize(
                    width: CGFloat(dx * ring) * bounds.width, height: CGFloat(dy * ring) * bounds.height)
                if clear(delta) {
                    try map.modifyPicture(id) { $0.move(by: delta) }
                    return
                }
            }
        }
        let delta = CGSize(width: 0, height: scene.bounds.minY - bounds.maxY - 18)
        try map.modifyPicture(id) { $0.move(by: delta) }
    }
}
