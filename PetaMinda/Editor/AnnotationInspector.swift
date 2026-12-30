import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

extension Binding where Value == String {
    @MainActor var swatch: Binding<Color> {
        Binding<Color>(
            get: { Color(cgColor: .mapColor(wrappedValue)) },
            set: { value in
                guard let rgb = NSColor(value).usingColorSpace(.sRGB) else { return }
                let channel: (CGFloat) -> Int = { Int((Swift.min(1, Swift.max(0, $0)) * 255).rounded()) }
                wrappedValue = String(
                    format: "#%02X%02X%02X", channel(rgb.redComponent), channel(rgb.greenComponent),
                    channel(rgb.blueComponent))
            })
    }
}

struct AnnotationInspector: View {
    let editor: EditorSession
    @State private var title = ""
    @FocusState private var nameActive: Bool

    private var savedTitle: String {
        editor.selectedConnection?.title ?? editor.selectedBoundary?.title ?? ""
    }

    var body: some View {
        Form {
            Section(editor.selectedBoundary == nil ? "Relationship" : "Boundary") {
                TextField("Label", text: $title)
                    .focused($nameActive)
                    .onSubmit(commitTitle)
                    .onChange(of: nameActive) { _, focused in if !focused { commitTitle() } }
                    .onChange(of: savedTitle, initial: true) { _, updated in title = updated }
                    .accessibilityIdentifier("annotation-title")
                if let boundary = editor.selectedBoundary {
                    boundaryStyle(boundary)
                } else if let line = editor.selectedConnection {
                    relationshipStyle(line)
                }
            }
            if let boundary = editor.selectedBoundary {
                membership(boundary)
            }
            if let line = editor.selectedConnection {
                endpointSection(line)
            }
            Section {
                Button("Return to Ideas", systemImage: "arrow.turn.up.left") {
                    editor.annotation = nil; editor.focusActive()
                }
                Button(
                    editor.selectedBoundary == nil ? "Delete Relationship" : "Delete Boundary",
                    systemImage: "trash", role: .destructive
                ) { editor.deleteAnnotation() }
                .accessibilityIdentifier("remove-annotation")
            }
        }
        .formStyle(.grouped)
    }

    private func commitTitle() {
        guard title != savedTitle else { return }
        if editor.selectedBoundary != nil {
            editor.changeBoundary("Label Boundary") { $0.title = title }
        } else {
            editor.changeConnection("Label Relationship") { $0.title = title }
        }
    }

    private func group<T>(_ key: WritableKeyPath<Boundary, T>, _ saved: Boundary) -> Binding<T> {
        Binding(
            get: { (editor.selectedBoundary ?? saved)[keyPath: key] },
            set: { value in
                guard editor.selectedBoundary?.id == saved.id else { return }
                editor.changeBoundary("Format Boundary") { $0[keyPath: key] = value }
            })
    }

    private func line<T>(_ key: WritableKeyPath<Connection, T>, _ saved: Connection) -> Binding<T> {
        Binding(
            get: { (editor.selectedConnection ?? saved)[keyPath: key] },
            set: { value in
                guard editor.selectedConnection?.id == saved.id else { return }
                editor.changeConnection("Format Relationship") { $0[keyPath: key] = value }
            })
    }

