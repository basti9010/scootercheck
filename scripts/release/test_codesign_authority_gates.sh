#!/usr/bin/env bash
# Positive/negative fixture tests for distribution Authority leaf check.
# No IPA upload. Safe on Linux CI.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
# shellcheck source=release_security_lib.sh
source "$ROOT/scripts/release/release_security_lib.sh"
FIX="$ROOT/scripts/release/fixtures/codesign"

PASS=0
FAIL=0
assert_ok() {
  local name="$1"; shift
  if "$@" >/dev/null 2>&1; then
    echo "PASS: $name"; PASS=$((PASS+1))
  else
    echo "FAIL: $name"; FAIL=$((FAIL+1))
  fi
}
assert_fail() {
  local name="$1"; shift
  if "$@" >/dev/null 2>&1; then
    echo "FAIL: $name (expected reject)"; FAIL=$((FAIL+1))
  else
    echo "PASS: $name (rejected)"; PASS=$((PASS+1))
  fi
}

echo "== Authority leaf fixtures =="
assert_ok "Apple Distribution leaf" sc_codesign_leaf_is_distribution "$FIX/apple_distribution.txt"
assert_ok "iPhone Distribution leaf" sc_codesign_leaf_is_distribution "$FIX/iphone_distribution.txt"
assert_ok "Preflight #2 actual leaf (false-positive repro)" sc_codesign_leaf_is_distribution "$FIX/preflight2_actual_leaf.txt"
assert_fail "Apple Development rejected" sc_codesign_leaf_is_distribution "$FIX/apple_development.txt"
assert_fail "Ad-hoc / non-distribution rejected" sc_codesign_leaf_is_distribution "$FIX/adhoc_sign.txt"
assert_fail "Missing Authority rejected" sc_codesign_leaf_is_distribution "$FIX/missing_authority.txt"
assert_fail "Invalid/unsigned-style rejected" sc_codesign_leaf_is_distribution "$FIX/invalid_or_unsigned_style.txt"
assert_fail "Missing file rejected" sc_codesign_leaf_is_distribution "$FIX/does-not-exist.txt"

echo "== Old buggy regex must NOT be required for Apple Distribution =="
# Demonstrate the historical bug against the Preflight #2 fixture
if grep -Eqi 'Authority=.+(Apple Distribution|iPhone Distribution)' "$FIX/preflight2_actual_leaf.txt"; then
  echo "FAIL: buggy regex unexpectedly matched Preflight #2 fixture"
  FAIL=$((FAIL+1))
else
  echo "PASS: buggy regex fails on real Apple Distribution leaf (documents false positive)"
  PASS=$((PASS+1))
fi
if grep -Eq '^Authority=(Apple Distribution|iPhone Distribution):[[:space:]]+' "$FIX/preflight2_actual_leaf.txt"; then
  echo "PASS: fixed regex matches Preflight #2 fixture"
  PASS=$((PASS+1))
else
  echo "FAIL: fixed regex missed Preflight #2 fixture"
  FAIL=$((FAIL+1))
fi

echo "== Build number Apple shape =="
assert_ok "empty build" sc_validate_optional_build_number ""
assert_ok "single int" sc_validate_optional_build_number "12345"
assert_ok "three component" sc_validate_optional_build_number "9.261205.1430"
assert_fail "alpha rejected" sc_validate_optional_build_number "12ab"
assert_fail "four components rejected" sc_validate_optional_build_number "1.2.3.4"

echo "== Summary =="
echo "passed=$PASS failed=$FAIL"
[[ "$FAIL" -eq 0 ]]
echo "ALL_CODESIGN_AUTHORITY_GATES_PASS"
