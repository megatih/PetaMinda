"""Local migration check using the actual prior published PetaMinda sources."""
from hashlib import sha256
from pathlib import Path
import argparse
import shutil
import subprocess
import tempfile

WRITERS = {
    3: "b9fab481cf3735333907371e6d469b516f208638",
    4: "8185ff0b0bda1789acac5927261ecc6779c7547e",
    5: "0b310c83890360868bc8adf69460df54a1c0ed2b",
    6: "0423ce24477de503d70d22a3a5cef644d741e946",
    7: "7c9519976eb7cb9622fa1c54022ec9521f26ed99",
    8: "8dec5ea11f8ef93cd405e2bb23eefc8c06f07f61",
    9: "06919f12b666457f046b3aab44a7ae868982855b",
    10: "1d4bb16f5077e33ae280cadb8f9d16e6cb1e3ea1",
    11: "6ac0bf73b669196875df9181a9f8dde27d0ed904",
    12: "f8ae22c9ff3f454459c3801e11bf83d6820d0cc8",
    13: "847a3cfd68bd3329f18c5cd0d22a2c89ba660c89",
}
CAPABILITIES = {6: "NOTES", 7: "BOARD", 8: "PLAN", 9: "DECK", 10: "PROTECTION"}


def hashes(folder):
    return {p.relative_to(folder): sha256(p.read_bytes()).digest()
            for p in folder.rglob("*") if p.is_file()}


def run_package(package, args, flags=None):
    command = ["swift", "run", "--package-path", str(package), "--force-resolved-versions",
               "--jobs", "4"]
    for feature in flags or []:
        command += ["-Xswiftc", "-DWITH_" + feature]
    subprocess.run(command + ["minda-check", *map(str, args)], check=True)


def history(root, scratch):
    scripts = Path(__file__).resolve().parent / "history"
    git_root = subprocess.check_output(["git", "rev-parse", "--show-toplevel"], cwd=root, text=True).strip()
    originals = scratch / "Earlier documents"
    copies = scratch / "New copies"
    originals.mkdir()
    copies.mkdir()
    readers = []
    for version, sha in WRITERS.items():
        label = f"M{version:02}" + ("a" if version == 13 else "")
        print(f"Writing {label} using {sha[:10]}", flush=True)
        stage = scratch / label / "MindaKit"
        stage.mkdir(parents=True)
        # Fixed public commits only. Supply our own test entry point in the
        # new temporary directory, outside the original checkout.
        data = subprocess.check_output(
            ["git", "archive", "--format=tar", sha + ":Packages/MindaKit"], cwd=git_root)
        subprocess.run(["/usr/bin/tar", "-x", "-C", str(stage), "--exclude", "Sources/MindaCheck"],
                       input=data, check=True)
        for required in ("Package.swift", "Package.resolved", "Sources/MindaFiles/NativePackage.swift"):
            if not (stage / required).is_file():
                raise ValueError(f"Incomplete {label} archive, missing {required}")
        tool = stage / "Sources/MindaCheck"
        tool.mkdir()
        shutil.copyfile(scripts / "Writer.swift", tool / "main.swift")
        flags = [flag for first, flag in CAPABILITIES.items() if version >= first]
        run_package(stage, [originals, label], flags)
        readers.append((stage, label, flags))
    before = hashes(originals)
    current = scratch / "Current/MindaKit"
    src = root / "Packages/MindaKit"
    current.mkdir(parents=True)
    for name in ("Package.swift", "Package.resolved"):
        shutil.copyfile(src / name, current / name)
    for name in ("Sources", "Tests"):
        shutil.copytree(src / name, current / name,
                        ignore=shutil.ignore_patterns("MindaCheck", ".DS_Store"))
    command = current / "Sources/MindaCheck"
    command.mkdir()
    shutil.copyfile(scripts / "Reader.swift", command / "main.swift")
    run_package(current, [originals, copies])
    if len(list(originals.iterdir())) != 15 or len(list(copies.iterdir())) != 15:
        raise ValueError("Missing documents in upgrade check")
    upgraded = hashes(copies)
    for package, label, flags in readers:
        shutil.copyfile(scripts / "OlderReader.swift", package / "Sources/MindaCheck/main.swift")
        run_package(package, [copies, label], flags)
    if upgraded != hashes(copies):
        raise ValueError("An earlier reader modified the upgraded files")
    if before != hashes(originals):
        raise ValueError("Test input changed during migration")
    print("All original document files are byte-identical.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.parse_args()
    base = Path(__file__).resolve().parent.parent
    parent = base / "build"
    parent.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="upgrades-", dir=parent) as directory:
        history(base, Path(directory))
