import AppKit
import MindaExamples
import SwiftUI

struct IllustrationView: View {
    @Bindable var shelf: IllustrationShelf
    @State private var license = false
    @FocusState private var focus: Focus?
    private enum Focus { case search, gallery }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                    TextField("Find an illustration", text: $shelf.query)
                        .textFieldStyle(.plain)
                        .focused($focus, equals: .search)
                        .accessibilityIdentifier("art-search")
                        .onSubmit { focus = .gallery }
                        .onKeyPress(.downArrow) {
                            focus = .gallery
                            return .handled
                        }
                    if !shelf.query.isEmpty {
                        Button("Clear Search", systemImage: "xmark.circle.fill") {
                            shelf.query = ""
                            focus = .search
                        }.labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 6).padding(.horizontal, 9)
                .background(.quinary, in: .rect(cornerRadius: 9))
                Picker("Field", selection: $shelf.field) {
                    Text("All Fields").tag(nil as ExampleField?)
                    Divider()
                    ForEach(ExampleField.allCases) { field in Text(field.title).tag(Optional(field)) }
                }.labelsHidden().frame(width: 171).accessibilityIdentifier("art-field")
            }
            .padding(.horizontal, 16).frame(height: 50)
            Divider()
            if !shelf.loaded {
                ProgressView("Loading illustrations…").frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let current = shelf.current {
                HStack(spacing: 0) {
                    grid
                    Divider()
                    detail(current).frame(minWidth: 185, idealWidth: 220, maxWidth: 255)
                }
            } else {
                ContentUnavailableView {
                    Label("No Illustrations Found", systemImage: "magnifyingglass")
                } description: {
                    Text("Try a shorter name or a different field.")
                } actions: {
                    Button("Show All Illustrations") {
                        shelf.clear(); focus = .search
                    }
                    .accessibilityIdentifier("art-clear")
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(isPresented: $license) {
            LicenseReader(source: .artwork, credit: shelf.current?.credit).presentationSizing(.fitted)
        }
    }

    private var grid: some View {
        GeometryReader { proxy in
            let count = max(2, Int((proxy.size.width - 22) / 110))
            ScrollViewReader { scroll in
                ScrollView {
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible(), spacing: 9), count: count), spacing: 12
                    ) {
                        ForEach(shelf.results) { topic in
                            let selected = shelf.current?.id == topic.id
                            Button {
                                shelf.select(topic.id)
                                focus = .gallery
                            } label: {
                                VStack(spacing: 6) {
                                    IllustrationImage(topic: topic)
                                        .frame(height: 88)
                                        .padding(.top, 8)
                                    Text(topic.title)
                                        .font(.callout.weight(selected ? .semibold : .regular))
                                        .lineLimit(2).multilineTextAlignment(.center)
                                        .frame(maxWidth: .infinity, minHeight: 34, alignment: .top)
                                        .padding(.horizontal, 5)
                                }
                                .padding(.bottom, 6)
                                .background(
                                    selected
                                        ? AnyShapeStyle(Color.accentColor.opacity(0.13)) : AnyShapeStyle(.quinary),
                                    in: .rect(cornerRadius: 12)
                                )
                                .overlay {
                                    if selected {
                                        RoundedRectangle(cornerRadius: 12).strokeBorder(.tint, lineWidth: 2)
                                    }
                                }
                                .contentShape(.rect)
                            }
                            .id(topic.id)
                            .buttonStyle(.plain)
                            .focusable(false)
                            .help(topic.alt)
                            .accessibilityIdentifier("art-" + topic.id)
                            .accessibilityLabel(topic.title)
                            .accessibilityHint(topic.alt)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }.padding(14)
                }
                .focusable().focused($focus, equals: .gallery)
                .accessibilityLabel("Illustrations")
                .onMoveCommand { direction in
                    switch direction {
                    case .left: shelf.move(by: -1)
                    case .right: shelf.move(by: 1)
                    case .up: shelf.move(by: -count)
                    case .down: shelf.move(by: count)
                    @unknown default: return
                    }
                    if let id = shelf.current?.id { scroll.scrollTo(id) }
                }
                .onChange(of: shelf.results.map(\.id)) { _, _ in
                    if let id = shelf.current?.id { scroll.scrollTo(id) }
                }
            }
        }.frame(minWidth: 310, maxWidth: .infinity, maxHeight: .infinity)
    }

    private func detail(_ topic: ExampleTopic) -> some View {
        GeometryReader { proxy in
            VStack(spacing: 12) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        IllustrationImage(topic: topic)
                            .aspectRatio(1, contentMode: .fit).padding(9)
                            .frame(height: min(223, max(96, proxy.size.height - 195)))
                            .background(Color.white, in: .rect(cornerRadius: 12))
                            .frame(maxWidth: .infinity)
                        Text(topic.field.title).font(.callout).foregroundStyle(.secondary)
                        Text(topic.title).font(.title3.bold())
                        Text(topic.alt).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }.id(topic.id)
                Button("CC BY-SA 4.0", systemImage: "info.circle") { license = true }
                    .accessibilityIdentifier("art-license").buttonStyle(.link)
                    .help("Artwork credit and license")
            }.padding(16)
        }
    }
}

private struct IllustrationImage: View {
    let topic: ExampleTopic
    @State private var image: CGImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 2).resizable().interpolation(.high).scaledToFit()
            } else if failed {
                Image(systemName: "photo.badge.exclamationmark").foregroundStyle(.secondary)
            } else {
                ProgressView().controlSize(.small)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityHidden(true)
        .task(id: topic.id) {
            failed = false
            image = nil
            do {
                let art = try await ShelfArtwork.thumbnail(topic)
                try Task.checkCancellation()
                image = art
            } catch is CancellationError {} catch { failed = true }
        }
    }
}

struct MapCredits: View {
    private static var pasteboard: NSPasteboard {
        #if DEBUG
            if let raw = UserDefaults.standard.string(forKey: "PetaMindaTemporaryLibrary"),
                UUID(uuidString: raw) != nil
            {
                return NSPasteboard(name: .init("PetaMinda.Credits." + raw))
            }
        #endif
        return .general
    }

    static func copy(_ value: String, to board: NSPasteboard) -> Bool {
        board.clearContents()
        return board.setString(value, forType: .string)
    }

    let text: String
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Map Credits").font(.title2.bold())
            Text("Keep the notices for example text and pictures you share. Describe any changes you’ve made.")
                .foregroundStyle(.secondary)
            ScrollView {
                Text(verbatim: text).textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(14)
            }.background(.background, in: .rect(cornerRadius: 10))
            HStack {
                Button("Copy Credits", systemImage: "doc.on.doc") {
                    copied = Self.copy(text, to: Self.pasteboard)
                }
                if copied { Text("Copied").foregroundStyle(.secondary) }
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20).frame(width: 520, height: 352)
        .onExitCommand { dismiss() }
    }
}
