import unittest
import numpy as np
from features import indices, template, normalized, WIDTH
from train import dataset, partition, thresholds


class PipelineTests(unittest.TestCase):
    def test_reject_unapproved_archive(self):
        with self.assertRaises(ValueError):
            dataset(b"not the approved archive")

    def test_normalization_and_bounds(self):
        self.assertEqual(normalized("HELLO! 12"), b"hello 12")
        self.assertEqual(template("hello 12"), template("HELLO 3456"))
        self.assertEqual(indices("a" * 2048), indices("a" * 2048 + " extra"))
        self.assertEqual(indices("你好"), [])
        self.assertIn(WIDTH-3, indices("HTTPS://example.invalid"))
        self.assertEqual(indices("Lunch at 12?")[0], 94)

    def test_no_template_crosses_split(self):
        texts = [f"sample {chr(97+i)} {n}" for i in range(26) for n in (1, 2)]
        split = partition(texts, np.array([0, 1]*26))
        self.assertEqual(sorted(np.concatenate(list(split.values()))), list(range(len(texts))))

    def test_false_positive_budget(self):
        result = thresholds(np.array([0, 0, 1]), np.array([.81, .1, .87]))
        self.assertEqual(result["balanced"]["threshold"], .811)
        self.assertEqual(result["balanced"]["fp"], 0)


if __name__ == "__main__":
    unittest.main()
