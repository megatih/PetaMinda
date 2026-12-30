# M02 · Native documents

## Decisions

D01. Use SwiftUI DocumentGroup with the [macOS 27 Document protocol](https://developer.apple.com/documentation/swiftui/document) and its asynchronous FileWrapper reader and writer. This supersedes the initial ReferenceFileDocument proposal because the deployment target supports split I/O and observation directly. Own the graph with an observable main-actor document, keep view state per window and hand immutable value snapshots across isolation boundaries. Register a single inverse with the focused undo manager for each completed edit. Avoid a second history in the view.

D02. Use a typed graph, a separate hierarchy index and a resource table. A branch tip or box identifies the idea. An incoming edge retains a distinct identifier for interchange. Containment in a serialized graph does not imply ancestry. A picture may belong to a curve, box or the page. Retain cross-links separately from tree edges. Preserve the source XML for future interchange, excluded from layout and preview decisions.

D03. Each .petaminda package contains a UTF-8 manifest, graph JSON, a directory of numbered binary assets and an optional generated PNG preview. Logical resource keys are data, never file paths. The manifest names the format and version and covers the graph and every asset with byte lengths and SHA-256. Reject a corrupt, newer or unexpected package before replacing any visible data. Version 1 is the initial format. Require a versioned reader and migration tests before changing a required field. Use optional fields for additive editing features.

## Scenarios

| ID | Success | Rejection and recovery | Tests |
| --- | --- | --- | --- |
| M02a | Multiple roots, ordered siblings, shared content, branch ends, box labels and cross-links remain distinct. Geometry uses unrounded document coordinates. | Reject empty, duplicate, cyclic, dangling, nonfinite, oversized and inconsistent input. Walk deep graphs iteratively. | GraphTests |
| M02b | Apply a valid transaction on a value snapshot. Move a subtree and guides. Honor collapse. Delete connected objects. Undo and redo one transaction at a time. | A throw, cycle, missing selection, deletion of the last root or canceled operation leaves the original value intact. | EditTests, DocumentTests |
| M02c | Save and reopen through FileWrapper, including binary data, Unicode, future metadata, and a disk replacement. | Reject path tricks, missing assets, unknown versions and byte changes. A failed save keeps the previous file. | PackageTests |
| M02d | Create independent document windows, rename the central idea, save and reopen. Respect standard Mac file commands and undo naming. | Avoid cross-window edits, preserve the last good snapshot on failure and keep transient selection out of the package. | PetaMindaUITests, DocumentTests |
