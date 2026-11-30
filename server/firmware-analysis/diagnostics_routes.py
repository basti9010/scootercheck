"""Cycle 11 diagnostics route handlers (draft — NOT wired into APP).

# wire in PM — after Agents B/C land tea/ghidra probe modules, in app.py:

    from diagnostics_routes import create_diagnostics_router
    APP.include_router(create_diagnostics_router(require_auth=require_auth))

Do NOT merge this include until auth gate review is done. Leaving unwired
avoids merge fights on app.py across parallel Cycle 11 agents.

Endpoints:
  GET  /v1/diagnostics/status
  POST /v1/diagnostics/selftest
  GET  /v1/diagnostics/selftest/{job_id}

Auth gate (stricter than app.require_admin / job_auth.is_admin):
  - Refuse if authMode == open
  - Refuse if authMode == shared_token_admin (API_TOKEN_GRANTS_ADMIN=1 CRITICAL)
  - Accept ONLY JWT role=admin OR X-ScooterCheck-Token == ADMIN_API_TOKEN
  - Never grant via apiTokenGrantsAdmin / shared API_TOKEN alone

Rate limit / single-flight (ops notes — enforced lightly in-process):
  - Selftest: at most ONE in-flight job process-wide (_SELFTEST_LOCK + _active_job_id).
  - Suggested nginx/edge: limit_req on /v1/diagnostics/  (e.g. 10 r/m per admin IP).
  - Status GET is cheap; still admin-gated — do not expose on public unauth paths.
  - Do not overlap selftest with production Ghidra jobs if host RAM ≤ 4 GB
    (shares _HEAVY_ANALYSIS_LOCK semantics once B/C wire real probes).
"""
from __future__ import annotations

import threading
import uuid
from datetime import datetime, timezone
from typing import Any, Callable

from fastapi import APIRouter, Depends, HTTPException
from fastapi.responses import JSONResponse

from diagnostics_models import SelftestCreateResponse, SelftestJobStatus, SelftestRequest
from diagnostics_status import (
    assemble_diagnostics_status,
    diagnostics_auth_allowed,
    status_as_dict,
)
from job_auth import api_token_grants_admin

# --- in-memory selftest job table (draft; PM may later persist under WORK_DIR) ---
_SELFTEST_JOBS: dict[str, dict[str, Any]] = {}
_SELFTEST_LOCK = threading.Lock()
_ACTIVE_SELFTEST_ID: str | None = None

# Soft rate hint: reject new selftest if last create was < N seconds ago (same process).
_MIN_SELFTEST_INTERVAL_SEC = 30.0
_LAST_SELFTEST_CREATE_MONO: float = 0.0


def _utc_now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def enforce_diagnostics_admin(auth: dict[str, Any]) -> dict[str, Any]:
    """True-admin only. Never accept privilege via apiTokenGrantsAdmin.

    Call after require_auth (not require_admin — that still allows shared-token
    admin when API_TOKEN_GRANTS_ADMIN=1).
    """
    allowed, detail = diagnostics_auth_allowed()
    if not allowed:
        raise HTTPException(status_code=403, detail=detail)

    # Defense in depth: even if posture flips mid-request, never trust grants flag.
    if api_token_grants_admin() and not (
        auth.get("role") == "admin" or auth.get("adminToken") is True
    ):
        raise HTTPException(
            status_code=403,
            detail="diagnostics refused: shared-token-admin CRITICAL path",
        )

    if auth.get("auth") == "open":
        raise HTTPException(status_code=403, detail="diagnostics refused: auth=open")

    # JWT role=admin
    if auth.get("auth") == "jwt" and auth.get("role") == "admin":
        return auth

    # Dedicated ADMIN_API_TOKEN only (require_auth sets adminToken=True)
    if auth.get("auth") == "api_token" and auth.get("adminToken") is True:
        return auth

    raise HTTPException(
        status_code=403,
        detail="admin only (JWT role=admin or ADMIN_API_TOKEN) — shared API_TOKEN denied",
    )


