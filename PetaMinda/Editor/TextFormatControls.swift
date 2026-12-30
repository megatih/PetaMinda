import MindaCore
import SwiftUI

struct TextFormatControls: View {
    let editor: EditorSession
    let idea: Idea
    private var alignment: Binding<String> {
        Binding(
            get: {
                let current = idea.style.alignment
                if idea.kind == .branch {
                    switch current {
                    case "start", "alignLabelStart": return "start"
                    case "end", "alignLabelEnd": return "end"
                    case "labelSpaced", "fit": return "fit"
                    default: return "center"
                    }
                }
                return ["left", "right"].contains(current) ? current : "center"
            },
            set: { value in
                editor.editSelection("Align Text") { item in
                    item.style.alignment = value
                }
            })
    }
    private var casing: Binding<String> {
        Binding(
            get: {
                let value = idea.style.variant
                return ["upper_case", "lower_case"].contains(value) ? value : "normal"
            },
            set: { value in
                editor.editSelection("Change Case") {
                    $0.style.variant = value
                    $0.attributes["caseOverride"] = value == "normal" ? nil : "true"
                }
            })
    }
    var body: some View {
        Section {
            DisclosureGroup("Label Options") {
                Picker("Alignment", selection: alignment) {
                    if idea.kind == .branch {
                        Text("Near Parent").tag("start")
                        Text("Center").tag("center")
                        Text("Near Tip").tag("end")
                        Text("Spread").tag("fit")
                    } else {
                        Text("Left").tag("left")
                        Text("Center").tag("center")
                        Text("Right").tag("right")
                    }
                }
                Picker("Case", selection: casing) {
                    Text("As Typed").tag("normal")
                    Text("Uppercase").tag("upper_case")
                    Text("Lowercase").tag("lower_case")
                }
                if idea.kind == .branch {
                    let automatic = editor.displayFile.map.theme.rules?.graphics?.numbering ?? false
                    Toggle(
                        "Show Number",
                        isOn: Binding(
                            get: { idea.attributes["displayOrder"].flatMap(Bool.init) ?? automatic },
                            set: { value in
                                editor.editSelection("Show Number") {
                                    $0.attributes["displayOrder"] = String(value)
                                }
                            }))
                } else {
                    MeasureEntry(name: "Padding", value: idea.style.spacing, range: 0...256) { v in
                        editor.editSelection("Text Padding") { $0.style.spacing = v }
                    }
                }
            }
        }
    }
}
