"""Check command-line usage paths without building or launching any app."""
from pathlib import Path
from tempfile import TemporaryDirectory
import shutil
import subprocess
import unittest


class CommandTests(unittest.TestCase):
    def test_canvas_folders(self):
        with TemporaryDirectory() as directory:
            root = Path(directory).resolve()
            script = root / "script"
            inputs = root / "Private maps"
            source = inputs / "example.imx"
            inputs.mkdir()
            source.write_bytes(b"untouched")
            (inputs / "nested").mkdir()
            (root / "alias").symlink_to(inputs / "nested")
            (root / "dangling").symlink_to(root / "absent")
            (script / "Benchmarks").mkdir(parents=True)
            (script / "Benchmarks/Package.resolved").touch()
            command = script / "bench-map.sh"
            shutil.copy2(Path(__file__).with_name(command.name), command)
            stub = root / "swift"
            stub.write_text('#!/bin/sh\nprintf "%s\\n" "$PM_PROFILE" "$PM_CANVAS_INPUT" "$PM_CANVAS_OUTPUT"\n')
            stub.chmod(0o700)

            def run(options):
                return subprocess.run([str(command)] + options, cwd=root, timeout=5,
                                      env={"PATH": f"{root}:/usr/bin:/bin"},
                                      text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)

            for subpath in ("", "Private maps", "Private maps/new", "Private maps/nested/out",
                            "alias/out", "absent/out", "dangling", "dangling/", "Private maps/example.imx"):
                with self.subTest(out=subpath):
                    result = run(["--canvas", inputs.name, subpath])
                    self.assertEqual(result.returncode, 2, result.stdout)
                    self.assertIn("usage:", result.stdout)
            for options in (["--canvas"], ["--canvas", "none", "out"], ["--live", "extra"], ["--unknown"]):
                self.assertEqual(run(options).returncode, 2)
            self.assertFalse((root / "build").exists())
            for destination in ("Output maps", str(root / "Output maps")):
                result = run(["--canvas", inputs.name, destination])
                self.assertEqual(result.returncode, 0, result.stdout)
                self.assertEqual(result.stdout.splitlines(), ["canvas", str(inputs), str(root / "Output maps")])
            self.assertEqual(source.read_bytes(), b"untouched")
            self.assertEqual(run(["--live"]).stdout.splitlines()[0], "live")
            self.assertEqual(run([]).stdout.splitlines()[0], "full")

    def test_usage_precedes_app_or_build_access(self):
        # Exercise copies so an invalid invocation can never recursively
        # launch the build or operate on an existing app in this checkout.
        scratch = TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        folder = Path(scratch.name) / "Test project/script"
        folder.mkdir(parents=True)
        for name in ("verify.sh", "install-local.sh", "build_and_run.sh"):
            shutil.copy2(Path(__file__).with_name(name), folder / name)
            for options, code in ((["--help"], 0), (["--unknown"], 2),
                                  (["run", "extra"], 2), ([""], 2)):
                with self.subTest(name=name, options=options):
                    result = subprocess.run([str(folder / name)] + options, text=True, timeout=5,
                                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
                    self.assertEqual(result.returncode, code, result.stdout)
                    self.assertIn("usage:", result.stdout)


if __name__ == "__main__":
    unittest.main()
