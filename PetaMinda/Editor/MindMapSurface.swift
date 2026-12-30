import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI
import UniformTypeIdentifiers

struct MindMapSurface: View {
    @Environment(\.layoutDirection) private var direction
    @Environment(\.openDocument) private var openDocument

    let editor: EditorSession

    var body: some View {
        VStack(spacing: 0) {
            if editor.shapePalette { ShapePalette(editor: editor); Divider() }
            drawingSurface
                .onChange(of: direction, initial: true) { _, direction in
                    editor.overviewOnLeft = direction == .rightToLeft
                }
        }
    }
    private var drawingSurface: some View {
        CanvasBridge(editor: editor)
            .onGeometryChange(for: CGSize.self, of: \.size) { size in editor.resize(size) }
            .frame(minWidth: 236, maxWidth: .infinity, minHeight: 135, maxHeight: .infinity)
            .overlay(alignment: .bottom) {
                GlassEffectContainer(spacing: 5) { CanvasAccessories(editor: editor) }
            }
            .overlay(alignment: .bottomTrailing) {
                if !editor.overviewFrame.isNull {
                    MapOverview(editor: editor).padding(.trailing, 16).padding(.bottom, 60)
                }
            }
            .overlay(alignment: .topLeading) {
                if editor.focusID != nil {
                    Button("Show Entire Map", systemImage: "arrow.up.left.and.arrow.down.right") {
                        editor.showMap()
                    }
                    .accessibilityIdentifier("leave-focus")
                    .buttonStyle(.glass)
                    .controlSize(.large)
                    .padding(14)
                    .disabled(editor.draft != nil)
                }
            }
            .overlay {
                if editor.dropTarget {
                    RoundedRectangle(cornerRadius: 16).strokeBorder(.tint, lineWidth: 3).padding(6)
                }
            }
            .dropDestination(for: MapDrop.self, isEnabled: editor.draft == nil && !editor.locking) {
                items, session in
                let location = session.location
                guard let first = items.first else { return }
                if case .stencil(let transfer) = first {
                    guard items.count == 1 else { return }
                    editor.dropStencil(transfer, at: location)
                    return
                }
                guard case .url(let url) = first, url.isFileURL else { return }
                if UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true {
                    let point = editor.camera.world(location)
                    let target = editor.scene?.hit(point)
                    Task {
                        let revision = editor.document.revision
                        do {
                            let data = try await LocalFiles.read(url)
                            guard revision == editor.document.revision else { throw LocalIssue.stale }
                            try editor.dropImage(data, at: point, target: target)
                        } catch is CancellationError {} catch { editor.issue = error.localizedDescription }
                    }
                } else {
                    Task { await open(url) }
                }
            }
            .onDropSessionUpdated { session in
                switch session.phase {
                case .entering, .active: editor.dropTarget = true
                default: editor.dropTarget = false
                }
            }
    }

    private func open(_ url: URL) async {
        let grant = url.startAccessingSecurityScopedResource()
        defer { if grant { url.stopAccessingSecurityScopedResource() } }
        do { try await openDocument(at: url) } catch is CancellationError {} catch {
            editor.issue = error.localizedDescription
        }
    }
}

private struct CanvasAccessories: View {
    let editor: EditorSession
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                if editor.tool != .select {
                    HStack(spacing: 8) {
                        Label(editor.tool.hint, systemImage: editor.tool.symbol)
                        Button("Done") { editor.useTool(.select) }
                            .buttonStyle(.borderless).fontWeight(.medium)
                    }.font(.callout).padding(.horizontal, 14).frame(height: 32)
                        .canvasControl().fixedSize()
                } else if editor.displayFile.map.ideas.count == 1 {
                    HStack(spacing: 7) {
                        Image(systemName: "keyboard")
                        Text(BranchShortcut.current.canvasHint)
                    }
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 14)
                    .frame(height: 32)
                    .canvasControl(interactive: false).allowsHitTesting(false)
                    .fixedSize()
                }
                Spacer(minLength: 14)
                controls
            }
            controls
        }
        .padding(16)
    }

    private var controls: some View {
        HStack(spacing: 2) {
            Button("Zoom Out", systemImage: "minus") { editor.zoom(1 / 1.2) }
                .help("Zoom out")
            Menu {
                Button("Zoom to Fit") { editor.fit() }
                Divider()
                ForEach([25, 50, 75, 100, 125, 150, 200, 400], id: \.self) { percent in
                    Button("\(percent)%") { editor.zoom(CGFloat(percent) / (100 * editor.camera.scale)) }
                }
            } label: {
                Text(editor.camera.percentage)
                    .monospacedDigit()
                    .frame(minWidth: 48)
            }
            .accessibilityLabel("Zoom level")
            .accessibilityValue(editor.camera.percentage)
            .accessibilityIdentifier("map-zoom")
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            Button("Zoom In", systemImage: "plus") { editor.zoom(1.2) }.help("Zoom in")
            Divider().frame(height: 14).padding(.horizontal, 4)
            Button("Zoom to Fit", systemImage: "viewfinder") { editor.fit() }
                .help("Fit the entire map")
                .accessibilityIdentifier("fit-map")
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .controlSize(.regular)
        .padding(.horizontal, 12)
        .frame(height: 32)
        .canvasControl()
        .fixedSize()
    }
}
