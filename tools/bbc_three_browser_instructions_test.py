import unittest

from bbc_three_browser_instructions import summarize


class BBCComparisonTest(unittest.TestCase):
    def test_launch_brackets_remain_separate_across_alternating_trials(self):
        rounds = [dict(vox=dict(lower=20, upper=20), brave=dict(lower=10, upper=12),
                       firefox=dict(lower=x, upper=y)) for x, y in [(40, 41), (30, 35), (32, 39)]]
        summary = summarize(rounds)
        self.assertEqual(summary['firefox'], dict(median_lower=32, median_upper=39,
                                                  minimum=30, maximum=41))
        self.assertEqual(summary['vox']['median_lower'], 20)
        self.assertEqual(summary['brave']['median_upper'], 12)

    def test_invalid_delivery_bracket_fails(self):
        for low, high in [(0, 10), (10, 9)]:
            with self.assertRaises(RuntimeError):
                summarize([dict(vox=dict(lower=low, upper=high))])
