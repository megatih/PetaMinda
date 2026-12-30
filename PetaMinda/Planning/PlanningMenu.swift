import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

struct PlanningMenu: View {
    let editor: EditorSession
    @Bindable var pane: SchedulePane
    var body: some View {
        Group {
            Button("Task Details…", systemImage: "checklist") {
                activate(); editor.openTask()
            }.disabled(!editor.ready)
            Menu("Add", systemImage: "plus") { NewTaskActions(editor: editor, pane: pane) }
            if editor.hasTaskSelection {
                Menu("Completion", systemImage: "circle.dashed") {
                    ForEach([0, 10, 25, 50, 75, 90, 100], id: \.self) { n in
                        Button("\(n)%") {
                            activate(); editor.progressTasks(Double(n))
                        }
                    }
                    Button("Advance by 10%") {
                        activate(); editor.updateTasks("Advance Completion") { $0.advanceProgress() }
                    }
                }
                Menu("Status") {
                    ForEach(TaskStatus.allCases, id: \.self) { status in
                        Button(status.name) {
                            activate(); editor.updateTasks("Set Status") { $0.setStatus(status) }
                        }
                    }
                }
                Menu("Convert to") {
                    ForEach(PlanKind.allCases, id: \.self) { kind in
                        Button(kind.name, systemImage: kind.symbol) {
                            activate(); editor.convertTasks(to: kind)
                        }
                    }
                }
                Button("Remove Schedule", systemImage: "calendar.badge.minus") {
                    activate(); editor.unplan()
                }
            }
            Divider()
            PlanLinkMenu(editor: editor, pane: pane)
            Toggle(
                "Automatic Scheduling",
                isOn: Binding(
                    get: { editor.displayFile.map.scheduleOptions.automatic },
                    set: { _ in
                        activate(); editor.toggleAutomatic()
                    }))
            Toggle(
                "Show Connections",
                isOn: Binding(
                    get: { editor.displayFile.map.scheduleOptions.connections },
                    set: { value in
                        activate(); editor.changeScheduleOptions("Show Connections") { $0.connections = value }
                    }))
            Toggle(
                "Show Hints",
                isOn: Binding(
                    get: { editor.displayFile.map.scheduleOptions.hints },
                    set: { value in
                        activate(); editor.changeScheduleOptions("Show Hints") { $0.hints = value }
                    }))
            Button("Timeline Settings…", systemImage: "calendar.badge.clock") {
                activate(); editor.planSettings = true
            }
            Picker("Snap While Dragging", selection: $pane.snap) {
                Text("Automatic").tag(0)
                Text("Second").tag(1)
                Text("Minute").tag(60)
                Text("15 Minutes").tag(900)
                Text("Hour").tag(3600)
                Text("Day").tag(ScheduleTime.day)
            }.pickerStyle(.menu)
            Divider()
            if pane.mode == .gantt {
                Toggle("Show Gantt Chart", isOn: $pane.showChart)
                Menu("Table Columns") {
                    ForEach(PlanColumn.allCases.filter { $0 != .title }) { column in
                        Toggle(
                            column.name,
                            isOn: Binding(
                                get: { pane.columns.contains(column) },
                                set: { flag in
                                    if flag { pane.columns.insert(column) } else { pane.columns.remove(column) }
                                }))
                    }
                }
            }
            Button("Show Mind Map Beside", systemImage: "rectangle.split.2x1") {
                activate()
                if editor.spaces.second != nil { editor.endSplit(keep: pane.workspace) }
                editor.splitWorkspace(.beside, with: .map)
            }
            Button("Center Selection", systemImage: "viewfinder") {
                activate()
                if let id = editor.primary { pane.reveal(id) }
            }.disabled(!editor.hasSelection)
            Button("Expand All") {
                activate(); editor.foldAll(to: nil)
            }
            Menu("Export", systemImage: "square.and.arrow.up") { PlanExportMenu(editor: editor) }
        }.disabled(editor.draft != nil)
    }
    private func activate() { editor.activate(pane.workspace) }
}

struct NewTaskActions: View {
    let editor: EditorSession
    let pane: SchedulePane
    var body: some View {
        ForEach(PlanKind.allCases, id: \.self) { kind in
            Button("Add " + kind.name + "…", systemImage: kind.symbol) {
                editor.activate(pane.workspace)
                editor.newPlan(kind)
            }
        }
        Button("Add Subtask…", systemImage: "arrow.turn.down.right") {
            editor.activate(pane.workspace)
            editor.newPlan(.task, under: editor.primary)
        }.disabled(!editor.canStructure)
    }
}

struct PlanLinkMenu: View {
    let editor: EditorSession
    let pane: SchedulePane
    var body: some View {
        if editor.canLinkTasks {
            Menu("Link Selected Tasks") {
                ForEach(DependencyKind.allCases, id: \.self) { kind in
                    Button(kind.name) {
                        editor.activate(pane.workspace); editor.addPredecessor(kind)
                    }
                }
            }
            if let from = editor.selection.first, let to = editor.primary,
                editor.current?.task?.predecessors.contains(where: { $0.source == from }) == true
            {
                Button("Remove Dependency") {
                    editor.activate(pane.workspace)
                    editor.edit("Remove Dependency") { try $0.map.removeDependency(from: from, to: to) }
                }
            }
        }
        if pane.linking != nil {
            Button("Stop Connecting", systemImage: "xmark") { pane.cancelLink() }
        } else {
            Button("Add Dependency", systemImage: "arrow.right.to.line") { start(.dependency) }
            if pane.mode == .time {
                Button("Draw Relationship", systemImage: "point.3.connected.trianglepath.dotted") {
                    start(.relationship)
                }
            }
        }
    }
    private func start(_ link: PlanConnection) {
        editor.activate(pane.workspace)
        pane.linking = link
        pane.from = editor.primary.flatMap { pane.scene?.layout.bars[$0] == nil ? nil : $0 }
        editor.focusActive()
    }
}

struct PlanExportMenu: View {
    let editor: EditorSession
    var body: some View {
        ForEach(PlanOutput.allCases) { output in item(output, selected: false) }
        Menu("Selection Only") {
            ForEach(PlanOutput.allCases) { output in item(output, selected: true) }
        }.disabled(!editor.hasSelection)
    }
    private func item(_ output: PlanOutput, selected: Bool) -> some View {
        Button(output.title + "…") { Task { await editor.exportPlanning(output, selectionOnly: selected) } }
    }
}
