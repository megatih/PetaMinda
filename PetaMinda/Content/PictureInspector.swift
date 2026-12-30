import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

struct ImageMenu: View {
    let editor: EditorSession?
    @FocusedValue(\.libraryPanel) private var library
    var body: some View {
        Button("Illustrations…", systemImage: "photo.stack") { library?.wrappedValue = .illustrations }
            .keyboardShortcut("j", modifiers: [.shift, .command])
            .disabled(library == nil || library?.wrappedValue != nil || editor?.locking == true)
        Button("Attach Picture…", systemImage: "photo") {
            if let id = editor?.primary { editor?.chooseImage(.attached(id)) }
        }
        .keyboardShortcut("i", modifiers: [.command, .option, .shift]).disabled(editor?.primary == nil)
        Button("Insert Floating Picture…", systemImage: "photo.on.rectangle") {
            if let editor { editor.chooseImage(.floating(editor.defaultImagePoint)) }
        }
        Menu("Idea Artwork", systemImage: "photo.artframe") {
            Button("Choose Image…") {
                if let id = editor?.primary { editor?.chooseImage(.idea(id)) }
            }
            Button("Clear Image") {
                if let id = editor?.primary {
                    editor?.edit("Clear Idea Image") { try $0.map.modify(id) { $0.imageKey = nil } }
                }
            }.disabled(editor?.current?.imageKey == nil)
        }.disabled(editor?.current?.kind != .central && editor?.current?.kind != .box)
        Menu("Map Background", systemImage: "rectangle.inset.filled") {
            Button("Choose Image…") { editor?.chooseImage(.background) }
            Button("Clear Background") { editor?.edit("Clear Background") { $0.map.backdrop = nil } }
                .disabled(editor?.displayFile.map.backdrop == nil)
        }
    }
}

struct PictureInspector: View {
    let editor: EditorSession
    let picture: MindaCore.Picture
    @State private var lock = true
    @State private var caption = ""
    @FocusState private var typing: Bool
    @State private var alternative = ""
    @FocusState private var describing: Bool
    var body: some View {
        Form {
            Section("Picture") {
                if picture.sourceType == .table || picture.workbook != nil {
                    Button("Edit Table…", systemImage: "tablecells") { editor.startTable(picture) }
                        .accessibilityIdentifier("edit-table")
                    if let key = picture.workbook, let data = editor.displayFile.resources[key] {
                        Button("Save Original Workbook…", systemImage: "square.and.arrow.up") {
                            Task {
                                do { try await LocalFiles.save(data, name: "Original.xls") } catch {
                                    editor.issue = error.localizedDescription
                                }
                            }
                        }
                    }
                }
                if picture.sourceType == .sketch {
                    Button("Edit Sketch…", systemImage: "scribble") { editor.startSketch(picture) }
                        .accessibilityIdentifier("edit-sketch")
                }
                TextField("Caption", text: $caption)
                    .accessibilityIdentifier("picture-caption").focused($typing)
                    .onChange(of: picture.caption, initial: true) { _, value in caption = value }
                    .onChange(of: typing) { _, focus in if !focus { submit() } }
                    .onSubmit(submit)
                TextField("Alt text", text: $alternative)
                    .accessibilityIdentifier("picture-description")
                    .accessibilityLabel("Alternative text")
                    .help(
                        alternative.isEmpty
                            ? "Describe the image for people who use a screen reader." : alternative
                    )
                    .focused($describing)
                    .onChange(of: picture.alternateText, initial: true) { _, value in alternative = value ?? "" }
                    .onChange(of: describing) { _, focus in if !focus { submitAlternative() } }
                    .onSubmit(submitAlternative)
                Button("Replace Image…", systemImage: "photo") { editor.chooseImage(.replace(picture.id)) }
                Button("Save Image…", systemImage: "square.and.arrow.up") { editor.savePicture(picture) }
            }
            Section("Position") {
                Picker(
                    "Attached to",
                    selection: Binding(
                        get: { picture.owner },
                        set: { owner in
                            editor.edit("Attach Picture") { try $0.map.attachPicture(picture.id, to: owner) }
                        })
                ) {
                    Text("Floating").tag(nil as String?)
                    ForEach(editor.displayFile.map.ideas) { item in
                        Text(item.title.isEmpty ? "Untitled" : item.title).tag(Optional(item.id))
                    }
                }
                if let rect = editor.scene?.layout.frame(for: picture, in: editor.displayFile.map) {
                    MeasureEntry(name: "Center X", value: rect.midX) { x in
                        editor.adjustPicture("Move Picture") {
                            $0.move(by: CGSize(width: x - rect.midX, height: 0))
                        }
                    }
                    MeasureEntry(name: "Center Y", value: rect.midY) { y in
                        editor.adjustPicture("Move Picture") {
                            $0.move(by: CGSize(width: 0, height: y - rect.midY))
                        }
                    }
                }
                if picture.relative {
                    MeasureEntry(name: "Along Branch", value: picture.frame.origin.x, range: 0...1) { x in
                        editor.adjustPicture("Position Picture") { $0.frame.origin.x = x }
                    }
                    Toggle(
                        "Follow Curve",
                        isOn: Binding(
                            get: { picture.followsBranch == true },
                            set: { on in
                                editor.adjustPicture("Align Picture") { $0.followsBranch = on }
                            }))
                }
                MeasureEntry(name: "Angle", value: picture.rotation, range: -360...360) { angle in
                    editor.adjustPicture("Rotate Picture") { $0.rotation = angle }
                }
                Stepper(
                    "Layer \(picture.layer)",
                    value: Binding(
                        get: { picture.layer },
                        set: { layer in
                            editor.adjustPicture("Picture Layer") { $0.layer = layer }
                        }), in: -100...100)
            }
            Section("Size") {
                MeasureEntry(name: "Width", value: picture.frame.width, range: 1...10000) {
                    adjust($0, width: true)
                }
                MeasureEntry(name: "Height", value: picture.frame.height, range: 1...10000) {
                    adjust($0, width: false)
                }
                Toggle("Keep Aspect Ratio", isOn: $lock)
            }
            Section {
                Button("Return to Ideas", systemImage: "arrow.uturn.backward") { editor.pictureID = nil }
                Button("Delete Picture", systemImage: "trash", role: .destructive) { editor.delete() }
                    .accessibilityIdentifier("delete-picture")
            }
        }.formStyle(.grouped)
    }
    private func adjust(_ value: CGFloat, width: Bool) {
        var size = picture.frame.size
        if width {
            if lock { size.height = max(1, min(10000, size.height * value / max(1, size.width))) }
            size.width = value
        } else {
            if lock { size.width = max(1, min(10000, size.width * value / max(1, size.height))) }
            size.height = value
        }
        editor.adjustPicture("Resize Picture") { $0.resize(to: size) }
    }
    private func submitAlternative() {
        guard editor.pictureID == picture.id else { return }
        let text = alternative.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.utf8.count <= 4096 else {
            alternative = picture.alternateText ?? ""
            editor.issue = "Enter a shorter description."
            return
        }
        alternative = text
        guard text != (picture.alternateText ?? "") else { return }
        editor.adjustPicture("Image Description") { $0.alternateText = text.isEmpty ? nil : text }
    }
    private func submit() {
        guard editor.pictureID == picture.id, caption != picture.caption else { return }
        editor.adjustPicture("Picture Caption") { $0.caption = caption }
    }
}

