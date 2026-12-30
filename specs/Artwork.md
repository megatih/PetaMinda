# Original artwork ledger

The PetaMinda team offers its original illustrations and example content under CC BY-SA 4.0, as described in the project notice. No reference media is shipped.

## Canopy

Built-in image generation, 30 December 2026. Saved as `PetaMinda/PetaMinda.icon/Assets/Canopy.png`. The Icon Composer source supplies a separate blue-green system gradient and adapts the foreground to platform masking. See [Apple's app icon guidance](https://developer.apple.com/design/human-interface-guidelines/app-icons/).

> Original macOS app icon foreground emblem for an elegant mind mapping tool. Square 1024x1024. Isolated on a genuinely transparent background with no backplate, no border and no shadow outside its silhouette. A bold simple abstract branching sapling, a smooth Y with four flowing tapered stems curling symmetrically from a single large ivory-white central circular node to four separate plump circular buds. Each pair branches out like a mind map left and right, higher and lower. The stems are bright porcelain white. Upper left bud yellow-gold, upper right bud mint green, lower left bud coral orange, lower right bud sky blue. Precise geometry, chunky, restrained, polished colored enamel with soft dimensional highlights, luminous studio lighting. Bold distinctive silhouette recognizable at small scale. All isolated parts touch a stem, front view, centered in the square, evenly spaced, roughly 75% of square. Will sit against deep blue-teal. No text, no lettering, no reflections on the ground, no surrounding square, no other objects.

## Marker illustrations

93 original vector drawings made in Swift and Core Graphics on 30 December 2026. The artwork is drawn directly by the application. The catalog also resolves earlier spellings on import. See [the substitution table](MarkerTable.md) and the public source in `Packages/MindaKit/Sources/MindaRender/Marker*.swift`. Verify at display sizes with the two marker sheets produced by `minda-check`.

## Objects and skies

On 30 December 2026 the 3D library was drawn from new procedural forms and color palettes. See the Swift drawings in `NatureAndStudy.swift`, `ToolsAndOffice.swift` and `TravelAndDiscovery.swift` under `Sources/MindaRender`. Each of the six categories has eight illustrations. Ten skies use original palette, light and gradient settings in `SpaceRenderer.swift` and `Shaders/Space.metal`. The visual designs, rendered artwork and derived mesh artwork are available under CC BY-SA 4.0. The implementation is GPL-3.0-only. No original application texture, model or geometry is required. Run `swift run minda-check --objects /tmp/petaminda-objects.png` in the package directory for a proof sheet.
