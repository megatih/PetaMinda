import MindaExamples
import SwiftUI

struct ExampleDetail: View {
    let topic: ExampleTopic
    let opening: Bool
    let open: () -> Void
    @State private var proof: ExampleProof?
    @State private var errorMessage: String?
    @State private var zoom = ExampleZoom()
    @State private var license = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            Group {
                if let proof {
                    ExamplePreview(topic: topic, proof: proof, zoom: zoom)
                        .clipShape(.rect(cornerRadius: 13))
                        .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(.black.opacity(0.13)))
                        .shadow(color: .black.opacity(0.06), radius: 6, y: 2)
                        .focusedSceneValue(\.exampleZoom, zoom)
                } else if let errorMessage {
                    ContentUnavailableView(
                        "Preview Unavailable", systemImage: "exclamationmark.triangle",
                        description: Text(errorMessage))
                } else {
                    ProgressView("Drawing map…")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            HStack(spacing: 12) {
                HStack(spacing: 8) {
                    Button("Zoom Out", systemImage: "minus.magnifyingglass") { zoom.multiply(1 / 1.4) }
                        .help("Zoom out (⌘−)")
                    Button("Zoom In", systemImage: "plus.magnifyingglass") { zoom.multiply(1.4) }
                        .help("Zoom in (⌘+)")
                    Button("Actual Size", systemImage: "1.magnifyingglass") { zoom.actual() }
                        .help("Actual size (⌘1)")
                    Button("Zoom to Fit", systemImage: "arrow.down.right.and.arrow.up.left") { zoom.fit() }
                        .help("Fit the whole map (⌘0)")
                }.labelStyle(.iconOnly).disabled(proof == nil)
                Spacer(minLength: 0)
                Button("CC BY-SA 4.0") { license = true }
                    .buttonStyle(.link).font(.callout).accessibilityIdentifier("example-license")
                    .help("Example and artwork by PetaMinda contributors. Read the license.")
                Button(opening ? "Opening…" : "Open a Copy", action: open)
                    .buttonStyle(.borderedProminent).controlSize(.large)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("example-open")
            }
        }
        .padding(22)
        .frame(minWidth: 480, minHeight: 420)
        .background(.background)
        .sheet(isPresented: $license) {
            LicenseReader(source: .artwork, credit: topic.credit).presentationSizing(.fitted)
        }
        .task(id: topic.id) {
            guard proof == nil else { return }
            do {
                let result = try await ExampleProof.render(topic)
                try Task.checkCancellation()
                proof = result
            } catch is CancellationError {} catch { errorMessage = error.localizedDescription }
        }
    }

    private var header: some View {
        HStack(spacing: 16) {
            Group {
                if let proof {
                    Image(decorative: proof.illustration, scale: 2).resizable().scaledToFit()
                } else {
                    Color.clear
                }
            }
            .frame(minWidth: 77, idealWidth: 102, maxWidth: 112, minHeight: 77, idealHeight: 102, maxHeight: 112)
            .aspectRatio(1, contentMode: .fit)
            .accessibilityElement()
            .accessibilityLabel(topic.alt)
            VStack(alignment: .leading, spacing: 6) {
                Text(topic.title).font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                Text(topic.purpose).font(.title3)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 14) {
                    Label("\(topic.branchCount) branches", systemImage: "point.3.connected.trianglepath.dotted")
                    if topic.slideCount > 0 {
                        Label("\(topic.slideCount) slides", systemImage: "play.rectangle")
                    }
                    if topic.taskCount > 0 {
                        Label("\(topic.taskCount) tasks", systemImage: "checklist")
                    }
                    if topic.hasWorksheet { Label("Worksheet", systemImage: "tablecells") }
                }
                .font(.callout).foregroundStyle(.secondary)
                .padding(.top, 2)
            }.layoutPriority(1)
            Spacer(minLength: 0)
        }.fixedSize(horizontal: false, vertical: true)
    }
}
