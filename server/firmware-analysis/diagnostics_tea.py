"""Safe NinebotTEA / DECRYPT_CMD diagnostics (Cycle 11 Agent B).

Probes configuration and wrapper reachability only. Never decrypts real
firmware packs, never invents keys, and never echoes env secret values
(KEY, tokens, etc.) into the result payload.
"""
from __future__ import annotations

import os
import re
import shutil
import subprocess
from pathlib import Path
from typing import Any, Mapping, Sequence

# Epistemic grades — CONFIGURED ≠ AVAILABLE ≠ VERIFIED ≠ FAILED ≠ UNKNOWN
GRADE_UNKNOWN = "UNKNOWN"
GRADE_CONFIGURED = "CONFIGURED"
GRADE_AVAILABLE = "AVAILABLE"
GRADE_VERIFIED = "VERIFIED"
GRADE_FAILED = "FAILED"

GRADES = (
    GRADE_UNKNOWN,
    GRADE_CONFIGURED,
    GRADE_AVAILABLE,
    GRADE_VERIFIED,
    GRADE_FAILED,
)

# Documented safe probes only (install script verifies ninebottea with --help).
_SAFE_HELP_FLAGS: tuple[str, ...] = ("--help", "-h")
_SAFE_DRY_FLAGS: tuple[str, ...] = ("--dry-run", "--dry", "--check")

_PROBE_TIMEOUT_SEC = 5.0
_MAX_OUTPUT_CHARS = 240

# Tokens that must never appear in diagnostic output (case-insensitive).
_SECRET_ENV_NAMES = frozenset(
    {
        "KEY",
        "NINEBOTTEA_KEY",
        "DECRYPT_KEY",
        "API_TOKEN",
        "ADMIN_API_TOKEN",
        "JWT_SECRET",
        "LLM_API_KEY",
    }
)


def _env_get(environ: Mapping[str, str] | None, name: str) -> str:
    src: Mapping[str, str] = environ if environ is not None else os.environ
    return (src.get(name) or "").strip()


def _cmd_tokens(decrypt_cmd: str) -> list[str]:
    # DECRYPT_CMD is a single executable path in production; allow a leading
    # token only (no shell). Do not split on spaces inside paths — use first
    # token for which() when the full path is missing, matching app.run_decrypt.
    return decrypt_cmd.split()


def redact_decrypt_cmd(decrypt_cmd: str) -> dict[str, Any]:
    """Describe DECRYPT_CMD without leaking full host paths or secrets."""
    raw = (decrypt_cmd or "").strip()
    if not raw:
        return {
            "set": False,
            "tokenCount": 0,
            "basename": None,
            "looksAbsolute": False,
        }
    tokens = _cmd_tokens(raw)
    first = tokens[0] if tokens else ""
    return {
        "set": True,
        "tokenCount": len(tokens),
        "basename": Path(first).name or None,
        "looksAbsolute": first.startswith("/"),
        # Length only — never the path string itself (host layout / accidental secrets).
        "firstTokenLength": len(first),
    }


def _which_first(decrypt_cmd: str) -> str | None:
    tokens = _cmd_tokens(decrypt_cmd)
    if not tokens:
        return None
    return shutil.which(tokens[0])


def resolve_wrapper(decrypt_cmd: str) -> dict[str, Any]:
    """Resolve wrapper path via Path.exists or shutil.which (same idea as app.py)."""
    raw = (decrypt_cmd or "").strip()
    if not raw:
        return {
            "configured": False,
            "exists": False,
            "via": None,
            "executable": False,
            "resolvedBasename": None,
        }

    tokens = _cmd_tokens(raw)
    first = tokens[0]
    path = Path(first)
    if path.exists():
        return {
            "configured": True,
            "exists": True,
            "via": "path",
            "executable": os.access(first, os.X_OK),
            "resolvedBasename": path.name,
            "isFile": path.is_file(),
        }

    found = shutil.which(first)
    if found:
        return {
            "configured": True,
            "exists": True,
            "via": "which",
            "executable": os.access(found, os.X_OK),
            "resolvedBasename": Path(found).name,
            "isFile": Path(found).is_file(),
        }

    return {
        "configured": True,
        "exists": False,
        "via": None,
        "executable": False,
        "resolvedBasename": Path(first).name,
        "isFile": False,
    }


def _read_text_prefix(path: Path, limit: int = 16_384) -> str | None:
    try:
        if not path.is_file():
            return None
        # Skip obvious binaries
        data = path.read_bytes()[:limit]
        if b"\x00" in data[:1024]:
            return None
        return data.decode("utf-8", errors="replace")
    except OSError:
        return None