def _component_rows_from_steps(steps: list[dict[str, Any]]) -> list[dict[str, Any]]:
    """Map selftest steps → primary UI component rows (server/tea/ghidra/worker)."""
    by_id = {str(s.get("id") or ""): s for s in steps}
    rows: list[dict[str, Any]] = []
    mapping = (
        ("status_snapshot", "server"),
        ("tea", "tea"),
        ("ghidra", "ghidra"),
        ("workers", "worker"),
    )
    for step_id, component in mapping:
        step = by_id.get(step_id)
        if not step:
            continue
        rows.append(
            {
                "id": component,
                "component": component,
                "grade": step.get("grade") or "UNKNOWN",
                "detail": step.get("detail") or "",
                "runtimeSec": step.get("runtimeSec"),
                "functionalTest": step.get("functionalTest"),
                "installation": step.get("installation"),
            }
        )
    return rows


def _overall_from_steps(steps: list[dict[str, Any]]) -> str:
    grades = [str(s.get("grade") or "UNKNOWN") for s in steps if s.get("id") in ("tea", "ghidra", "workers")]
    if not grades:
        return "UNKNOWN"
    if any(g == "FAILED" for g in grades):
        return "FAILED"
    if any(g == "DEGRADED" for g in grades):
        return "DEGRADED"
    if all(g == "VERIFIED" for g in grades):
        return "VERIFIED"
    if any(g == "VERIFIED" for g in grades) and any(g in ("AVAILABLE", "CONFIGURED") for g in grades):
        return "DEGRADED"
    if all(g in ("AVAILABLE", "CONFIGURED", "VERIFIED") for g in grades):
        return "AVAILABLE"
    return "UNKNOWN"


