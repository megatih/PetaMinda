#!/usr/bin/env python3
"""Score sRGB comparison surfaces. Reads pixels only. No registration or resizing."""
import argparse
import html
import json
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from statistics import median
from urllib.parse import quote

import numpy as np
from PIL import Image
from scipy.ndimage import maximum_filter
from skimage.metrics import structural_similarity

DISK = np.fromfunction(lambda y, x: (x - 2)**2 + (y - 2)**2 <= 4, (5, 5))


def pixels(path):
    with Image.open(path) as surface:
        rgba = np.asarray(surface.convert("RGBA"), dtype=np.uint16)
    rgb, a = rgba[:, :, :3], rgba[:, :, 3:4]
    return (255 - ((255 - rgb) * a + 127) // 255).astype(np.uint8)


def check_tile(surface, tile):
    """Verify the real native-size tile, separately from the unmodified full-board score."""
    gap = int(tile.shape[0] - surface.shape[0])
    if abs(gap) > 1 or tile.shape[1:] != surface.shape[1:]:
        raise ValueError("The gallery changed the paper size")
    overlap = min(surface.shape[0], tile.shape[0])
    if not np.array_equal(tile[:overlap], surface[:overlap]):
        raise ValueError("The gallery moved or repainted content")
    if np.any(surface[overlap:] != 255) or np.any(tile[overlap:] != 255):
        raise ValueError("A nonblank row is clipped")
    return gap


def metrics(target, actual):
    for surface in (target, actual):
        if (surface.ndim != 3 or surface.shape[-1] != 3 or surface.dtype != np.uint8
                or min(surface.shape[:2]) < 7):
            raise ValueError("Use an RGB 8-bit surface of at least 7 by 7 pixels")
    if target.shape != actual.shape:
        raise ValueError(f"Dimensions differ: {target.shape} vs {actual.shape}")
    # Detect colored ink and dark antialiased marks on the white artboard.
    t = target.min(axis=2) < 231
    a = actual.min(axis=2) < 231
    if not t.any() or not a.any():
        raise ValueError("Empty artboard")
    precision = np.count_nonzero(a & maximum_filter(t, footprint=DISK)) / a.sum()
    recall = np.count_nonzero(t & maximum_filter(a, footprint=DISK)) / t.sum()
    f1 = 2 * precision * recall / max(precision + recall, 1e-12)
    ssim = structural_similarity(target, actual, channel_axis=2, data_range=255)
    return dict(precision=float(precision), recall=float(recall), f1=float(f1),
                ssim=float(ssim), passed=bool(f1 >= 0.93 and ssim >= 0.95))


def source_name(value):
    path = Path(value)
    if not path.parts or path.is_absolute() or ".." in path.parts or path.suffix.lower() != ".imx":
        raise ValueError("Invalid map name")
    if len(path.parts) == 1:
        return path.with_suffix(".png")
    nested = Path(*path.parts[1:])
    if nested.parts[0] not in ("en", "ja"):
        nested = Path("en") / nested
    return nested.with_suffix(".png")


def check_records(records, expected=None):
    if not records or (expected is not None and len(records) != expected):
        raise ValueError("Wrong number of maps")
    seen = set()
    for number, row in enumerate(records, 1):
        if row["render"] != f"{number:03d}.png" or row["path"] in seen:
            raise ValueError("Repeated or out-of-order map")
        source_name(row["path"])
        seen.add(row["path"])


def check_fitted(surface, width, height):
    if surface.shape != (height, width, 3) or surface.dtype != np.uint8:
        raise ValueError("Unexpected viewport size or channels")
    paper = surface[0, 0]
    if not np.any(surface != paper):
        raise ValueError("Empty fitted view")
    for edge in (surface[:4], surface[-4:], surface[:, :4], surface[:, -4:]):
        if np.any(edge != paper):
            raise ValueError("Content reaches the edge of the fitted window")


def canvas_metrics(target, standard, retina):
    first = metrics(target, standard)
    second = metrics(target, retina)
    return {**first, "retina": second, "passed": first["passed"] and second["passed"]}


def report(directory, scores):
    body = ['''<!doctype html><html lang="en"><meta charset="utf-8">
<title>Private PetaMinda rendering checks</title>
<style>
:root{font:15px -apple-system,sans-serif;background:#f0f2f4;color:#12273d}
body{margin:25px}article{padding:16px;background:white;margin:15px 0;border-radius:12px}
.views{display:grid;grid-template-columns:1fr 1fr;gap:10px;align-items:center}
.views img{max-width:100%;background:white}a{color:#0a746d}b{color:#c3512b}
header{position:sticky;top:0;background:#f0f2f4e8;padding:12px;backdrop-filter:blur(20px);z-index:2}
select{font:inherit}body.slide .views, body.diff .views{display:grid;grid-template-columns:1fr}
body.slide img,body.diff img{grid-area:1/1;max-width:100%}
body.slide img:last-child{clip-path:inset(0 0 0 var(--split,50%))}
body.diff img:last-child{mix-blend-mode:difference}
body.slide .views,body.diff .views{isolation:isolate}article{scroll-margin-top:58px}
body.small .views img{width:250px}
body.medium .views img{width:440px}
</style><header><label>Review <select onchange="document.body.className=this.value">
<option value="">Side by side</option><option value="slide">Overlay</option>
<option value="diff">Difference</option><option value="small">250 px previews</option>
<option value="medium">440 px previews</option></select></label>
<input aria-label="Overlay divider" type="range" oninput="document.body.style.setProperty('--split',this.value+'%')">
Reference first, live rendering second. <select aria-label="Choose example" onchange="location.hash=this.value">''']
    for r in scores:
        body.append(f'<option value="{r["num"]}">{r["num"]} {html.escape(r["path"])}</option>')
    body.append('</select></header>')
    for r in scores:
        title = html.escape(r["path"])
        result = "Passed" if r["passed"] else "<b>Review</b>"
        body.append(f'<article id="{r["num"]}"><h3>{r["num"]} {title}</h3>{result} · '
                    f'F1 {r["f1"]:.4f} · SSIM {r["ssim"]:.4f}<div class="views">'
                    f'<img alt="Original" loading="lazy" src="{html.escape(r["target"])}">'
                    f'<img alt="Rendered" loading="lazy" src="{quote(r["render"])}"></div></article>')
    (directory / "review.html").write_text("\n".join(body) + "</html>")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("previews", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--jobs", type=int, default=3)
    parser.add_argument("--count", type=int, help="require this many distinct maps")
    parser.add_argument("--canvas", action="store_true", help="verify both device scales and fitted windows")
    args = parser.parse_args()
    records = json.loads((args.output / "results.json").read_text())
    check_records(records, args.count)

    def score(pair):
        num, r = pair
        thumbnail = (args.previews / source_name(r["path"])).resolve()
        if not thumbnail.is_relative_to(args.previews.resolve()):
            raise ValueError("Reference lies outside the selected directory")
        target = pixels(thumbnail)
        surface = pixels(args.output / r["render"])
        if args.canvas:
            retina = pixels(args.output / "retina-proof" / r["render"])
            result = canvas_metrics(target, surface, retina)
            check_fitted(pixels(args.output / "standard" / r["render"]), 740, 490)
            check_fitted(pixels(args.output / "retina" / r["render"]), 2560, 1600)
        else:
            result = metrics(target, surface)
        tile = pixels(args.output / "gallery" / r["render"])
        result["blankRows"] = check_tile(surface, tile)
        return {**r, "num": num, "target": thumbnail.as_uri(), **result}

    with ThreadPoolExecutor(max_workers=args.jobs) as executor:
        scores = list(executor.map(score, enumerate(records, 1)))
    (args.output / "metrics.json").write_text(json.dumps(scores, indent=2, ensure_ascii=False))
    report(args.output, scores)
    passed = sum(r["passed"] for r in scores)
    for m in ("f1", "ssim"):
        values = [r[m] for r in scores]
        print(f"{m}: min {min(values):.4f} median {median(values):.4f} max {max(values):.4f}")
        if args.canvas:
            values = [r["retina"][m] for r in scores]
            print(f"2x {m}: min {min(values):.4f} median {median(values):.4f} max {max(values):.4f}")
    print(f"{passed} of {len(scores)} passed numerical limits")
    exact = sum(r["blankRows"] == 0 for r in scores)
    print(f"{exact} exact intrinsic sizes, {len(scores) - exact} differ by one white row")
    if passed != len(scores):
        raise SystemExit(1)


if __name__ == "__main__":
    main()
