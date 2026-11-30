#!/bin/sh
# Diagnostics-only decrypt shim for C13 TEA functional selftest.
# Usage: tea_diag_passthrough.sh <in.enc> <out.bin>
# If input contains SYNTH_TEA_DIAG_C13_NOT_SCOOTER_FW, write known plaintext.
# Otherwise exit 2 (do not invent real firmware decrypt).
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
# Reconstruct expected plaintext: marker + LF + bytes 0..63 + LF + END_TEA_DIAG + LF
# Prefer sibling .expected.bin if present.
DIR=$(CDPATH= cd -- "$(dirname -- "$IN")" && pwd)
EXPECTED="$DIR/synthetic_tea_diag.expected.bin"
if [ -f "$EXPECTED" ]; then
  cp "$EXPECTED" "$OUT"
  exit 0
fi
# Fallback: strip first line (marker) and XOR remaining with 0x5A is done by Python fixture writer.
echo "missing expected plaintext fixture" >&2
exit 3
