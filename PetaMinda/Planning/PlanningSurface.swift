import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

struct PlanningSurface: View {
    let editor: EditorSession
    @Bindable var pane: SchedulePane
    var body: some View {
        VStack(spacing: 0) {
            bar
            Divider()
            ScheduleBridge(editor: editor, pane: pane)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay {
                    if let error = pane.error {
                        ContentUnavailableView(
                            "Can’t Show Timeline", systemImage: "calendar.badge.exclamationmark",
                            description: Text(error))
                    } else if pane.mode == .time && pane.scene?.layout.lanes.isEmpty == true {
                        empty
                    } else if pane.mode == .gantt && pane.scene?.layout.rows.isEmpty == true {
                        Text("No visible project tasks").foregroundStyle(.secondary)
                    }
                }
            Divider()
            footer
        }
        .frame(minWidth: 236, maxWidth: .infinity, minHeight: 135, maxHeight: .infinity)
        .clipped()
    }

    private var bar: some View {
        HStack(spacing: 12) {
            if pane.linking != nil {
                Button("Cancel", systemImage: "xmark.circle") { pane.cancelLink() }
                Text(pane.from == nil ? "Choose the first task" : "Choose the next task").lineLimit(1)
                Spacer(minLength: 0)
            } else {
                Menu("Add", systemImage: "plus") { NewTaskActions(editor: editor, pane: pane) }
                    .fixedSize().accessibilityIdentifier("plan-add-" + pane.workspace.rawValue)
                Button("Task Details", systemImage: "checklist") {
                    activate()
                    editor.openTask()
                }.labelStyle(.iconOnly).help("Edit the selected task (Control-Command-T)")
                    .disabled(!editor.ready).accessibilityIdentifier("plan-details-" + pane.workspace.rawValue)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) {
                        link
                        if pane.mode == .gantt {
                            Toggle("Chart", systemImage: "chart.bar.xaxis", isOn: $pane.showChart)
                                .toggleStyle(.button).help("Show or hide the Gantt chart")
                            Divider().frame(height: 16)
                            Toggle(
                                "Auto Schedule",
                                isOn: Binding(
                                    get: { editor.displayFile.map.scheduleOptions.automatic },
                                    set: { _ in
                                        activate(); editor.toggleAutomatic()
                                    })
                            )
                            .toggleStyle(.checkbox)
                            .help("Move successors forward to honor dependencies")
                        }
                    }.fixedSize()
                    link
                    Color.clear.frame(width: 1, height: 1)
                }
                Spacer(minLength: 0)
                if let scene = pane.scene, !scene.layout.conflicts.isEmpty {
                    Button {
                        activate()
                        let conflicts = scene.layout.order.filter(scene.layout.conflicts.contains)
                        if let first = conflicts.first { editor.select(first, reveal: true) }
                    } label: {
                        Label("\(scene.layout.conflicts.count)", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                    }.help("Show a dependency conflict").accessibilityLabel(
                        "\(scene.layout.conflicts.count) dependency conflicts")
                }
                Menu("Export", systemImage: "square.and.arrow.up") { PlanExportMenu(editor: editor) }
                    .labelStyle(.iconOnly).fixedSize().help("Export a planning report, spreadsheet or image")
                Menu("Options", systemImage: "ellipsis.circle") { PlanningMenu(editor: editor, pane: pane) }
                    .labelStyle(.iconOnly).fixedSize().accessibilityIdentifier(
                        "plan-options-" + pane.workspace.rawValue)
            }
        }
        .controlSize(.small)
        .buttonStyle(.borderless).menuStyle(.borderlessButton)
        .padding(.horizontal, 11).frame(height: 35)
        .background(.bar).disabled(editor.draft != nil)
        .contentShape(Rectangle()).onTapGesture {
            activate(); editor.focusActive()
        }
    }
    private var link: some View {
        Menu("Connect", systemImage: "link") { PlanLinkMenu(editor: editor, pane: pane) }
            .fixedSize().help("Connect tasks")
    }

    private var footer: some View {
        HStack(spacing: 7) {
            if let scene = pane.scene {
                let description =
                    editor.primary.map { scene.description(of: $0) } ?? "\(scene.layout.order.count) scheduled"
                Text(description).lineLimit(1).truncationMode(.tail).foregroundStyle(.secondary).help(description)
                    .accessibilityIdentifier("plan-summary-" + pane.workspace.rawValue)
            }
            Spacer(minLength: 0)
            if pane.mode == .time || pane.showChart {
                Button("Zoom Out", systemImage: "minus.magnifyingglass") {
                    activate(); pane.zoom(0.8)
                }
                .disabled(pane.scale <= 1).labelStyle(.iconOnly)
                Button(Double(pane.scale).formatted(.percent.precision(.fractionLength(0)))) {
                    activate(); pane.fit()
                }.monospacedDigit().help("Fit the date range to this pane").accessibilityLabel("Fit Date Range")
                Button("Zoom In", systemImage: "plus.magnifyingglass") {
                    activate(); pane.zoom(1.25)
                }
                .disabled(pane.scale >= 256).labelStyle(.iconOnly)
            }
        }.font(.caption).controlSize(.small).buttonStyle(.borderless)
            .padding(.horizontal, 12).frame(height: 27).background(.bar)
    }

    private var empty: some View {
        ViewThatFits(in: .vertical) {
            VStack(spacing: 12) {
                Image(systemName: "calendar.day.timeline.left").font(.system(size: 32)).foregroundStyle(.secondary)
                Text("Plan a timeline").font(.title2.weight(.semibold))
                if let idea = editor.current {
                    Text(idea.title).lineLimit(1).foregroundStyle(.secondary).frame(maxWidth: 310)
                }
                emptyButton
            }.padding(.top, ScheduleScene.headerHeight)
            emptyButton
        }
    }
    private var emptyButton: some View {
        Button(editor.ready ? "Schedule Selected Idea…" : "Add a Task…", systemImage: "calendar.badge.plus") {
            activate()
            if editor.ready { editor.openTask() } else { editor.newPlan(.task) }
        }.accessibilityIdentifier("empty-timeline-add")
    }
    private func activate() { editor.activate(pane.workspace) }
}

struct TaskInspector: View {
    let editor: EditorSession
    let idea: Idea
    var body: some View {
        Section("Planning") {
            if let task = idea.task, editor.selection.count == 1 {
                if task.kind != .lane {
                    LabeledContent(task.kind == .milestone ? "Date" : "Start", value: task.start.stamp)
                    if task.duration > 0 { LabeledContent("Finish", value: task.finish.stamp) }
                    LabeledContent("Status", value: task.status.name)
                    ProgressView(value: task.progress, total: 100) { Text(task.completion) }
                    if !task.assignee.isEmpty { LabeledContent("Assigned to", value: task.assignee) }
                } else {
                    Label("Swimlane", systemImage: PlanKind.lane.symbol)
                }
            }
            if editor.selection.count == 1 {
                Button(idea.task == nil ? "Schedule Idea…" : "Task Details…", systemImage: "checklist") {
                    editor.openTask()
                }
                .accessibilityIdentifier("inspector-plan")
            }
            if editor.canLinkTasks { Button("Add Dependency") { editor.addPredecessor() } }
            if editor.hasTaskSelection {
                Button("Mark Complete", systemImage: "checkmark.circle") { editor.progressTasks(100) }
                    .disabled(idea.task?.kind == .lane)
                Button("Remove Schedule", systemImage: "calendar.badge.minus") { editor.unplan() }
            }
        }
    }
}