def _run_lightweight_selftest(job: dict[str, Any], body: SelftestRequest) -> None:
    """Full admin selftest: status snapshot + TEA/Ghidra/Worker functional probes.

    Flags alone never become VERIFIED. Worker health alone never becomes VERIFIED.
    Ghidra may take up to DEFAULT_TIMEOUT — job progress is updated between phases.
    """
    global _ACTIVE_SELFTEST_ID
    job_id = job["jobId"]
    steps: list[dict[str, Any]] = []
    try:
        job["state"] = "running"
        job["progressPercent"] = 5
        job["message"] = "Phase: Status-Snapshot"
        job["phase"] = "status"
        job["updatedAt"] = _utc_now_iso()
        job["startedAt"] = job.get("startedAt") or _utc_now_iso()

        status = assemble_diagnostics_status()
        steps.append(
            {
                "id": "status_snapshot",
                "grade": "AVAILABLE" if status.ok else "FAILED",
                "ok": bool(status.ok),
                "detail": f"{len(status.components)} Komponenten (Flags ≠ Funktionstest)",
                "functionalTest": "not_run",
                "installation": "detected" if status.ok else "unknown",
            }
        )
        job["progressPercent"] = 15
        job["result"] = {"steps": steps, "components": _component_rows_from_steps(steps)}
        job["updatedAt"] = _utc_now_iso()

        if body.includeTea:
            job["message"] = "Phase: NinebotTEA-Funktionstest (TEA-KAT, kein Passthrough)"
            job["phase"] = "tea"
            job["updatedAt"] = _utc_now_iso()
            tea = next((c for c in status.components if c.id == "decrypt"), None)
            try:
                from diagnostics_tea import run_tea_functional_selftest

                tea_started = datetime.now(timezone.utc)
                # C13.1: --help ≠ VERIFIED; shim/passthrough ≠ prod VERIFIED; KAT required.
                tea_result = run_tea_functional_selftest(
                    cleanup=True, allow_test_shim=False
                )
                tea_runtime = tea_result.get("runtimeSec")
                if tea_runtime is None:
                    tea_runtime = (
                        datetime.now(timezone.utc) - tea_started
                    ).total_seconds()
                grade = str(tea_result.get("grade") or "UNKNOWN")
                functional = str(
                    tea_result.get("functionalTest")
                    or (
                        "passed"
                        if grade == "VERIFIED"
                        else (
                            "failed"
                            if grade == "FAILED"
                            else "not_run"
                            if grade == "UNKNOWN"
                            else "ready_only"
                        )
                    )
                )
                steps.append(
                    {
                        "id": "tea",
                        "grade": grade,
                        "ok": grade in ("AVAILABLE", "CONFIGURED", "VERIFIED", "DEGRADED"),
                        "detail": tea_result.get("detail")
                        or tea_result.get("summary")
                        or tea_result.get("notes"),
                        "runtimeSec": round(float(tea_runtime), 3),
                        "functionalTest": functional,
                        "installation": "detected"
                        if grade in ("CONFIGURED", "AVAILABLE", "VERIFIED", "DEGRADED")
                        or tea_result.get("readinessGrade")
                        in ("CONFIGURED", "AVAILABLE", "VERIFIED")
                        else "missing",
                        "helpNeverVerified": True,
                        "passthroughCannotVerifyProduction": True,
                        "provenance": tea_result.get("provenance"),
                        "meta": {
                            k: tea_result.get(k)
                            for k in (
                                "errorCode",
                                "readinessGrade",
                                "syntheticOnly",
                                "testShimDetected",
                                "provenance",
                                "kat",
                            )
                            if tea_result.get(k) is not None
                        },
                    }
                )
            except Exception as tea_exc:
                steps.append(
                    {
                        "id": "tea",
                        "grade": tea.grade.value if tea else "FAILED",
                        "ok": False,
                        "detail": f"tea functional selftest error: {type(tea_exc).__name__}",
                        "functionalTest": "failed",
                        "installation": "unknown",
                        "helpNeverVerified": True,
                    }
                )
            job["progressPercent"] = 40
            job["result"] = {"steps": steps, "components": _component_rows_from_steps(steps)}
            job["updatedAt"] = _utc_now_iso()

        if body.includeGhidra:
            job["message"] = "Phase: Ghidra-Headless-Funktionstest (synthetische Fixture)"
            job["phase"] = "ghidra"
            job["updatedAt"] = _utc_now_iso()
            ghidra = next((c for c in status.components if c.id == "ghidra"), None)
            try:
                from diagnostics_ghidra import run_ghidra_diagnostics_selftest

                g_started = datetime.now(timezone.utc)
                g_result = run_ghidra_diagnostics_selftest()
                g_runtime = (datetime.now(timezone.utc) - g_started).total_seconds()
                g_grades = g_result.get("grades") if isinstance(g_result.get("grades"), dict) else {}
                grade = str(
                    (g_grades or {}).get("overall")
                    or g_result.get("overall")
                    or g_result.get("grade")
                    or "UNKNOWN"
                )
                verified = grade == "VERIFIED" or bool((g_grades or {}).get("verified"))
                functional = "passed" if verified else (
                    "failed" if grade == "FAILED" else "ready_only" if grade in ("AVAILABLE", "CONFIGURED") else "not_run"
                )
                steps.append(
                    {
                        "id": "ghidra",
                        "grade": grade,
                        "ok": grade in ("AVAILABLE", "CONFIGURED", "VERIFIED", "DEGRADED"),
                        "detail": g_result.get("exactMissingCause")
                        or g_result.get("overallCode")
                        or g_result.get("reason")
                        or g_result.get("summary"),
                        "runtimeSec": round(g_runtime, 3),
                        "functionalTest": functional,
                        "installation": "detected"
                        if grade in ("CONFIGURED", "AVAILABLE", "VERIFIED", "DEGRADED")
                        else "missing",
                        "executionVerified": bool(
                            g_result.get("executed") and verified
                        ),
                        # On-demand process: idle/absent process is not itself a failure.
                        "onDemand": True,
                    }
                )
            except Exception as g_exc:
                steps.append(
                    {
                        "id": "ghidra",
                        "grade": ghidra.grade.value if ghidra else "FAILED",
                        "ok": False,
                        "detail": f"ghidra selftest error: {type(g_exc).__name__}",
                        "functionalTest": "failed",
                        "installation": "unknown",
                        "onDemand": True,
                    }
                )
            job["progressPercent"] = 75
            job["result"] = {"steps": steps, "components": _component_rows_from_steps(steps)}
            job["updatedAt"] = _utc_now_iso()

        if body.includeWorkers:
            job["message"] = "Phase: Worker-Funktionstest (synthetischer Job)"
            job["phase"] = "workers"
            job["updatedAt"] = _utc_now_iso()
            try:
                from diagnostics_worker import run_worker_diagnostics_selftest

                w_result = run_worker_diagnostics_selftest(cleanup=True)
                grade = str(w_result.get("grade") or "UNKNOWN")
                functional = "passed" if w_result.get("verified") else (
                    "failed" if grade == "FAILED" else "ready_only"
                )
                steps.append(
                    {
                        "id": "workers",
                        "grade": grade,
                        "ok": bool(w_result.get("ok")),
                        "detail": w_result.get("detail") or w_result.get("summary"),
                        "runtimeSec": w_result.get("runtimeSec"),
                        "functionalTest": functional,
                        "installation": "detected",
                        "observedStates": w_result.get("observedStates"),
                        "pipeline": w_result.get("pipeline"),
                        "steps": w_result.get("steps"),
                        "meta": w_result.get("meta"),
                    }
                )
            except Exception as w_exc:
                steps.append(
                    {
                        "id": "workers",
                        "grade": "FAILED",
                        "ok": False,
                        "detail": f"worker selftest error: {type(w_exc).__name__}",
                        "functionalTest": "failed",
                        "installation": "unknown",
                    }
                )

        overall = _overall_from_steps(steps)
        job["state"] = "completed"
        job["progressPercent"] = 100
        job["phase"] = "done"
        job["message"] = (
            "Vollständige Serverdiagnose abgeschlossen. "
            "VERIFIED nur nach erfolgreichem Funktionstest — Flags allein zählen nicht."
        )
        job["overallGrade"] = overall
        job["finishedAt"] = _utc_now_iso()
        job["result"] = {
            "auth": status.auth.model_dump(mode="json"),
            "steps": steps,
            "components": _component_rows_from_steps(steps),
            "overallGrade": overall,
            "notes": list(status.notes) + [
                "Vollständige Diagnose: Installation ≠ Funktionstest.",
                "Grün/VERIFIED nur bei bestandenem Funktionstest.",
            ],
            "syntheticOnly": True,
        }
        job["updatedAt"] = _utc_now_iso()
    except Exception as exc:
        job["state"] = "failed"
        job["errorCode"] = "SELFTEST_FAILED"
        job["message"] = f"selftest error: {type(exc).__name__}"
        job["phase"] = "failed"
        job["finishedAt"] = _utc_now_iso()
        job["updatedAt"] = _utc_now_iso()
        job["result"] = {
            "steps": steps,
            "components": _component_rows_from_steps(steps),
            "overallGrade": "FAILED",
        }
    finally:
        with _SELFTEST_LOCK:
            if _ACTIVE_SELFTEST_ID == job_id:
                _ACTIVE_SELFTEST_ID = None


