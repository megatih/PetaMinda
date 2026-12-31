#!/usr/bin/env python3
"""Give the macOS Open panel fresh local files outside the UI test runner's sandbox."""
import json
import os
import subprocess
import sys
import tempfile
import wave
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED


def create(directory):
    (directory / "Badge.png").write_bytes(Path("PetaMinda/PetaMinda.icon/Assets/Canopy.png").read_bytes())
    (directory / "Reading.txt").write_text("A field note", encoding="utf-8")
    (directory / "Field.opml").write_text(
        '<opml version="2.0"><head><title>Fieldwork</title></head><body>'
        '<outline text="Fieldwork"><outline text="Notebook" note="Log dates"/>'
        '<outline text="Equipment"/><outline text="Safety"/></outline></body></opml>', encoding="utf-8")
    with wave.open(str(directory / "Silence.wav"), "wb") as audio:
        audio.setparams((1, 2, 16000, 0, "NONE", "PCM"))
        audio.writeframes(bytes(96000))
    source = directory / "NewCity.imx"
    with ZipFile(source, "w", compression=ZIP_DEFLATED) as archive:
        archive.writestr("data.xml", """<mmGraphModel><root>
<mxCell id="0"/><mxCell id="1" parent="0"/>
<floatingIdea id="2" parent="1"><properties><property key="com.thinkbuzan.gaia.cell.text">都市計画</property></properties><mxGeometry x="0" y="0" width="186" height="62"/></floatingIdea>
<branchNode id="3" parent="1"><mxGeometry x="394" y="60"/></branchNode>
<branch id="4" parent="1" source="2" target="3" style="fontSize=21;strokeColor=#287FC6"><properties><property key="com.thinkbuzan.gaia.cell.text">Transport</property></properties><mxGeometry/></branch>
<image id="5" parent="1" style="image=25"><mxGeometry x="30" y="88" width="110" height="110"/></image>
</root></mmGraphModel>""")
        archive.writestr("mapmeta.xml", '<MapMeta MindMapModelVersion="6.0.0"/>')
        archive.write("PetaMinda/PetaMinda.icon/Assets/Canopy.png", "data/25")
    with ZipFile(directory / "Maps.imtx", "w", compression=ZIP_DEFLATED) as catalog:
        catalog.write(source, "Design/New City.imx")
        catalog.writestr("Design/Damaged.imx", "Invalid")


def run(arguments):
    with tempfile.TemporaryDirectory(prefix="PMTest", dir="/private/tmp") as path:
        create(Path(path))
        env = dict(os.environ, TEST_RUNNER_PETAMINDA_FIXTURES=path)
        return subprocess.call(arguments, env=env)


def all_tests():
    # Each scenario receives a fresh runner and a temporary import directory.
    # Ask Xcode for the cases so adding a test cannot silently bypass this gate.
    base = ["script/xcode.sh", "Debug", "test-without-building"]
    with tempfile.TemporaryDirectory() as path:
        output = Path(path) / "tests.json"
        subprocess.run(base + ["-only-testing:PetaMindaUITests", "-enumerate-tests",
                               "-test-enumeration-format", "json", "-test-enumeration-style", "flat",
                               "-test-enumeration-output-path", str(output)], check=True)
        plan = json.loads(output.read_text())
    if plan["errors"] or any(item["disabledTests"] for item in plan["values"]):
        raise SystemExit("Xcode enumeration reported errors or disabled tests")
    cases = [case["identifier"] for item in plan["values"] for case in item["enabledTests"]]
    if not cases:
        raise SystemExit("No UI scenarios discovered")
    results = Path("build/Logs/Test")
    results.mkdir(parents=True, exist_ok=True)
    result_dir = Path(tempfile.mkdtemp(prefix="Suite-", dir=results))
    failures = []
    for number, identifier in enumerate(cases, start=1):
        print(f"Running {identifier}", flush=True)
        bundle = result_dir / f"Case-{number:03}.xcresult"
        status = run(base + ["-resultBundlePath", str(bundle), "-collect-test-diagnostics", "never",
                             "-parallel-testing-enabled", "NO",
                             "-only-testing:" + identifier])
        if status != 0:
            failures.append((identifier, status))
    # Isolated cases have independent fixture folders. Keep all evidence,
    # and make every failed invocation fatal to the aggregate result.
    for identifier, status in failures:
        print(f"Failed {identifier} with exit status {status}", file=sys.stderr)
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(all_tests() if sys.argv[1:] == ["--all"] else run(sys.argv[1:]))