    @ViewBuilder private func boundaryStyle(_ b: Boundary) -> some View {
        Picker("Shape", selection: group(\.shape, b)) {
            ForEach(BoundaryShape.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
        }
        ColorPicker("Fill", selection: group(\.fill, b).swatch, supportsOpacity: false)
        Stepper(
            "Opacity \(Int((b.fillOpacity*100).rounded()))%", value: group(\.fillOpacity, b), in: 0...1, step: 0.05
        )
        Stepper("Padding \(Int(b.padding))", value: group(\.padding, b), in: 0...256, step: 2)
        stroke(
            color: group(\.ink, b), weight: group(\.width, b), pattern: group(\.pattern, b),
            layer: group(\.layer, b))
        labelStyle(group(\.labelStyle, b))
    }

    @ViewBuilder private func membership(_ b: Boundary) -> some View {
        Section("Members") {
            Toggle("Include descendants", isOn: group(\.includesDescendants, b))
            Menu("Add or Remove Ideas") {
                ForEach(visibleIdeas) { idea in
                    let member = b.members.contains(idea.id)
                    Button(
                        idea.title.isEmpty ? "Untitled" : idea.title, systemImage: member ? "checkmark" : "plus"
                    ) {
                        editor.toggleMember(idea.id)
                    }.disabled(member && b.members.count == 1)
                }
            }
            ForEach(b.members, id: \.self) { id in
                if let item = editor.displayFile.map.idea(id) {
                    HStack {
                        Text(item.title).lineLimit(1)
                        Spacer()
                        Button("Remove \(item.title)", systemImage: "minus.circle") { editor.toggleMember(id) }
                            .disabled(b.members.count <= 1).buttonStyle(.borderless).labelStyle(.iconOnly)
                    }
                }
            }
        }
    }

    private var visibleIdeas: [Idea] {
        guard let index = editor.scene?.layout.index else { return [] }
        let map = editor.presentedMap
        return index.visible.compactMap { index.positions[$0].map { map.ideas[$0] } }
    }

    @ViewBuilder private func relationshipStyle(_ link: Connection) -> some View {
        Picker("Route", selection: line(\.paint.route, link)) {
            ForEach(LinkRoute.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
        }
        stroke(
            color: line(\.ink, link), weight: line(\.width, link), pattern: line(\.paint.pattern, link),
            layer: line(\.layer, link))
        Stepper(
            "Opacity \(Int((link.paint.opacity*100).rounded()))%", value: line(\.paint.opacity, link),
            in: 0.05...1, step: 0.05)
        labelStyle(line(\.paint.labelStyle, link))
        if link.paint.route == .curved {
            Button("Reset Bend") {
                editor.changeConnection("Reset Bend") {
                    $0.relative = true; $0.points = []
                }
            }
            .disabled(link.relative && link.points.isEmpty)
        }
    }

    private func endpointSection(_ link: Connection) -> some View {
        Section("Ends") {
            Picker("Start", selection: line(\.paint.start, link)) {
                ForEach(LinkMarker.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
            }
            Stepper("Size \(Int(link.paint.startSize))", value: line(\.paint.startSize, link), in: 1...128)
                .disabled(link.paint.start == .none)
            Picker("End", selection: line(\.arrowhead, link)) {
                ForEach(LinkMarker.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0.rawValue) }
            }
            Stepper("Size \(Int(link.paint.endSize))", value: line(\.paint.endSize, link), in: 1...128).disabled(
                link.arrowhead == "none")
            Button("Reverse Direction", systemImage: "arrow.left.arrow.right") {
                editor.changeConnection("Reverse Relationship") { item in
                    let prior = item.from
                    item.from = item.to
                    item.to = prior
                    if item.relative {
                        item.points = item.points.reversed().map { CGPoint(x: 1 - $0.x, y: -$0.y) }
                    } else {
                        item.points.reverse()
                    }
                }
            }
        }
    }

    @ViewBuilder private func stroke(
        color: Binding<String>, weight: Binding<CGFloat>, pattern: Binding<LinePattern>, layer: Binding<Int>
    ) -> some View {
        ColorPicker("Line", selection: color.swatch, supportsOpacity: false)
        Picker("Stroke", selection: pattern) {
            Text("Solid").tag(LinePattern.solid)
            Text("Dashes").tag(LinePattern.dashed)
            Text("Dots").tag(LinePattern.dots)
            Text("Dash and Dot").tag(LinePattern.dashDot)
        }
        Stepper("Width \(Double(weight.wrappedValue).formatted())", value: weight, in: 0.5...48, step: 0.5)
        Stepper("Layer \(layer.wrappedValue)", value: layer, in: -100...100)
    }

    private func labelStyle(_ style: Binding<IdeaStyle>) -> some View {
        DisclosureGroup("Label Style") {
            FamilyChoice(name: "Family", family: style.fontFamily)
            ColorPicker("Text", selection: style.text.swatch, supportsOpacity: false)
            ColorPicker("Background", selection: style.fill.swatch, supportsOpacity: false)
            Stepper("Size \(Int(style.wrappedValue.fontSize)) pt", value: style.fontSize, in: 6...240)
            HStack {
                Toggle("Bold", systemImage: "bold", isOn: style.bold)
                Toggle("Italic", systemImage: "italic", isOn: style.italic)
                Toggle("Underline", systemImage: "underline", isOn: style.underline)
            }.toggleStyle(.button).labelStyle(.iconOnly)
            Picker("Alignment", selection: style.alignment) {
                Text("Left").tag("left")
                Text("Center").tag("center")
                Text("Right").tag("right")
            }
        }
    }
}
