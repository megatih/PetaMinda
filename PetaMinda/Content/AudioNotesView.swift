import AppKit
import MindaCore
import SwiftUI
import UniformTypeIdentifiers

struct AudioNotesView: View {
    let editor: EditorSession
    let idea: Idea
    @State private var session = AudioSession()
    @State private var renaming: MapLink?
    @State private var newName = ""
    @Environment(\.dismiss) private var dismiss
    private var clips: [MapLink] { idea.content.links.filter { $0.kind == .audio } }
    private var occupied: Bool { session.state != .idle || session.pending != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                ContentHeading(.audio, title: idea.title)
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("content-done").disabled(occupied)
            }
            List {
                ForEach(clips) { clip in
                    if let key = clip.resourceKey, let data = editor.displayFile.resources[key] {
                        HStack(spacing: 11) {
                            play(clip.id, data: data)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(clip.name).fontWeight(.medium).lineLimit(1)
                                Text(
                                    AudioSession.timestamp(clip.seconds) + " · "
                                        + data.count.formatted(.byteCount(style: .file))
                                )
                                .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Rename", systemImage: "pencil") {
                                newName = (clip.name as NSString).deletingPathExtension
                                renaming = clip
                            }.help("Rename")
                            Button("Save As…", systemImage: "square.and.arrow.up") {
                                Task {
                                    do { try await LocalFiles.save(data, name: clip.name) } catch {
                                        session.issue = error.localizedDescription
                                    }
                                }
                            }.help("Save audio as a file")
                            Button("Remove Audio", systemImage: "trash", role: .destructive) {
                                session.stopPlayback()
                                editor.deleteLink(clip.id)
                            }.help("Remove audio").accessibilityIdentifier("delete-audio")
                        }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .padding(.vertical, 7)
                    }
                }
            }
            .listStyle(.inset)
            .frame(minHeight: 155)
            .overlay {
                if clips.isEmpty {
                    ContentUnavailableView(
                        "No Audio Notes", systemImage: "waveform",
                        description: Text("Import a recording or choose Record to use the microphone."))
                }
            }
            .clipShape(.rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.separator, lineWidth: 0.5))
            .disabled(occupied)
            .alert(
                "Rename Recording",
                isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } }),
                presenting: renaming
            ) { link in
                TextField("Name", text: $newName)
                Button("Cancel", role: .cancel) {}
                Button("Save") {
                    var value = link
                    let suffix = (link.name as NSString).pathExtension
                    value.name = suffix.isEmpty ? newName : newName + "." + suffix
                    if MapLink.safe(value.name) {
                        editor.saveLink(value, to: idea.id)
                    } else {
                        session.issue = "Use a valid filename without a colon or slash."
                    }
                }
            }
            if let issue = session.issue ?? editor.issue {
                HStack {
                    Text(issue).foregroundStyle(.secondary)
                    Spacer()
                    Button("Dismiss") {
                        session.issue = nil; editor.issue = nil
                    }
                }
            }
            if session.playing != nil || session.paused != nil {
                HStack {
                    Button("Stop", systemImage: "stop.fill") { session.stopPlayback() }.labelStyle(.iconOnly)
                    Text(AudioSession.timestamp(session.time)).monospacedDigit()
                    Slider(
                        value: Binding(get: { session.time }, set: session.seek),
                        in: 0...max(0.01, session.duration)
                    )
                    .accessibilityLabel("Playback position")
                    Text(AudioSession.timestamp(session.duration)).monospacedDigit()
                }
            }
            controls
        }
        .padding(22)
        .frame(minWidth: 540, idealWidth: 600, minHeight: 350, idealHeight: 425)
        .interactiveDismissDisabled(occupied)
        .onDisappear { session.cancel() }
        .task {
            guard !Task.isCancelled, editor.takeRecordRequest(for: idea.id) else { return }
            await session.begin()
        }
        .task(id: session.state == .recording || session.playing != nil) {
            while session.state == .recording || session.playing != nil {
                try? await Task.sleep(for: .milliseconds(125))
                if Task.isCancelled { return }
                session.tick()
            }
        }
    }

    @ViewBuilder private var controls: some View {
        @Bindable var session = session
        switch session.state {
        case .idle:
            if let pending = session.pending {
                HStack {
                    play(pending.id, data: pending.data)
                    Text(AudioSession.timestamp(pending.duration)).monospacedDigit()
                    TextField("Recording name", text: $session.name)
                    Button("Discard", role: .destructive) { session.clear() }
                    Button("Add Recording") {
                        editor.embed(
                            pending.data, name: session.name + ".m4a", to: idea.id, audio: true,
                            seconds: pending.duration)
                        if editor.issue == nil { session.clear() }
                    }.buttonStyle(.borderedProminent)
                        .disabled(session.name.isEmpty || !MapLink.safe(session.name + ".m4a"))
                }
            } else {
                HStack {
                    Button("Import Audio…", systemImage: "square.and.arrow.down") { importClip() }
                        .accessibilityIdentifier("audio-import")
                    Spacer()
                    Button {
                        Task { await session.begin() }
                    } label: {
                        Label {
                            Text("Record")
                        } icon: {
                            Image(systemName: "record.circle").foregroundStyle(.red)
                        }
                    }
                    .accessibilityIdentifier("record-audio")
                }
            }
        case .requesting:
            HStack {
                ProgressView().controlSize(.small)
                Text("Waiting for microphone access…")
                Spacer()
                Button("Cancel") { session.cancel() }
            }
        case .paused, .recording:
            HStack {
                Label(AudioSession.timestamp(session.time), systemImage: "waveform").foregroundStyle(.red)
                    .monospacedDigit()
                Text(session.state == .recording ? "Recording" : "Paused")
                Spacer()
                Button("Discard", role: .destructive) { session.cancel() }
                if session.state == .recording {
                    Button("Pause", systemImage: "pause.fill") { session.pause() }
                } else {
                    Button("Resume", systemImage: "record.circle") { session.resume() }
                }
                Button("Stop", systemImage: "stop.fill") { session.finish() }
            }
        }
    }
    private func play(_ id: UUID, data: Data) -> some View {
        let playing = session.playing == id
        return Button(playing ? "Pause" : "Play", systemImage: playing ? "pause.circle.fill" : "play.circle.fill")
        {
            session.togglePlayback(id, bytes: data)
        }.font(.title).labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.tint)
            .accessibilityIdentifier(playing ? "pause-audio" : "play-audio")
    }
    private func importClip() {
        Task {
            guard let url = await LocalFiles.choose("Import", types: [.audio]).first else { return }
            do {
                let clip = try AudioClip(data: try await LocalFiles.read(url), name: url.lastPathComponent)
                editor.embed(clip.data, name: clip.name, to: idea.id, audio: true, seconds: clip.duration)
            } catch { session.issue = error.localizedDescription }
        }
    }
}
