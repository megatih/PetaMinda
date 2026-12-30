import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @State private var libraryPanel: LibraryRoute?
    @State private var choosingOutline = false
    @State private var editor: EditorSession
    @Environment(\.documentConfiguration) private var documentConfiguration
    @Environment(\.undoManager) private var undo
    @Environment(\.openDocument) private var openDocument

    init(document: MapDocument) {
        _editor = State(initialValue: EditorSession(document: document))
    }

    var body: some View {
        @Bindable var editor = editor
        NavigationSplitView(columnVisibility: $editor.columns) {
            MapOutline(editor: editor)
                .navigationSplitViewColumnWidth(min: 175, ideal: 245, max: 410)
        } detail: {
            VStack(spacing: 0) {
                if editor.find.visible { FindBar(editor: editor, state: editor.find) }
                WorkspaceStack(editor: editor) { mapSurface }
            }
            .inspector(isPresented: $editor.inspector) {
                Group {
                    if editor.slidesActive {
                        PresentationInspector(editor: editor, show: editor.presentation)
                    } else if let picture = editor.selectedPicture {
                        PictureInspector(editor: editor, picture: picture).id(picture.id)
                    } else if let object = editor.annotation {
                        AnnotationInspector(editor: editor).id(object)
                    } else {
                        IdeaInspector(editor: editor)
                    }
                }
                .inspectorColumnWidth(min: 240, ideal: 275, max: 420)
            }
            .toolbar(id: "map-editor") { EditorTools(editor: editor) }
        }
        .frame(minWidth: 650, minHeight: 425)
        .disabled(editor.locking)
        .focusedSceneValue(editor)
        .modifier(LibraryFlow(panel: $libraryPanel, editor: editor))
        .modifier(OutlineImportFlow(choosing: $choosingOutline))
        .modifier(PlanDialogs(editor: editor))
        .sheet(isPresented: $editor.browsingVersions) {
            if let source = editor.sourceURL { VersionsSheet(source: source).presentationSizing(.fitted) }
        }
        .sheet(item: $editor.titleDraft) { draft in
            StyledTitleSheet(editor: editor, draft: draft).presentationSizing(.fitted)
        }
        .sheet(item: $editor.branchChoice) { choice in
            BranchChoiceSheet(editor: editor, choice: choice).presentationSizing(.fitted)
        }
        .sheet(item: $editor.designSession) { session in
            DesignSheet(editor: editor, session: session).presentationSizing(.fitted)
        }
        .sheet(isPresented: $editor.changingPassword) { PasswordSheet(editor: editor) }
        .sheet(isPresented: $editor.printSetup) { PrintSheet(editor: editor).presentationSizing(.fitted) }
        .sheet(isPresented: $editor.exportingMap) { MapExportSheet(editor: editor) }
        .sheet(item: $editor.spelling) { review in SpellingSheet(review: review) }
        .sheet(item: $editor.table) { grid in TableSheet(editor: editor, grid: grid) }
        .sheet(item: $editor.sketch) { pad in SketchSheet(editor: editor, pad: pad) }
        .sheet(item: $editor.contentTool) { tool in IdeaContentView(editor: editor, tool: tool) }
        .onChange(of: documentConfiguration?.fileURL, initial: true) { _, url in editor.sourceURL = url }
        .onChange(of: undo, initial: true) { _, manager in editor.undo = manager }
        .onChange(of: editor.document.revision, initial: true) { _, _ in editor.synchronize() }
        .alert(
            "Couldn’t complete the change",
            isPresented: Binding(
                get: { editor.contentTool == nil && editor.issue != nil }, set: { if !$0 { editor.issue = nil } }
            )
        ) {
            Button("OK", role: .cancel) { editor.issue = nil }
        } message: {
            Text(editor.issue ?? "")
        }
    }

    private var mapSurface: some View {
        VStack(spacing: 0) {
            if editor.shapePalette { ShapePalette(editor: editor); Divider() }
            drawingSurface
        }
    }
    private var drawingSurface: some View {
        CanvasBridge(editor: editor)
            .onGeometryChange(for: CGSize.self, of: \.size) { size in editor.resize(size) }
            .frame(minWidth: 236, maxWidth: .infinity, minHeight: 135, maxHeight: .infinity)
            .overlay(alignment: .bottom) { CanvasAccessories(editor: editor) }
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
                    .buttonStyle(.borderless)
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 13)
                    .frame(height: 32)
                    .background(.regularMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(.quaternary))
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

