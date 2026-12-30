import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

struct PlanSettings: View {
    let editor: EditorSession
    @State private var value: ScheduleOptions
    @Environment(\.dismiss) private var dismiss
    let start: ScheduleTime
    let finish: ScheduleTime
    init(editor: EditorSession) {
        self.editor = editor
        _value = State(initialValue: editor.displayFile.map.scheduleOptions)
        let axis = editor.activeSchedule?.scene?.layout.axis
        start = axis?.start ?? .local()
        finish = axis?.end ?? .local()
    }
    var body: some View {
        VStack(spacing: 0) {
            Text("Timeline Settings").font(.title2.bold()).frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20).padding(.top, 18)
            Form {
                Section {
                    Toggle("Show relative percentages", isOn: $value.percentage)
                    Picker("Calendar scale", selection: $value.unit) {
                        Text("Automatic").tag(nil as ScheduleUnit?)
                        ForEach(ScheduleUnit.allCases, id: \.self) { unit in
                            Text(unit.rawValue.capitalized).tag(Optional(unit))
                        }
                    }.disabled(value.percentage)
                    moment("Start", \.origin, start)
                    moment("Finish", \.horizon, finish)
                } footer: {
                    Text(
                        value.valid
                            ? "The timeline expands to include tasks beyond this range."
                            : "Choose a finish on or after the start.")
                }
                Section {
                    Toggle("Show connections", isOn: $value.connections)
                    Toggle("Show task hints", isOn: $value.hints)
                }
            }
            .environment(\.timeZone, .gmt).environment(\.calendar, ScheduleTime.calendar)
            .formStyle(.grouped).scrollContentBackground(.hidden)
            Divider()
            HStack {
                Button("Reset Dates") {
                    value.origin = nil; value.horizon = nil; value.unit = nil; value.percentage = false
                }
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Apply") {
                    editor.changeScheduleOptions("Timeline Settings") { current in
                        value.automatic = current.automatic
                        current = value
                    }
                    dismiss()
                }.disabled(!value.valid).keyboardShortcut(.defaultAction)
            }.padding()
        }.frame(width: 470, height: 430)
    }
    private func moment(
        _ label: String, _ path: WritableKeyPath<ScheduleOptions, ScheduleTime?>, _ fallback: ScheduleTime
    ) -> some View {
        HStack {
            Toggle(
                label,
                isOn: Binding(
                    get: { value[keyPath: path] != nil }, set: { value[keyPath: path] = $0 ? fallback : nil })
            )
            .toggleStyle(.checkbox)
            Spacer()
            DatePicker(
                label,
                selection: Binding(
                    get: { (value[keyPath: path] ?? fallback).date },
                    set: { value[keyPath: path] = ScheduleTime(date: $0) }), in: ScheduleTime.supportedDates
            )
            .labelsHidden().disabled(value[keyPath: path] == nil)
        }
    }
}

struct PlanDialogs: ViewModifier {
    @Bindable var editor: EditorSession
    func body(content: Content) -> some View {
        content
            .sheet(item: $editor.plan) { draft in PlanSheet(editor: editor, form: draft) }
            .sheet(isPresented: $editor.planSettings) { PlanSettings(editor: editor) }
            .sheet(
                item: Binding(
                    get: { editor.activeSchedule == nil && !editor.slidesActive ? nil : editor.draft },
                    set: { if $0 == nil, editor.activeSchedule != nil || editor.slidesActive { editor.cancel() } })
            ) { draft in
                ScheduledTitleSheet(editor: editor, draft: draft)
            }
    }
}

/// Structure commands remain available even if the active view has no
/// inline title field, for example when inserting an unscheduled branch.
private struct ScheduledTitleSheet: View {
    let editor: EditorSession
    let draft: EditorSession.Draft
    @State private var title: String
    @FocusState private var editing: Bool
    init(editor: EditorSession, draft: EditorSession.Draft) {
        self.editor = editor
        self.draft = draft
        _title = State(initialValue: draft.initialText)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(draft.name).font(.headline)
            TextField("Title", text: $title).focused($editing).textFieldStyle(.roundedBorder)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { editor.cancel() }.keyboardShortcut(.cancelAction)
                Button("Done") { editor.commit(title) }.keyboardShortcut(.defaultAction)
            }
        }.padding(20).frame(width: 390)
            .onAppear { editing = true }.onDisappear { editor.focusActive() }
    }
}
