# Contributing

Pick an open item from the [delivery register](specs/Roadmap.md). Describe the user-visible behavior and failure cases in a short contract under `specs`. Add a failing test, implement the behavior and record the result, environment and remaining limits in the [verification ledger](specs/qa/Progress.md).

Use Swift 6 and the standard macOS document, undo, menu and accessibility systems. Keep SwiftUI responsible for the window and inspector. AppKit handles the canvas and responder chain. Keep the rendering and graph modules usable without a window server. Apply [Apple's design guidance for macOS](https://developer.apple.com/design/human-interface-guidelines/designing-for-macos).

| Location | Responsibility |
| --- | --- |
| PetaMinda | Native app, input, windows, documents and commands |
| Packages/MindaKit/Sources/MindaCore | Graph values, indexing, validation and operations |
| MindaFiles | Versioned native packages and interchange readers |
| MindaGeometry | Layout, curves and coordinate transforms |
| MindaRender | Display lists, typography and image output |
| MindaExamples | Student map recipes, original illustrations, activities and editable copies |
| MindaCheck | Optional offline corpus validation |
| PetaMindaTests and PetaMindaUITests | App and end-to-end tests |

Use synthetic test data you can share. Keep private files, screenshots of third-party content, local paths, credentials, code from other products, recovered assets and signing identities out of issues and patches. Include provenance and license for any new artwork. Submit contributions under the applicable [project licenses](NOTICE.md).

## Changing a student example

Start with the [student collection specification](specs/ExampleRevision.md). Edit the relevant field in [Originals](Packages/MindaKit/Sources/MindaExamples/Originals) and the matching drawing in MindaExamples. Keep the topic key stable for revisions. Give a replacement topic its own key. After rearranging branches, check both ends of every connection and task dependency. Their indices follow the map in preorder, beginning with the centre at zero.

Update the [topic register](specs/Topics.md), [artwork record](specs/Artwork.md) and [per-map checks](specs/qa/Examples.md). Inspect any changed artwork before updating its digest in [Assets.json](specs/qa/Assets.json). Compare with `python3 script/source_check.py --inventory` and run `python3 script/source_check.py`. Generate the [offline gallery](README.md#review-the-student-collection-offline), try the exercise in an editable copy and inspect the print and IMX previews. Keep generated proofs under the ignored `build/` directory.

## Verification

Run `script/verify.sh --ui` on a Mac. For a focused GUI check run `script/ui-check.sh independentWindows`. These scripts set up a temporary folder of independent exchange files, removed after the test. The package and app tests also run separately without the GUI suite.

Record the paired gallery session separately from the isolated window scenarios. The paired session repeats the hosted tests. Report the actual counts for the revision under review. Keep accessibility automation, AppKit marked-text tests and simulated display routing separate from the [five live checks](specs/qa/Qualification.md#live-checks). A skipped check stays unverified.

For a documentation update, run `python3 -B script/source_check.py` from the repository root and check the staged diff with `git diff --cached --check`. Identify the tested application revision when publishing results in a later documentation commit. Keep reports, exported documents and locally signed apps outside Git.

An optional file compatibility run accepts a directory containing IMX and IMTX files you own. Use an empty output directory outside the public source tree. This creates PNG renderings and a JSON report. Treat them as private.

```sh
swift run --package-path Packages/MindaKit -c release minda-check "$INPUT" "$OUTPUT"
```

The optional comparison script uses Python 3, Pillow, NumPy, SciPy and scikit-image. Use `python3 script/compare.py "$REFERENCE_PNGS" "$OUTPUT"` with reference previews in language and category subdirectories. This reads the original and rendered surfaces at their existing sizes. It writes local metrics and a review page. A failed comparison returns a nonzero exit code. This check requires separate reference material. It does not run as part of the public tests.

To repeat the additional **editable canvas** check on the full private corpus, point `INPUT` at the two IMTX catalogs’ directory and `NEW_OUTPUT` at a new directory outside it. The output’s parent must exist. The optimized harness runs on a Mac with a display. It strips each stored picture of the whole map, draws the editor at two backing scales and two fitted sizes, edits the central idea, saves, reopens and undoes. A stored preview can supply the comparison surface dimensions. It never supplies drawing content. No Windows installation is run.

```sh
python3 script/test_compare.py
script/bench-map.sh --canvas "$INPUT" "$NEW_OUTPUT"
python3 script/compare.py --canvas --count 60 "$REFERENCE_PNGS" "$NEW_OUTPUT"
```

For a different number of private maps, use the known count for your collection. Keep the entire output folder private, including `review.html` and `metrics.json`, which can contain absolute file URLs. Inspect the side-by-side previews, overlays, differences, fitted `standard` and `retina` surfaces and the `retina-proof` images before accepting a renderer change. The [visual checks](specs/VisualFidelity.md) apply to every individual map.
