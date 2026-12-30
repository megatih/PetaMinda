import MindaCore
import MindaFiles
import MindaRender
import SwiftUI
import UniformTypeIdentifiers

struct MapExportSheet: View {
    let editor: EditorSession
    let catalog: DrawingCatalog
    let archive: ArchiveList
    let credits: String
    @State private var showingCredits = false
    @Environment(\.dismiss) private var dismiss
    @State private var request: MapOutput
    @State private var protectPack: Bool
    @State private var password = ""
    @State private var confirmation = ""
    @State private var ready: PreparedCopy?
    @State private var issue: String?
    @State private var action: Task<Void, Never>?

    init(editor: EditorSession) {
        self.editor = editor
        _protectPack = State(initialValue: editor.document.hasPassword)
        catalog = DrawingCatalog(editor)
        archive = ArchiveList(editor.document.file)
        credits = IllustrationShelf.credits(in: editor.document.file)
        var value = MapOutput(file: editor.document.file, revision: editor.document.revision)
        value.drawing.selectActive(editor)
        _request = State(initialValue: value)
    }

    private var current: PreparedCopy? { ready?.request == request ? ready : nil }
    private var saving: Bool { action != nil }
    private var protected: Bool { request.kind == .petapack && protectPack }
    private var readyToSave: Bool {
        current != nil && !saving && (!protected || (!password.isEmpty && !confirmation.isEmpty))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Export a Copy").font(.headline)
            HStack(spacing: 16) {
                preview.frame(width: 164, height: 110)
                    .background {
                        if request.kind.graphic != nil, request.kind != .jpg, request.drawing.supportsAlpha,
                            request.drawing.size.transparent
                        {
                            AlphaGrid().clipShape(.rect(cornerRadius: 6))
                        } else {
                            RoundedRectangle(cornerRadius: 6).fill(.background)
                        }
                    }
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.quaternary))
                VStack(alignment: .leading, spacing: 6) {
                    Text(editor.document.file.map.title.split(whereSeparator: \.isNewline).joined(separator: " "))
                        .font(.title3.bold()).lineLimit(1).help(editor.document.file.map.title)
                    Picker("Format", selection: $request.kind) {
                        ForEach(CopyFormat.groups, id: \.self) { section in
                            Section(section) {
                                ForEach(CopyFormat.allCases.filter { $0.group == section }, id: \.self) { kind in
                                    Text(kind.title).tag(kind)
                                }
                            }
                        }
                    }.accessibilityIdentifier("map-file-format").disabled(saving)
                    Text(request.kind.summary).fixedSize(horizontal: false, vertical: true)
                        .font(.callout).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            if request.kind == .petapack {
                PackControls(items: archive.local, included: $request.linkedFiles).disabled(saving)
                Toggle("Protect this pack with a password", isOn: $protectPack)
                    .disabled(saving).accessibilityIdentifier("protect-pack")
                    .onChange(of: protectPack) {
                        password = ""; confirmation = ""
                    }
                if protected {
                    Form { PasswordFields(password: $password, confirmation: $confirmation) }.disabled(saving)
                    Text("Choose a password for this copy. A lost password can’t be recovered.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
            if editor.document.hasPassword && !protected { UnprotectedCopyNotice() }
            if request.kind == .audio {
                RecordingControls(items: archive.recordings, selection: $request.recordings, wave: $request.wave)
                    .disabled(saving)
            }
            if request.kind == .html { WebControls(options: $request.web).disabled(saving) }
            if let graphic = request.kind.graphic {
                GraphicControls(
                    choices: $request.drawing, catalog: catalog, format: graphic, size: current?.dimensions
                ).disabled(saving)
            }
            if let office = request.kind.office {
                OfficeControls(
                    format: office, options: $request.office, decks: editor.document.file.map.presentations.decks
                )
                .disabled(saving)
            }
            if request.kind == .opml { Toggle("Include notes", isOn: $request.includeNotes).disabled(saving) }
            if request.kind == .imtx {
                Form {
                    TextField("Template title", text: $request.title)
                    TextField("Category", text: $request.category)
                    TextField("Subcategory", text: $request.subcategory)
                    TextField("Description", text: $request.summary, prompt: Text("Optional"))
                }.disabled(saving)
            }
            if let issue {
                Text(issue).foregroundStyle(.red).textSelection(.enabled).fixedSize(
                    horizontal: false, vertical: true)
            }
            if let copy = current, !copy.file.notices.isEmpty {
                DisclosureList(notices: copy.file.notices)
            }
            if request.kind == .imx || request.kind == .imtx {
                Text("Compatibility with the Windows application hasn’t been verified.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            HStack {
                if let copy = current {
                    Text(ByteCountFormatter.string(fromByteCount: Int64(copy.file.data.count), countStyle: .file))
                        .monospacedDigit().foregroundStyle(.secondary)
                }
                if !credits.isEmpty {
                    Button("Credits…", systemImage: "text.book.closed") { showingCredits = true }
                        .accessibilityIdentifier("export-credits")
                        .help("Review and copy credits for the examples and illustrations used in this map")
                        .disabled(saving)
                }
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction).disabled(saving)
                Button("Export…") { begin() }.keyboardShortcut(.defaultAction)
                    .disabled(!readyToSave).accessibilityIdentifier("save-copy")
            }
        }.padding(20).frame(width: 540).interactiveDismissDisabled(saving)
            .onChange(of: request.kind) { _, kind in
                password = ""; confirmation = ""
                if kind == .petapack { protectPack = editor.document.hasPassword }
                if kind.graphic?.vector == true, request.drawing.workspace.diagram == nil {
                    request.drawing.workspace = .map
                }
            }
            .sheet(isPresented: $showingCredits) {
                MapCredits(text: credits).presentationSizing(.fitted)
            }
            .task(id: request) { await prepare(request) }
            .onDisappear {
                action?.cancel(); password = ""; confirmation = ""
            }
    }

    @ViewBuilder private var preview: some View {
        if let image = current?.image {
            Image(decorative: image, scale: 1).resizable().scaledToFit().padding(5)
        } else if issue == nil && current == nil {
            ProgressView().controlSize(.small).accessibilityLabel("Preparing preview")
        } else {
            Image(systemName: request.kind == .html ? "globe" : request.kind == .audio ? "waveform" : "doc").font(
                .largeTitle
            ).foregroundStyle(.secondary).accessibilityHidden(true)
        }
    }

    private func prepare(_ value: MapOutput) async {
        issue = nil
        ready = nil
        do {
            try await Task.sleep(for: .milliseconds(120))
            guard editor.document.revision == value.revision else { throw LocalIssue.stale }
            let copy = try await OutputWorker.prepare(value, file: editor.document.file)
            try Task.checkCancellation()
            ready = copy
        } catch is CancellationError {} catch {
            if !Task.isCancelled { issue = error.localizedDescription }
        }
    }

    private func begin() {
        guard let result = current, readyToSave else { return }
        if protected, password != confirmation {
            issue = ProtectionError.confirmation.localizedDescription
            return
        }
        issue = nil
        action = Task {
            defer { action = nil }
            guard let url = await LocalFiles.destination(name: request.filename, types: [request.type]) else {
                return
            }
            do {
                try await request.save(result, to: url, editor: editor, password: protected ? password : nil)
                dismiss()
            } catch is CancellationError {} catch {
                if !Task.isCancelled { issue = error.localizedDescription }
            }
        }
    }
}

struct UnprotectedCopyNotice: View {
    var body: some View {
        Label("This copy won’t have the map’s password protection.", systemImage: "lock.open")
            .font(.callout).fixedSize(horizontal: false, vertical: true)
    }
}

struct DisclosureList: View {
    let notices: [ExchangeNotice]
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Changes in this copy", systemImage: "info.circle").font(.subheadline.bold())
            ViewThatFits(in: .vertical) {
                details
                ScrollView { details.padding(.trailing, 12) }
            }.frame(maxHeight: 112)
        }
    }
    private var details: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(notices, id: \.self) { item in
                Text(item.rawValue).fixedSize(horizontal: false, vertical: true)
            }
        }.font(.callout).frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct AlphaGrid: View {
    var body: some View {
        Canvas { cg, size in
            let side: CGFloat = 7
            cg.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
            for y in 0...Int(size.height / side) {
                for x in stride(from: y % 2, through: Int(size.width / side), by: 2) {
                    let tile = CGRect(x: CGFloat(x) * side, y: CGFloat(y) * side, width: side, height: side)
                    cg.fill(Path(tile), with: .color(Color(white: 0.91)))
                }
            }
        }.accessibilityHidden(true)
    }
}
