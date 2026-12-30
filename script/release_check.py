"""Validate the local macOS source release, signed app and resolved inputs."""
from pathlib import Path
import argparse
import json
import os
import platform
import plistlib
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parent.parent
DERIVED = ROOT / "build/Derived"
RELEASE = DERIVED / "Build/Products/Release/PetaMinda.app"
KIT = ROOT / "Packages/MindaKit"
ID = "io.github.megatih.PetaMinda"
EXPECTED = {
    "CFBundleIdentifier": ID, "CFBundlePackageType": "APPL",
    "CFBundleSupportedPlatforms": ["MacOSX"], "CFBundleExecutable": "PetaMinda",
    "CFBundleIconName": "PetaMinda", "LSMinimumSystemVersion": "27.3",
    "CFBundleShortVersionString": "0.2.0", "CFBundleVersion": "2",
    "CFBundleDevelopmentRegion": "en",
}
PIN = {
    "identity": "zipfoundation", "kind": "remoteSourceControl",
    "location": "https://github.com/weichsel/ZIPFoundation.git",
    "state": {"revision": "e7048f0569f0ba37df26f8357f560b9d25e9a284", "version": "0.9.21"},
}


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def plist(path):
    return plistlib.loads(path.read_bytes())


def output(*args, **kwargs):
    return subprocess.check_output(args, text=True, **kwargs).strip()


def check_pin(lock):
    require(lock.get("pins") == [PIN], "Unexpected dependency pins")


def pins():
    for base in (KIT, ROOT / "script/Benchmarks",
                 ROOT / "PetaMinda.xcodeproj/project.xcworkspace/xcshareddata/swiftpm"):
        check_pin(json.loads((base / "Package.resolved").read_text(encoding="utf-8")))
    line = '.package(url: "{}", exact: "{}")'.format(PIN["location"], PIN["state"]["version"])
    require(line in (KIT / "Package.swift").read_text(encoding="utf-8"), "Dependency definition changed")


def same(source, copy):
    for path in (source, copy):
        require(path.is_file() and not path.is_symlink(), f"Expected a regular file at {path}")
    require(source.read_bytes() == copy.read_bytes(), f"Copy differs from source at {copy}")


def checkout(base):
    require(base.is_dir(), f"Expected resolved packages at {base}")
    state = json.loads((base / "workspace-state.json").read_text(encoding="utf-8"))["object"]
    external = [d for d in state["dependencies"] if d["packageRef"]["kind"] != "fileSystem"]
    require(len(external) == 1 and not state.get("artifacts"), "Unexpected external dependencies")
    dependency = external[0]
    reference = dependency["packageRef"]
    for field in ("identity", "kind", "location"):
        require(reference.get(field) == PIN[field], f"Unexpected dependency {field}")
    require(dependency["state"]["checkoutState"] == PIN["state"], "Wrong dependency resolution")
    require(dependency["subpath"] == "ZIPFoundation", "Unexpected checkout path")
    tree = base / "checkouts/ZIPFoundation"
    require(not tree.is_symlink() and (tree / ".git").exists(), "Missing dependency checkout")
    git = ("git", "--no-optional-locks", "-C", tree)
    require(output(*git, "rev-parse", "HEAD") == PIN["state"]["revision"], "Wrong checkout revision")
    require(not output(*git, "status", "--porcelain", "--untracked-files=normal"), "Modified checkout")
    same(tree / "LICENSE", ROOT / "LICENSES/ZIPFoundation.txt")
    return tree


def permissions(values):
    expected = {"com.apple.security." + key for key in (
        "app-sandbox", "files.user-selected.read-write", "files.bookmarks.app-scope",
        "device.audio-input", "print")}
    require(set(values) == expected and all(v is True for v in values.values()),
            "Unexpected or missing Release entitlement")


