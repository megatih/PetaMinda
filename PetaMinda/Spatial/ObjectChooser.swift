import MindaCore
import MindaRender
import SwiftUI

/// Bound the cache to the 48 catalog entries. Build previews in order of
/// demand, away from the UI actor, so the sheet is usable immediately.
private actor ObjectImages {
    static let shared = ObjectImages()
    private var cache = [SpatialObject: CGImage]()
    func image(_ model: SpatialObject) -> CGImage? {
        if let image = cache[model] { return image }
        guard !Task.isCancelled, let image = try? model.preview(side: 200) else { return nil }
        cache[model] = image
        return image
    }
}

struct ObjectPicture: View {
    let model: SpatialObject
    @State private var image: CGImage?
    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 2).resizable().scaledToFit()
            } else {
                Image(systemName: "cube").foregroundStyle(.secondary)
            }
        }.accessibilityHidden(true)
            .task(id: model) { image = await ObjectImages.shared.image(model) }
    }
}

struct ObjectChooser: View {
    let editor: EditorSession
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var category: ObjectCategory?
    private var matches: [SpatialObject] {
        SpatialObject.allCases.filter { model in
            (category == nil || model.category == category)
                && (query.isEmpty || model.title.localizedCaseInsensitiveContains(query)
                    || model.category.title.localizedCaseInsensitiveContains(query))
        }
    }
    private func choose(_ model: SpatialObject?) {
        editor.chooseObject(model)
        dismiss()
    }
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("3D Objects").font(.title2.weight(.semibold))
                Spacer()
                Picker("Category", selection: $category) {
                    Text("All Categories").tag(ObjectCategory?.none)
                    ForEach(ObjectCategory.allCases, id: \.self) { item in Text(item.title).tag(Optional(item)) }
                }.labelsHidden().frame(width: 144)
                HStack(spacing: 5) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Search objects", text: $query).textFieldStyle(.plain)
                }.padding(.horizontal, 8).frame(width: 172, height: 25)
                    .background(.quinary, in: RoundedRectangle(cornerRadius: 7))
            }.padding(16)
            Divider()
            if matches.isEmpty {
                ContentUnavailableView.search(text: query).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 99), spacing: 9)], spacing: 9) {
                        ForEach(matches, id: \.self) { item in
                            Button {
                                choose(item)
                            } label: {
                                VStack(spacing: 1) {
                                    ObjectPicture(model: item).frame(width: 82, height: 82)
                                    Text(item.title).font(.callout).lineLimit(1).minimumScaleFactor(0.86)
                                }.frame(maxWidth: .infinity).padding(.bottom, 7).padding(.top, 4)
                                    .background(.background, in: RoundedRectangle(cornerRadius: 12))
                                    .overlay {
                                        if item == editor.current?.spatial.object {
                                            RoundedRectangle(cornerRadius: 12).strokeBorder(.tint, lineWidth: 2)
                                        }
                                    }
                            }.buttonStyle(.plain)
                                .accessibilityIdentifier("object-" + item.rawValue)
                                .accessibilityAddTraits(item == editor.current?.spatial.object ? .isSelected : [])
                        }
                    }.padding(14)
                }.id(category)
            }
            Divider()
            HStack {
                Button("Remove Object") { choose(nil) }
                    .disabled(editor.selection.count == 1 && editor.current?.spatial.object == nil)
                Spacer()
                if editor.selection.count > 1 {
                    Text("Apply to \(editor.selection.count) ideas").foregroundStyle(.secondary)
                }
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
            }.padding(15)
        }.frame(width: 600, height: 510)
    }
}
