import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

enum TitleFormat: String {
    case bold = "Bold", italic = "Italic", underline = "Underline"
    case larger = "Make Text Bigger", smaller = "Make Text Smaller"
    case restore = "Restore Idea Appearance"

    var emphasis: WritableKeyPath<IdeaStyle, Bool>? {
        switch self {
        case .bold: \.bold
        case .italic: \.italic
        case .underline: \.underline
        default: nil
        }
    }
}

extension EditorSession {
    var canFormatTitles: Bool {
        mapKeyFocus && spaces.active == .map && ready && !locking && !document.isLocked
    }

    /// Mixed selections use the first action to turn a trait on everywhere.
    func isSet(_ command: TitleFormat) -> Bool {
        guard canFormatTitles, let key = command.emphasis, let scene else { return false }
        return selection.allSatisfy { id in
            guard let i = scene.layout.index.positions[id] else { return false }
            let idea = scene.map.ideas[i]
            guard let runs = idea.styledTitle else { return idea.style[keyPath: key] }
            return runs.allSatisfy { run in
                switch command {
                case .bold: run.bold
                case .italic: run.italic
                case .underline: run.underline
                default: false
                }
            }
        }
    }

    func formatTitles(_ command: TitleFormat) {
        guard canFormatTitles else { return }
        if command == .restore {
            let ids = Set(selection)
            edit(command.rawValue) { try $0.map.restoreAppearance(of: ids) }
        } else if let key = command.emphasis {
            let value = !isSet(command)
            editSelection(command.rawValue) { idea in
                idea.formatTitle { $0[keyPath: key] = value }
            }
        } else {
            editSelection(command.rawValue) { idea in
                let old = idea
                idea.formatTitle { style in
                    if command == .larger && style.fontSize < 240 {
                        style.fontSize = min(240, style.fontSize + 1)
                    } else if command == .smaller && style.fontSize > 6 {
                        style.fontSize = max(6, style.fontSize - 1)
                    }
                }
                if idea.style == old.style && idea.labelRuns == old.labelRuns {
                    idea.richTitle = old.richTitle
                }
            }
        }
    }
}

struct TitleMenu: View {
    let editor: EditorSession?
    var body: some View {
        Group {
            emphasis(.bold, icon: "bold").keyboardShortcut("b")
            emphasis(.italic, icon: "italic").keyboardShortcut("i")
            emphasis(.underline, icon: "underline").keyboardShortcut("u")
            Divider()
            action(.larger, icon: "textformat.size.larger")
                .keyboardShortcut(".", modifiers: [.command, .shift])
            action(.smaller, icon: "textformat.size.smaller")
                .keyboardShortcut(",", modifiers: [.command, .shift])
            Divider()
            Button("Edit Styled Title…", systemImage: "textformat") { editor?.editStyledTitle() }
                .disabled(editor?.canEditStyledTitle != true)
            action(.restore, icon: "textformat.alt")
        }
        .disabled(editor?.canFormatTitles != true)
    }

    private func emphasis(_ command: TitleFormat, icon: String) -> some View {
        Toggle(
            command.rawValue, systemImage: icon,
            isOn: Binding(
                get: { editor?.isSet(command) == true },
                set: { _ in editor?.formatTitles(command) })
        )

    }

    private func action(_ command: TitleFormat, icon: String) -> some View {
        Button(command.rawValue, systemImage: icon) {
            editor?.formatTitles(command)
        }
    }
}