def privacy(values):
    require(values.get("NSPrivacyTracking") is False and values.get("NSPrivacyTrackingDomains") == []
            and values.get("NSPrivacyCollectedDataTypes") == [], "Unexpected tracking or collection")
    reasons = {
        "FileTimestamp": ["3B52.1", "C617.1", "DDA9.1"],
        "SystemBootTime": ["35F9.1"],
        "UserDefaults": ["CA92.1"],
    }
    expected = [{"NSPrivacyAccessedAPIType": "NSPrivacyAccessedAPICategory" + name,
                 "NSPrivacyAccessedAPITypeReasons": entries} for name, entries in reasons.items()]
    require(values.get("NSPrivacyAccessedAPITypes") == expected, "Review the declared API purposes")


def identity(info):
    for key, value in EXPECTED.items():
        require(info.get(key) == value, f"Check {key} in Info.plist")
    require("audio" in info.get("NSMicrophoneUsageDescription", ""), "Microphone usage not explained")
    require(not any(key in info for key in ("LSUIElement", "CFBundleURLTypes", "NSAppTransportSecurity")),
            "Unexpected app role or registered service")


def documents(info):
    # File ownership, editor/viewer behavior and package representation are
    # independent. Travel copies use a native extension but open for import.
    roles = {
        "map": ("Editor", "Owner", True, "petaminda", "com.apple.package"),
        "pack": ("Viewer", "Owner", False, "petapack", "public.data"),
        "imx": ("Viewer", "Alternate", False, "imx", "public.zip-archive"),
        "imtx": ("Viewer", "Alternate", False, "imtx", "public.zip-archive"),
    }
    declared = info["CFBundleDocumentTypes"]
    exports = info["UTExportedTypeDeclarations"]
    imports = info["UTImportedTypeDeclarations"]
    require((len(declared), len(exports), len(imports)) == (4, 3, 2), "Check file declarations")
    for kind, (role, rank, package, suffix, parent) in roles.items():
        uti = ID.lower() + "." + kind
        ds = [item for item in declared if item.get("LSItemContentTypes") == [uti]]
        require(len(ds) == 1 and ds[0].get("CFBundleTypeRole") == role and
                ds[0].get("LSHandlerRank") == rank and ds[0].get("LSTypeIsPackage", False) is package,
                f"Expected {role} role for {suffix}")
        catalog = exports if rank == "Owner" else imports
        types = [x for x in catalog if x.get("UTTypeIdentifier") == uti]
        require(len(types) == 1 and parent in types[0]["UTTypeConformsTo"] and
                types[0]["UTTypeTagSpecification"] == {"public.filename-extension": [suffix]},
                f"Check {suffix} type declaration")


def inventory(folder, expected):
    require(folder.is_dir() and not folder.is_symlink(), f"Expected a directory at {folder}")
    actual = set()
    for file in folder.rglob("*"):
        require(not file.is_symlink(), f"Link in release bundle at {file}")
        if not file.is_dir():
            require(file.is_file(), f"Unexpected item at {file}")
            actual.add(file.relative_to(folder).as_posix())
    require(actual == expected, f"Unexpected or missing release content {sorted(actual ^ expected)}")


