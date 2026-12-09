import unittest
from benchmark_semantics import tokens, top_unique

class SemanticBenchmarkTests(unittest.TestCase):
    def test_top_results_deduplicate_headwords_and_keep_matched_sense(self):
        rows = [(1, "a", "a1", "first"), (1, "a", "a2", "second"),
                (2, "b", "b1", "third"), (3, "c", "c1", "unrelated")]
        result = top_unique(rows, [0.2, 0.9, 0.7, 0])
        self.assertEqual([r["sense"] for r in result], ["a2", "b1"])
        self.assertEqual(tokens("A quiet sadness about the past"), {"quiet", "sadness", "past"})
