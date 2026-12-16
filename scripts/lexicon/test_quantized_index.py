import unittest

# The standard dictionary preparation deliberately has no NumPy dependency.
try:
    import numpy as np
except ImportError:
    np = None


@unittest.skipIf(np is None, "Requires semantic benchmark NumPy environment")
class QuantizedIndexTests(unittest.TestCase):
    def test_storage_and_cosine(self):
        from quantized_index import encode_index, cosine_scores, storage_bytes
        vectors = np.array([[0.6, 0.8, 0], [-0.8, 0.6, 0], [0, 0, 1]], dtype=np.float32)
        query = vectors[0]
        for fmt, expected_bytes in (("float16", 18), ("int8", 21)):
            index = encode_index(vectors, fmt)
            self.assertEqual(storage_bytes(index), expected_bytes)
            scores = cosine_scores(index, query, chunk_size=1)
            np.testing.assert_allclose(scores, vectors @ query, atol=0.01)
            self.assertEqual(int(np.argmax(scores)), 0)

    def test_zero_rows_and_invalid_inputs(self):
        from quantized_index import encode_index, cosine_scores
        index = encode_index(np.zeros((2, 3), dtype=np.float32), "int8")
        np.testing.assert_array_equal(cosine_scores(index, [1, 0, 0]), [0, 0])
        np.testing.assert_array_equal(cosine_scores(index, [0, 0, 0]), [0, 0])
        with self.assertRaises(ValueError):
            encode_index([[float("nan")]], "float16")
        with self.assertRaises(ValueError):
            cosine_scores(index, [1, 0])
