import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

struct MapOutline: View {
    @Bindable var editor: EditorSession

    private var rows: [Idea] {
        guard let index = editor.scene?.layout.index else { return [] }
        let file = editor.displayFile
        return index.visible.compactMap { id in
            guard let slot = index.positions[id] else { return nil }
            let idea = file.map.ideas[slot]
            return editor.search.isEmpty || idea.title.localizedStandardContains(editor.search) ? idea : nil
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            List(
                selection: Binding(
                    get: { editor.primary },
                    set: { id in
                        if let id { editor.select(id, reveal: true) }
                    })
            ) {
                Section("Outline") {
                    ForEach(rows) { idea in
                        HStack(spacing: 6) {
                            if editor.scene?.layout.index.children[idea.id] != nil {
                                Button(
                                    idea.collapsed ? "Expand" : "Collapse",
                                    systemImage: idea.collapsed ? "chevron.right" : "chevron.down"
                                ) {
                                    editor.select(idea.id)
                                    editor.fold()
                                }
                                .labelStyle(.iconOnly)
                                .buttonStyle(.plain)
                                .font(.caption2.bold())
                                .frame(width: 12)
                            } else {
                                Color.clear.frame(width: 12, height: 8)
                            }
                            Circle().fill(Color(cgColor: .mapColor(idea.style.ink)))
                                .frame(width: 9, height: 9)
                            Text(idea.title.isEmpty ? "Untitled idea" : idea.title)
                                .lineLimit(2)
                                .fontWeight(idea.parent == nil ? .semibold : .regular)
                        }
                        .padding(.leading, CGFloat(min(editor.scene?.layout.index.depth[idea.id] ?? 0, 8)) * 11)
                        .tag(idea.id)
                        .id(idea.id)
                        .accessibilityIdentifier("outline-\(idea.id)")
                        .accessibilityAction(named: "Edit") {
                            editor.select(idea.id, reveal: true)
                            editor.rename()
                        }
                        .contextMenu {
                            Button("Edit Idea") {
                                editor.select(idea.id); editor.rename()
                            }
                            Button("Add Branch") {
                                editor.select(idea.id); editor.insert()
                            }
                        }
                    }
                }
            }
            .listStyle(.sidebar)
            .searchable(text: $editor.search, placement: .sidebar, prompt: "Find an idea")
            .overlay {
                if !editor.search.isEmpty && rows.isEmpty { ContentUnavailableView.search(text: editor.search) }
            }
            .onChange(of: editor.primary) { _, id in if let id { proxy.scrollTo(id) } }
            .accessibilityIdentifier("map-outline")
        }
    }
}