def resources(app, dependency):
    root = app / "Contents/Resources"
    expected = {"Info.plist", "PkgInfo", "MacOS/PetaMinda", "_CodeSignature/CodeResources"}
    for file in ("PetaMinda.icns", "Assets.car", "default.metallib"):
        require((root / file).stat().st_size > 0, f"Empty {file}")
        expected.add("Resources/" + file)
    for location in ("LICENSE", "LICENSES/CC-BY-SA-4.0.txt", "LICENSES/ZIPFoundation.txt",
                     "PetaMinda/PrivacyInfo.xcprivacy"):
        source = ROOT / location
        same(source, root / source.name)
        expected.add("Resources/" + source.name)
    privacy(plist(root / "PrivacyInfo.xcprivacy"))

    originals = KIT / "Sources/MindaExamples/Originals"
    recipes = {"Originals/" + path.name: path for path in originals.iterdir()
               if path.suffix in {".png", ".json"}}
    require(len(recipes) == 24 and sum(n.endswith(".json") for n in recipes) == 12,
            "Expected twelve catalogs and twelve featured illustrations")
    components = {
        "MindaKit_MindaExamples": recipes,
        "MindaKit_MindaRender": {"Space.metal": KIT / "Sources/MindaRender/Shaders/Space.metal"},
        "ZIPFoundation_ZIPFoundation": {
            "PrivacyInfo.xcprivacy": dependency / "Sources/ZIPFoundation/Resources/PrivacyInfo.xcprivacy"},
    }
    for name, source_files in components.items():
        bundle = root / (name + ".bundle")
        output("/usr/bin/codesign", "--verify", "--strict", bundle)
        info = plist(bundle / "Contents/Info.plist")
        require(info.get("CFBundleName") == name and info.get("CFBundlePackageType") == "BNDL"
                and "CFBundleExecutable" not in info, f"Expected a resource bundle for {name}")
        prefix = "Resources/" + bundle.name + "/Contents/"
        expected.add(prefix + "Info.plist")
        for file in ("CodeDirectory", "CodeRequirements", "CodeResources", "CodeSignature"):
            expected.add(prefix + "_CodeSignature/" + file)
        for relative, source in source_files.items():
            same(source, bundle / "Contents/Resources" / relative)
            expected.add(prefix + "Resources/" + relative)
    inventory(app / "Contents", expected)
    require({f.name for f in app.iterdir()} == {"Contents"}, "Unexpected item in app")
    print(f"Verified {len(expected)} files, three signed resource bundles, licenses and privacy declarations")


def signature(app):
    tool = "/usr/bin/codesign"
    output(tool, "--verify", "--strict", app)
    details = output(tool, "-dv", "--verbose=4", app, stderr=subprocess.STDOUT)
    for entry in ("Identifier=" + ID, "Signature=adhoc", "TeamIdentifier=not set"):
        require(entry in details.splitlines(), f"Check local signing for {entry}")
    require(re.search(r"^CodeDirectory .*flags=.*\bruntime\b", details, re.MULTILINE),
            "Expected hardened runtime")
    data = subprocess.check_output([tool, "-d", "--entitlements", "-", "--xml", app],
                                   stderr=subprocess.DEVNULL)
    permissions(plistlib.loads(data))
    print("Local signature, sandbox, scoped bookmarks, selected files, audio input and printing verified")


def executable(app):
    binary = app / "Contents/MacOS/PetaMinda"
    require(os.access(binary, os.X_OK), "Missing Mach-O executable")
    archs = output("xcrun", "lipo", "-archs", binary).split()
    require(platform.machine() in archs, "Missing host architecture")
    for arch in archs:
        build = output("xcrun", "vtool", "-arch", arch, "-show-build", binary)
        entries = {line.strip() for line in build.splitlines()}
        require({"platform MACOS", "minos " + EXPECTED["LSMinimumSystemVersion"]} <= entries,
                "Check binary platform and minimum OS version")
        lines = output("xcrun", "otool", "-arch", arch, "-L", binary).splitlines()[1:]
        require(lines and all(line.strip().startswith(("/usr/lib/", "/System/Library/")) for line in lines),
                "Unexpected dynamic library")
        print(f"Checked {arch} Mac executable and {len(lines)} system dependencies")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", nargs="?", type=Path, default=RELEASE)
    parser.add_argument("--package", action="store_true", help="check just SwiftPM and source locks")
    args = parser.parse_args()
    pins()
    if args.package:
        checkout(KIT / ".build")
        print("Verified three dependency locks, package checkout, revision and MIT text")
        return
    dependency = checkout(DERIVED / "SourcePackages")
    print("Verified three dependency locks, Xcode checkout, revision and MIT text")
    app = args.app.absolute()
    require(not app.is_symlink(), "Expected a regular app bundle")
    signature(app)
    info = plist(app / "Contents/Info.plist")
    identity(info)
    documents(info)
    executable(app)
    resources(app, dependency)
    print(f"Verified PetaMinda {info['CFBundleShortVersionString']} ({info['CFBundleVersion']}) at {app}")


if __name__ == "__main__":
    try:
        main()
    except (KeyError, ValueError, OSError, plistlib.InvalidFileException,
            subprocess.CalledProcessError) as problem:
        sys.exit(f"Release check failed. {problem}")
