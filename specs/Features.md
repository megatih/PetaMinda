# Offline workflow index

Use this index to find a command or to trace a change to its checks. The [release contract](Release.md) describes how the inventory was reviewed. See the [test ledger](qa/Progress.md) for results and the [file specifications](Exchange.md) for accepted records and conversion limits. Windows behavior and interoperability remain unverified. This is a functional comparison with the supplied installation based on static evidence and local files.

## Reading the tables

* **A** counts action candidates in the desktop inventory. **K** counts saved shortcut entries. A shortcut can refer to a menu item indirectly. Each record has exactly one primary workflow. Equivalent entry points are grouped. Zero counts indicate features identified through document inspection, controls or product requirements.
* Of 1,015 candidates, 800 map to 65 local workflows and 11 to two sets of system commands. 57 cover implementation details and 147 are outside scope. Of 101 shortcut entries, 96 map to local workflows and five to macOS commands. The independent interface uses Mac conventions. See Help in the app for its current shortcuts.
* **Local** and **system** describe how to reach a function. The checks cover representative behavior, including failure and cancellation where relevant. A menu entry can depend on selection, the active pane, the document type or the current edit. **Internal** and **excluded** are scope decisions with no test claim.
* **C**, **G**, **R**, **F** and **E** refer to [MindaKit test files](../Packages/MindaKit/Tests) in Core, Geometry, Render, Files and Examples respectively. **A** in the Checks column means [application tests](../PetaMindaTests). Append `Tests.swift` to the name after the dot. **X** names a [window scenario](../PetaMindaUITests/PetaMindaUITests.swift). Run `script/verify.sh --ui` to check the inventory, references and successful completions.

## Implementation and scope

| Group | A | K | Handling | Workflow | Where to try it and limits | Checks |
| --- | ---: | ---: | --- | --- | --- | --- |
| IN01 | 34 | 0 | internal | Abstract protocols, internal adapters and no-op hooks | No separate interface. Reviewed at the points where the editor calls them. | — |
| IN02 | 23 | 0 | internal | Presentation and editor plumbing with no separate user command | Reviewed with the commands they support. No standalone feature. | — |
| EX01 | 15 | 0 | excluded | Accounts, commercial entitlements and licensing | Independent local app. No sign-in, trial, licensing server or plan. | — |
| EX02 | 13 | 0 | excluded | Reporting services, host diagnostics, news, external help and online updates | Help ships in the app. No update client, usage reporting or news service. | — |
| EX03 | 86 | 0 | excluded | Remote media, shared storage, cloud versions, users and publishing | Choose a local file. No synced storage or network library. | — |
| EX04 | 33 | 0 | excluded | Live application sync and third-party sending | Export a file for manual handoff. No remote publishing or live integration. | — |

## Documents, windows and navigation

| Group | A | K | Handling | Workflow | Where to try it and limits | Checks |
| --- | ---: | ---: | --- | --- | --- | --- |
| DC01 | 9 | 3 | local | New and Open. Edit local documents or open import copies. | File → New or Open. Use File → Import Map or Collection for a separate editable map. | A.Editor A.DocumentHost X.starterMap X.exchangeAndSave A.PetaMinda C.Version F.Format C.Graph C.Edit A.InitialScene A.HistoryStorage |
| DC02 | 6 | 4 | local | Save, save all, save copies, close, temporary recovery and autosave | File → Save All or Duplicate. Native documents use macOS autosave. | A.Document A.History A.DocumentHost X.independentWindows X.saveAllMaps F.Package |
| DC03 | 2 | 0 | local | Add a password, change, lock and reopen a document, remove protection | File → Set Password. Protection covers native files and portable packages. It cannot unlock foreign files. | F.Protection A.SecureDocument X.protectMap |
| DC04 | 10 | 2 | local | Transactional undo and redo focused on the current document and view | Edit → Undo or Redo. A gesture or a confirmed change is one step. | A.EditingHistory A.PresentationEditor A.Planning X.structureCommands |
| DC05 | 2 | 0 | local | Manage recent entries and saved versions | File → Recent Maps or Saved Versions. Availability depends on macOS version history. | A.History A.Preference X.versionCopy |
| DC06 | 7 | 4 | system | Cycle, minimize, full screen, show or hide toolbar, quit | Window, View and PetaMinda menus. macOS manages standard window lifecycle. | A.DocumentHost X.independentWindows |
| DC07 | 4 | 1 | system | Preferences and About | PetaMinda → Settings or About. The guide includes local credits. | A.Preference X.preferences |
| DC08 | 5 | 1 | local | Getting started, command reference and local help search | Help → PetaMinda Help. Search for a task, key or workspace. | A.Help X.offlineHelp A.CanvasAccess A.Appearance X.accessibility |
| DC09 | 24 | 0 | local | Inspector, diagram controls and optional badges | View → Toggle Inspector. Content → Show on Map. Draw → Show Shape Palette. | A.ContentSession A.Preference R.DetailDrawing A.Planning A.ShapePalette X.taskBadges X.insertPalette |
| DC10 | 13 | 4 | local | Pan, fit, percentages, center and overview | View → Zoom to Fit. Use Arrange for the overview and the canvas to pan. | A.Editor A.ArrangementSession X.arrangeAndDiagram A.CanvasPaint R.CameraPage R.Repaint |
| DC11 | 2 | 0 | local | Change workspaces, arrange panes, focus and follow selections | Workspace → Split Side by Side, Split Above and Below or Switch Panes. | A.Workspace A.WorkspaceCanvas X.pairedWorkspaces |

