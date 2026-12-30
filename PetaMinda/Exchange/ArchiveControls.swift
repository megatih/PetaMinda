import MindaCore
import SwiftUI
import UniformTypeIdentifiers

struct PackControls: View {
    let items: [ArchiveList.File]
    @Binding var included: [UUID: URL]

    var body: some View {
        if !items.isEmpty {
            Divider()
            HStack {
                Text("Include linked files").font(.headline)
                Spacer()
                Text("\(included.count) of \(items.count)").monospacedDigit().foregroundStyle(.secondary)
            }
            List(items) { item in
                PackRow(item: item, choice: Binding(get: { included[item.id] }, set: { included[item.id] = $0 }))
            }.listStyle(.inset).frame(height: min(168, CGFloat(items.count * 50 + 12)))
        }
    }
}

private struct PackRow: View {
    let item: ArchiveList.File
    @Binding var choice: URL?
    @State private var resolved: URL?

    var body: some View {
        HStack {
            Toggle(isOn: Binding(get: { choice != nil }, set: { choice = $0 ? resolved : nil })) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(resolved?.lastPathComponent ?? item.link.name).lineLimit(1).truncationMode(.middle)
                    Text(
                        resolved?.deletingLastPathComponent().path(percentEncoded: false)
                            ?? "Choose a copy of this file"
                    )
                    .lineLimit(1).truncationMode(.middle).font(.caption).foregroundStyle(.secondary)
                }
            }.disabled(resolved == nil)
                .help(resolved?.path(percentEncoded: false) ?? item.owner)
            Spacer()
            Button("Choose…") {
                Task {
                    let types: [UTType] = item.link.kind == .child ? [.petaMinda] : []
                    if let url = await LocalFiles.choose("Include", types: types).first {
                        resolved = url; choice = url
                    }
                }
            }.accessibilityLabel("Choose a file for \(item.link.name)")
        }.padding(.vertical, 4)
            .task(id: item.id) {
                if let choice { resolved = choice } else { resolved = try? LocalBookmarks.shared.resolve(item.id) }
            }
    }
}

struct RecordingControls: View {
    let items: [ArchiveList.File]
    @Binding var selection: Set<UUID>
    @Binding var wave: Bool
    var body: some View {
        if !items.isEmpty {
            Divider()
            Picker("Format of recordings", selection: $wave) {
                Text("Original").tag(false)
                Text("WAV · 16-bit PCM").tag(true)
            }.pickerStyle(.segmented)
            HStack {
                Text("\(selection.count) of \(items.count) selected").foregroundStyle(.secondary)
                Spacer()
                Button("Select All") { selection = Set(items.map(\.id)) }.disabled(selection.count == items.count)
                Button("Deselect All") { selection = [] }.disabled(selection.isEmpty)
            }.controlSize(.small)
            List(items) { item in
                Toggle(
                    isOn: Binding(
                        get: { selection.contains(item.id) },
                        set: { state in
                            if state { selection.insert(item.id) } else { selection.remove(item.id) }
                        })
                ) {
                    HStack {
                        Text(item.link.name).lineLimit(1)
                        Spacer()
                        Text(item.owner).foregroundStyle(.secondary).lineLimit(1)
                        if let seconds = item.link.seconds {
                            Text(Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond)))
                                .monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                }
            }.listStyle(.inset).frame(height: min(208, CGFloat(items.count * 32 + 8)))
        }
    }
}
