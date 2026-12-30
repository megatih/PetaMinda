import AppKit
import MindaCore
import MindaRender
import SwiftUI

struct IdeaInspector: View {
    let editor: EditorSession
    @State private var title = ""
    @FocusState private var inTitle: Bool

    var body: some View {
        Form {
            if let idea = editor.current {
                Section(editor.selection.count > 1 ? "\(editor.selection.count) ideas" : "Idea") {
                    if editor.selection.count == 1 {
                        TextField("Title", text: $title, axis: .vertical)
                            .focused($inTitle)
                            .accessibilityIdentifier("inspector-title")
                            .lineLimit(1...5)
                            .onSubmit { submit(idea.id) }
                            .onChange(of: inTitle) { _, focused in if !focused { submit(idea.id) } }
                            .onChange(of: idea.id, initial: true) { _, _ in title = idea.title }
                            .onChange(of: idea.title) { _, value in title = value }
                    }
                    ColorPicker("Branch", selection: swatch(\.ink, name: "Branch Color"), supportsOpacity: false)
                    if idea.kind != .branch {
                        ColorPicker("Fill", selection: swatch(\.fill, name: "Fill Color"), supportsOpacity: false)
                    }
                    HStack {
                        ForEach(Array(editor.displayFile.map.theme.palette.prefix(9).enumerated()), id: \.offset) {
                            i, code in
                            Button {
                                editor.editSelection("Branch Color") { $0.style.ink = code }
                            } label: {
                                Circle().fill(Color(cgColor: .mapColor(code)))
                                    .overlay {
                                        if code == idea.style.ink {
                                            Image(systemName: "checkmark").font(.caption2.bold()).foregroundStyle(
                                                .white)
                                        }
                                    }
                                    .aspectRatio(1, contentMode: .fit)
                                    .frame(maxWidth: 22, maxHeight: 22)
                            }.buttonStyle(.plain).accessibilityLabel("Palette color \(i + 1), \(code)")
                        }
                    }
                }
                if editor.spaceActive { SpatialInspector(editor: editor, idea: idea).id(idea.id) }
                if let pane = editor.activeDiagram {
                    DiagramInspector(editor: editor, idea: idea, pane: pane).id(idea.id)
                }
                TaskInspector(editor: editor, idea: idea)
                DetailsInspector(editor: editor, idea: idea)
                Section("Text") {
                    FamilyChoice(name: "Family", family: style(\.fontFamily, default: "", name: "Font Family"))
                        .accessibilityIdentifier("idea-font")
                    ColorPicker("Color", selection: swatch(\.text, name: "Text Color"), supportsOpacity: false)
                    Stepper(value: style(\.fontSize, default: 17, name: "Text Size"), in: 6...240) {
                        LabeledContent("Size", value: "\(Int(idea.style.fontSize)) pt")
                    }
                    HStack {
                        Toggle("Bold", systemImage: "bold", isOn: style(\.bold, default: false, name: "Bold"))
                        Toggle(
                            "Italic", systemImage: "italic", isOn: style(\.italic, default: false, name: "Italic"))
                        Toggle(
                            "Underline", systemImage: "underline",
                            isOn: style(\.underline, default: false, name: "Underline"))
                    }
                    .toggleStyle(.button)
                    .labelStyle(.iconOnly)
                }
                TextFormatControls(editor: editor, idea: idea)
                PrecisionInspector(editor: editor, idea: idea).id(idea.id)
                if editor.canFold {
                    Button(idea.collapsed ? "Expand Branch" : "Collapse Branch") { editor.fold() }
                }
            }
            MapPictures(editor: editor)
            Section("Map") {
                LabeledContent("Ideas", value: editor.displayFile.map.ideas.count.formatted())
                LabeledContent("Pictures", value: editor.displayFile.map.pictures.count.formatted())
                LabeledContent("Theme") {
                    Button(editor.displayFile.map.theme.name + "…") {
                        editor.designSession = DesignSession(editor)
                    }
                    .lineLimit(1).help("Choose a theme or customize the current design")
                }
                if let version = editor.displayFile.map.metadata["model"] {
                    LabeledContent("Imported from", value: "IMX \(version)")
                }
            }
        }
        .formStyle(.grouped)
        .disabled(editor.draft != nil)
    }

    private func submit(_ id: IdeaID) {
        guard id == editor.primary, title != editor.current?.title, editor.selection.count == 1 else { return }
        editor.editSelection("Edit Idea") {
            $0.title = title; $0.richTitle = nil; $0.labelRuns = nil
        }
    }

    private func style<Value>(_ key: WritableKeyPath<IdeaStyle, Value>, default fallback: Value, name: String)
        -> Binding<Value>
    {
        Binding(
            get: { editor.current?.style[keyPath: key] ?? fallback },
            set: { value in
                editor.editSelection(name) { idea in idea.formatTitle { $0[keyPath: key] = value } }
            })
    }

    private func swatch(_ key: WritableKeyPath<IdeaStyle, String>, name: String) -> Binding<Color> {
        Binding(
            get: { Color(cgColor: .mapColor(editor.current?.style[keyPath: key] ?? "#000000")) },
            set: { color in
                guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return }
                let code = String(
                    format: "#%02X%02X%02X", Int(round(rgb.redComponent * 255)),
                    Int(round(rgb.greenComponent * 255)), Int(round(rgb.blueComponent * 255)))
                editor.editSelection(name) { idea in
                    if key == \IdeaStyle.text {
                        idea.formatTitle { $0.text = code }
                    } else {
                        idea.style[keyPath: key] = code
                    }
                }
            })
    }
}