## Hierarchy and layout

| Group | A | K | Handling | Workflow | Where to try it and limits | Checks |
| --- | ---: | ---: | --- | --- | --- | --- |
| TR01 | 16 | 16 | local | Create and edit centers, branches, siblings and intermediate ideas with or without boxes | Select an idea in Mind Map and use Map → Insert, Tab or Return. | C.Hierarchy A.Structure A.Editor X.structureCommands X.keyboardBranches |
| TR02 | 5 | 3 | local | Remove, keep children, adopt and promote | Map → Structure → Delete and Keep Children or Move Under Last Selected Idea. | C.Hierarchy A.Structure X.structureCommands |
| TR03 | 16 | 1 | local | Convert, detach, reattach, add centers and floating text | Map → Structure. Select a destination last to join two trees. | C.Hierarchy C.Fragment A.Structure X.keyboardBranches |
| TR04 | 11 | 4 | local | Cut, copy, paste, duplicate and paste special with independent assets | Edit → Copy Without Descendants or Paste Special. Choose a style, outline or separate map. | C.Fragment A.Structure X.branchTransfer A.Fill |
| TR05 | 16 | 4 | local | Drag, swap, reparent, reorder and change layers | Drag in the map or outline. Use Map → Structure and Arrange for keyboard equivalents. | A.Structure A.ArrangementSession X.branchTransfer |
| TR06 | 47 | 19 | local | Navigate, extend, invert, select relatives, levels and enclosed annotations | Map → Select Ideas. Choose Branch, Boundaries and Relationships to include attached drawings. | C.Scope A.Structure X.structureCommands A.DrawingSession |
| TR07 | 34 | 15 | local | Expand to level, collapse, hide and restore, focus and leave focus | Map → Visibility. Show Through Level accepts levels 1 through 9. | C.Scope A.Structure X.structureCommands A.BranchFormat |
| TR08 | 8 | 2 | local | Pin and unpin selection, with lineage, subtree or whole map | Map → Pins. Layout respects pinned positions. | C.Scope G.Arrangement A.ArrangementSession |
| TR09 | 25 | 1 | local | Arrange a selection or whole map. Adjust spacing, density and organic bends. | Arrange → Layout Options, then Arrange Map or Arrange Selected Subtrees. | G.Arrangement R.ThemeLayout A.ArrangementSession R.RichCurve X.keyboardBranches |
| TR10 | 5 | 0 | local | Align, distribute, nudge, grid and snap | Arrange → Align and Distribute. Toggle the grid independently of snapping. | C.Flow A.ArrangementSession X.arrangeAndDiagram |

## Drawing and styling

