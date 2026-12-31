import Foundation
import MindaCore

extension IMXBuilder {
    private func html(_ spans: [LabelRun]) throws -> String {
        var result = "<html><body><p>"
        for run in spans {
            let family = run.family
            var css =
                "font-size: \(scalar(run.size))pt; font-weight: \(run.bold ? "bold":"normal"); font-style: \(run.italic ? "italic":"normal"); text-decoration: \(run.underline ? "underline":"none")"
            if !family.isEmpty && !family.contains(where: { ";\"'<>\\()".contains($0) }) {
                css += "; font-family: " + family
            }
            if run.color.hasPrefix("#"), run.color.count == 7, UInt32(run.color.dropFirst(), radix: 16) != nil {
                css += "; color: " + run.color
            }
            let body = try Markup.escape(run.text).replacingOccurrences(of: "\n", with: "<br/>")
            result += "<span style=\"" + (try Markup.escape(css, attribute: true)) + "\">" + body + "</span>"
        }
        return result + "</p></body></html>"
    }

    func properties(_ idea: Idea, cell: XMLTree, prior: Idea?) throws {
        let props = cell.add("properties", ["as": "value"])
        let key = "com.thinkbuzan.gaia.cell."
        let entity = "com.thinkbuzan.gaia.entities."
        let before = cell["id"].flatMap { oldCells[$0]?.child("properties")?.children } ?? []
        var created = Set<String>()
        for item in before {
            guard let field = item["key"] else { continue }
            if field == key + "creation.order", Int(item.text) != nil {
                props.add("property", ["key": field], text: item.text)
            } else if field == "com.thinkbuzan.phoenix.centralIdeaImageId", idea.imageKey != nil,
                idea.imageKey == prior?.imageKey, item.text.utf8.count < 512
            {
                props.add("property", ["key": field], text: item.text)
            } else if field == key + "spell", idea.title == prior?.title {
                props.add("property", ["key": field], text: item.text)
                created.insert(field)
            } else if field.hasPrefix(key) || field.hasPrefix(entity) || item.child("HTMLLabel") != nil {
                continue
            } else {
                notices.insert(.metadata)
            }
        }
        if idea.title == prior?.title, idea.style == prior?.style, let raw = idea.richTitle,
            raw == prior?.richTitle, RichLabel.read(raw, base: idea.style) != nil
        {
            props.add("property", ["key": entity + "HTMLLabel", "type": entity + "HTMLLabel"]).add(
                "HTMLLabel", text: raw)
        } else if let spans = idea.styledTitle {
            let body = try html(spans)
            if let decoded = RichLabel.read(body, base: idea.style), decoded.map(\.text).joined() == idea.title {
                props.add("property", ["key": entity + "HTMLLabel", "type": entity + "HTMLLabel"]).add(
                    "HTMLLabel", text: body)
            } else {
                notices.insert(.labels)
            }
        }
        props.add("property", ["key": key + "order"], text: String(idea.order))
        let icons = idea.icons.filter { Idea.customIconKey($0) == nil && !$0.hasPrefix("emoji:") }
        if icons.count != idea.icons.count || idea.iconSize != nil { notices.insert(.icons) }
        if !icons.isEmpty {
            let list = props.add("propertylist", ["key": key + "icons"])
            let categories: Set<Substring> = [
                "art", "calendar", "calendarweek", "documents", "emotions", "finance", "flags",
                "hardware", "industries", "multimedia", "numbers", "people", "places", "symbols", "transport",
            ]
            for icon in icons {
                let parts = icon.split(separator: ".")
                let known =
                    parts.count == 2 && categories.contains(parts[0]) && prior?.icons.contains(icon) != true
                list.add("property", text: known ? Idea.iconNamespace + icon : icon)
            }
        }
        let padding = idea.attributes["labelSuffix"]?.prefix(64).filter { $0 == " " } ?? ""
        if !idea.title.isEmpty { props.add("property", ["key": key + "text"], text: idea.title + padding) }
        if !created.contains(key + "spell") { props.add("property", ["key": key + "spell"]) }
        if let plan = idea.task {
            let task = props.add("property", ["key": key + "task", "type": entity + "Task"]).add(entity + "Task")
            try write(plan, to: task)
        }
        try write(idea.content, to: props)
    }

