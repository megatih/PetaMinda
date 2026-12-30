import AppKit
import MindaCore
import MindaFiles
import QuickLook
import SwiftUI
import UniformTypeIdentifiers

struct LinkView: View {
    let editor: EditorSession
    let idea: Idea
    @Environment(\.openDocument) private var openDocument
    @Environment(\.newDocument) private var newDocument
    @State private var kind: MapLink.Kind = .web
    @State private var address = ""
    @State private var name = ""
    @State private var editing: UUID?
    @State private var busy = false
    @State private var previewURL: URL?
    @State private var previewFolder: URL?

    private var candidate: MapLink {
        let raw = address.trimmingCharacters(in: .whitespacesAndNewlines)
        let label = name.trimmingCharacters(in: .whitespacesAndNewlines)
        var link = MapLink(name: label.isEmpty ? raw : label, kind: kind, address: raw)
        if let editing { link.id = editing }
        return link
    }

    var body: some View {
        VStack(spacing: 14) {
            List {
                ForEach(idea.content.links) { link in
                    HStack(spacing: 12) {
                        Image(systemName: symbol(link)).font(.title3).frame(width: 24)
                            .foregroundStyle(link.kind == .unresolved ? Color.orange : Color.accentColor)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(link.name).lineLimit(2).truncationMode(.middle).help(link.name)
                            Text(description(link)).foregroundStyle(.secondary).font(.callout)
                                .lineLimit(1).truncationMode(.middle).textSelection(.enabled)
                        }
                        Spacer()
                        actions(link)
                        Button("Remove", systemImage: "trash", role: .destructive) {
                            if editing == link.id { reset() }
                            editor.deleteLink(link.id)
                        }.labelStyle(.iconOnly).help("Remove from this idea").accessibilityIdentifier(
                            "remove-link")
                    }.padding(.vertical, 6)
                }
            }.listStyle(.inset).buttonStyle(.borderless)
                .overlay {
                    if idea.content.links.isEmpty {
                        ContentUnavailableView(
                            "No Links or Files", systemImage: "paperclip",
                            description: Text("Attach a copy to share with the map or link to a local file."))
                    }
                }
                .clipShape(.rect(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.separator, lineWidth: 0.5))
            HStack {
                Button("Attach Copy…", systemImage: "paperclip") { chooseFiles(embedding: true) }
                    .accessibilityIdentifier("attach-copy")
                Button("Link File…", systemImage: "doc.badge.plus") { chooseFiles(embedding: false) }
                    .accessibilityIdentifier("link-file")
                Spacer()
                if busy { ProgressView().controlSize(.small) }
            }
            Divider()
            HStack {
                Picker("Type", selection: $kind) {
                    Text("Web").tag(MapLink.Kind.web)
                    Text("Email").tag(MapLink.Kind.email)
                }.labelsHidden().frame(width: 87)
                TextField(kind == .web ? "https://example.org" : "name@example.org", text: $address)
                    .accessibilityIdentifier("link-address").onSubmit(submit)
                TextField("Label (optional)", text: $name).frame(maxWidth: 130).onSubmit(submit)
                if editing != nil { Button("Cancel", action: reset) }
                Button(editing == nil ? "Add Link" : "Save", action: submit)
                    .disabled(candidate.externalURL == nil).accessibilityIdentifier("save-link")
            }
        }
        .disabled(busy)
        .quickLookPreview($previewURL)
        .onChange(of: previewURL) { _, url in if url == nil { finishPreview() } }
        .onDisappear { finishPreview() }
    }

    private func reset() { editing = nil; address = ""; name = "" }

    private func submit() {
        let link = candidate
        guard link.externalURL != nil else { return }
        editor.saveLink(link, to: idea.id)
        if editor.issue == nil { reset() }
    }

    private func symbol(_ link: MapLink) -> String {
        switch link.kind {
        case .web: "link"
        case .email: "envelope"
        case .audio: "waveform"
        case .child: "point.3.connected.trianglepath.dotted"
        case .file: "doc"
        case .unresolved: "exclamationmark.triangle"
        case .attachment: "paperclip"
        }
    }

    private func description(_ link: MapLink) -> String {
        switch link.kind {
        case .unresolved: "Needs a local file or new address"
        case .attachment, .audio:
            if let key = link.resourceKey, let data = editor.displayFile.resources[key] {
                "Embedded · " + data.count.formatted(.byteCount(style: .file))
            } else {
                "Missing file"
            }
        case .file: "Linked file on this Mac"
        case .child: "Linked map on this Mac"
        case .web, .email:
            link.name == link.address ? (link.kind == .web ? "Web address" : "Email address") : link.address
        }
    }

    @ViewBuilder private func actions(_ link: MapLink) -> some View {
        if let url = link.externalURL {
            Button(link.kind == .email ? "Compose" : "Open") { NSWorkspace.shared.open(url) }
                .help(url.absoluteString)
            Button("Edit", systemImage: "pencil") {
                kind = link.kind
                name = link.name == link.address ? "" : link.name
                editing = link.id
                address = link.address
            }.labelStyle(.iconOnly).help("Edit link")
        } else if let key = link.resourceKey, let data = editor.displayFile.resources[key] {
            if link.name.lowercased().hasSuffix(".petapack") {
                Button("Open a Copy") {
                    perform {
                        let child = try await Self.openPack(data)
                        let protection = editor.document.key
                        newDocument(MapDocument(child, key: protection))
                    }
                }
            }
            if LocalFiles.canPreview(link.name) {
                Button("Quick Look", systemImage: "eye") { preview(data, name: link.name) }
                    .labelStyle(.iconOnly).help("Quick Look")
            }
            Button("Save As…") { perform { try await LocalFiles.save(data, name: link.name) } }
        } else {
            if let id = link.localID {
                Button("Show in Finder") { perform { try await openLocal(id, show: true) } }
                Button("Open") { perform { try await openLocal(id, show: false) } }
            }
            Button("Reconnect…") { chooseFiles(embedding: false, replacing: link) }
        }
    }

    @concurrent private static func openPack(_ data: Data) async throws -> MapFile {
        try TravelPack.read(data)
    }

    private func openLocal(_ id: UUID, show: Bool) async throws {
        let url = try LocalBookmarks.shared.resolve(id)
        let grant = url.startAccessingSecurityScopedResource()
        defer { if grant { url.stopAccessingSecurityScopedResource() } }
        guard FileManager.default.fileExists(atPath: url.path) else { throw LocalIssue.reconnect }
        if show {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else if ["petaminda", "petapack", "imx", "imtx"].contains(url.pathExtension.lowercased()) {
            try await openDocument(at: url)
        } else if LocalFiles.canPreview(url.lastPathComponent) {
            _ = try await NSWorkspace.shared.open(url, configuration: NSWorkspace.OpenConfiguration())
        } else {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }

    private func perform(_ body: @escaping @MainActor () async throws -> Void) {
        busy = true
        Task {
            defer { busy = false }
            do { try await body() } catch is CancellationError {} catch {
                editor.issue = error.localizedDescription
            }
        }
    }

    private func chooseFiles(embedding: Bool, replacing link: MapLink? = nil) {
        let owner = idea.id
        perform {
            let urls = await LocalFiles.choose(embedding ? "Attach Copy" : "Link", multiple: link == nil)
            guard !urls.isEmpty else { return }
            var copies = [(Data, String)]()
            var links = [MapLink]()
            var total = 0
            for url in urls {
                if embedding {
                    let bytes = try await LocalFiles.read(url)
                    total += bytes.count
                    guard total <= MapFile.attachmentLimit else { throw MapError.limitExceeded }
                    copies.append((bytes, url.lastPathComponent))
                } else {
                    let id = UUID()
                    try LocalBookmarks.shared.remember(url, as: id)
                    let isMap = url.pathExtension.lowercased() == MindaFormat.fileExtension
                    var value = MapLink(name: url.lastPathComponent, kind: isMap ? .child : .file, localID: id)
                    if let link { value.id = link.id }
                    links.append(value)
                }
            }
            editor.edit(embedding ? "Attach Copies" : "Link Files") { file in
                for (data, name) in copies { try file.attach(data, name: name, to: owner) }
                if !links.isEmpty {
                    try file.map.modify(owner) { item in
                        if let link { item.content.links.removeAll { $0.id == link.id } }
                        item.content.links += links
                    }
                }
            }
        }
    }

    private func preview(_ data: Data, name: String) {
        perform {
            finishPreview()
            let folder = FileManager.default.temporaryDirectory.appending(
                path: UUID().uuidString, directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
            previewFolder = folder
            let url = folder.appending(path: name, directoryHint: .notDirectory)
            try await LocalFiles.write(data, to: url)
            previewURL = url
        }
    }
    private func finishPreview() {
        if let folder = previewFolder { try? FileManager.default.removeItem(at: folder); previewFolder = nil }
    }
}

extension LocalFiles {
    static func canPreview(_ name: String) -> Bool {
        guard MapLink.safe(name) else { return false }
        let ext = (name as NSString).pathExtension.lowercased()
        return [
            "txt", "rtf", "csv", "tsv", "pdf", "png", "gif", "jpg", "jpeg", "tiff", "heic", "m4a", "wav", "aiff",
            "mp3", "mp4", "m4v", "mov",
        ].contains(ext)
    }
}
