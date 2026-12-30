"""Check an isolated personal installation without touching installed apps."""
from pathlib import Path
from tempfile import mkdtemp
from hashlib import sha256
import argparse
import plistlib
import shutil
import subprocess


def inventory(path):
    return {str(f.relative_to(path)): sha256(f.read_bytes()).digest()
            for f in path.rglob("*") if f.is_file()}


def require(condition, msg):
    if not condition:
        raise ValueError(msg)


def test(source, old, folder, launch):
    executable = folder / "copy-release"
    helper = Path(__file__).with_name("CopyRelease.swift")
    subprocess.run(["xcrun", "swiftc", "-swift-version", "6", "-warnings-as-errors",
                    str(helper), "-o", str(executable)], check=True)

    def attempt(app, destination, success, reason=None):
        call = subprocess.run([str(executable), str(app), str(destination)],
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        require(success == (call.returncode == 0), call.stdout)
        if reason:
            require(reason in call.stdout, call.stdout)
        print(call.stdout.strip().splitlines()[-1])

    main = folder / "Personal Applications"
    installed = main / "PetaMinda.app"
    want = inventory(source)
    original = inventory(old)
    attempt(old, main, True)
    require(inventory(installed) == original, "Installed copy differs")
    note = main / "Personal map.petaminda"
    note.mkdir()
    (note / "sample.txt").write_text("駅")
    attempt(installed, main, False, "same as")
    attempt(source, main, True)
    backups = list(main.glob("PetaMinda-*.backup"))
    require(len(backups) == 1 and inventory(backups[0]) == original, "Missing backup")
    require(inventory(installed) == want, "Update differs from signed build")
    if launch:
        probe = folder / "check-launch"
        subprocess.run(["xcrun", "swiftc", "-swift-version", "6", "-warnings-as-errors",
                        "-parse-as-library", str(helper.with_name("CheckLaunch.swift")),
                        "-o", str(probe)], check=True)
        subprocess.run([str(probe), str(executable), str(source), str(main)], check=True)
        require(inventory(installed) == want, "Replaced an open app")
    restored = folder / "Recovered copy/PetaMinda.app"
    shutil.copytree(backups[0], restored, symlinks=True)
    subprocess.run(["codesign", "--verify", "--strict", str(restored)], check=True)
    require(inventory(restored) == original, "Could not recover the prior signed version")
    require((note / "sample.txt").read_text() == "駅", "Neighboring file changed")
    require(inventory(source) == want and inventory(old) == original, "Build changed")
    invalid = folder / "Broken.app"
    shutil.copytree(source, invalid)
    (invalid / "Contents/Resources/LICENSE").write_bytes(b"changed")
    attempt(invalid, main, False, "signature")
    require(inventory(installed) == want, "Bad input changed destination")
    invalid_target = folder / "Damaged installation/PetaMinda.app"
    shutil.copytree(invalid, invalid_target)
    damaged = inventory(invalid_target)
    attempt(source, invalid_target.parent, False, "signature")
    require(inventory(invalid_target) == damaged, "Replaced an unverified app")
    alternate = folder / "Other"
    alternate.mkdir()
    target = alternate / "PetaMinda.app"
    target.symlink_to(installed, target_is_directory=True)
    attempt(source, alternate, False, "symbolic")
    require(target.is_symlink() and inventory(installed) == want, "Followed link")
    target.unlink()
    target.mkdir()
    (target / "other.txt").write_text("Unrelated")
    attempt(source, alternate, False, "PetaMinda bundle")
    require((target / "other.txt").read_text() == "Unrelated", "Unrelated files changed")
    attempt(source, note / "sample.txt", False, "folder")
    not_app = folder / "Other bundle/PetaMinda.app"
    shutil.copytree(source, not_app)
    info = not_app / "Contents/Info.plist"
    manifest = plistlib.loads(info.read_bytes())
    manifest["CFBundleIdentifier"] = "example.unrelated"
    info.write_bytes(plistlib.dumps(manifest))
    before = inventory(not_app)
    attempt(source, not_app.parent, False, "PetaMinda bundle")
    require(inventory(not_app) == before, "Replaced an unrelated app")
    attempt(source, note / "nested", False, "outside other packages")
    hidden = folder / "Documents"
    hidden.symlink_to(note, target_is_directory=True)
    attempt(source, hidden, False, "symbolic")
    attempt(source, hidden / "child", False, "outside other packages")
    require(list(note.iterdir()) == [note / "sample.txt"], "Installed into a document")
    attempt(source, invalid / "nested", False, "outside other packages")
    # Use a new read-only test directory for the failed write path.
    read_only = folder / "Read Only"
    read_only.mkdir()
    protected = read_only / "PetaMinda.app"
    shutil.copytree(old, protected, symlinks=True)
    read_only.chmod(0o500)
    try:
        attempt(source, read_only, False)
        require(list(read_only.iterdir()) == [protected], "Left a partial app")
        require(inventory(protected) == original, "Changed an app after a write failure")
    finally:
        read_only.chmod(0o700)
    require(len(list(main.iterdir())) == 3, "Staging files left behind")
    print("Installation, replacement, backup and refusal paths passed.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("release", type=Path)
    parser.add_argument("--previous", type=Path)
    parser.add_argument("--launch", action="store_true", help="launch only a disposable test copy")
    args = parser.parse_args()
    parent = Path(__file__).resolve().parent.parent / "build"
    parent.mkdir(exist_ok=True)
    temporary = Path(mkdtemp(prefix="Personal build ", dir=parent))
    try:
        test(args.release.absolute(), (args.previous or args.release).absolute(), temporary, args.launch)
    except BaseException:
        print("Retained the failed installation check at", temporary)
        raise
    else:
        shutil.rmtree(temporary)
