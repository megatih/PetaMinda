import AppKit
import MindaCore
import MindaRender
import SwiftUI
import UniformTypeIdentifiers

struct IconLibrary: View {
    let editor: EditorSession
    @State private var search = ""
    @State private var category = "All"
    @State private var character = ""
    @FocusState private var entering: Bool
    @AppStorage("FavoriteMarkers") private var favorites = ""
    private var saved: Set<String> { Set(favorites.split(separator: "\n").map(String.init)) }
    private let columns = [GridItem(.adaptive(minimum: 74, maximum: 110), spacing: 8)]
    private var categories: [String] { ["All", "Favorites"] + Set(MapMarker.allCases.map(\.category)).sorted() }
    private var choices: [MapMarker] {
        let favorites = saved
        return MapMarker.allCases.filter { icon in
            (category == "All" || category == icon.category
                || category == "Favorites" && favorites.contains(icon.id))
                && (search.isEmpty || icon.name.localizedStandardContains(search)
                    || icon.category.localizedStandardContains(search))
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    private var iconSize: CGFloat { editor.current?.iconSize ?? (editor.current?.kind == .branch ? 32 : 24) }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                TextField("Find an icon", text: $search).accessibilityIdentifier("icon-search")
                Picker("Set", selection: $category) {
                    ForEach(categories, id: \.self) { Text($0) }
                }.labelsHidden().frame(width: 144)
                Stepper(
                    "\(Int(iconSize)) pt",
                    value: Binding(
                        get: { iconSize },
                        set: { value in
                            editor.editSelection("Icon Size") { $0.iconSize = value }
                        }), in: 10...120, step: 2
                ).monospacedDigit().fixedSize()
            }
            let visible = choices
            ScrollView {
                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(visible) { item in
                        let applied = editor.current?.icons.contains(item.id) == true
                        Button {
                            toggle(item.id)
                        } label: {
                            VStack(spacing: 5) {
                                if let image = MarkerCache.shared.art(item) {
                                    Image(decorative: image, scale: 2).resizable().frame(width: 34, height: 34)
                                }
                                Text(item.name).lineLimit(1).font(.caption)
                            }
                            .padding(.vertical, 8).frame(maxWidth: .infinity)
                            .background(
                                applied ? Color.accentColor.opacity(0.15) : Color.clear, in: .rect(cornerRadius: 9)
                            )
                            .overlay(alignment: .topTrailing) {
                                if saved.contains(item.id) {
                                    Image(systemName: "star.fill").font(.caption2).foregroundStyle(.orange)
                                        .padding(4)
                                }
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain).help(item.name)
                        .accessibilityLabel(item.name)
                        .accessibilityValue(applied ? "On" : "Off")
                        .accessibilityIdentifier("icon-" + item.id)
                        .contextMenu {
                            Button(
                                saved.contains(item.id) ? "Remove from Favorites" : "Add to Favorites",
                                systemImage: "star"
                            ) {
                                var ids = saved
                                if !ids.insert(item.id).inserted { ids.remove(item.id) }
                                favorites = ids.sorted().joined(separator: "\n")
                            }
                        }
                    }
                }.padding(9)
            }
            .frame(minHeight: 158)
            .background(.background, in: .rect(cornerRadius: 10))
            .overlay {
                if visible.isEmpty {
                    ContentUnavailableView(
                        category == "Favorites" ? "No Favorites" : "No Matching Icons", systemImage: "star",
                        description: Text("Control-click an icon to save it as a favorite."))
                }
            }
            if let icons = editor.current?.icons, !icons.isEmpty {
                HStack {
                    Text("On idea").foregroundStyle(.secondary)
                    ScrollView(.horizontal) {
                        HStack(spacing: 7) {
                            ForEach(Array(icons.enumerated()), id: \.offset) { i, key in
                                Button {
                                    toggle(key)
                                } label: {
                                    thumbnail(key)
                                }
                                .help("Remove from selection")
                                .accessibilityLabel("Remove \(MapMarker(key:key)?.name ?? "icon \(i+1)")")
                                .contextMenu {
                                    Button("Move Left") { reorder(i, -1) }.disabled(i == 0)
                                    Button("Move Right") { reorder(i, 1) }.disabled(i == icons.count - 1)
                                }
                            }
                        }
                    }.frame(height: 34)
                    Button("Clear") { editor.editSelection("Remove Icons") { $0.icons = [] } }
                }
            }
            HStack {
                Button("Custom Image…", systemImage: "photo") {
                    editor.chooseImage(.icons(Set(editor.selection)))
                }
                Spacer()
                TextField("Emoji", text: $character).frame(width: 64).focused($entering).onSubmit(insertCharacter)
                Button("Character Viewer", systemImage: "face.smiling") {
                    entering = true
                    NSApp.orderFrontCharacterPalette(nil)
                }.labelStyle(.iconOnly).help("Choose an emoji")
                Button("Add Emoji", action: insertCharacter).disabled(character.count != 1)
            }
        }
    }

    @ViewBuilder private func thumbnail(_ key: String) -> some View {
        if let marker = MapMarker(key: key), let image = MarkerCache.shared.art(marker) {
            Image(decorative: image, scale: 2).resizable().frame(width: 20, height: 20)
        } else if key.hasPrefix("emoji:") {
            Text(String(key.dropFirst(6)))
        } else if let path = Idea.customIconKey(key), let data = editor.displayFile.resources[path],
            let image = MapImage.decode(data, longestSide: 64)
        {
            Image(decorative: image, scale: 2).resizable().scaledToFit().frame(width: 20, height: 20)
        } else {
            Image(systemName: "questionmark")
        }
    }

    private func insertCharacter() {
        guard character.count == 1, character.first?.isWhitespace == false else { return }
        toggle("emoji:" + character)
        character = ""
    }

    private func toggle(_ key: String) {
        editor.edit("Change Icons") { file in
            try file.map.toggleIcon(key, on: Set(editor.selection))
            file.map.theme.showIcons = true
        }
    }

    private func reorder(_ slot: Int, _ distance: Int) {
        guard let id = editor.primary else { return }
        editor.edit("Reorder Icons") { file in
            try file.map.modify(id) { idea in
                guard idea.icons.indices.contains(slot), idea.icons.indices.contains(slot + distance) else {
                    return
                }
                idea.icons.swapAt(slot, slot + distance)
            }
        }
    }
}

private final class MarkerCache {
    static let shared = MarkerCache()
    private var images = [MapMarker: CGImage]()
    func art(_ item: MapMarker) -> CGImage? {
        if images[item] == nil { images[item] = item.image(side: 96) }
        return images[item]
    }
}