| Group | A | K | Handling | Workflow | Where to try it and limits | Checks |
| --- | ---: | ---: | --- | --- | --- | --- |
| DR01 | 13 | 0 | local | Draw tapered, freehand and boxed branches. Reshape or reset bends and label offsets. | Draw in Mind Map. Use Edit Points or the inspector for adjustments. | G.DrawingGeometry A.DrawingSession X.drawingTools G.Curve |
| DR02 | 19 | 0 | local | Relationships including elbow and curved routes, end symbols, widths, pattern and direction | Draw → Connect Selected Ideas or Draw Relationship. Edit Annotation changes the route and ends. | C.Annotation G.Relationship A.DrawingSession X.drawingTools G.Route F.RouteTransfer |
| DR03 | 6 | 1 | local | Boundaries with editable membership, padding, shapes and colors | Draw → Add Boundary. Edit the perimeter in the inspector. | C.Annotation R.AnnotationPainting A.DrawingSession |
| DR04 | 24 | 0 | local | Eleven flowchart symbols, connectors and changes of type | Draw → Flowchart. Select shapes to change them in the inspector. | C.Flow R.FlowDrawing A.ArrangementSession X.arrangeAndDiagram |
| DR05 | 18 | 0 | local | Box contours including star, burst, callout, cloud and wave | Map → Structure → Convert to Box. Choose a contour and fill in the inspector. | R.Decoration A.DrawingSession A.Fill R.ShapeFill F.ShapeFill X.formatTitles |
| DR06 | 32 | 6 | local | Type, color, size, alignment, emphasis, opacity, reset and label formatting | Format → Edit Styled Title. Use the inspector for whole-idea properties. | R.StyledDrawing A.Design X.themeChooser C.Rename C.Restore R.RichCurve G.GuidedClearance A.FormatTitle A.StyledTitle X.formatTitles X.styledTitle R.ColorGlyph |
| DR07 | 3 | 0 | local | Decorative branch strokes | Draw → Branch Artwork. Choose among 18 finishes including Regular. | A.BranchFormat X.branchArtwork R.BranchPainting F.BranchFinish |
| DR08 | 8 | 0 | local | Canvas background color, file and reset | Content → Map Background. A theme can also set the canvas color. | A.PictureSession R.PictureEditing X.visualContent |
| DR09 | 1 | 0 | local | Place and drag from a palette, canvas tools and insertion menus | Draw → Show Shape Palette. Click or drag a sample onto the map. | A.DrawingSession A.ArrangementSession X.drawingTools A.ShapePalette X.insertPalette |

## Content

| Group | A | K | Handling | Workflow | Where to try it and limits | Checks |
| --- | ---: | ---: | --- | --- | --- | --- |
| CT01 | 3 | 1 | local | Formatted notes, search and attachments in content panels | Content → Notes or Links and Files. Search using Edit → Find. | C.Content A.ContentSession X.ideaContent |
| CT02 | 6 | 1 | local | Insert, review, remove and navigate dated local comments | Content → Comments. Next Comment and Previous Comment move between ideas. | C.Content A.ContentSession X.ideaContent |
| CT03 | 22 | 1 | local | File, web and mail destinations, relinking, preview and explicit opening | Content → Links and Files. A user chooses when to preview or open in another app. No automatic requests. | C.Content A.ContentSession X.ideaContent A.Preview |
| CT04 | 4 | 0 | local | Audio notes, recording, local import, play and delete | Content → Audio Notes or Record Audio Note. Capture needs microphone permission. Device capture remains unverified. | A.Audio X.audioImport A.Preview A.Movie X.ideaContent |
| CT05 | 10 | 0 | local | Insert, rotate, position, edit or replace floating and attached pictures and central art | Content → Illustrations, Attach Picture, Insert Floating Picture or Idea Artwork. Adjust a selection in the inspector. | C.Picture R.PictureEditing A.PictureSession X.visualContent C.ArtworkCredit A.IllustrationShelf E.Illustration F.Library X.illustrations C.PictureDescription G.PicturePlacement R.Sampling X.libraryMenus |
| CT06 | 4 | 0 | local | Markers, emoji, sizes, groups, tags and custom pictures | Content → Icon Library or Tags. Built-in symbols are independent drawings. | R.Marker A.ContentSession X.visualContent |
| CT07 | 27 | 0 | local | Sketch, select, shape, spray, erase, brush, type, fill, recolor, undo and cancel | Content → New Sketch. Select the picture to reopen the sketch editor. | C.Sketch R.SketchRendering A.SketchSession X.sketchEditing |
| CT08 | 11 | 3 | local | Search, replace, clear, filter, next and previous, spell-check | Edit → Find and Check Spelling in Titles. Search results and filters share the active map. | C.Search A.FindSession X.findAndFilter |
| CT09 | 1 | 0 | local | Linked child maps | Content → Move Branch to Child Map in a saved document. Choose a separate local file. | C.ChildMap A.ChildMapSession X.linkedChild |
| CT10 | 0 | 0 | local | Tables with typed cells, formulas and workbook embedding | Content → New Table. Existing workbook attachments can be saved independently. Formula support is bounded. | C.Table R.TableRendering A.TableSession X.tableEditing |

