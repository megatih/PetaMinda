# PetaMinda product contract

An English-first, native macOS 27.3 document editor for people who think spatially. A first-time author should be able to start typing, grow branches and save without opening a settings panel. Experienced authors need precise manipulation and a keyboard path to every essential operation. The release objective is the offline authoring and file workflows of iMindMap 11.0.4 for Windows.

## Evidence and independence

The supplied Windows installation is the sole legacy reference. Use fresh static analysis, its embedded files and local experiments. Never run the Windows installation or contact a service to validate behavior. Treat disabled, inferred, internal, duplicate and user-visible actions separately. A type name is a lead. Windows execution and interoperability remain unverified. No functionality depends on the original program or private test data. Exclude accounts, cloud services, online publishing, licensing, activation, telemetry, update clients and live app integrations.

Keep the original installation read-only. Original examples, previews, media, UI resources, strings, bytecode, reverse engineering reports, derived fixtures and comparison images stay outside public sources and application targets. A user can open their own map containing embedded media. Never supply those resources with PetaMinda. Do not use an earlier implementation or its research.

## Core promises

* Native documents preserve geometry, text, art, styles, identity, relationships and workspace data. Import creates a new editable document. Only an explicit export writes an interchange copy.
* The canvas renders the document itself. Saved previews must have no influence on layout or content. Missing system fonts and unembedded library icons use documented equivalents.
* The only shared source of document state is the graph. Selections, focus and cameras are per editor. Each edit is a named reversible transaction. Damaged files, denied access, cancellation and invalid operations leave the last good state intact.
* Keep work local, bound untrusted data, use user-selected files and ask for sensitive hardware access only in response to the related user action.
* Follow the current [Apple macOS HIG](https://developer.apple.com/design/human-interface-guidelines/designing-for-macos), [accessibility guidance](https://developer.apple.com/design/human-interface-guidelines/accessibility) and [document conventions](https://developer.apple.com/documentation/swiftui/documentgroup). Revisit these at each major UI milestone. Provide an adaptable canvas, optional outline and inspector, focused commands, native menus and a customizable toolbar.

## Publication

The project uses GPL-3.0-only for code and CC BY-SA 4.0 for original examples and artwork. Maintain third-party notices. Use local signing without a development team. Publish a clean source history at megatih/PetaMinda after M3 passes. Publish each further passing milestone from a sanitized source snapshot. No distribution binaries, personal Git metadata, Apple team IDs or private reference files. The source must build independently of this checkout.

## Offline preview scope

The [workflow index](Features.md) records the local and system equivalents, internal actions and exclusions. The independent application has no service, activation or reference-installation dependency. The [exchange contract](Exchange.md) distinguishes portable drawing records from optional PetaMinda editing information. Share a native copy when every editing detail matters. Review private notes and embedded media before sending any copy.

Use the [qualification checklist](qa/Qualification.md) for the status of each release gate. An explicitly labelled preview can document unavailable live checks. A qualified personal build requires those observations in addition to both sets of automated evidence.
