#!/usr/bin/env bash
# Extract CFBundleVersion / Identifier / sha256 from an IPA. No secrets.
set -euo pipefail
IPA="${1:?ipa path}"
OUT_DIR="${2:-.}"
mkdir -p "$OUT_DIR"
test -f "$IPA"
SHA="$(shasum -a 256 "$IPA" | awk '{print $1}')"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/sc-ipa-id.XXXXXX")"
cleanup() { rm -rf "$WORK"; }
trap cleanup EXIT
unzip -q "$IPA" -d "$WORK"
APP="$(find "$WORK/Payload" -maxdepth 1 -name '*.app' -type d | head -1)"
test -d "$APP"
PLIST="$APP/Info.plist"
if command -v /usr/libexec/PlistBuddy >/dev/null 2>&1; then
  VER="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$PLIST")"
  SHORT="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST")"
  BID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$PLIST")"
else
  VER=""; SHORT=""; BID=""
fi
{
  echo "sha256=${SHA}"
  echo "cf_bundle_version=${VER}"
  echo "cf_bundle_short_version=${SHORT}"
  echo "cf_bundle_identifier=${BID}"
  echo "ipa_basename=$(basename "$IPA")"
} | tee "$OUT_DIR/ipa-identity.env"
