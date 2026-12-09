import unittest
from select_candidates import select, tier


class Word:
    def __init__(self, lemma, pos="n"):
        self.form = lemma
        self.pos = pos

    def lemma(self):
        return self.form


class CandidateTests(unittest.TestCase):
    def test_boundaries(self):
        self.assertEqual(tier(2), "uncommon")
        self.assertEqual(tier(3), "moderate")
        self.assertEqual(tier(4), "frequent")
        self.assertIsNone(tier(5))
        self.assertIsNone(tier(0))
        self.assertIsNone(tier(float("nan")))

    def test_rare_expansion_is_opt_in_and_excludes_unknown_frequency(self):
        words = [Word("apricity"), Word("susurrus"), Word("unknown"), Word("lucid")]
        freq = {"apricity": 1.2, "susurrus": 1.7, "unknown": 0, "lucid": 3.2}
        baseline, _ = select(words, [], freq.__getitem__)
        expanded, counts = select(words, [], freq.__getitem__, rare_per_tier=1)
        self.assertEqual([r[0] for r in baseline], ["lucid"])
        self.assertEqual([r[0] for r in expanded], ["lucid", "apricity", "susurrus"])
        self.assertEqual(counts["very-rare"], 1)
        self.assertEqual(tier(1.5), "rare")
        self.assertEqual(tier(1), "very-rare")
        self.assertIsNone(tier(0.99))
        self.assertIsNone(tier(0))

    def test_filters_seed_duplicates_and_nonwords(self):
        words = [Word("adept"), Word("adept", "a"), Word("known"),
                 Word("New York"), Word("Alice"), Word("rare", "x"), Word("lucid", "a")]
        rows, counts = select(words, ["KNOWN"], lambda _: 3.5)
        self.assertEqual(rows, [("adept", 3.5, "adj,n", "moderate"),
                                ("lucid", 3.5, "adj", "moderate")])
        self.assertEqual(counts["moderate"], 2)

    def test_balanced_caps_and_stable_order(self):
        words = [Word("alpha"), Word("beta"), Word("gamma"), Word("delta")]
        freq = {"alpha": 2.1, "beta": 2.9, "gamma": 3.2, "delta": 4.2}
        rows, counts = select(words, [], freq.__getitem__, per_tier=1)
        self.assertEqual([r[0] for r in rows], ["beta", "gamma", "delta"])
        self.assertEqual(counts["uncommon"], 2)
        self.assertEqual(select(reversed(words), [], freq.__getitem__, 1), (rows, counts))


if __name__ == "__main__":
    unittest.main()
