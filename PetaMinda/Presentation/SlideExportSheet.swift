import MindaCore
import MindaRender
import MindaFiles
import SwiftUI
import UniformTypeIdentifiers

@Observable private final class SlideExportProgress {
    var value = 0.0
    var action: Task<Void, Never>?
    var message: String?
}

struct SlideExportSheet: View {
    let editor: EditorSession
    let scene: SlideScene
    let slots: IndexSet
    let index: Int
    @State private var progress = SlideExportProgress()
    @State private var kind = SlideOutputKind.movie
    @State private var movie = MovieOptions()
    @State private var office = OfficeOptions()
    @State private var selection = false
    @State private var fixedTiming = false
    @State private var hold: Double = 5
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dismiss) private var dismiss

    private var exporting: Bool { progress.action != nil }
    private var hasSound: Bool { !scene.timeline.clips.isEmpty }
    private var chosen: IndexSet {
        if kind == .png { return IndexSet(integer: index) }
        if selection && kind != .movie { return slots }
        return IndexSet(integersIn: scene.deck.slides.indices)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Export Presentation").font(.headline)
            if editor.document.hasPassword { UnprotectedCopyNotice() }
            HStack(alignment: .center, spacing: 14) {
                SlidePreview(scene: scene, frame: PresentationFrame(index: index))
                    .frame(width: 144, height: 81).overlay(Rectangle().strokeBorder(.quaternary))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text(scene.deck.name).font(.title3.bold()).lineLimit(2)
                    Text(summary).foregroundStyle(.secondary).monospacedDigit()
                    if kind == .images { Text("Numbered PNGs in a ZIP archive").font(.callout) }
                }
            }
            Divider()
            Form {
                Picker("Format", selection: $kind) {
                    ForEach(SlideOutputKind.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.menu).accessibilityIdentifier("slide-format")
                if kind.office {
                    Toggle("Speaker notes", isOn: $office.includeNotes)
                    OfficeTransitionPicker(transition: $office.transition)
                    Text(
                        "Each frame becomes a picture. Use Export a Copy for editable points. Audio and timing are omitted."
                    )
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                } else if kind != .pdf {
                    Picker("Resolution", selection: $movie.format) {
                        ForEach(MovieOptions.Format.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                }
                if kind == .movie {
                    Picker("Frame rate", selection: $movie.fps) {
                        ForEach([24, 25, 30, 50, 60], id: \.self) { n in Text("\(n) fps").tag(n) }
                    }
                    Picker("Timing", selection: $fixedTiming) {
                        Text("Use slide timings").tag(false)
                        Text("Set a common duration").tag(true)
                    }
                    if fixedTiming {
                        Stepper("Hold for \(hold.formatted()) seconds", value: $hold, in: 0.5...600, step: 0.5)
                    }
                    Toggle("Include audio", isOn: $movie.sound).disabled(!hasSound)
                    Toggle("Reduce motion", isOn: $movie.reduceMotion)
                } else if kind != .png, !slots.isEmpty {
                    Toggle("Selected slides only (\(slots.count))", isOn: $selection)
                }
            }.disabled(exporting)
            if let message = progress.message {
                Text(message).foregroundStyle(.red).textSelection(.enabled).fixedSize(
                    horizontal: false, vertical: true)
            }
            if exporting {
                if progress.value > 0 {
                    ProgressView(value: progress.value)
                } else {
                    ProgressView().controlSize(.small)
                }
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) {
                    if let task = progress.action { task.cancel() } else { dismiss() }
                }.keyboardShortcut(.cancelAction)
                Button("Export…") { begin() }.keyboardShortcut(.defaultAction).disabled(exporting)
                    .accessibilityIdentifier("save-slides")
            }
        }.padding(20).frame(width: 448).interactiveDismissDisabled(exporting)
            .onAppear {
                movie.reduceMotion = reduce; movie.sound = hasSound
            }
            .onDisappear { progress.action?.cancel() }
    }
    private var summary: String {
        if kind == .png { return "Slide \(index+1) of \(scene.deck.slides.count)" }
        let label = chosen.count == 1 ? "1 slide" : "\(chosen.count) slides"
        guard kind == .movie else { return label }
        let plan = scene.timeline
        var time = plan.duration
        if fixedTiming || !movie.sound {
            var voices = [Int: Double]()
            if movie.sound, scene.deck.settings.sound == .narration {
                for cue in plan.clips { voices[plan.frame(at: cue.start).index, default: 0] += cue.duration }
            }
            time = plan.slides.enumerated().reduce(0.0) { value, pair in
                let i = pair.offset
                let delay = fixedTiming ? hold : scene.deck.slides[i].style.pause ?? scene.deck.settings.pause
                return value + pair.element.transition + max(delay, voices[i] ?? 0)
            }
        }
        return label + " · " + slideTime(time) + " · MP4"
    }
    private func begin() {
        guard !exporting else { return }
        progress.message = nil
        progress.value = 0
        let output = kind
        let safe = MapLink.safe(scene.deck.name) && scene.deck.name.utf8.count < 190 ? scene.deck.name : "Slides"
        let name = safe + (output == .png ? " \(index+1)" : "") + "." + output.suffix
        var options = movie
        options.delay = fixedTiming ? hold : nil
        let selected = chosen
        let tracker = progress
        let report: MovieWriter.Progress = { [weak tracker] value in
            Task { @MainActor in tracker?.value = value }
        }
        let file = scene.file
        let deck = scene.deck
        progress.action = Task {
            defer { progress.action = nil }
            guard let url = await LocalFiles.destination(name: name, types: [output.type]) else { return }
            do {
                guard
                    SlideTransfer.valid(
                        url, for: output, source: editor.sourceURL, importedFrom: editor.document.importedFrom)
                else {
                    throw LocalIssue.overwrite
                }
                try Task.checkCancellation()
                if output == .movie {
                    try await MovieWriter.export(file, deck: deck, options: options, to: url, progress: report)
                } else {
                    let data = try await SlideTransfer.stills(
                        file, deck: deck, options: options, kind: output, slots: selected, office: office,
                        progress: report)
                    try Task.checkCancellation()
                    try await LocalFiles.write(data, to: url)
                }
                dismiss()
            } catch is CancellationError {} catch {
                if !Task.isCancelled { progress.message = error.localizedDescription }
            }
        }
    }
}
