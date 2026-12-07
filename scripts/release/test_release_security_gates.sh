#!/usr/bin/env bash
# Static + negative security gate tests for default-branch release infra.
# No TestFlight / ASC / Codemagic uploads. Safe to run on Linux CI.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
# shellcheck source=release_security_lib.sh
source "$ROOT/scripts/release/release_security_lib.sh"

PASS=0
FAIL=0

assert_ok() {
  local name="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    echo "PASS: $name"
    PASS=$((PASS + 1))
  else
    echo "FAIL: $name"
    FAIL=$((FAIL + 1))
  fi
}

assert_fail() {
  local name="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    echo "FAIL: $name (expected failure)"
    FAIL=$((FAIL + 1))
  else
    echo "PASS: $name (correctly rejected)"
    PASS=$((PASS + 1))
  fi
}

echo "== Unit: SHA normalize / require =="
assert_ok "full sha accepted" sc_require_full_sha test 528b26c618ca4fb730cf1b369aed62d6310082a2
assert_fail "short prefix rejected" sc_require_full_sha test 528b26c
assert_fail "empty rejected" sc_require_full_sha test ""
assert_fail "non-hex rejected" sc_require_full_sha test gggggggggggggggggggggggggggggggggggggggg
assert_fail "41 chars rejected" sc_require_full_sha test 528b26c618ca4fb730cf1b369aed62d6310082a2a

NORM="$(sc_normalize_sha '  528B26C618CA4FB730CF1B369AED62D6310082A2  ')"
if [[ "$NORM" == "528b26c618ca4fb730cf1b369aed62d6310082a2" ]]; then
  echo "PASS: normalize lowercases and trims"
  PASS=$((PASS + 1))
else
  echo "FAIL: normalize got '$NORM'"
  FAIL=$((FAIL + 1))
fi

echo "== Unit: optional build number =="
assert_ok "empty build number" sc_validate_optional_build_number ""
assert_ok "digits build number" sc_validate_optional_build_number "12345"
assert_ok "dotted build number" sc_validate_optional_build_number "9.261205.1430"
assert_fail "alpha build number" sc_validate_optional_build_number "12ab"
assert_fail "metachar build number" sc_validate_optional_build_number '1;rm'

echo "== Static: workflow hardening patterns =="
TF="$ROOT/.github/workflows/testflight.yml"
PF="$ROOT/.github/workflows/ios-signed-preflight.yml"

must_absent() {
  local file="$1" pattern="$2"
  ! grep -E "$pattern" "$file" >/dev/null
}
must_present() {
  local file="$1" pattern="$2"
  grep -E "$pattern" "$file" >/dev/null
}

PRODUCT_PIN="$(grep -E '^readonly SC_PRODUCT_PIN=' "$ROOT/scripts/release/release_security_lib.sh" | head -1 | sed -E 's/^readonly SC_PRODUCT_PIN="//;s/"$//')"
FASTLANE_PIN="$(grep -E '^readonly SC_FASTLANE_INFRA_PIN=' "$ROOT/scripts/release/release_security_lib.sh" | head -1 | sed -E 's/^readonly SC_FASTLANE_INFRA_PIN="//;s/"$//')"
FF="$ROOT/ios/ScooterCheck/fastlane/Fastfile"
DIST="$ROOT/.github/workflows/ios-testflight-distribute-internal.yml"

