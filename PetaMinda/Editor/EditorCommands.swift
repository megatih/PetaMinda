import MindaCore
import MindaFiles
import MindaGeometry
import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct EditorCommands: Commands {
    @FocusedValue(\.libraryPanel) private var library
    @FocusedBinding(\.importOutline) private var outline
    @FocusedValue(\.exampleZoom) private var exampleZoom
    @FocusedValue(\.findExamples) private var findExamples
    @FocusedValue(\.findHelp) private var findHelp
    @FocusedValue(EditorSession.self) private var editor
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openDocument) private var openDocument

    var body: some Commands {
        CommandGroup(replacing: .help) {
            Button("PetaMinda Help", systemImage: "questionmark.circle") { openWindow(id: "help") }
                .keyboardShortcut("?")
        }
        CommandGroup(after: .newItem) {
            Button("Example Maps…", systemImage: "square.grid.2x2") { openWindow(id: "examples") }
            Group {
                Button("Map Library…", systemImage: "books.vertical") { library?.wrappedValue = .browse }
                    .keyboardShortcut("n", modifiers: [.command, .shift])
                Button("Guided Map…", systemImage: "sparkles") { library?.wrappedValue = .guides }
                Button("Save as Template…", systemImage: "doc.on.doc") {
                    library?.wrappedValue = .capture(.template)
                }
                .disabled(editor == nil)
                Button("Save Map Part…", systemImage: "square.stack") { library?.wrappedValue = .capture(.part) }
                    .disabled(editor?.ready != true)
                Button("Save Image to Library…", systemImage: "photo") { library?.wrappedValue = .capture(.image) }
                    .disabled(editor?.selectedPicture == nil)
            }.disabled(
                library == nil || library?.wrappedValue != nil || editor?.draft != nil || editor?.locking == true)
            Divider()
            Button("Recent Maps…", systemImage: "clock") { openWindow(id: "recent") }
            Button("Save All", systemImage: "doc.on.doc") {
                // Save through each document's standard action. The controller's
                // bulk action can leave a SwiftUI untitled document unsaved.
                for document in NSDocumentController.shared.documents where document.isDocumentEdited {
                    guard !document.windowControllers.contains(where: { $0.window?.attachedSheet != nil }) else {
                        continue
                    }
                    document.save(nil)
                }
            }
            .disabled(editor?.canSaveAll != true)
            Button("Saved Versions…", systemImage: "clock.arrow.circlepath") { editor?.browsingVersions = true }
                .disabled(
                    editor?.sourceURL?.pathExtension.lowercased() != "petaminda"
                        || editor?.browsingVersions == true || editor?.draft != nil || editor?.locking == true)
            Divider()
            Button("Import Map or Collection…", systemImage: "square.and.arrow.down") {
                ImportPanel.choose(openDocument)
            }
            .keyboardShortcut("i", modifiers: [.command, .shift])
            Button("Import Other Format…", systemImage: "doc.badge.plus") {
                outline = true
            }.keyboardShortcut("i", modifiers: [.control, .command])
                .disabled(outline != false || editor?.draft != nil)
            Button("Export a Copy…", systemImage: "square.and.arrow.up") {
                editor?.exportingMap = true
            }.keyboardShortcut("e", modifiers: [.control, .command])
                .disabled(
                    editor == nil || editor?.draft != nil || editor?.contentTool != nil
                        || editor?.exportingMap == true)
            Divider()
            Button(editor?.document.hasPassword == true ? "Change Password…" : "Set Password…", systemImage: "key")
            {
                editor?.changingPassword = true
            }.disabled(editor?.canProtect != true)
            Button("Lock Map", systemImage: "lock") { editor?.lockDocument() }
                .disabled(editor?.canProtect != true || editor?.document.hasPassword != true)
                .help("Lock this map and clear its undo history")
        }
        CommandGroup(replacing: .printItem) {
            Button("Print…", systemImage: "printer") { editor?.printSetup = true }
                .keyboardShortcut("p")
                .disabled(editor?.canPrint != true)
            Button("Quick Print…") { editor?.quickPrint() }
                .keyboardShortcut("p", modifiers: [.control, .command])
                .disabled(editor?.canPrint != true)
        }
        CommandGroup(after: .pasteboard) {
            Group {
                Button(editor?.slidesActive == true ? "Duplicate Slides" : "Duplicate Ideas") {
                    if editor?.slidesActive == true { editor?.duplicateSlides() } else { editor?.duplicate() }
                }
                .keyboardShortcut("d", modifiers: .command)
                .disabled(
                    editor?.slidesActive == true
                        ? editor?.presentation.selected.isEmpty != false : editor?.ready != true)
                Button("Copy Without Descendants") { editor?.copy(subtrees: false) }
                    .disabled(editor?.ready != true)
                Menu("Paste Special") {
                    Button("Paste as Outline") { editor?.paste(mode: .text) }
                    Button("Paste as Separate Map") { editor?.paste(mode: .separate) }
                    Button("Paste Style") { editor?.paste(mode: .style) }.disabled(editor?.ready != true)
                }
            }.disabled(editor == nil || editor?.draft != nil)
        }
        CommandGroup(after: .textEditing) {
            Group {
                Menu("Find") {
                    Button(
                        findExamples != nil
                            ? "Search Examples" : (findHelp == nil ? "Find in Map…" : "Search Help"),
                        systemImage: "magnifyingglass"
                    ) {
                        if let findExamples {
                            findExamples.wrappedValue = true
                        } else if let findHelp {
                            findHelp.wrappedValue = true
                        } else {
                            editor?.openFind()
                        }
                    }.keyboardShortcut(
                        "f")
                    if findHelp == nil && findExamples == nil {
                        Button("Find and Replace…") { editor?.openFind(replace: true) }.keyboardShortcut(
                            "f", modifiers: [.command, .option])
                        Button("Find Next") { editor?.stepHit(1) }.keyboardShortcut("g")
                        Button("Find Previous") { editor?.stepHit(-1) }.keyboardShortcut(
                            "g", modifiers: [.command, .shift])
                        Button("Select Matches") { editor?.selectMatches() }.disabled(
                            editor?.find.hits.isEmpty != false)
                    }
                }
                Button("Check Spelling in Titles…") { editor?.checkSpelling() }.disabled(editor == nil)
            }.disabled(
                (editor == nil && findHelp == nil && findExamples == nil) || editor?.draft != nil
                    || editor?.contentTool != nil
                    || editor?.spelling != nil)
        }
        CommandGroup(before: .textFormatting) {
            TitleMenu(editor: editor)
        }
        CommandMenu("Map") {
            Button("Themes…", systemImage: "paintpalette") {
                if let editor { editor.designSession = DesignSession(editor) }
            }.keyboardShortcut("y", modifiers: [.control, .command])
                .disabled(
                    editor == nil || editor?.draft != nil || editor?.designSession != nil
                        || editor?.locking == true)
            Divider()
            Group {
                Button("Add Branch", systemImage: "plus") { editor?.insert() }
                    .keyboardShortcut("b", modifiers: [.command, .shift])
                Button("Add Sibling", systemImage: "arrow.turn.down.right") { editor?.insert(peer: true) }
                    .keyboardShortcut(.return, modifiers: [.command])
                Button("Add Box", systemImage: "plus.rectangle") { editor?.insert(kind: .box) }
                    .keyboardShortcut("b", modifiers: [.command, .option])
                Divider()
                Button("Edit Idea", systemImage: "pencil") { editor?.rename() }
                    .keyboardShortcut("e", modifiers: [.command, .shift])
                Button(editor?.current?.collapsed == true ? "Expand Branch" : "Collapse Branch") { editor?.fold() }
                    .keyboardShortcut(".", modifiers: [.command, .option])
                    .disabled(editor?.canFold != true)
                Button("Delete Ideas", systemImage: "trash", role: .destructive) { editor?.delete() }
                    .disabled(editor?.canDelete != true)
            }
            .disabled(editor?.hasSelection != true || editor?.draft != nil)
            Divider()
            Group {
                Menu("Insert from Library") {
                    Button("Map Part…") { library?.wrappedValue = .parts }
                    Button("Image…") { library?.wrappedValue = .images }
                    Button("Illustration…") { library?.wrappedValue = .illustrations }
                }.disabled(library == nil || library?.wrappedValue != nil || editor?.draft != nil)
                InsertMenu(editor: editor)
                StructureMenu(editor: editor)
                SelectionMenu(editor: editor)
                Divider()
                TreeOptionsMenu(editor: editor)
            }.disabled(editor == nil || editor?.draft != nil)
        }
        CommandMenu("Draw") {
            DrawingMenu(editor: editor).disabled(editor?.spaces.active != .map || editor?.draft != nil)
        }
        CommandMenu("Content") {
            ContentMenu(editor: editor).disabled(
                editor == nil || editor?.draft != nil || editor?.contentTool != nil)
        }
        CommandMenu("Arrange") {
            ArrangementMenus(editor: editor).disabled(editor?.spaces.active != .map || editor?.draft != nil)
        }
        CommandGroup(after: .sidebar) {
            Group {
                Button("Toggle Outline") { editor?.toggleOutline() }
                    .keyboardShortcut("o", modifiers: [.command, .option])
                Button("Toggle Inspector") { editor?.inspector.toggle() }
                    .keyboardShortcut("i", modifiers: [.command, .option])
            }.disabled(editor == nil)
            Divider()
            Group {
                Button("Zoom In") {
                    if let exampleZoom { exampleZoom.multiply(1.4) } else { editor?.zoomActive(1.2) }
                }
                .keyboardShortcut("=")
                Button("Zoom Out") {
                    if let exampleZoom { exampleZoom.multiply(1 / 1.4) } else { editor?.zoomActive(1 / 1.2) }
                }
                .keyboardShortcut("-")
                Button("Actual Size") {
                    if let exampleZoom {
                        exampleZoom.actual()
                    } else if let editor {
                        editor.zoomActive(1 / editor.activeScale)
                    }
                }.keyboardShortcut("1")
                Button("Zoom to Fit") { if let exampleZoom { exampleZoom.fit() } else { editor?.fitActive() } }
                    .keyboardShortcut("0")
            }
            .disabled(editor == nil && exampleZoom == nil)
        }
        CommandGroup(before: .windowArrangement) {
            Button("Welcome to PetaMinda") { openWindow(id: "welcome") }
                .keyboardShortcut("1", modifiers: [.shift, .command])
        }
    }
}

enum ImportPanel {
    static func choose(_ open: OpenDocumentAction, allowNative: Bool = false, done: @escaping () -> Void = {}) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = ExchangeDocument.readableContentTypes + (allowNative ? [.petaMinda] : [])
        if let folder = UserDefaults.standard.string(forKey: "LastMapFolder"), folder.hasPrefix("/") {
            panel.directoryURL = URL(filePath: folder, directoryHint: .isDirectory)
        }
        Preferences.shared.folder.apply(panel)
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.prompt = allowNative ? "Open" : "Import"
        panel.message =
            allowNative
            ? "Choose a mind map or template collection."
            : "Import an editable copy of a map or browse a template collection."
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            Task {
                do {
                    try await open(at: url)
                    let path = url.deletingLastPathComponent().path
                    if UserDefaults.standard.string(forKey: "LastMapFolder") != path {
                        UserDefaults.standard.set(path, forKey: "LastMapFolder")
                    }
                    done()
                } catch is CancellationError {} catch { NSApp.presentError(error) }
            }
        }
    }
}
