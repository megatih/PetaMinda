import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

struct SlideSourceSheet: View {
    let editor: EditorSession
    @Bindable var source: SlideSource
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var message: String?
    private var count: String {
        source.ids.count == 1 ? "1 idea selected" : "\(source.ids.count) ideas selected"
    }
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Choose on Map").font(.title3.bold())
                Spacer()
                Menu("Select") {
                    Button("All") { source.choose(.all) }
                    Button("None") { source.choose(.none) }
                    Button("Invert Selection") { source.choose(.inverse) }
                    Divider()
                    Button("Siblings") { source.choose(.siblings) }
                    Button("Descendants") { source.choose(.descendants) }
                }.fixedSize()
                ControlGroup {
                    Button("Zoom Out", systemImage: "minus") { source.surface?.zoom(0.8) }.help("Zoom out")
                    Button("Fit", systemImage: "viewfinder") { source.surface?.fit() }.help("Fit map")
                    Button("Zoom In", systemImage: "plus") { source.surface?.zoom(1.25) }.help("Zoom in")
                }.labelStyle(.iconOnly).fixedSize()
            }.padding(.horizontal, 18).padding(.vertical, 12)
            Divider()
            HStack(spacing: 0) {
                choices.frame(minWidth: 184, idealWidth: 224, maxWidth: 238)
                Divider()
                SlideSourceBridge(source: source).frame(minWidth: 330, maxWidth: .infinity, maxHeight: .infinity)
            }
            Divider()
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Text(count).monospacedDigit()
                    Spacer()
                    Toggle("Group on one slide", isOn: $source.group).toggleStyle(.checkbox).disabled(
                        source.ids.count < 2)
                    Divider().frame(height: 16)
                    HStack(spacing: 4) {
                        Text("Start at slide")
                        TextField("1", text: $source.number)
                            .frame(width: 62)
                            .multilineTextAlignment(.trailing)
                            .accessibilityLabel("First slide position")
                        Stepper("Start at slide", value: $source.position, in: 1...(source.count + 1))
                            .labelsHidden()
                    }.fixedSize()
                }
                HStack {
                    if !source.current(in: editor) {
                        Text("The presentation changed. Close and choose again.").foregroundStyle(.secondary)
                    } else if !(1...(source.count + 1)).contains(source.position) {
                        Text("Enter a position from 1 to \(source.count+1).")
                    } else if let message {
                        Text(message).foregroundStyle(.secondary)
                    } else {
                        Text("Shift-click or use Shift and the arrow keys to add ideas in order.")
                            .foregroundStyle(.secondary).font(.callout)
                    }
                    Spacer()
                    Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                    Button(source.group || source.ids.count == 1 ? "Add Slide" : "Add Slides") {
                        if source.insert(in: editor) {
                            dismiss()
                        } else {
                            message = "Couldn’t add the selected ideas."
                        }
                    }.keyboardShortcut(.defaultAction)
                        .accessibilityIdentifier("add-chosen-slides")
                        .disabled(!source.canInsert || !source.current(in: editor))
                }
            }.padding(.horizontal, 18).padding(.vertical, 14)
        }.frame(
            minWidth: 645, idealWidth: 820, maxWidth: .infinity, minHeight: 368, idealHeight: 520,
            maxHeight: .infinity)
    }
    private var choices: some View {
        let ordered = Dictionary(uniqueKeysWithValues: source.ids.enumerated().map { ($0.element, $0.offset + 1) })
        let all = source.scene.layout.index.visible
        let shown = query.isEmpty ? all : all.filter { source.title($0).localizedStandardContains(query) }
        return VStack(spacing: 0) {
            TextField("Find ideas", text: $query).textFieldStyle(.roundedBorder).padding(10)
                .accessibilityLabel("Find ideas")
            Divider()
            if shown.isEmpty {
                ContentUnavailableView.search(text: query)
            } else {
                List(shown, id: \.self) { key in
                    Toggle(
                        isOn: Binding(
                            get: { ordered[key] != nil }, set: { _ in source.pick(key, extending: true) })
                    ) {
                        HStack {
                            Text(source.title(key)).lineLimit(2)
                            Spacer(minLength: 1)
                            if let number = ordered[key] {
                                Text("\(number)").monospacedDigit().font(.caption).foregroundStyle(.secondary)
                                    .accessibilityLabel("Number \(number)")
                            }
                        }
                    }.toggleStyle(.checkbox).help(source.title(key))
                }.listStyle(.inset)
            }
        }.background(Color(nsColor: .controlBackgroundColor))
    }
}

private struct SlideSourceBridge: NSViewRepresentable {
    let source: SlideSource
    func makeNSView(context: Context) -> SlideSourceCanvas { SlideSourceCanvas(source) }
    func updateNSView(_ view: SlideSourceCanvas, context: Context) {
        view.update(source.ids)
    }
}
