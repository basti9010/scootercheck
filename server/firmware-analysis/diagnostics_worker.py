"""C13 Worker functional selftest — uses production `process_job` pipeline.

Not a fake state machine. Creates a real job dir + status.json and runs
`app.process_job` (same path as /v1/firmware/jobs). Ghidra is temporarily
disabled for this job to protect 4 GB Hetzner hosts (Ghidra has its own selftest).

Idle ≠ failure. /health alone ≠ VERIFIED.
"""
from __future__ import annotations

import json
import os
import shutil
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

_MAX_RUNTIME_SEC = 90.0


def _utc_now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def run_worker_diagnostics_selftest(*, cleanup: bool = True) -> dict[str, Any]:
    """Run a synthetic plaintext .bin through production process_job."""
    started = time.monotonic()
    started_at = _utc_now_iso()
    observed_states: list[str] = []
    job_id = f"diag-worker-{uuid.uuid4().hex[:12]}"
    detail = "Worker-Funktionstest nicht durchgeführt."
    grade = GRADE_UNKNOWN
    error: str | None = None
    job_dir: Path | None = None
    plaintext_store_copy: Path | None = None

    try:
        import app as app_mod

        fixture = (
            Path(__file__).resolve().parent
            / "testdata"
            / "diagnostics"
            / "synthetic_cortex_m_thumb.bin"
        )
        if not fixture.is_file():
            return _pack(
                grade=GRADE_FAILED,
                detail="synthetic fixture missing",
                started_at=started_at,
                started_mono=started,
                job_id=job_id,
                error="FIXTURE_MISSING",
                observed=observed_states,
            )

        # Same day layout as production uploads.
        day = app_mod._job_day_dir()
        job_dir = day / job_id
        app_mod._secure_mkdir(job_dir)
        upload_dir = job_dir / "upload"
        app_mod._secure_mkdir(upload_dir)
        # .bin name helps plaintext detection; content is synthetic Cortex stub.
        archive_path = upload_dir / "synthetic_diag_c13.bin"
        shutil.copy2(fixture, archive_path)
        archive_sha = app_mod.sha256_file(archive_path)

        meta = app_mod.JobRequestMeta(
            clientReportId="diagnostics-c13",
            originalFileName="synthetic_diag_c13.bin",
            archiveSHA256=archive_sha,
            models=["diagnostics"],
            controllerType="diag",
            allowDecrypt=True,
            allowLLM=False,
        )
        (job_dir / "request.json").write_text(
            json.dumps(meta.model_dump(), ensure_ascii=False, indent=2),
            encoding="utf-8",
        )

        job: dict[str, Any] = {
            "jobId": job_id,
            "state": "queued",
            "progressPercent": 5,
            "message": "diagnostics selftest — queued",
            "result": None,
            "errorCode": None,
            "dir": str(job_dir),
            "archivePath": str(archive_path),
            "archiveSHA256": archive_sha,
            "originalFileName": "synthetic_diag_c13.bin",
            "request": meta.model_dump(),
            "createdAt": _utc_now_iso(),
            "encSHA256": None,
            "plaintextSHA256": None,
            "plaintextPath": None,
            "plaintextSaved": False,
            "decompilePath": None,
            "decompileSaved": False,
            "createdBy": "diagnostics-selftest",
            "diagnosticsSynthetic": True,
        }
        observed_states.append("queued")
        app_mod.persist_job(job)

        # Track state transitions through production _update.
        orig_update = app_mod._update

        def _tracking_update(j: dict[str, Any], **kw: Any) -> None:
            st = kw.get("state")
            if isinstance(st, str) and (not observed_states or observed_states[-1] != st):
                observed_states.append(st)
            return orig_update(j, **kw)

        # Protect 4 GB hosts: Ghidra has a dedicated selftest; skip here.
        prev_ghidra = getattr(app_mod, "ENABLE_GHIDRA", True)
        app_mod._update = _tracking_update  # type: ignore[assignment]
        app_mod.ENABLE_GHIDRA = False
        # Avoid PermissionError when default STOCK_FW_DIR (/var/lib/…) is not writable
        # in CI/dev; production hosts already own that path.
        import stock_diff as stock_mod
        import tempfile as _tf

        stock_tmp = Path(_tf.mkdtemp(prefix="diag-stock-"))
        prev_stock = stock_mod.STOCK_FW_DIR
        stock_mod.STOCK_FW_DIR = stock_tmp
        try:
            # Same entrypoint as BackgroundTasks target.
            if not observed_states or observed_states[-1] != "running":
                # process_job may jump to decrypting — record semantic running.
                observed_states.append("running")
            app_mod.process_job(job_id)
        finally:
            app_mod._update = orig_update  # type: ignore[assignment]
            app_mod.ENABLE_GHIDRA = prev_ghidra
            stock_mod.STOCK_FW_DIR = prev_stock
            shutil.rmtree(stock_tmp, ignore_errors=True)

        final = app_mod.load_job(job_id) or {}
        final_state = str(final.get("state") or "")
        if final_state and (not observed_states or observed_states[-1] != final_state):
            observed_states.append(final_state)

        plaintext_ok = bool(final.get("plaintextSaved")) and bool(final.get("plaintextPath"))
        if plaintext_ok:
            plaintext_store_copy = Path(str(final["plaintextPath"]))

        has_queued = "queued" in observed_states
        has_running = any(
            s in observed_states
            for s in ("running", "decrypting", "decompiling", "analyzing")
        )
        has_completed = final_state == "completed"

        if has_queued and has_running and has_completed and plaintext_ok:
            grade = GRADE_VERIFIED
            detail = (
                "Worker-Funktionstest erfolgreich über process_job: "
                f"Zustände {observed_states} · plaintextSaved"
            )
        elif has_queued and has_running and final_state == "failed":
            grade = GRADE_FAILED
            detail = f"process_job failed: {final.get('errorCode')} {final.get('message')}"
            error = str(final.get("errorCode") or "JOB_FAILED")
        else:
            grade = GRADE_FAILED
            detail = (
                f"Unerwarteter Lifecycle state={final_state!r} observed={observed_states} "
                f"plaintextSaved={plaintext_ok}"
            )
            error = "WORKER_LIFECYCLE_FAILED"

    except Exception as exc:  # noqa: BLE001
        grade = GRADE_FAILED
        error = type(exc).__name__
        detail = f"Worker-Funktionstest fehlgeschlagen: {error}"
    finally:
        if cleanup:
            try:
                if job_dir and job_dir.exists():
                    shutil.rmtree(job_dir, ignore_errors=True)
                if plaintext_store_copy and plaintext_store_copy.is_file():
                    # Only delete diagnostics copies under PLAINTEXT_STORE day path.
                    name = plaintext_store_copy.name
                    if "diag-worker-" in name or name.startswith(job_id):
                        plaintext_store_copy.unlink(missing_ok=True)
            except OSError:
                pass
            try:
                import app as app_mod

                app_mod.JOBS.pop(job_id, None)
            except Exception:
                pass

    runtime = round(time.monotonic() - started, 3)
    if runtime > _MAX_RUNTIME_SEC and grade == GRADE_VERIFIED:
        grade = GRADE_DEGRADED
        detail = f"Funktionstest ok, aber Laufzeit {runtime}s über Budget {_MAX_RUNTIME_SEC}s."

    return _pack(
        grade=grade,
        detail=detail,
        started_at=started_at,
        started_mono=started,
        job_id=job_id,
        error=error,
        observed=observed_states,
    )


def _pack(
    *,
    grade: str,
    detail: str,
    started_at: str,
    started_mono: float,
    job_id: str,
    error: str | None,
    observed: list[str],
) -> dict[str, Any]:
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
        "finishedAt": _utc_now_iso(),
        "runtimeSec": runtime,
        "errorCode": error,
        "observedStates": observed,
        "pipeline": "app.process_job",
        "meta": {
            "model": "fastapi_background_tasks",
            "heavyAnalysisSingleFlight": True,
            "idleMeansReady": True,
            "healthAloneNeverVerified": True,
            "ghidraSkippedForResourceGuard": True,
            "usesProductionProcessJob": True,
        },
    }


__all__ = ["run_worker_diagnostics_selftest"]
