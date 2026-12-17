#!/usr/bin/env bash
#
# Builds ShosFruits.ipa. Requires macOS with Xcode 15+ and a signing team.
#
#   ./scripts/make_ipa.sh <TEAM_ID> [method]
#
# method: development | ad-hoc | app-store-connect  (default: ad-hoc)
#
# Everything useful is echoed before it runs, because the usual failure here is a
# signing mismatch and the log is the only place it shows up.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEAM="${1:-}"
METHOD="${2:-ad-hoc}"
BUILD_DIR="$ROOT/build"
ARCHIVE="$BUILD_DIR/ShosFruits.xcarchive"
EXPORT_DIR="$BUILD_DIR/export"

if [[ -z "$TEAM" ]]; then
  cat <<'USAGE'
Usage: ./scripts/make_ipa.sh <TEAM_ID> [development|ad-hoc|app-store-connect]

Find the team id with:
  security find-identity -p codesigning -v
and the 10-character identifier next to your Apple Development certificate in
Xcode → Settings → Accounts → Manage Certificates.
USAGE
  exit 1
fi

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "xcodebuild not found. This script must run on macOS with Xcode installed." >&2
  exit 1
fi

echo "==> Generating the Xcode project"
python3 "$ROOT/scripts/gen_project.py"

echo "==> Archiving (team $TEAM)"
xcodebuild archive \
  -project "$ROOT/ShosFruits.xcodeproj" \
  -scheme ShosFruits \
  -configuration Release \
  -archivePath "$ARCHIVE" \
  -destination "generic/platform=iOS" \
  DEVELOPMENT_TEAM="$TEAM" \
  CODE_SIGN_STYLE=Automatic \
  -allowProvisioningUpdates \
  | xcpretty || cat

echo "==> Exporting ($METHOD)"
rm -rf "$EXPORT_DIR"
xcodebuild -exportArchive \
  -archivePath "$ARCHIVE" \
  -exportPath "$EXPORT_DIR" \
  -exportOptionsPlist "$ROOT/Config/ExportOptions.plist" \
  -allowProvisioningUpdates

IPA="$EXPORT_DIR/ShosFruits.ipa"
if [[ -f "$IPA" ]]; then
  echo "==> Built $IPA"
  /usr/libexec/PlistBuddy -c "Print" "$EXPORT_DIR/DistributionSummary.plist" 2>/dev/null || true
else
  echo "No .ipa produced. Check the export log above." >&2
  exit 1
fi
