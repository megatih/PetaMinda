# M08 · Time and project planning

## Evidence and shared decisions

Fresh static inspection of the supplied Windows task model, time view, project table and Gantt components identifies 43 action candidates and additional field editors. The sample census found 2,732 task properties on 60 central ideas, 2,595 open branches and 77 boxes. All are enabled for project management, with priority zero. Five have positive duration and one has 59 percent completion. Task records don't imply a visible badge on Mind Map. The collection has no examples of every dependency, resource or time-view property. Exercise these with independent fixtures. Exchange writing is covered in M10. Windows execution remains unverified.

Use one task per idea, with the idea ID as the identity. An idea with no task is unscheduled. Changing workspaces, selecting, scrolling and fitting have no scheduling side effects. Preserve times to the second. An IMX timestamp has no zone. Treat these as Gregorian wall-clock components in all time zones, using UTC only as the calculation calendar and a 24-hour scheduling day. Respect local presentation preferences. Use a local clock to create new tasks. Document the convention in exports. Optional additions to native v1 must allow existing maps to reopen.

Use the Mac's [lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables), [date pickers](https://developer.apple.com/design/human-interface-guidelines/pickers), [charts](https://developer.apple.com/design/human-interface-guidelines/charts), [dragging](https://developer.apple.com/design/human-interface-guidelines/drag-and-drop) and [split views](https://developer.apple.com/design/human-interface-guidelines/split-views). Provide keyboard routes and descriptive text for colors, handles and bars. Preserve visible row selection, use readable column names and let people see details even in a narrow pane.

## M08a · Scheduling model

1. Parse start, finish, priority (0–10), completion (0–100), managed state, assignee, description, notes, dependency type and resource names and costs. Read task data from the idea owner, including open-branch edges. Retain unsupported metadata in the original XML. Dates with equal endpoints are milestones. Validate dates, formats, length limits, impossible ranges and missing references. Confirm all imported properties against the independent census.
2. Support finish-to-start, start-to-start, finish-to-finish and start-to-finish relationships. Reject self-links, duplicate dependencies, missing or invalid tasks and cycles. Preserve explicit constraints in manual mode and flag impossible timing. In automatic mode move successors forward only, retaining durations. Make changes transactional. Test predecessor edits with multiple incoming constraints, undo, cancellation, range overflow and long chains.
3. Deleting a task removes its dependency references. Internal dependencies follow a copied fragment and external ones stay out. Guard moves to linked documents against cuts through dependency links. Validate native persistence, fragments, filtering, stale edits and reopen.
4. A task inspector and search criteria work in all views. Offer title, dates, duration, milestones, progress, priority, assignee, text, resources and dependencies. Users can turn the map timeline on and off. A task must stay in the file if temporarily hidden. Test the shared inspector and filtered projections.

## M08b · Time Map

* Place tasks and milestones against a calendar or a relative project scale. Group work in named swimlanes. Arrange simultaneous items on separate tracks. Preserve start, length and graph identity. Include status, percentage, hints, connectors, relationships and zoom controls. Provide a path from an unscheduled idea to a scheduled item without inventing dates for unrelated ideas.
* Test adding, converting, moving, resizing, connecting, editing, deleting, arrow navigation, undo and redo. Drag cancellation and intervening changes preserve the last committed schedule. Exercise single instants, multi-year projects, very small durations and empty lanes.

## M08c · Project Management

* Provide a hierarchical task list with name, completion, duration, start and finish, optional fields, chart visibility and automatic scheduling. Align Gantt bars and milestones with table rows. Show dependencies, selection, collapsed groups and visible conflicts. Allow a companion mind map. Keyboard and pointer operations share one document and history.
* Verify schedule geometry, navigation, axis scales, independent split zoom, direct table and inspector edits, date movement, visibility, reparenting and saved settings. Verify separate documents, macOS appearances and a keyboard path through the real editor.

## M08d · Reports and QA

* Produce local table and chart images, a printable planning report and an independent spreadsheet-friendly data file. Include short and long tasks, conflicts, completion, resources and cost information. Respect explicit export selection, guard spreadsheet formula prefixes and escape text. Test cancellation, corrupt values, large schedules and output bounds. Retain print and other exchange tests in M10.
* Run package, app, UI, signing, coverage and sanitized clean-source checks. Compare all 60 mind-map renders to the last passing set and keep the private archive external. Record observed results, remaining limitations and failed attempts in the progress ledger.

### Calendar bounds and export scope

The original timeline dialog has a scale and a calendar range. Offer an optional start and finish in addition to automatic fitting, and widen the scale to include scheduled work outside either boundary. Reject inverted manual boundaries. Planning images and printed tables follow visible managed rows, Time Map includes unmanaged tasks, and CSV can include the entire project. A selection-only export omits unselected rows, names and dependency references. Show resources and costs as supplied text without guessing a currency. Use the CSV for full values when the printable summary elides long content.