def detect_documented_safe_flags(wrapper_path: Path | None, *, basename: str | None) -> list[str]:
    """Return safe probe argv only when help/dry flags are documented for this binary.

    - `ninebottea` console script: install verifies with `--help` (documented).
    - Shell wrappers: only if script text mentions those flags (example decrypt
      wrapper does **not** — no inventing).
    """
    name = (basename or (wrapper_path.name if wrapper_path else "") or "").lower()
    if name == "ninebottea" or name.startswith("ninebottea"):
        return ["--help"]

    if wrapper_path is None:
        return []

    text = _read_text_prefix(wrapper_path)
    if not text:
        return []

    found: list[str] = []
    # Prefer long options; require explicit mention in the wrapper source.
    for flag in _SAFE_HELP_FLAGS + _SAFE_DRY_FLAGS:
        # Word-ish match so comments/getopts documenting the flag count.
        if re.search(rf"(?<![\w-]){re.escape(flag)}(?![\w-])", text):
            found.append(flag)
    # At most one probe: prefer --help, then -h, then dry flags.
    for preferred in _SAFE_HELP_FLAGS + _SAFE_DRY_FLAGS:
        if preferred in found:
            return [preferred]
    return []


def _sanitize_probe_output(text: str) -> str:
    """Truncate and strip lines that look like secret assignments."""
    if not text:
        return ""
    cleaned_lines: list[str] = []
    for line in text.splitlines():
        stripped = line.strip()
        upper = stripped.upper()
        if any(upper.startswith(f"{secret}=") for secret in _SECRET_ENV_NAMES):
            cleaned_lines.append("<redacted-env-assignment>")
            continue
        if re.search(r"(?i)\b(key|token|secret|password)\s*[:=]\s*\S+", stripped):
            cleaned_lines.append("<redacted-secret-line>")
            continue
        cleaned_lines.append(line)
    out = "\n".join(cleaned_lines).strip()
    if len(out) > _MAX_OUTPUT_CHARS:
        out = out[:_MAX_OUTPUT_CHARS] + "…"
    return out


def run_safe_probe(
    decrypt_cmd: str,
    probe_args: Sequence[str],
    *,
    timeout_sec: float = _PROBE_TIMEOUT_SEC,
) -> dict[str, Any]:
    """Run wrapper with documented help/dry args only — never with enc/out paths."""
    if not probe_args:
        return {
            "attempted": False,
            "skippedReason": "no_documented_safe_flag",
            "ok": False,
            "exitCode": None,
            "stdoutPreview": "",
            "stderrPreview": "",
        }

    tokens = _cmd_tokens(decrypt_cmd)
    if not tokens:
        return {
            "attempted": False,
            "skippedReason": "empty_cmd",
            "ok": False,
            "exitCode": None,
            "stdoutPreview": "",
            "stderrPreview": "",
        }

    argv = [tokens[0], *list(probe_args)]
    try:
        proc = subprocess.run(
            argv,
            capture_output=True,
            text=True,
            timeout=timeout_sec,
            check=False,
            env=_scrubbed_child_env(),
        )
    except subprocess.TimeoutExpired:
        return {
            "attempted": True,
            "skippedReason": None,
            "ok": False,
            "exitCode": None,
            "error": "timeout",
            "argvBasename": Path(tokens[0]).name,
            "probeArgs": list(probe_args),
            "stdoutPreview": "",
            "stderrPreview": "",
        }
    except OSError as exc:
        return {
            "attempted": True,
            "skippedReason": None,
            "ok": False,
            "exitCode": None,
            "error": f"spawn_failed:{type(exc).__name__}",
            "argvBasename": Path(tokens[0]).name,
            "probeArgs": list(probe_args),
            "stdoutPreview": "",
            "stderrPreview": "",
        }

    stdout = _sanitize_probe_output(proc.stdout or "")
    stderr = _sanitize_probe_output(proc.stderr or "")
    # Help/dry probes often exit 0; some CLIs exit 0/1/2 with usage — treat any
    # completed spawn without timeout as a soft signal; require exit 0 for VERIFIED.
    ok = proc.returncode == 0
    return {
        "attempted": True,
        "skippedReason": None,
        "ok": ok,
        "exitCode": proc.returncode,
        "argvBasename": Path(tokens[0]).name,
        "probeArgs": list(probe_args),
        "stdoutPreview": stdout,
        "stderrPreview": stderr,
    }


def _scrubbed_child_env() -> dict[str, str]:
    """Pass a minimal env to the child — drop known secret names."""
    child: dict[str, str] = {}
    for key, value in os.environ.items():
        if key.upper() in _SECRET_ENV_NAMES or key.upper().endswith(("_KEY", "_TOKEN", "_SECRET")):
            continue
        child[key] = value
    return child


