"""Package the development renderings from minda-check for offline review."""
import argparse
import csv
import json
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile


ROOT = Path(__file__).resolve().parents[1]
ORIGINALS = ROOT / "Packages/MindaKit/Sources/MindaExamples/Originals"
FIELDS = ("learning business science technology earth health growth projects creative money society living").split()
FIELD_NAMES = ["Education", "Business", "Science", "Technology", "Environment", "Health",
               "Personal development", "Project management", "Creative work", "Economics", "Society", "Lifestyle"]
VIEWS = {"Brainstorm": "brainstorm.png", "Bubble Web": "web.png", "Bubble Groups": "groups.png",
         "Organisational Chart": "organization.png", "Radial Map": "radial.png", "Time Map": "time.png",
         "Project Management": "gantt.png", "3D Map": "space.png", "Presentation": "slides.pdf"}


def review(out):
    with (out / "index.csv").open(encoding="utf-8") as index:
        rows = list(csv.DictReader(index))
    if len(rows) != 60:
        raise ValueError("Use a complete proof directory")
    examples = []
    for field, name in zip(FIELDS, FIELD_NAMES):
        for item in json.loads((ORIGINALS / (field + ".json")).read_text(encoding="utf-8")):
            row = rows[len(examples)]
            key = item["id"]
            if key != row["Key"] or row["Field"] != field or not key.isalnum():
                raise ValueError("Proof order differs from the catalog")
            files = {"Mind Map": "png", **{v: VIEWS[v] for v in item["views"]}, "Illustration": "art.png"}
            files = {label: key + "." + suffix for label, suffix in files.items()}
            files["IMX preview"] = "Reopened/" + key + ".png"
            for path in [*files.values(), key + ".pdf", key + ".imx", key + ".gallery.png"]:
                if not (out / path).is_file() or not (out / path).stat().st_size:
                    raise ValueError("Missing proof " + path)
            examples.append(dict(item, field=name, proof=files, stats=row))
    if len(examples) != len(rows):
        raise ValueError("Incomplete collection")
    destination = out / "Editable Maps.zip"
    with ZipFile(destination, "w", compression=ZIP_DEFLATED, compresslevel=3) as bundle:
        for item in examples:
            native = out / (item["id"] + ".petaminda")
            if not native.is_dir() or native.is_symlink():
                raise ValueError("Missing native document " + native.name)
            for path in sorted(native.rglob("*")):
                if path.is_symlink():
                    raise ValueError("Unexpected link in native document")
                if path.is_file() and not path.name.startswith("."):
                    bundle.write(path, "Editable Maps/" + path.relative_to(out).as_posix())
        bundle.write(ROOT / "LICENSES/CC-BY-SA-4.0.txt", "Editable Maps/CC-BY-SA-4.0.txt")
    template = Path(__file__).with_name("example_review.html").read_text(encoding="utf-8")
    data = json.dumps(examples, ensure_ascii=False).replace("<", r"\u003c")
    (out / "Review.html").write_text(template.replace("/*EXAMPLES*/[]", data), encoding="utf-8")
    print("Verified", len(examples), "documents and", sum(len(m["views"]) for m in examples),
          "additional workspace renderings")


if __name__ == "__main__":
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("proof_directory", type=Path)
    review(args.parse_args().proof_directory)
