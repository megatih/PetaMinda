"""Exercise failure paths in the offline workflow inventory check."""
import unittest

from features import check_report, check_run, declarations

SAMPLE = """
@MainActor struct TinyTests {
    @Test(arguments: [true, false]) func sample(_ flag: Bool) {}
}
@Test
func separate() {}
"""
GOOD = """
Test sample(_:) with 2 test cases passed after 0.020 seconds.
Test separate() passed after 0.001 seconds.
Suite TinyTests passed after 0.021 seconds.
Test run with 2 tests in 1 suite passed after 0.021 seconds.
"""
WINDOW = """
Running PetaMindaUITests/PetaMindaUITests/window()
Test window() passed after 0.001 seconds.
Suite PetaMindaUITests passed after 0.021 seconds.
Test run with 1 test in 1 suite passed after 0.021 seconds.
"""
REPORT = "| DC01 | 3 | 1 | local | Open files | File → Open | A.Tiny X.window |"
TOTALS = {"local": (1, 3, 1)}


class InventoryTests(unittest.TestCase):
    def test_registry(self):
        refs = {"A.Tiny", "X.window"}
        check_report(REPORT, refs, TOTALS)
        for bad in [REPORT + "\n" + REPORT, REPORT.replace("File → Open", ""),
                    REPORT.replace("3", "4"), REPORT.replace("A.Tiny", "F.Tiny"),
                    REPORT.replace(" X.window", ""), REPORT.replace("local", "internal")]:
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                check_report(bad, refs, TOTALS)

    def test_distinct_suites_with_shared_names(self):
        suite = declarations(SAMPLE)
        check_run([suite, suite], GOOD + GOOD)
        with self.assertRaises(ValueError):
            check_run([suite, suite], GOOD)

    def test_incomplete_or_duplicate_results(self):
        suite = declarations(SAMPLE)
        check_run([suite], GOOD)
        for bad in [GOOD.replace("Test separate", "Test sample"),
                    GOOD.replace("Suite TinyTests", "Suite OtherTests"),
                    GOOD.replace("Test separate() passed", "Test separate() skipped"),
                    GOOD.replace("with 2 tests", "with 1 test"),
                    GOOD.replace("with 2 test cases", "with 0 test cases"),
                    GOOD + "Test failed after 1 second",
                    "Test window() recorded an issue" + GOOD,
                    "Restarting after unexpected exit" + GOOD,
                    GOOD + "1 test skipped",
                    GOOD + GOOD]:
            with self.subTest(log=bad), self.assertRaises(ValueError):
                check_run([suite], bad)

    def test_scenario_attribution(self):
        ui = declarations("struct PetaMindaUITests { @Test func window() {} }")
        check_run([ui], WINDOW, ui=True)
        for bad in [WINDOW.replace("/window()", "/other()"),
                    WINDOW.replace("Test window()", "Test other()"),
                    WINDOW.replace("Running", "Skipped"), WINDOW + WINDOW]:
            with self.subTest(log=bad), self.assertRaises(ValueError):
                check_run([ui], bad, ui=True)


if __name__ == "__main__":
    unittest.main()