assert_ok "testflight no push trigger" must_absent "$TF" '^[[:space:]]*push:'
assert_ok "preflight no push trigger" must_absent "$PF" '^[[:space:]]*push:'
assert_ok "preflight no product_pin input" must_absent "$PF" '^[[:space:]]*product_pin:'
assert_ok "hardcoded product pin in preflight" must_present "$PF" "$PRODUCT_PIN"
assert_ok "hardcoded product pin in testflight" must_present "$TF" "$PRODUCT_PIN"
assert_ok "fastlane infra pin in preflight" must_present "$PF" "$FASTLANE_PIN"
assert_ok "fastlane infra pin in testflight" must_present "$TF" "$FASTLANE_PIN"
assert_ok "no prefix glob in testflight" must_absent "$TF" '\$\{EXPECTED\}\*'
assert_ok "no prefix glob in preflight" must_absent "$PF" '\$\{EXPECTED\}\*'
assert_ok "preflight calls sc_verify_signed_ipa" must_present "$PF" 'sc_verify_signed_ipa'
assert_ok "preflight Match readonly comment" must_present "$PF" 'readonly'
assert_ok "allowed release branch pinned" must_present "$PF" 'cursor/scootercheck-51-internal-tf-b100'
assert_ok "testflight scripts checkout pins main" must_present "$TF" 'ref: main'
assert_ok "preflight scripts checkout pins main" must_present "$PF" 'ref: main'
assert_ok "distribute scripts checkout pins main" must_present "$DIST" 'ref: main'
assert_ok "fastlane beta lane disabled" must_present "$FF" 'lane beta is DISABLED'
assert_ok "fastlane beta has no upload_to_testflight" must_absent "$FF" 'upload_to_testflight'

scan_run_interpolations() {
  local file="$1"
  python3 - "$file" <<'PY'
import re, sys
text = open(sys.argv[1]).read().splitlines()
in_run = False
run_indent = 0
bad = []
for i, line in enumerate(text, 1):
    m = re.match(r'^(\s*)run:\s*\|', line)
    if m:
        in_run = True
        run_indent = len(m.group(1))
        continue
    if in_run:
        if line.strip() == "":
            continue
        cur = len(re.match(r'^(\s*)', line).group(1))
        if cur <= run_indent:
            in_run = False
        elif '${{ inputs.' in line:
            bad.append(f'{i}:{line.strip()}')
if bad:
    print('\n'.join(bad))
    sys.exit(1)
PY
}

assert_ok "testflight run blocks free of inputs interpolation" scan_run_interpolations "$TF"
assert_ok "preflight run blocks free of inputs interpolation" scan_run_interpolations "$PF"

job_level_secrets_clean() {
  local file="$1" job="$2"
  python3 - "$file" "$job" <<'PY'
import re, sys
text = open(sys.argv[1]).read()
job = sys.argv[2]
m = re.search(rf"  {re.escape(job)}:.*?env:\n(.*?)(?:\n    steps:)", text, re.S)
if not m:
    sys.exit(0)
block = m.group(1)
for secret in [
    "MATCH_PASSWORD",
    "APP_STORE_CONNECT_API_KEY_P8",
    "MATCH_GIT_BASIC_AUTHORIZATION",
    "MATCH_GITHUB_TOKEN",
]:
    if secret in block:
        print("job-level secret present:", secret)
        sys.exit(1)
PY
}

assert_ok "preflight signing secrets not job-global" job_level_secrets_clean "$PF" "signed-preflight"
assert_ok "testflight signing secrets not job-global" job_level_secrets_clean "$TF" "beta"

DOC="$ROOT/docs/release/SCOOTERCHECK_DEFAULT_BRANCH_RELEASE_INFRA.md"
assert_ok "docs mandate pre-merge TestFlight disable" \
  grep -Eqi 'VERBINDLICH|MANDATORY|verbindlich' "$DOC"
assert_ok "docs mention testflight-release environment" \
  grep -q 'testflight-release' "$DOC"
assert_ok "docs mention residual publishing risks" \
  grep -Eqi 'Restrisiko|residual|Codemagic|testflight.workflow' "$DOC"


assert_ok "lib must not use buggy Authority=.+ regex as live check" \
  bash -c '! grep -n "grep -Eqi .Authority=\\.+(Apple" "$0"' "$ROOT/scripts/release/release_security_lib.sh"

echo "== Nested: codesign authority fixtures =="
"$ROOT/scripts/release/test_codesign_authority_gates.sh"

echo "== Summary =="
echo "passed=$PASS failed=$FAIL"
if [[ "$FAIL" -ne 0 ]]; then
  exit 1
fi
echo "ALL_RELEASE_SECURITY_GATES_PASS"
