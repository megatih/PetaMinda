# M06 · Content and discovery

The Windows program has separate editors for notes, comments, attachments and pictures. Static inspection indicates a rich note per idea, multiple comments, web, email and file destinations, child-map flags, audio clips, grouped color tags, a drawing surface and a spreadsheet editor. Two Japanese templates contain a workbook alongside the rendered image. No evidence from a running Windows installation is assumed.

## M06a · Idea content

1. Provide a keyboard-accessible content menu, inspector and a focused writing sheet. Keep plain text for search and rich formatting for editing and export. Store comments locally with dates and an editable author. Support individual and all-comment removal, previous and next. Test formatting, cancellation, navigation, undo and re-opening.
2. Support multiple web, email and file links, embedded copies, preview, reveal or open after an explicit action, Save As, relink and removal. Show the actual destination. No fetch, automated navigation or document-supplied access grants. Restrict active web and mail links to approved schemes. Retain unknown legacy fields inertly. Follow [Apple’s file access guidance](https://developer.apple.com/documentation/security/accessing-files-from-the-macos-app-sandbox) for file dialogs, scoped access and stale bookmarks. Keep file permissions on the local Mac. Never package a bookmark or infer access from a filename.
3. Use optional additive v1 fields and the current binary resource table, preserving old maps. Validate attachment IDs, byte limits, names and references. Delete unreferenced user-added bytes, keep shared resources, and preserve opaque interchange payloads. Test round trips, malformed data, copied branches, conflicting resource names, missing access, cancellation and permission boundaries. Export must retain content or explain the limitation. IMX writing is tested in M10.

## M06b · Visual material

1. Add pictures from local files or the clipboard. Set an idea image, position independently or attach to a branch. Support caption, size, aspect, rotation, layer, reposition, replacement, background and removal. A damaged image must not alter a map. Test drawing on light and dark paper, export, shared references and storage.
2. Organize icons into browsable, searchable sets, add and remove, adjust sizes, use emoji and custom pictures, and support colored tags, groups, assignment to multiple ideas and visibility. Distinguish display preferences from content. Test selections, filtering, hidden indicators, validation and undo. Render buttons or indicators only on authored content or actual references.
3. Re-run the existing visual gate against all legacy files. Embedded workbook previews remain valid until edited. Never draw a cached map preview.

## M06c · Creating media

1. Provide an editable sketch surface with free drawing, brush, eraser, spray, shape, polygon, line, text, selection, move, fill, width, opacity, font and stroke. Retain the vector operations and an independent raster fallback. Test separate undo and redo, cancel and Save, hit testing and re-edit.
2. Create and edit cells with basic arithmetic, references, aggregates, row and column changes, clipboard and local tabular files. Preserve original binary workbooks and expose the cells in the two supplied map tables. Keep a stable render until committed. Unsupported workbook features must remain identifiable. Test damaged inputs, formulas, cycles and both private examples.
3. Record with permission only after a Record action. Import existing local audio, name, play, pause, stop, remove and save clips. Follow [Apple’s microphone guidance](https://developer.apple.com/documentation/avfaudio/avaudioapplication/requestrecordpermission%28completionhandler%3A%29) and describe use in the bundle. Test with synthetic media and injected denied access, unavailable hardware, interruption and cancellation. Do not capture a developer microphone in a test.

## M06d · Finding and moving material

1. Find all, next and previous across ideas, notes, comments and linked material. Combine text, tags, icons and content filters. Show matching results in context without writing filter state into the graph. Reveal a match, check spelling using macOS and correct with undo. Test mixed language, hidden and folded results, no match, navigation and exit.
2. Move a subtree into a linked native child map with a central idea, full owned resources and reciprocal link to its saved parent. Check relationships crossing the cut, preserve the parent idea, validate and save the new child before applying one undoable change in the parent. Never remove an existing file on undo. Exercise success, same-file refusal, write failure, cancellation and stale source revisions.
3. Check keyboard navigation, readable labels, resizing and standard [Mac interactions](https://developer.apple.com/design/human-interface-guidelines/designing-for-macos) in the document window. Exercise real dialogs with local fixtures. Run the cumulative suite and privacy checks before publication.

### Sketch and table acceptance details

The sketch tool modes include placing a local image. Use ordered, bounded vector marks with per-mark properties, deterministic spray, independently editable images, a transparent eraser, and named application edits. Allow a separate draft history before Apply. Save editable sources as referenced media plus a PNG. A damaged source must leave the existing rendering available. Do not rely on a temporary file to recover a sketch.

The private spreadsheets are small BIFF8 workbooks. Each has a data worksheet and a second empty chart worksheet in a compound file mini stream. Confirm 11 populated cells in one and one in the other, including a total of five zeroes represented by numeric records. Keep both worksheets and the original workbook. When the user edits the first sheet the map should display the new values. Check the actual private files outside the source tree, and construct unrelated fixtures for CI. Do not evaluate macros, fetch remote content or imply general Office compatibility.

Use the [MS-CFB header](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-cfb/05060311-bfce-4b12-874d-71fd4ce63aea) and [mini streams](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-cfb/c5d235f7-b73c-4ec5-bf8d-5c08306cd023) to locate the workbook. Decode [BoundSheet8 offsets](https://learn.microsoft.com/en-us/openspecs/office_file_formats/ms-xls/b9ec509a-235d-424e-871d-f8e721106501), [shared strings](https://learn.microsoft.com/en-us/openspecs/office_file_formats/ms-xls/173d9f51-e5d3-43da-8de2-be7f22e119b9) and [compact numbers](https://learn.microsoft.com/en-us/openspecs/office_file_formats/ms-xls/04fa5340-122f-49db-93ea-00cc75501efc). Reject invalid lengths and cyclic sector chains. Treat stored formulas in foreign workbooks as inert cached results. Separately test local table arithmetic, invalid references, dependency cycles, change of shape and tabular export.

### Find and filter behavior

Fresh static inspection identifies regular expressions in Find and a filter editor with all/any logic. Cover branch text and notes, icon, tag and file, email or web address criteria. Combine equality, difference, presence, absence, contains and prefix. Add explicit search fields for comments, attached filenames, picture captions and audio. Offer four projections to show or hide matches with parents or descendants. Detached results keep their original identity, with a temporary box where a curved branch has no visible parent. Restore hidden and folded state on exit. Allow named filters, next/previous wrapping, selecting all, spelling review and one-step plain-title replacement. Bound patterns and report invalid expressions without silently clearing the filter. M08 adds date, completion, assignment and predecessor conditions once task data is available.

## Numeric worksheet extensions

Support ROUNDUP and ROUNDDOWN (away from and toward zero), SQRT, INT, PRODUCT and MEDIAN. Accept a bounded number of decimal places, propagate range errors and reject nonfinite inputs, invalid arity and negative square roots. Absolute column and row markers must survive structural edits while still following their referenced cells. Keep the operation budget and numeric-only grammar.

Use 15 significant decimal digits for worksheet rounding decisions. A binary approximation close to a decimal boundary must not add a cent to a whole amount, drop a cent when rounding toward zero, or reverse a half-away-from-zero tie. Include negative amounts, negative places, formula-generated inputs and small magnitudes.