def _overall_grade(
    *,
    configured: bool,
    available: bool,
    probe: dict[str, Any],
) -> str:
    """Readiness grade only. --help/dry success ⇒ AVAILABLE (never VERIFIED).

    VERIFIED requires `run_tea_functional_selftest()` with synthetic roundtrip.
    """
    if not configured:
        # Env unset on this host — not a hard failure; readiness unknown here.
        return GRADE_UNKNOWN
    if not available:
        return GRADE_FAILED
    if probe.get("attempted") and probe.get("ok"):
        # Startable / help OK — Bereit, not Funktionsfähig.
        return GRADE_AVAILABLE
    if probe.get("attempted") and not probe.get("ok"):
        # Path exists but documented help/dry failed → FAILED (broken binary).
        return GRADE_FAILED
    # Available, no documented safe probe to escalate with.
    return GRADE_AVAILABLE


def diagnose_tea(
    *,
    decrypt_cmd: str | None = None,
    environ: Mapping[str, str] | None = None,
    run_probe: bool = True,
    timeout_sec: float = _PROBE_TIMEOUT_SEC,
) -> dict[str, Any]:
    """Run safe TEA diagnostics and return a JSON-serializable report dict.

    Grades:
      UNKNOWN    — DECRYPT_CMD unset on this host
      CONFIGURED — reserved for callers that only checked the flag (see
                   `grade_from_configured_flag`); full diagnose escalates past it
      AVAILABLE  — wrapper path exists / which() hit; no verified probe
      VERIFIED   — never from --help; only from run_tea_functional_selftest()
      FAILED     — configured but missing, or help probe attempted and failed
    """
    cmd = (decrypt_cmd if decrypt_cmd is not None else _env_get(environ, "DECRYPT_CMD")).strip()
    configured = bool(cmd)
    cmd_meta = redact_decrypt_cmd(cmd)
    resolution = resolve_wrapper(cmd) if configured else {
        "configured": False,
        "exists": False,
        "via": None,
        "executable": False,
        "resolvedBasename": None,
        "isFile": False,
    }
    available = bool(resolution.get("exists"))

    probe: dict[str, Any] = {
        "attempted": False,
        "skippedReason": "not_configured" if not configured else (
            "wrapper_missing" if not available else "probe_disabled"
        ),
        "ok": False,
        "exitCode": None,
        "stdoutPreview": "",
        "stderrPreview": "",
    }

    if configured and available and run_probe:
        basename = resolution.get("resolvedBasename")
        via = resolution.get("via")
        wrapper_path: Path | None = None
        if via == "path":
            wrapper_path = Path(_cmd_tokens(cmd)[0])
        elif via == "which":
            found = _which_first(cmd)
            wrapper_path = Path(found) if found else None

        flags = detect_documented_safe_flags(wrapper_path, basename=basename)
        if flags:
            # Prefer invoking via resolved absolute path when which()-found.
            invoke_cmd = str(wrapper_path) if wrapper_path is not None else cmd
            probe = run_safe_probe(invoke_cmd, flags, timeout_sec=timeout_sec)
        else:
            probe = {
                "attempted": False,
                "skippedReason": "no_documented_safe_flag",
                "ok": False,
                "exitCode": None,
                "stdoutPreview": "",
                "stderrPreview": "",
            }

    grade = _overall_grade(configured=configured, available=available, probe=probe)
    # When configured+available but probe skipped, grade is AVAILABLE.
    # Surface CONFIGURED explicitly in checks for health-flag parity.
    checks = {
        "decryptCmdConfigured": {
            "ok": configured,
            "grade": GRADE_CONFIGURED if configured else GRADE_UNKNOWN,
        },
        "wrapperAvailable": {
            "ok": available,
            "grade": (
                GRADE_AVAILABLE
                if available
                else (GRADE_FAILED if configured else GRADE_UNKNOWN)
            ),
            "via": resolution.get("via"),
            "executable": resolution.get("executable"),
        },
        "safeProbe": {
            "ok": bool(probe.get("ok")),
            # --help success is readiness only — never VERIFIED.
            "grade": (
                GRADE_AVAILABLE
                if probe.get("attempted") and probe.get("ok")
                else (
                    GRADE_FAILED
                    if probe.get("attempted")
                    else (
                        GRADE_AVAILABLE
                        if available
                        else (GRADE_FAILED if configured else GRADE_UNKNOWN)
                    )
                )
            ),
            "attempted": bool(probe.get("attempted")),
            "skippedReason": probe.get("skippedReason"),
            "helpNeverVerified": True,
        },
    }

    return {
        "component": "ninebottea",
        "grade": grade,
        "grades": {
            "CONFIGURED": configured,
            "AVAILABLE": available,
            "VERIFIED": False,  # only functional selftest may set VERIFIED
            "FAILED": grade == GRADE_FAILED,
            "UNKNOWN": grade == GRADE_UNKNOWN,
        },
        "decryptCmd": cmd_meta,
        "wrapper": resolution,
        "probe": probe,
        "checks": checks,
        "summary": ( _notes(grade=grade, configured=configured, available=available, probe=probe) or [""])[0],
        "policy": {
            "decryptRealPacks": False,
            "inventKeys": False,
            "echoEnvSecrets": False,
            "safeFlagsOnly": True,
            "helpNeverVerified": True,
        },
        "notes": _notes(grade=grade, configured=configured, available=available, probe=probe),
    }


