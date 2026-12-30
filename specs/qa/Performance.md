# Response, retention and accessibility

## How to repeat

Use the same Mac on an active display, close other test runners and run each command separately from the repository root. Results vary with processor, memory pressure, screen, refresh rate and other apps. These commands do not change user documents or settings.

```sh
script/bench-map.sh --smoke
mkdir -p build/measure
script/bench-map.sh >build/measure/full.log 2>&1
script/bench-map.sh --overview >build/measure/overview.log 2>&1
script/bench-map.sh --retention >build/measure/retention.log 2>&1
script/bench-map.sh --live >build/measure/live.log 2>&1
python3 script/response_gate.py build/measure
```

The harness compiles the real editor in a separate, optimized Swift package. The application target has no measurement callback in its regular builds. The live command briefly shows a nonactivating editor window. Keep it visible. Use the full runs for comparisons. The smoke run only checks that the probe still works. The final command enforces the [development Mac gate](../Release.md#q4e-verify-the-recorded-run) on the saved results. It rejects a missing run, a dropped movement, a display rate outside the stated tolerance and an over-budget 95th percentile. It also requires completed checks for the editor, drawing view, document and last undo entry after each close.

* Generate a native document of 100, 1,000 or 10,000 visible ideas. Use five children per parent, varied names, branch colors and boxed ideas. Perform real validation, text measurement, arrangement and drawing. Warm up on 25 ideas first.
* Time 60 movements per operation in the 1,280 × 800 point drawing surface, then 30 rounds of renaming, painting, moving, changing type, adding and undoing a new idea. Verify the graph and revision every round. These calls do not yield the main actor between movements. They measure synchronous CPU work, including cold preview drawing, and exclude display scheduling and background refinement.
* In the overview run compare 60 direct draws of the 188 × 126 point secondary navigation surface at 2× with 60 draws from a single prepared page. Time the first rendering separately. The isolated comparison excludes the moving viewport rectangle. The live run includes the overview with the real editor.
* In the retention run write and read test documents in temporary storage. Repeatedly create the editor, attach a canvas, edit and undo, close the window, drain temporary objects and check weak references. Use footprint, resident memory and peak resident memory from the host process. An allocator may retain pages after the objects have been released.
* In a live window use the SwiftUI document view and AppKit rendering path. Request 180 camera changes per movement with a 60 Hz display link and record each matching camera and scene revision at completion of drawing. Count dropped states independently of tick rate. Also measure 30 individual branch title edits at actual size for each population. This includes SwiftUI invalidation and drawing. It does not measure monitor scanout, physical input or the cost of typing individual characters.
* Times are wall-clock milliseconds. The median and 95th percentile use the nearest rank. Run file generation, measurement and initial layout separately from interaction. A single setup sample has no meaningful percentile.

## Initial observations

Development machine on 30 December 2026 UTC, Apple M6 with 12 cores and 32 GiB of memory, macOS 27.3.1, Xcode 27.3, Swift 6.4.4, arm64. The baseline was the M13a editor before the response work. Timing and sampling were separate runs.

At 1,000 ideas the 95th percentile for synchronous panning at actual size was 3.05 ms. At fitted size it was 78.61 ms, or over four times the 16.67 ms frame budget. Zoom at fitted size took 71.23 ms at the 95th percentile. In one 3 ms sampling trace 2,190 of 2,201 main-thread samples involved scene drawing. 2,161 reached the path drawing routine. Each small camera change redrew the entire set of curves and letters.

At 10,000 ideas the 95th percentile for a rename was 407.16 ms. A separate sample found 2,373 stacks during editor redraw, 2,329 during scene construction and 2,114 during display list construction, including 1,196 in curved lettering. The complete undo stack reached a footprint of 1,393 MiB and resident memory of 1,710 MiB. The fitted zoom was below the old 1% lower bound. A small zoom from that size caused a scale jump. Comparisons of 10,000-idea fitted zoom across this change do not measure identical camera paths.

## Changes

1. Reuse the previous scene’s unchanged ink during an edit. Include geometry, ranks, typography, visibility, theme and local details in the checks. Skip reuse for media that requires additional tracking. Compare to a new scene after edits.
2. Draw large overviews from a bounded transparent page of the same scene. Build the detail on a background task. Keep interaction layers live and reject results for canceled or replaced scenes. Refine after movement ends. Still outputs always use the complete drawing commands.
3. Share unchanged 32-idea groups in larger undo snapshots. Keep a weak reference to the previous entry. Reconstruct every entry independently and invalidate pending callbacks when the document is locked or replaced.
4. Move large initial drawing work off the main actor and check the request still belongs to the unlocked document. Do not build a second editor on ordinary SwiftUI updates. Allow fine zoom changes below 1%.
5. Reuse the miniature during navigation. Keep the viewport and gestures live and request a new drawing after a revision, resize or display-scale change. The detailed thumbnail is ephemeral and independent from saved document previews.

## Q4 measurement on 30 December 2026 UTC

The [response gate](../../script/response_gate.py) passed all four recorded runs. The optimized test used the current app sources with the M13b editor and rendering changes. Independent runs on a different Mac can vary.

### Visible editor

The editor occupied 1,240 × 760 points at 2× on a 60 Hz screen. From mounting the hosting view to having an editor with a laid-out canvas took 252, 214 and 478 ms at the three sizes. The shell starts once, so setup includes additional first-use work in the smallest case. This measurement excludes disk I/O.

| Work | Ideas | Draws / requests | Draws/s | Median | 95th | Max |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Rename | 100 | 30 / 30 | — | 13.75 | 18.51 | 30.97 |
| Pan at fitted size | 1000 | 180 / 180 | 60.02 | 2.39 | 3.12 | 5.61 |
| Zoom from fit | 1000 | 180 / 180 | 59.98 | 2.33 | 3.17 | 9.27 |
| Pan at actual size | 1000 | 180 / 180 | 59.97 | 3.73 | 4.78 | 5.65 |
| Zoom at actual size | 1000 | 180 / 180 | 60.06 | 6.07 | 7.59 | 8.30 |
| Pan with overview | 1000 | 180 / 180 | 60.05 | 3.11 | 4.30 | 4.90 |
| Rename | 1000 | 30 / 30 | — | 18.95 | 22.47 | 63.30 |
| Rename | 10000 | 30 / 30 | — | 81.91 | 85.51 | 133.88 |

The editor drew all 900 requested movements and 90 title edits. Each of the five navigation sequences kept up with the display link. The number of draws per second can be slightly above or below 60 when measured between callback times. Edits used individual requests with a pause after drawing. The slowest rename on the largest map was 134 ms. The 95th percentile for all three sizes stayed under 100 ms.

### Synchronous operations

Cells show median / 95th percentile, in milliseconds. Each navigation, selection and overview movement used 60 samples. Edits and drawing after rename used 30. Reads and editor construction on reopen used 20.

| Work | 100 ideas | 1,000 ideas | 10,000 ideas |
| --- | ---: | ---: | ---: |
| Pan at actual size | 1.225 / 1.503 | 2.566 / 2.725 | 3.725 / 3.950 |
| Zoom at actual size | 1.258 / 1.524 | 2.594 / 2.759 | 3.760 / 3.994 |
| Pan at fitted size | 7.613 / 8.255 | 3.444 / 3.811 | 19.054 / 21.983 |
| Zoom from fit | 7.661 / 8.226 | 3.494 / 3.842 | 19.370 / 22.856 |
| Hit | 0.001 / 0.002 | 0.012 / 0.023 | 0.161 / 0.324 |
| Miss | 0.022 / 0.024 | 0.241 / 0.261 | 3.093 / 3.324 |
| Select and reveal | 0.002 / 0.003 | 0.002 / 0.003 | 0.004 / 0.010 |
| Arrow navigation | 0.005 / 0.006 | 0.026 / 0.033 | 0.243 / 0.304 |
| Rename | 0.450 / 0.497 | 4.122 / 4.576 | 46.412 / 49.014 |
| Draw after rename | 1.373 / 1.552 | 2.694 / 2.912 | 4.397 / 4.674 |
| Move | 0.500 / 0.561 | 4.642 / 5.206 | 52.715 / 55.983 |
| Toggle bold | 0.449 / 0.491 | 4.040 / 4.610 | 46.281 / 48.476 |
| Start a child | 0.406 / 0.447 | 3.668 / 4.364 | 42.329 / 44.790 |
| Commit new child | 0.428 / 0.474 | 3.915 / 4.436 | 44.665 / 46.797 |
| Undo insertion | 0.326 / 0.344 | 3.362 / 3.693 | 39.560 / 41.634 |
| Draw overview directly | 6.523 / 6.775 | 58.107 / 59.019 | 381.216 / 392.202 |
| Draw prepared overview | 0.017 / 0.021 | 0.011 / 0.017 | 0.014 / 0.021 |
| Read from disk | 0.925 / 1.057 | 6.655 / 6.985 | 64.609 / 68.274 |
| Construct editor on reopen | 2.446 / 2.604 | 23.463 / 24.058 | 242.909 / 254.135 |

The synchronous run includes repeated draws before the detailed page arrives. At fitted size this still exceeds the 16.67 ms frame budget for 10,000 ideas. The 60 Hz qualification uses 1,000 ideas. The visibility test, local detail checks and full-resolution comparison use separate paths. The measured trees are tall, 3,566, 34,173 and 342,287 points high, with initial fitted scales near 19%, 1.98% and 0.20%.

### Setup

Single cold measurements in milliseconds from the matching runs. Some operations contain others. Avoid summing them. The preview writer includes rendering a new preview for each document. The longest of those writes, 867 ms, is a cost to consider when saving a large map.

| Work | 100 ideas | 1,000 ideas | 10,000 ideas |
| --- | ---: | ---: | ---: |
| Generate file | 0.04 | 0.37 | 4.40 |
| Validate | 0.07 | 0.52 | 6.09 |
| Measure labels | 0.72 | 6.20 | 69.50 |
| Arrange | 0.18 | 1.43 | 17.52 |
| Calculate geometry | 0.22 | 1.91 | 23.78 |
| Create drawing commands | 2.73 | 23.97 | 272.47 |
| Create editor | 2.62 | 24.21 | 244.36 |
| Cold fitted draw | 8.61 | 4.64 | 16.67 |
| Cold actual-size draw | 1.55 | 3.19 | 4.17 |
| Write with preview | 17.07 | 105.10 | 866.97 |
| Build overview | 6.71 | 57.70 | 391.21 |

### Memory

Each cell reports the process footprint / resident memory in MiB. Loaded and edited values come from the interaction run. Close measurements come from the separate retention run.

| Ideas | Loaded | After edits | After 5 closes | After 20 closes |
| --- | ---: | ---: | ---: | ---: |
| 100 | 16.4 / 69.7 | 41.5 / 94.9 | 20.7 / 76.6 | 21.3 / 77.2 |
| 1000 | 45.5 / 98.9 | 74.3 / 127.7 | 57.6 / 113.5 | 58.2 / 114.0 |
| 10000 | 278.6 / 380.1 | 434.6 / 536.1 | 119.8 / 500.5 | 120.2 / 500.8 |

All 60 close cycles released the tested document, editor, canvas and undo entry. For the largest map the footprint grew by 0.36 MiB from the fifth to the twentieth close. Footprint and resident memory describe different properties. Neither can rule out a leak in an unrelated workflow. These results cover the synthetic map editor workload. They do not establish performance for every theme, image collection, slide deck, 3D scene or simultaneous window count.

## Preparing for translations

English is the only shipping language. Use [Xcode’s String Catalog workflow](https://developer.apple.com/documentation/xcode/localizing-and-varying-text-with-a-string-catalog) for the interface. The app target emits localizable strings during compilation. Run `python3 script/localization.py` after a local Debug build using `script/xcode.sh`. It checks 54 extracted workspace and accessibility keys in 12 source files. Use static localized SwiftUI labels and `String(localized:)` for AppKit, including accessibility action names and hints. Use interpolation so a translator can change word order. Never translate a person’s text, an accessibility identifier, a saved enum value or a filename used for lookups.

Before adding another interface language, create and review catalogs for app and package resources. Inventory the remaining English messages, including exported reports, task details, menu options created from enum values, errors and help pages. Review plurals, dates, durations, dates in instructional text, local time conventions and number formatting separately from round-trip file syntax. Check every keyboard equivalent on the target keyboard. Give each of the 60 maps a separate language review, including captions, descriptions, speaker notes, worksheets and illustration text. Recheck wrapping, geometry, thumbnails and attribution. Avoid changing the language of an existing user document.

Test an expanded pseudolanguage, both reading directions, accessibility sizes, and localized VoiceOver speech with a speaker of the language before advertising support. The current layout tests exercise left-to-right and right-to-left environments. The editor adjusts space for the trailing overview and preserves authored map positions and images, following [Apple’s directionality guidance](https://developer.apple.com/design/human-interface-guidelines/right-to-left). Mixed Japanese and Arabic, a combining accent and a composed emoji survive a native and IMX round trip. Script support does not imply interface translation.

## Q4f rendering profiles

On 30 December 2026 UTC the development Mac repeated all four optimized runs after adding pixel alignment for smaller imported maps. To select a drawing profile, supply `PM_DISPLAY_MODEL=5.1.0` or `PM_DISPLAY_MODEL=6.0.0` to each of the four commands in the first section. Use a separate output directory per profile. Supply the matching `--model` to `response_gate.py`. Both defaults are `native`. Each run records the actual identifier and idea count for all three sizes. The input is synthetic. See [C1b](../Release.md#c1b-exercise-the-editing-surface-on-the-private-corpus) for the actual imported maps.

The same 1,240 × 760 point canvas at 2× drew all 900 movements and 90 renames per profile. Every timing is in milliseconds. Navigation covers the five 1,000-idea sequences. The setup and rename columns list the three map sizes in ascending order. The last column gives the maximum rename time on the largest map.

| Drawing model | Draws/s range | Slowest movement p95 | Setup time | Rename p95 | Max |
| --- | ---: | ---: | ---: | ---: | ---: |
| Native | 59.991–60.097 | 7.57 | 252 / 203 / 478 | 20.09 / 27.91 / 80.54 | 134.34 |
| 5.1.0 | 60.003–60.075 | 7.43 | 267 / 208 / 465 | 19.50 / 23.05 / 81.72 | 81.79 |
| 6.0.0 | 59.991–60.085 | 7.50 | 269 / 210 / 479 | 20.23 / 20.46 / 90.57 | 92.35 |

Synchronous edit and post-edit paint times reached at most 54.95 ms at the 95th percentile. This excludes the SwiftUI refresh. In 180 open and close cycles, all tracked references were released. On 10,000 ideas, the process footprints after the fifth and twentieth close were 119.72 and 120.09 MiB for native, 213.38 and 213.80 MiB for 5.1.0, and 208.66 and 209.03 MiB for 6.0.0. The higher retained process memory for the imported profiles is a cost of the additional work. Weak reference checks cover the named objects only.
