"""The response gate must reject plausible incomplete and slow runs."""
import unittest

from response_gate import display_model, frames, measurements, run_log, timings


class ResponseCheck(unittest.TestCase):
    def test_requires_a_completed_run(self):
        for bad in ["", "profile,smoke,ideaBytes,800", "profile,full,ideaBytes,800"]:
            with self.assertRaises(ValueError):
                run_log(bad, "full")

    def test_samples(self):
        row = "metric,1000,fitPan,60,1.5,2.6,3.0"
        self.assertEqual(measurements(row, "metric")[1000, "fitPan"][1], 1.5)
        with self.assertRaises(ValueError):
            measurements(row + "\n" + row, "metric")
        with self.assertRaises(ValueError):
            measurements(row.replace("1.5", "nan"), "metric")
        with self.assertRaises(ValueError):
            timings([59, 1, 2, 3], 60, 16.67)
        with self.assertRaises(ValueError):
            timings([60, 4, 3, 5], 60, 16.67)
        with self.assertRaises(ValueError):
            timings([30, 70, 100, 150], 30, 100)

    def test_display_model(self):
        log = "\n".join(f"model,{n},native" for n in (100, 1000, 10000))
        self.assertEqual(display_model(log), "native")
        for model in ("5.1.0", "6.0.0"):
            self.assertEqual(display_model(log.replace("native", model)), model)
        for bad in ("", log + "\n" + log, log.split("\n", 1)[1],
                    log.replace("native", "other"), log.replace("native", "5.1.0", 1),
                    log.replace(",1000,", ",100,")):
            with self.assertRaises(ValueError):
                display_model(bad)

    def test_display(self):
        frames([180, 180, 60, 59.97, 2, 7, 10], 180)
        for sample in ([180,179,60,59.9,2,7,10], [180,180,60,58,2,7,10],
                       [180,180,60,60,2,17,19], [86,86,60,60,2,7,10]):
            with self.assertRaises(ValueError):
                frames(sample, 180)


if __name__ == "__main__":
    unittest.main()
