import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    let document: MapDocument
    @State private var session: EditorSession?
    @State private var issue: String?

    var body: some View {
        if let session {
            EditorBoard(editor: session)
        } else if let issue {
            ContentUnavailableView {
                Label("Couldn’t Prepare Map", systemImage: "doc.badge.exclamationmark")
            } description: {
                Text(issue)
            } actions: {
                Button("Try Again") { self.issue = nil }
            }
            .frame(minWidth: 650, minHeight: 425)
        } else {
            ProgressView("Preparing map…")
                .frame(minWidth: 650, minHeight: 425)
                .task(id: document.revision) {
                    let request = InitialScene(document: document)
                    do {
                        let result = try await request.open()
                        try Task.checkCancellation()
                        if request.current { session = result }
                    } catch is CancellationError {
                        return
                    } catch {
                        if request.current && !Task.isCancelled { issue = error.localizedDescription }
                    }
                }
        }
    }
}

private struct EditorBoard: View {
    @State private var choosingOutline = false
    let editor: EditorSession
    @Environment(\.documentConfiguration) private var documentConfiguration
    @Environment(\.undoManager) private var undo
    var body: some View {
        @Bindable var editor = editor
        NavigationSplitView(columnVisibility: $editor.columns) {
            MapOutline(editor: editor)
                .navigationSplitViewColumnWidth(min: 175, ideal: 245, max: 410)
        } detail: {
            VStack(spacing: 0) {
                if editor.find.visible { FindBar(editor: editor, state: editor.find) }
                WorkspaceStack(editor: editor) { MindMapSurface(editor: editor) }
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
        .modifier(LibraryFlow(panel: $editor.libraryPanel, editor: editor))
        .modifier(OutlineImportFlow(choosing: $choosingOutline))
        .modifier(PlanDialogs(editor: editor))
        .modifier(EditorSheets(editor: editor))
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
}
