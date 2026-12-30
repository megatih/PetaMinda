import AppKit
import MindaCore
import SwiftUI

struct FamilyChoice: View {
    let name: String
    @Binding var family: String
    private static let families = NSFontManager.shared.availableFontFamilies
        .filter { !$0.hasPrefix(".") }.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    var body: some View {
        Picker(name, selection: $family) {
            Text("System").tag("")
            if !family.isEmpty && !Self.families.contains(family) {
                Text("\(family) (substitution)").tag(family)
            }
            Divider()
            ForEach(Self.families, id: \.self) { face in Text(face).tag(face) }
        }.lineLimit(1)
    }
}

struct TypeControls: View {
    @Binding var type: DesignType
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            FamilyChoice(name: "Title and headings", family: $type.heading)
            FamilyChoice(name: "Body", family: $type.body)
            HStack {
                size("Title", value: $type.titleSize, strong: $type.strongTitle)
                size("Heading", value: $type.headingSize, strong: $type.strongHeading)
                size("Body", value: $type.bodySize, strong: $type.strongBody)
            }
            Toggle("Italic title and headings", isOn: $type.italicHeading)
        }
    }
    private func size(_ label: String, value: Binding<CGFloat>, strong: Binding<Bool>) -> some View {
        VStack(alignment: .leading) {
            Text(label).foregroundStyle(.secondary)
            HStack {
                MeasureEntry(name: label + " size", value: value.wrappedValue, range: 6...240) {
                    value.wrappedValue = $0
                }
                .frame(width: 46)
                Stepper(label + " size", value: value, in: 6...240).labelsHidden()
                Toggle(label + " bold", systemImage: "bold", isOn: strong)
                    .labelStyle(.iconOnly).toggleStyle(.button).help(label + " bold")
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ColorControls: View {
    @Binding var colors: DesignColors
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                ColorPicker("Paper", selection: $colors.paper.swatch, supportsOpacity: false)
                ColorPicker("Center", selection: $colors.central.swatch, supportsOpacity: false)
                ColorPicker("Text", selection: $colors.text.swatch, supportsOpacity: false)
            }.fixedSize()
            Toggle("Match text to branch colors where legible", isOn: $colors.matchText)
            Text("Branches").font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 41), spacing: 6)], alignment: .leading, spacing: 7) {
                ForEach(colors.branches.indices, id: \.self) { index in
                    let value = Binding(
                        get: { colors.branches.indices.contains(index) ? colors.branches[index] : "#000000" },
                        set: { if colors.branches.indices.contains(index) { colors.branches[index] = $0 } })
                    ColorPicker("Branch color \(index+1)", selection: value.swatch, supportsOpacity: false)
                        .labelsHidden().help("Branch \(index+1)")
                }
            }
            HStack {
                Button("Remove Last Color", systemImage: "minus") { colors.branches.removeLast() }
                    .disabled(colors.branches.count <= 1).help("Remove last color")
                Button("Add Color", systemImage: "plus") {
                    colors.branches.append(colors.branches.first ?? "#115D63")
                }
                .disabled(colors.branches.count >= 128).help("Add color")
            }.labelStyle(.iconOnly)
            Text("Text uses black or white when the chosen color has too little contrast on a solid background.")
                .foregroundStyle(.secondary).font(.callout).fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct LayoutControls: View {
    @Binding var value: DesignLayout
    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Slider(value: $value.spacing, in: 0.5...4, step: 0.05) { Text("Spacing") }
                Text(Double(value.spacing).formatted(.percent.precision(.fractionLength(0))))
                    .monospacedDigit().frame(width: 48, alignment: .trailing)
            }
            Toggle("Compact branches", isOn: $value.compact)
            Toggle("Balance left and right", isOn: $value.balanced)
            Toggle("Center child lists", isOn: $value.centered)
            Text("These settings apply when arranging the map. Pinned ideas stay in place.")
                .foregroundStyle(.secondary).font(.callout).fixedSize(horizontal: false, vertical: true)
        }
    }
}
