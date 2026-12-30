"""Negative controls for the public source and ledger checks."""
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

import source_check as check


class SourceCheck(unittest.TestCase):
    def test_one_entry_per_subject(self):
        rows = ["| " + name + " | subject |" for name in ("a", "b")]
        self.assertEqual(check.index(rows, r"\| (\w+) \| (\w+) \|"),
                         {"a": ("subject",), "b": ("subject",)})
        with self.assertRaises(ValueError):
            check.index(rows + rows, r"\| (\w+) \| (\w+) \|")

    def test_reject_wrong_record(self):
        example = {"id": "park", "field": "earth", "title": "One park", "alt": "A green tree",
                   "purpose": "Count trees", "art": "park"}
        topic = ("One park", "Count trees")
        check.recipe(example, "earth", topic, "One park")
        for change in [{"art": "lake"}, {"alt": ""}, {"title": "Lake"}, {"field": "clubs"},
                       {"purpose": ""}, {"id": "new"}]:
            with self.subTest(change=change), self.assertRaises(ValueError):
                check.recipe({**example, **change}, "earth", topic, "One park")
        with self.assertRaises(ValueError):
            check.recipe(example, "earth", topic, "A different review")
        with self.assertRaises(ValueError):
            check.recipe(example, "earth", None, "One park")

    def test_digest_and_credit(self):
        approved = {"tree.png": "abc", "story.json": "def"}
        check.compare(approved, approved)
        for other in [{}, {**approved, "story.json": "aaa"}, {**approved, "extra": "abc"}]:
            with self.assertRaises(ValueError):
                check.compare(other, approved)
        notice = (check.ROOT / "NOTICE.md").read_text()
        check.notices(notice)
        for missing in ("PetaMinda contributors", "GPL-3.0-only", "CC BY-SA 4.0", "ZIPFoundation"):
            with self.assertRaises(ValueError):
                check.notices(notice.replace(missing, ""))

    def test_local_links(self):
        with TemporaryDirectory() as path:
            root = Path(path).resolve()
            base = root / "Home.md"
            (root / "File Guide.md").write_text("# File guide\n\n### 1. local storage\n")
            good = "File%20Guide.md#1-local-storage"
            check.link(root, base, good)
            for ref in (good + "-missing", "../Home.md", "file:///private", "other.md",
                        "javascript:alert", "/absolute", "File%20Guide.md#missing"):
                with self.subTest(ref=ref), self.assertRaises(ValueError):
                    check.link(root, base, ref)


if __name__ == "__main__":
    unittest.main()