struct MapPictures: View {
    let editor: EditorSession
    var body: some View {
        let map = editor.displayFile.map
        if !map.pictures.isEmpty || map.backdrop != nil {
            Section("Pictures") {
                if !map.pictures.isEmpty {
                    Menu("Select Picture", systemImage: "photo.on.rectangle") {
                        ForEach(Array(map.pictures.enumerated()), id: \.element.id) { index, item in
                            let title =
                                item.caption.isEmpty ? (item.alternateText ?? "Picture \(index+1)") : item.caption
                            Button(title) { editor.selectPicture(item.id) }
                                .disabled(editor.scene?.pictureBounds[item.id] == nil)
                        }
                    }
                }
                if let backdrop = map.backdrop {
                    Picker(
                        "Background",
                        selection: Binding(
                            get: { backdrop.mode },
                            set: { value in
                                editor.edit("Background Fit") { $0.map.backdrop?.mode = value }
                            })
                    ) {
                        ForEach(MapBackdrop.SizeMode.allCases, id: \.self) { mode in
                            Text(mode.rawValue.capitalized).tag(mode)
                        }
                    }
                    if backdrop.mode == .tile {
                        MeasureEntry(name: "Tile Width", value: backdrop.tileSize, range: 16...8192) { width in
                            editor.edit("Tile Width") { $0.map.backdrop?.tileSize = width }
                        }
                    }
                    Stepper(
                        "Opacity \(Int(backdrop.opacity*100))%",
                        value: Binding(
                            get: { backdrop.opacity },
                            set: { value in
                                editor.edit("Background Opacity") { $0.map.backdrop?.opacity = value }
                            }), in: 0...1, step: 0.05)
                    Button("Clear Background") { editor.edit("Clear Background") { $0.map.backdrop = nil } }
                }
            }
        }
    }
}
