import AppKit
import MindaCore
import SwiftUI

struct PreferencesView: View {
    @Bindable var preferences: Preferences
    @State private var designs: DesignStore
    @State private var problem: String?
    @State private var confirm = false

    init(preferences: Preferences = Preferences.shared, designs: DesignStore = DesignStore()) {
        self.preferences = preferences
        _designs = State(initialValue: designs)
    }

    var body: some View {
        TabView {
            Tab("General", systemImage: "gearshape") { general }
            Tab("Editor", systemImage: "pencil.and.outline") { editing }
            Tab("Proofing", systemImage: "textformat.abc") { proofing }
        }.frame(width: 550, height: 504)
            .formStyle(.grouped)
            .onAppear { designs.reload() }
            .confirmationDialog("Restore the original settings?", isPresented: $confirm, titleVisibility: .visible)
        {
            Button("Restore Defaults", role: .destructive) { preferences.reset() }
        } message: {
            Text("Your themes, library, documents and recent files will stay as they are.")
        }
            .alert(
                "Couldn’t update settings",
                isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(problem ?? "")
            }
    }

    private var general: some View {
        Form {
            Section {
                Picker("On launch", selection: $preferences.value.launch) {
                    Text("Welcome Window").tag(LaunchChoice.welcome)
                    Text("New Mind Map").tag(LaunchChoice.blank)
                }.accessibilityIdentifier("startup-choice")
                Text("Applies at the next launch when macOS has no windows to restore.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section("New Maps") {
                Picker(
                    "Theme",
                    selection: Binding(
                        get: { designs.book.initial },
                        set: { id in
                            do { try designs.setDefault(id) } catch { problem = error.localizedDescription }
                        })
                ) {
                    Text("Standard").tag(String?.none)
                    Divider()
                    ForEach(designs.book.items()) { item in Text(item.name).tag(Optional(item.id)) }
                }.disabled(designs.unreadable)
                Toggle("Arrange ideas automatically", isOn: $preferences.value.automatic)
                HStack {
                    Toggle("Snap to grid", isOn: $preferences.value.snap)
                    Spacer()
                    Text("Grid spacing").fixedSize()
                    MeasureEntry(name: "Grid spacing", value: preferences.value.grid, range: 2...1000) {
                        preferences.value.grid = $0
                    }.labelsHidden().frame(width: 64)
                    Text("pt").foregroundStyle(.secondary)
                }
            }
            Section {
                LabeledContent("Import and export folder") {
                    HStack {
                        if let url = preferences.folder.url {
                            Text(url.lastPathComponent).lineLimit(1).truncationMode(.middle).help(url.path)
                        } else if preferences.folder.needsAccess {
                            Label("Choose again", systemImage: "exclamationmark.triangle")
                        } else {
                            Text("Automatic").foregroundStyle(.secondary)
                        }
                        Button("Choose…") { choose() }
                        if preferences.folder.url != nil || preferences.folder.needsAccess {
                            Button("Clear", systemImage: "xmark.circle") { preferences.folder.clear() }
                                .labelStyle(.iconOnly).buttonStyle(.borderless).help("Use the last location")
                        }
                    }
                }
                Text("macOS handles saving, autosave and document versions.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Button("Reset Settings…") { confirm = true }.accessibilityIdentifier("reset-options")
        }
    }

    private var editing: some View {
        Form {
            Section("New Editor Windows") {
                Toggle("Show outline", isOn: $preferences.value.showOutline)
                Toggle("Show inspector", isOn: $preferences.value.showInspector)
                Toggle("Show map overview", isOn: $preferences.value.showOverview)
                Toggle("Show grid", isOn: $preferences.value.showGrid)
                Toggle("Show pins", isOn: $preferences.value.showPins)
                Toggle("Show branch order", isOn: $preferences.value.showOrder)
                Toggle("Show collapse controls", isOn: $preferences.value.showFolds)
            }
            Section("Canvas") {
                Toggle("Show handles on the selected idea", isOn: $preferences.value.showControls)
                Toggle("Center ideas during keyboard navigation", isOn: $preferences.value.centerSelection)
                Toggle("Make images dropped on empty space central ideas", isOn: $preferences.value.imageAsIdea)
                Text(
                    "These settings apply to newly opened windows. Images dropped on a branch still attach to it."
                )
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var proofing: some View {
        Form {
            Section("Spelling") {
                Toggle("Check spelling while editing a title", isOn: $preferences.value.proofread)
                Toggle("Correct spelling automatically", isOn: $preferences.value.correct)
                    .disabled(!preferences.value.proofread)
                let languages = NSSpellChecker.shared.availableLanguages.sorted {
                    languageName($0).localizedStandardCompare(languageName($1)) == .orderedAscending
                }
                Picker("Title review language", selection: $preferences.value.language) {
                    Text("System Default").tag("")
                    if !preferences.value.language.isEmpty && !languages.contains(preferences.value.language) {
                        Text("Unavailable").tag(preferences.value.language)
                    }
                    ForEach(languages, id: \.self) { code in Text(languageName(code)).tag(code) }
                }
                Text(
                    "Choose Edit › Check Spelling in Titles to review a map in this language. Inline spelling follows macOS."
                )
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Section("Comments") {
                TextField("Name", text: $preferences.value.author, prompt: Text("Optional"))
                    .accessibilityIdentifier("comment-author")
                Text("Your name is copied into new comments and is visible to people with a copy of the map.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
    private func languageName(_ code: String) -> String {
        Locale.current.localizedString(forIdentifier: code) ?? code
    }
    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        preferences.folder.apply(panel)
        panel.prompt = "Choose"
        guard let window = NSApp.keyWindow else { return }
        panel.beginSheetModal(for: window) { response in
            guard response == .OK, let url = panel.url else { return }
            do { try preferences.folder.choose(url) } catch { problem = error.localizedDescription }
        }
    }
}
