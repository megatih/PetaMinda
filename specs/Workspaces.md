# M07 · Workspaces

## Shared contract

The 119 candidate actions in this group describe five additional editing views, rapid capture, split windows, selection and lower-level updates. The supplied files have no populated per-idea records for these arrangements. Their only related model flag in the English collection is a disabled visibility setting. Use synthetic layouts to verify the new arrangements, then build every arrangement from the actual contents of all 60 originals. Static inspection of the installed view components indicates distinct ideas, categories, lists, editable organizational titles and subtitles, a web of linked circles, packed groups and a radial hierarchy with importance. Implement these semantics independently. Live Windows behavior remains unverified.

Follow Apple’s [split view](https://developer.apple.com/design/human-interface-guidelines/split-views), [toolbar](https://developer.apple.com/design/human-interface-guidelines/toolbars) and [Mac](https://developer.apple.com/design/human-interface-guidelines/designing-for-macos) guidance. Use a single document title, a clear workspace picker and contextual controls. Avoid extra window chrome. Keep common actions visible, offer their menu equivalents and collapse less-used actions at small widths. Use native split panes with a thin, draggable divider and meaningful minimum dimensions. Preserve selection across panes and expose an accessible outline as a keyboard path to every idea. Respect system appearance, contrast and reduced motion.

The map graph owns text, hierarchy, pictures, relationships and undo. Extra optional v1 fields hold workspace-specific styling and placements. Selecting a view, panning, zooming, adjusting the split and following a breadcrumb never edits the graph. Explicit arrangements and style changes are named transactions. An empty title on a new idea cancels. A cancelled drag changes nothing. Never persist projections into native map geometry. Check missing, corrupt and old documents, clipboard transfers, undo, reopening and all 60 stripped-preview renderings. Keep landscape, portrait and small windows useful. Windows interoperability remains unverified.

## M07a · Brainstorm and Bubble Web

* Capture an idea, small idea, group or list. Convert existing ideas between modes while retaining descendants. Group and list members follow the tree. Support adding pictures, coloring, typography, manual movement, swapping positions, condensing and connecting ideas. Offer paper treatments, a local image, reset, card and business presets. Keep group headers clickable and children readable. Test multiple levels, disjoint roots, list changes, member moves, cancellation, saved positions and unrelated-map geometry.
* Represent rapid capture as a web of circles. Keep existing relationships visible. Offer straight or curved edges, image and text fitting, centering, parent and child navigation, siblings, and a path back to the complete web. Support ancestor visibility, rapid consecutive typing, edit and removal. Use deterministic spacing with manual adjustment, so edits and navigation remain usable with reduced motion. Test collision clearance, manual state and valid hit testing.

## M07b · Bubble Groups and Organisational Chart

* Enclose each sibling set in a labeled parent bubble. Provide per-group and global expand and collapse, auto-expansion, images and text fitting. Move members between groups, navigate by breadcrumbs and edit titles. Check circle containment, sibling separation, mixed sizes and disclosure after reopening.
* Show an editable reporting hierarchy with orthogonal lines, titles, subtitles, images, folding and horizontal or vertical layout choices at each manager. Allow new reports, reparenting, copy, cut, paste, directional navigation and drawing a connector. Preserve dotted-line relationships independently of reporting lines. Check mixed layouts, edge attachment, cycles, undo, sizing and multiple roots.

## M07c · Radial Map

* Draw genuine concentric sectors. Give siblings proportional areas, adjustable importance and ordering. Expose text entry, removal, selection, drag, zoom to a subtree, navigation back through ancestors and reset. Test wraparound and ring boundary hits, nested angle sums, importance resizing and focus. Avoid overlapping text in narrow sectors. Supply a readable title on selection and access through the outline.

## M07d · Window integration

* Switch workspaces via the toolbar or menu. Split the document side by side or above and below. Allow a choice of paired workspaces, preserve an independent camera in each and reflect selections and edits immediately. Keyboard commands follow the active pane. Restore the complete single-pane window on closing the split. Keep the optional outline and inspector in sync.
* Test edits using the keyboard, mouse and menus in the real document window. Confirm names, selection, history, filtering, saving and reopening. Exercise different workspace pairs and retained zoom. Re-run the entire cumulative suite, including a fresh independent checkout, release signing and private-content audit.
