"""Numerical calibration for the corpus QA tool. No application or private fixtures needed."""
import unittest
import numpy as np
from compare import metrics, check_tile


def specimen(label_offset=0, color=(39, 97, 204), branches=4, detail=True):
    # Independent high-contrast model of junctions and repeated glyph stems.
    data = np.full((180, 270, 3), 255, dtype=np.uint8)
    data[38:151, 36:43] = (45, 110, 84)
    data[75:113, 12:70] = (243, 161, 42)
    for row in range(branches):
        y = 39 + 37*row
        data[y:y+4, 40:253] = color
        if detail:
            for x in range(76+label_offset, 221+label_offset, 11):
                data[y-17:y-3, x:x+3] = (36, 37, 38)
                data[y-11:y-8, x:x+7] = (36, 37, 38)
    return data


class ComparisonTests(unittest.TestCase):
    def test_identity(self):
        result = metrics(specimen(), specimen())
        self.assertTrue(result["passed"])
        self.assertEqual(result["f1"], 1)
        self.assertEqual(result["ssim"], 1)

    def test_tolerance(self):
        a = specimen()
        for distance in (1, 2):
            result = metrics(a, np.roll(a, distance, axis=1))
            self.assertEqual(result["f1"], 1)
            self.assertFalse(result["passed"])
        self.assertLess(metrics(a, np.roll(a, 5, axis=1))["f1"], 0.93)

    def test_defects(self):
        for change in ({"label_offset": 4}, {"branches": 3},
                       {"color": (224, 47, 57)}, {"detail": False}):
            with self.subTest(**change):
                self.assertFalse(metrics(specimen(), specimen(**change))["passed"])

    def test_gallery(self):
        a = specimen()
        self.assertEqual(check_tile(a, a), 0)
        self.assertEqual(check_tile(a, a[:-1]), -1)
        self.assertEqual(check_tile(a[:-1], a), 1)
        for b in (a[:-2], a[:, 1:], np.roll(a, 1, axis=1)):
            with self.assertRaises(ValueError):
                check_tile(a, b)
        a[-1, 3] = 0
        with self.assertRaises(ValueError):
            check_tile(a, a[:-1])

    def test_invalid(self):
        a = specimen()
        for data in (a[:, :-1], np.full_like(a, 255), a[:, :, 0],
                     np.zeros((2, 2, 3), dtype=np.uint8), a.astype(float)):
            with self.subTest(shape=data.shape, dtype=data.dtype):
                with self.assertRaises(ValueError):
                    metrics(data, data if data.shape == a.shape or data.shape[0] == 2 else a)


if __name__ == "__main__":
    unittest.main()
