# Verification ledger

## Baseline

The starting point is an Xcode template. Fresh headless Ghidra analysis found a 64-bit Windows launcher with 609 functions and Java VM initialization. The installed product identifies itself as 11.0.4. A read-only nested archive scan located 60 examples. The unmodified Xcode template built for testing and produced a valid locally signed Release on macOS 27.3.1 with Xcode 27.3, Swift 6.4.4 and Apple silicon. No original Windows runtime test was performed.

## M00 · Passed

On 30 December 2026, `script/verify.sh --ui` built Debug and Release, passed two package tests, one application test and one window automation test. Xcode result summaries confirmed both targets executed. The initially small core had 6/6 executable lines covered. Signature, sandbox, selected-file write and absence of a network entitlement passed. Local ad hoc signing causes Xcode to disable the hardened runtime. This build is for local development.

## M01 · Passed for inventory and static classification

Read-only Ghidra 12.2 inspections confirmed a JVM bootstrap in the native launcher and references to an embedded PNG preview in both Explorer handlers. The x64 handler reported two demangler diagnostics at the same address. The data type there is unresolved. The preview string and its referencing function were still identified. The initial function count refers to in-image functions. Counts including imported symbols differ.

A separate inventory hashed 571 installation files before and after extraction with no changes. It examined 72,307 archive members, then independently reread and verified 14,330 extracted resources. There are 30 documents each for the 5.1 and 6.0 models, 5,818 identified cells, 2,673 branches, 348 embedded resources and five map snippets. The two icon catalogs have 309 and 225 entries. The private register classifies 1,015 named action candidates and records 101 shortcut declarations. These are static leads. User visibility, dynamic handlers and offline coverage still need feature-level reconciliation.

## M02 · Engine and native window checks passed

`script/verify.sh --ui` passed 12 package tests, four app tests and one automated multiwindow scenario. LLVM reported 293/299 executable core lines and 93/95 file lines, 97.97% combined. The package tests include disk replacement, refusing a failed save, malformed contents, checksums and version rejection. A 10,000-idea chain indexed without recursive traversal. Application tests confirmed named undo, redo and snapshot replacement. The UI test renamed an idea, opened another document and returned to the first one. Native save-panel interaction remains to be checked with the editor. No rendering claims at this point.

## M03 · Passed for editable import

### Input and drawing

The release build of `minda-check` parsed 30 English and 30 Japanese maps from two IMTX archives. A separate inventory matched every map by language, relative file, version, identified cell count, branches, pictures, relationships and embedded resource count. The totals are 5,818 cells, 2,673 branches, 348 resources, 391 icon uses and six relationships. The CLI checked equality of graph and media, a Japanese title edit, native snapshot round trips, resolved embedded images, all visible hit regions and byte-identical rendered PNGs with and without each original preview. No Windows execution was involved.

### Interaction

The initial field editor lost focus immediately on both Space and double-click. Deferring a single focus change fixed it. Another application had registered an alternate type for IMX. The macOS file panel dimmed the file until the reader recognized the system's preferred declaration for that extension. Archive validation applies regardless of the declaration.

The four GUI scenarios have each passed in isolation. They exercise a new document and a second independent window, direct editing, outline navigation, inspector visibility, adding and canceling branches, undo and redo, opening the original rail sample, canceling an import, creating a copy from a collection, importing a Japanese map with a picture, editing a child, saving, closing and reopening a native package. The source archive remained byte-for-byte unchanged. A combined run lost contact with the application in two cases. The runner now enumerates each test using Xcode, launches each in its own session and requires the number of successful runs to match the list.

### Cumulative result

On 30 December 2026, `script/verify.sh --ui` passed Debug, Release, 21 package tests, eight application tests and all four enumerated UI scenarios in separate runs. Core coverage was 312/315 (99.05%), files 468/493 (94.93%) and geometry 269/272 (98.90%). The combined result was 1,049/1,080 (97.13%). The drawing module measured 415/433 lines (95.84%). Xcode's local signature, sandbox, selected-file read/write and zero network privileges passed. No project warnings were found. Xcode skips App Intents metadata generation because this app has no App Intents dependency.

