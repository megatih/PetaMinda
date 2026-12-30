import SwiftUI

@main
struct PetaMindaApp: App {
    var body: some Scene {
        DocumentGroup { (document: MapDocument) in
            DocumentView(document: document)
        } makeDocument: { configuration, _ in
            MapDocument(awaitingRead: configuration.fileURL != nil)
        }
        .defaultSize(width: 1160, height: 760)
        .defaultLaunchBehavior(.suppressed)
        .commands {
            SidebarCommands()
            EditorCommands()
            WorkspaceCommands()
        }

        DocumentGroup { (document: ExchangeDocument) in
            ExchangeView(document: document)
        } makeReadableDocument: { _, _ in
            ExchangeDocument()
        }
        .defaultSize(width: 920, height: 640)
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)

        Window("Welcome to PetaMinda", id: "welcome") {
            WelcomeView()
        }
        .windowResizability(.contentSize)
        .windowStyle(.hiddenTitleBar)
        .defaultLaunchBehavior(.presented)
        .restorationBehavior(.disabled)
    }
}
