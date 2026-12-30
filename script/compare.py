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
    args = parser.parse_args()
    records = json.loads((args.output / "results.json").read_text())
    if not records:
        raise ValueError("Missing results")

    def score(pair):
        num, r = pair
        path = Path(r["path"])
        nested = Path(*path.parts[1:])
        if nested.parts[0] not in ("en", "ja"):
            nested = Path("en") / nested
        thumbnail = (args.previews / nested.with_suffix(".png")).resolve()
        surface = pixels(args.output / r["render"])
        result = metrics(pixels(thumbnail), surface)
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
    print(f"{passed} of {len(scores)} passed numerical limits")
    exact = sum(r["blankRows"] == 0 for r in scores)
    print(f"{exact} exact intrinsic sizes, {len(scores) - exact} differ by one white row")
    if passed != len(scores):
        raise SystemExit(1)


if __name__ == "__main__":
    main()