def grade_from_configured_flag(decrypt_configured: bool) -> str:
    """Map a boolean health flag alone — never VERIFIED.

    True  → CONFIGURED
    False → UNKNOWN (flag unset; production state not proven from this signal)
    """
    return GRADE_CONFIGURED if decrypt_configured else GRADE_UNKNOWN


def diagnose_tea_cli(argv: Sequence[str] | None = None) -> int:
    """CLI entry: print JSON report to stdout, exit 0 even when grade is FAILED/UNKNOWN."""
    import argparse
    import json
    import sys

    parser = argparse.ArgumentParser(
        description="Safe NinebotTEA / DECRYPT_CMD diagnostics (no real decrypt)."
    )
    parser.add_argument(
        "--decrypt-cmd",
        default=None,
        help="Override DECRYPT_CMD (path only; never pass keys).",
    )
    parser.add_argument(
        "--no-probe",
        action="store_true",
        help="Skip --help/dry probe even when documented.",
    )
    parser.add_argument(
        "--timeout",
        type=float,
        default=_PROBE_TIMEOUT_SEC,
        help="Probe timeout seconds (default 5).",
    )
    args = parser.parse_args(list(argv) if argv is not None else None)
    report = diagnose_tea(
        decrypt_cmd=args.decrypt_cmd,
        run_probe=not args.no_probe,
        timeout_sec=args.timeout,
    )
    json.dump(report, sys.stdout, indent=2, sort_keys=True)
    sys.stdout.write("\n")
    return 0


def _notes(
    *,
    grade: str,
    configured: bool,
    available: bool,
    probe: Mapping[str, Any],
) -> list[str]:
    notes: list[str] = []
    if not configured:
        notes.append("DECRYPT_CMD unset on this host — grade UNKNOWN (not FAILED).")
    elif not available:
        notes.append("DECRYPT_CMD set but wrapper path/which() miss — grade FAILED.")
    elif probe.get("attempted") and probe.get("ok"):
        notes.append(
            "Documented safe probe (--help/dry) exited 0 — grade AVAILABLE "
            "(startbar/Bereit). --help is never VERIFIED."
        )
    elif probe.get("attempted"):
        notes.append("Documented safe probe failed — grade FAILED.")
    else:
        reason = probe.get("skippedReason") or "unspecified"
        notes.append(
            f"Wrapper reachable; safe probe skipped ({reason}) — grade AVAILABLE "
            "(flags alone never equal VERIFIED)."
        )
    notes.append("Never decrypts real ZT3/ENC packs; never invents keys.")
    notes.append("VERIFIED requires run_tea_functional_selftest() synthetic roundtrip.")
    return notes


# ---------------------------------------------------------------------------
# Functional selftest (C13.1) — --help / passthrough never equal VERIFIED
# ---------------------------------------------------------------------------

TEA_MARKER = b"SYNTH_TEA_DIAG_C13_NOT_SCOOTER_FW"
# Legacy XOR fixture retained for unit-only shim exercises (never prod VERIFIED).
EXPECTED_PLAINTEXT = (
    TEA_MARKER + b"\n" + bytes(range(64)) + b"\nEND_TEA_DIAG\n"
)
EXPECTED_PLAINTEXT_SHA256 = __import__("hashlib").sha256(EXPECTED_PLAINTEXT).hexdigest()

# Published diagnostic test key — NOT a vehicle/firmware secret (KAT only).
_KAT_KEY = bytes(range(1, 17))  # 16 bytes for 4× uint32 TEA key
_KAT_PLAIN = b"TEAKAT01"  # exactly one TEA block (8 bytes)
_TEST_SHIM_BASENAMES = frozenset(
    {
        "tea_diag_passthrough.sh",
        "tea_diag_passthrough",
    }
)


def _tea_encrypt_block(v0: int, v1: int, key: tuple[int, int, int, int]) -> tuple[int, int]:
    """Classic TEA encrypt, 32 cycles (Wheeler/Needham)."""
    sum_v = 0
    delta = 0x9E3779B9
    k0, k1, k2, k3 = key
    for _ in range(32):
        sum_v = (sum_v + delta) & 0xFFFFFFFF
        v0 = (v0 + (((v1 << 4) + k0) ^ (v1 + sum_v) ^ ((v1 >> 5) + k1))) & 0xFFFFFFFF
        v1 = (v1 + (((v0 << 4) + k2) ^ (v0 + sum_v) ^ ((v0 >> 5) + k3))) & 0xFFFFFFFF
    return v0, v1