## Libraries and original examples

| Group | A | K | Handling | Workflow | Where to try it and limits | Checks |
| --- | ---: | ---: | --- | --- | --- | --- |
| LB01 | 36 | 0 | local | Styles and themes. Design, choose or import palettes, graphic rules, fonts and layout. | Map → Themes. Use the editor to make a reusable local design. | C.Design F.ThemeFile A.Design X.themeChooser |
| LB02 | 8 | 0 | local | Read and save templates, parts, reusable pictures and categories | File → Map Library. Choose Save as Template, Save Map Part or Save Image to Library. | F.Library A.LibrarySession X.personalLibrary X.protectedTemplate |
| LB03 | 2 | 0 | local | Guided map creation, saved answers and cancellation | File → Guided Map. Complete the prompts to create an editable document. | F.GuidedMap A.LibrarySession X.guidedMap |
| LB04 | 0 | 0 | local | English example library, original artwork, previews, local editing and independent copies | File → Example Maps. Combine field and search with purpose, workspace and feature filters. Preview the map, choose Try This and open an independent copy. | E.Activity E.Catalog E.ExampleLayout E.Illustration A.ExampleBrowser X.exampleBrowser X.gallerySequence |

## Additional diagrams

| Group | A | K | Handling | Workflow | Where to try it and limits | Checks |
| --- | ---: | ---: | --- | --- | --- | --- |
| VW01 | 11 | 0 | local | Bubble Groups. Auto-expand, collapse, fit text and images, edit and arrange. | Workspace → Bubble Groups. Use its options and the inspector. | C.Diagram G.DiagramLayout A.Workspace X.pairedWorkspaces |
| VW02 | 23 | 2 | local | Organisational Chart. Reports, titles and subtitles, hierarchy direction, links, movement and editing. | Workspace → Organisational Chart. Use Add Report and Edit Role and Layout. | C.Diagram G.DiagramLayout A.Workspace X.pairedWorkspaces |
| VW03 | 11 | 0 | local | Radial Map. Sector geometry, drill down, zoom, edit, importance and reset. | Workspace → Radial Map. Change importance and focus in Radial Map Options. | G.DiagramLayout R.DiagramDrawing A.Workspace X.pairedWorkspaces |
| VW04 | 54 | 0 | local | Brainstorm. Capture, convert, group, swap, condense, set styles and backgrounds, draw and connect. | Workspace → Brainstorm. Type to start, then use Brainstorm Options to organize and connect cards. | C.Diagram G.DiagramLayout A.WorkspaceCanvas X.pairedWorkspaces A.Capture A.Workspace X.captureAndConnect |
| VW05 | 19 | 0 | local | Bubble Web. Rapid entry, centering, navigation, ancestor path, background, lines and images. | Workspace → Bubble Web. Capture an idea, move by position or draw a connection. | G.DiagramLayout A.WorkspaceCanvas X.pairedWorkspaces A.Capture A.Workspace X.captureAndConnect |

## Scheduling

| Group | A | K | Handling | Workflow | Where to try it and limits | Checks |
| --- | ---: | ---: | --- | --- | --- | --- |
| PL01 | 2 | 1 | local | Task inspector, dates, progress, priorities, assignments and dependencies | Content → Task Details. Schedule the selected idea. | C.Schedule F.PlanImport A.Planning X.timeAndProject |
| PL02 | 32 | 0 | local | Time Map. Swimlanes, tasks, milestones, statuses, settings, links, hints, drag and zoom. | Workspace → Time Map. Edit a bar or use Planning settings. | G.ScheduleLayout R.ScheduleDrawing A.PlanningCanvas X.timeAndProject |
| PL03 | 2 | 0 | local | Project Management. Task list, chart, accompanying map, dependencies and schedule changes. | Workspace → Project Management. Edit a table cell or drag in the chart. | C.Schedule G.ScheduleLayout A.Planning X.timeAndProject |
| PL04 | 3 | 0 | local | Export chart and table graphics, spreadsheet data and project report | Export in a planning workspace. Choose the PDF report, a chart, a table or CSV data. | F.ScheduleReport A.Planning X.timeAndProject |
| PL05 | 1 | 0 | local | Time Map membership, visible task badges, saving and copy warnings | Content → Task Details and Content → Show on Map → Task Badges. | G.TimelineInclusion R.TimelineBadge A.Planning X.taskBadges |

