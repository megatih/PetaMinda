import MindaCore
import MindaFiles
import MindaRender
import SwiftUI

struct DrawingSelector: View {
    @Binding var choices: DrawingChoices
    let catalog: DrawingCatalog
    var pathsOnly = false
    var entireDeck = false

    private var modes: [Workspace] {
        Workspace.allCases.filter { workspace in
            if pathsOnly { return workspace == .map || workspace.diagram != nil }
            return workspace != .presentation || !catalog.decks.isEmpty
        }
    }
    var body: some View {
        Picker("View", selection: $choices.workspace) {
            ForEach(modes) { mode in Label(mode.name, systemImage: mode.symbol).tag(mode) }
        }.accessibilityIdentifier("drawing-view")
        if choices.workspace == .presentation {
            Picker("Presentation", selection: $choices.deck) {
                ForEach(catalog.decks) { deck in Text(deck.name).tag(Optional(deck.id)) }
            }.onChange(of: choices.deck) { choices.slide = 0 }
            if !entireDeck, let deck = catalog.decks.first(where: { $0.id == choices.deck }) {
                Stepper(
                    "Slide \(choices.slide+1) of \(deck.slides.count)", value: $choices.slide,
                    in: 0...max(0, deck.slides.count - 1))
            }
        } else {
            Picker("Range", selection: $choices.root) {
                Text("Whole map").tag(IdeaID?.none)
                Divider()
                ForEach(catalog.roots) { entry in Text(entry.title).tag(Optional(entry.id)) }
            }.accessibilityIdentifier("drawing-range")
            if choices.workspace == .project {
                Picker("Layout", selection: $choices.table) {
                    Text("Gantt with tasks").tag(false)
                    Text("Task table").tag(true)
                }.pickerStyle(.segmented)
            }
        }
    }
}

private enum SizePreset: Int, CaseIterable, Identifiable {
    case thumbnail = 360, email = 960, web = 1440, hd = 1920, high = 4096, natural = 0, custom = -1
    var id: Int { rawValue }
    var label: String {
        switch self {
        case .thumbnail: "Thumbnail · 360"
        case .email: "Email · 960"
        case .web: "Web · 1,440"
        case .hd: "HD · 1,920"
        case .high: "High resolution · 4,096"
        case .natural: "Actual size"
        case .custom: "Custom"
        }
    }
}

struct GraphicControls: View {
    @Binding var choices: DrawingChoices
    let catalog: DrawingCatalog
    let format: GraphicFormat
    let size: CGSize?
    private var preset: Binding<SizePreset> {
        Binding {
            switch choices.size.axis {
            case .longest: SizePreset(rawValue: choices.size.pixels) ?? .custom
            case .natural: .natural
            default: .custom
            }
        } set: { value in
            switch value {
            case .natural: choices.size.axis = .natural
            case .custom: choices.size.axis = .width
            default: choices.size.axis = .longest; choices.size.pixels = value.rawValue
            }
        }
    }

    var body: some View {
        Divider()
        Form {
            DrawingSelector(choices: $choices, catalog: catalog, pathsOnly: format.vector)
            HStack {
                Picker("Size", selection: preset) {
                    ForEach(SizePreset.allCases) { item in Text(item.label).tag(item) }
                }
                if let size {
                    let suffix = format == .pdf ? "pt" : "px"
                    Text("\(Int(size.width)) × \(Int(size.height)) \(suffix)").monospacedDigit()
                        .foregroundStyle(.secondary).fixedSize()
                }
            }
            if preset.wrappedValue == .custom {
                HStack {
                    Picker("Constrain", selection: $choices.size.axis) {
                        Text("Width").tag(ArtworkSize.Axis.width)
                        Text("Height").tag(ArtworkSize.Axis.height)
                    }.pickerStyle(.segmented)
                    TextField("Dimension", value: $choices.size.pixels, format: .number.grouping(.never))
                        .labelsHidden().frame(width: 90).multilineTextAlignment(.trailing)
                    Text(format == .pdf ? "pt" : "px").foregroundStyle(.secondary)
                }
            }
            if format == .jpg {
                HStack {
                    Slider(value: $choices.size.quality, in: 0.1...1, step: 0.05) { Text("Quality") }
                    Text(choices.size.quality, format: .percent.precision(.fractionLength(0)))
                        .monospacedDigit().frame(width: 49, alignment: .trailing)
                }
            } else if choices.supportsAlpha {
                Toggle("Transparent background", isOn: $choices.size.transparent)
            }
            if format.vector {
                Picker("Pictures", selection: $choices.embed) {
                    Text("Embed in drawing").tag(true)
                    Text("Separate files in a ZIP").tag(false)
                }
            }
        }
    }
}
