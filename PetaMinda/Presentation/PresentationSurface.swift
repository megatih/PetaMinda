import AppKit
import MindaCore
import MindaRender
import SwiftUI

struct PresentationSurface: View {
    let editor: EditorSession
    @Bindable var show: SlideSession
    @State private var quickList = false

    var body: some View {
        GeometryReader { proxy in
            let compact = proxy.size.width < 510 || proxy.size.height < 248
            VStack(spacing: 0) {
                titleBar(compact: compact)
                Divider()
                if let scene = show.scene {
                    HStack(spacing: 0) {
                        if !compact && show.showNavigator {
                            SlideNavigator(editor: editor, scene: scene)
                                .frame(width: min(182, max(136, proxy.size.width * 0.197)))
                            Divider()
                        }
                        VStack(spacing: 0) {
                            stage(scene)
                            if show.showNotes, proxy.size.height > 277 {
                                Divider()
                                notes(scene)
                            }
                            Divider()
                            footer(scene, compact: compact)
                        }
                    }
                } else if let message = show.error {
                    ContentUnavailableView(
                        "Can’t Show Presentation", systemImage: "exclamationmark.triangle",
                        description: Text(message))
                } else {
                    ContentUnavailableView {
                        Label("No Slides", systemImage: "rectangle.stack")
                    } description: {
                        Text("Select ideas in the outline or add slides from the entire map.")
                    } actions: {
                        Button("Choose on Map…") { editor.openSlideSource() }
                        Button("Add Ideas from Map") {
                            editor.activate(.presentation); editor.completeSlides(reorder: true)
                        }
                        .accessibilityIdentifier("add-all-slides")
                    }
                }
            }.disabled(editor.draft != nil)
        }.background(Color(nsColor: .windowBackgroundColor)).frame(minWidth: 236, minHeight: 145)
            .sheet(isPresented: $show.exporting) {
                if let scene = show.scene {
                    SlideExportSheet(editor: editor, scene: scene, slots: show.indices, index: show.index)
                }
            }
            .sheet(item: $show.source) { source in SlideSourceSheet(editor: editor, source: source) }
            .sheet(item: $show.dialog) { dialog in SlideDetailsSheet(editor: editor, action: dialog) }
    }

    private func titleBar(compact: Bool) -> some View {
        HStack(spacing: 10) {
            Button("Slide Navigator", systemImage: "sidebar.left") {
                activate()
                if compact { quickList.toggle() } else { show.showNavigator.toggle() }
            }.labelStyle(.iconOnly).help("Show or hide slide navigator")
                .disabled(show.scene == nil)
                .popover(isPresented: $quickList, arrowEdge: .bottom) {
                    if let scene = show.scene {
                        SlideNavigator(editor: editor, scene: scene).frame(width: 185, height: 342)
                            .onChange(of: show.index) { quickList = false }
                    }
                }
            Menu {
                DeckMenu(editor: editor)
            } label: {
                Text(show.deck?.name ?? "Presentation").lineLimit(1).font(.headline)
            }
            .menuStyle(.borderlessButton).fixedSize(horizontal: false, vertical: true).frame(
                maxWidth: 240, alignment: .leading
            )
            .accessibilityLabel("Choose Presentation").accessibilityIdentifier("choose-deck")
            Spacer(minLength: 0)
            if show.suggested && !compact {
                Button("Keep Slides", systemImage: "square.and.arrow.down") {
                    activate(); editor.saveSuggestedDeck()
                }
                .help("Save these suggested slides in the map").accessibilityIdentifier("keep-slides")
                .fixedSize()
            }
            Menu {
                AddSlidesMenu(editor: editor)
            } label: {
                Label("Add Slides", systemImage: "plus")
            }
            .labelStyle(.iconOnly).menuStyle(.borderlessButton).fixedSize().help("Add slides")
            Menu {
                PresentationMenu(editor: editor)
            } label: {
                Label("Slide Options", systemImage: "ellipsis.circle")
            }
            .labelStyle(.iconOnly).menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            .help("Slide options").accessibilityIdentifier("slide-options")
        }.buttonStyle(.borderless).padding(.horizontal, 12).frame(height: 36).background(.bar)
    }
    private func stage(_ scene: SlideScene) -> some View {
        GeometryReader { proxy in
            let side = max(1, min(proxy.size.width, proxy.size.height * 16 / 9))
            SlidePreview(
                scene: scene, frame: PresentationFrame(index: show.index), editor: editor, scale: show.scale
            )
            .frame(width: side, height: side * 9 / 16)
            .overlay(Rectangle().strokeBorder(.quaternary).allowsHitTesting(false))
            .shadow(color: .black.opacity(0.14), radius: 5, y: 2)
            .contextMenu { SlideActions(editor: editor) }
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }.padding(14).background(Color(nsColor: .underPageBackgroundColor))
    }
    private func footer(_ scene: SlideScene, compact: Bool) -> some View {
        HStack(spacing: 10) {
            Button("Previous", systemImage: "chevron.backward") { editor.jumpToSlide(show.index - 1) }
                .help("Previous slide").disabled(show.index == 0)
            Button("\(show.index+1) of \(show.count)") {
                activate(); show.dialog = .jump
            }
            .help("Go to slide").monospacedDigit().fixedSize()
            Button("Next", systemImage: "chevron.forward") { editor.jumpToSlide(show.index + 1) }
                .help("Next slide").disabled(show.index >= show.count - 1)
            if !compact {
                Divider().frame(height: 14)
                Text(scene.title(at: show.index)).lineLimit(1)
            }
            Spacer(minLength: 0)
            if !compact {
                Label(slideTime(scene.timeline.duration), systemImage: "clock")
                    .labelStyle(.titleAndIcon).foregroundStyle(.secondary).monospacedDigit()
                    .fixedSize().help("Total time with automatic playback")
            }
            if show.scale != 1 {
                Button(Double(show.scale).formatted(.percent.precision(.fractionLength(0)))) { show.fit() }
                    .fixedSize().help("Reset preview zoom")
            }
            Button("Notes", systemImage: "note.text") {
                activate()
                if compact, show.selected.count == 1 { show.dialog = .notes } else { show.showNotes.toggle() }
            }.help("Show presenter notes")
        }.font(.callout).buttonStyle(.borderless).labelStyle(.iconOnly)
            .padding(.horizontal, 12).frame(height: 36).background(.bar)
    }
    private func notes(_ scene: SlideScene) -> some View {
        let value = scene.notes(at: show.index)
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("Presenter Notes").font(.headline)
                Spacer()
                Button("Edit…") {
                    activate(); show.dialog = .notes
                }
                .disabled(show.selected.count != 1)
            }
            ScrollView {
                Text(value.isEmpty ? "No notes on this slide" : value)
                    .foregroundStyle(value.isEmpty ? .secondary : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled)
            }
        }.padding(12).frame(height: 106)
    }
    private func activate() { editor.activate(.presentation) }
}