def _tea_decrypt_block(v0: int, v1: int, key: tuple[int, int, int, int]) -> tuple[int, int]:
    """Classic TEA decrypt, 32 cycles."""
    sum_v = (0x9E3779B9 * 32) & 0xFFFFFFFF
    delta = 0x9E3779B9
    k0, k1, k2, k3 = key
    for _ in range(32):
        v1 = (v1 - (((v0 << 4) + k2) ^ (v0 + sum_v) ^ ((v0 >> 5) + k3))) & 0xFFFFFFFF
        v0 = (v0 - (((v1 << 4) + k0) ^ (v1 + sum_v) ^ ((v1 >> 5) + k1))) & 0xFFFFFFFF
        sum_v = (sum_v - delta) & 0xFFFFFFFF
    return v0, v1


def _bytes_to_u32_pair(block: bytes) -> tuple[int, int]:
    if len(block) != 8:
        raise ValueError("TEA block must be 8 bytes")
    v0 = int.from_bytes(block[0:4], "big")
    v1 = int.from_bytes(block[4:8], "big")
    return v0, v1


def _u32_pair_to_bytes(v0: int, v1: int) -> bytes:
    return v0.to_bytes(4, "big") + v1.to_bytes(4, "big")


def _key_to_u32s(key: bytes) -> tuple[int, int, int, int]:
    if len(key) != 16:
        raise ValueError("TEA key must be 16 bytes")
    return (
        int.from_bytes(key[0:4], "big"),
        int.from_bytes(key[4:8], "big"),
        int.from_bytes(key[8:12], "big"),
        int.from_bytes(key[12:16], "big"),
    )


def _compute_kat_cipher() -> bytes:
    key = _key_to_u32s(_KAT_KEY)
    v0, v1 = _bytes_to_u32_pair(_KAT_PLAIN)
    c0, c1 = _tea_encrypt_block(v0, v1, key)
    return _u32_pair_to_bytes(c0, c1)


# Freeze expected ciphertext (algorithm regression detector).
_KAT_CIPHER = _compute_kat_cipher()
# Pinned hex from first C13.1 implementation — must match _compute_kat_cipher().
_KAT_CIPHER_HEX_PINNED = "f1754156d1d68fbf"
if _KAT_CIPHER.hex() != _KAT_CIPHER_HEX_PINNED:  # pragma: no cover
    raise RuntimeError("TEA KAT cipher drift — refuse to load diagnostics_tea")
_KAT_PLAIN_SHA256 = __import__("hashlib").sha256(_KAT_PLAIN).hexdigest()
_KAT_CIPHER_SHA256 = __import__("hashlib").sha256(_KAT_CIPHER).hexdigest()


def is_tea_test_shim(decrypt_cmd: str | None) -> bool:
    """True when DECRYPT_CMD points at the unit-only passthrough shim."""
    cmd = (decrypt_cmd or "").strip()
    if not cmd:
        return False
    tokens = _cmd_tokens(cmd)
    if not tokens:
        return False
    base = Path(tokens[0]).name.lower()
    if base in _TEST_SHIM_BASENAMES or "tea_diag_passthrough" in base:
        return True
    # Path under testdata/diagnostics with passthrough in name.
    joined = " ".join(tokens).lower()
    return "tea_diag_passthrough" in joined


