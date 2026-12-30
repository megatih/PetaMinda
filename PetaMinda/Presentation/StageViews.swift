import AppKit
import MindaCore
import MindaRender
import QuickLook
import SwiftUI

struct AudienceView: View {
    let session: StageWindows
    let player: StagePlayer
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if !player.blank {
                StagePicture(scene: player.scene, frame: player.frame)
            }
        }.contentShape(Rectangle())
            .onTapGesture { if player.mode != .kiosk { session.step(1) } }
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier("audience-slide")
            .accessibilityLabel(player.blank ? "Audience slide hidden" : "Slide " + player.visibility)
            .accessibilityHint("Use the arrows to change slides, P for presenter display and Escape to stop.")
            .accessibilityAction(named: "End Presentation") { session.end() }
            .contextMenu {
                Button("Next Slide") { session.step(1) }
                Button("Previous Slide") { session.step(-1) }
                Button(player.running ? "Pause" : "Resume") { session.toggle() }
                Button("Toggle Presenter Display") { session.togglePresenter() }
                Button(player.blank ? "Show Slide" : "Hide Slide") { player.blank.toggle() }
                Divider()
                Button("End Presentation") { session.end() }
            }
    }
}

private struct StagePicture: View {
    let scene: SlideScene
    let frame: PresentationFrame
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        GeometryReader { proxy in
            let width = max(1, min(proxy.size.width, proxy.size.height * 16 / 9))
            SlidePreview(scene: scene, frame: frame, reducedMotion: reduced)
                .frame(width: width, height: width * 9 / 16)
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
    }
}

struct PresenterView: View {
    let session: StageWindows
    @Bindable var player: StagePlayer