## Presentations and 3D

| Group | A | K | Handling | Workflow | Where to try it and limits | Checks |
| --- | ---: | ---: | --- | --- | --- | --- |
| PR01 | 19 | 0 | local | Create and manage decks, templates, defaults and presentation mode | Workspace → Presentation. Keep suggested slides or edit a sequence. | C.Presentation F.PresentationFile A.PresentationEditor X.presentationEditing A.SlideSource X.chooseSlideIdeas |
| PR02 | 41 | 0 | local | Build and preview slides. Complete, group, select, move, jump, delete, reorder and zoom. | Presentation Options → Add Slides → Choose on Map. Use the strip to select and reorder. | C.Presentation G.PresentationGeometry A.PresentationEditor X.presentationEditing A.SlideSource X.chooseSlideIdeas |
| PR03 | 14 | 0 | local | Branding, notes, visibility, cameras, transitions, backdrop and traversal | Presentation Options → Slide Inspector. Change the slide and deck settings. | C.Presentation R.SlideDrawing A.PresentationEditor X.presentationEditing G.SlideCamera R.Presentation |
| PR04 | 18 | 0 | local | Playback, kiosk, timing, speed, dual screens, controls and presenter outline | Use Play in Presentation. Second-screen routing is simulated in tests. Physical display switching remains unverified. | C.Playback A.Stage X.presentationPlayback |
| PR05 | 6 | 0 | local | Soundtrack, multiple notes, narration order, link cues and explicit actions | Select media in the inspector. Presenter cues require an explicit action to open a destination. | C.Playback A.Stage A.Movie X.presentationPlayback A.Preview |
| PR06 | 2 | 0 | local | Local movie and presentation copies | Workspace → Export Presentation. Movies use local media and the Mac encoder. | A.Movie A.Export X.exportMovie |
| PR07 | 2 | 0 | local | 3D Map. Models, sky, rotation, zoom lock, snapping, camera, keyboard, drag, object library and local display quality. | Workspace → 3D Map and 3D Options. Use Settings for display quality. Models and skies are independent artwork. | C.SpatialModel R.MetalSpace R.SpaceDrawing A.SpatialEditor X.spatialMap A.SpatialCanvas A.Preference G.Projection R.SpatialMesh F.SpatialPackage |

## Local interchange and print

| Group | A | K | Handling | Workflow | Where to try it and limits | Checks |
| --- | ---: | ---: | --- | --- | --- | --- |
| IO01 | 7 | 0 | local | Map, outline, archive, earlier binary and word-processing imports | File → Import Other Format. Earlier formats support the records described in [Exchange](Exchange.md). Some have synthetic fixtures only. | F.ArchiveOutline F.LegacyOutline F.NovaArchive F.OutlineTransfer F.WordOutline X.importOutline F.LegacyMap F.OutlineDetail F.AudioCopy |
| IO02 | 0 | 0 | local | Open IMX and collections, edit, retain original, export map and catalog copies | File → Import Map or Collection and Export a Copy. Review conversion warnings before saving. | F.Import F.Exchange F.IMXExport F.IMXInk X.exportMap X.templateCopies R.FanLayout R.FontMetric R.LegacyArt R.Scene G.Sampling F.DecorationPackage F.RichLabel F.ContentImport |
| IO03 | 5 | 0 | local | Audio copies, OPML, Pack and Go, local web pages and protected packs | File → Export a Copy. Pack & Go can include selected linked files. | F.AudioCopy F.OutlineTransfer F.Travel F.WebPage X.travelCopy A.TravelWindow |
| IO04 | 6 | 0 | local | Legacy and modern office documents, spreadsheets, slide shows and OpenDocument copies | File → Export a Copy. Choose a local Office or OpenDocument format. See [conversion limits](Exchange.md). | F.OfficeDocument F.OfficeSlide F.Spreadsheet F.WordOutline F.ExcelBinary F.PowerPointBinary X.officeCopy F.BinaryTable F.CompoundWriter |
| IO05 | 5 | 0 | local | Raster, PDF and vector exports | File → Export a Copy. Choose a graphic and review scale or resolution. | F.GraphicFile R.VectorDrawing R.ArtworkOutput X.vectorCopy |
| IO06 | 3 | 1 | local | Preview, print, quick print, handouts, page settings and posters | File → Print or Quick Print. Preview and PDF output tested. Physical printing remains unverified. | G.PaperLayout R.Paper A.Print X.printPreview |
