"""Unit tests for diagnostics_worker — production process_job pipeline (C13)."""
from __future__ import annotations

import unittest

import diagnostics_worker as dw


class WorkerSelftestTests(unittest.TestCase):
    def test_process_job_pipeline_verified(self) -> None:
        result = dw.run_worker_diagnostics_selftest(cleanup=True)
        self.assertEqual(result["grade"], dw.GRADE_VERIFIED, result)
        self.assertTrue(result["verified"])
        self.assertTrue(result["syntheticOnly"])
        self.assertEqual(result["pipeline"], "app.process_job")
        self.assertTrue(result["meta"]["usesProductionProcessJob"])
        self.assertIn("runtimeSec", result)
        observed = result.get("observedStates") or []
        self.assertIn("queued", observed)
        self.assertTrue(
            any(s in observed for s in ("running", "decrypting", "decompiling", "analyzing")),
            observed,
        )
        self.assertIn("completed", observed)

    def test_health_alone_never_implied(self) -> None:
        result = dw.run_worker_diagnostics_selftest(cleanup=True)
        self.assertTrue(result["meta"]["healthAloneNeverVerified"])
        self.assertTrue(result["meta"]["idleMeansReady"])
        self.assertTrue(result["meta"]["ghidraSkippedForResourceGuard"])


if __name__ == "__main__":
    unittest.main()
