#!/usr/bin/env bash
# Shared release-security helpers for ScooterCheck GHA infra (no uploads).
# Sourced by workflows (via curl/checkout of release_sha) and by local gate tests.
# shellcheck shell=bash

set -euo pipefail

readonly SC_PRODUCT_PIN="a4b33825988f553f01ffc24da8acb9d3d0a42ff2"
readonly SC_FASTLANE_INFRA_PIN="b79439bc26a8152ad0708db3af4a6cbe96f3e488"
readonly SC_ALLOWED_RELEASE_BRANCH="cursor/testflight-readiness-rc-b100"
readonly SC_EXPECTED_BUNDLE_ID="com.scootercheck.app"

sc_require_full_sha() {
  local label="$1"
  local value="${2:-}"
  if [[ ! "$value" =~ ^[0-9a-f]{40}$ ]]; then
    echo "::error::${label} must be a full lowercase 40-char commit SHA (got length ${#value})"
    return 1
  fi
}

sc_normalize_sha() {
  # Trim whitespace; force lowercase. Does not accept prefixes.
  local raw="${1:-}"
  raw="${raw#"${raw%%[![:space:]]*}"}"
  raw="${raw%"${raw##*[![:space:]]}"}"
  printf '%s' "$(printf '%s' "$raw" | tr '[:upper:]' '[:lower:]')"
}

sc_enforce_exact_head() {
  local expected
  expected="$(sc_normalize_sha "${1:-}")"
  sc_require_full_sha "release_sha" "$expected"
  local actual
  actual="$(git rev-parse HEAD)"
  actual="$(sc_normalize_sha "$actual")"
  if [[ "$actual" != "$expected" ]]; then
    echo "::error::Checked-out HEAD ${actual} is not exactly release_sha ${expected}"
    return 1
  fi
  echo "OK exact HEAD=${actual}"
}

sc_enforce_release_membership() {
  local release_sha
  release_sha="$(sc_normalize_sha "${1:-}")"
  local branch="${2:-$SC_ALLOWED_RELEASE_BRANCH}"
  sc_require_full_sha "release_sha" "$release_sha"

  git fetch --no-tags origin "$branch" "$SC_PRODUCT_PIN" "$SC_FASTLANE_INFRA_PIN" "$release_sha" >/dev/null 2>&1 || true

  if ! git cat-file -e "${release_sha}^{commit}"; then
    echo "::error::release_sha ${release_sha} is not a known commit object"
    return 1
  fi
  if ! git cat-file -e "${SC_PRODUCT_PIN}^{commit}"; then
    echo "::error::hardcoded PRODUCT_PIN ${SC_PRODUCT_PIN} missing from fetched history"
    return 1
  fi
  if ! git merge-base --is-ancestor "$SC_PRODUCT_PIN" "$release_sha"; then
    echo "::error::release_sha ${release_sha} is not a descendant of product pin ${SC_PRODUCT_PIN}"
    return 1
  fi
  # Prefer commits already on the RC branch. Also allow the exact FASTLANE_INFRA_PIN
  # commit (may live on a short-lived infra fix branch until Owner merges into RC).
  if git merge-base --is-ancestor "$release_sha" "origin/${branch}"; then
    echo "OK release_sha on origin/${branch} and descendant of product pin"
  elif [[ "$release_sha" == "$SC_FASTLANE_INFRA_PIN" ]]; then
    git fetch --no-tags origin "$release_sha" >/dev/null 2>&1 || true
    echo "OK release_sha equals FASTLANE_INFRA_PIN ${SC_FASTLANE_INFRA_PIN} (pin commit path)"
  else
    echo "::error::release_sha ${release_sha} is not on allowed release branch origin/${branch} and is not FASTLANE_INFRA_PIN"
    return 1
  fi
}

sc_enforce_product_tree() {
  local release_sha
  release_sha="$(sc_normalize_sha "${1:-}")"
  sc_require_full_sha "release_sha" "$release_sha"
  if ! git diff --quiet "$SC_PRODUCT_PIN" "$release_sha" -- ios/ScooterCheck \
      ':(exclude)ios/ScooterCheck/fastlane' \
      ':(exclude)ios/ScooterCheck/Gemfile' \
      ':(exclude)ios/ScooterCheck/Gemfile.lock'; then
    echo "::error::ios/ScooterCheck product tree differs from hardcoded pin ${SC_PRODUCT_PIN}"
    git diff --stat "$SC_PRODUCT_PIN" "$release_sha" -- ios/ScooterCheck \
      ':(exclude)ios/ScooterCheck/fastlane' \
      ':(exclude)ios/ScooterCheck/Gemfile' \
      ':(exclude)ios/ScooterCheck/Gemfile.lock' | head -50
    return 1
  fi
  echo "OK product tree matches ${SC_PRODUCT_PIN}"
}

sc_enforce_fastlane_infra() {
  local release_sha
  release_sha="$(sc_normalize_sha "${1:-}")"
  sc_require_full_sha "release_sha" "$release_sha"
  if ! git cat-file -e "${SC_FASTLANE_INFRA_PIN}^{commit}"; then
    echo "::error::FASTLANE_INFRA_PIN ${SC_FASTLANE_INFRA_PIN} missing"
    return 1
  fi
  if ! git diff --quiet "$SC_FASTLANE_INFRA_PIN" "$release_sha" -- \
      ios/ScooterCheck/fastlane \
      ios/ScooterCheck/Gemfile \
      ios/ScooterCheck/Gemfile.lock; then
    echo "::error::Fastlane/Gemfile infra differs from approved pin ${SC_FASTLANE_INFRA_PIN}"
    git diff --stat "$SC_FASTLANE_INFRA_PIN" "$release_sha" -- \
      ios/ScooterCheck/fastlane \
      ios/ScooterCheck/Gemfile \
      ios/ScooterCheck/Gemfile.lock | head -50
    return 1
  fi
  echo "OK fastlane/Gemfile infra matches ${SC_FASTLANE_INFRA_PIN}"
}

sc_validate_optional_build_number() {
  local value="${1:-}"
  if [[ -z "$value" ]]; then
    return 0
  fi
  if [[ ! "$value" =~ ^[0-9]+$ ]]; then
    echo "::error::preflight_build_number must be empty or digits-only"
    return 1
  fi
}

sc_verify_signed_ipa() {
  local ipa="${1:-}"
  local expected_bundle="${2:-$SC_EXPECTED_BUNDLE_ID}"
  local out_dir="${3:-${RUNNER_TEMP:-/tmp}/preflight-meta}"

  if [[ ! -f "$ipa" ]]; then
    echo "::error::IPA missing: ${ipa}"
    return 1
  fi
  mkdir -p "$out_dir"
  local work
  work="$(mktemp -d "${TMPDIR:-/tmp}/sc-ipa.XXXXXX")"
  cleanup() { rm -rf "$work"; }
  trap cleanup EXIT

  unzip -q "$ipa" -d "$work"
  local app
  app="$(find "$work/Payload" -maxdepth 1 -name '*.app' -type d | head -1)"
  if [[ -z "$app" || ! -d "$app" ]]; then
    echo "::error::No Payload/*.app inside IPA"
    return 1
  fi

  # Signature
  codesign --verify --deep --strict --verbose=2 "$app" 2>"$out_dir/codesign-verify.txt"
  codesign -dv --verbose=4 "$app" >"$out_dir/codesign-display.txt" 2>&1

  # Distribution signing authority (Apple Distribution / iPhone Distribution)
  if ! grep -Eqi 'Authority=.+(Apple Distribution|iPhone Distribution)' "$out_dir/codesign-display.txt"; then
    echo "::error::IPA not signed with Apple/iPhone Distribution identity"
    grep -i 'Authority=' "$out_dir/codesign-display.txt" || true
    return 1
  fi

  # Entitlements
  codesign -d --entitlements :- "$app" >"$out_dir/entitlements.plist" 2>/dev/null \
    || codesign -d --entitlements "$out_dir/entitlements.plist" "$app" 2>/dev/null \
    || true
  if [[ ! -s "$out_dir/entitlements.plist" ]]; then
    echo "::error::Failed to extract entitlements"
    return 1
  fi

  # Bundle ID
  local bundle_id
  bundle_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")"
  printf '%s\n' "$bundle_id" >"$out_dir/bundle-id.txt"
  if [[ "$bundle_id" != "$expected_bundle" ]]; then
    echo "::error::Bundle ID '${bundle_id}' != expected '${expected_bundle}'"
    return 1
  fi

  # Embedded provisioning profile
  local profile="$app/embedded.mobileprovision"
  if [[ ! -f "$profile" ]]; then
    echo "::error::embedded.mobileprovision missing"
    return 1
  fi
  security cms -D -i "$profile" >"$out_dir/provision.plist" 2>/dev/null
  local prov_name prov_app_id_name prov_expires get_task
  prov_name="$(/usr/libexec/PlistBuddy -c 'Print :Name' "$out_dir/provision.plist" 2>/dev/null || true)"
  prov_app_id_name="$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:application-identifier' "$out_dir/provision.plist" 2>/dev/null || true)"
  prov_expires="$(/usr/libexec/PlistBuddy -c 'Print :ExpirationDate' "$out_dir/provision.plist" 2>/dev/null || true)"
  get_task="$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:get-task-allow' "$out_dir/provision.plist" 2>/dev/null || echo false)"
  {
    echo "provision_name=${prov_name}"
    echo "provision_application_identifier=${prov_app_id_name}"
    echo "provision_expiration=${prov_expires}"
    echo "get_task_allow=${get_task}"
  } >"$out_dir/provision-summary.txt"
  # App Store distribution profiles must not allow get-task-allow debugger entitlement.
  if [[ "$get_task" == "true" ]]; then
    echo "::error::Provisioning profile has get-task-allow=true (not App Store distribution)"
    return 1
  fi
  case "$prov_app_id_name" in
    *."$expected_bundle"|*"$expected_bundle") ;;
    *)
      echo "::error::Provisioning application-identifier '${prov_app_id_name}' does not include ${expected_bundle}"
      return 1
      ;;
  esac

  # SHA-256 of IPA
  local sha size
  size="$(wc -c <"$ipa" | tr -d ' ')"
  sha="$(shasum -a 256 "$ipa" | awk '{print $1}')"
  {
    echo "ipa=$(basename "$ipa")"
    echo "size_bytes=${size}"
    echo "sha256=${sha}"
    echo "bundle_id=${bundle_id}"
    echo "codesign_verify=PASS"
    echo "distribution_authority=PASS"
    echo "provision_check=PASS"
    echo "provision_get_task_allow=false"
    echo "entitlements_extracted=PASS"
  } | tee "$out_dir/ipa-verify.env"

  echo "OK IPA signature/provision/bundle/entitlements/sha256 verified"
  trap - EXIT
  cleanup
}
