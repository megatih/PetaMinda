# Acceptance and release procedure

## Decision rule

For every task, record a requirement, evidence or product decision, a success scenario, failure and cancellation cases, and a verification method. Add tests before implementing the behavior. Update the ledger with the environment, command, counts, limitations and result. Repair failures and rerun their checks. Continue automatically through passing gates. Independent work may continue during investigation, but a failed or unmeasured gate cannot be marked passed. Preserve earlier regressions.

## Cumulative gates

* Q1. Debug and Release build cleanly. All applicable Swift Testing and XCUIAutomation tests pass. No new project warnings. At least 90% line coverage in core model, geometry and persistence modules measured with LLVM coverage. Report each module and the aggregate.
* Q2. Validate import and save, error presentation, autosave, recovery, undo, cancellation and damaged inputs. Reopen a new copy from disk and compare semantics and media. Never overwrite an import source.
* Q3. Exercise keyboard, mouse, accessible labels and actions, focus, appearance, sizing, localization readiness, high contrast and reduced motion. Check VoiceOver and Full Keyboard Access explicitly in the release audit.
* Q4. Check 100, 1,000 and 10,000 idea documents. Target 60 fps for ordinary navigation of 1,000 ideas on the development Mac and less than 100 ms at the 95th percentile for ordinary edits. Profile memory and repeated open and close.
* Q5. Scan the complete public tree, Git history and app bundle for originals, derived media, private paths, accounts, signing data and secrets. Verify sandbox, user-selected read/write files and local signatures. Build a clean source snapshot.
* Q6. Each offline feature record needs a test result or an explicit outstanding status. Windows behavior remains unverified. Release requires all in-scope gates. Never generalize from a single passing demo.

## Private corpus

Verify 30 English and 30 Japanese documents, 5,818 identified graph elements, 2,673 branches and 348 embedded data entries. Parse and render a copy of each with its thumbnail removed. Edit, undo, save and reopen. Compare the result against the intact preview using identical framing rules for every document. No template-specific layout, stored image matching in the renderer, output registration or background preview.

For M04 measure foreground F1 at a two-pixel tolerance at original resolution (at least 0.93) and structural similarity (at least 0.95) on every map. Also inspect gallery sizes. Normalize to sRGB on the document background. Calibrate against translated text, removed details, wrong colors and missing branches. Examine all maps side by side with overlays and differences. No missing elements or unintended clipping. Test the release renderer without the private library in its search path. Keep comparison reports private.

## M00 contract

Start with the original Xcode application and test targets. Use one Swift package for independent domain, archive and render modules. SwiftUI owns documents and windows. The custom AppKit view owns drawing and input tracking. The build command must work without a personal team or any legacy installation. An invalid invocation fails with usage before it can affect an existing session. The launcher must preserve unsaved user work. Validate the product version, platform, entitlement and absence of networking in tests or scripts.

## Release signing from M07

Keep debugging available for Debug builds. Even local ad hoc Release builds must omit the debugger entitlement, use the hardened runtime and preserve the sandbox, audio input, scoped bookmarks and user-selected files. Fail the release check if these settings drift. Check the actual signed bundle. See [Apple’s signing settings](https://developer.apple.com/documentation/xcode/build-settings-reference) and [debugger entitlement guidance](https://developer.apple.com/documentation/security/resolving-common-notarization-issues). Source distribution remains independent of a paid membership.

## Offline audit regression gates

Use the [qualification matrix](qa/Qualification.md) to track the two source trees. Preserve the 48 original window scenarios, the continuous two-gallery regression and the paired gallery run with the hosted tests. Match every test name and suite count to the source declarations. A restart, skip, unresolved accessibility finding, missing declaration or omitted profile makes that run incomplete.

For each workspace exercise a live resize on a hosted window with a selected surface, larger text, a reduced-motion preview and the system appearance variants. Check the responder, visible bounds, focus indicator, selection and document revision before and after resize. The reduced-motion preview must never override a system request for less motion. Record the host checks separately from system preference changes, live speech, Full Keyboard Access, composition with a Japanese input method and hardware checks.

In the shared title field use the AppKit field editor to mark kana, replace it with a kanji candidate, confirm the conversion and then either cancel or commit the rename. While marked, the document and selection must remain intact. Check the committed title after native and IMX readback. Exercise the same sequence with a Japanese input source during live qualification. In Settings, explicitly navigate to General, verify launch behavior and restore the previously selected pane.

At the default 1,160-point document width the project table must show the entire Start and Finish fields, leaving at least 460 points for the Gantt chart. A user-adjusted divider takes precedence. At compact widths retain horizontal scrolling and a working chart.

Repeat the [student exercises](qa/Activities.md) and compare the approved inputs with the signed resources. Report changed values and downstream effects. Keep generated documents and measurements in local evidence folders. Test earlier writers, app replacement and recovery with isolated data only.
