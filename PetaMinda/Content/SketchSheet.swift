import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI
import UniformTypeIdentifiers

private extension SketchTool {
    var symbol: String {
        switch self {
        case .select: "cursorarrow"
        case .pencil: "pencil"
        case .brush: "paintbrush.pointed"
        case .spray: "aqi.low"
        case .eraser: "eraser"
        case .line: "line.diagonal"
        case .rectangle: "rectangle"
        case .ellipse: "oval"
        case .polygon: "pentagon"
        case .text: "textformat"
        case .image: "photo"
        }
    }
    var title: String { rawValue.capitalized }
}

struct SketchSheet: View {
    let editor: EditorSession
    @Bindable var pad: SketchSession
    @State private var drawing = false
    @State private var grid = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Sketch").font(.title2.bold())
                Spacer()
                Button("Undo", systemImage: "arrow.uturn.backward", action: pad.undo)
                    .disabled(!pad.history.canUndo).keyboardShortcut("z")
                Button("Redo", systemImage: "arrow.uturn.forward", action: pad.redo)
                    .disabled(!pad.history.canRedo).keyboardShortcut("z", modifiers: [.command, .shift])
                Divider().frame(height: 16)
                Toggle("Grid", systemImage: "grid", isOn: $grid).toggleStyle(.button)
                Toggle(
                    "White Paper", systemImage: "square.fill",
                    isOn: Binding(
                        get: { pad.history.current.paper != nil }, set: { pad.paper($0 ? "#FFFFFF" : nil) })
                ).toggleStyle(.button)
                    .help("Include white paper in the saved image")
                Button("Clear", systemImage: "trash") { pad.clear() }.disabled(pad.history.current.marks.isEmpty)
            }
            HStack(spacing: 4) {
                ForEach(SketchTool.allCases, id: \.self) { tool in
                    Button(tool.title, systemImage: tool.symbol) {
                        if tool == .image { insertImage() } else { pad.choose(tool) }
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .font(.body.weight(.medium))
                    .foregroundStyle(pad.tool == tool ? Color.accentColor : .primary)
                    .frame(width: 31, height: 29)
                    .background(
                        pad.tool == tool ? Color.accentColor.opacity(0.14) : .clear, in: .rect(cornerRadius: 7)
                    )
                    .help(tool.title)
                    .accessibilityIdentifier("sketch-" + tool.rawValue)
                    .accessibilityAddTraits(pad.tool == tool ? [.isSelected] : [])
                }
                Spacer()
                ColorPicker(
                    "Ink",
                    selection: Binding(
                        get: { Color(cgColor: .mapColor(pad.paint.stroke)) },
                        set: { pad.paint.stroke = NSColor($0).mapHex ?? pad.paint.stroke }), supportsOpacity: false
                )
                .fixedSize()
                Toggle(
                    "Fill",
                    isOn: Binding(get: { pad.paint.fill != nil }, set: { pad.paint.fill = $0 ? "#A8DBD3" : nil })
                ).padding(.leading, 6)
                ColorPicker(
                    "Fill Color",
                    selection: Binding(
                        get: { Color(cgColor: .mapColor(pad.paint.fill ?? "#A8DBD3")) },
                        set: { pad.paint.fill = NSColor($0).mapHex }), supportsOpacity: false
                ).labelsHidden().disabled(pad.paint.fill == nil)
            }
            styleBar
            SketchPaper(pad: pad, grid: grid, drawing: $drawing)
            if let issue = pad.issue {
                HStack {
                    Text(issue).foregroundStyle(.red)
                    Spacer()
                    Button("Dismiss") { pad.issue = nil }
                }
            }
            HStack {
                Menu("Objects (\(pad.history.current.marks.count))") {
                    ForEach(Array(pad.history.current.marks.enumerated().reversed()), id: \.element.id) {
                        i, item in
                        Button("\(i+1) · \(item.tool.title)", systemImage: item.tool.symbol) {
                            pad.select(item.id)
                        }
                    }
                }.fixedSize().disabled(pad.history.current.marks.isEmpty)
                if pad.selected != nil {
                    Group {
                        Button("Send Backward", systemImage: "square.2.layers.3d.bottom.filled") {
                            pad.reorder(-1)
                        }.help("Send backward")
                        Button("Bring Forward", systemImage: "square.2.layers.3d.top.filled") { pad.reorder(1) }
                            .help("Bring forward")
                        Button("Shrink", systemImage: "minus.magnifyingglass") { pad.resize(0.9) }.help("Shrink")
                        Button("Enlarge", systemImage: "plus.magnifyingglass") { pad.resize(1.1) }.help("Enlarge")
                        Button("Delete", systemImage: "trash", role: .destructive) { pad.delete() }
                            .keyboardShortcut(.delete, modifiers: [])
                    }.labelStyle(.iconOnly)
                }
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Apply") { editor.commit(pad) }.keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("sketch-apply")
                    .disabled(pad.history.current.marks.isEmpty || !pad.polygon.isEmpty || drawing)
            }
        }
        .padding(18)
        .frame(minWidth: 710, idealWidth: 810, minHeight: 500, idealHeight: 660)
        .interactiveDismissDisabled()
    }

    @ViewBuilder private var styleBar: some View {
        HStack {
            if pad.tool == .text || pad.selected?.tool == .text {
                TextField("Sketch text", text: $pad.text).frame(minWidth: 120)
                Picker("Font", selection: $pad.paint.family) {
                    Text("System").tag("")
                    ForEach(NSFontManager.shared.availableFontFamilies, id: \.self) { Text($0) }
                }.frame(width: 145).labelsHidden()
                Stepper("\(Int(pad.paint.fontSize)) pt", value: $pad.paint.fontSize, in: 8...128)
                Toggle("Bold", systemImage: "bold", isOn: $pad.paint.bold).toggleStyle(.button).labelStyle(
                    .iconOnly)
                Toggle("Italic", systemImage: "italic", isOn: $pad.paint.italic).toggleStyle(.button).labelStyle(
                    .iconOnly)
            } else {
                Text("Width")
                Slider(value: $pad.paint.width, in: 1...48, step: 1).accessibilityLabel("Stroke width").frame(
                    maxWidth: 110)
                Text("\(Int(pad.paint.width)) pt").monospacedDigit().frame(width: 45)
                Divider().frame(height: 16)
            }
            Text("Opacity")
            Slider(value: $pad.paint.opacity, in: 0.05...1, step: 0.05).accessibilityLabel("Opacity").frame(
                maxWidth: 90)
            Text(Double(pad.paint.opacity).formatted(.percent.precision(.fractionLength(0)))).monospacedDigit()
            Spacer()
            if pad.selected != nil {
                Button("Apply Style") { pad.applyStyle() }
            } else if pad.tool == .polygon {
                Button("Start Over") { pad.cancelStroke() }.disabled(pad.polygon.isEmpty)
                Button("Close Polygon") { pad.closePolygon() }.disabled(pad.polygon.count < 3)
            } else {
                Text(pad.tool.title).foregroundStyle(.secondary)
            }
        }.frame(height: 24)
    }

    private func insertImage() {
        Task {
            guard let url = await LocalFiles.choose("Place", types: [.image]).first else { return }
            do { try pad.place(try await LocalFiles.read(url)) } catch { pad.issue = error.localizedDescription }
        }
    }
}

