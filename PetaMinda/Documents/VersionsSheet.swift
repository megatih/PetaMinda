import SwiftUI

struct VersionsSheet: View {
    let source: URL
    @Environment(\.newDocument) private var newDocument
    @Environment(\.dismiss) private var dismiss
    @State private var revisions = [DiskRevision]()
    @State private var selected: URL?
    @State private var issue: String?
    @State private var request: Request? = .list
    private enum Request: Equatable { case list, open(URL) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Saved Versions", systemImage: "clock.arrow.circlepath").font(.headline)
                Spacer()
                Button("Refresh", systemImage: "arrow.clockwise") { request = .list }
                    .labelStyle(.iconOnly).help("Check for new versions")
                    .disabled(request != nil)
            }
            Text(source.lastPathComponent).font(.title3).lineLimit(1).truncationMode(.middle)
            Text("Open a separate, editable copy. Your current map stays open and keeps its changes.")
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            List(revisions, selection: $selected) { revision in
                HStack(spacing: 12) {
                    Image(systemName: revision.current ? "doc" : "clock")
                        .font(.title3).foregroundStyle(.secondary).frame(width: 25)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(
                            revision.current
                                ? "Latest on Disk" : revision.conflict ? "Conflicting Version" : "Earlier Version"
                        )
                        .font(.headline)
                        if let date = revision.date {
                            Text(date.formatted(date: .long, time: .standard)).foregroundStyle(.secondary)
                        }
                    }
                }.padding(.vertical, 4).frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
            }
            .contextMenu(forSelectionType: URL.self) { ids in
                if let first = ids.first { Button("Open Copy") { request = .open(first) } }
            } primaryAction: { ids in
                if let first = ids.first { request = .open(first) }
            }
            .listStyle(.bordered(alternatesRowBackgrounds: false))
            .disabled(request != nil)
            .overlay { if request != nil { ProgressView().controlSize(.small) } }
            if let issue {
                Label(issue, systemImage: "exclamationmark.triangle").fixedSize(horizontal: false, vertical: true)
            } else {
                Text(
                    revisions.count == 1
                        ? "No earlier versions are available on this Mac."
                        : "Only versions available on this Mac are listed."
                )
                .foregroundStyle(.secondary)
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Open Copy") { if let selected { request = .open(selected) } }
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("open-version-copy")
                    .disabled(selected == nil || request != nil)
            }
        }
        .padding(20)
        .frame(minWidth: 435, idealWidth: 490, minHeight: 338, idealHeight: 400)
        .task(id: request) {
            guard let request else { return }
            issue = nil
            do {
                switch request {
                case .list:
                    revisions = []
                    selected = nil
                    let results = try await DiskRevision.list(source)
                    try Task.checkCancellation()
                    revisions = results
                    selected = revisions.first?.id
                case .open(let id):
                    guard let revision = revisions.first(where: { $0.id == id }) else {
                        throw HistoryIssue.changed
                    }
                    let copy = try await revision.copy()
                    try Task.checkCancellation()
                    dismiss()
                    newDocument(copy)
                }
            } catch is CancellationError { return } catch {
                if !Task.isCancelled { issue = error.localizedDescription }
            }
            if !Task.isCancelled { self.request = nil }
        }
    }
}