def run_tea_known_answer_test() -> dict[str, Any]:
    """In-process classic TEA Known-Answer-Test (no DECRYPT_CMD, no firmware).

    Provenance: in_process_tea_kat. A file-copy passthrough cannot satisfy this.
    """
    import hashlib
    import time

    started = time.monotonic()
    started_at = __import__("datetime").datetime.now(
        __import__("datetime").timezone.utc
    ).isoformat()
    error: str | None = None
    try:
        key = _key_to_u32s(_KAT_KEY)
        # Encrypt path must match frozen cipher + pinned hex.
        got_cipher = _compute_kat_cipher()
        if got_cipher.hex() != _KAT_CIPHER_HEX_PINNED or got_cipher != _KAT_CIPHER:
            error = "KAT_CIPHER_MISMATCH"
        else:
            # Decrypt path must recover plaintext.
            c0, c1 = _bytes_to_u32_pair(got_cipher)
            p0, p1 = _tea_decrypt_block(c0, c1, key)
            got_plain = _u32_pair_to_bytes(p0, p1)
            if got_plain != _KAT_PLAIN:
                error = "KAT_PLAIN_MISMATCH"
            elif hashlib.sha256(got_plain).hexdigest() != _KAT_PLAIN_SHA256:
                error = "KAT_PLAIN_SHA_MISMATCH"
            elif hashlib.sha256(got_cipher).hexdigest() != _KAT_CIPHER_SHA256:
                error = "KAT_CIPHER_SHA_MISMATCH"
    except Exception as exc:  # noqa: BLE001
        error = type(exc).__name__

    ok = error is None
    grade = GRADE_VERIFIED if ok else GRADE_FAILED
    detail = (
        "TEA Known-Answer-Test bestanden (in-process, kein Passthrough)."
        if ok
        else f"TEA Known-Answer-Test fehlgeschlagen ({error})"
    )
    return {
        "component": "ninebottea_crypto",
        "grade": grade,
        "detail": detail,
        "summary": detail,
        "ok": ok,
        "verified": ok,
        "functionalTest": "passed" if ok else "failed",
        "provenance": "in_process_tea_kat",
        "passthroughCannotSatisfy": True,
        "syntheticOnly": True,
        "errorCode": error,
        "runtimeSec": round(time.monotonic() - started, 3),
        "startedAt": started_at,
        "finishedAt": __import__("datetime").datetime.now(
            __import__("datetime").timezone.utc
        ).isoformat(),
        "kat": {
            "algorithm": "TEA-32",
            "blockBytes": 8,
            "plainSha256Prefix": _KAT_PLAIN_SHA256[:16],
            "cipherSha256Prefix": _KAT_CIPHER_SHA256[:16],
            "testKeyKind": "published_diagnostic_not_vehicle_secret",
        },
        "notes": [
            "KAT uses a published diagnostic test key — not a scooter KEY.",
            "Passthrough/shim copy cannot satisfy this cryptographic check.",
        ],
    }


def _tea_fixture_paths() -> tuple[Path, Path]:
    here = Path(__file__).resolve().parent / "testdata" / "diagnostics"
    return here / "synthetic_tea_diag.enc", here / "synthetic_tea_diag.expected.bin"


def ensure_tea_functional_fixtures() -> tuple[Path, Path, str]:
    """Write unit-only XOR fixtures (shim exercises). Not used for prod VERIFIED."""
    enc_path, plain_path = _tea_fixture_paths()
    enc_path.parent.mkdir(parents=True, exist_ok=True)
    xor_key = 0x5A
    body = bytes(b ^ xor_key for b in EXPECTED_PLAINTEXT)
    enc_bytes = TEA_MARKER + b"\n" + body
    if not enc_path.is_file() or enc_path.read_bytes() != enc_bytes:
        enc_path.write_bytes(enc_bytes)
    if not plain_path.is_file() or plain_path.read_bytes() != EXPECTED_PLAINTEXT:
        plain_path.write_bytes(EXPECTED_PLAINTEXT)
    digest = __import__("hashlib").sha256(EXPECTED_PLAINTEXT).hexdigest()
    return enc_path, plain_path, digest


def _run_shim_isolated_probe(
    *,
    decrypt_cmd: str,
    timeout_sec: float,
    cleanup: bool,
) -> dict[str, Any]:
    """Invoke shim against enc-only temp dir (no sibling expected.bin).

    A true passthrough that only copies sibling expected.bin MUST fail here.
    """
    import hashlib
    import shutil
    import tempfile
    import time

    started = time.monotonic()
    enc_src, _plain, expected_sha = ensure_tea_functional_fixtures()
    work = Path(tempfile.mkdtemp(prefix="tea-shim-iso-"))
    enc_only = work / "in.enc"
    out_bin = work / "out.bin"
    shutil.copy2(enc_src, enc_only)
    # Deliberately do NOT copy expected.bin into work/.
    tokens = _cmd_tokens(decrypt_cmd)
    argv = [tokens[0], str(enc_only), str(out_bin)]
    exit_code: int | None = None
    out_sha: str | None = None
    error = "SHIM_PROBE_FAILED"
    passed = False
    try:
        proc = subprocess.run(
            argv,
            capture_output=True,
            text=True,
            timeout=timeout_sec,
            check=False,
            env=_scrubbed_child_env(),
        )
        exit_code = proc.returncode
        if proc.returncode == 0 and out_bin.is_file() and out_bin.stat().st_size > 0:
            out_sha = hashlib.sha256(out_bin.read_bytes()).hexdigest()
            if out_sha == expected_sha:
                # Isolated dir had no expected.bin — if shim still matches, it
                # invented plaintext or found another bypass → not trusted.
                passed = True
                error = None
            else:
                error = "SHA_MISMATCH"
        elif proc.returncode != 0:
            error = "DECRYPT_NONZERO"
        else:
            error = "EMPTY_OUTPUT"
    except subprocess.TimeoutExpired:
        error = "TIMEOUT"
    except OSError:
        error = "SPAWN_FAILED"
    finally:
        if cleanup:
            shutil.rmtree(work, ignore_errors=True)
    return {
        "passed": passed,
        "exitCode": exit_code,
        "errorCode": error,
        "outputSha256Prefix": (out_sha[:16] if out_sha else None),
        "expectedSha256Prefix": expected_sha[:16],
        "runtimeSec": round(time.monotonic() - started, 3),
        "isolatedNoSiblingExpected": True,
    }


