import MindaCore
import MindaFiles
import SwiftUI

enum LibraryRoute: Identifiable, Hashable {
    case browse, guides, parts, images, illustrations, capture(LibraryKind)
    var id: Self { self }
}

extension FocusedValues {
    @Entry var libraryPanel: Binding<LibraryRoute?>?
}

extension EditorSession {
    // A menu can change the key view as it opens. Use the editor that owns
    // the control, even when another window or a split pane can take focus.
    var canOpenIllustrations: Bool {
        readyForDocumentActions && plan == nil && !changingPassword && designSession == nil
    }

    func openIllustrations(in mode: Workspace? = nil) {
        guard canOpenIllustrations else { return }
        if let mode {
            guard spaces.displayed.contains(mode) else { return }
            activate(mode)
            activeDiagram?.takeFocus()
        }
        libraryPanel = .illustrations
    }
}

struct LibraryFlow: ViewModifier {
    @Binding var panel: LibraryRoute?
    let editor: EditorSession?
    var complete: () -> Void = {}
    @Environment(\.newDocument) private var newDocument

    func body(content: Content) -> some View {
        content.focusedSceneValue(\.libraryPanel, $panel)
            .sheet(item: $panel) { route in
                if case .capture(let kind) = route, let editor {
                    CaptureSheet(editor: editor, kind: kind)
                } else {
                    LibraryBrowser(editor: editor, route: route) { file, key in
                        panel = nil
                        newDocument(MapDocument(file, key: key))
                        complete()
                    }.presentationSizing(.fitted)
                }
            }
    }
}

enum LibrarySection: Hashable {
    case guides, illustrations, personal(LibraryScope)
    var folder: UUID? {
        if case .personal(.folder(let id)) = self { return id }
        return nil
    }
    func title(_ index: LibraryIndex) -> String {
        switch self {
        case .guides: "Guided Maps"
        case .illustrations: "Illustrations"
        case .personal(let scope):
            switch scope {
            case .all: "My Library"
            case .favorites: "Favorites"
            case .kind(let kind): kind.plural
            case .trash: "Trash"
            case .folder(let id): index.folder(id)?.name ?? "Folder"
            }
        }
    }
}

struct GuideList: View {
    let start: (GuideKind) -> Void
    private func tint(_ kind: GuideKind) -> Color {
        switch kind {
        case .topic: .orange
        case .day: .blue
        case .goals: .teal
        case .coaching: .purple
        case .document: .indigo
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Choose a starting point").font(.title2.bold()).padding(.bottom, 4)
                Text("Answer a few questions, then make the map your own.")
                    .foregroundStyle(.secondary).padding(.bottom, 12)
                ForEach(GuideKind.allCases) { kind in
                    if kind != .topic { Divider().padding(.leading, 56) }
                    Button {
                        start(kind)
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: kind.symbol)
                                .font(.title2.weight(.medium))
                                .foregroundStyle(tint(kind))
                                .frame(width: 40, height: 40)
                                .background(tint(kind).opacity(0.12), in: .rect(cornerRadius: 10))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(kind.rawValue).font(.headline)
                                Text(kind.explanation).foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer()
                            Image(systemName: "chevron.forward").font(.callout.weight(.medium)).foregroundStyle(
                                .tertiary)
                        }.padding(.vertical, 13).padding(.horizontal, 2).contentShape(.rect)
                    }.buttonStyle(.plain).accessibilityIdentifier("guide-" + String(describing: kind))
                }
            }.padding(.horizontal, 28).padding(.vertical, 24)
        }
    }
}
