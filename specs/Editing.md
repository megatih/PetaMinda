# M05 · Structural and direct editing

## Evidence and design

The static desktop command and editor registries distinguish adding a child, inserting a new parent, interposing a step before existing children, sibling placement, tree conversion, and swapping branch locations. Selection and visibility have tree, sibling and level scopes. They expose layout controls, ancestor and descendant pins, branch tips, relationships, cloud boundaries and eleven flow symbols. Several registry entries are aliases, internal synchronization, or online features excluded by the product contract. The private inventory records the evidence.

Use native [menus](https://developer.apple.com/design/human-interface-guidelines/menus), [keyboard conventions](https://developer.apple.com/design/human-interface-guidelines/keyboards), [drag feedback](https://developer.apple.com/design/human-interface-guidelines/drag-and-drop) and [customizable toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars). Keep common creation and selection available at a click. Provide menus, inspector and keyboard access for precise edits. Preserve normal field editing and system shortcuts. Previews, focus, temporary presentation options and canceled input must leave the file unchanged. Every committed action registers one undo.

## M05a · Structure

* A1. Insert a preceding or following sibling, an intervening parent or a first child which adopts the existing descendants. Support open and boxed variants. Child insertion expands its parent. Reorder by one slot, to a chosen slot or directionally. Swap branch locations together with descendants. Keep sibling ordering deterministic in the outline, after reopen and in copy operations. Reject impossible moves, cycles and ancestor swaps.
* A2. Promote, demote, reparent, detach a subtree as a new central idea, attach a floating idea to a branch, create floating text or a new center and convert between open and boxed ideas. Keep identity, connected links, pictures, titles and descendants. Deleting while retaining children splices them into the removed item's slot. Reject deleting the last center, unboxing a root, or silently losing an embedded box picture. Never leave dangling edges. No-op commands must leave undo unchanged.
* A3. Offer selection of all, none, inverse, relatives, siblings including combined scopes, parent, first and last, and adjacent levels. Keep the selection confined to visible IDs. Expansion, hiding and collapse work per branch, for all or to a chosen depth. Provide recovery even if the previous selection is hidden. Focus isolates a path and its subtree temporarily. Restore without changing persistent visibility or another window.
* A4. Duplicate, cut, copy, copy without descendants, paste and paste as plain text or style use the system responder chain. Copy only selected content and its dependencies. Never copy retained import XML, unrelated resources or document identity. Preserve internal links, attached media, positions, order and styles. Generate new object identities and resolve resource collisions. Support indented multiline text. Bound paste input, validate before editing and never cut on a write failure. Test with a private pasteboard. Make outline reparenting reversible and guard against cycles.
* A5. Test graph semantics, invalid input, named undo, redo, cancellation, editing on a selected graph and native file round trips. Check menu and keyboard behavior in the actual app.

## M05b · Drawing

* B1. Use a drawing tool or shortcut to create an open or boxed branch at a location, including freely drawn curves. Modify the endpoint with or without descendants, as well as interior curvature and label position. Honor coordinate space, snap and existing relative guides. Escape and stale revisions cancel previews. Keep point counts bounded.
* B2. Draw directed relationships between two ideas. Support labels, end markers at both ends, stroke styles, width, opacity, colors, layering, bend editing, selection and removal. Include controls for unambiguous keyboard creation and formatting. Update links when their endpoints move. Reject links to self or missing endpoints.
* B3. Create, edit and remove labeled boundaries around arbitrary nonempty selections. Add or exclude members and enclose descendants optionally. Provide outline, background, padding, shape and layer controls. Recompute on folding and movement. Preserve relevant boundaries through copying and deletion.
* B4. Test drawing, hit areas, appearance controls, persistence, undo and cancellation on synthetic graphs. Re-run the complete collection comparison with existing imported geometry unchanged.

## M05c · Arrangement and diagrams

* C1. Support selection alignment, distribution, nudging, precise coordinate and dimension entry, z-order, pinning trees and ancestors, map overview, grid, snapping, order labels and pin and collapse indicators. Supply one-shot layouts for the map or a subtree and optional automatic layout, with choices for spacing, centering, condensing and curvature. Pins stay fixed during automatic moves. Maintain explicit manual geometry unless the user chooses to arrange it.
* C2. Add flowchart symbols for terminal, process, decision, data, database, document, disk, merge, junction, connector and predefined process. Allow resizing, labeling and connecting them. Keep a visible entry for each symbol. Treat flow objects as independent graph items, preserving them in native saves.
* C3. Test layout on balanced, asymmetric and deep trees, including pinned, hidden and degenerate inputs. Verify flow shape geometry, selection, labels, connectors and editing. Check focus and tool transitions, keyboard routes and clutter at small window sizes. Use pointer tests and synthetic save and reopen tests.

Record evidence under the matching task. Remaining content, theme and interchange controls are covered in their own contracts.

### Representation and interaction decisions

Use optional additions to the version-one graph. Boundaries reference idea identities and have their own stable IDs. A membership change cannot leave a boundary empty. Deleting the last member removes the boundary. A fragment includes only boundaries entirely inside the selection and remaps their IDs. Hit testing uses the border or label so that a large translucent fill never covers its contents for picking. Recompute bounds around the visible region of each member, its label and pictures. Exclude the parent's central box when enclosing only a child.

For existing relationship anchors, preserve the imported coordinate convention unless changed. New and edited relationships start and end on the outlines of large shapes. Allow curved, straight and orthogonal routes, endpoint symbols of independent sizes, solid, dotted and dashed lines, label and opacity. An annotation selection is window state. Retain it during inspector edits and clear it if the underlying item disappears. Activating a tool in one document cannot change the next document.

Author open and boxed ideas by dragging from a visible idea to a point. A traced branch stores a simplified path with at most 128 interior guides. Selecting an ordinary idea allows exposing and dragging its endpoint, text position, and bend handles at screen scale. A drag is a preview until release. Discard short, stale or canceled drawing attempts and never connect an idea to itself. An overlaid control must have a corresponding menu or inspector route. A rejected action cannot inadvertently move an item or change another window.

### M05c implementation decisions

Layout uses a bottom-up subtree measurement followed by a top-down placement. Honor the current order. A central idea anchors both sides, and the user can choose to balance sides or keep their assignments. Pinning fixes a node independently of its ancestors during layout. Use adjustable vertical gaps, generous or compact horizontal reach, centering and collision clearance around labels and pictures. A subtree operation keeps its root in place. The default is manual. Automatic placement is an explicit document setting applied on creation, title and hierarchy changes. Manual dragging, pinning and guide edits do not invoke it. Never rearrange on open or when entering another view.

Use the rendered regions for alignment and distribution. Move a selected ancestor once with its descendants, including absolute handles and attached relationships. Direct moves can reposition a pin. Screen-space grid subdivisions adapt to magnification, with snapping in document coordinates. Show pins, numbering and collapse controls as optional overlays. The overview pans without altering document contents. Expose numeric position, size, bend, label offsets, line weights and layer in the inspector. Arrow and tab navigation coexist with modifier-based nudging and switching sibling locations.

Use typed, additive document fields. Verify that previous version-one files still open. New flow items are movable top-level nodes independent of an idea tree. Connect them with editable right-angle lines, with endpoint geometry specific to junctions and diamonds. Verify all eleven distinct symbols as well as repeated resizing, recoloring, labels, and rollback.

### Outline drag regression

The window drop test showed that a SwiftUI list did not deliver a move when dragged onto a sibling. Use [NSOutlineView](https://developer.apple.com/documentation/appkit/nsoutlineview) for the native hierarchy, disclosure, keyboard selection and drop validation. Keep item identity stable on reloads. A row-center drop targets that idea. A drop between siblings changes order. Validate the window and source revision at drop time and again before editing. The on-screen test checks changed indentation, then verifies both rows remain after undo. Keep a keyboard-accessible equivalent. Opening and updating the sidebar never dirties the document.
