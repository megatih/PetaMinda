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

## M03 · Editable import

### Input and drawing

The release build of `minda-check` parsed 30 English and 30 Japanese maps from two IMTX archives. A separate inventory matched every map by language, relative file, version, identified cell count, branches, pictures, relationships and embedded resource count. The totals are 5,818 cells, 2,673 branches, 348 resources, 391 icon uses and six relationships. The CLI checked equality of graph and media, a Japanese title edit, native snapshot round trips, resolved embedded images, all visible hit regions and byte-identical rendered PNGs with and without each original preview. No Windows execution was involved.

### Interaction

The initial field editor lost focus immediately on both Space and double-click. Deferring a single focus change fixed it. Another application had registered an alternate type for IMX. The macOS file panel dimmed the file until the reader recognized the system's preferred declaration for that extension. Archive validation applies regardless of the declaration.

The four GUI scenarios have each passed in isolation. They exercise a new document and a second independent window, direct editing, outline navigation, inspector visibility, adding and canceling branches, undo and redo, opening the original rail sample, canceling an import, creating a copy from a collection, importing a Japanese map with a picture, editing a child, saving, closing and reopening a native package. The source archive remained byte-for-byte unchanged. A combined run lost contact with the application in two cases. The runner now enumerates each test using Xcode, launches each in its own session and requires the number of successful runs to match the list.

### Cumulative result

On 30 December 2026, `script/verify.sh --ui` passed Debug, Release, 21 package tests, eight application tests and all four enumerated UI scenarios in separate runs. Core coverage was 312/315 (99.05%), files 468/493 (94.93%) and geometry 269/272 (98.90%). The combined result was 1,049/1,080 (97.13%). The drawing module measured 415/433 lines (95.84%). Xcode's local signature, sandbox, selected-file read/write and zero network privileges passed. No project warnings were found. Xcode skips App Intents metadata generation because this app has no App Intents dependency.

The source audit checked the 76-file candidate and the 12-file Release application against 12,977 distinct private resource hashes, rejected legacy archive and executable formats and checked the selected source paths. Only original artwork, the dependency's resource bundle and compiled assets appear in Resources.

## M04 · Initial measurement, open

The first 60-map comparison produced a median foreground F1 of 0.8699 and RGB structural similarity of 0.8032. No map passed both release limits. The first review found differences in edge framing, text placement, wrapping, system typefaces, badges and shape styles. This is an engineering baseline. Visual acceptance remains outstanding and is independent of M03's structural gate.
