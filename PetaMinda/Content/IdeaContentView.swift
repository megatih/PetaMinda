import MindaCore
import SwiftUI

struct ContentHeading: View {
    let tool: ContentTool
    let title: String
    init(_ tool: ContentTool, title: String) { self.tool = tool; self.title = title }

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: tool.symbol).font(.title2).foregroundStyle(.tint)
                .frame(width: 36, height: 36).background(.tint.opacity(0.1), in: .rect(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(tool.title).font(.title3.bold())
                Text(title.isEmpty ? "Untitled Idea" : title).foregroundStyle(.secondary).lineLimit(1)
            }
        }
    }
}

struct IdeaContentView: View {
    let editor: EditorSession
    let tool: ContentTool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if let idea = editor.current {
            switch tool {
            case .notes: NotesSheet(editor: editor, owner: idea)
            case .audio: AudioNotesView(editor: editor, idea: idea)
            default:
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        ContentHeading(
                            tool,
                            title: tool == .tags && editor.selection.count > 1
                                ? "\(editor.selection.count) ideas" : idea.title)
                        Spacer()
                        Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
                            .accessibilityIdentifier("content-done")
                    }
                    switch tool {
                    case .comments: CommentsView(editor: editor, idea: idea)
                    case .files: LinkView(editor: editor, idea: idea)
                    case .tags: TagsView(editor: editor)
                    case .icons: IconLibrary(editor: editor)
                    case .notes, .audio: EmptyView()
                    }
                    if let issue = editor.issue {
                        HStack {
                            Text(issue).foregroundStyle(.red)
                            Spacer()
                            Button("Dismiss") { editor.issue = nil }
                        }
                    }
                }
                .padding(22).frame(minWidth: 545, idealWidth: 630, minHeight: 365, idealHeight: 440)
            }
        } else {
            ContentUnavailableView("Select an Idea", systemImage: "cursorarrow")
                .onAppear { dismiss() }
        }
    }
}

struct ContentMenu: View {
    let editor: EditorSession?
    var body: some View {
        Group {
            Button("Task Details…", systemImage: "checklist") { editor?.openTask() }.keyboardShortcut(
                "t", modifiers: [.command, .control])
            item(.notes).keyboardShortcut("n", modifiers: [.command, .option])
            item(.comments).keyboardShortcut("c", modifiers: [.command, .option, .shift])
            item(.files).keyboardShortcut("k", modifiers: [.command, .shift])
            item(.tags).keyboardShortcut("t", modifiers: [.command, .option, .shift])
            item(.icons).keyboardShortcut("6", modifiers: [.command, .option])
            item(.audio).keyboardShortcut("9", modifiers: [.command, .option])
            Button("Record Audio Note…", systemImage: "mic") { editor?.recordNote() }
        }.disabled(editor?.hasSelection != true)
        Divider()
        ImageMenu(editor: editor)
        Button("New Table…", systemImage: "tablecells") { editor?.startTable() }.keyboardShortcut(
            "8", modifiers: [.command, .option])
        Button("New Sketch…", systemImage: "scribble") { editor?.startSketch() }.keyboardShortcut(
            "7", modifiers: [.command, .option])
        Divider()
        Group {
            Button("Next Comment", systemImage: "arrow.down") {
                editor?.findComment(backward: false); editor?.showContent(.comments)
            }
            Button("Previous Comment", systemImage: "arrow.up") {
                editor?.findComment(backward: true); editor?.showContent(.comments)
            }
        }.disabled(editor?.hasComments != true)
        Button("Move Branch to Child Map…", systemImage: "arrow.up.forward.square") {
            Task { await editor?.chooseChildMap() }
        }.keyboardShortcut("k", modifiers: [.command, .control])
            .disabled(editor?.canCreateChild != true)
        Menu("Show on Map", systemImage: "eye") {
            Toggle(
                "Icons",
                isOn: Binding(
                    get: { editor?.displayFile.map.theme.showIcons == true },
                    set: { flag in editor?.edit("Show Icons") { $0.map.theme.showIcons = flag } }))
            Picker(
                "Task Badges",
                selection: Binding(
                    get: { editor?.displayFile.map.taskBadges ?? .hidden },
                    set: { editor?.showTaskBadges($0) })
            ) {
                ForEach(TaskBadgeMode.allCases, id: \.self) { mode in Text(mode.rawValue).tag(mode) }
            }.pickerStyle(.menu)
            ForEach(DetailKind.allCases.filter { $0 != .tasks }, id: \.self) { detail in
                Toggle(
                    detail.rawValue.capitalized,
                    isOn: Binding(
                        get: {
                            editor?.displayFile.map.hiddenDetails.contains(detail) == false
                        }, set: { _ in editor?.toggleDetail(detail) }))
            }
        }
    }
    private func item(_ tool: ContentTool) -> some View {
        Button(tool.title + "…", systemImage: tool.symbol) { editor?.showContent(tool) }
    }
}