private struct SketchPaper: View {
    let pad: SketchSession
    let grid: Bool
    @Binding var drawing: Bool
    var body: some View {
        let content = pad.preview
        GeometryReader { proxy in
            let scale = min(proxy.size.width / content.size.width, proxy.size.height / content.size.height)
            let selected = pad.selected
            Canvas { context, size in
                context.scaleBy(x: scale, y: scale)
                context.withCGContext { cg in
                    SketchArtist.draw(content, in: cg)
                    if grid {
                        cg.setFillColor(.mapColor("#3260B1", alpha: 0.25))
                        for x in stride(from: 20, through: content.size.width, by: 20) {
                            for y in stride(from: 20, through: content.size.height, by: 20) {
                                cg.fillEllipse(in: CGRect(x: x - 1, y: y - 1, width: 2, height: 2))
                            }
                        }
                    }
                    if let selected {
                        cg.setStrokeColor(.mapColor("#1473E6"))
                        cg.setLineDash(phase: 0, lengths: [5, 4])
                        cg.setLineWidth(1.5 / scale)
                        cg.stroke(SketchArtist.bounds(selected).insetBy(dx: -4, dy: -4))
                    }
                }
            }
            .background(.white)
            .frame(width: content.size.width * scale, height: content.size.height * scale)
            .clipShape(.rect(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.separator, lineWidth: 0.6))
            .contentShape(.rect)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Sketch canvas")
            .accessibilityValue("\(content.marks.count) objects")
            .accessibilityIdentifier("sketch-surface")
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { value in
                    if !drawing {
                        pad.begin(at: scaled(value.startLocation, by: scale))
                        drawing = true
                    }
                    pad.drag(to: scaled(value.location, by: scale))
                }.onEnded { value in
                    pad.end(at: scaled(value.location, by: scale))
                    drawing = false
                }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
    private func scaled(_ point: CGPoint, by scale: CGFloat) -> CGPoint {
        let size = pad.history.current.size
        return CGPoint(x: min(size.width, max(0, point.x / scale)), y: min(size.height, max(0, point.y / scale)))
    }
}
