nonisolated extension HelpBook {
    static let modes: [HelpTopic] = [
        HelpTopic(
            .map, "Lay out a central topic and follow branches outward. This is the main drawing surface.",
            [
                .init(
                    "Grow the map",
                    "Double-click an idea or press Space to edit its title. Typing on a selected idea starts a replacement title. Press Return to confirm or Escape to cancel. On the canvas, press Shift-Command-B for a child or Return for a sibling. Use Option-Tab for a boxed child or Option-Return for a boxed sibling. With Full Keyboard Access off, Tab also adds a child and can finish the title you’re typing before it does so."
                ),
                .init(
                    "Move keyboard focus",
                    "Press Control-Tab to leave the canvas or Control-Shift-Tab to go back. With Full Keyboard Access on, Tab and Shift-Tab move focus too. Use Shift-Command-B to add a branch. VoiceOver’s Actions menu lets you step through visible ideas, follow the tree and edit without using the pointer."
                ),
                .init(
                    "Select and move",
                    "Use the arrow keys to move between ideas. Shift-click or Command-click to change a selection. Use Draw → Select Area to drag a selection rectangle. Drag an idea to move its whole branch."
                ),
                .init(
                    "Look around",
                    "Drag the empty background or use two-finger scrolling to pan. Pinch to zoom. Choose View → Zoom to Fit to see everything. Open the outline to jump to an idea by title."
                ),
            ],
            keys: [
                .init("⌃⌘1", "Mind Map"), .init("Tab", "Add a child when full keyboard access is off"),
                .init("⌥Tab", "Add a box child"),
                .init("Return", "Add a sibling or finish a title"), .init("⇧Return", "Add a previous sibling"),
                .init("⌥Return", "Add a boxed sibling"), .init("⌥⇧Return", "Add a previous boxed sibling"),
                .init("Space", "Edit an idea"),
                .init("⌃Tab", "Move focus out of the canvas"),
                .init("Arrows", "Select a nearby idea"), .init("⇧Arrows", "Extend the selection"),
                .init("⌥Arrows", "Move one point"), .init("⌥⇧Arrows", "Move ten points"),
                .init("⌘=", "Zoom in"), .init("⌘-", "Zoom out"), .init("⌘0", "Zoom to fit"),
                .init("⌘1", "Actual size"),
            ],
            related: ["structure", "draw", "arrange"], tags: "canvas navigation pan pinch"),
        HelpTopic(
            .brainstorm, "Gather ideas as cards before deciding which ones belong together.",
            [
                .init(
                    "Capture quickly",
                    "Open Workspace → Brainstorm Options. Add a card or a small card for a quick thought. Start a group or list for related ideas. Each entry is also available in the outline."
                ),
                .init(
                    "Sort the board",
                    "Drag a card to move it. Option-drag onto a new parent to change the hierarchy. Select two cards and choose Swap Cards to exchange their places."
                ),
                .init(
                    "Draw connections",
                    "Choose Connect Ideas to link a selection once. For a series, choose Draw Connections, then drag between cards or click each pair. You can move with the arrows and press Return on each card. Press Escape to finish."
                ),
                .init(
                    "Refine the board",
                    "Use the inspector for card type, size, color and text. Set the board background in Brainstorm Options. Reset Positions to let PetaMinda arrange the cards again."
                ),
            ], keys: [.init("⌃⌘2", "Brainstorm")], related: ["web", "groups", "split"],
            tags: "capture board sticky notes"),
        HelpTopic(
            .web,
            "Trace links across a web of ideas. Use this view to explore a question from several directions.",
            [
                .init(
                    "Collect ideas",
                    "Select a bubble, type a child idea and press Return. Type again for the next idea. With Full Keyboard Access off, press Tab in the field to continue down a level. Longer phrases become boxes after three words. Use Space to edit the selected bubble."
                ),
                .init(
                    "Explore connections",
                    "Use Right to follow a child and Left to return to a parent. Up and Down move among siblings. You can also choose Select Bubble by Position in Bubble Web Options, including diagonals. Add an idea with Shift-Command-B. Drag a bubble to adjust the web, or Option-drag onto a parent to move the branch there."
                ),
                .init(
                    "Follow one path",
                    "Use Bubble Web Options to center the selection or focus on it. Return with the path at the top or Show All Levels. Use the options to change line shapes and picture display."
                ),
            ], keys: [.init("⌃⌘3", "Bubble Web")], related: ["groups", "draw", "brainstorm"],
            tags: "circles spider diagram"),
        HelpTopic(
            .groups,
            "See how smaller ideas fit inside larger groups. Each surrounding circle represents a parent.",
            [
                .init(
                    "Change membership",
                    "Drag a bubble onto another idea to move it into that group. The outline updates as well. Move between parents and children with Left and Right. Use Up and Down for siblings."
                ),
                .init(
                    "Manage detail",
                    "Open Bubble Groups Options to expand ideas or collapse to the first level. Focus on one group to give it more space. Use Show All Levels to return."
                ),
            ], keys: [.init("⌃⌘4", "Bubble Groups")], related: ["web", "radial", "structure"],
            tags: "cluster sets nested pack circles"),
        HelpTopic(
            .organization, "Build a reporting tree with roles, names and pictures.",
            [
                .init(
                    "Add reports",
                    "Select a manager and choose Workspace → Organisational Chart Options → Add Report. Use Edit Role and Layout to add a subtitle and choose how the reports are arranged below that manager."
                ),
                .init(
                    "Change the team",
                    "Drag a report onto a new manager. For a second, informal reporting line, connect the ideas with a relationship. Only one idea is the parent. Use the outline to confirm the structure."
                ),
            ], keys: [.init("⌃⌘5", "Organisational Chart")], related: ["structure", "pictures", "split"],
            tags: "organizational org chart hierarchy manager job title"),
        HelpTopic(
            .radial,
            "Compare the relative importance of ideas around concentric rings. A wider sector has more weight within its group.",
            [
                .init(
                    "Adjust a share",
                    "Select a sector and drag its handle or use Increase Importance and Decrease Importance in Radial Map Options. Adjusting one share redistributes the available space among siblings."
                ),
                .init(
                    "Change the order",
                    "Drag a sector onto a sibling or choose Move Earlier or Move Later. If a label is too narrow, select it in the outline and focus on it. Use Show All Levels when finished."
                ),
            ], keys: [.init("⌃⌘6", "Radial Map")], related: ["groups", "structure", "split"],
            tags: "sunburst ring sector importance weight"),
        HelpTopic(
            .time, "Place work along a timeline. Use swimlanes to separate teams or stages.",
            [
                .init(
                    "Add dates",
                    "Select any idea and choose Content → Task Details. Set start and finish, or make a milestone for a single instant. In Time Map, add a swimlane and create tasks and milestones within it."
                ),
                .init(
                    "Choose what appears",
                    "In Task Details, clear Include in Time Map to hide an event while keeping its dates, dependencies and Project Management setting. Select the idea in Mind Map to include it again. Content → Show on Map → Task Badges lets you show all task badges, show just Time Map tasks or hide badges. Time Map badges exclude milestones and swimlanes."
                ),
                .init(
                    "Reschedule",
                    "Drag a bar or diamond to move it. Drag an end of a bar to resize it. Option-drag for one-second precision or press Escape to cancel. Option-Left or Option-Right moves a task by one day. Add Shift to move by one hour."
                ),
                .init(
                    "Read the scale",
                    "Use Workspace → Planning for timeline and calendar settings. Times stay on the project clock when the Mac’s time zone changes. One day is 24 hours. Time Map can include scheduled ideas hidden from Project Management."
                ),
            ], keys: [.init("⌃⌘7", "Time Map"), .init("⌃⌘T", "Task details")],
            related: ["project", "office", "split"], tags: "time line schedule lane dates"),
        HelpTopic(
            .project, "Track owners, progress and dependencies in a task table and Gantt chart.",
            [
                .init(
                    "Edit the table",
                    "Double-click a value or press Space for task details. Use dates like 2027-05-02 14:30:00 and durations like 2d 3h 15m. Drag the divider or scroll horizontally to see more columns. Delete removes task scheduling and keeps the idea."
                ),
                .init(
                    "Connect tasks",
                    "Choose a predecessor and the endpoints that constrain this task. For example, require drafting to finish before review starts. Reporting to a parent doesn’t create a dependency. Remove any dependency that would lead back to the same task."
                ),
                .init(
                    "Check the impact",
                    "Workspace → Planning controls automatic scheduling. When enabled it moves successors forward to satisfy constraints. In manual mode inspect timing conflicts. Task Details also holds progress, priority, assignee, notes and resource costs."
                ),
                .init(
                    "Make a report",
                    "Use Export for a visible table, chart or printable report. Choose CSV for complete text and all ideas. Use Selection Only to limit the results. Cost values retain the units and currencies you entered."
                ),
            ], keys: [.init("⌃⌘8", "Project Management")], related: ["time", "office", "print"],
            tags: "tasks gantt planning budget schedule predecessor"),
        HelpTopic(
            .presentation,
            "Take an audience through your ideas one step at a time. Turn a presentation into a movie with audio.",
            [
                .init(
                    "Choose the steps",
                    "Select Keep Slides to save the proposed sequence. Use Presentation Options → Presentations to make another. Include an overview, a selection or a branch and its descendants. Drag slides in the navigator to reorder them."
                ),
                .init(
                    "Pick ideas in order",
                    "To build a sequence from the map, open Add Slides → Choose on Map. Click ideas, use the arrows, and hold Shift to extend. Choose an insertion position. Add the ideas as separate slides or show the group together."
                ),
                .init(
                    "Keep your running order",
                    "Fill Gaps in Place inserts missing ideas near existing ones. Complete Selected Branches limits this to the selected ideas and their descendants. In Presentation Settings, arrange existing slides alone or apply a preset and arrange them at once. Existing groups stay intact."
                ),
                .init(
                    "Frame the slides",
                    "Drag the preview to change framing. Use the inspector for timing, notes and audio narration. Choose Mind Map or 3D Map for the deck and override it on individual slides. Choose a local soundtrack if needed."
                ),
                .init(
                    "Rehearse and play",
                    "Use Play to rehearse timings and choose presenter and audience displays. Kiosk mode loops continuously. Press Escape to end the show."
                ),
                .init(
                    "Save a movie",
                    "Choose Workspace → Export Presentation. Choose H.264 for a movie or make images or a PDF. Check slide timings, soundtrack rights and narration before distributing the result."
                ),
            ],
            keys: [
                .init("⌃⌘9", "Presentation"), .init("⌥⌘P", "Play presentation"),
                .init("⌥⇧⌘P", "Play in kiosk mode"),
            ],
            related: ["spatial", "notes", "print"], tags: "video slides deck play slideshow"),
        HelpTopic(
            .spatial, "Explore a map in depth. Moving an idea here preserves its position in the flat Mind Map.",
            [
                .init(
                    "Move the camera",
                    "Drag the background to orbit. Option-drag to pan and pinch to zoom. Use Option-Arrows to turn, Home to reset or Command-0 to fit. Turn off zoom lock to change magnification incrementally."
                ),
                .init(
                    "Arrange the scene",
                    "Drag an idea to move it across the scene. Shift-drag to raise or lower it. Use the inspector for precise positions. Choose the cube in the toolbar to search the object library."
                ),
                .init(
                    "Set an opening view",
                    "Choose a sky, labels, pictures and relationships in 3D Options. On This Mac controls smoothing and the transparency of label backgrounds. These settings stay on this Mac. Very large views may use simpler edges to save memory. Choose Opening View → Save Current Viewpoint to return to this angle when reopening. If graphics resources are limited you may see a simpler projection."
                ),
            ], keys: [.init("⌃⌘0", "3D Map")], related: ["presentation", "map", "pictures"],
            tags: "3d depth orbit camera objects scene"),
    ]
}