struct SlideNavigator: View {
    let editor: EditorSession
    let scene: SlideScene
    private var show: SlideSession { editor.presentation }
    var body: some View {
        ScrollViewReader { proxy in
            List(selection: Binding(get: { show.selected }, set: { editor.selectSlides($0) })) {
                ForEach(scene.deck.slides.enumerated(), id: \.element.id) { index, slide in
                    VStack(alignment: .leading, spacing: 4) {
                        SlidePreview(scene: scene, frame: PresentationFrame(index: index))
                            .aspectRatio(16.0 / 9, contentMode: .fit)
                            .overlay(Rectangle().strokeBorder(.quaternary))
                            .accessibilityHidden(true)
                        HStack(spacing: 4) {
                            Text("\(index + 1)  \(scene.title(at: index))").monospacedDigit().lineLimit(1)
                                .accessibilityLabel("Slide \(index + 1), " + scene.title(at: index))
                                .accessibilityIdentifier("slide-caption-\(index + 1)")
                            Spacer(minLength: 0)
                            if slide.targets.count > 1 { Image(systemName: "rectangle.3.group").accessibilityLabel("Grouped ideas") }
                            if !slide.style.notes.isEmpty { Image(systemName: "note.text").accessibilityLabel("Speaker notes") }
                        }
                        // Thumbnails can be pure white in a dark sidebar.
                        // Keep the caption on a stable system surface even
                        // when selection or window vibrancy changes.
                        .font(.callout).foregroundStyle(Color(nsColor: .labelColor))
                        .padding(.horizontal, 6).padding(.vertical, 4)
                        .background(Color(nsColor: .controlBackgroundColor), in: .rect(cornerRadius: 5))
                    }
                    .padding(.vertical, 5).tag(slide.id).id(slide.id)
                }.onMove { picked, target in
                    editor.selectSlides(Set(picked.map { scene.deck.slides[$0].id }))
                    editor.moveSlides(to: target)
                }
            }.listStyle(.sidebar)
                .accessibilityIdentifier("slide-navigator")
                .contextMenu(forSelectionType: UUID.self) { ids in
                    if ids.isEmpty {
                        AddSlidesMenu(editor: editor)
                    } else {
                        SlideActions(editor: editor, context: ids)
                    }
                }
                .onDeleteCommand { if editor.slidesActive { editor.removeSlides() } }
                .onChange(of: show.current?.id, initial: true) { _, value in
                    if let value { proxy.scrollTo(value) }
                }
        }
    }
}

func slideTime(_ seconds: Double) -> String {
    let total = Int(min(1e12, max(0, seconds)).rounded())
    let hours = total / 3600
    return (hours > 0 ? "\(hours):" : "")
        + String(format: hours > 0 ? "%02d:%02d" : "%d:%02d", (total / 60) % 60, total % 60)
}
