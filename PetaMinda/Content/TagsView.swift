import MindaCore
import MindaRender
import SwiftUI

struct TagsView: View {
    let editor: EditorSession
    @State private var editing = MapTag(name: "")
    @State private var search = ""
    @State private var deleting: MapTag?

    private var available: [MapTag] {
        editor.displayFile.map.tags.filter {
            search.isEmpty || $0.name.localizedStandardContains(search)
                || $0.group.localizedStandardContains(search)
        }.sorted {
            ($0.group.lowercased(), $0.name.lowercased()) < ($1.group.lowercased(), $1.name.lowercased())
        }
    }
    private var selection: [Idea] {
        let chosen = Set(editor.selection)
        return editor.displayFile.map.ideas.filter { chosen.contains($0.id) }
    }

    private var creating: Bool { !editor.displayFile.map.tags.contains { $0.id == editing.id } }
    var body: some View {
        VStack(spacing: 14) {
            TextField("Find a tag or group", text: $search)
            let selected = selection
            List {
                ForEach(available) { tag in
                    let count = selected.filter { $0.content.tagIDs.contains(tag.id) }.count
                    HStack {
                        let marked = count == selected.count
                        Button {
                            editor.edit("Apply Tag") { file in
                                try file.map.setTag(tag.id, on: Set(editor.selection), enabled: !marked)
                            }
                        } label: {
                            Image(
                                systemName: marked
                                    ? "checkmark.square.fill" : count > 0 ? "minus.square.fill" : "square"
                            )
                            .foregroundStyle(marked ? Color.accentColor : Color.secondary)
                            Circle().fill(Color(cgColor: .mapColor(tag.color))).frame(width: 11, height: 11)
                            Text(tag.name)
                            if !tag.group.isEmpty { Text(tag.group).foregroundStyle(.secondary) }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(tag.name)
                        .accessibilityValue(
                            marked ? "All selected" : count > 0 ? "Some selected" : "None selected")
                        Spacer()
                        Button("Edit", systemImage: "pencil") { editing = tag }.labelStyle(.iconOnly).help(
                            "Edit tag")
                        Button("Delete", systemImage: "trash", role: .destructive) { deleting = tag }
                            .labelStyle(.iconOnly).help("Delete tag")
                    }.padding(.vertical, 4)
                }
            }.listStyle(.inset).buttonStyle(.borderless)
                .overlay {
                    if available.isEmpty {
                        ContentUnavailableView(
                            search.isEmpty ? "No Tags" : "No Matching Tags", systemImage: "tag",
                            description: Text("Create a tag below to organize the selected ideas."))
                    }
                }
                .clipShape(.rect(cornerRadius: 12))
                .confirmationDialog(
                    "Remove this tag from every idea?",
                    isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                    presenting: deleting
                ) { tag in
                    Button("Delete \(tag.name)", role: .destructive) {
                        editor.edit("Delete Tag") { $0.map.removeTag(tag.id) }
                        if editing.id == tag.id { editing = MapTag(name: "") }
                    }
                }
            HStack {
                ColorPicker(
                    "Tag Color",
                    selection: Binding(
                        get: { Color(cgColor: .mapColor(editing.color)) },
                        set: { editing.color = NSColor($0).mapHex ?? editing.color }), supportsOpacity: false
                ).labelsHidden()
                TextField("Tag name", text: $editing.name).accessibilityIdentifier("tag-name").onSubmit(save)
                TextField("Group (optional)", text: $editing.group).onSubmit(save)
                if !creating { Button("Cancel") { editing = MapTag(name: "") } }
                Button(creating ? "Add Tag" : "Save", action: save)
                    .disabled(editing.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("save-tag")
            }
        }
    }

    private func save() {
        var tag = editing
        tag.name = tag.name.trimmingCharacters(in: .whitespacesAndNewlines)
        tag.group = tag.group.trimmingCharacters(in: .whitespacesAndNewlines)
        let newTag = creating
        guard !tag.name.isEmpty else { return }
        let duplicate = editor.displayFile.map.tags.contains {
            $0.id != tag.id && $0.group.lowercased() == tag.group.lowercased()
                && $0.name.lowercased() == tag.name.lowercased()
        }
        guard !duplicate else { editor.issue = "There’s already a tag with this name in the group."; return }
        if editor.edit(
            newTag ? "Add Tag" : "Edit Tag",
            { file in
                try file.map.update(tag: tag)
                if newTag { try file.map.setTag(tag.id, on: Set(editor.selection), enabled: true) }
            })
        {
            editing = MapTag(name: "")
            search = ""
        }
    }
}
