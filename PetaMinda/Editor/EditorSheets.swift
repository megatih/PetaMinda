import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI
import UniformTypeIdentifiers

struct EditorSheets: ViewModifier {
    @Bindable var editor: EditorSession

    func body(content: Content) -> some View {
        content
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
    }
}
