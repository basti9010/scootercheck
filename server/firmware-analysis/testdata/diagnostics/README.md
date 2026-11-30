# Diagnostics fixtures (Cycle 11 Agent C · C13 TEA)

Immutable synthetic Cortex-M Thumb blob for Ghidra diagnostics selftest.

| File | Role |
|------|------|
| `synthetic_cortex_m_thumb.bin` | 512 B IVT stub; marker `SYNTH_C7_NOT_SCOOTER_FW` |
| `tea_diag_passthrough.sh` | C13 TEA functional shim (marker → expected plaintext) |
| `synthetic_tea_diag.enc` | written on demand by `ensure_tea_functional_fixtures()` |
| `synthetic_tea_diag.expected.bin` | written on demand; SHA must match functional selftest |

**SHA-256 (cortex fixture):** `3fa9802700f2ff9d8d2695b7655ee4f8093a93e747b6cb969df841e1940077ea`  
Identical to Cycle 7–10 `research/cycle*/fixtures/synthetic_cortex_m_thumb.bin`.

Not real scooter firmware. Do not replace with production plaintext.

Epistemic: `--help` alone ⇒ AVAILABLE. VERIFIED only after synthetic TEA roundtrip
or real Ghidra headless / `process_job` worker selftest.