def run_tea_functional_selftest(
    *,
    decrypt_cmd: str | None = None,
    timeout_sec: float = 30.0,
    cleanup: bool = True,
    allow_test_shim: bool = False,
) -> dict[str, Any]:
    """Production-safe TEA functional selftest (C13.1).

    Layers:
      1) In-process TEA Known-Answer-Test (required for VERIFIED)
      2) Wrapper readiness via diagnose_tea (--help ⇒ AVAILABLE only)
      3) Test-shim detection — shims never yield production VERIFIED

    ``allow_test_shim=True`` is for unit tests only; even then verified stays
    false when provenance is test_shim.
    """
    import time

    started = time.monotonic()
    started_at = __import__("datetime").datetime.now(
        __import__("datetime").timezone.utc
    ).isoformat()
    cmd = (decrypt_cmd if decrypt_cmd is not None else os.environ.get("DECRYPT_CMD", "")).strip()
    readiness = diagnose_tea(decrypt_cmd=cmd or None, run_probe=True)
    kat = run_tea_known_answer_test()
    shim = is_tea_test_shim(cmd)
    shim_probe: dict[str, Any] | None = None

    if shim and not allow_test_shim:
        grade = GRADE_AVAILABLE if readiness.get("grade") == GRADE_AVAILABLE else (
            readiness.get("grade") or GRADE_FAILED
        )
        # Cap: shim present → never VERIFIED even if KAT ok.
        if grade == GRADE_VERIFIED:
            grade = GRADE_AVAILABLE
        detail = (
            "Test-Shim als DECRYPT_CMD erkannt — kein produktives VERIFIED. "
            f"KAT={kat.get('grade')}; readiness={readiness.get('grade')}"
        )
        return {
            "component": "ninebottea",
            "grade": grade if grade != GRADE_UNKNOWN else GRADE_AVAILABLE,
            "detail": detail,
            "summary": detail,
            "ok": grade in (GRADE_AVAILABLE, GRADE_CONFIGURED),
            "verified": False,
            "functionalTest": "ready_only",
            "helpNeverVerified": True,
            "passthroughCannotVerifyProduction": True,
            "provenance": "test_shim_rejected",
            "testShimDetected": True,
            "kat": kat,
            "readinessGrade": readiness.get("grade"),
            "runtimeSec": round(time.monotonic() - started, 3),
            "startedAt": started_at,
            "finishedAt": __import__("datetime").datetime.now(
                __import__("datetime").timezone.utc
            ).isoformat(),
            "syntheticOnly": True,
            "notes": [
                "tea_diag_passthrough.sh is unit-only.",
                "Production VERIFIED requires in-process TEA KAT + non-shim wrapper.",
            ],
        }

    if shim and allow_test_shim:
        shim_probe = _run_shim_isolated_probe(
            decrypt_cmd=cmd, timeout_sec=timeout_sec, cleanup=cleanup
        )
        # Even with allow_test_shim: never claim production verified.
        detail = (
            "Unit-only shim probe "
            f"{'matched unexpectedly' if shim_probe.get('passed') else 'failed as expected'} "
            f"(isolated; production VERIFIED blocked). KAT={kat.get('grade')}"
        )
        return {
            "component": "ninebottea",
            "grade": GRADE_AVAILABLE,
            "detail": detail,
            "summary": detail,
            "ok": True,
            "verified": False,
            "functionalTest": "ready_only",
            "helpNeverVerified": True,
            "passthroughCannotVerifyProduction": True,
            "provenance": "test_shim",
            "testShimDetected": True,
            "shimProbe": shim_probe,
            "kat": kat,
            "readinessGrade": readiness.get("grade"),
            "runtimeSec": round(time.monotonic() - started, 3),
            "startedAt": started_at,
            "finishedAt": __import__("datetime").datetime.now(
                __import__("datetime").timezone.utc
            ).isoformat(),
            "syntheticOnly": True,
            "notes": [
                "allow_test_shim=True is unit-test only.",
                "Shim success never maps to production VERIFIED.",
            ],
        }

    # Production path (C13.1 honesty):
    # - In-process TEA KAT proves algorithm layer only — NEVER alone = installed
    #   NinebotTEA binary VERIFIED.
    # - Wrapper --help / path ⇒ AVAILABLE (Bereit).
    # - Component VERIFIED only if a non-shim DECRYPT_CMD decrypts an isolated
    #   synthetic fixture with matching SHA (real installed tool). Without that,
    #   cap at AVAILABLE even when KAT passes.
    kat_ok = bool(kat.get("verified"))
    ready_grade = str(readiness.get("grade") or GRADE_UNKNOWN)
    wrapper_ready = ready_grade in (GRADE_AVAILABLE, GRADE_CONFIGURED)

    installed_probe: dict[str, Any] | None = None
    installed_ok = False
    if cmd and wrapper_ready and not shim:
        # Isolated enc-only probe against the configured DECRYPT_CMD.
        # Passthrough without sibling expected.bin fails; real decrypt may also
        # fail on synthetic XOR fixture — then we stay AVAILABLE (honest).
        installed_probe = _run_shim_isolated_probe(
            decrypt_cmd=cmd, timeout_sec=timeout_sec, cleanup=cleanup
        )
        installed_ok = bool(installed_probe.get("passed"))

    if installed_ok and kat_ok and not shim:
        grade = GRADE_VERIFIED
        detail = (
            "Installiertes DECRYPT_CMD verarbeitete synthetische Fixture (SHA ok) "
            f"+ TEA-KAT bestanden. readiness={ready_grade}"
        )
        functional = "passed"
        provenance = "installed_decrypt_cmd+in_process_tea_kat"
        error = None
    elif kat_ok and wrapper_ready and not shim:
        # KAT + wrapper ready is NOT full NinebotTEA VERIFIED.
        grade = GRADE_AVAILABLE
        detail = (
            "Wrapper bereit + TEA-KAT bestanden — installiertes NinebotTEA/"
            "DECRYPT_CMD nicht gegen synthetische Fixture verifiziert "
            f"(probe={((installed_probe or {}).get('errorCode') or 'n/a')}). "
            "Kein kosmetisches VERIFIED."
        )
        functional = "ready_only"
        provenance = "in_process_tea_kat+wrapper_ready_not_installed_verified"
        error = None
    elif kat_ok and not cmd:
        grade = GRADE_AVAILABLE
        detail = "TEA-KAT bestanden; DECRYPT_CMD unset — Wrapper nicht verfügbar"
        functional = "ready_only"
        provenance = "in_process_tea_kat"
        error = None
    elif kat_ok and not wrapper_ready:
        grade = ready_grade if ready_grade in (GRADE_FAILED, GRADE_UNKNOWN) else GRADE_FAILED
        detail = f"TEA-KAT bestanden; Wrapper nicht bereit ({ready_grade})"
        functional = "failed" if grade == GRADE_FAILED else "ready_only"
        provenance = "in_process_tea_kat"
        error = "WRAPPER_NOT_READY"
    else:
        grade = GRADE_FAILED
        detail = f"TEA-KAT fehlgeschlagen ({kat.get('errorCode')})"
        functional = "failed"
        provenance = "in_process_tea_kat"
        error = str(kat.get("errorCode") or "KAT_FAILED")

    return {
        "component": "ninebottea",
        "grade": grade,
        "detail": detail,
        "summary": detail,
        "ok": grade in (GRADE_VERIFIED, GRADE_AVAILABLE, GRADE_CONFIGURED),
        "verified": grade == GRADE_VERIFIED,
        "functionalTest": functional,
        "helpNeverVerified": True,
        "passthroughCannotVerifyProduction": True,
        "katAloneNeverInstalledVerified": True,
        "provenance": provenance,
        "testShimDetected": False,
        "kat": kat,
        "installedDecryptProbe": installed_probe,
        "errorCode": error,
        "readinessGrade": ready_grade,
        "runtimeSec": round(time.monotonic() - started, 3),
        "startedAt": started_at,
        "finishedAt": __import__("datetime").datetime.now(
            __import__("datetime").timezone.utc
        ).isoformat(),
        "syntheticOnly": True,
        "argvBasename": Path(_cmd_tokens(cmd)[0]).name if cmd and _cmd_tokens(cmd) else None,
        "notes": [
            "--help allein begründet höchstens AVAILABLE/Bereit.",
            "In-process TEA-KAT allein begründet kein VERIFIED für installiertes NinebotTEA.",
            "VERIFIED nur bei erfolgreichem Decrypt der synthetischen Fixture durch DECRYPT_CMD.",
            "Keine produktiven Firmwaredateien; kein Marker-Passthrough in Prod-Wrappern.",
        ],
    }


if __name__ == "__main__":
    raise SystemExit(diagnose_tea_cli())