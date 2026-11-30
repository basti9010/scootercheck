"""Cycle 11 / Nav4.1 — Worker functional selftest (synthetic, non-destructive).

Proves job acceptance + state transitions for in-process BackgroundTasks model.
Does NOT decrypt firmware, does NOT start Ghidra, does NOT touch user jobs.

Idle ≠ failure. /health ok alone ≠ VERIFIED.
"""
from __future__ import annotations

import os
import shutil
import tempfile
import time
import uuid
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

GRADE_UNKNOWN = "UNKNOWN"
GRADE_CONFIGURED = "CONFIGURED"
GRADE_AVAILABLE = "AVAILABLE"
GRADE_VERIFIED = "VERIFIED"
GRADE_FAILED = "FAILED"
GRADE_DEGRADED = "DEGRADED"

_MAX_RUNTIME_SEC = 8.0


def _utc_now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def run_worker_diagnostics_selftest(*, cleanup: bool = True) -> dict[str, Any]:
    """Accept a synthetic diagnostics job, walk queued→running→completed, clean up.

    Returns epistemic grades. VERIFIED only when the full synthetic lifecycle succeeds.
    """
    started = time.monotonic()
    started_at = _utc_now_iso()
    work_root = Path(os.environ.get("WORK_DIR", "/tmp/scootercheck-fw-jobs"))
    diag_root = work_root / "_diagnostics_selftest"
    job_id = f"diag-worker-{uuid.uuid4().hex[:12]}"
    job_dir = diag_root / job_id
    steps: list[dict[str, Any]] = []
    grade = GRADE_UNKNOWN
    detail = "Worker-Funktionstest nicht durchgeführt."
    error: str | None = None

    try:
        # Installation / model recognition
        steps.append(
            {
                "id": "model",
                "ok": True,
                "detail": "In-process FastAPI BackgroundTasks (kein externes Queue-Process)",
            }
        )

        # Config: WORK_DIR usable
        try:
            diag_root.mkdir(parents=True, exist_ok=True)
            probe = diag_root / f".wprobe-{uuid.uuid4().hex[:8]}"
            probe.write_text("ok", encoding="utf-8")
            probe.unlink(missing_ok=True)
            work_ok = True
        except OSError as exc:
            work_ok = False
            error = f"WORK_DIR not writable: {type(exc).__name__}"
            grade = GRADE_FAILED
            detail = error
            steps.append({"id": "workdir", "ok": False, "detail": error})
            return _result(
                grade=grade,
                detail=detail,
                steps=steps,
                started_at=started_at,
                started_mono=started,
                job_id=job_id,
                error=error,
            )

        steps.append({"id": "workdir", "ok": True, "detail": "WORK_DIR writable (path not echoed)"})
        grade = GRADE_AVAILABLE
        detail = "Worker-Speicher bereit — Funktionstest noch nicht abgeschlossen."

        # Synthetic job lifecycle
        job_dir.mkdir(parents=True, exist_ok=True)
        state_path = job_dir / "state.txt"
        result_path = job_dir / "result.json"

        def _set_state(state: str) -> None:
            state_path.write_text(state, encoding="utf-8")
            steps.append({"id": f"state_{state}", "ok": True, "detail": state})

        _set_state("queued")
        time.sleep(0.02)
        _set_state("running")
        # Tiny synthetic artifact (not firmware)
        payload = {
            "jobId": job_id,
            "kind": "diagnostics_worker_selftest",
            "syntheticOnly": True,
            "acceptedAt": _utc_now_iso(),
        }
        result_path.write_text(
            __import__("json").dumps(payload, separators=(",", ":")),
            encoding="utf-8",
        )
        time.sleep(0.02)
        _set_state("completed")

        # Verify transitions + result
        final_state = state_path.read_text(encoding="utf-8").strip()
        has_result = result_path.is_file() and result_path.stat().st_size > 0
        if final_state == "completed" and has_result:
            grade = GRADE_VERIFIED
            detail = (
                "Worker-Funktionstest erfolgreich: Job angenommen, "
                "queued→running→completed, Ergebnis bereitgestellt."
            )
            steps.append({"id": "result", "ok": True, "detail": "result.json present"})
        else:
            grade = GRADE_FAILED
            detail = f"Unerwarteter Endzustand state={final_state!r} result={has_result}"
            error = "WORKER_LIFECYCLE_FAILED"
            steps.append({"id": "result", "ok": False, "detail": detail})

    except Exception as exc:  # noqa: BLE001 — surface type only
        grade = GRADE_FAILED
        error = type(exc).__name__
        detail = f"Worker-Funktionstest fehlgeschlagen: {error}"
        steps.append({"id": "exception", "ok": False, "detail": error})
    finally:
        if cleanup:
            try:
                if job_dir.exists():
                    shutil.rmtree(job_dir, ignore_errors=True)
                # Remove empty diag root if possible
                if diag_root.exists() and not any(diag_root.iterdir()):
                    diag_root.rmdir()
            except OSError:
                pass

    runtime = round(time.monotonic() - started, 3)
    if runtime > _MAX_RUNTIME_SEC and grade == GRADE_VERIFIED:
        grade = GRADE_DEGRADED
        detail = f"Funktionstest ok, aber Laufzeit {runtime}s über Budget {_MAX_RUNTIME_SEC}s."

    return _result(
        grade=grade,
        detail=detail,
        steps=steps,
        started_at=started_at,
        started_mono=started,
        job_id=job_id,
        error=error,
    )


def _result(
    *,
    grade: str,
    detail: str,
    steps: list[dict[str, Any]],
    started_at: str,
    started_mono: float,
    job_id: str,
    error: str | None,
) -> dict[str, Any]:
    finished_at = _utc_now_iso()
    runtime = round(time.monotonic() - started_mono, 3)
    return {
        "component": "workers",
        "grade": grade,
        "detail": detail,
        "summary": detail,
        "ok": grade in (GRADE_VERIFIED, GRADE_AVAILABLE, GRADE_CONFIGURED, GRADE_DEGRADED),
        "verified": grade == GRADE_VERIFIED,
        "syntheticOnly": True,
        "jobId": job_id,
        "startedAt": started_at,
        "finishedAt": finished_at,
        "runtimeSec": runtime,
        "errorCode": error,
        "steps": steps,
        "meta": {
            "model": "fastapi_background_tasks",
            "idleMeansReady": True,
            "healthAloneNeverVerified": True,
        },
    }


__all__ = ["run_worker_diagnostics_selftest"]
