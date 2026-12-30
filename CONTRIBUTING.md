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
| MindaCheck | Optional offline corpus validation |
| PetaMindaTests and PetaMindaUITests | App and end-to-end tests |

Use synthetic test data you can share. Keep private files, screenshots of third-party content, local paths, credentials, code from other products, recovered assets and signing identities out of issues and patches. Include provenance and license for any new artwork. Submit contributions under the applicable [project licenses](NOTICE.md).

## Verification

Run `script/verify.sh --ui` on a Mac. For a focused GUI check run `script/ui-check.sh independentWindows`. These scripts set up a temporary folder of independent exchange files, removed after the test. The package and app tests also run separately without the GUI suite.

An optional file compatibility run accepts a directory containing IMX and IMTX files you own. Use an empty output directory outside the public source tree. This creates PNG renderings and a JSON report. Treat them as private.

```sh
swift run --package-path Packages/MindaKit -c release minda-check "$INPUT" "$OUTPUT"
```

The optional comparison script uses Python 3, Pillow, NumPy, SciPy and scikit-image. Use `python3 script/compare.py "$REFERENCE_PNGS" "$OUTPUT"` with reference previews in language and category subdirectories. This reads the original and rendered surfaces at their existing sizes. It writes local metrics and a review page. A failed comparison returns a nonzero exit code. This check requires separate reference material. It does not run as part of the public tests.
