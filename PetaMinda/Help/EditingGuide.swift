nonisolated extension HelpBook {
    static let editing: [HelpTopic] = [
        HelpTopic(
            "structure", .editing, "Build a hierarchy", "list.bullet.indent",
            "Group related ideas under a parent. Siblings share that parent. A branch includes the ideas below it.",
            [
                .init(
                    "Insert at a specific level",
                    "Select an idea. Use Map → Insert to add a parent above it, place an intermediate branch between it and its children, or make a new central idea. Boxes give longer text its own shape."
                ),
                .init(
                    "Move a branch",
                    "Drag a row in the outline onto a new parent. You can also select the branches, add the intended parent to the selection last, then choose Map → Structure → Move Under Last Selected Idea. A branch can’t become its own descendant."
                ),
                .init(
                    "Start a separate topic",
                    "Choose Map → Structure → Make Central Idea or Make Floating Text. The descendants move too. Choose Duplicate as Central Idea to keep the old branch as well. To reattach a topic, select it and then its destination and use Move Under Last Selected Idea."
                ),
                .init(
                    "Copy or remove",
                    "Duplicate includes descendants. Use Edit → Copy Without Descendants to copy a single idea or Paste Special to insert an outline or apply a style. To remove only one level, use Map → Structure → Delete and Keep Children."
                ),
                .init(
                    "See less at once",
                    "Collapse a branch to hide its children. Use Map → Visibility → Show Through Level to see up to nine levels or Expand All to reveal deeper ideas. Focus on Branch hides unrelated work. Choose Show Entire Map to exit focus. Use Map → Select Ideas for commands that follow the hierarchy."
                ),
            ],
            keys: [
                .init("⇧⌘B", "Add a branch"), .init("⌘Return", "Add a sibling"), .init("⌥⌘B", "Add a box"),
                .init("⇧⌘E", "Edit an idea"), .init("⌥⌘Return", "Insert a parent"),
                .init("⌥⇧⌘Return", "Insert a box parent"), .init("⇧⌘Return", "Insert an intermediate branch"),
                .init("⌥⌘↑", "Move earlier"), .init("⌥⌘↓", "Move later"), .init("⌘[", "Promote"),
                .init("⌘]", "Demote"),
                .init("⌘D", "Duplicate ideas or slides"), .init("⌥⌘.", "Collapse or expand a branch"),
            ],
            related: ["map", "draw", "arrange"], tags: "outline nest indent order tree cut paste"),
        HelpTopic(
            "draw", .editing, "Draw and connect", "pencil.and.outline",
            "Sketch the shape of a branch, add a cross-link or outline a group with a boundary.",
            [
                .init(
                    "Draw from an idea",
                    "Choose a branch tool in Draw. Drag from an idea to its new tip. Trace Branch follows your movement. Name the new idea and press Return. Escape cancels a gesture or goes back to Select."
                ),
                .init(
                    "Refine the curve",
                    "Choose Edit Points. Drag the handles to adjust the tip, label or curve. Use the inspector for precise values. To start the curve over, select the idea and choose Draw → Reset Branch Shape."
                ),
                .init(
                    "Link two ideas",
                    "Select the two ideas and choose Draw → Connect Selected Ideas. To connect by dragging, use Draw Relationship. Click the line or use Edit Annotation for its label, path and arrowheads. Choose a horizontal or vertical curve or elbow to control the direction leaving the first idea. A relationship leaves both parents intact."
                ),
                .init(
                    "Decorate a branch",
                    "Select one or more branches and choose Draw → Branch Artwork. Use the arrow keys to try the samples, then press Return to apply or Escape to cancel. Regular restores the plain stroke. The curve, lettering and color stay in place."
                ),
                .init(
                    "Draw a flowchart",
                    "Choose Draw → Show Shape Palette. Drag a shape to the map, click to add it, or choose it from Draw → Flowchart. The palette also adds central ideas and floating text. Select related steps and choose Add Boundary. Click the boundary edge to edit its appearance."
                ),
            ],
            keys: [
                .init("⌃⇧B", "Draw a branch"), .init("⇧⌘R", "Connect two ideas"), .init("⇧⌘U", "Add a boundary"),
            ],
            related: ["map", "themes", "arrange"],
            tags: "freehand arrow connector diagram shapes brush pencil artwork texture"),
        HelpTopic(
            "arrange", .editing, "Arrange ideas", "align.horizontal.center",
            "Move selected branches, adjust spacing and use pinned ideas as anchors.",
            [
                .init(
                    "Prepare the layout",
                    "Pin the ideas you want to keep in place with Map → Pins. Under Arrange → Layout Options, choose how tightly to fit branches, center children, balance sides or adjust spacing."
                ),
                .init(
                    "Tidy the map",
                    "Choose Arrange Map for a complete pass, or Arrange Selected Subtrees to work locally. Automatic Layout adjusts positions while you edit. Check long labels, pictures and imported curves afterward. Undo a layout with Command-Z."
                ),
                .init(
                    "Tighten the layout once",
                    "Choose Arrange → Condense Map to center the branches and reduce the gaps. Condense Selection works on the selected branches, including their descendants. Your layout options stay the same. If a neighboring idea is in the way, move it or add it to your selection."
                ),
                .init(
                    "Align and layer",
                    "Select two independent branches to align edges, or three to distribute them evenly. Use Bring Forward and Send Backward to control stacking. Show Grid is a visual guide. Snap to Grid affects placement even with the grid hidden."
                ),
                .init(
                    "Keep your bearings",
                    "Show Overview provides a small view of the whole map. Turn on numbers and collapse controls in Arrange if you want them while editing."
                ),
            ],
            keys: [
                .init("⇧⌘L", "Arrange the map"), .init("⌥⌘]", "Bring forward"), .init("⌥⌘[", "Send backward"),
                .init("⌥⌘G", "Show the grid"), .init("⌥⇧⌘M", "Show the overview"),
            ],
            related: ["structure", "themes", "map"], tags: "overlap layout geometry"),
        HelpTopic(
            "themes", .editing, "Themes and type", "paintpalette",
            "Preview a design on your map. Combine colors, fonts, graphics and spacing.",
            [
                .init(
                    "Try a design",
                    "Choose Map → Themes. Pick a theme and examine the preview. Change individual components or reset them while comparing. Enlarge Preview makes more room for detail."
                ),
                .init(
                    "Choose a scope",
                    "Apply changes to the whole map, the selection or selected subtrees. The paper and layout belong to the whole map. To keep manually positioned branches, leave Arrange unpinned ideas now off. Apply once, or cancel to leave the map alone."
                ),
                .init(
                    "Keep a favorite",
                    "Mark a design as a favorite or use Save As to store your own. Control-click a complete theme to set it as the default for new maps. Saved designs stay on this Mac. Changing the default leaves existing maps alone."
                ),
                .init(
                    "Adjust one idea",
                    "Select it and show the inspector. Set its type, colors, line and other properties. Fill Opacity changes the background behind the title. Set it to zero for a transparent fill. If a typeface is missing on this Mac, choose an installed family. Check label contrast against the actual paper or image."
                ),
                .init(
                    "Emphasize part of a title",
                    "Select one idea and choose Format → Edit Styled Title. Select a word, change its font, size or color, then click Apply. An unavailable font keeps its name until you replace it. Double-click on the map to correct plain text while retaining the styling around the change."
                ),
                .init(
                    "Style selected ideas",
                    "Click an idea in Mind Map, then use Format. A shortcut applies to all selected titles. Size steps preserve differences within styled text. Restore Idea Appearance resets local colors, lettering and decoration using the map’s design. Positions, layers, content and connections stay in place. Use Undo to reverse an edit."
                ),
            ],
            keys: [
                .init("⌃⌘Y", "Themes"), .init("⌘B", "Bold"), .init("⌘I", "Italic"),
                .init("⌘U", "Underline"), .init("⇧⌘.", "Make text bigger"), .init("⇧⌘,", "Make text smaller"),
            ], related: ["arrange", "settings", "pictures"],
            tags: "font palette style customize"),
        HelpTopic(
            "notes", .editing, "Notes, tags and sound", "note.text",
            "Keep the title short. Add supporting material to the idea through the Content menu.",
            [
                .init(
                    "Write notes and comments",
                    "Choose Notes for formatted text. Select words to style them and apply the change. Use Comments to record separate observations. A comment can carry the author name from Proofing settings."
                ),
                .init(
                    "Make groups searchable",
                    "Add a tag and color, then reuse the tag on other branches. Use Find to locate related work. Choose which indicators appear under Content → Show on Map."
                ),
                .init(
                    "Add audio",
                    "Open Audio Notes to import and play a local clip. To capture sound, choose Record or Content → Record Audio Note. The first recording can prompt for microphone permission. Stop the recording and check it before presenting."
                ),
                .init(
                    "If recording is unavailable",
                    "Check the Mac’s input device and microphone access in System Settings. You can still import a clip. Use Export a Copy → Audio Notes to save separate files."
                ),
            ],
            keys: [
                .init("⌥⌘N", "Notes"), .init("⌥⇧⌘C", "Comments"), .init("⌥⇧⌘T", "Tags"),
                .init("⌥⌘9", "Audio Notes"),
            ],
            related: ["search", "links", "presentation"], tags: "voice sound recording microphone labels"),
        HelpTopic(
            "pictures", .editing, "Pictures and icons", "photo",
            "Attach a local image to a branch, create a visual center or add a small symbol to an idea.",
            [
                .init(
                    "Add an image",
                    "Select the idea, then choose an image action in Content. You can also drop a local picture onto a branch. Drag a picture to place it. Select it and open the inspector for dimensions, caption and rotation. Add alt text to describe the picture to someone using a screen reader."
                ),
                .init(
                    "Choose an illustration",
                    "Open Content → Illustrations. Search descriptions or choose a field. Click a picture and use the arrow keys to browse. Choose a placement, then use the action at the bottom of the window. New Central Idea makes another topic in this document. New Map starts a separate document."
                ),
                .init(
                    "Share artwork",
                    "Select an illustration and open its CC BY-SA 4.0 license. Choose Credits in This Map in the illustration library or Credits in Export a Copy. Copy the relevant notices for the text and pictures you share. Include them separately when the file format omits credits, and describe any changes you’ve made."
                ),
                .init(
                    "Reuse artwork",
                    "Choose File → Save Image to Library with a picture selected. Choose Map → Insert from Library → Image to reuse it. Review how it will be placed before inserting."
                ),
                .init(
                    "Add a marker",
                    "Open Icon Library, search for an idea such as tree and choose an icon. Use a text label alongside the icon if the meaning might be ambiguous. Imported library markers can look different from the originals."
                ),
            ],
            keys: [
                .init("⌥⇧⌘I", "Attach a picture"), .init("⇧⌘J", "Illustrations"), .init("⌥⌘6", "Icon Library"),
            ],
            related: ["library", "tables", "access"], tags: "photos background clip art illustration"),
        HelpTopic(
            "tables", .editing, "Sketches and tables", "tablecells",
            "Include an editable drawing or small calculation in the map.",
            [
                .init(
                    "Create a sketch",
                    "Select an idea and choose Content → New Sketch. Draw, change tools or undo individual marks. Finish the sketch to attach its rendered image. Keep the native map so the drawing remains editable."
                ),
                .init(
                    "Calculate in a table",
                    "Choose Content → New Table. Enter a number in A1 and another in A2. Type =A1+A2 in a third cell. Check references when changing rows or columns. Avoid formulas that refer back to their own result."
                ),
                .init(
                    "Keep the source",
                    "Use =ROUNDUP(B2/B3,0) for a whole number of sales. Try MEDIAN, PRODUCT, INT, SQRT or ROUNDDOWN. References like $A$1 follow the cell when you insert rows or columns. Imported workbook cells may show stored results only. Keep the original spreadsheet for advanced formulas and formatting."
                ),
            ], keys: [.init("⌥⌘7", "New sketch"), .init("⌥⌘8", "New table")],
            related: ["pictures", "notes", "office"], tags: "draw grid formula cell"),
        HelpTopic(
            "links", .editing, "Links and files", "paperclip",
            "Attach a copy for travel, link to a file that changes or move part of a large map into its own document.",
            [
                .init(
                    "Preview a local file",
                    "Choose the eye beside a linked file or an attachment to open Quick Look. You can preview pictures, PDFs, text, sound and movies in supported formats. On a presenter display, choose Preview in the link cues. The show pauses until you resume it."
                ),
                .init(
                    "Attach or link",
                    "Open Content → Links and Files. Attach Copy puts file data in the map. Link File keeps a reference to the original. If that file moves or you change Macs, reconnect the link to the correct local file."
                ),
                .init(
                    "Open an address",
                    "A web or email address opens only when you choose to follow it. The Mac hands it to an external app. Check the destination before opening a link from someone else."
                ),
                .init(
                    "Create a child map",
                    "Save the parent first. Select a branch with children and choose Move Branch to Child Map. Choose a new filename. The parent and child get links to one another. Undo in the parent restores the branch and leaves the new file on disk."
                ),
            ], keys: [.init("⇧⌘K", "Links and Files"), .init("⌃⌘K", "Move a branch to a child map")],
            related: ["exchange", "history", "password"], tags: "attachment bookmark hyperlink missing portable"),
        HelpTopic(
            "search", .editing, "Find and filter", "magnifyingglass",
            "Search the map, including ideas inside collapsed branches. Use multiple rules to narrow the results.",
            [
                .init(
                    "Find a phrase",
                    "Choose Edit → Find → Find in Map. Enter the words and move between results. Select Matches makes the results a selection you can work with."
                ),
                .init(
                    "Limit the view",
                    "Open Find Options for more rules, saved searches and regular expressions. Use a filter to temporarily hide unrelated work. Close Find to end the filter."
                ),
                .init(
                    "Replace carefully",
                    "Use Find and Replace to change plain title text. Check the first match before replacing many. Rich formatting resets on changed titles. To review possible spelling mistakes instead, choose Edit → Check Spelling in Titles."
                ),
            ],
            keys: [
                .init("⌘F", "Find in map"), .init("⌥⌘F", "Find and replace"), .init("⌘G", "Find next"),
                .init("⇧⌘G", "Find previous"),
            ],
            related: ["structure", "settings", "notes"], tags: "filter regex matches proofread"),
    ]
}