struct DetailsInspector: View {
    let editor: EditorSession
    let idea: Idea
    var body: some View {
        Section("Content") {
            HStack {
                ForEach(ContentTool.allCases) { tool in
                    Button(tool.title, systemImage: tool.symbol) { editor.showContent(tool) }
                        .help(tool.title).accessibilityIdentifier("show-" + tool.rawValue)
                }
            }
            .labelStyle(.iconOnly)
            if let note = idea.content.note {
                Button {
                    editor.showContent(.notes)
                } label: {
                    Text(note.text).font(.callout).lineLimit(3).multilineTextAlignment(.leading)
                }.buttonStyle(.plain)
            }
            if !idea.content.comments.isEmpty {
                Button("\(idea.content.comments.count) comments", systemImage: "bubble.left") {
                    editor.showContent(.comments)
                }.buttonStyle(.link)
            }
            if !idea.content.links.isEmpty {
                Button("\(idea.content.links.count) links and files", systemImage: "paperclip") {
                    editor.showContent(.files)
                }.buttonStyle(.link)
            }
        }
    }
}

private struct CommentsView: View {
    let editor: EditorSession
    let idea: Idea
    @State private var author = Preferences.shared.value.author
    @State private var message = ""
    @State private var confirm = false

    var body: some View {
        VStack(spacing: 14) {
            List {
                ForEach(idea.content.comments) { comment in
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(comment.author.isEmpty ? "Local comment" : comment.author).bold()
                                Text(comment.date, format: .dateTime.month().day().year().hour().minute())
                                    .foregroundStyle(.secondary).font(.callout)
                            }
                            Text(comment.text).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                        }.padding(.vertical, 6)
                        Spacer()
                        Button("Delete Comment", systemImage: "trash", role: .destructive) {
                            editor.deleteComment(comment.id)
                        }
                        .buttonStyle(.borderless).labelStyle(.iconOnly).help("Delete comment")
                    }
                }
            }.listStyle(.inset)
                .overlay {
                    if idea.content.comments.isEmpty {
                        ContentUnavailableView(
                            "No Comments", systemImage: "bubble.left",
                            description: Text("Add a question or a reminder for this idea."))
                    }
                }
                .clipShape(.rect(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.separator, lineWidth: 0.5))
            HStack {
                TextField("Name (optional)", text: $author).frame(maxWidth: 125)
                TextField("Write a comment", text: $message)
                    .accessibilityIdentifier("new-comment")
                    .onSubmit(post)
                Button("Add", systemImage: "plus", action: post)
                    .disabled(message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("add-comment")
            }
            HStack {
                ControlGroup {
                    Button("Previous", systemImage: "arrow.left") { editor.findComment(backward: true) }
                    Button("Next", systemImage: "arrow.right") { editor.findComment(backward: false) }
                }.fixedSize().disabled(!message.isEmpty)
                Spacer()
                Button("Delete All Comments…", role: .destructive) { confirm = true }
                    .confirmationDialog("Delete all comments in this map?", isPresented: $confirm) {
                        Button("Delete All", role: .destructive) { editor.clearComments() }
                    }
            }.disabled(!editor.hasComments)
        }
    }
    private func post() {
        editor.addComment(message, author: author)
        if editor.issue == nil { message = "" }
    }
}