private struct EditorTools: CustomizableToolbarContent {
    @Bindable var editor: EditorSession
    var body: some CustomizableToolbarContent {
        ToolbarItem(id: "workspace", placement: .primaryAction) {
            WorkspacePicker(editor: editor, mode: editor.spaces.active)
        }
        ToolbarItem(id: "branch", placement: .primaryAction) {
            if editor.slidesActive {
                Menu("Add Slides", systemImage: "plus") { AddSlidesMenu(editor: editor) }.disabled(
                    editor.draft != nil)
            } else if editor.activeSchedule != nil {
                Button("Add Task…", systemImage: "plus") { editor.newPlan(.task) }
                    .help("Add a scheduled idea").accessibilityIdentifier("add-task")
                    .disabled(editor.draft != nil)
            } else {
                Button("Add Branch", systemImage: "plus") { editor.insert() }
                    .help("Add a child branch (Tab)")
                    .accessibilityIdentifier("add-branch")
                    .disabled(!editor.canStructure)
            }
        }
        ToolbarItem(id: "box", placement: .primaryAction) {
            if editor.spaceActive {
                Button("Choose 3D Object…", systemImage: "cube") {
                    editor.space.library = true
                }.accessibilityIdentifier("space-library").disabled(!editor.ready).help("Choose a 3D object")
            } else if editor.slidesActive {
                Button("Play Presentation", systemImage: "play.fill") { editor.play() }
                    .disabled(editor.presentation.scene == nil || editor.draft != nil)
                    .accessibilityIdentifier("play-show")
                    .help("Play from the current slide. Press Escape to exit.")
            } else if editor.activeSchedule != nil {
                Button("Add Milestone…", systemImage: "diamond") { editor.newPlan(.milestone) }
                    .help("Add a milestone").accessibilityIdentifier("add-milestone").disabled(editor.draft != nil)
            } else {
                Button("Add Box", systemImage: "plus.rectangle") { editor.insert(kind: .box) }
                    .help("Add a box (Option-Tab)")
                    .disabled(!editor.canStructure)
            }
        }
        ToolbarItem(id: "drawing", placement: .primaryAction) {
            if editor.spaceActive {
                Menu("3D Options", systemImage: "slider.horizontal.3") { SpatialOptions(editor: editor) }
                    .disabled(editor.draft != nil).help("Camera, sky and display settings")
            } else if editor.slidesActive {
                Menu("Presentation Options", systemImage: "slider.horizontal.3") {
                    PresentationMenu(editor: editor)
                }
            } else if let pane = editor.activeSchedule {
                Menu("Planning", systemImage: "slider.horizontal.3") { PlanningMenu(editor: editor, pane: pane) }
                    .help("Timeline settings, columns and task actions")
            } else if let pane = editor.activeDiagram {
                Menu(pane.workspace.name + " Options", systemImage: "slider.horizontal.3") {
                    DiagramActions(editor: editor, pane: pane)
                }.help("Change layout and appearance")
                    .disabled(editor.draft != nil)
            } else {
                Menu {
                    DrawingMenu(editor: editor)
                } label: {
                    Label(
                        "Drawing Tools",
                        systemImage: editor.tool == .select ? "scribble.variable" : editor.tool.symbol
                    )
                }
                .accessibilityIdentifier("drawing-tools")
                .help("Choose a drawing tool or edit an annotation")
                .disabled(editor.draft != nil)
            }
        }
        ToolbarItem(id: "content", placement: .primaryAction) {
            Menu("Content", systemImage: "paperclip") { ContentMenu(editor: editor) }
                .accessibilityIdentifier("content-tools")
                .help("Notes, links, media and tags")
                .disabled(editor.draft != nil)
        }
        ToolbarItem(id: "themes", placement: .primaryAction) {
            Button("Themes", systemImage: "paintpalette") { editor.designSession = DesignSession(editor) }
                .disabled(editor.draft != nil || editor.designSession != nil)
                .help("Themes (Control-Command-Y)").accessibilityIdentifier("map-themes")
        }
        ToolbarItem(id: "edit", placement: .primaryAction) {
            Button(editor.activeSchedule == nil ? "Edit Idea" : "Task Details…", systemImage: "pencil") {
                if editor.activeSchedule == nil { editor.rename() } else { editor.openTask() }
            }
            .help(editor.activeSchedule == nil ? "Edit the selected idea (Space)" : "Open task details (Space)")
            .disabled(!editor.hasSelection || editor.draft != nil)
        }
        ToolbarItem(id: "fold", placement: .primaryAction) {
            Button(
                editor.current?.collapsed == true ? "Expand" : "Collapse",
                systemImage: editor.current?.collapsed == true
                    ? "arrow.up.left.and.arrow.down.right" : "arrow.down.right.and.arrow.up.left"
            ) {
                editor.fold()
            }
            .disabled(!editor.canFold)
        }.defaultCustomization(.hidden)
        ToolbarItem(id: "find", placement: .primaryAction) {
            Button("Find", systemImage: "magnifyingglass") { editor.openFind() }.help("Find in Map (Command-F)")
                .disabled(editor.draft != nil)
        }.defaultCustomization(.hidden)
        ToolbarItem(id: "fit", placement: .primaryAction) {
            Button("Zoom to Fit", systemImage: "arrow.up.left.and.down.right.magnifyingglass") {
                editor.fitActive()
            }
        }.defaultCustomization(.hidden)
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItem(id: "inspector", placement: .primaryAction) {
            Button("Inspector", systemImage: "sidebar.right") { editor.inspector.toggle() }
                .help("Show or hide the inspector")
                .accessibilityIdentifier("show-inspector")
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
                        .background(.regularMaterial, in: Capsule()).fixedSize()
                } else if editor.displayFile.map.ideas.count == 1 {
                    HStack(spacing: 7) {
                        Image(systemName: "keyboard")
                        Text("Space to edit · Tab to add a branch")
                    }
                    .font(.callout)
                    .padding(.horizontal, 14)
                    .frame(height: 32)
                    .background(.regularMaterial, in: Capsule())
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
                Text(Double(editor.camera.scale).formatted(.percent.precision(.fractionLength(0))))
                    .monospacedDigit()
                    .frame(minWidth: 48)
            }
            .accessibilityLabel("Zoom level")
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
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(.quaternary))
        .fixedSize()
    }
}