The source audit checked the 76-file candidate and the 12-file Release application against 12,977 distinct private resource hashes, rejected legacy archive and executable formats and checked the selected source paths. Only original artwork, the dependency's resource bundle and compiled assets appear in Resources.

### Independent build and publication

The sanitized 76-file tree passed the same 33 tests with the same coverage in a new directory. The Release signature, sandbox and bundle audit passed there as well. A byte comparison confirmed the build left every selected source unchanged. The public history and author were audited independently of local project metadata. [M03 source](https://github.com/megatih/PetaMinda/commit/b9fab481cf3735333907371e6d469b516f208638) was published on 30 December 2026. The public branch contains no earlier private commits.

## M04 · Initial measurement, open

The first 60-map comparison produced a median foreground F1 of 0.8699 and RGB structural similarity of 0.8032. No map passed both release limits. The first review found differences in edge framing, text placement, wrapping, system typefaces, badges and shape styles. This is an engineering baseline. Visual acceptance remains outstanding and is independent of M03's structural gate.

### M04a–b · First visual comparisons

On 30 December the preview gained a two-pass camera, legacy framing, on-curve glyphs, Word and CJK line breaks, tapered strokes, rich style import, local picture offsets and original markers. One legacy connection omitted a relative-coordinate flag. Its absolute drawing had pushed most of the map off the comparison surface. The style now identifies the coordinate convention. Additional regression tests cover this case and eight-digit ARGB text colors.

The first full marker pass on 60 maps resolved all 391 occurrences and all embedded image keys with unchanged structure and identical intact and stripped outputs. Median foreground F1 reached 0.9727 and median RGB structural similarity reached 0.9072. Three maps passed both limits. The visual gate remains open.

### M04a–b · Second geometry and media review

On 30 December 2026 the 46 package tests passed. All 60 maps were again reconstructed independently of their embedded preview. The median foreground score reached 0.9935 (minimum 0.9509) and median structural similarity reached 0.9511 (minimum 0.8761). 31 maps passed both numerical limits. All 60 measured widths matched. The second dimension still differs by up to five pixels.

This pass corrected relative art anchors, legacy line clearances, profile selection, hidden branches, box contact, four-channel embedded JPEG interpretation, and mixed title sizes and colors. The four negative-control and identity metric tests passed. Dense captions, older typography, shape decoration and picture sampling need more work. The visual gate remains open.

## M04 · Passed for the reference collections

On 30 December 2026 on the baseline Mac, the Release build of `minda-check` regenerated 60 previews with and without stored thumbnails. Every stripped pair was identical. Independent counts matched all 5,818 cells, 2,673 branches, 348 embedded entries, six links and 391 icon placements. No unresolved icon or picture key remained. The five comparison tests passed, including rejection of missing details, movement and color changes.

| Full resolution, 60 maps | Minimum | Median | Required per map |
| --- | ---: | ---: | ---: |
| Foreground F1 at two pixels | 0.9623 | 0.9968 | 0.93 |
| RGB structural similarity | 0.9517 | 0.9699 | 0.95 |

All 60 passed both thresholds without realignment. Intrinsic previews generated without the target dimensions matched the comparison drawing in every shared pixel. 57 sizes were exact. Three differed by one blank row. All 60 pairs were checked at 440 and 250 points of thumbnail width, including blends and differences. The five revised pairs were inspected again. The remaining 55 drawings and their thumbnail variants were byte-identical to the reviewed versions. The private ledger includes individual results. No visible branch, artwork or label omission or new clipping was found.

These are close matches. System fonts differ in stroke, spacing and line breaks. The 95 catalog keys resolve to 93 original symbols. Several Japanese files enable additional symbols that their stored previews omit. The app honors the files. An overflowing Japanese center label fits within its artwork. The [profile and substitution rules](../VisualFidelity.md) and [marker table](../MarkerTable.md) apply to any document with those attributes.

`script/verify.sh --ui` passed 62 package tests, eight application tests, four isolated UI scenarios, Debug and Release builds, signature and entitlements. Executable lines covered were 360/363 core (99.17%), 483/489 geometry (98.77%), 666/693 files (96.10%) and 1,509/1,545 aggregate (97.67%). Render coverage was 1,882/1,945 (96.76%). An outdated cloud-bounds test was corrected to check the taller lobes against the path and the hit region. The 108 source files and 12 Release bundle files passed a scan against 12,977 private resource digests. No Windows runtime was used. The results concern these collections and this Mac.

## M05a · Hierarchy and clipboard checkpoint

A second independent rebuild of the published M04 tree passed the same 62 package, eight application and four UI tests. Public main matched the local source commit after the history and bundle audit.

On 30 December 2026 the first M05 checkpoint passed `script/verify.sh --ui` on the same Mac. Counts were 74 package tests, 13 app tests and five UI scenarios. Both configurations built and the signature and entitlements checks passed. Coverage was 944/966 core (97.72%), 483/489 geometry (98.77%), 655/682 files (96.04%), 2,082/2,137 aggregate (97.43%) and 1,882/1,945 rendering (96.76%).

Tests exercised parent and sibling insertion and cancellation, adopting descendants, moving, converting, swapping, focus, hidden state, selection scopes, pin propagation, private clipboard content and collisions, stale transfers, rejection of cycles and cross-window drags, multiple selections, save and reopen, undo and redo. The new UI scenario used a real menu and keyboard to insert a parent, focus, return, duplicate, undo and check both titles in the outline. A screen review led to higher-contrast focus controls and inherited color for inserted parents. The clipboard test uses an isolated pasteboard. Physical drag feedback, drawing and layout remain under review for M05.

### M05b · Drawing checkpoint

On the same Mac the package check passed 86 tests, with core at 1,127/1,149 (98.09%), geometry at 596/607 (98.19%), files at 655/682 (96.04%) and aggregate at 2,378/2,438 (97.54%). Rendering covered 2,082/2,162 (96.30%). All 60 reconstructed drawings were byte-identical to the M04 accepted comparison surfaces. The stripped, structural and numerical checks passed again. 16 app tests passed, including preview cancellation, handle adjustment, stale input, history and annotation persistence. A focused window test drew and labeled a branch, enclosed and labeled the group, deleted the boundary and undid deletion. Review found that the selection stroke passed through the boundary caption. The overlay now clips around the caption. Recheck it in the cumulative run.

## M05 · Passed in the development checkout

On 30 December 2026 the complete run of `script/verify.sh --ui` passed 96 package tests (26 core, 21 geometry, 15 files, 34 rendering), 23 app tests and eight isolated macOS window scenarios. This includes one parameterized app test with 42 independent edit, encode, decode, single undo and redo cases. Debug and Release built, local code signatures verified, and App Sandbox and user-selected read/write checks passed. The locally ad hoc signed development configuration allows debugging. There is no distribution binary.

| Executable lines | Count | Percentage |
| --- | ---: | ---: |
| Core | 1,211/1,233 | 98.22% |
| Geometry | 782/802 | 97.51% |
| Files | 655/682 | 96.04% |
| Aggregate | 2,648/2,717 | 97.46% |
| Rendering | 2,174/2,254 | 96.45% |

The layout pass included a 10,000-level graph, automatic placement under undo, visibility, pins, sizing, precision, alignment and grid behavior. Shape tests and a visual sheet covered eleven flow symbols, their labels and connectors. The initial overview obscured two end labels. Camera tests now keep the fitted map clear at three aspect ratios. The first real outline drop failed even though the model tests passed. A native outline subsequently passed drag, changed indentation, undo, redo, collapse and expansion. A placement correction made the new child legible after moving it under a sibling. A system automation prompt was visible above the test app during some captures. The tests still completed. Project code does not accept permission prompts.

The Release drawing executable rechecked both collections. All 60 passed structural, stripped-input, intrinsic gallery and comparison checks. All 60 full reference-size output files matched M04 byte for byte. The candidate sources and local bundle were checked against the private inventory. Test result storage now assigns each isolated UI run its own result path to avoid Xcode evicting earlier screenshots. The clean checkout checks this change before publication.

## M05 · Published

The independent checkout passed the same package, app, eight-window, Release and sandbox checks. All eight isolated results remained available. The revised overview and boundary screenshots showed clear labels. The final source audit checked 145 files and 184 historical path versions. GitHub main matched [0b310c8](https://github.com/megatih/PetaMinda/commit/0b310c83890360868bc8adf69460df54a1c0ed2b).

## M06a · Content checks

On 30 December 2026 the standalone package suite passed with the new content, interchange and indicator tests. Xcode passed 26 app tests including private bookmark resolution and loss, style conversions, Japanese RTF, undo, redo and empty notes. The focused ideaContent UI test formatted text, applied it, reopened and cancelled, added a web destination, chose the same temporary file twice through the system panel for an embedded copy and a linked file, and posted a comment. The 42.7-second run passed. Four dark appearance captures showed the sheet layouts, distinct attachment actions and unobstructed indicators. No destination was visited. The private collection contains no populated comments, notes or file links, so independent IMX fixtures cover these cases. Windows interoperability remains unverified.

## M06b · Pictures and tags

The package run for picture manipulation passed with 97.74% aggregate executable line coverage. A separate private corpus run passed all 60 documents, with unchanged minimum scores of 0.9623 (foreground F1) and 0.9517 (structural similarity). Xcode passed 28 app tests including rotation, clipboard, undo, resizing, corrupt data and spread of media across documents. The visualContent window test exposed a shortcut that did not open the library. Option-Command-6 subsequently passed search, adding a tree symbol, creating a tag and choosing artwork. Review showed that a caption could sit under its owner and a rotation control could cover the revised caption. Added regression checks for both. The final 28.3-second focused run showed a clear caption with a side handle, followed by deletion and undo.

The app now has a scoped bookmark entitlement for user-selected linked files. A local reference stores an opaque identifier in the graph. When opening a map on a different Mac use Reconnect to select the local copy. Embedded files travel with the document.

## M06c · Sketch and table checks

The package suite passed 119 tests (38 core, 22 geometry, 19 files, 40 rendering) at 97.79% aggregate coverage, with 32 passing app tests. The sketch window drew two marks with simulated pointer input. Applying and reopening showed both objects unchanged. Xcode’s default interruption monitor reported handling a system automation dialog by choosing Don’t Allow. No automation access was granted by project code. The separate table window entered a label, 12 and a formula. The displayed result was 48. Reopening showed the original expression. The app tests include independent history, stale revisions, malformed source and disk persistence.

The private calculation compared digests of independently transcribed sheets with the decoded worksheet names, every value and empty location. Both workbooks matched, including five zeroes and both empty companion sheets. The corpus checker edited a cell in a copy of each, re-rendered and reopened the native copy, and checked that the original workbook was still byte-identical. Unmodified maps passed all 60 reference comparisons again. Local table support is bounded to 16 sheets, 256 rows and 64 columns per sheet. The Excel adapter reads a subset of BIFF8 cell types. It preserves the original source. It does not execute imported code, recover general formula definitions or promise Excel formatting fidelity after an edit.

The audio input adapter requested no microphone access in testing. Three additional app tests used synthetic PCM and injected sources to check refusal, missing hardware, an interrupted session with and without a playable result, pause and resume, delayed permission after cancellation and persistence. A focused 22-second window run chose a three-second silent WAV through Open, verified Play, Pause and Remove, then dismissed the sheet. Live microphone capture remains unverified. Debug entitlements showed the microphone purpose and Xcode test runner exceptions. The Release gate explicitly excludes temporary exceptions.

## M06d · Search and linked maps

Search tests cover mixed languages, hidden and folded branches, title, note, tag, icon, picture, attachment, audio, address and comment fields. The state tests passed all four filter projections, invalid expression recovery, named searches, undo after replacement and an injected spelling correction after a composed character. The macOS text service supplies the active dictionary. The dictionary contents are not part of the test. The first interactive search test passed its key events, but the canvas drew over the search bar. Explicit clipping and a repeat visual review verified the fix.

Child map tests covered cancel, concurrent editing, same-file refusal, earlier and later failures, embedded data and connections crossing the cut. The first real save test exposed a shortcut conflict with Show Overview. The revised Control-Command-K test passed both save panels and verified the child’s central idea, return link, parent link and Undo. The build now checks 41 distinct literal menu shortcuts. Undo restores the parent and keeps the written child. Linked documents do not synchronize later edits automatically.

The private content inventory has 98 action candidates. Menu actions and lower-level model updates overlap. File links, notes, comments, audio, icons, images, tags, sketch operations, spelling, search and visibility have local workflows. Media playback uses AVFoundation or an explicit Quick Look action on an embedded copy. The general image browser and in-app help belong to M11. Online feedback, support and contact lookup are excluded. M08 adds schedule criteria. M10 checks interchange of authored content.

On 30 December 2026 the package run passed 42 core, 22 geometry, 19 files and 40 rendering tests. All 39 application tests passed. Release-mode corpus testing checked 5,818 graph elements, 2,673 branches, 348 embedded entries, 391 icon references and six relationships. All 60 renderings were byte-identical to M05. Minimum F1 remained 0.9623 and minimum structural similarity 0.9517. Both private workbook checks passed.

| Module | Lines | Coverage |
| --- | --- | --- |
| Model | 2,569/2,626 | 97.83% |
| Geometry | 819/839 | 97.62% |
| Files | 1,054/1,092 | 96.52% |
| Aggregate | 4,442/4,557 | 97.48% |
| Rendering | 2,583/2,680 | 96.38% |

### M06 cumulative candidate

The full `script/verify.sh --ui` run passed 15 isolated window tests plus Debug, Release, local signature and entitlement checks. Release has scoped bookmarks, microphone and user-selected file access, with no networking or temporary exceptions. Xcode again reported selecting Don’t Allow on a system automation dialog. The additional test of a second edit after a successful child save first hit an assertion in a test undo manager set to manual grouping. Detaching that test manager before simulating the other window fixed the fixture. The 39 app tests passed again, including the stale revision check after the write. Both documents retained the expected contents. Live recording and Windows operation remain unverified.

### M06 publication gate

Passed on 30 December 2026. A clean source snapshot also built in Debug and Release, passed 123 package tests and 39 app tests, verified local signing and passed the independent resource and privacy scan. Repeating the window tests on that snapshot stopped before enumeration while macOS was waiting for local authentication for Xcode automation. Those extra runs have no window result. The 15 passing window tests above ran against the main working tree. Only an extra app-test assertion and this report changed after that full run. The app tests passed again on both trees.

## M07 · Workspace candidate

30 December 2026 on the same Mac. Published the audited M06 source at [0423ce2](https://github.com/megatih/PetaMinda/commit/0423ce24477de503d70d22a3a5cef644d741e946). For M07 the private inventory has 119 candidate actions. View switching, capture, styling, editing, relationships, navigation, folding, reporting lines, weighting, pane switching and model notifications overlap. See [the workspace contract](../Workspaces.md).

The first chart trial produced very wide or narrow trees. Choosing row arrangements by area, aspect ratio and height reduced the observed range of chart width divided by height to 1.03–2.07, with a median of 1.57 on the comparison set. Geometry tests include 47 direct reports, line clearance, a 1,000-level tree, disjoint roots, nested group containment, web separation, sector angles, manual offsets and focused layouts. The first split test caught a keyboard focus change when rotating the divider. Two further tests exposed offscreen drafts when creating siblings of focused ideas and stale focus after switching back to a diagram. All three passed after repairs.

Reviewed six local SwiftUI window-content renders including light and dark appearances, both split directions and 650 by 425 points. Improved the compact fit and routed board links around unrelated cards. The new gutter clearance test covers regular and compact boards. Direct AppKit tests use a private window and call view methods without posting desktop events. They exercised keyboard entry, cancellation, pointer drag, context menus, multiple selection, editable text, accessibility labels, painting and both directions of shared selection. These checks are separate from the Xcode window suite.

The package suite passed 44 model, 29 geometry, 19 file and 43 render tests. The standalone Swift test harness passed 48 app logic and view tests. The package harness cannot test the built app’s identifier, which was checked separately on the signed bundle. The Xcode Debug test build succeeded and Release built and verified locally. The new check for a debugger entitlement failed on the first Release build. Turning off Xcode's base entitlement injection in Release removed it. The hardened runtime, scoped bookmarks, user-selected files, microphone and sandbox checks passed. The shortcut check now recognizes escaped backslashes and checked 49 literal assignments.

| Module | Lines | Coverage |
| --- | --- | --- |
| Model | 2,675/2,732 | 97.91% |
| Geometry | 1,455/1,511 | 96.29% |
| Files | 1,051/1,092 | 96.25% |
| Aggregate | 5,181/5,335 | 97.11% |
| Rendering | 3,001/3,111 | 96.46% |

Release-mode corpus tests produced 300 diagram renders, each with the same visible idea IDs as the corresponding imported graph. The reference collection provides thumbnails for Mind Map only. Each of the 60 main renders was byte-identical to M06. Minimum F1 was 0.9623 and minimum structural similarity 0.9517. Both private workbook checks passed. Windows interoperability remains unverified.

The cumulative Xcode test gate is open while the system test service waits for local authentication. No permission was granted by the project. Keep dependent publication pending.

### M07 recovery and visual follow-up

The first Xcode unit run hung before establishing a connection. The separate live window inspector also lost its session. After macOS stopped waiting on local authentication, `script/verify.sh --ui` in a clean snapshot passed all 135 package, 49 application and 16 isolated window tests, plus Debug, Release and signature checks. The new paired-window workflow edited an independent three-idea map, verified active focus and selection, checked Undo and Escape, rotated the split and visited all six workspaces. No interaction with the authorization prompt was made.

Review of the six screenshots found a partially covered control inside the radial center and excessive wrapping of a short group heading. Both failed a new geometric regression before correction. Moving the control inside its circle and measuring group headings before wrapping fixed the assertions. The additional rendering test passed in the 136-test package run. Model and file coverage remained unchanged. Formatted geometry coverage was 1,461/1,517 (96.31%), aggregate 5,187/5,341 (97.12%) and rendering 3,012/3,122 (96.48%).

### M07 publication gate

Passed on 30 December 2026. After the visual corrections the full working tree run of `script/verify.sh --ui` passed 136 package tests, 49 application tests and 16 window scenarios. Model coverage was 97.91%, geometry 96.31%, files 96.43%, aggregate 97.15% and rendering 96.48%. Both follow-up window captures showed the entire radial control and the unbroken group title. A fresh 229-file snapshot passed the package suite, Debug test build, Release build and signing checks. All 60 Release Mind Map images matched M06 byte for byte and the 300 derived diagrams passed identity checks. Private assets remain outside the product. The native views have no Windows runtime comparison.

### M08 implementation and independent validation

30 December 2026 on the same Mac. [M07 source](https://github.com/megatih/PetaMinda/commit/7c9519976eb7cb9622fa1c54022ec9521f26ed99) was published and confirmed on main. See [the scheduling contract](../Scheduling.md) for test scope. The private inventory has 43 planning action candidates covering schedule details, workspaces, editing, status, timing, links and reports, including overlapping controller and view operations.

* **M08a.** A fresh XML census found 2,732 task records on 2,694 distinct ideas. There were 38 repeated records on the edges of boxes. Both copies agreed on timing. The incoming copy left the description empty. The importer prefers the box, retains the original XML, and resolves a dependency through either ID. The independent check compared identifiers, dates, progress, priorities, descriptions, management flags and notes on all 60 files. Five tasks had positive duration and one reported progress. All records matched. Tests also cover the four constraint types, cycle refusal, rollback on overflow, 2,000 linked tasks, media-free native round trips, filtering, fragment remapping and child-map boundaries.
* **M08b.** Added Time Map and scheduling controls shared by all workspaces. Geometry tests check dates, leap day, movement, handles, simultaneous milestones on 1,200 tracks and dependency routes. Direct pointer tests verified movement, resize, Escape, editor opening and arrow navigation. Reviewed light and dark views, both split directions, an empty project, settings and task details. Narrow layouts exposed truncated captions and sparse date labels. Label widths now use Core Text measurements. The date ruler retains endpoints on small plots and distinguishes times on different days.
* **M08c.** The first Gantt alignment check failed by 28 points at the top. macOS overlays a table header on the first 28 points of scroll content. The corrected origin yielded exact centers at the top, after scrolling to a selected task, and after hiding and restoring the chart. Initial Xcode builds also caught missing explicit imports and a table query that needed a row element type. An actual menu accessibility query found a stack overflow caused by assigning the split view as its own delegate. A separate delegate fixed it. The repeated live window scenario passed after 29 seconds, including task entry, milestone creation, split selection, cancellation, Undo and Redo.
* **M08d.** Planning export tests cover field escaping and formula prefixes, selections, cancellation, output limits and pagination. An independent CSV reader and PDF tools checked 2,733 idea rows, 2,694 schedule assignments, 240 pages across 60 files and the headers of 120 PNG outputs. Inspected sample pages and both chart types. Removed duplicate summary text and redundant matching start and finish times. The Release CLI also produced 300 other workspace diagrams, 60 main images identical to M07 and two matching workbook comparisons. Minimum F1 0.9623 and minimum structural similarity 0.9517. Windows interoperability remains unverified.

### M08 publication gate

Passed on 30 December 2026. The final `script/verify.sh --ui` run passed 156 package tests (51 model, 34 geometry, 24 files and 47 rendering), 55 application tests, 17 isolated window scenarios and all 52 literal shortcut checks. Debug and Release built. Local signature, sandbox, runtime, debugger exclusion and scoped file and audio entitlement checks passed. A clean 257-file public snapshot passed the package suite and both builds including signing checks. Reviewed the final Xcode captures after shortening the overnight ruler labels and sizing the split to show whole initial columns.

| Module | Lines | Coverage |
| --- | --- | --- |
| Model | 3,108/3,186 | 97.55% |
| Geometry | 1,864/1,938 | 96.18% |
| Files | 1,179/1,228 | 96.01% |
| Aggregate | 6,151/6,352 | 96.84% |
| Rendering | 3,463/3,593 | 96.38% |

Planning views use the shared scheduling model, with wall-clock dates and explicit snap increments. The visual references for the original examples cover Mind Map only. The time and project workspaces were tested against fresh local cases and structural data.

### M09 slide authoring

30 December 2026. [M08](https://github.com/megatih/PetaMinda/commit/8dec5ea11f8ef93cd405e2bb23eefc8c06f07f61) was published and verified. See the [presentation contract](../Presentation.md).

* **M09a.** The first image comparison in a title edit test exposed a degenerate test fixture. The entire tree was hidden behind its central idea because all four nodes had zero coordinates. Arranged it and verified glyph bounds and changed image bytes as well as the edited text. The authoring tests passed for suggested presentations, conversion and multiple decks, migrations, grouping, slide selection, history, reordering, notes, media, projected visibility, timing and camera changes. The first corpus run produced 120 slide PNGs and passed the original visual gates. Direct window tests covered empty, populated, split, light and dark configurations. The Xcode window test passed after 23 seconds. A subsequent review found a clipped label from a neighboring branch in a grouped close-up and truncated inspector options. Added a per-camera label check, made room for the longer options, and repeated the window captures. All 169 package tests passed after these changes. Playback and output work proceeds separately.


* **M09b.** Tested chapter timing, real-time playback, pause, stepping, kiosk loops, skipped or muted audio, a simulated output failure, display selection, swap and display removal. Xcode initially queried the wrong accessibility element for a full-screen slide. The hierarchy showed the slide, but its exposed value was empty. Moved the count and title to its label and exposed a separate presenter group. The subsequent live playback scenario verified the first and third slide labels, Presenter Display, Escape and kiosk exit in 24 seconds. The single-screen presenter capture shows the current slide, next-slot end state, clock and notes. A second physical display was unavailable. No microphone permission was requested.
* **M09b exports.** A compressed reader counted 28 sample buffers for 24 pictures. Both a decoded reader and an independent FFmpeg probe measured the expected 24 frames. An early mix failed when an audio asset went away before its track could be inserted. Retaining each asset through export resolved the failure. The independent probe measured H.264 640 × 360 at 24 fps for one second in both files and an AAC track lasting 0.75 seconds only in the narrated movie. The timing corresponds to two quarter-second cues starting at 0 and 0.5 s. Checked first and final frame similarity, a broken clip, oversized duration, cancellation during rendering, and preservation of the previous file. PDF and numbered PNG archive tests passed. The actual sandboxed export test passed in 27 seconds, saving a 1920 × 1080 movie via the Mac save sheet and reading the resulting MP4 header.

* **M09c.** Compiled the Metal shader with the local toolchain, checked its precompiled app library and the Swift package fallback, and reviewed all 48 original meshes. Tested depth with overlapping solids, normals and indices, ten environments, view transforms, pointer hits, dismissal, stale drags, undo and saved settings. The reduced renderer retained selection and navigation. Mixed 2D and 3D slides passed all five transitions, PNG and PDF export, and comparison against narrated movie frames. Reviewed a harbor scene in both dimensions, the dark chooser and the simulated light and dark panels.
* A dense test originally produced only two labels. Revised culling and added a zoomed pass. An overview also revealed a label covering an illustrated object. Reserving space for the object initially hid an adjacent title. Expanded the placement search and added a regression requiring both labels and an unobscured model. All 60 private maps produced complete 3D overviews and spatial detail slides.
* The first live window capture showed a stationary camera despite an attempted drag. Used the Mac mouse gesture and verified the inspector. A second review showed an intermediate angle. Consume the final mouse location, and display the live numeric value except while a local edit is pending. The next 30-second Xcode test verified the expected final rotation within two degrees, plus the chooser, inline edit, insertion, inspector and synchronized split view. The reference window reported −66.288°.
* Run `swift run -c release minda-check --spatial-bench` in the package directory. After warmup, rotate a deterministic tree through 60 views at 1280 × 800, twice per size. Timings below are milliseconds. Frame includes projection, title work, Metal rendering, synchronous readback and Core Graphics composition. Peak RSS is cumulative process-wide memory in MiB. This is an offscreen benchmark. End-to-end interaction belongs to M13.

| Ideas | Zoom | Triangles | Buffers MiB | Peak RSS | Build | Labels max | Project p95 | Frame p50 | Frame p95 |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | fit | 68,904 | 2.6 | 171.0 | 2.95 | 53 | 0.065 | 6.911 | 8.283 |
| 100 | 4× | 68,904 | 2.6 | 171.1 | 2.95 | 44 | 0.025 | 6.107 | 7.646 |
| 1,000 | fit | 134,948 | 5.7 | 195.6 | 6.63 | 34 | 0.282 | 5.755 | 8.013 |
| 1,000 | 4× | 134,948 | 5.7 | 195.7 | 6.63 | 80 | 0.103 | 10.698 | 12.911 |
| 10,000 | fit | 442,896 | 21.6 | 455.3 | 67.01 | 22 | 1.222 | 5.612 | 6.204 |
| 10,000 | 4× | 442,896 | 21.6 | 455.6 | 67.01 | 46 | 0.440 | 8.893 | 11.103 |

* **M09 integration.** The cumulative `script/verify.sh --ui` passed 183 Swift package tests, 71 app tests and all 21 separately enumerated window tests, plus Debug and Release builds, runtime signing and entitlement checks. The reported line coverage was 96.10% model, 95.89% persistence, 96.54% geometry, 96.20% combined and 96.05% renderer. The standalone Release tool rebuilt both private collections, producing 120 flat slide images, 60 spatial overviews, 60 spatial close-ups and the prior workspace outputs. All 60 ordinary maps matched the preceding milestone byte for byte. Minimum F1 was 0.9623 and minimum SSIM was 0.9517. Workbook, schedule, row, PDF and chart checks all passed. No Windows execution was performed.

* **M09 passed.** Rebuilt the audited 319-file public snapshot from a clean directory. All package and app tests passed again, along with both builds and Release signature checks. The two app bundles each contained 19 files. No original assets or credentials surfaced in the audit against 12,977 distinct private digests. This checkpoint covers the scoped, locally testable presentation and 3D workflows. Physical second-screen and microphone tests remain open for the release audit. Metal is required for the full object illustrations. Camera and label placement in 3D are independent designs.
