import Foundation
import MindaCore

extension LegacyMap {
    func attach(to file: inout MapFile, ids: [String: IdeaID], builder: OutlineAssembly) throws {
        let slots = try file.map.index().positions
        func owner(_ node: XMLTree, _ key: String = "parent_id") -> Int? {
            node.field(key).flatMap { ids[$0] }.flatMap { slots[$0] }
        }
        for node in self["attachmentlink"] {
            guard let i = owner(node), let address = node.field("attachment_link_location") else {
                builder.warnings.insert(.incomplete); continue
            }
            if let link = builder.link(address) {
                guard file.map.ideas[i].content.links.count < 1024 else { throw MapError.limitExceeded }
                file.map.ideas[i].content.links.append(link)
            }
        }
        var paired = [Int: Set<IdeaID>]()
        for node in self["predecessor"] {
            guard let earlier = owner(node, "predecessor_id"), let slot = owner(node), earlier != slot,
                file.map.ideas[slot].task != nil, file.map.ideas[earlier].task != nil
            else { builder.warnings.insert(.incomplete); continue }
            let id = file.map.ideas[earlier].id
            let type = node.field("predecessor_type") ?? DependencyKind.finishStart.rawValue
            guard let kind = DependencyKind(rawValue: type.uppercased()),
                node.field("lag") == nil, node.field("predecessor_lag") == nil,
                let lag = Int(node.field("lag_seconds") ?? "0"), (-31_557_600_000...31_557_600_000).contains(lag),
                paired[slot, default: []].insert(id).inserted
            else { builder.warnings.insert(.incomplete); continue }
            guard (file.map.ideas[slot].task?.predecessors.count ?? 0) < 4096 else {
                throw MapError.limitExceeded
            }
            let edge = TaskDependency(source: id, kind: kind, lag: lag)
            file.map.ideas[slot].task?.predecessors.append(edge)
        }
        var groups = [String: [IdeaID]]()
        var seen = [String: Set<IdeaID>]()
        for node in self["member"] {
            guard let key = node.field("cloud_id"), let i = owner(node, "mind_map_object_id") else {
                builder.warnings.insert(.incomplete); continue
            }
            let id = file.map.ideas[i].id
            if seen[key, default: []].insert(id).inserted { groups[key, default: []].append(id) }
        }
        var regions = file.map.boundaries
        for node in self["highlightcloud"] + self["cloud"] {
            guard let key = node.field("id"), let members = groups.removeValue(forKey: key) else {
                builder.warnings.insert(.incomplete); continue
            }
            var cloud = Boundary(members: members, title: node.field("name") ?? "")
            cloud.shape = .cloud
            cloud.includesDescendants = false
            cloud.ink = IMXStyle.color(node.field("cloud_line_colour"), or: cloud.ink)
            cloud.fill = IMXStyle.color(node.field("cloud_background_colour"), or: cloud.fill)
            if let gap = node.field("spacing").flatMap(Double.init), (0...1024).contains(gap) {
                cloud.padding = gap
            }
            regions.append(cloud)
        }
        if !groups.isEmpty { builder.warnings.insert(.incomplete) }
        file.map.boundaries = regions
        try attachments(to: &file, ids: ids, slots: slots, builder: builder)
    }
}
