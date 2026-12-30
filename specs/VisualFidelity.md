# M04 · Rendering fidelity

## Scale and framing

R01. Drawing starts with graph-space geometry. A preview measures its full bounds at document scale, chooses a uniform scale capped by the longer dimension, then measures again at the chosen scale. Preserve the expanded selection margin, marker and shadow allowances, branch-bearing labels, rotated media and decorations. Compare at reference dimensions with the same general camera rule across the corpus. Legacy version differences use model metadata alone. Permit intrinsic preview generation without the original PNG or its dimensions. Keep paper and device scale separate.

R02. Standard branch width depends on branch depth, whether the branch continues, and the map graphics options. A style can specify a constant width. Distinguish user-defined widths from inherited line weights. Preserve outline taper at forks and the connection to a decorated box. Resolve all manual guides using signed offsets and compute endpoints against the shape border. Handle degenerate, empty and hidden states.

## Presentation

R03. Image geometries that are children of vertices use their local origins. A relative image on a curve uses a signed normal displacement and local adjustment. Treat image rotation and label offsets independently. A box may reserve space for art on one side. Fit central and boxed text to the available interior using word or character wrapping. Support explicit line breaks, case conversions, orientation, text color and matching rich text runs. Test with long unbreakable words, idiographic text, Latin, combined glyphs and mixed text. Conform the hit region and printed bounds to the visible shape.

R04. Place shaped glyphs on a baseline offset from the stroked edge. Derive advances, tangent rotations, inter-glyph spacing, central overlap and icon reservations from that offset path. Left-side labels run in reading order. Document system substitutions. Use platform font fallback when an installed font lacks characters.

R05. Support the geometric outlines in the source format, including bracket, ellipse, wave, callout, cloud, star and explosion shapes, both capped and tapered strokes, and arrow relationships. Unembedded catalog pictures use independently authored equivalents. Provide meaningful labels for markers. Every icon present in the corpus needs a documented mapping. A generic placeholder is an outstanding issue.

## Verification

* Extend geometry and render tests first. Verify scale, line breaks, box decoration extents, branch weight, badges, image placement, label curvature and an unchanged graph across drawing.
* Exercise the numerical comparison itself with a perfect drawing, translations, changed colors, missing content and invalid surfaces. Compare at native resolution before any display scaling. Check the gallery sizes visually as well.
* Run the release renderer on every reference map twice, one copy stripped. Compare with the original using the fixed limits in [Quality](Quality.md). Publish only after the complete gate. Keep private comparison outputs out of source and binaries.
* Record imported structure, quantitative results, substitution decisions, review evidence and any exceptions. A clipped label, missing object or wrong branch is a failure even when the aggregate image scores pass.

## Styled title supplement

Close inspection of center labels exposed embedded bold tags and paragraphs with unclosed spans that a scan of direct text children missed. In particular, a single title can use three colors and multiple paragraph breaks. Preserve the original interop string. Parse only known local text features, with bounded work and no web or attributed HTML loader. Support line breaks, HTML escapes, font size, face, weight, color, underline and italic. Use the original plain-text field for disagreement. Keep plain titles editable and never display stale imported runs after an edit. Persist attached styles in the native document. Test omitted end tags, malformed data, empty paragraphs, mixed type sizes, misleading source text, per-run painting and plain title edits.

## Decoration and relationship supplement

Include the tail within the hit region of a speech bubble. Preserve corner rounding and the full extent of radial spikes. A relationship with no saved handles follows a shallow arc away from its central idea. Explicit handles take precedence, including negative and out-of-range chord fractions. Preserve zero-length safety. Test both sides, near-coincident endpoints, sharp and rounded corners, and handle precedence.

For diagnostics, report the projected label, body, marker and picture rectangles in the private corpus results. These may help locate discrepancies after a complete render. The score covers all pixels of the original-sized artboard regardless of those rectangles.

## Letter spacing

