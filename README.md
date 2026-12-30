# PetaMinda

A native, offline mind mapping app for macOS. Start a map, press Tab to add ideas, or open an IMX map as an editable copy. Work stays on your Mac.

**Source preview · 0.1.0**

This preview includes a native document editor, an IMX and IMTX browser, an original rail-trip example and a renderer checked against 60 English and Japanese maps. IMX export, additional workspaces and the full example library remain in development. This preview has no Windows runtime validation. Keep the originals of important files.

## Build and run

Use a Mac with macOS 27.3 or later and Xcode 27.3 with its command-line tools. Open `PetaMinda.xcodeproj`, choose the PetaMinda scheme and My Mac, then run. You can also use Terminal from the project root.

```sh
./script/build_and_run.sh
```

The first build resolves the pinned ZIPFoundation package from GitHub. The app itself runs offline. The build scripts sign locally with no paid developer account or development team. There is no prebuilt or notarized download.

## Try it

* Choose **Try This Map** to explore a short journey. Choose **New Mind Map** to begin with a central idea.
* Choose **File → Import Map or Collection…** and select an IMX or IMTX file. Select a template to make a new copy. A map opens in a new native window.
* Double-click an idea or press Space to edit it. Return confirms your changes. Escape cancels.
* Save with Command-S. The new `.petaminda` package contains a versioned graph, the map's resources and a preview generated from the document. Imported files stay unchanged.

| On the canvas | Action |
| --- | --- |
| Tab, Option-Tab, Return | Add a child, a box, or a sibling |
| Arrow keys | Select a nearby idea |
| Shift-click or Command-click | Extend or reduce a selection |
| Drag an idea | Move it with its descendants |
| Drag the background, two-finger scroll | Pan |
| Pinch, Command-Plus, Command-Minus | Zoom |
| Command-0, Command-1 | Fit the map or use actual size |
| Option-Command-O, Option-Command-I | Toggle the outline or inspector |
| Command-Z, Shift-Command-Z | Undo or redo |

The English interface supports Unicode map text. See the [font substitutions](specs/VisualFidelity.md) and [original icon equivalents](specs/MarkerTable.md). The editor supports a subset of legacy styling. Unsupported data can be retained for future work without becoming editable. Protected files are unsupported.

## Development

```sh
./script/verify.sh --package
./script/verify.sh
./script/verify.sh --ui
```

The first command tests the Swift package and enforces the coverage limits. The second also builds Debug and Release, runs app tests and checks local signing and sandbox entitlements. The third includes GUI tests and needs an unlocked Mac with Xcode automation available. The UI tests use temporary, independently authored files. Logs and Xcode results stay under `build/`.

Read the [roadmap](specs/Roadmap.md), [quality gates](specs/Quality.md), [test ledger](specs/qa/Progress.md) and [contribution guide](CONTRIBUTING.md). No Windows installation or proprietary test corpus is needed to build, run or test the published sources.

## License

PetaMinda is an independent project. Code and documentation are [GPL-3.0-only](LICENSE). Original examples and artwork are [CC BY-SA 4.0](LICENSES/CC-BY-SA-4.0.txt). See [credits and third-party notices](NOTICE.md).
