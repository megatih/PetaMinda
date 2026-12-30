import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

struct BranchChoice: Identifiable {
    let id = UUID()
    let targets: [IdeaID]
    let revision: Int
    let initial: BranchFinish?
    let ink: String
}

extension EditorSession {
    var finishTargets: [IdeaID] {
        guard ready, let tree = scene?.layout.index else { return [] }
        return selection.filter { tree.parents[$0] != nil }
    }

    func showBranchArt() {
        let targets = finishTargets
        guard let scene, let key = targets.last, let slot = scene.layout.index.positions[key] else {
            return
        }
        let index = scene.layout.index
        let ideas = scene.map.ideas
        let current = ideas[slot].branchFinish
        let same = targets.allSatisfy { id in
            guard let i = index.positions[id] else { return false }
            return ideas[i].branchFinish == current
        }
        branchChoice = BranchChoice(
            targets: targets, revision: document.revision,
            initial: same ? current : nil, ink: ideas[slot].style.ink)
    }

    func setFinish(_ style: BranchFinish, on targets: [IdeaID]) {
        guard !targets.isEmpty, finishTargets == targets else { return }
        editSelection("Branch Artwork") { idea in
            if idea.parent != nil { idea.branchFinish = style }
        }
    }
}

struct BranchChoiceSheet: View {
    let editor: EditorSession
    let choice: BranchChoice
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var selection: BranchFinish?
    @FocusState private var choosing: Bool

    init(editor: EditorSession, choice: BranchChoice) {
        self.editor = editor
        self.choice = choice
        _selection = State(initialValue: choice.initial)
    }

    private var stillValid: Bool {
        choice.revision == editor.document.revision && choice.targets == editor.finishTargets
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Branch Artwork").font(.title2.bold())
                Spacer()
                Text(choice.targets.count == 1 ? "1 branch" : "\(choice.targets.count) branches").foregroundStyle(
                    .secondary)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 8) {
                        ForEach(BranchFinish.allCases, id: \.self) { style in sample(style).id(style) }
                    }.padding(4)
                }
                .focusable()
                .focused($choosing)
                .onMoveCommand(perform: move)
                .onChange(of: selection, initial: true) { _, value in if let value { proxy.scrollTo(value) } }
                .onAppear { choosing = true }
                .frame(minHeight: 220, idealHeight: 414, maxHeight: 428)
            }
            HStack {
                if !stillValid { Text("The selection has changed.").foregroundStyle(.secondary) }
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Apply") {
                    if let selection, stillValid { editor.setFinish(selection, on: choice.targets) }
                    dismiss()
                }.keyboardShortcut(.defaultAction).disabled(
                    !stillValid || selection == nil || selection == choice.initial)
            }
        }.padding(21).frame(width: 580)
    }

    private func move(_ direction: MoveCommandDirection) {
        let all = BranchFinish.allCases
        let index = selection.flatMap { all.firstIndex(of: $0) } ?? 0
        let next =
            switch direction {
            case .left: index - 1
            case .right: index + 1
            case .up: index - 3
            case .down: index + 3
            @unknown default: index
            }
        if all.indices.contains(next) { selection = all[next] }
    }

    private func sample(_ style: BranchFinish) -> some View {
        let active = style == selection
        let border = RoundedRectangle(cornerRadius: 9)
        let color = CGColor.mapColor(choice.ink)
        let c = color.components ?? []
        let light = c.count > 2 && (c[0] + c[1] + c[2] > 1.95)
        return Button {
            selection = style
            choosing = true
        } label: {
            VStack(spacing: 3) {
                Canvas { context, size in
                    context.withCGContext { cg in
                        BranchSwatch.draw(style, ink: color, in: CGRect(origin: .zero, size: size), on: cg)
                    }
                }
                .frame(height: 26)
                .background(light ? Color(white: 0.14) : Color(white: 0.98), in: RoundedRectangle(cornerRadius: 5))
                HStack(spacing: 5) {
                    if active { Image(systemName: "checkmark.circle.fill").symbolRenderingMode(.hierarchical) }
                    Text(style.title).fontWeight(active ? .semibold : .regular).lineLimit(1)
                }
            }
            .padding(6)
            .frame(maxWidth: .infinity)
            .background(
                active ? Color.accentColor.opacity(0.18) : Color(nsColor: .controlBackgroundColor), in: border
            )
            .overlay {
                border.strokeBorder(
                    active ? Color.accentColor : Color.secondary.opacity(contrast == .increased ? 1 : 0.25),
                    lineWidth: active ? 2 : 1)
            }
            .contentShape(border)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(style.title)
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityIdentifier("branch-art-" + style.rawValue)
    }
}
