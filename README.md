# PetaMinda

A native, offline mind mapping app for macOS. Start a map, press Shift-Command-B to add ideas, or open an IMX map as an editable copy. Work stays on your Mac.

**Source preview · 0.3.0 (build 3)**

Build 3 passed all 49 automated window scenarios on both the candidate and an independent source export. Five live checks were skipped on both runs, so personal release qualification remains open. See [what was verified](#what-was-verified) before relying on assistive technology, Japanese input, recording or a second display.

Draw branches and flowcharts, arrange ideas automatically, schedule tasks or turn a map into a narrated presentation. The editor has ten workspaces, split editing, 3D maps, movie export, rich notes, media, search and an offline guide. Start with one of [60 illustrated student maps](#inside-the-examples), five guided activities, 44 themes or a personal template.

The IMX and IMTX renderer has been checked against 60 English and Japanese maps. Local publishing, printing, IMX copies and optional password protection are included. Windows interoperability is unverified. Keep the originals of important files.

![Mind map comparing three routes after SPM](specs/Artwork/After-SPM.png)

*My path after SPM* compares three routes after Malaysia’s secondary school exams against one family budget. [Education map source](Packages/MindaKit/Sources/MindaExamples/Originals/learning.json) by PetaMinda contributors, [CC BY-SA 4.0](LICENSES/CC-BY-SA-4.0.txt).

[Build and run](#build-and-run) · [Try a map](#try-it) · [Examples](#inside-the-examples) · [Changes](CHANGELOG.md) · [Local files and privacy](SECURITY.md)

## Build and run

Use a Mac with macOS 27.3 or later and Xcode 27.3 with its command-line tools and the Metal Toolchain component. Open `PetaMinda.xcodeproj`, choose the PetaMinda scheme and My Mac, then run. You can also use Terminal from the project root.

```sh
./script/build_and_run.sh
```

The first build resolves the pinned ZIPFoundation package from GitHub. The app itself runs offline. The build scripts sign locally with no paid developer account or development team. There is no prebuilt or notarized download.

### Install and update a personal copy

To build a signed Release app in `build/Local`, run the following in Terminal from the project folder.

```sh
./script/install-local.sh
open "build/Local/PetaMinda.app"
```

Use `./script/install-local.sh "$HOME/Applications"` to choose your own Applications folder instead. The script verifies the app and stages it next to its destination. No administrator access is needed. Only run code from a source you trust. Keep the project and any local builds on your Mac.

To upgrade, save your work, quit the installed copy, update the source, then run the same command with the same destination. An update retains the previous app in a uniquely named `PetaMinda-….backup` folder. To restore it, quit the app, move the current copy aside, duplicate the backup in Finder and rename that duplicate to `PetaMinda.app`. Choose the copy you want to open. Check the version in **PetaMinda → About PetaMinda**.

**Before editing older maps**, duplicate any documents you still need to open with a version 1 reader. PetaMinda 0.2.0 and 0.3.0 both read versions 1 and 2. Saving or autosaving an edit writes version 2, including for protected maps and native maps in travel copies. Keep separate backups of your documents and personal library. The installer backs up only the program.

### What was verified

The [0.3.0 source preview](https://github.com/megatih/PetaMinda/commit/3e17b6795ee5bab59918a77e11eb056182f1b63b) was tested on Apple silicon running macOS 27.3.1. Both runs passed the build, document recovery, performance and disposable installation checks. All 60 English and Japanese reference maps met the visual thresholds at 1× and 2× after removing stored previews.

| Feature | Verified locally | Live check skipped |
| --- | --- | --- |
| Accessibility | Labels, control actions, focus and resizing across ten workspaces | VoiceOver speech and actions, Full Keyboard Access traversal |
| Japanese text | Marked text, conversion, cancellation and reopening native and IMX copies | Composition with the macOS Japanese input method |
| Audio | File import and playback | Recording with a microphone |
| Presentations | Playback and simulated output routing | Presenter and audience views on separate physical displays |

See the [qualification matrix](specs/qa/Qualification.md#final-evidence-matrix) and [measurements](specs/qa/Progress.md#final-candidate-and-independent-source-export). The [60 worked activities](specs/qa/Activities.md) cover the separate student collection included in the app.

## Try it

* Choose **Try This Map** to explore a short journey. Choose **New Mind Map** to begin with a central idea.
* Choose **Browse Examples…** or **File → Example Maps…**. Pick a field or a collection, then use **Filter Examples** to narrow the list by purpose, workspace or feature. Press Command-F to search the text and notes. Use the arrow keys to browse, Command-1 for actual size and Command-0 to fit. Press Return to open an editable copy.
* Choose **File → Import Map or Collection…** and select an IMX or IMTX file. Select a template to make a new copy. A map opens in a new native window.
* Double-click an idea or press Space to edit it. Return confirms your changes. Escape cancels.
* Save with Command-S. **File → Save All** saves all edited documents and asks for a destination for an untitled map. The new `.petaminda` package contains a versioned graph, the map's resources and a preview generated from the document. Imported files stay unchanged.

| On the canvas | Action |
| --- | --- |
| Shift-Command-B, Option-Tab, Return | Add a child, a box, or a sibling |
| Control-Tab, Control-Shift-Tab | Move keyboard focus out of a canvas, forward or backward |
| Shift-Return, Option-Command-Return | Insert a previous sibling or a new parent |
| Option-Return, Option-Shift-Return | Add a next or previous box sibling |
| Shift-Command-Return, Option-Shift-Command-Return | Insert an intermediate branch or boxed parent |
| Arrow keys, Shift-Arrows | Select a nearby idea or extend the selection |
| Option-Arrows, Shift-Option-Arrows | Nudge by one or ten points |
| Control-Shift-B, Escape | Start drawing branches or return to selection |
| Shift-Command-U, Shift-Command-R | Enclose a selection or connect two ideas |
| Command-D | Duplicate the selection with its descendants |
| Shift-Command-L | Arrange the map |
| Shift-Command-J | Browse original illustrations |
| Shift-click or Command-click | Extend or reduce a selection |
| Drag an idea | Move it with its descendants |
| Drag the background, two-finger scroll | Pan |
| Pinch, Command-Plus, Command-Minus | Zoom |
| Command-0, Command-1 | Fit the map or use actual size |
| Option-Command-O, Option-Command-I | Toggle the outline or inspector |
| Option-Command-N, Shift-Command-K | Write notes or manage links and attachments |
| Control-Command-K | Move the selected branch to a child map |
| Option-Command-6, 7, 8, 9 | Open icons, a sketch, a table or audio notes |
| Command-F, Option-Command-F | Find content or replace plain title text |
| Command-G, Shift-Command-G | Next or previous match |
| Command-Z, Shift-Command-Z | Undo or redo |

On the canvas, Tab also adds a child when full keyboard access is off. With keyboard navigation enabled, Tab and Shift-Tab move focus. To work without pointing, open the outline with Option-Command-O and the inspector with Option-Command-I. Use the Actions menu in VoiceOver to navigate, edit or expand ideas, edit tasks, or change slides. Available actions follow the active workspace and selection.

### Creating and reusing maps

* **Content → Illustrations…** lets you search 60 original pictures and place them on a map. Choose **New Central Idea** for another topic or **New Map** for a separate document. Each illustration has a description and credit. In the gallery choose **Credits in This Map**. When exporting a copy, choose **Credits…**. Copy the notices for the example text and illustrations you plan to share.
* **Map → Structure** can detach a branch as a central idea or floating text. Choose **Duplicate as Central Idea** to keep the branch too. **Arrange → Condense Map** and **Condense Selection** tighten the layout once, leaving your preferences intact.
* **File → Map Library…** (Shift-Command-N) offers five guided starts. Answer the prompts, check the preview, then edit the new map. Save templates, parts and images using the File menu. **Map → Insert from Library** adds saved parts and images to an existing map.
* Personal items live in the app’s local Application Support folder. Protected templates and parts require a password. Their names and descriptions remain visible. An item removed from the library stays in Trash until permanently deleted.
* Use **Format → Edit Styled Title…** to change just a word or phrase. Quick corrections retain the styling around the changed text. To make a shape translucent, edit **Fill Opacity (%)** in the inspector.
* With the Mind Map canvas focused, use **Format** to change the selected titles. Command-B, Command-I and Command-U toggle bold, italic and underline. Shift-Command-Period and Shift-Command-Comma change each text size by one point. **Restore Idea Appearance** returns selected ideas to the map design and keeps their positions.
* **Map → Themes…** (Control-Command-Y) previews colors, type, graphics and layout. Mix components, pick a scope and decide whether to arrange the map. Save custom choices and set a theme for new documents.
* Open **PetaMinda → Settings** for launch, blank-map, editor and proofing choices. **File → Recent Maps…** searches the Mac’s recent list. **File → Saved Versions…** opens local snapshots of a saved native document as independent copies.
* Choose **Help → PetaMinda Help** for an offline guide to each workspace, a searchable shortcut list and complete license texts. Press Command-F in Help to find a topic.

### Working with a larger map

* Open **Map** for selection, visibility and structure commands. Drag an outline row onto another to move the branch underneath it. Use **Focus on Branch** to temporarily hide unrelated work.
* Choose **Draw → Trace Branch** and drag from an idea. Type the new title, then press Return. Choose **Edit Points** to move the tip, caption or bends. Click a relationship or the edge of a boundary for its inspector.
* Choose **Draw → Show Shape Palette** to place flowchart shapes, central ideas or floating text. Click or drag a shape to the map. The same symbols are available under **Draw → Flowchart**. Choose **Draw Relationship** and drag between symbols. Adjust the path and end markers in the inspector.
* Select branches and choose **Draw → Branch Artwork…** to preview and apply one of 17 decorative strokes. Choose **Regular** to remove it.
* Pin ideas through **Map → Pins**. Use **Arrange** for spacing, automatic layout, alignment, grid and overview controls. Pin ideas before running layout to keep their positions. Layout is manual by default. The document remembers snap settings. The window owns focus, grid visibility and the overview.

### More ways to work

* Open **Workspace** or the workspace picker in the toolbar. Control-Command-1 through 6 switch between Mind Map, Brainstorm, Bubble Web, Bubble Groups, Organisational Chart and Radial Map.
* Split side by side with Control-Command-Backslash. Add Shift to stack the panes instead. Each pane keeps its own zoom. Use **Switch Panes** to change keyboard focus. Close a pane with its × button.
* On the brainstorming board, use Card, Group or List to capture a new idea. Use the inspector to change card type, size, colors and text. Drag cards or web bubbles to move them. Option-drag onto a new parent to change the hierarchy.
* In Bubble Web, Bubble Groups and Radial Map, use Left or Right for a parent or child, Up or Down for a sibling. Choose **Focus Here** in the context menu to isolate a subtree. Escape restores the full view.
* In Bubble Groups and Organisational Chart, drag onto another idea to change its parent. Open the inspector on a manager to add a subtitle or arrange reports. Use **Connect Ideas** for a dotted relationship that leaves reporting lines intact.
* In Radial Map, drag a sector onto a sibling to change order, or drag the handle to change its share of the ring. For small sectors, use the outline and the importance control.

### Planning a project

* Use **Control-Command-T** to schedule an idea or open its task details. Set its dates, progress, priority, assignee, notes, resources and predecessors. Select **Content → Show on Map → Tasks** to change badge visibility independently.
* Choose **Content → Show on Map → Task Badges** to show all tasks, just Time Map tasks or no task badges. In Task Details, include a task in Time Map and Project Management independently. Turning off a view retains the task and its links.
* Open **Time Map** with Control-Command-7. Add a swimlane, then add tasks or milestones below it. Drag a bar or diamond to move it, or drag a bar’s ends to resize. Option-drag for one-second precision. Escape cancels a drag. Option-Left or Right shifts by one day. Add Shift to move by one hour.
* Use **Project Management** with Control-Command-8. Scroll the table horizontally or drag the divider. Double-click an editable cell to change its value. Dates use `YYYY-MM-DD HH:MM:SS`. Enter durations like `2d 3h 15m`. Press Space for full task details. Delete removes the schedule from a selected task and retains its idea.
* Open **Workspace → Planning** for chart visibility, columns, timeline settings and automatic scheduling. Dependencies are independent of parentage. Automatic scheduling shifts successors forward to meet constraints. Times follow the local project clock with 24-hour days, independent of time-zone changes.
* **Export** saves a PDF report, a chart or table image, or a CSV. The report and table show visible managed rows. Time Map shows visible scheduled work, including tasks omitted from Project Management. CSV includes all ideas and preserves full text. For a subset, use **Selection Only**. Cost entries remain in their original units and currencies.

### Presenting your work

* Choose **Presentation** with Control-Command-9. Review the suggested slides, select **Keep Slides** to save them or use **Presentation Options → Presentations** to start another show. Add a group of ideas, a subtree or an overview. Drag in the navigator to reorder.
* Drag a preview to adjust its framing. Use the inspector for timing, camera, notes and sound. Choose Mind Map or 3D Map for the deck, then override the view for individual slides. Add audio notes for narration or set a local soundtrack.
* Press Option-Command-P to present. The **Play** menu offers timing, rehearsal, presenter and audience displays and a continuous kiosk loop. Escape ends the show. Choose **Workspace → Export Presentation…** for a PNG, set of images, PDF or H.264 movie.

### Exploring in 3D

* Open **3D Map** with Control-Command-0. Drag the background to orbit, Option-drag to pan or pinch to zoom. Use Option-Arrows to turn, Home to reset the camera and Command-0 to fit. The zoom lock applies to zoom gestures and incremental zoom commands.
* Select an idea and choose the cube in the toolbar. Search 48 objects in six categories. Use **3D Options** for labels, pictures, relationships and ten skies. When graphics resources are limited, a simpler projection keeps navigation and editing available.
* Drag an idea to move it across the scene. Shift-drag to raise or lower it. These changes leave the flat map intact. Use the inspector for precise values. To reopen at a particular viewpoint, choose **3D Options → Opening View → Save Current Viewpoint**.

### Working with content

* Select an idea and open **Content**. Add a picture, comment or colored tag. Use the inspector to change image size, caption and rotation. Sketches and tables keep editable sources and a rendered image. Table arithmetic supports a subset of spreadsheet formulas.
* **Links and Files** lets you attach a copy or link to a local file. Attached copies travel inside the map. Choose the eye beside a supported file to preview it with Quick Look. Previews in the presenter’s link cues pause the show until you resume it. Linked files may need to be reconnected on another Mac. Opening a web or email address is an explicit action in an external app.
* Import an audio file or use **Record Audio Note…** to request microphone access. When recording is unavailable, importing still works.
* Use **Edit → Find** to search the entire map, including folded ideas. Choose Find Options for multiple rules, regular expressions, saved searches and filtering. Closing Find restores visibility. Replacing text in titles resets rich formatting on changed titles.
* To move part of a saved map into its own document, select a branch with children and choose **Content → Move Branch to Child Map…**. Choose a new filename. Both documents get links. Undo in the parent restores the branch and leaves the child file on disk.

The English interface supports Unicode map text. See the [font substitutions](specs/VisualFidelity.md) and [original icon equivalents](specs/MarkerTable.md). The editor supports a subset of legacy styling. Unsupported data can be retained for future work without becoming editable. Password-protected files from other applications are unsupported.

### Importing and sharing

* Choose **File → Import Other Format…** with Control-Command-I. Review the outline and limitations before creating a document. Read supported outlines from Word, OPML, indented text, FreeMind, MindManager, NovaMind and XMind files. The additional legacy adapters are experimental. Recognized fields and variants are listed in the [file exchange notes](specs/Exchange.md).
* Choose **File → Export a Copy…** with Control-Command-E. Check the preview and changes before selecting a destination. For iMindMap choose IMX or IMTX. The local round-trip tests cover editable copies of two collections and all 60 of their examples. Check attachments, notes, slide media and editable drawing sources before sharing. PetaMinda can reopen these through a supplementary archive member. Other readers can ignore it. Keep a fresh native copy before editing an export in another app. Prefer the native document for continued editing.
* Export a Word, Excel, PowerPoint or OpenDocument file to edit a report elsewhere. The Office formats were tested with local readers and LibreOffice. Microsoft Office interoperability remains unverified.
* For a drawing, choose the view, range and size. PNG, JPEG and PDF include timeline, task, presentation and 3D options. SVG and compressed SVG support the flat diagrams. For interactive reading, create an offline web page. External links are disabled by default.
* **Pack & Go** creates a portable .petapack with attachments. Select which linked files to embed. Remaining links can be reconnected on another Mac. Choose **Audio Notes** for numbered clips or Wave files.
* Use Command-P to print or save selected pages to PDF. Adjust paper, scale, margins, captions, poster grid and handouts in the preview. Control-Command-P reuses this window’s most recent layout and opens the Mac print panel.

### Protecting a file

Choose **File → Set Password…** and save. The protected .petaminda package has one encrypted file without an exposed preview. **File → Lock Map** clears the undo history and requires the password to return to editing. Use **Change Password…** to change or remove protection, then save. Pack & Go has its own password option. Opening a protected pack starts a protected editable copy.

Save the password somewhere safe. The app can’t recover it. Earlier versions, original imports, the filename, files outside the package, the clipboard and ordinary exports can remain readable. Locking an open window doesn’t erase those copies.

## Inside the examples

The [student collection](specs/Topics.md) has five English maps in each of 12 fields. In **File → Example Maps…**, select a map and choose **Try This** for an activity and a way to adapt it. Every map opens as a new document. Previously saved copies retain their own content and illustrations.

| What you want to do | Example | Try it in a copy |
| --- | --- | --- |
| Compare options | My path after SPM | In the worksheet, enter RM3,000 in aid for the foundation programme. Does it now fit the RM12,000 budget? |
| Brainstorm | A science roadshow for schools without labs | Group ideas in Brainstorm. Tag two experiments that would work without a lab. |
| Revise a book | Power and guilt in Macbeth | Follow the links in Bubble Web and present the scene that best supports your argument. |
| Outline a video | Finding a planet we cannot see | Sketch a fourth dip in the brightness graph, explore the 3D model and rehearse the explanation in Presentation. |
| Plan a project | Producing our school yearbook | Delay the photo team by three days in Project Management. Check which dates move in Time Map. |
| Run a meeting | AI in our assignments • student council meeting | Read the council’s comments in Bubble Groups. Add a case where you would expect a classmate to disclose AI help. |
| Plan your studies | Catching up after a missed school term | Move the second study block in Time Map. Check how much time remains for revision. |

Filter by **3D objects** or **Sectors** to explore spatial and radial examples. In the calculator rental worksheet, increase loans from 30 to 40 to test profit. Change cost or the fee to see the break-even count move. Use `=ROUNDUP(B2/B3,0)` for whole units. The table editor also understands MEDIAN, PRODUCT, SQRT, INT, ROUNDDOWN and anchored cell references.

The maps include 18 schedules, 18 presentations, 15 editable worksheets and three sketches. Sample dates, prices and teams are illustrative. All ten workspaces are represented across the collection.

Save a copy anywhere on your Mac. The example includes the original credit in its central note. The attribution for the example text remains available if you remove its illustration. When sharing an adapted example, describe your changes and keep the [original credit and license](NOTICE.md) with your copy. See the [topic sources](specs/Topics.md), [illustrations](specs/Artwork.md) and [map reviews](specs/qa/Examples.md).

## Development

```sh
./script/verify.sh --package
./script/verify.sh
./script/verify.sh --ui
```

Use Python 3.9 or later for the verification scripts. The first command checks the local documentation, example records, license texts and approved artwork, tests the Swift package and enforces the coverage limits. The second also builds Debug and Release, runs app tests and checks local signing and sandbox entitlements. The third includes GUI tests and needs an unlocked Mac with Xcode automation available. It runs the hosted tests with both galleries and then every window scenario in a separate runner. The UI tests use temporary, independently authored files. Logs and Xcode results stay under `build/`.

To measure drawing, editing, navigation and memory use, see the [benchmark guide](specs/qa/Performance.md). The [release contract](specs/Release.md) describes the accessibility checks. The benchmark guide also covers [preparing for translations](specs/qa/Performance.md#preparing-for-translations).

### Review the student collection offline

On a Metal-capable Mac, choose an unused output folder and run these commands from the project root. Keep the generated files together. Open `Review.html` in a browser to filter examples, inspect full-size maps and compare workspace previews with the branch outlines.

```sh
mkdir -p build
swift run --package-path Packages/MindaKit -c release minda-check --examples build/examples
python3 script/example_review.py build/examples
open build/examples/Review.html
```

The folder includes native documents, an **Editable Maps.zip** archive, print PDFs, illustrations, local IMX copies and previews made by reopening those copies in PetaMinda. The [verification ledger](specs/qa/Examples.md) lists each map’s activity and measurements. See the [worked examples](specs/qa/Activities.md) for changed inputs and results. The generated review stays outside the app and repository.

### Repeat the release checks

After `script/verify.sh`, these checks run independently of a Windows installation. Use a full Git clone for the historical readers and writers.

```sh
script/build_and_run.sh --verify
python3 script/test-install.py build/Derived/Build/Products/Release/PetaMinda.app --launch
python3 script/check-versions.py
```

The first command launches a Debug build with a fresh library, checks its process and closes that test copy. The second uses temporary directories to exercise installation, replacement, backup recovery and failed writes. It closes its own test app. Omit `--launch` to skip the open-app check. Supply `--previous path/to/PetaMinda.app` to try a different signed build as the starting point. The last check builds readers and writers from 11 public source revisions. It creates synthetic maps and confirms that previous readers reject upgraded copies. Keep a few gigabytes of scratch space available during this check.

Read the [roadmap](specs/Roadmap.md), [offline workflow index](specs/Features.md), [quality gates](specs/Quality.md), [test ledger](specs/qa/Progress.md) and [contribution guide](CONTRIBUTING.md). No Windows installation or proprietary test corpus is needed to build, run or test the published sources.

## License

PetaMinda is an independent project. Code and documentation are [GPL-3.0-only](LICENSE). Original examples and artwork are [CC BY-SA 4.0](LICENSES/CC-BY-SA-4.0.txt). See [credits and third-party notices](NOTICE.md).
