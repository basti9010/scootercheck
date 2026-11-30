# Diagnostics fixtures (Cycle 11 Agent C · C13 TEA)

Immutable synthetic Cortex-M Thumb blob for Ghidra diagnostics selftest.

| File | Role |
|------|------|
| `synthetic_cortex_m_thumb.bin` | 512 B IVT stub; marker `SYNTH_C7_NOT_SCOOTER_FW` |
| `tea_diag_passthrough.sh` | **Unit-only** shim — never prod `DECRYPT_CMD` / never prod VERIFIED |
| `synthetic_tea_diag.enc` | unit XOR fixture (shim exercises) |
| `synthetic_tea_diag.expected.bin` | sibling for shim; isolated probes omit this on purpose |

**SHA-256 (cortex fixture):** `3fa9802700f2ff9d8d2695b7655ee4f8093a93e747b6cb969df841e1940077ea`  
Identical to Cycle 7–10 `research/cycle*/fixtures/synthetic_cortex_m_thumb.bin`.

Not real scooter firmware. Do not replace with production plaintext.

Epistemic (C13.1):
- `--help` alone ⇒ AVAILABLE
- Passthrough/shim ⇒ never production VERIFIED
- Production VERIFIED ⇒ in-process TEA Known-Answer-Test + non-shim wrapper ready
- Ghidra VERIFIED ⇒ real headless selftest; Worker ⇒ `process_job`
