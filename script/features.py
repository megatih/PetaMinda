"""Verify the public workflow index against source and Swift Testing logs."""
import argparse
from collections import Counter
from pathlib import Path
import re

# Reviewed inventory, counted as groups, action candidates, shortcut records.
EXPECTED = {
    "local": (65, 800, 96), "system": (2, 11, 5),
    "internal": (2, 57, 0), "excluded": (4, 147, 0),
}
TARGETS = {"C": "Core", "G": "Geometry", "R": "Render", "F": "Files", "E": "Examples"}


def require(condition, problem):
    if not condition:
        raise ValueError(problem)


def compare_names(kind, actual, expected):
    actual, expected = Counter(actual), Counter(expected)
    require(actual == expected,
            f"{kind} missing {dict(expected - actual)}, extra {dict(actual - expected)}")


def check_report(report, expected_refs, totals=EXPECTED):
    groups, refs = set(), set()
    counts = {kind: [0, 0, 0] for kind in totals}
    for line in report.splitlines():
        if not line.startswith("| ") or line.startswith(("| Group ", "| ---")):
            continue
        parts = [s.strip() for s in line.strip("|").split("|")]
        require(len(parts) == 7 and all(parts), f"Incomplete row {line}")
        key, actions, bindings, kind, _, _, evidence = parts
        require(re.fullmatch(r"[A-Z]{2}[0-9]{2}", key) and key not in groups,
                f"Invalid or duplicate group {key}")
        groups.add(key)
        require(kind in totals and actions.isdecimal() and bindings.isdecimal(),
                f"Unknown disposition or size in {key}")
        for i, size in enumerate((1, int(actions), int(bindings))):
            counts[kind][i] += size
        if kind in {"internal", "excluded"}:
            require(evidence == "—", f"Unexpected test claim in {key}")
            continue
        items = evidence.split()
        require(len(items) == len(set(items)), f"Repeated citation in {key}")
        require(not set(items) - expected_refs, f"Unknown citation in {key}: {set(items) - expected_refs}")
        refs.update(items)
    compare_names("evidence", refs, expected_refs)
    require({k: tuple(v) for k, v in counts.items()} == totals,
            f"Reviewed counts changed: {counts}")


def declarations(source):
    # Each source file has one suite or top-level test functions.
    suites = re.findall(r'\b(?:struct|class)\s+(\w+Tests)\s*[:{]', source)
    cases = re.findall(r'@Test(?:\([^\n]*?\))?\s*(?:@MainActor\s+)?func (\w+)\(', source)
    require(cases and len(cases) == len(re.findall(r"@Test\b", source)),
            "Unrecognized or missing test declaration")
    return suites, cases


def check_run(files, log, ui=False):
    require(not re.search(r"recorded an issue|unexpected exit|\b(?:skipped|failed) after|\btest[s]? skipped", log, re.I),
            "A failed, interrupted or skipped case cannot qualify a run")
    cases = [case for _, names in files for case in names]
    suites = [s for names, _ in files for s in names]
    passed = re.findall(r'\bTest (\w+)\([^\n)]*\)(?: with [1-9]\d* test cases?)? passed after', log)
    compare_names("tests", passed, cases)
    results = re.findall(r'\bSuite (\w+) passed after', log)
    if ui:
        launched = re.findall(r'^Running PetaMindaUITests/PetaMindaUITests/(\w+)\(\)', log, re.M)
        compare_names("scenarios", launched, cases)
        require(launched == passed, "Window scenario out of order")
        suites = suites * len(cases)
    compare_names("suites", results, suites)
    runs = re.findall(r'\bTest run with (\d+) tests? in (\d+) suites? passed after', log)
    require(sum(int(n) for n, _ in runs) == len(cases) and
            sum(int(n) for _, n in runs) == len(suites), "Unexpected test or suite totals")
    if ui:
        require(all(t == "1" and s == "1" for t, s in runs), "Expected isolated window tests")
    return len(cases)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for flag in ("package", "unit", "ui", "galleries"):
        parser.add_argument("--" + flag, type=Path, help="Path to the completed Swift Testing log")
    args = parser.parse_args()
    root = Path("Packages/MindaKit/Tests")
    grouped = {"package": [], "unit": [], "ui": []}
    refs = set()
    paths = {code: root / f"Minda{target}Tests" for code, target in TARGETS.items()}
    paths.update(A=Path("PetaMindaTests"), X=Path("PetaMindaUITests"))
    for code, folder in paths.items():
        group = {"A": "unit", "X": "ui"}.get(code, "package")
        for path in sorted(folder.rglob("*.swift")):
            source = path.read_text()
            if "@Test" not in source:
                continue
            tests = declarations(source)
            grouped[group].append(tests)
            names = tests[1] if code == "X" else [path.stem.removesuffix("Tests")]
            for name in names:
                ref = f"{code}.{name}"
                require(ref not in refs, f"Duplicate reference {ref}")
                refs.add(ref)
    check_report(Path("specs/Features.md").read_text(), refs)
    print(f"Workflow report checked against {len(refs)} test files and scenarios")
    grouped["galleries"] = grouped["unit"] + [(["PetaMindaUITests"], ["exampleBrowser", "illustrations"])]
    for mode, files in grouped.items():
        path = getattr(args, mode)
        if path:
            count = check_run(files, path.read_text(), ui=mode == "ui")
            print(f"Verified {count} successful {mode} tests")


if __name__ == "__main__":
    main()
