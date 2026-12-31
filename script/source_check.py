"""Cross-check release source inputs, illustration credits and local documentation."""
from pathlib import Path
import argparse
import hashlib
import json
import re
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parents[1]
DOCS = ROOT / "specs"
EXAMPLES = ROOT / "Packages/MindaKit/Sources/MindaExamples"
ORIGINALS = EXAMPLES / "Originals"
LEDGER = DOCS / "qa/Assets.json"
LICENSES = ("LICENSE", "LICENSES/CC-BY-SA-4.0.txt", "LICENSES/ZIPFoundation.txt")
PREVIEW = DOCS / "Artwork/After-SPM.png"
ICON = ROOT / "PetaMinda/PetaMinda.icon/Assets/Canopy.png"


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def text(file):
    return file.read_text(encoding="utf-8")


def index(lines, pattern):
    entries = {}
    for line in lines:
        match = re.fullmatch(pattern, line)
        if match:
            key, *values = match.groups()
            require(key not in entries, f"Duplicate entry {key}")
            entries[key] = tuple(values)
    return entries


def compare(actual, approved):
    delta = sorted(k for k in set(actual) | set(approved) if actual.get(k) != approved.get(k))
    require(not delta, f"Review unrecorded or changed assets {delta}")


def inventory():
    # Review the output in a separate file before updating an approved record.
    inputs = [ROOT / name for name in LICENSES] + [ICON, PREVIEW]
    inputs.extend(p for p in ORIGINALS.iterdir() if p.name != ".DS_Store")
    result = {}
    for file in sorted(inputs):
        name = str(file.relative_to(ROOT))
        require(file.resolve() == file and file.is_file(), f"Invalid source {name}")
        result[name] = hashlib.sha256(file.read_bytes()).hexdigest()
    return result


def notices(notice):
    for token in ("PetaMinda contributors", "GPL-3.0-only", "CC BY-SA 4.0", "ZIPFoundation", *LICENSES):
        require(token in notice, f"Missing source credit for {token}")


def recipe(row, field, topic, review):
    key = row["id"]
    require(key == row["art"] and row["field"] == field, f"Wrong illustration or field for {key}")
    require(row["alt"].strip(), f"Missing illustration alternative for {key}")
    require((row["title"], row["purpose"]) == topic, f"Topic mismatch for {key}")
    require(review == row["title"], f"Review mismatch for {key}")


def examples():
    topics = index(text(DOCS / "Topics.md").splitlines(),
                   r"\| `(\w+)` \| (.+?) \| (.+?) \| (?:Original student scenario|.+https://.+) \|")
    reviews = index(text(DOCS / "qa/Examples.md").splitlines(),
                    r"\| (.+?) \(`(\w+)`\) \| .+ \|")
    titles = {key: title for title, (key,) in reviews.items()}
    artwork = text(DOCS / "Artwork.md")
    cutouts = index(artwork.splitlines(), r"\| `(\w+)\.png` \| (.+?) \|")
    images = {p.stem for p in ORIGINALS.glob("*.png")}
    require(len(images) == 12 and images == set(cutouts), "Missing featured artwork record")
    require(str(ICON.relative_to(ROOT)) in artwork, "Missing icon provenance")
    require(str(PREVIEW.relative_to(DOCS)) in artwork, "Missing README illustration record")
    require(len(list(ORIGINALS.glob("*.json"))) == 12, "Expected twelve fields")
    require(len([item for item in ORIGINALS.iterdir() if item.name != ".DS_Store"]) == 24,
            "Unexpected example source")
    subjects = set()
    drawn = 0
    for manifest in sorted(ORIGINALS.glob("*.json")):
        rows = json.loads(text(manifest))
        require(len(rows) == 5, f"Expected five topics in {manifest.name}")
        require(sum(row["art"] in images for row in rows) == 1, f"Featured image count in {manifest.name}")
        studio = text(EXAMPLES / f"Prints{manifest.stem.title()}.swift")
        for item in rows:
            key = item["id"]
            require(key not in subjects, f"Duplicate subject {key}")
            subjects.add(key)
            recipe(item, manifest.stem, topics.get(key), titles.get(key))
            if key not in images:
                require(f"func {key}()" in studio, f"Missing original drawing for {key}")
                drawn += 1
    require(len(subjects) == 60 and subjects == set(titles) == set(topics) and drawn == 48,
            "Incomplete original content record")
    print("Verified the icon, README artwork, 60 topics, 60 reviews, 12 cutouts and 48 drawings")


def link(root, base, ref):
    path, _, anchor = unquote(ref).partition("#")
    require(not path.startswith("/") and ":" not in path, f"Invalid link {ref}")
    target = (base.parent / path).resolve() if path else base
    require(target.is_relative_to(root) and target.exists(), f"Broken link {ref} in {base.name}")
    if anchor:
        require(target.suffix == ".md", f"Unexpected fragment in {ref}")
        headings = re.findall(r"^#{1,6} (.+)$", text(target), re.MULTILINE)
        slugs = {re.sub(r"[^\w -]", "", section.lower()).replace(" ", "-") for section in headings}
        require(anchor in slugs, f"Missing heading {anchor} in {target.name}")


def documentation():
    files = [ROOT / name for name in ("README.md", "NOTICE.md", "CONTRIBUTING.md",
                                       "SECURITY.md", "CHANGELOG.md")]
    files += sorted(DOCS.rglob("*.md"))
    checked = 0
    for base in files:
        for ref in re.findall(r"\]\(([^)]+)\)", text(base)):
            if ref.startswith("https://"):
                continue
            link(ROOT, base, ref)
            checked += 1
    require(checked > 0, "No local references")
    print(f"Verified {checked} local links in {len(files)} documents")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--inventory", action="store_true", help="print source asset SHA-256 values for review")
    args = parser.parse_args()
    actual = inventory()
    if args.inventory:
        print(json.dumps(actual, indent=2))
        return
    compare(actual, json.loads(text(LEDGER)))
    notices(text(ROOT / "NOTICE.md"))
    print(f"Verified {len(actual)} content and license inputs")
    examples()
    documentation()


if __name__ == "__main__":
    try:
        main()
    except (OSError, KeyError, ValueError) as error:
        raise SystemExit(f"Source check failed: {error}") from error
