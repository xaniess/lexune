import unittest
from evaluate_retrieval import best_senses, fuse, lexical_scores, metrics, rarity
from benchmark_semantics import tokens


class RetrievalEvaluationTests(unittest.TestCase):
    def setUp(self):
        self.rows = [
            (1, "calm", "a", "quiet composure", 5.0),
            (1, "calm", "b", "absence of wind", 5.0),
            (2, "equanimity", "c", "mental composure", 1.5),
            (3, "blue", "d", "a color", None),
        ]

    def test_lexical_relevance_before_rarity(self):
        indexed = [(tokens(r[1]), tokens(r[3])) for r in self.rows]
        scores = list(lexical_scores(self.rows, indexed, "composure", 100))
        self.assertEqual(scores[-1], 0)
        self.assertEqual(rarity(None), 0.5)
        self.assertGreater(scores[2], scores[0])

    def test_sense_grouping_and_stable_ties(self):
        results = best_senses(self.rows, [0.4, 0.8, 0.7, 0])
        self.assertEqual([idx for _, idx in results], [1, 2])
        self.assertEqual(best_senses(self.rows, [1, 1, 0, 0])[0][1], 0)

    def test_fusion_and_metrics(self):
        lexical = best_senses(self.rows, [1, 0, 0.5, 0])
        semantic = best_senses(self.rows, [0, 0.4, 0.9, 0.1])
        ranked = fuse(self.rows, lexical, semantic)
        self.assertEqual(len(ranked), 3)
        self.assertTrue(metrics(self.rows, ranked, {"equanimity"})["hit5"])
        self.assertEqual(metrics(self.rows, ranked, {"absent"})["rr10"], 0)
