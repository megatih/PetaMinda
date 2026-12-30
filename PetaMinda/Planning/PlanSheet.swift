import MindaCore
import SwiftUI

struct PlanSheet: View {
    let editor: EditorSession
    @Bindable var form: PlanDraft
    @FocusState private var naming: Bool
    @State private var tab = 0
    @State private var duration = ""
    @State private var editingLength = false
    @State private var proposedResource = ""
    @State private var proposedCost = ""
    @State private var showingPicker = false

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 12) {
                HStack {
                    Label(
                        form.creating ? "New " + form.task.kind.name : "Task Details",
                        systemImage: form.task.kind.symbol
                    )
                    .font(.title2.weight(.semibold))
                    Spacer()
                    Picker("Type", selection: Binding(get: { form.task.kind }, set: { form.convert($0) })) {
                        ForEach(PlanKind.allCases, id: \.self) { kind in Text(kind.name).tag(kind) }
                    }.labelsHidden().fixedSize()
                }
                TextField("Name", text: $form.title, prompt: Text("Name this " + form.task.kind.name.lowercased()))
                    .textFieldStyle(.roundedBorder).font(.body).focused($naming)
                    .accessibilityIdentifier("plan-title")
                Picker("Task details", selection: $tab) {
                    Text("Schedule").tag(0)
                    Text("Details").tag(1)
                    if form.task.kind != .lane { Text("Dependencies").tag(2) }
                }.pickerStyle(.segmented).labelsHidden()
            }.padding(.horizontal, 20).padding(.top, 18)
            Form {
                switch tab {
                case 0: schedule
                case 1: details
                default: dependencies
                }
            }
            .formStyle(.grouped).scrollContentBackground(.hidden)
            .environment(\.timeZone, .gmt).environment(\.calendar, ScheduleTime.calendar)
            .onChange(of: form.task.kind) { _, kind in if kind == .lane { tab = 0 } }
            .onChange(of: form.task.duration, initial: true) { _, value in
                duration = ScheduleTime.durationText(value); editingLength = false
            }
            if let issue = form.issue {
                Label(issue, systemImage: "exclamationmark.triangle").foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.bottom, 10)
                    .accessibilityIdentifier("plan-issue")
            }
            Divider()
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { editor.plan = nil }.keyboardShortcut(.cancelAction)
                Button(form.creating ? "Add" : "Save", action: save).keyboardShortcut(.defaultAction)
                    .disabled(form.creating && form.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("save-plan")
            }.padding(16)
        }
        .frame(width: 536, height: 566)
        .onAppear { naming = form.creating }
        .onDisappear { editor.focusActive() }
        .interactiveDismissDisabled()
    }

    @ViewBuilder private var schedule: some View {
        if form.task.kind == .lane {
            Section {
                Text(
                    "A swimlane groups the scheduled ideas below it. The earliest start and latest finish set its span."
                )
                .foregroundStyle(.secondary)
            }
        } else {
            Section {
                DatePicker(
                    form.task.kind == .milestone ? "Date" : "Start",
                    selection: Binding(
                        get: { form.task.start.date }, set: { form.moveStart(to: ScheduleTime(date: $0)) }),
                    in: ScheduleTime.supportedDates, displayedComponents: [.date, .hourAndMinute])
                if form.task.kind == .task {
                    DatePicker(
                        "Finish",
                        selection: Binding(
                            get: { form.task.finish.date }, set: { form.task.finish = ScheduleTime(date: $0) }),
                        in: ScheduleTime.supportedDates, displayedComponents: [.date, .hourAndMinute])
                    TextField(
                        "Duration",
                        text: Binding(
                            get: { duration },
                            set: {
                                duration = $0; editingLength = true
                            })
                    )
                    .monospacedDigit().onSubmit { applyDuration() }.help(PlanColumn.duration.hint)
                    .accessibilityIdentifier("plan-duration")
                }
            } footer: {
                Text("Moving the start preserves the duration. A day is 24 hours in the local project clock.")
                    .font(.caption)
            }
            Section {
                HStack {
                    Slider(
                        value: Binding(get: { form.task.progress }, set: { form.task.setProgress($0) }),
                        in: 0...100, step: 1
                    ) { Text("Completion") }
                    Text(form.task.completion).monospacedDigit().frame(width: 56, alignment: .trailing)
                }
                Picker("Status", selection: Binding(get: { form.task.status }, set: { form.task.setStatus($0) })) {
                    ForEach(TaskStatus.allCases, id: \.self) { status in Text(status.name).tag(status) }
                }
                Stepper(value: $form.task.priority, in: 0...10) {
                    LabeledContent("Priority", value: String(form.task.priority))
                }
            }
        }
        Section {
            LabeledContent("Include in") {
                HStack(spacing: 18) {
                    if form.task.kind != .lane {
                        Toggle("Time Map", isOn: $form.task.inTimeMap)
                            .accessibilityIdentifier("time-membership")
                            .accessibilityLabel("Include in Time Map")
                            .help("Hide this event in Time Map without removing its dates or dependencies")
                    }
                    Toggle("Project Management", isOn: $form.task.managed)
                        .accessibilityIdentifier("project-membership")
                        .accessibilityLabel("Include in Project Management")
                }
                .toggleStyle(.checkbox)
            }
        }
    }

    @ViewBuilder private var details: some View {
        Section {
            TextField("Assigned to", text: $form.task.assignee).accessibilityIdentifier("plan-assignee")
            TextField("Description", text: $form.task.summary, axis: .vertical).lineLimit(1...5)
            TextField("Notes", text: $form.task.notes, axis: .vertical).lineLimit(2...8)
        }
        Section("Resources") {
            ForEach(form.task.resources.indices, id: \.self) { i in
                HStack {
                    TextField("Resource", text: resourceBinding(i, \.name))
                    TextField("Cost", text: resourceBinding(i, \.cost)).frame(maxWidth: 148)
                    Button("Remove Resource", systemImage: "minus.circle") {
                        form.task.resources.remove(at: i)
                    }.labelStyle(.iconOnly).buttonStyle(.borderless)
                }
            }
            HStack {
                TextField("New resource", text: $proposedResource)
                TextField("Cost", text: $proposedCost).frame(maxWidth: 148)
                Button("Add Resource", systemImage: "plus.circle", action: addResource)
                    .disabled(proposedResource.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .labelStyle(.iconOnly).buttonStyle(.borderless)
            }
        }
    }

    private func resourceBinding(_ i: Int, _ key: WritableKeyPath<ProjectResource, String>) -> Binding<String> {
        Binding(
            get: { form.task.resources.indices.contains(i) ? form.task.resources[i][keyPath: key] : "" },
            set: { if form.task.resources.indices.contains(i) { form.task.resources[i][keyPath: key] = $0 } })
    }

    @ViewBuilder private var dependencies: some View {
        Section {
            ForEach(form.task.predecessors, id: \.source) { value in
                DependencyRow(form: form, link: value)
            }
            Button("Add Predecessor…", systemImage: "plus") { showingPicker = true }
                .popover(isPresented: $showingPicker) { PredecessorPicker(form: form) }
        } header: {
            Text("Predecessors")
        } footer: {
            Text("Use a negative lag to overlap tasks. Automatic scheduling moves successors forward when needed.")
        }
    }

    private func applyDuration() {
        if editingLength && form.task.kind == .task {
            form.resize(duration)
            if form.issue == nil {
                editingLength = false; duration = ScheduleTime.durationText(form.task.duration)
            }
        }
    }
    private func addResource() {
        let name = proposedResource.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        form.task.resources.append(ProjectResource(name, cost: proposedCost))
        proposedResource = ""
        proposedCost = ""
    }
    private func save() {
        applyDuration()
        guard !editingLength || form.task.kind != .task else { return }
        if !proposedCost.isEmpty && proposedResource.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            form.issue = "Name the resource before entering its cost."
            tab = 1
            return
        }
        addResource()
        editor.savePlan(form)
    }
}

