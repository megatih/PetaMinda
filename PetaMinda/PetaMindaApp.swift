import SwiftUI

@main
struct PetaMindaApp: App {
    var body: some Scene {
        DocumentGroup { (document: MapDocument) in
            DocumentView(document: document).onAppear { InitialWindow.hasDocument = true }
        } makeDocument: { configuration, _ in
            configuration.fileURL == nil ? MapDocument(Preferences.newMap()) : MapDocument(awaitingRead: true)
        }
        .defaultSize(width: 1160, height: 760)
        .defaultLaunchBehavior(.suppressed)
        .commands {
            SidebarCommands()
            EditorCommands()
            WorkspaceCommands()
        }

        DocumentGroup { (document: ExchangeDocument) in
            ExchangeView(document: document).onAppear { InitialWindow.hasDocument = true }
        } makeReadableDocument: { _, _ in
            ExchangeDocument()
        }
        .defaultSize(width: 920, height: 640)
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)

        Window("Example Maps", id: "examples") { ExampleBrowser() }
            .defaultSize(width: 1110, height: 750)
            .windowResizability(.contentMinSize)
            .defaultLaunchBehavior(.suppressed)
            .restorationBehavior(.disabled)

        Window("PetaMinda Help", id: "help") { HelpReader() }
            .defaultSize(width: 852, height: 596)
            .windowResizability(.contentMinSize)
            .defaultLaunchBehavior(.suppressed)
            .restorationBehavior(.disabled)

        Window("Recent Maps", id: "recent") { RecentMaps() }
            .defaultSize(width: 576, height: 455)
            .windowResizability(.contentMinSize)
            .defaultLaunchBehavior(.suppressed)
            .restorationBehavior(.disabled)

        Settings { PreferencesView() }

        Window("Welcome to PetaMinda", id: "welcome") {
            InitialWindow()
        }
        .windowResizability(.contentSize)
        .windowStyle(.hiddenTitleBar)
        .defaultLaunchBehavior(.presented)
        .restorationBehavior(.disabled)
    }
}

/// Default presentation of a document group on macOS displays the Open
/// panel. Use the typed creation action for an explicit blank-map launch.
private struct InitialWindow: View {
    static var hasDocument = false
    @State private var creating = !hasDocument && Preferences.shared.value.launch == .blank
    @Environment(\.newDocument) private var newDocument
    @Environment(\.dismissWindow) private var dismissWindow
    var body: some View {
        if creating {
            ProgressView("Creating map…").padding(24).task {
                guard !Self.hasDocument else { creating = false; return }
                Self.hasDocument = true
                newDocument(MapDocument(Preferences.newMap()))
                dismissWindow()
            }.onDisappear { creating = false }
        } else {
            WelcomeView().onAppear { Self.hasDocument = true }
        }
    }
}