def create_diagnostics_router(*, require_auth: Callable[..., Any]) -> APIRouter:
    """Build router bound to app.require_auth (injected by PM to avoid cycles)."""

    router = APIRouter(prefix="/v1/diagnostics", tags=["diagnostics"])

    def require_diagnostics_admin(
        auth: dict[str, Any] = Depends(require_auth),
    ) -> dict[str, Any]:
        return enforce_diagnostics_admin(auth)

    @router.get("/status")
    def diagnostics_status(
        _: dict[str, Any] = Depends(require_diagnostics_admin),
    ) -> JSONResponse:
        # Cheap read — still admin-only. Prefer edge rate limit (see module docstring).
        return JSONResponse(status_as_dict())

    def _job_public_payload(job: dict[str, Any]) -> dict[str, Any]:
        """Shape for iOS + API clients (id aliases, components, overallGrade)."""
        result = job.get("result") if isinstance(job.get("result"), dict) else {}
        components = result.get("components") if isinstance(result, dict) else None
        return {
            "jobId": job["jobId"],
            "id": job["jobId"],
            "selftestId": job["jobId"],
            "state": job.get("state"),
            "status": job.get("state"),
            "progressPercent": job.get("progressPercent", 0),
            "message": job.get("message") or "",
            "errorCode": job.get("errorCode"),
            "phase": job.get("phase"),
            "createdAt": job.get("createdAt"),
            "startedAt": job.get("startedAt") or job.get("createdAt"),
            "finishedAt": job.get("finishedAt"),
            "updatedAt": job.get("updatedAt"),
            "overallGrade": job.get("overallGrade") or (result or {}).get("overallGrade"),
            "components": components or [],
            "result": result,
            "syntheticOnly": True,
        }

    @router.post("/selftest")
    def diagnostics_selftest_create(
        body: SelftestRequest | None = None,
        _: dict[str, Any] = Depends(require_diagnostics_admin),
    ) -> JSONResponse:
        """Enqueue full functional selftest (async thread; poll GET /selftest/{id}).

        Single-flight: rejects with 429 if another selftest is active.
        Soft interval: rejects with 429 if created < _MIN_SELFTEST_INTERVAL_SEC ago.
        """
        import time

        global _ACTIVE_SELFTEST_ID, _LAST_SELFTEST_CREATE_MONO

        body = body or SelftestRequest()
        now = time.monotonic()

        with _SELFTEST_LOCK:
            if _ACTIVE_SELFTEST_ID is not None:
                raise HTTPException(
                    status_code=429,
                    detail="selftest single-flight: another diagnostics selftest is running",
                )
            if (
                _LAST_SELFTEST_CREATE_MONO
                and (now - _LAST_SELFTEST_CREATE_MONO) < _MIN_SELFTEST_INTERVAL_SEC
            ):
                raise HTTPException(
                    status_code=429,
                    detail=(
                        f"selftest rate limit: wait "
                        f"{int(_MIN_SELFTEST_INTERVAL_SEC)}s between creates"
                    ),
                )

            job_id = str(uuid.uuid4())
            now_iso = _utc_now_iso()
            job: dict[str, Any] = {
                "jobId": job_id,
                "state": "queued",
                "progressPercent": 0,
                "message": "Vollständige Serverdiagnose in Warteschlange",
                "phase": "queued",
                "errorCode": None,
                "createdAt": now_iso,
                "startedAt": None,
                "finishedAt": None,
                "updatedAt": now_iso,
                "result": None,
                "overallGrade": None,
            }
            _SELFTEST_JOBS[job_id] = job
            _ACTIVE_SELFTEST_ID = job_id
            _LAST_SELFTEST_CREATE_MONO = now

        # Async so iOS can poll progress without blocking the HTTP request (Ghidra can be slow).
        thread = threading.Thread(
            target=_run_lightweight_selftest,
            args=(job, body),
            name=f"diagnostics-selftest-{job_id[:8]}",
            daemon=True,
        )
        thread.start()

        return JSONResponse(
            {
                **SelftestCreateResponse(
                    jobId=job_id,
                    state=job["state"],
                    message=job.get("message") or "",
                ).model_dump(),
                "id": job_id,
                "selftestId": job_id,
                "phase": job.get("phase"),
                "progressPercent": 0,
                "syntheticOnly": True,
            }
        )

    @router.get("/selftest/latest")
    def diagnostics_selftest_latest(
        _: dict[str, Any] = Depends(require_diagnostics_admin),
    ) -> JSONResponse:
        if not _SELFTEST_JOBS:
            raise HTTPException(status_code=404, detail="not found")
        # Prefer active, else most recently updated.
        active = None
        with _SELFTEST_LOCK:
            active_id = _ACTIVE_SELFTEST_ID
        if active_id and active_id in _SELFTEST_JOBS:
            active = _SELFTEST_JOBS[active_id]
        if active is None:
            active = max(
                _SELFTEST_JOBS.values(),
                key=lambda j: str(j.get("updatedAt") or j.get("createdAt") or ""),
            )
        return JSONResponse(_job_public_payload(active))

    @router.get("/selftest/{job_id}")
    def diagnostics_selftest_get(
        job_id: str,
        _: dict[str, Any] = Depends(require_diagnostics_admin),
    ) -> JSONResponse:
        job = _SELFTEST_JOBS.get(job_id)
        if not job:
            # Opaque 404 — no existence oracle beyond admin auth.
            raise HTTPException(status_code=404, detail="not found")
        return JSONResponse(_job_public_payload(job))

    return router


# Convenience exports for unit tests / PM without mounting the router.
__all__ = [
    "create_diagnostics_router",
    "enforce_diagnostics_admin",
    "_run_lightweight_selftest",
    "_SELFTEST_JOBS",
]