At legacy preview sizes, check for horizontal device advances in the installed Core Text face. Read them using the [OpenType hdmx specification](https://learn.microsoft.com/en-us/typography/opentype/spec/hdmx). Validate record lengths, glyph count and row bounds, fall back to rounded natural advances when unavailable, and preserve nonspacing marks. Native text retains continuous shaping. The old previews leave extra clearance on tapered branches in proportion to the tip radius. Check both a uniform stroke and a taper and ensure the layout scale adjusts the preview measurement consistently. Do not move any rendered output based on a comparison with a reference.

The system faces for Arial, Arial Unicode MS, Verdana, Tahoma, Impact and Trebuchet MS are used when installed. Substitute Arial for Dialog or SansSerif, Hiragino Sans W4 for MS UI Gothic and MS PGothic, Hiragino Sans W3 for Meiryo, Chalkboard SE for Segoe Print, Avenir Book for Century Gothic, Helvetica for Calibri and Arial Bold for Aharoni. Use Core Text fallback for additional characters. No typefaces or font data ship with the app.

## Product preview path

Read IMTX thumbnails by importing each embedded IMX and rendering it from the same model and intrinsic camera as the independent checker. A native save from an imported file must render that camera again after any edit. Continue using the full-resolution canvas and larger padded preview for newly authored maps. If a large document cannot produce a thumbnail at a requested size, preserve its contents and leave the optional preview absent. Test a synthetic file with an unrelated preview, followed by an edit, and compare the exact saved preview to the shared renderer.

## Asset sampling and marks

For imported preview images, round both edges in the scaled document grid independently and interpolate the pixels linearly without altering the position of the rotation center. Leave native and interactive coordinates continuous. Validate the snap on a fractional rectangle and a nonintegral camera origin. Maintain enough space at the central idea for widely tracked labels. The legacy triangular warning substitution was visually misleading for the circular hazard mark. Use a newly drawn trefoil with a descriptive name.

## Branch shadows

Imported presentation styles with shadows use a separate flat gray silhouette below the branches. In a preview it is displaced two pixels to the right and three pixels down. Its taper maintains a minimum width proportional to the original document-space displacement. Preserve constant-width rules. Drawing this layer must leave branch endpoints and selection unchanged. The shadow is absent when disabled. The native theme can continue to use a soft shadow.

## Sampling a legacy curve

A stored artwork pin uses the chord-length parameter of the source spline and the normal of its local display segment. Preserve the two modes of geometry. Use continuous document geometry for editing. A preview may subdivide more at bends, using a view-dependent tolerance below half a pixel. Preserve both endpoints, cap work on huge or pathological input, interpolate a straight line exactly, check interior tangents on a known bend and verify mirrored behavior. The same sampling applies to all imported maps. It takes no image data or example identifiers.

## Fractional paper origin

An item can have whole-pixel document edges and still land at fractional coordinates when the paper origin is applied. Thin table lines revealed a systematic snap to the nearest raster grid. Render small embedded assets in the sRGB preview with explicit bilinear samples at device-pixel centers. Interpolate premultiplied color, preserve clear areas outside the rotated rectangle and use the normal Core Graphics path if a surface exceeds the sampling budget. Check an identity image, a fractional edge, orientation, transparency, malformed sizes and a rotation. Reference images are never a sampling input.

## Proportional fallback

For Japanese system sans substitutes, keep ideographs on the standard square and make kana, paired punctuation, numerals and Western characters proportional. Use the size and character run for spacing decisions. Keep the original Unicode string and use Core Text's glyph indices so that surrogate pairs and marks remain associated. Validate mixed-script advances and separate pure ideographic text. Check the interaction between legacy caption clearance, strokes and the measured paper. Review icons with high repetition at nominal size, including the seven days of the week.

Classic branches reserve a whole-point tip margin, with 24-point icons and four points between them. Keep the margin consistent at all screen scales. Interior glyphs and icon spacing must not affect the terminal coordinate. Recheck numeric, Western and Japanese labels at caption sizes.

## Terminal boxes and line metrics

An imported box with no exposed descendants ends a taper. A continuing box retains the fork weight. The label in a branch box needs room for its handle. Reserve fifteen points on the aligned side, including room already allocated by the layout for an illustration. Treat the speech bubble's point as exterior decoration, position its text inside the body, and protect its left and right margins at a narrow width. Check continuation, branch endpoints and both sides of a left-aligned box. Estimate the missing proportional Gothic line metrics from a square em and scaled two-point draw allowance, with separate treatment for uniform strokes.

At 12 pixels per em and below, the proportional Gothic caption allowance already includes its half-pixel stroke adjustment. Apply it only once. Test the boundary at a nonintegral camera scale. Keep normal-width accented, kana and ideographic text aligned in continuous layouts as well as the pixel presentation.

## Intrinsic paper edge

Preserve the twelve-point lower clearance for the branch endpoint control, rounded to the nearest device row. Its allowance is independent of the clipping region of a line stroke or badge. Test a blank terminal below a central idea, a marker on that tip, and a view below full scale. Record any residual blank paper sizes separately from the fixed comparison surface. Verify that trimming the paper to the shipping preview size never clips visible marks.

## Gallery review refinements

In the older document layouts, a plain central caption on top of an illustration must leave room for the picture on both sides. Honor an explicit spacing instruction first. Otherwise preserve a tenth of the text frame on each side of a plain caption and allow room for the last line’s descenders. Keep explicit rich captions, new maps and ordinary boxes independent of this convention. Verify the effect using a wrapping title.

Round cloud lobes should surround the whole box, including the corners and narrow ends. Keep their silhouette inside the click target, cap the number of lobes on large boxes and check the join at the base of each lobe. Use red for the exclamation badge, retaining blue for the neutral symbols. Recheck affected gallery pairs and the marker sheet.

## Editable canvas

[Release check C1b](Release.md#c1b-exercise-the-editing-surface-on-the-private-corpus) measures the AppKit editor separately, with its own editable document and camera. At reduced scale the image layer aligns typography, picture bounds and curves for the screen’s actual pixels. This work runs on an immutable scene away from the main actor. While moving, the editor reuses a nearby page or shows the continuous scene. Selection, dragging and guides use the continuous geometry. Rebuild the page after edits and when display resolution changes. A highly magnified map retains continuous type and shapes.

For a picture reduced by more than two in either dimension, test the area missed by a linear sample. Accumulate premultiplied components in each pixel’s footprint in the original picture coordinates. Preserve an edge if the neighboring samples already represent its contrast. Restore any additional coverage outside that local range, including a single narrow stroke. Bound the input, output and cost of elongated reductions. If sampling cannot run, draw the picture with the normal system operation.

Independently score the original comparison pixels at 1× and 2×. Require an exact match throughout the common area of the intrinsic and reference-sized 1× drawings. Accept a single blank paper row at the lower edge. The two fitted views must show complete content with a clear margin. Check color, placement, lettering, line art, thin table rules and editable substitutions across all views. The [private diagnostic](../CONTRIBUTING.md#verification) is separate from the app.
