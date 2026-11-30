"""Unit tests for diagnostics_worker functional selftest."""
from __future__ import annotations

import unittest

import diagnostics_worker as dw


class WorkerSelftestTests(unittest.TestCase):
    def test_synthetic_lifecycle_verified(self) -> None:
        result = dw.run_worker_diagnostics_selftest(cleanup=True)
        self.assertEqual(result["grade"], dw.GRADE_VERIFIED)
        self.assertTrue(result["verified"])
        self.assertTrue(result["syntheticOnly"])
        self.assertIn("runtimeSec", result)
        ids = [s["id"] for s in result["steps"]]
        self.assertIn("state_queued", ids)
        self.assertIn("state_running", ids)
        self.assertIn("state_completed", ids)

    def test_health_alone_never_implied(self) -> None:
        result = dw.run_worker_diagnostics_selftest(cleanup=True)
        self.assertTrue(result["meta"]["healthAloneNeverVerified"])
        self.assertTrue(result["meta"]["idleMeansReady"])


if __name__ == "__main__":
    unittest.main()
