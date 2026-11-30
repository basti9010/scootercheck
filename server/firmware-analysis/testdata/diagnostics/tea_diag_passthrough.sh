#!/bin/sh
# UNIT-TEST ONLY — never deploy as DECRYPT_CMD.
# C13.1: Production VERIFIED must come from in-process TEA KAT
# (diagnostics_tea.run_tea_known_answer_test), not from this copy shim.
#
# Usage: tea_diag_passthrough.sh <in.enc> <out.bin>
# If input contains SYNTH_TEA_DIAG_C13_NOT_SCOOTER_FW AND a sibling
# synthetic_tea_diag.expected.bin exists, copy it. Isolated probes (no sibling)
# must fail — that proves passthrough cannot fake a real crypto KAT.
set -eu
IN="${1:-}"
OUT="${2:-}"
MARKER="SYNTH_TEA_DIAG_C13_NOT_SCOOTER_FW"
if [ -z "$IN" ] || [ -z "$OUT" ]; then
  echo "usage: $0 input.enc output.bin" >&2
  exit 2
fi
if ! grep -a -q "$MARKER" "$IN" 2>/dev/null; then
  echo "not a diagnostics fixture" >&2
  exit 2
fi
DIR=$(CDPATH= cd -- "$(dirname -- "$IN")" && pwd)
EXPECTED="$DIR/synthetic_tea_diag.expected.bin"
if [ -f "$EXPECTED" ]; then
  cp "$EXPECTED" "$OUT"
  exit 0
fi
echo "missing expected plaintext fixture (isolated probe — passthrough cannot invent)" >&2
exit 3
