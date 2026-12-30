import MindaCore
import SwiftUI

struct SpatialInspector: View {
    let editor: EditorSession
    let idea: Idea
    private var pose: SpatialIdea { idea.spatial }
    private var pane: SpatialPane { editor.space }
    var body: some View {
        Section("3D Placement") {
            HStack {
                if let model = pose.object {
                    ObjectPicture(model: model).frame(width: 46, height: 46)
                }
                Button(pose.object.map { $0.title + "…" } ?? "Choose 3D Object…") { pane.library = true }
                if pose.object != nil {
                    Spacer()
                    Button("Remove Object", systemImage: "minus.circle") { editor.chooseObject(nil) }
                        .buttonStyle(.borderless).labelStyle(.iconOnly).help("Remove object")
                }
            }
            if pose.object != nil {
                MeasureEntry(name: "Size (%)", value: CGFloat(pose.scale) * 100, range: 10...1000) { n in
                    editor.adjustPose("Scale Object") { $0.scale = Float(n / 100) }
                }
                MeasureEntry(name: "Rotation (°)", value: CGFloat(pose.yaw), range: -360...360) { n in
                    editor.adjustPose("Rotate Object") { $0.yaw = Float(n) }
                }
            }
            MeasureEntry(name: "Right", value: CGFloat(pose.offset.x)) { n in
                editor.adjustPose("Horizontal Position") { $0.offset.x = Float(n) }
            }
            MeasureEntry(name: "Height", value: CGFloat(pose.offset.y)) { n in
                editor.adjustPose("Height") { $0.offset.y = Float(n) }
            }
            MeasureEntry(name: "Depth", value: CGFloat(pose.offset.z)) { n in
                editor.adjustPose("Depth") { $0.offset.z = Float(n) }
            }
            Button("Reset Position") { editor.adjustPose("Reset Position") { $0.offset = .zero } }
            Text("Drag an idea to move it. Shift-drag to change height.").font(.caption).foregroundStyle(
                .secondary)
        }
        Section("Camera") {
            Picker(
                "Sky",
                selection: Binding(
                    get: { editor.displayFile.map.space.sky },
                    set: { v in
                        editor.spaceOptions("Change Sky") { $0.sky = v }
                    })
            ) {
                ForEach(SkyTheme.allCases, id: \.self) { sky in Text(sky.rawValue.capitalized).tag(sky) }
            }
            MeasureEntry(name: "Orbit (°)", value: CGFloat(pane.orbit.yaw), range: -180...180) { n in
                pane.turn(Float(n) - pane.orbit.yaw, 0)
            }.accessibilityIdentifier("space-orbit")
            MeasureEntry(name: "Elevation (°)", value: CGFloat(pane.orbit.elevation), range: -88...88) { n in
                pane.turn(0, Float(n) - pane.orbit.elevation)
            }
            Toggle(
                "Lock zoom",
                isOn: Binding(
                    get: { pane.locked },
                    set: { value in
                        editor.spaceOptions("Lock Zoom") { $0.zoomLocked = value }
                    }))
            Button("Save Current Viewpoint") { editor.saveOrbit() }
            Button("Return to Saved Viewpoint") { pane.restore() }.disabled(
                editor.displayFile.map.space.saved == nil)
        }
    }
}
