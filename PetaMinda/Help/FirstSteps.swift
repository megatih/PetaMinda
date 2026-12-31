nonisolated extension HelpBook {
    static let basics: [HelpTopic] = [
        HelpTopic(
            "start", .gettingStarted, "Your first map", "leaf",
            "Turn a question into a plan. Try a small project like a film night with friends.",
            [
                .init(
                    "1. Name the idea",
                    "Choose File → New. Double-click Central Idea, type Film night and press Return. If you change your mind while typing, press Escape."
                ),
                .init(
                    "2. Grow a branch",
                    "With Film night selected, press Shift-Command-B. Type Venue and press Return to finish the title. Press Return again to add a sibling called Films."
                ),
                .init(
                    "3. Add detail",
                    "Select Venue. Press Shift-Command-B to add a child called Check seating. Drag Venue across the map to move both ideas together. Use Command-Z to undo a move."
                ),
                .init(
                    "4. Keep your work",
                    "Press Command-S and choose a name and location. File → Save All saves changes in all open maps. Finish typing in the map before saving. Keep your .petaminda document for editing. For a picture or a file for another app, choose File → Export a Copy."
                ),
            ],
            keys: [
                .init("⌘N", "New map"), .init("⌘O", "Open a document"), .init("⌘S", "Save"),
                .init("⌘Z", "Undo"), .init("⇧⌘Z", "Redo"), .init("⇧⌘1", "Show the welcome window"),
            ],
            related: ["map", "examples", "library", "exchange"], tags: "beginner tutorial new document save"),
        HelpTopic(
            "examples", .gettingStarted, "Explore example maps", "square.grid.2x2",
            "Use a finished example as a starting point. PetaMinda includes 60 illustrated maps in 12 fields.",
            [
                .init(
                    "Narrow the list",
                    "Choose File → Example Maps, or Browse Examples on the welcome screen. Choose a field or look for slides, scheduled projects or worksheets. Use Filter Examples to combine a purpose, workspace and feature. Press Command-F to search titles, ideas and notes within your selection. Press Escape to clear your search. If there are no matches, choose Show All Examples to clear both filters."
                ),
                .init(
                    "Look closer",
                    "Select a map in the list. Choose Try This to see a short activity, the recommended workspaces, and ways to adapt the map. Navigate with the arrow keys. Pinch to zoom, scroll to pan or press Command-1 to see actual size. Press Command-0 to fit the whole map again."
                ),
                .init(
                    "Make it yours",
                    "Press Return or choose Open a Copy. Edit any idea, note, picture, task or slide. Save to a new document on your Mac. You can return to the browser and start again with a fresh copy."
                ),
                .init(
                    "Share an adaptation",
                    "Open the CC BY-SA 4.0 notice below the preview for the license. When you share an example or its artwork, credit the PetaMinda contributors, link back to the project and license, identify your changes and keep adaptations under the same terms."
                ),
            ], related: ["start", "library", "credits"], tags: "demo samples collection gallery images search maps"
        ),
        HelpTopic(
            "keys", .gettingStarted, "Keyboard shortcuts", "keyboard",
            "Browse the reference below, or search Help for a command, tool or shortcut.",
            [
                .init(
                    "Read the symbols",
                    "⌃ is Control, ⌥ is Option, ⇧ is Shift and ⌘ is Command. Hold the modifier keys and press the last key once. A shortcut can depend on the active workspace and selection."
                ),
                .init(
                    "Return to the canvas",
                    "While typing, the active field handles text commands. Finish the edit or press Escape to cancel. Select an idea before editing the map."
                ),
            ], keys: [.init("⌘?", "Show the Help menu"), .init("⌘W", "Close the current window")],
            related: ["access", "structure", "split"]),
        HelpTopic(
            "library", .gettingStarted, "Guides and templates", "books.vertical",
            "Choose a guided start, make your own templates and keep frequently used map parts or images nearby.",
            [
                .init(
                    "Follow a guide",
                    "Choose File → Guided Map. Pick a topic, day plan, set of goals, coaching session or document. Answer the prompts and check the preview. Go back to refine your answers before creating the map."
                ),
                .init(
                    "Save a starting point",
                    "Use File → Save as Template for a whole map. For a reusable branch, select it and choose Save Map Part. To reuse a picture, select it and choose Save Image to Library."
                ),
                .init(
                    "Reuse content",
                    "Open File → Map Library. Choose a saved template to start a separate map. In an open map, select an idea and use Map → Insert from Library. Choose how to place the part or image. Undo removes the insertion."
                ),
                .init(
                    "Organize locally",
                    "Create folders, mark favorites or search by name. Restore a removed item from Trash. Permanent deletion can’t be undone. This library lives in PetaMinda’s Application Support folder on this Mac."
                ),
                .init(
                    "Protect personal information",
                    "Keep library titles and descriptions general. They’re visible even for protected templates. Inserting a protected item into an unprotected document makes its contents readable there. Review attachments before sharing."
                ),
            ], keys: [.init("⇧⌘N", "Map Library")], related: ["start", "themes", "password"],
            tags: "wizard snippets categories"),
        HelpTopic(
            "split", .gettingStarted, "Switch and split views", "rectangle.split.2x1",
            "Use two workspaces to see the same ideas in different ways. Try keeping a Mind Map alongside a project schedule.",
            [
                .init(
                    "Change workspace",
                    "Use the Workspace menu or the name in the toolbar. Each view has its own tools. When a command is dimmed, finish any pending edit and check the selection in the active pane."
                ),
                .init(
                    "Open a second pane",
                    "Choose Split Side by Side or Split Above and Below. Pick a workspace in the second pane. Zoom and move around each pane independently. Editing in one changes the underlying ideas in both."
                ),
                .init(
                    "Move between panes",
                    "Select the other pane or choose Workspace → Switch Panes. Drag the divider to resize. Keep Active Pane returns to a single view. Closing a pane keeps the map and its contents."
                ),
            ],
            keys: [
                .init("⌃⌘\\", "Split side by side"), .init("⌃⇧⌘\\", "Split above and below"),
                .init("⌥⌘O", "Toggle the outline"), .init("⌥⌘I", "Toggle the inspector"),
            ],
            related: ["map", "project", "presentation"], tags: "windows multiple synchronize"),
        HelpTopic(
            "settings", .gettingStarted, "Set your preferences", "gearshape",
            "Choose PetaMinda → Settings to decide how to start, edit and proofread maps.",
            [
                .init(
                    "General",
                    "Choose a blank map or the welcome window when macOS has no windows to restore. Set the theme, automatic layout and grid for new blank maps. Choose a starting folder for imports and exports. If the folder moves or becomes unavailable, choose it again or clear the setting."
                ),
                .init(
                    "Editor",
                    "Set the starting view for new windows, including the outline, inspector, overview and editing guides. You can override these choices while working. Choose how dropped images are placed."
                ),
                .init(
                    "Proofing",
                    "Pick a language for Edit → Check Spelling in Titles. Inline checking and correction follow macOS. Set an optional name on new comments here. It travels with the document."
                ),
                .init(
                    "Restore defaults",
                    "Reset Settings leaves your files, personal library, designs and recent documents in place. To change the starting theme separately, choose Standard under New Maps."
                ),
            ], keys: [.init("⌘,", "Open Settings")], related: ["themes", "search", "history"],
            tags: "startup language author spellcheck"),
    ]
}
