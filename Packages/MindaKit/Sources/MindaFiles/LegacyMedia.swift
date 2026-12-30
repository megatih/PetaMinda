import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry

extension LegacyMap {
    func attachments(to file: inout MapFile, ids: [String: IdeaID], slots: [IdeaID: Int], builder: OutlineAssembly)
        throws
    {
        var clips = [String: MapLink]()
        var unavailable = Set<String>()
        for node in self["audionote"] {
            try Task.checkCancellation()
            guard let id = node.field("audio_note_parent_id").flatMap({ ids[$0] }), let index = slots[id],
                let path = node.field("audio_note_file_id"), ArchivePath.valid(path),
                !unavailable.contains(path), let data = archive.files[path], !data.isEmpty
            else { builder.warnings.insert(.incomplete); continue }
            if clips[path] == nil {
                try builder.consumeMedia(data)
                guard let audio = try? AudioBytes.read(data, wave: false, limit: data.count) else {
                    builder.warnings.insert(.incomplete); unavailable.insert(path); continue
                }
                let key = "media/" + UUID().uuidString
                file.resources[key] = data
                clips[path] = MapLink(
                    name: "Audio note." + audio.suffix, kind: .audio, resourceKey: key, seconds: audio.seconds)
            }
            if var clip = clips[path] {
                guard file.map.ideas[index].content.links.count < 1024 else { throw MapError.limitExceeded }
                clip.id = UUID()
                file.map.ideas[index].content.links.append(clip)
            }
        }
        try illustrations(to: &file, ids: ids, slots: slots, builder: builder)
        for node in self["floatingtext"] {
            guard let text = node.field("text"), !text.isEmpty, let rect = node.area else {
                builder.warnings.insert(.incomplete); continue
            }
            guard text.utf8.count <= 1_000_000, file.map.ideas.count < 200_000 else {
                throw MapError.limitExceeded
            }
            var label = Idea(kind: .floating, title: text, position: rect.center)
            label.size = rect.size
            label.style.text = IMXStyle.color(node.field("colour"), or: label.style.text)
            label.style.layer = node.layer
            label.style.fillOpacity = 0
            if let font = node.field("font_name"), font.utf8.count <= 1024 { label.style.fontFamily = font }
            if let size = node.field("font_size").flatMap(Double.init), (5...240).contains(size) {
                label.style.fontSize = size
            }
            if let code = node.field("font_style").flatMap(Int.init), (0...3).contains(code) {
                label.style.bold = code & 1 != 0
                label.style.italic = code & 2 != 0
            }
            file.map.ideas.append(label)
        }
    }

    private func illustrations(
        to file: inout MapFile, ids: [String: IdeaID], slots: [IdeaID: Int], builder: OutlineAssembly
    ) throws {
        var images = [String: (String, CGSize)]()
        var unreadable = Set<String>()
        let entries = self["floatingimage"]
        guard !entries.isEmpty else { return }
        for node in entries {
            try Task.checkCancellation()
            let parent = node.field("floating_image_parent_branch_id")
            let owner = parent.flatMap { ids[$0] }
            guard owner != nil || parent == nil || parent == "" || parent == "0",
                let path = node.field("branch_image_filename") ?? node.field("associated_image_filename"),
                ArchivePath.valid(path), let data = archive.files[path], !unreadable.contains(path)
            else {
                builder.warnings.insert(.incomplete); continue
            }
            if images[path] == nil {
                try builder.consumeMedia(data)
                guard let art = OutlineImage(data) else {
                    unreadable.insert(path); builder.warnings.insert(.incomplete); continue
                }
                let key = "media/" + UUID().uuidString
                file.resources[key] = art.data
                images[path] = (key, art.size)
            }
            guard let (key, size) = images[path] else { continue }
            let scale = min(1, 160 / max(size.width, size.height))
            let fitted = CGSize(width: size.width * scale, height: size.height * scale)
            let origin = owner.flatMap { slots[$0] }.map { file.map.ideas[$0].position } ?? .zero
            var frame =
                node.area
                ?? CGRect(
                    x: origin.x, y: origin.y - fitted.height - 16, width: fitted.width, height: fitted.height)
            if node.area == nil || node.flag("image_in_note") || node.flag("image_is_icon") {
                builder.warnings.insert(.incomplete)
            }
            if let owner, let i = slots[owner] {
                let idea = file.map.ideas[i]
                frame.origin.x -= idea.position.x - idea.size.width / 2
                frame.origin.y -= idea.position.y - idea.size.height / 2
            }
            var image = Picture(owner: owner, key: key, frame: frame)
            image.layer = node.layer
            if let angle = node.field("image_rotation").flatMap(Double.init), angle.isFinite {
                image.rotation = angle.truncatingRemainder(dividingBy: 360)
            }
            file.map.pictures.append(image)
        }
    }
}

private extension XMLTree {
    var layer: Int {
        guard let value = field("back_front_order_index").flatMap(Int.init),
            (-1_000_000...1_000_000).contains(value)
        else { return 0 }
        return value
    }
    var area: CGRect? {
        guard let size = dimensions("floating_image_bounds"), let point = coordinate("floating_image_bounds")
        else { return nil }
        return CGRect(origin: point, size: size)
    }
}
