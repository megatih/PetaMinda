import AppKit
import MindaCore
import MindaFiles
import SwiftUI

struct OfficeControls: View {
    let format: OfficeFormat
    @Binding var options: OfficeOptions
    let decks: [SlideDeck]
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()
            switch format {
            case .docx, .odt, .doc: document
            case .xlsx, .xls, .ods: sheet
            case .pptx, .ppt, .odp: slides
            }
            if format != .doc && (!format.presentation || options.deck == nil) {
                HStack(spacing: 16) {
                    ExportTypeface(label: "Headings", family: $options.headingFont)
                    ExportTypeface(label: "Text", family: $options.bodyFont)
                }.controlSize(.small)
            }
        }
    }
    private var document: some View {
        Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 9) {
            GridRow {
                Toggle("Include notes", isOn: $options.includeNotes).frame(
                    maxWidth: .infinity, alignment: .leading)
                Toggle("Floating ideas", isOn: $options.floating).frame(maxWidth: .infinity, alignment: .leading)
            }
            GridRow {
                Toggle("Number headings", isOn: $options.numbered)
                Toggle("Indent subheadings", isOn: $options.indented)
            }
            if format != .doc {
                GridRow {
                    Toggle("Contents", isOn: $options.contents)
                    Toggle("Page numbers", isOn: $options.pageNumbers)
                }
                GridRow {
                    Toggle("Map overview", isOn: $options.overview)
                    Toggle("Central image", isOn: $options.center)
                }
                GridRow {
                    Toggle("Branch pictures", isOn: $options.pictures)
                }
            }
        }.toggleStyle(.checkbox)
    }

    private var sheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Rows", selection: $options.nested) {
                Text("Nested groups").tag(true)
                Text("Flat table").tag(false)
            }.pickerStyle(.segmented)
            Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 9) {
                GridRow {
                    Toggle("Include notes", isOn: $options.includeNotes).frame(
                        maxWidth: .infinity, alignment: .leading)
                    Toggle("Floating ideas", isOn: $options.floating).frame(
                        maxWidth: .infinity, alignment: .leading)
                }
                GridRow {
                    Toggle("Project details", isOn: $options.project)
                    Toggle("Resource costs and total", isOn: $options.finance)
                }
                GridRow {
                    Toggle("Separate branches", isOn: $options.spaced)
                }
            }
        }
    }

    private var slides: some View {
        VStack(alignment: .leading, spacing: 9) {
            Picker("Slides", selection: $options.deck) {
                Text("Editable points from the map").tag(UUID?.none)
                ForEach(decks.filter { !$0.slides.isEmpty }) { deck in
                    Text(deck.name).tag(Optional(deck.id))
                }
            }
            if options.deck == nil {
                Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 9) {
                    GridRow {
                        Toggle("Title slide", isOn: $options.cover).frame(maxWidth: .infinity, alignment: .leading)
                        Toggle("Map overview", isOn: $options.overview).frame(
                            maxWidth: .infinity, alignment: .leading
                        ).disabled(!options.cover)
                    }
                    GridRow {
                        Toggle("Branch pictures", isOn: $options.pictures)
                        Toggle("Closing question", isOn: $options.questions)
                    }
                    GridRow {
                        Toggle("Floating ideas", isOn: $options.floating)
                        Toggle("Central image", isOn: $options.center).disabled(!options.cover)
                    }
                }
            }
            Toggle("Speaker notes", isOn: $options.includeNotes)
            HStack(spacing: 16) {
                if options.deck == nil {
                    Picker("Theme", selection: $options.theme) {
                        ForEach(OfficeTheme.allCases, id: \.self) { theme in
                            Text(theme.rawValue.capitalized).tag(theme)
                        }
                    }
                }
                OfficeTransitionPicker(transition: $options.transition)
            }
        }
    }
}

struct OfficeTransitionPicker: View {
    @Binding var transition: OfficeTransition
    var body: some View {
        Picker("Transition", selection: $transition) {
            ForEach(OfficeTransition.allCases, id: \.self) { effect in
                Text(effect.rawValue.capitalized).tag(effect)
            }
        }
    }
}

struct ExportTypeface: View {
    let label: String
    @Binding var family: String
    private static let families = NSFontManager.shared.availableFontFamilies.filter { !$0.hasPrefix(".") }.sorted()
    var body: some View {
        Picker(label, selection: $family) {
            if !Self.families.contains(family) { Text(family).tag(family) }
            ForEach(Self.families, id: \.self) { name in Text(name).tag(name) }
        }
    }
}
