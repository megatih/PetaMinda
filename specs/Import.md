# M03 · Editable IMX demonstration

## Evidence and data flow

The original template collections are ZIP archives containing nested IMX entries with a catalog. The documents carry graph XML, map metadata, application metadata, optional preview and data blobs. Both model versions occur equally. A map's incoming edge can own its text, and a boxed end owns its own text. XML containment, child order and branch ancestry are distinct. The importer must be independent of container order, preview pixels and filenames.

1. Read user-selected bytes under the sandbox grant. Enumerate safe ZIP entries with ZIPFoundation. Check CRC, actual expanded length and limits. Reject symlinks, duplicate names, traversal, unsupported protection, DTDs, external entities, excessive nesting and malformed numbers. Never load a remote URL.
2. Decode the full cell list. Link endpoints in a second pass. Preserve the original string identities, typed branch and box styles, guides, offsets, curves, rotation, layering, rich text, icons and connections. Retain original XML and unrecognized members as inert resources. Do not include the supplied preview in the new native package.
3. Produce a validated MapFile and a list of compatibility notices. Open imports as new untitled native documents. Offer File menu and drop entry points. Use a transient read-only import window for a template catalog. Opening an example creates an independent editable copy.
4. Compute a scene independently of SwiftUI and share that scene between canvas and preview drawing. Keep document coordinates stable across zoom, pan and fitting. Keep edit and selection state out of rendering. Add the generated package preview at this stage.
5. Expose primary creation and editing controls through toolbar, menu, keyboard, canvas and a contextual inspector. Tab creates a child. Return creates a sibling. Double-click or Space edits. Escape cancels. Drag moves a subtree. Native Undo and Redo handle the entire operation. The outline is an accessible alternative to pointer targeting. Provide fit, zoom and panning without altering history.

## Acceptance

| ID | Required verification |
| --- | --- |
| M03a | ImportTests cover minimal and damaged maps, geometry, presets, 5.1 and 6.0, arbitrary ordering and archive rejection. An independent corpus check imports every original, counts element IDs and resources and verifies edit, restoration and native package round trips. |
| M03b | Decode both original collections with 30 usable entries each. An invalid selection cannot replace or dirty an open document. |
| M03c | Scene geometry is finite and branch endpoints and annotations remain hittable. Rendering a stripped file produces exactly the same result as rendering the intact input. Visual parity is the explicit M04 gate. |
| M03d | Desktop tests cover navigation, keyboard insertion, direct editing, Escape, undo, outline and independent windows. Preserve the insertion point for native text entry. |
| M03e | Save and reopen an independently authored example, with media, in a temporary directory. Native Save never writes to the imported URL. Test an import with Japanese text. |
| M03f | Build from a new sanitized source snapshot, run public tests without private fixtures, inspect tracking, bundled resources and history, provide licensing and build instructions. Only then publish the first public source. |

Use a tabular formatter and a browsable private visual report for the full corpus. No names, art, raw XML, compiled resources, reference bytecode, personal information or original preview files belong in the public tree.
