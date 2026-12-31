nonisolated extension HelpBook {
    static let sharing: [HelpTopic] = [
        HelpTopic(
            "exchange", .files, "Import and export", "arrow.left.arrow.right",
            "Bring in an IMX map or IMTX collection, then save an editable PetaMinda document. Keep the source file for reference.",
            [
                .init(
                    "Open an iMindMap file",
                    "Choose File → Import Map or Collection. Open an IMX map or pick a template from an IMTX collection. The new map is independent. Text in English and Japanese is supported. Unavailable fonts, library icons and some effects can look different."
                ),
                .init(
                    "Read another format",
                    "Choose Import Other Format for OPML, indented text, Word, FreeMind, MindManager, NovaMind or XMind. Review the outline and any omissions before accepting. Earlier iMindMap 4, iThoughts, MindGenius, ConceptDraw, iMindQ and MindMeister imports are experimental. Some file variants can’t be read."
                ),
                .init(
                    "Export an editable copy",
                    "Use Export a Copy and choose IMX for a map or IMTX for a collection. Check the listed limitations before choosing a new location. The copy can include embedded attachments, editable drawing sources, slide media, project details and private notes. Other readers may ignore the PetaMinda data. Local file permissions stay on this Mac. Keep the native map and an unchanged export. Windows compatibility is unverified. Password-protected files from other apps are unsupported."
                ),
                .init(
                    "Take files with you",
                    "Pack & Go creates a .petapack with the map and attachments. Select linked files to include. Reconnect the rest at the destination. Select password protection separately for the pack."
                ),
            ],
            keys: [
                .init("⇧⌘I", "Import a map or collection"), .init("⌃⌘I", "Import another format"),
                .init("⌃⌘E", "Export a copy"),
            ],
            related: ["print", "office", "password"], tags: "imx imtx legacy convert compatibility"),
        HelpTopic(
            "office", .files, "Office documents", "doc.richtext",
            "Choose File → Export a Copy to turn a map into a document, worksheet or presentation.",
            [
                .init(
                    "Write a report",
                    "Choose Word or OpenDocument Text. Use headings for the hierarchy, include notes for explanation and add an overview for context. Prepare a Word file for import by using heading levels and keeping details in the paragraphs below."
                ),
                .init(
                    "Review project data",
                    "Choose Excel or OpenDocument Spreadsheet. Use the options for indents, tasks, spacing and totals. Check units before comparing costs. The Project Management view also provides a CSV export."
                ),
                .init(
                    "Prepare slides",
                    "Choose PowerPoint or OpenDocument Presentation. Use an outline for editable points, or a saved presentation for framed pictures. Check the export preview for timing and sound limitations. For recorded playback, use movie export."
                ),
                .init(
                    "Check the copy",
                    "Older binary formats have additional limits on text, styling and embedded objects. Open the exported file in the intended app to check the result before sharing. Microsoft Office interoperability is unverified."
                ),
            ], related: ["exchange", "project", "presentation"], tags: "doc docx xls xlsx ppt pptx odt ods odp"),
        HelpTopic(
            "print", .files, "Print and publish", "printer",
            "Save a PDF, print a poster or create a picture or offline web page.",
            [
                .init(
                    "Plan the pages",
                    "Choose File → Print. Select what to print. Set paper, margins, scale, captions and page range. For a large drawing, spread it across a grid and check each page in the preview. Try handouts for slides."
                ),
                .init(
                    "Save or send to the printer",
                    "Save a PDF or review the Mac print panel and choose the printer there. Quick Print uses the last layout in this window and still opens the print panel."
                ),
                .init(
                    "Make a picture",
                    "Choose Export a Copy. Set the view, range and size. Use PNG for detailed text, JPEG for a photographic background or PDF for a scalable page. Flat diagrams also support SVG and compressed SVG."
                ),
                .init(
                    "Publish locally",
                    "Choose a web export for interactive reading. External links start disabled. Review what you’re including before you hand the file to anyone. An ordinary export from an unlocked document can be readable without its password."
                ),
            ], keys: [.init("⌘P", "Print"), .init("⌃⌘P", "Quick Print")],
            related: ["exchange", "presentation", "password"], tags: "poster png jpeg jpg html svgz size margins"),
        HelpTopic(
            "history", .files, "Save and recover", "clock.arrow.circlepath",
            "Save a native .petaminda package with Command-S. macOS handles autosave and document versions.",
            [
                .init(
                    "Keep a separate copy",
                    "Use File → Duplicate to branch off from the open document. When saving an imported map, choose a new name. Move or rename the complete .petaminda package as one item."
                ),
                .init(
                    "Use an earlier preview",
                    "PetaMinda 0.2 reads maps from the first preview. After an edit, saving or autosaving upgrades the map to version 2. Earlier previews can’t read that version. Duplicate a map in Finder before editing if you still use the first preview."
                ),
                .init(
                    "Look at a saved version",
                    "Choose File → Saved Versions in a saved map. Select Latest on Disk or an earlier local version and click Open Copy. The original stays open. A protected version requires its password. To restore in place, review the Mac options in File → Revert To."
                ),
                .init(
                    "If nothing earlier appears",
                    "macOS controls which versions are available. Recently created maps or files on some volumes may have no earlier versions. Keep separate backups of important work."
                ),
                .init(
                    "Manage recent documents",
                    "Choose File → Recent Maps to search by name or folder. Select a row and open it or remove it from Recents. Clear Menu clears the entire list, including filtered entries. Removing an entry leaves the file on disk."
                ),
            ], related: ["password", "exchange", "settings"],
            tags: "save as backup restore recent list undo recover autosave"),
        HelpTopic(
            "password", .files, "Protect a document", "lock",
            "Use a password for a native map or travel pack. Store the password safely. PetaMinda has no password recovery service.",
            [
                .init(
                    "Set protection",
                    "Choose File → Set Password. Enter and confirm the password, then save the document. The protected package contains encrypted data and omits the normal thumbnail."
                ),
                .init(
                    "Leave the Mac",
                    "Save and choose File → Lock Map. Locking clears the undo history. Enter the password to resume editing. To change or remove protection choose Change Password, provide the current password and save again."
                ),
                .init(
                    "Review other copies",
                    "File names, earlier versions, original imports, ordinary exports, printed pages, linked files and copied text can remain readable. Set protection separately when creating a travel pack. Protect backups and choose a neutral name for sensitive files."
                ),
            ], related: ["history", "links", "library"], tags: "secure encrypted locked lost forgot passphrase"),
    ]

    static let support: [HelpTopic] = [
        HelpTopic(
            "access", .support, "Accessibility", "accessibility",
            "Use the outline, inspector and keyboard commands to work without precise pointing.",
            [
                .init(
                    "Navigate by title",
                    "Open the outline for a list of ideas in tree order. Navigate rows and expand a parent to reach its children. Select an idea to work with it. Use Map → Select Ideas for parents, siblings, descendants and whole levels."
                ),
                .init(
                    "Edit by value",
                    "Show the inspector for text, position and appearance controls. Use Map → Structure to change the order of a branch. The Workspace menu reaches every view and switches panes without a drag."
                ),
                .init(
                    "Make details easier to see",
                    "Zoom into the current view. In Editor settings, turn on centering during keyboard navigation. Use a theme with clear text against its paper. Check contrast in the exported drawing. Add text for important information conveyed by color or images."
                ),
            ], related: ["keys", "settings", "themes"], tags: "keyboard access voiceover vision"),
        HelpTopic(
            "issues", .support, "Troubleshooting", "lifepreserver",
            "Start with the file, current selection and active workspace.",
            [
                .init(
                    "A file won’t open",
                    "Keep the original intact. Check its format, confirm you can open its folder and use the matching import command. A damaged package, very large file or unsupported variant can be rejected. Try an earlier copy from a backup."
                ),
                .init(
                    "I can’t see a branch",
                    "Close Find, leave focus and expand collapsed branches. Zoom to Fit. Use the outline to reach the idea. For a missing task check its schedule and whether it’s included in Project Management."
                ),
                .init(
                    "A command is dimmed",
                    "Finish the title or close the current sheet. Select the right kind and number of objects. For example, Connect Selected Ideas needs two ideas in Mind Map. To browse versions, first save a native document."
                ),
                .init(
                    "A folder or attachment is missing",
                    "Reselect the folder in Settings or reconnect the file in Links and Files. External references can change when files are moved. Use attached copies for materials that should travel together."
                ),
            ], related: ["history", "links", "exchange"], tags: "error broken disabled missing problem help"),
        HelpTopic(
            "credits", .support, "About and licenses", "info.circle",
            "PetaMinda is an independent, offline application by megatih and contributors. Copyright 2026.",
            [
                .init(
                    "Local operation",
                    "PetaMinda has no account, sync or analytics service. The app uses local files and macOS document controls. Choose local storage when you want work to stay on this Mac. System-managed folders may have their own sync settings."
                ),
                .init(
                    "Code and artwork",
                    "The source and documentation use GPL-3.0-only. Original examples and illustrations use CC BY-SA 4.0. Credit PetaMinda contributors, identify changes, link to the work and license, and use the same terms for adaptations."
                ),
                .init(
                    "Acknowledgments",
                    "ZIPFoundation is distributed under the MIT license. System symbols and fonts come from macOS. PetaMinda is unaffiliated with the publisher of iMindMap. Names used for compatibility belong to their respective owners. Your own files retain their original ownership."
                ),
                .init("Source", "github.com/megatih/PetaMinda"),
            ], related: ["library", "password", "exchange"],
            tags: "legal copyright privacy license licence open source notices"),
    ]
}
