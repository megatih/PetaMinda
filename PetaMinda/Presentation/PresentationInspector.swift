import MindaCore
import MindaRender
import SwiftUI

struct PresentationInspector: View {
    let editor: EditorSession
    @Bindable var show: SlideSession
    var body: some View {
        VStack(spacing: 0) {
            Picker("Inspect", selection: $show.inspectingDeck) {
                Text("Slide").tag(false)
                Text("Presentation").tag(true)
            }.pickerStyle(.segmented).labelsHidden().padding(.horizontal, 13).padding(.top, 11)
            Form {
                if let deck = show.deck {
                    if show.inspectingDeck {
                        DeckInspector(editor: editor, deck: deck)
                    } else if let slide = show.current, !show.selected.isEmpty {
                        SlideInspector(editor: editor, slide: slide, deck: deck).id(slide.id)
                    } else {
                        Section("Slides") {
                            Text("Select a slide to adjust its framing, timing and notes.").foregroundStyle(
                                .secondary)
                            Menu("Add Slides") { AddSlidesMenu(editor: editor) }
                        }
                    }
                }
            }.formStyle(.grouped)
        }.disabled(editor.draft != nil)
    }
}

private struct SlideInspector: View {
    let editor: EditorSession
    let slide: MapSlide
    let deck: SlideDeck
    private var show: SlideSession { editor.presentation }
    private var style: SlideStyle { slide.style }
    var body: some View {
        let many = show.selected.count > 1
        Section(many ? "\(show.selected.count) Slides" : "Slide \(show.index+1)") {
            if !many {
                Text(show.title(at: show.index)).lineLimit(3).textSelection(.enabled)
                Button("Edit Presenter Notes…", systemImage: "note.text") { show.dialog = .notes }
                    .accessibilityIdentifier("edit-slide-notes")
                if !style.notes.isEmpty {
                    Text(style.notes).font(.callout).foregroundStyle(.secondary).lineLimit(4)
                }
            } else {
                Text("Changes apply to all selected slides. Values are from slide \(show.index+1).")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Toggle(
                "Custom timing",
                isOn: Binding(
                    get: { style.pause != nil },
                    set: { value in
                        editor.editSlides("Change Timing") { $0.style.pause = value ? deck.settings.pause : nil }
                    }))
            MeasureEntry(name: "Seconds", value: style.pause ?? deck.settings.pause, range: 0.1...86400) { value in
                editor.editSlides("Change Slide Duration") { $0.style.pause = value }
            }.disabled(style.pause == nil)
        }
        Section("Framing") {
            Picker(
                "View",
                selection: Binding(
                    get: { style.mode },
                    set: { next in
                        editor.editSlides("Slide View") { $0.style.mode = next }
                    })
            ) {
                Text("Automatic").tag(StageMode?.none)
                Text("Mind Map").tag(StageMode?.some(.flat))
                Text("3D Map").tag(StageMode?.some(.spatial))
            }.accessibilityIdentifier("slide-mode")
            MeasureEntry(name: "Zoom (%)", value: style.camera.zoom * 100, range: 5...1600) { n in
                editor.editSlides("Slide Zoom") { $0.style.camera.zoom = n / 100 }
            }
            MeasureEntry(name: "Rotation (°)", value: style.camera.rotation, range: -360...360) { n in
                editor.editSlides("Slide Rotation") { $0.style.camera.rotation = n }
            }
            MeasureEntry(name: "Horizontal (%)", value: style.camera.offset.width * 100, range: -400...400) { n in
                editor.editSlides("Horizontal Shift") { $0.style.camera.offset.width = n / 100 }
            }
            MeasureEntry(name: "Vertical (%)", value: style.camera.offset.height * 100, range: -400...400) { n in
                editor.editSlides("Vertical Shift") { $0.style.camera.offset.height = n / 100 }
            }
            Button("Reset Framing", systemImage: "viewfinder") {
                editor.editSlides("Reset Framing") { $0.style.camera = SlideCamera() }
            }
        }
        if !many, !slide.overview {
            Section("Narration") {
                let clips = show.audio
                ForEach(clips) { clip in
                    HStack {
                        Toggle(
                            clip.name,
                            isOn: Binding(
                                get: { !style.muted.contains(clip.id) },
                                set: { editor.muteNarration(clip.id, muted: !$0) }
                            )
                        ).toggleStyle(.checkbox).lineLimit(2)
                        Spacer()
                        HStack(spacing: 5) {
                            Button("Earlier", systemImage: "chevron.up") { editor.moveNarration(clip.id, by: -1) }
                                .disabled(clip.id == clips.first?.id)
                            Button("Later", systemImage: "chevron.down") { editor.moveNarration(clip.id, by: 1) }
                                .disabled(clip.id == clips.last?.id)
                        }.labelStyle(.iconOnly).buttonStyle(.borderless)
                    }
                }
                if let primary = editor.primary, slide.targets.contains(primary) {
                    Button("Audio Notes…", systemImage: "waveform") { editor.showContent(.audio) }
                }
                if !clips.isEmpty, deck.settings.sound != .narration {
                    Button("Use Narration") { editor.applyDeckSettings("Use Narration") { $0.sound = .narration } }
                }
            }
        }
    }
}

private struct DeckInspector: View {
    let editor: EditorSession
    let deck: SlideDeck
    private var settings: DeckSettings { deck.settings }
    private func option<T>(_ path: WritableKeyPath<DeckSettings, T>, _ label: String) -> Binding<T> {
        Binding(
            get: { settings[keyPath: path] },
            set: { next in
                editor.applyDeckSettings(label) { $0[keyPath: path] = next }
            })
    }
    var body: some View {
        Section("Presentation") {
            Text(deck.name).font(.headline).lineLimit(2)
            Button("Details…") { editor.presentation.dialog = .details }
            Menu("Apply Preset") {
                ForEach(DeckPreset.allCases, id: \.self) { preset in
                    Button(preset.title) { editor.applyDeckSettings("Apply Preset") { $0.apply(preset) } }
                }
                Divider()
                Menu("Apply and Arrange") {
                    ForEach(DeckPreset.allCases, id: \.self) { preset in
                        Button(preset.title) { editor.arrangeSlides(preset: preset, combine: preset == .briefing) }
                    }
                }
            }.help("Change timing, order, zoom, visibility and transitions")
            Picker("View", selection: option(\.mode, "Presentation View")) {
                Text("Mind Map").tag(StageMode.flat)
                Text("3D Map").tag(StageMode.spatial)
            }.accessibilityIdentifier("show-mode")
            if settings.mode == .spatial || deck.slides.contains(where: { $0.style.mode == .spatial }) {
                Picker("Sky", selection: option(\.sky, "Presentation Sky")) {
                    ForEach(SkyTheme.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                }.disabled(settings.background != nil)
            }
            Text("Visible ideas").font(.caption).foregroundStyle(.secondary)
            Picker("Show", selection: option(\.visibility, "Slide Visibility")) {
                ForEach(SlideVisibility.allCases, id: \.self) { Text($0.title).tag($0) }
            }.labelsHidden().accessibilityLabel("Visible ideas")
            MeasureEntry(name: "Zoom (%)", value: settings.zoom * 100, range: 5...1600) { value in
                editor.applyDeckSettings("Presentation Zoom") { $0.zoom = value / 100 }
            }
            Toggle("Use idea notes", isOn: option(\.useIdeaNotes, "Show Idea Notes"))
            Toggle("Show link cues", isOn: option(\.showLinks, "Show Link Cues"))
        }
        Section("Timing") {
            Text("Transition").font(.caption).foregroundStyle(.secondary)
            Picker("Transition", selection: option(\.transition, "Change Transition")) {
                ForEach(SlideTransition.allCases, id: \.self) { Text($0.title).tag($0) }
            }.labelsHidden().accessibilityLabel("Transition")
            Picker("Speed", selection: option(\.speed, "Transition Speed")) {
                ForEach(SlideSpeed.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
            }.disabled(settings.transition == .cut)
            MeasureEntry(name: "Seconds per slide", value: settings.pause, range: 0.1...86400) { seconds in
                editor.applyDeckSettings("Default Timing") { $0.pause = seconds }
            }
        }
        Section("Audio") {
            Picker("Sound", selection: option(\.sound, "Change Audio")) {
                Text("Off").tag(StageSound.silent)
                Text("Narration").tag(StageSound.narration)
                if settings.soundtrack != nil { Text("Soundtrack").tag(StageSound.soundtrack) }
            }
            if let track = settings.soundtrack { Text(track.name).lineLimit(2) }
            media("Soundtrack", .soundtrack, settings.soundtrack != nil)
        }
        Section("Artwork") {
            media("Background", .background, settings.background != nil)
            media("Logo", .logo, settings.logo != nil)
            if settings.logo != nil {
                Picker("Corner", selection: option(\.corner, "Logo Position")) {
                    ForEach(LogoCorner.allCases, id: \.self) { Text($0.title).tag($0) }
                }
            }
        }
        Section("Slide Order") {
            Picker("Order", selection: option(\.order, "Slide Order")) {
                ForEach(SlideOrder.allCases, id: \.self) { Text($0.title).tag($0) }
            }.labelsHidden().accessibilityLabel("Slide order")
            Toggle("Add missing ideas on open", isOn: option(\.automaticOnOpen, "Add Missing Ideas on Open"))
            Button("Arrange Existing Slides") { editor.arrangeSlides() }
            if settings.order == .mainGroups {
                Button("Arrange and Group by Main Idea") { editor.arrangeSlides(combine: true) }
            }
            Button("Complete and Reorder") { editor.completeSlides(reorder: true) }
        }
    }
    private func media(_ name: String, _ type: DeckMedia, _ hasMedia: Bool) -> some View {
        HStack {
            Button((hasMedia ? "Replace " : "Add ") + name + "…") { editor.choosePresentationMedia(type) }
            if hasMedia {
                Spacer()
                Button("Remove " + name, systemImage: "trash", role: .destructive) {
                    editor.setPresentationMedia(type, data: nil)
                }
                .labelStyle(.iconOnly).help("Remove " + name)
            }
        }
    }
}