private struct DependencyRow: View {
    @Bindable var form: PlanDraft
    let link: TaskDependency
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(form.prepared.map.idea(link.source)?.title ?? "Predecessor").fontWeight(.medium).lineLimit(2)
                Spacer()
                Button("Remove Predecessor", systemImage: "minus.circle") {
                    form.task.predecessors.removeAll { $0.source == link.source }
                }.labelStyle(.iconOnly).buttonStyle(.borderless)
            }
            HStack {
                Picker("Type", selection: binding(\.kind)) {
                    ForEach(DependencyKind.allCases, id: \.self) { kind in Text(kind.name).tag(kind) }
                }.labelsHidden()
                Spacer(minLength: 12)
                TextField("Lag in seconds", value: binding(\.lag), format: .number)
                    .frame(maxWidth: 200)
            }
            Text(ScheduleTime.durationText(link.lag)).font(.caption).foregroundStyle(.secondary)
        }.padding(.vertical, 4)
    }
    func binding<T>(_ path: WritableKeyPath<TaskDependency, T>) -> Binding<T> {
        Binding(
            get: { link[keyPath: path] },
            set: { value in
                if let i = form.task.predecessors.firstIndex(where: { $0.source == link.source }) {
                    form.task.predecessors[i][keyPath: path] = value
                }
            })
    }
}

private struct PredecessorPicker: View {
    let form: PlanDraft
    @State private var search = ""
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let choices = form.candidates.filter { search.isEmpty || $0.title.localizedStandardContains(search) }
        VStack(alignment: .leading) {
            TextField("Find Scheduled Ideas", text: $search).textFieldStyle(.roundedBorder).padding([
                .horizontal, .top,
            ])
            List(choices) { idea in
                Button {
                    form.task.predecessors.append(TaskDependency(source: idea.id))
                    dismiss()
                } label: {
                    HStack {
                        Text(idea.title.isEmpty ? "Untitled" : idea.title).lineLimit(1)
                        Spacer()
                        Text(idea.task?.start.stamp.prefix(10) ?? "").foregroundStyle(.secondary)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
            .overlay { if choices.isEmpty { Text("No available tasks").foregroundStyle(.secondary) } }
        }.frame(width: 350, height: 240)
    }
}

extension ScheduleTime {
    static var supportedDates: ClosedRange<Date> {
        Self(seconds: minimum).date...Self(seconds: maximum).date
    }
}
