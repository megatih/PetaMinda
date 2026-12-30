import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

struct DesignRow: View {
    let item: DesignItem
    let favorite: Bool
    let initial: Bool
    var body: some View {
        HStack(spacing: 8) {
            sample.frame(width: 62, height: 35)
                .background(Color(cgColor: .mapColor(item.design.colors.paper)))
                .clipShape(.rect(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.quaternary))
                .accessibilityHidden(true)
            Text(item.name).font(.body.weight(.medium)).lineLimit(2)
            Spacer(minLength: 0)
            if initial { Image(systemName: "house.fill").font(.caption).accessibilityLabel("Default theme") }
            if favorite { Image(systemName: "star.fill").font(.caption).accessibilityLabel("Favorite") }
        }.padding(.vertical, 3).contentShape(.rect)
    }
    @ViewBuilder private var sample: some View {
        switch item.part {
        case .type:
            let type = item.design.type
            let font = type.heading.isEmpty ? Font.system(size: 20) : Font.custom(type.heading, size: 20)
            Text("Aa").font(font).bold(type.strongHeading).italic(type.italicHeading)
                .foregroundStyle(Color(cgColor: .mapColor(item.design.colors.text)))
        case .graphics:
            let graphic = item.design.graphics
            Canvas { context, size in
                let ink = GraphicsContext.Shading.color(Color(cgColor: .mapColor("#245870")))
                let source = CGPoint(x: 8, y: size.height - 8)
                let end = CGPoint(x: size.width - 8, y: 8)
                let anchors = BranchLayout.anchors(from: source, to: end, primary: true, profile: graphic.organic)
                let curve = Curve(points: anchors, smooth: graphic.organic != 4)
                let points = curve.outline(
                    start: min(14, max(2, (graphic.widths.first ?? 8) * 0.52)),
                    end: min(6, max(1, (graphic.widths.last ?? 3) * 0.45)))
                var path = Path()
                path.addLines(points)
                path.closeSubpath()
                context.fill(path, with: ink)
            }
        case .layout:
            let layout = item.design.layout
            Canvas { context, size in
                let ink = GraphicsContext.Shading.color(Color(cgColor: .mapColor("#245870")))
                let step: CGFloat = layout.compact ? 6 : 10
                let x: CGFloat = layout.balanced ? 26 : 10
                let y: CGFloat = layout.centered ? 17 : 7
                for index in 0..<3 {
                    let side: CGFloat = index == 1 && layout.balanced ? -1 : 1
                    let target = CGPoint(
                        x: x + side * (14 + min(layout.spacing, 2.8) * 5), y: 17 + CGFloat(index - 1) * step)
                    var line = Path()
                    line.move(to: CGPoint(x: x, y: y))
                    line.addLine(to: target)
                    context.stroke(line, with: ink, lineWidth: 1.5)
                    context.fill(
                        Path(ellipseIn: CGRect(x: target.x - 2.5, y: target.y - 2.5, width: 5, height: 5)),
                        with: ink)
                }
                context.fill(Path(ellipseIn: CGRect(x: x - 4, y: y - 4, width: 8, height: 8)), with: ink)
            }
        case .colors, nil:
            HStack(spacing: 2) {
                ForEach(Array(item.design.colors.branches.prefix(6).enumerated()), id: \.offset) { _, code in
                    Capsule().fill(Color(cgColor: .mapColor(code)))
                }
            }.padding(6)
        }
    }
}

struct DesignSave: Identifiable {
    let id = UUID()
    let part: DesignPart?
    let draft: MapDesign
    let replaces: DesignItem?
}

struct SaveDesignSheet: View {
    let store: DesignStore
    let request: DesignSave
    let saved: (String) -> Void
    @State private var name = ""
    @State private var issue: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(request.replaces == nil ? "Save \(request.part?.rawValue ?? "Theme")" : "Replace Saved Design")
                .font(.title3.bold())
            TextField("Name", text: $name).textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("theme-name")
            if let prior = request.replaces {
                Text(
                    "Replace “\(prior.name)” in your library? Maps that already use it keep their current appearance."
                )
                .fixedSize(horizontal: false, vertical: true)
            }
            if let issue { Text(issue).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(request.replaces == nil ? "Save" : "Replace") {
                    do {
                        let id = try store.save(
                            request.draft, part: request.part, name: name, replacing: request.replaces?.id)
                        saved(id)
                        dismiss()
                    } catch { issue = error.localizedDescription }
                }.keyboardShortcut(.defaultAction).disabled(
                    name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }.frame(width: 340).padding(20)
            .onAppear { name = request.replaces?.name ?? "" }
    }
}
