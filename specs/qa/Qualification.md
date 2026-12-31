# Offline qualification checklist

Baseline e40fa25. The identifiers below divide the audit into reproducible steps.
For each row first reproduce the failure or add a negative fixture, then exercise the success path, cancellation and preservation of the original. Record actual measurements in [Progress](Progress.md). An open, failed, interrupted or unmeasured row blocks a qualified release. Repeat affected checks after changes. Keep all private evidence outside the source export.

**0.3.0 (3) source preview, 31 December 2026.** All 17 independently runnable gates passed on each tree. The corrected examples were approved before publication. The five [live checks](#live-checks) were skipped on each tree for this preview. They remain required for a qualified build.

| ID | Acceptance and regression evidence required | State |
| --- | --- | --- |
| R01 | Both galleries in one runner, fresh sheets, Copy Credits from map and export, dismissal, unchanged content and undo | Passed hosted regression, both combined launches and continuous two-sheet copy |
| R02 | libraryMenus opens through both menus, toolbar and diagram menus, cancel without editing | Passed seven actual popup paths |
| R03 | Run accessibility on welcome, empty, edited, inspector and nine other views. Classify every finding and operate reported controls | Each run covered 13 contexts and 66 control reports across 46 distinct controls, 39 hosting groups and 23 system title findings. Zero open automated findings |
| R04 | VoiceOver actions, focus, live announcements and speech in each workspace | Skipped on both trees. VoiceOver was off |
| R05 | Full Keyboard Access, focus traversal and escape in each workspace, both keyboard modes | Skipped on both trees. Full Keyboard Access was off |
| R06 | Light and dark contrast, authored paper, focus and legibility across ten workspaces | 40 hosted configurations and project table checks passed |
| R07 | Minimum and larger sizes, large text, mixed scripts and resizing in each view | All ten compact and restored sizes passed. Focus preserved after fixing initial Gantt focus |
| R08 | Reduced motion and transparency, slide changes and selection in all views | Hosted control and stage checks passed. System unchanged |
| R09 | All 48 baseline UI cases and all additions, no omissions or retries counted | 49 of 49 passed on both trees, including the 48 original cases, Preferences and the added gallerySequence. The paired gallery runs passed separately |
| F01 | Verify installation integrity and join every action and shortcut once to evidence or explicit scope decision | 571 files and 72,307 archive records rechecked. 1,116 unique joins in 73 groups |
| F02 | Review all local workflows against actual commands and test outcomes, close uncovered cases | Joined all 1,116 entries to dispositions and matched all 553 cited test declarations with passing results on both trees. See [workflows and limits](../Features.md) |
| F03 | IMX and IMTX typography, rich runs, fonts, alignment and color on edit and readback | Mixed fonts and IMX layout tests passed |
| F04 | Geometry, routes, widths, layouts and manual positions through native and interchange edits | 60 student transfers passed geometric gates |
| F05 | 3D cameras and objects, filters, hidden ideas and visibility preferences | Typed supplement and readback passed |
| F06 | Task dates, dependencies, milestones, constraints and resources, invalid endpoints | Task and lag readback passed including 18 schedule edits |
| F07 | Slide order, grouping, transitions, cues and media, canceled copies | 18 edited deck readbacks passed. Physical display switching skipped under F15 |
| F08 | Editable sketches and formula tables plus visible fallback artwork | 15 worksheets and three sketch changes retained on reopen |
| F09 | Boundaries, icons, relationships, links and attachments with no implicit opening or external access | Embedded data and local link omission tests passed |
| F10 | Conversion notices before writing, no source overwrite, malformed data and stale state | Stale, altered, malformed and unsafe supplement regressions passed |
| F11 | Legacy adapters, bounded independent fixtures and explicit variant limits | 14 adapter regressions passed. Unprotected fixtures only |
| F12 | Formula evaluation, edited inputs, ranges, errors and cycle safety | Passed input changes and decimal boundary, anchor and cycle tests |
| F13 | Local Office and OpenDocument exports with independent readers, Unicode and literal cell data | 540 checks per tree. LibreOffice rendered all nine fixtures with matching text and pixels on 23 pages. Checked slide notes separately. Microsoft Office unverified |
| F14 | Japanese input, marked text, cancellation, native reopen and IMX | AppKit marked text, conversion, cancellation and both reopen checks passed. Live Japanese input method skipped |
| F15 | Microphone capture and physical presenter switching plus permission and routing failures | Both hardware checks skipped. No microphone input or second display was available |
| E01 | Retire reused canteen topic and picture identities, open older copies with original credits intact | Two historical canteen copies reopened with their credits. Replacement uses lunchAccess |
| E02 | Weekend tournament, timed rounds, deadlines and donated proceeds | 6 February 2027 and 13:20 finish checked |
| E03 | Loan volume changes profit, fee or fixed cost changes break-even, consistent directions | 40 loans and changed fee and cost checked |
| E04 | Both galleries filter by 3D objects and Sectors, including combined filters and reset | 43 object and 12 Sectors maps. Swift and offline browser logic passed field combinations and reset |
| E05 | All 60 reading-scale checks of hierarchy, accuracy, reasoning, usefulness and approved order | 60 rendered maps and full outlines reviewed. See [reading notes](Activities.md) |
| E06 | Execute every suggested activity and record individual outcomes | 60 exercises completed on separate copies. See [activity log](Activities.md) |
| E07 | Recalculate 15 worksheets, move dependencies on 18 schedules, verify persistence | 15 recalculations and 18 dependency edits saved and reopened |
| E08 | Rehearse all 18 presentations and edit all three sketches | 122 slides in both motion modes, three sketch edits and saved copies passed |
| E09 | Regenerate, reopen and inspect every native copy, preview, workspace, PDF and IMX reread | 60 sets checked including native and IMX drawings, 182 PDF pages and 115 workspace previews |
| E10 | Deliver offline review and obtain owner review before release | Owner approved the corrected 60-map gallery and editable copies |
| W01 | Measure historical artifacts by exact path, enforce approval and immutable exclusions | Two separately approved cleanups removed five caches and later 11 regenerated build entries. Preserved file inventories matched. All test history retained |
| W02 | Exercise destructive operations on disposable fixtures, reject tampering and preserve unrelated files | Eight isolated workflow tests passed, including altered, missing and replayed approvals |
| W03 | Make complete UI and coverage mandatory in both qualification runs | Both complete runs passed. Missing or skipped evidence blocks promotion |
| W04 | Make all performance profiles and both canvas scales mandatory | Three models with four runs each and calibrated canvas checks passed on both trees |
| W05 | Enforce semantic evidence and report missing or stale checks | Per-tree observations, reviewer, hashes and product checked. Live entries remain open |
| W06 | Consolidate readiness, distinguish previews and qualified releases | 34 of 44 gate entries passed. Ten live entries skipped. Preview only |
| W07 | Check build and version progression with old document compatibility | 0.3.0 (3) follows the protected 0.2.0 (2) build. All migrations and both disposable upgrades passed |
| W08 | Bind signed app and tested tree to commit, verify merge and remote identity | All 52 staged files matched the candidate. Checked both signed fingerprints, the two QA record changes and the matching local and remote preview merge [3e17b67](https://github.com/megatih/PetaMinda/commit/3e17b6795ee5bab59918a77e11eb056182f1b63b) |

## Final evidence matrix

Both columns require the same source inputs. Obtain a fresh independent export and record the tested tree privately. Repeat all affected gates if implementation or tests change.

| Gate | Acceptance | Candidate | Clean export |
| --- | --- | --- | --- |
| Q1 | script/verify.sh --ui, full enumeration, Debug and Release, ≥90% per required module and combined | Passed, 96.10% combined | Passed, 96.09% combined |
| Q2 | Save, autosave, undo, recovery, damaged and newer documents, historical migrations, independent copies | Passed, 15 upgrades and 11 historical readers | Passed, 15 upgrades and 11 historical readers |
| Q3 | R01–R09 including live assistive technology and F14 | 49 UI passed. R04, R05 and live F14 skipped | 49 UI passed. R04, R05 and live F14 skipped |
| Q4 | Native, IMX 5.1 and 6.0 full, retention, overview and live profiles pass response gate | Passed all 12 runs | Passed all 12 runs |
| Q5 | Source, history, resources, licensing, privacy, signed bundles, disposable installation and recovery | Passed | Passed |
| Q6 | F01–F15, E01–E10 and all 60 stripped originals at 1× and 2× with per-map F1 ≥0.93 and SSIM ≥0.95 | 60/60 at both scales. Live F07, F14 and F15 skipped | 60/60 at both scales. Live F07, F14 and F15 skipped |

## Live checks

The following five checks were skipped for this preview on both trees. F14 appears in both Q3 and Q6. F07 and F15 share one display check. Count each observation once per tree.

| Check | Evidence needed for future qualification |
| --- | --- |
| VoiceOver · R04 | In all ten workspaces, hear selection, focus and status changes, perform actions, cancel and verify focus after resizing. |
| Full Keyboard Access · R05 | Traverse each workspace, inspector and gallery in both directions. Check focus indicators, Escape and focus return after dismissal. |
| Japanese input · F14 | Compose kana with the system input method, select a candidate, cancel and commit. Check shortcuts during conversion, autosave, native reopening and IMX readback. |
| Microphone · F15 | With recording consent, check permission handling, capture, stop, playback, undo, save, reopen and device loss. |
| Extended display · F07 and F15 | Route audience output to the second display. Confirm presenter notes remain private through switching, disconnection and recovery. |

Use a configured Mac and leave system preferences unchanged. Record the build, reviewer, date and actual outcome for each tree. Windows execution, protected legacy access, physical print jobs and online integrations are outside the contract.
