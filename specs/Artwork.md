# Original artwork ledger

The PetaMinda team offers its original illustrations and example content under CC BY-SA 4.0, as described in the project notice. No reference media is shipped.

## Canopy

Built-in image generation, 30 December 2026. Saved as `PetaMinda/PetaMinda.icon/Assets/Canopy.png`. The Icon Composer source supplies a separate blue-green system gradient and adapts the foreground to platform masking. See [Apple's app icon guidance](https://developer.apple.com/design/human-interface-guidelines/app-icons/).

> Original macOS app icon foreground emblem for an elegant mind mapping tool. Square 1024x1024. Isolated on a genuinely transparent background with no backplate, no border and no shadow outside its silhouette. A bold simple abstract branching sapling, a smooth Y with four flowing tapered stems curling symmetrically from a single large ivory-white central circular node to four separate plump circular buds. Each pair branches out like a mind map left and right, higher and lower. The stems are bright porcelain white. Upper left bud yellow-gold, upper right bud mint green, lower left bud coral orange, lower right bud sky blue. Precise geometry, chunky, restrained, polished colored enamel with soft dimensional highlights, luminous studio lighting. Bold distinctive silhouette recognizable at small scale. All isolated parts touch a stem, front view, centered in the square, evenly spaced, roughly 75% of square. Will sit against deep blue-teal. No text, no lettering, no reflections on the ground, no surrounding square, no other objects.

## Marker illustrations

93 original vector drawings made in Swift and Core Graphics on 30 December 2026. The artwork is drawn directly by the application. The catalog also resolves earlier spellings on import. See [the substitution table](MarkerTable.md) and the public source in `Packages/MindaKit/Sources/MindaRender/Marker*.swift`. Verify at display sizes with the two marker sheets produced by `minda-check`.

## Objects and skies

On 30 December 2026 the 3D library was drawn from new procedural forms and color palettes. See the Swift drawings in `NatureAndStudy.swift`, `ToolsAndOffice.swift` and `TravelAndDiscovery.swift` under `Sources/MindaRender`. Each of the six categories has eight illustrations. Ten skies use original palette, light and gradient settings in `SpaceRenderer.swift` and `Shaders/Space.metal`. The visual designs, rendered artwork and derived mesh artwork are available under CC BY-SA 4.0. The implementation is GPL-3.0-only. No original application texture, model or geometry is required. Run `swift run minda-check --objects /tmp/petaminda-objects.png` in the package directory for a proof sheet.

## Featured examples

Created 30 December 2026 UTC with built-in image generation. Twelve independent text prompts used transparency and no reference files. The original 1,254 × 1,254 RGBA outputs are in `Packages/MindaKit/Sources/MindaExamples/Originals/`. Reviewed each cutout and its small preview. All four outer edges stay below half opacity. Copyright in original contributions is offered under CC BY-SA 4.0. The example records provide editable alternative text.

For the exact prompt for a file, substitute its subject below for `{subject}` in this paragraph.

> Create one original editorial spot illustration for a beautifully illustrated educational mind-map collection. Square, 1024×1024, genuinely transparent background. Subject: {subject} Style: exceptionally legible little scene in a mid-century natural history handbook, painted cut-paper shapes with gentle gouache grain, subtle colored-pencil details, confident contours, a few charming imperfections, lively dimensional modeling using large graphic blocks of color, soft light from upper left. Rich petrol teal, deep midnight navy-blue, bright persimmon coral, honey ochre, cool mint and warm ivory. Keep it bold, warm, elegant, appealing at 160px. All important parts overlap in a single compact, centered cutout. About 84% of the square, generous clear alpha margin on every side. Strong readable silhouette; no ground, no border, no white sticker rim, no drop shadow, no background panel, no words, no letters or numbers, no logo, no watermark, no signature, no banners, no interface elements.

| File | Subject |
| --- | --- |
| `tutor.png` | An open school workbook with an ochre cover and cream pages, one big sharpened coral pencil, and a tiny friendly teal teaching robot with two bright eyes leaning over the binding. |
| `repair.png` | An iconic curved turquoise anglepoise desk lamp, switched on with a warm gold cone of light, with a little terracotta toolbox and a silver spanner resting below it. |
| `lunar.png` | A very textured ivory and blue-grey cratered moon, a small copper and white crew capsule with folded-out blue solar panels swooping alongside it, and a tiny teal Earth in the distance. One thin ochre hand-painted orbit arc. |
| `grid.png` | A cheerful teal electric hatchback seen from the front three-quarter angle, a small charging bollard beside it, a single thick orange cable and an ochre rooftop behind. A simple gold lightning shape sits above the roof. |
| `commons.png` | One gently expressive chestnut and cream shaggy long-horned yak with its calf on a small oval patch of rich grass dotted with golden wildflowers, two stylized mountain peaks behind. Show full body in profile, the whole yak is visible. |
| `club.png` | A round wooden table seen slightly from above set with a beautiful ochre teapot, two cups, a small loaf and a single sprig in a vase, two inviting teal and coral wooden chairs facing each other. |
| `portfolio.png` | A large open mustard-yellow artist’s portfolio case with a clasp, a stack of blue and cream work samples fanning out, a single paintbrush and a leaf-green sprout growing from its corner. The sheets are solid colors. |
| `sun.png` | A small charming two-storey terracotta schoolhouse with a teal front door and a cobalt grid of rooftop solar panels, a golden sun and a young tree. No signage, no flag, no lettering. |
| `film.png` | A small bright coral commuter ferry with a teal wheelhouse, a few clean white foam strokes, an amber setting sun and two distant seagulls. Beside it a short curling strip of blank analog film frames, forming a compact silhouette. |
| `coffee.png` | A wide cream ceramic cup with a teal handle and rich coffee, a beautiful simple leaf pattern in the foam, three coffee beans and a leafy sprig with red coffee cherries. Strong three-quarter silhouette with an ochre saucer. |
| `report.png` | A cobalt-blue ballot box with a single blank ivory ballot slipping into the slot, beside a large old fashioned coral radio broadcast microphone on its short stand. A tiny amber studio light glows above. Entire setup in one tight composition. |
| `rail.png` | A midnight-blue and turquoise sleeper train rounding a short curved track, warm gold light in its windows, two pine silhouettes and a large golden crescent moon. Compact three quarter view, nostalgic European travel-poster warmth. |

## Illustrated subjects

The remaining 48 example subjects were drawn with Core Graphics on 30 December 2026 UTC. Each print is a free-standing transparent illustration rendered at 768 × 768 with an sRGB palette, hand-placed curves, highlights and seeded grain. No input bitmaps or fonts are used. See `PaperStudio.swift`, `PaperDetails.swift`, `Prints*.swift` and `ExampleIllustration.swift` in `Packages/MindaKit/Sources/MindaExamples`. The drawings and rendered artwork are CC BY-SA 4.0 and the Swift implementation is GPL-3.0-only.

Run `swift run minda-check --illustrations /tmp/petaminda-illustrations.png` in the package directory to reproduce the proof sheet of 60. For a single picture use `swift run minda-check --illustration visitors /tmp/petaminda-visitors.png`, substituting a key from [Topics](Topics.md). Each subject has its own English alternative in the library. The preview thumbnails are generated from the editable map, separate from the image files.

## The README map

[Test an AI tutor](Artwork/Test-an-AI-tutor.png) by PetaMinda contributors, © 2026, is available under [CC BY-SA 4.0](../LICENSES/CC-BY-SA-4.0.txt). It is the unmodified 2,260 × 1,386 PNG drawing of the first [Education recipe](../Packages/MindaKit/Sources/MindaExamples/Originals/learning.json). The six main branches take a class from a first attempt to independent practice. They use a problem about buttons to show how to check a hint. This file stays in the documentation. The app creates the editable document and renders its thumbnails locally.

Reproduce the map with the [example proof command](qa/Examples.md#reproduce-the-checks) and find `tutor.png` in the resulting proof folder. On the release Mac, compare it byte for byte to this file. System fonts and framework versions can change rasterization elsewhere.

The [asset ledger](qa/Assets.json) records the SHA-256 value of each approved license file, icon source, cutout, example recipe and README image. It covers the approved source bytes. It cannot establish who created a work. See the origins and drawing methods above. Use `python3 script/source_check.py --inventory` to view a candidate ledger when updating artwork.
