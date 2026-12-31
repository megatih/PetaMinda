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

31 December 2026. All sixty student illustrations use original Core Graphics drawings with transparent backgrounds. Each scene has its own composition in the corresponding field’s Swift source. Small reusable objects, textures and pigments are shared. The twelve featured PNGs are 1,024-pixel exports of the same drawing source. Reproduce a feature with the development command `minda-check --illustration spm spm.png`, substituting its key. The remaining 48 render at 768 pixels on demand. Each document carries an editable image and alternative text, with an independent text caption. The student activities and drawings use CC BY-SA 4.0.

| File | Subject |
| --- | --- |
| `spm.png` | Three paths lead from a graduation cap to two schools and a design pencil. |
| `debateTrip.png` | A trophy stands behind a bag, a badge and a notebook, with a gold coin to one side. |
| `plates.png` | Arrows point away from an opening ridge on a cutaway globe. |
| `laptops.png` | Laptops show homework, code and a film above a single coin. |
| `beach.png` | Three curving shorelines meet the sea below a row of houses. |
| `sport.png` | Team photos show fewer players beside a football. |
| `president.png` | A student with a club badge stands between members, a calendar and a robot model. |
| `yearbook.png` | Photos, a clock and a stack of illustrated yearbook pages. |
| `memories.png` | A gold-rimmed coin holds a sunny coast beside a face. |
| `trade.png` | Matching clocks sit above a solar panel and desks with trade arrows between them. |
| `groupChat.png` | A group conversation branches into support, a trusted adult and privacy. |
| `moving.png` | A calendar bridges a suitcase and a group of friends in front of a globe. |

## Illustrated subjects

The [student collection](Topics.md) lists the actual illustrations and editable captions. Secondary pictures come from PetaMinda’s own object library. The light curve, campus route and festival mark each use native sketch objects.

## The README map

`Artwork/After-SPM.png` is a development render of the education map “My path after SPM”. It uses the live example data, the central illustration above and native vector markers. It is documentation only.
