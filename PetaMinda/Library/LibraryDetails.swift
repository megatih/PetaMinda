import MindaFiles
import SwiftUI

private struct LibraryThumbnail: View {
    let library: LibrarySession
    let entry: LibraryEntry
    @State private var image: CGImage?
    @State private var failed = false

    var body: some View {
        ZStack {
            if entry.locked {
                Image(systemName: "lock.fill").accessibilityLabel("Protected")
            } else if failed {
                Image(systemName: "exclamationmark.triangle").foregroundStyle(.secondary)
                    .accessibilityLabel("Preview unavailable")
            } else if let image {
                Image(decorative: image, scale: 2).resizable().scaledToFit()
            } else {
                Image(systemName: entry.kind.symbol).accessibilityHidden(true)
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity).foregroundStyle(.secondary)
            .task(id: entry.id) {
                image = nil
                failed = false
                do { image = try await library.image(entry) } catch is CancellationError {} catch { failed = true }
            }
    }
}

struct LibraryRow: View {
    let library: LibrarySession
    let entry: LibraryEntry
    var body: some View {
        HStack(spacing: 10) {
            LibraryThumbnail(library: library, entry: entry)
                .frame(width: 52, height: 42).background(.background.secondary)
                .clipShape(.rect(cornerRadius: 5)).overlay(
                    RoundedRectangle(cornerRadius: 5).strokeBorder(.quaternary))
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.name).font(.body.weight(.medium)).lineLimit(2)
                Text(entry.kind.title).font(.callout).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if entry.favorite {
                Image(systemName: "star.fill").font(.caption).accessibilityLabel("Favorite")
            }
        }.padding(.vertical, 5).contentShape(.rect)
    }
}

struct LibraryDetails: View {
    let library: LibrarySession
    let entry: LibraryEntry
    @Binding var place: LibraryPlacement
    @Binding var password: String
    let choices: [LibraryPlacement]
    let canReveal: Bool

    var body: some View {
        GeometryReader { size in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    LibraryThumbnail(library: library, entry: entry)
                        .font(.largeTitle)
                        .frame(height: max(92, min(size.size.height * 0.47, 315)))
                        .clipShape(.rect(cornerRadius: 8))
                    Text(entry.name).font(.title3.weight(.semibold)).textSelection(.enabled)
                    if !entry.trashed {
                        if choices.isEmpty {
                            Text("Open a map to insert this picture.").foregroundStyle(.secondary)
                        } else {
                            if choices.count > 1 {
                                Picker("Use as", selection: $place) {
                                    ForEach(choices) { item in Text(item.rawValue).tag(item) }
                                }.fixedSize()
                            }
                            if entry.locked {
                                SecureField("Password", text: $password).accessibilityIdentifier(
                                    "library-password")
                                if place != .document {
                                    Label(
                                        canReveal
                                            ? "The inserted copy will use this map’s password."
                                            : "The inserted copy won’t be password protected.",
                                        systemImage: "lock.open"
                                    )
                                    .font(.callout).fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                    if !entry.label.notes.isEmpty {
                        Text(entry.label.notes).textSelection(.enabled)
                    }
                    Divider()
                    VStack(alignment: .leading, spacing: 5) {
                        if entry.folder != nil {
                            Label(library.index.path(entry.folder), systemImage: "folder")
                        }
                        Text("Modified \(entry.modified.formatted(date:.abbreviated,time:.shortened))")
                        Text(entry.size.formatted(.byteCount(style: .file)))
                    }.font(.callout).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
            }
        }
    }
}
