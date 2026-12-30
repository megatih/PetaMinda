import AppKit
import MindaCore
import MindaFiles
import MindaRender
import SwiftUI
import UniformTypeIdentifiers

struct GuideView: View {
    let library: LibrarySession
    @State private var original: GuidedMap
    let back: () -> Void
    let create: (MapFile) -> Void
    @State private var form: GuidedMap
    @State private var step = 0
    @State private var preview: GuidePreview?
    @State private var error: String?
    @State private var picking = false
    @State private var confirmExit = false
    @State private var artFailure: String?
    @FocusState private var focused: Bool

    init(kind: GuideKind, library: LibrarySession, back: @escaping () -> Void, create: @escaping (MapFile) -> Void)
    {
        let original = GuidedMap(kind)
        _original = State(initialValue: original)
        _form = State(initialValue: original)
        self.library = library
        self.back = back
        self.create = create
    }

    private var current: GuidePreview? { form == preview?.request ? preview : nil }
    private var final: Bool { step == form.pages.count }
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Library", systemImage: "chevron.backward") {
                    if form == original { back() } else { confirmExit = true }
                }.buttonStyle(.borderless)
                Divider().frame(height: 15)
                Text("Guided Map").font(.headline)
                Spacer()
                Text("Step \(step+1) of \(form.pages.count+1)").monospacedDigit().foregroundStyle(.secondary)
                ProgressView(value: Double(step + 1), total: Double(form.pages.count + 1))
                    .frame(width: 110).accessibilityLabel("Guide progress")
            }.padding(.horizontal, 20).frame(height: 46)
            Divider()
            HStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if step == 0 {
                            topic
                        } else if form.pages.indices.contains(step - 1) {
                            answers($form.pages[step - 1])
                        }
                        if let error {
                            Text(error).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                        .padding(22)
                }.frame(width: 378).id(step)
                Divider()
                VStack(spacing: 12) {
                    Spacer()
                    if let preview {
                        Image(decorative: preview.image, scale: 1).resizable().scaledToFit()
                            .accessibilityHidden(true)
                            .clipShape(.rect(cornerRadius: 9)).overlay(
                                RoundedRectangle(cornerRadius: 9).strokeBorder(.quaternary))
                    } else if error == nil {
                        ProgressView("Preparing preview…")
                    } else {
                        ContentUnavailableView("No Preview", systemImage: "doc.viewfinder")
                    }
                    if let preview {
                        Text(preview.file.map.title).font(.headline).lineLimit(2)
                        Text(
                            preview.file.map.ideas.count == 1 ? "1 idea" : "\(preview.file.map.ideas.count) ideas"
                        ).foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    Spacer()
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
                    .multilineTextAlignment(.center).padding(24).background(.background.secondary)
            }
            Divider()
            HStack {
                Button("Cancel", role: .cancel) { if form == original { back() } else { confirmExit = true } }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                if step > 0 { Button("Back") { step -= 1 } }
                if final {
                    Button("Create Map") { if let current, current.canFinish { create(current.file) } }
                        .keyboardShortcut(.defaultAction)
                        .disabled(current?.canFinish != true || picking).accessibilityIdentifier("guide-finish")
                } else {
                    Button("Next") { step += 1 }
                        .keyboardShortcut(.defaultAction).accessibilityIdentifier("guide-next")
                        .disabled(picking || (step == 0 && form.topic.isEmpty))
                }
            }.padding(16)
        }.frame(minWidth: 765, idealWidth: 910, maxWidth: 1350, minHeight: 445, idealHeight: 552, maxHeight: 930)
            .task(id: form) {
                let request = form
                error = nil
                do {
                    try await Task.sleep(for: .milliseconds(105))
                    let value = try await GuidePreview.prepare(request)
                    try Task.checkCancellation()
                    preview = value
                } catch is CancellationError {} catch {
                    if !Task.isCancelled { self.error = error.localizedDescription }
                }
            }
            .confirmationDialog("Discard this draft?", isPresented: $confirmExit, titleVisibility: .visible) {
                Button("Discard", role: .destructive) { back() }
                Button("Keep Editing", role: .cancel) {}
            }
            .interactiveDismissDisabled()
    }

    @ViewBuilder private var topic: some View {
        Label(form.kind.rawValue, systemImage: form.kind.symbol).font(.title2.bold())
        Text(form.kind.explanation).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        VStack(alignment: .leading, spacing: 6) {
            let name = form.kind == .coaching ? "Person or team" : "Central idea"
            Text(name).font(.headline)
            TextField(name, text: $form.title, prompt: Text(form.kind == .day ? "Use the date" : "Enter a title"))
                .textFieldStyle(.roundedBorder).controlSize(.large).focused($focused)
                .accessibilityIdentifier("guide-title").onAppear { focused = true }
        }
        if form.kind == .day {
            DatePicker("Date", selection: date($form.day), displayedComponents: .date)
                .environment(\.timeZone, .gmt)
            Text("Each task starts with a 30-minute slot. Change the times in Time Map or Project Management.")
                .font(.callout).foregroundStyle(.secondary)
        }
        Divider()
        Label("Artwork", systemImage: "photo").font(.headline)
        HStack {
            Button("Choose Image…") { pickImage() }
            let images = library.index.results(.kind(.image), query: "", byName: true).filter { !$0.locked }
            if !images.isEmpty {
                Menu("My Images") {
                    ForEach(images) { item in Button(item.name) { pickImage(item.id) } }
                }.fixedSize()
            }
            if form.art != nil {
                Button("Remove") {
                    form.art = nil; artFailure = nil
                }
            }
        }.disabled(picking)
        if picking { ProgressView().controlSize(.small) }
        if let artFailure { Text(artFailure).foregroundStyle(.red) }
        if form.kind != .topic && form.kind != .day {
            Text("Leave optional sections empty to skip them.").foregroundStyle(.secondary).font(.callout)
        }
    }

    @ViewBuilder private func answers(_ page: Binding<GuidePage>) -> some View {
        if form.kind == .document, step > 1, step < form.pages.count {
            Text("Section heading").font(.headline)
            TextField("Section heading", text: page.heading).textFieldStyle(.roundedBorder).controlSize(.large)
        } else {
            Text(page.wrappedValue.heading).font(.title2.bold())
        }
        Text(page.wrappedValue.question).fixedSize(horizontal: false, vertical: true)
        if form.kind == .goals {
            ForEach(page.wrappedValue.goals.indices, id: \.self) { i in
                goal(page.goals[i], number: i + 1)
                if i + 1 < page.wrappedValue.goals.count { Divider() }
            }
            if page.wrappedValue.goals.count < 8 {
                Button("Add Goal", systemImage: "plus") { page.wrappedValue.goals.append(GuidedGoal()) }
            }
        } else {
            TextEditor(text: page.text)
                .font(.body).scrollContentBackground(.hidden)
                .padding(6).frame(minHeight: 155)
                .background(.background, in: .rect(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(.quaternary))
                .accessibilityIdentifier("guide-lines").accessibilityLabel(page.wrappedValue.heading)
                .focused($focused).onAppear { focused = true }
            Text(instructions).font(.callout).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if form.kind == .document, step + 1 == form.pages.count, form.pages.count < 14 {
                Button("Add Section", systemImage: "plus") {
                    form.addSection(); step += 1
                }
            }
        }
        if final, current?.canFinish == false {
            Text("Add an item here or go back to fill in another section.").foregroundStyle(.secondary)
        }
    }
    private var instructions: String {
        switch form.kind {
        case .day: "Enter up to eight tasks, one per line in priority order."
        case .coaching: "Enter one observation per line."
        default: "Enter one idea per line. Indent with spaces to create child ideas."
        }
    }
    private func date(_ field: Binding<ScheduleTime>) -> Binding<Date> {
        Binding(get: { field.wrappedValue.date }, set: { field.wrappedValue = ScheduleTime(date: $0) })
    }
    private func goal(_ entry: Binding<GuidedGoal>, number: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Goal \(number)", text: entry.name)
            TextField("First step", text: entry.step)
            HStack {
                Toggle(
                    "Milestone",
                    isOn: Binding(
                        get: { entry.wrappedValue.deadline != nil },
                        set: { enabled in
                            entry.wrappedValue.deadline = enabled ? form.day : nil
                        }))
                if let day = Binding(entry.deadline) {
                    DatePicker("Target date", selection: date(day), displayedComponents: .date)
                        .environment(\.timeZone, .gmt).labelsHidden()
                }
            }
        }.textFieldStyle(.roundedBorder)
    }

    private func pickImage(_ id: UUID? = nil) {
        picking = true
        artFailure = nil
        Task {
            defer { picking = false }
            do {
                let data: Data
                if let id {
                    data = try await library.store.open(id).artwork()
                } else {
                    guard let url = await LocalFiles.choose("Add Artwork", types: [.image]).first else { return }
                    data = try await LocalFiles.read(url)
                }
                try await Self.validateImage(data)
                form.art = data
            } catch is CancellationError {} catch { artFailure = error.localizedDescription }
        }
    }
    @concurrent private static func validateImage(_ data: Data) async throws {
        guard MapImage.decode(data) != nil else { throw LocalIssue.invalidMedia }
    }
}
