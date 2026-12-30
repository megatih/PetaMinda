# M03c and M04 · Editable scene contract

## Evidence

Static analysis of bundled rendering, cell and editor classes shows an arc-length-based taper, guide interpolation, signed offsets normal to a path, dedicated curve-label geometry and view-specific paint bounds. A branch ending in a box differs from a bare tip. The source and target coordinates inside edge metadata can coexist with a list of relative controls. Parent and child geometry determines the endpoints of connected branches. The graph contains signed decimal and hex colors, HTML labels, per-glyph styles and two generations of icon identifiers.

## Geometry and drawing tasks

* G01. Interpolate a smooth two-dimensional path through the guide points. Provide bounded sampling, distance lookup, a normalized tangent, local-to-world conversion, taper, hit testing and degenerate point handling. No division by zero, direction inversion on left branches or infinite drawing loops. Test every curve profile, including manual, vertical and coincident endpoints.
* G02. Construct a value scene from validated graph and revision. Respect hidden descendants. Draw order must account for stacking of pictures, edges, labels, boxes and central objects. Keep every enabled item hittable at different zoom levels. Selection handles must be view-sized. Fit must include curved text, rotated artwork and stroke margins.
* G03. Shape typography with Core Text. Use font fallback per run, raised straight or curved labels, branch-end alignment, styles and multibyte text. Match default color independently of system appearance. Conserve signed relative and local picture placement, optional icon slots and shadow behavior.
* G04. Use the same drawing engine for the editor, catalog thumbnails, file previews, comparisons and graphical exports. Never read legacy thumbnail pixels in rendering. Preview and native output run without any reference data.
* G05. Check the full corpus using the procedure in Quality. Inspect discrepancies, record known substitutions, and revise general algorithms only. A scalar score cannot excuse missing or illegible content.

## Verification

CurveTests cover ordering, normals, contact geometry and fitting. SceneTests cover annotation placement, rendering without a GUI, hits, exports and a stable result after changing an unrelated field. The private CLI exercises the release drawing module without the application UI and compares stripped and original inputs. The separate QA tool alone reads the reference PNG. Record failures and contact sheets privately.