    private func write(_ item: PlanItem, to task: XMLTree) throws {
        task.attributes["pmKind"] = item.kind.rawValue
        task.attributes["pmStatus"] = item.status.rawValue
        task.attributes["pmTimeMap"] = String(item.inTimeMap)
        task.add("StartDate", text: item.start.stamp)
        task.add("DueDate", text: item.finish.stamp)
        task.add("Priority", text: String(item.priority))
        task.add("Completion", text: String(item.progress))
        task.add("IsProjectManaged", text: String(item.managed))
        task.add("TaskTo", text: item.assignee)
        task.add("TaskBody", text: item.summary)
        task.add("TaskNote", text: item.notes)
        task.add("TaskHidden")
        for resource in item.resources {
            task.add("ResourceMap", ["ResourceName": resource.name, "ResourceCost": resource.cost])
        }
        for dependency in item.predecessors {
            task.add(
                "Predecessor",
                [
                    "PredecessorType": dependency.kind.rawValue, "pmLag": String(dependency.lag),
                    "PredecessorStructureId": try propertyOwner(dependency.source),
                ])
            if dependency.lag != 0 { notices.insert(.task) }
        }
        if !item.inTimeMap || item.kind != .task || (item.status != .none && item.status != .complete) {
            notices.insert(.task)
        }
    }

    private func write(_ content: IdeaContent, to properties: XMLTree) throws {
        let key = "com.thinkbuzan.gaia.cell."
        let entities = "com.thinkbuzan.gaia.entities."
        if let note = content.note {
            let property = properties.add("property", ["key": key + "notes", "type": entities + "Notes"])
            let markup = try html(note.spans.map(\.label))
            property.add("Notes", text: markup)
            if note.spans.contains(where: {
                $0.background != nil || $0.strike || $0.link != nil || $0.alignment != "left"
            }) {
                notices.insert(.content)
            }
        }
        if !content.comments.isEmpty {
            let list = properties.add("propertylist", ["key": entities + "Comment"])
            for comment in content.comments {
                guard let time = Int64(exactly: (comment.date.timeIntervalSince1970 * 1000).rounded()) else {
                    throw MapError.invalidFile
                }
                list.add("property", ["type": entities + "Comment"]).add(
                    "Comment", ["author": comment.author, "time": String(time)], text: comment.text)
            }
        }
        if !content.tagIDs.isEmpty {
            let list = properties.add("propertylist", ["key": key + "tags"])
            for id in content.tagIDs {
                if let tag = tags[id] {
                    let name = tag.group.isEmpty ? tag.name : tag.group + " / " + tag.name
                    list.add("property", ["type": entities + "Tag"]).add(
                        "tag",
                        ["id": id.uuidString, "name": name, "colour": colorCode(tag.color)])
                }
            }
        }
        var web: XMLTree?
        var sound: XMLTree?
        for link in content.links {
            switch link.kind {
            case .web, .email:
                if web == nil { web = properties.add("propertylist", ["key": key + "hyperlinks"]) }
                let node = web?.add("property", ["type": entities + "Hyperlink"]).add(
                    "hyperlink",
                    [
                        "preview": String(link.preview == true), "fullscreen": String(link.fullScreen == true),
                        "autoplay": "false", "pmName": link.name,
                    ])
                node?.add("linkType", text: link.kind == .web ? "WEB" : "EMAIL")
                node?.add("link", text: link.kind == .web ? link.address : "mailto:" + link.address)
                if link.name != link.address || link.autoplay == true { notices.insert(.content) }
            case .file, .child, .unresolved: notices.insert(.localLinks)
            case .attachment: notices.insert(.embeddedMedia)
            case .audio:
                guard let resource = link.resourceKey, let clip = file.resources[resource],
                    clip.starts(with: "RIFF".utf8), clip.dropFirst(8).starts(with: "WAVE".utf8)
                else {
                    notices.insert(.embeddedMedia); continue
                }
                if sound == nil { sound = properties.add("propertylist", ["key": key + "audionotes2"]) }
                let node = sound?.add("property", ["type": entities + "AudioNote"]).add("AudioNotes")
                node?.add("id", text: try store(resource, wave: true))
                node?.add("description", text: (link.name as NSString).deletingPathExtension)
                if let seconds = link.seconds { node?.add("duration", text: String(seconds)) }
            }
        }
    }
}