    private var next: Int? { player.next }
    var body: some View {
        VStack(spacing: 0) {
            controls
            Divider()
            GeometryReader { proxy in
                let wide = proxy.size.width > 770
                HStack(spacing: 0) {
                    if player.showOutline {
                        outline
                        Divider()
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .center, spacing: 16) {
                            VStack(alignment: .leading) {
                                Text(player.blank ? "Hidden from audience" : "Current Slide").font(.headline)
                                StagePicture(scene: player.scene, frame: player.frame).background(.black)
                                    .accessibilityElement().accessibilityLabel(player.title)
                            }
                            VStack(alignment: .leading) {
                                Text("Up Next").font(.headline)
                                if let index = next {
                                    StagePicture(scene: player.scene, frame: PresentationFrame(index: index))
                                        .aspectRatio(16.0 / 9, contentMode: .fit).background(.black)
                                        .accessibilityHidden(true)
                                    Text(player.scene.title(at: index)).lineLimit(2)
                                } else {
                                    Label("End of show", systemImage: "flag.checkered").foregroundStyle(.secondary)
                                }
                            }
                            .frame(
                                width: max(128, min(320, proxy.size.width * (wide ? 0.28 : 0.24))),
                                alignment: .leading)
                        }.frame(height: max(117, proxy.size.height * 0.52))
                        ProgressView(value: player.frame.time, total: player.scene.timeline.duration)
                            .accessibilityLabel("Presentation progress")
                        HStack {
                            Text(player.title).font(.title2.bold()).lineLimit(1)
                            Spacer()
                            if !session.number.isEmpty { Text("Go to \(session.number)").monospacedDigit() }
                            Text("\(player.frame.index+1) of \(player.count)").monospacedDigit().foregroundStyle(
                                .secondary)
                        }
                        ScrollView {
                            VStack(alignment: .leading, spacing: 12) {
                                Text(player.notes.isEmpty ? "No presenter notes" : player.notes)
                                    .font(.title3).foregroundStyle(player.notes.isEmpty ? .secondary : .primary)
                                    .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                                if player.showLinks {
                                    StageCues(
                                        scene: player.scene, index: player.frame.index, pause: session.pauseForCue)
                                }
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }.padding(wide ? 20 : 12)
                }
            }
            Divider()
            HStack(spacing: 12) {
                Button("Previous", systemImage: "chevron.left") { session.step(-1) }
                    .disabled(player.frame.index == 0 && player.mode != .kiosk)
                Button(next == nil ? "Finish" : "Next", systemImage: "chevron.right") { session.step(1) }
                Menu("Go to Slide") {
                    ForEach(player.scene.deck.slides.indices, id: \.self) { n in
                        Button("\(n+1) · " + player.scene.title(at: n)) { session.jump(n) }
                    }
                }.fixedSize()
                Spacer()
                if let issue = player.problem {
                    Label(issue, systemImage: "speaker.slash").font(.callout).lineLimit(2)
                } else {
                    if player.waiting { Text("Waiting").foregroundStyle(.secondary) }
                    Text(slideTime(player.frame.time) + " / " + slideTime(player.scene.timeline.duration))
                        .monospacedDigit().help("Position in automatic playback")
                }
            }.padding(12)
        }.background(Color(nsColor: .windowBackgroundColor))
            .accessibilityElement(children: .contain).accessibilityIdentifier("presenter-controls")
    }
    private var controls: some View {
        HStack(spacing: 14) {
            Group {
                Toggle("Slide Outline", systemImage: "sidebar.left", isOn: $player.showOutline).toggleStyle(
                    .button
                ).help("Slide outline (O)")
                Button(player.running ? "Pause" : "Play", systemImage: player.running ? "pause.fill" : "play.fill")
                { session.toggle() }
                .help("Pause or resume (S)")
                Button(
                    player.muted ? "Unmute" : "Mute",
                    systemImage: player.muted ? "speaker.slash" : "speaker.wave.2"
                ) { session.toggleMute() }
                .disabled(player.scene.timeline.clips.isEmpty).help("Toggle sound (M)")
                Toggle("Hide Slide", systemImage: "rectangle.slash", isOn: $player.blank).toggleStyle(.button)
                    .help("Black out the audience slide (B)")
                Toggle("Link Cues", systemImage: "link", isOn: $player.showLinks).toggleStyle(.button).help(
                    "Link cues")
            }.labelStyle(.iconOnly).buttonStyle(.borderless).font(.title3)
            Spacer()
            Label(slideTime(player.elapsed), systemImage: "timer").monospacedDigit().font(.title2)
                .help("Elapsed time")
            Spacer()
            Menu("Displays", systemImage: "display.2") {
                Button("Swap Displays") { session.swap() }.disabled(session.route.speaker == nil)
                ForEach(NSScreen.screens, id: \.displayNumber) { screen in
                    Button("Show on " + screen.localizedName) { session.project(on: screen.displayNumber) }
                }
                Button("Audience Only") { session.togglePresenter() }
            }.labelStyle(.iconOnly).fixedSize().help("Choose audience display")
            Button("End Show", systemImage: "stop.fill") { session.end() }
                .accessibilityIdentifier("exit-presentation").help("End presentation (Escape)")
        }.padding(.horizontal, 16).padding(.vertical, 10)
    }
    private var outline: some View {
        ScrollViewReader { proxy in
            List(selection: Binding<Int?>(get: { player.frame.index }, set: { if let n = $0 { session.jump(n) } }))
            {
                ForEach(player.scene.deck.slides.indices, id: \.self) { slot in
                    Text("\(slot+1)   " + player.scene.title(at: slot)).lineLimit(2).tag(slot)
                }
            }.frame(width: 170).listStyle(.sidebar).accessibilityLabel("Slide outline")
                .onChange(of: player.frame.index, initial: true) { _, n in proxy.scrollTo(n) }
        }
    }
}

private struct StageCues: View {
    let scene: SlideScene
    let index: Int
    let pause: () -> Void
    @State private var message = ""
    @State private var preview = AttachmentPreview()
    var body: some View {
        VStack(alignment: .leading) {
            ForEach(scene.links(at: index)) { link in
                if link.offersLocalPreview {
                    Button("Preview " + link.name, systemImage: "eye") {
                        pause()
                        message = ""
                        Task {
                            do { try await preview.present(link, in: scene.file) } catch is CancellationError {
                            } catch { message = error.localizedDescription }
                        }
                    }
                    .accessibilityIdentifier("preview-cue")
                }
                if let url = link.externalURL {
                    Button(link.name, systemImage: "arrow.up.right.square") { NSWorkspace.shared.open(url) }.help(
                        url.absoluteString)
                } else if let key = link.resourceKey, let bytes = scene.file.resources[key] {
                    Button("Save " + link.name + "…", systemImage: "arrow.down.doc") {
                        Task {
                            do { try await LocalFiles.save(bytes, name: link.name) } catch {
                                message = error.localizedDescription
                            }
                        }
                    }
                } else if let key = link.localID {
                    Button("Show " + link.name + " in Finder", systemImage: "folder") {
                        do {
                            let url = try LocalBookmarks.shared.resolve(key)
                            LocalFiles.access(url) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                        } catch { message = error.localizedDescription }
                    }
                } else {
                    Text(link.name).foregroundStyle(.secondary)
                }
            }
            if !message.isEmpty { Text(message).foregroundStyle(.secondary) }
        }
        .buttonStyle(.link)
        .quickLookPreview($preview.url)
        .onChange(of: index) { _, _ in
            preview.dismiss(); message = ""
        }
        .onDisappear { preview.dismiss() }
    }
}
