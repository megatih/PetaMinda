import MindaCore
import SwiftUI

struct GraphicsControls: View {
    @Binding var value: DesignGraphics

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Branches").font(.headline)
            Picker("Curve", selection: $value.organic) {
                Text("Gentle").tag(0)
                Text("Sweep").tag(1)
                Text("Organic").tag(2)
                Text("Tight").tag(3)
                Text("Angular").tag(4)
                Text("Rounded").tag(5)
                Text("Straight").tag(6)
            }
            widths
            Toggle("Show shadows", isOn: $value.shadows)
            Toggle("Show icons", isOn: $value.icons)
            Toggle("Number branches by sibling order", isOn: $value.numbering)
            Divider()
            boxes
            Divider()
            lines
        }
    }

    private var widths: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Line widths by level").foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 62))], alignment: .leading) {
                ForEach(value.widths.indices, id: \.self) { i in
                    HStack(spacing: 3) {
                        Text("\(i+1)").font(.caption).foregroundStyle(.secondary)
                        MeasureEntry(name: "Level \(i+1) width", value: value.widths[i], range: 0...1000) { new in
                            if value.widths.indices.contains(i) { value.widths[i] = new }
                        }.frame(width: 45)
                    }
                }
            }
            HStack {
                Button("Remove Level", systemImage: "minus") { value.widths.removeLast() }
                    .disabled(value.widths.count <= 1).help("Remove last level")
                Button("Add Level", systemImage: "plus") { value.widths.append(value.widths.last ?? 1) }
                    .disabled(value.widths.count >= 24).help("Add level")
            }.labelStyle(.iconOnly)
        }
    }

    @ViewBuilder private var boxes: some View {
        Text("Boxes and boundaries").font(.headline)
        Picker("Box", selection: $value.boxShape) {
            Text("Rectangle").tag("rectangle")
            Text("Ellipse").tag("boxEllipse")
            Text("Cloud").tag("boxCloud")
            Text("Wave").tag("boxWaveRectangle")
            Text("Callout").tag("boxCallout")
            Text("Brackets").tag("boxBracket")
        }
        Toggle("Rounded corners", isOn: $value.rounded)
        trim("Stroke", value: $value.outlineWidth, in: 0...100)
        Picker("Boundary", selection: $value.boundary) {
            ForEach(BoundaryShape.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
        }
        pattern("Border", style: $value.boundaryPattern)
        trim("Padding", value: $value.padding, in: 0...100)
        Slider(value: $value.opacity, in: 0...1) { Text("Fill opacity") }
    }

    @ViewBuilder private var lines: some View {
        Text("Relationships").font(.headline)
        Picker("Path", selection: $value.route) {
            ForEach(LinkRoute.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
        }
        pattern("Line", style: $value.pattern)
        HStack {
            marker("Start", style: $value.start)
            marker("End", style: $value.end)
        }
        trim("Stroke", value: $value.linkWidth, in: 0.1...100)
        trim("Arrow size", value: $value.markerSize, in: 1...240)
    }
    private func marker(_ name: String, style: Binding<LinkMarker>) -> some View {
        Picker(name, selection: style) {
            ForEach(LinkMarker.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
        }
    }
    private func pattern(_ name: String, style: Binding<LinePattern>) -> some View {
        Picker(name, selection: style) {
            ForEach(LinePattern.allCases, id: \.self) { option in
                Text(option == .dashDot ? "Dash and dot" : option.rawValue.capitalized).tag(option)
            }
        }
    }
    private func trim(_ name: String, value: Binding<CGFloat>, in range: ClosedRange<CGFloat>) -> some View {
        HStack {
            Text(name)
            Spacer()
            MeasureEntry(name: name, value: value.wrappedValue, range: range) { value.wrappedValue = $0 }.frame(
                width: 80)
            Stepper(name, value: value, in: range, step: 0.5).labelsHidden()
        }
    }
}
