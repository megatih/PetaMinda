# PetaMinda changes

## 0.2.0 · Build 2

The English interface and 60 illustrated examples target macOS 27.3 or later. This is a source preview for local builds. The full window and accessibility checks are still pending. See [building PetaMinda](README.md#build-and-run) and [what the checks cover](specs/qa/Progress.md).

### Student collection · 31 December 2026

* Replaced all 60 built-in examples and illustrations across 12 fields. The [new collection](specs/Topics.md) covers seven ways to use a mind map at school. Existing saved maps keep their contents and credits.
* Added purpose, workspace and feature filters to **File → Example Maps…**. Choose **Try This** for a practical exercise and ideas for adapting it. Escape dismisses the activity first.
* Explore linked ideas, decision shapes, meeting comments, editable sketches, worksheets, presentations and schedules with owners and dependencies. The example dates use an illustrative 2027 school year.
* Generate an [offline review gallery](README.md#review-the-student-collection-offline) from the app’s rendering code, including native copies and local IMX previews.

This revision keeps the existing application version, build number and document format.

### Before editing an older map

Duplicate any map you need to keep using with an earlier preview. This build reads native versions 1 and 2. The first save after editing, including an autosave, writes version 2. Earlier previews reject the newer format. This prevents them from dropping later features such as notes, tasks or slides. The same boundary applies to protected native maps, templates and native maps inside travel copies. Keep older versions of your documents when reverting the application.

Opening an IMX or IMTX creates a new editable copy. Save it as a native map, then use **File → Export a Copy…** for an IMX copy. Keep the source and check the export summary. Some native features cannot be expressed in IMX. Windows interoperability is unverified.

### Editing and viewing

* Open an imported drawing with lettering and artwork aligned to the screen when zoomed out. Fine image detail, full-color emoji and labels at coincident points have new drawing checks.
* Move through large maps with a live overview. The editor reuses unchanged curves, picture data and undo history. See [measurements](specs/qa/Performance.md).
* Use keyboard focus, accessibility actions and labels on the custom drawing surfaces. Browse workspace help and use the illustration library from the active pane.
* Export a map to IMX with editable curve controls and the visible width of each branch. Rearranging or unfolding a branch can leave it at its exported width.
* Review credits for original example text and images when exporting. Keep the notices you need even if an interchange format drops document metadata.

### Local builds

* Build, verify and update the personal app with the [install script](script/install-local.sh). A successful replacement keeps the previous app in the selected folder. It never downgrades your documents.
* Verify dependency pins, sandbox permissions, app and package privacy declarations, local signing, resource files and license text. See [local data use and reporting](SECURITY.md).

## Earlier source previews

The first public milestone supported native documents and editable IMX import. Later previews added the renderer, drawing and editing, local media, diagrams, scheduling, presentations, 3D maps, local interchange, protected files, libraries and examples. The [delivery register](specs/Roadmap.md) gives the sequence. See the [offline workflow index](specs/Features.md) for the command inventory and conversion limits.
