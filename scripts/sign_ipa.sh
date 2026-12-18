#!/usr/bin/env bash
#
# Signs an unsigned ShosFruits.ipa with your own certificate.
#
#   ./scripts/sign_ipa.sh <in.ipa> <out.ipa> <identity> <profile.mobileprovision>
#
# Example:
#   ./scripts/sign_ipa.sh ShosFruits-unsigned.ipa ShosFruits.ipa \
#       "Apple Development: you@example.com (XXXXXXXXXX)" ShosFruits_App.mobileprovision
#
# Find the identity string with:   security find-identity -v -p codesigning
#
# This script does the four things a manual iOS signature needs, in the order
# iOS validates them:
#   1. unzip the .ipa into Payload/
#   2. copy the provisioning profile in as embedded.mobileprovision
#   3. sign nested code first (every .dylib, .framework, .appex), then the .app
#   4. re-zip so Payload/ is at the archive root
#
# It must run on macOS: codesign does not exist anywhere else.

set -euo pipefail

IN="${1:-}"
OUT="${2:-}"
IDENTITY="${3:-}"
PROFILE="${4:-}"

usage() {
  cat <<'EOF'
Usage: ./scripts/sign_ipa.sh <in.ipa> <out.ipa> <identity> <profile.mobileprovision>

  in.ipa    the unsigned .ipa from the GitHub artifact
  out.ipa   where to write the signed one
  identity  exact name from: security find-identity -v -p codesigning
  profile   the .mobileprovision that covers com.shosfruits.app
EOF
}

if [[ -z "$IN" || -z "$OUT" || -z "$IDENTITY" || -z "$PROFILE" ]]; then
  usage
  exit 1
fi

for tool in codesign security unzip zip ditto; do
  command -v "$tool" > /dev/null 2>&1 || {
    echo "error: '$tool' not found. This script only runs on macOS." >&2
    exit 1
  }
done

[[ -f "$IN" ]] || { echo "error: $IN not found" >&2; exit 1; }
[[ -f "$PROFILE" ]] || { echo "error: $PROFILE not found" >&2; exit 1; }

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

echo "==> Unpacking $IN"
unzip -q "$IN" -d "$WORK"
APP=$(find "$WORK/Payload" -maxdepth 1 -name '*.app' | head -1)
[[ -d "$APP" ]] || { echo "error: no Payload/*.app in the .ipa" >&2; exit 1; }
echo "    bundle: $(basename "$APP")"

echo "==> Checking the profile covers this app"
PROFILE_PLIST="$WORK/profile.plist"
security cms -D -i "$PROFILE" > "$PROFILE_PLIST"
PROFILE_APPID=$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:application-identifier' "$PROFILE_PLIST")
PROFILE_TEAM=${PROFILE_APPID%%.*}
APP_ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist")
echo "    profile : $PROFILE_APPID"
echo "    bundle  : $APP_ID"
if [[ "$PROFILE_APPID" != "$PROFILE_TEAM.$APP_ID" ]]; then
  echo "error: profile covers '$PROFILE_APPID', bundle is '$APP_ID'." >&2
  echo "       Register the App ID and reissue the profile, or sign a build whose" >&2
  echo "       bundle id matches (gen_project.py --no-widget keeps com.shosfruits.app)." >&2
  exit 1
fi

echo "==> Verifying the identity exists"
security find-identity -v -p codesigning | grep -Fq "$IDENTITY" || {
  echo "error: identity '$IDENTITY' not in the keychain. Available:" >&2
  security find-identity -v -p codesigning >&2
  exit 1
}

echo "==> Embedding the profile"
cp "$PROFILE" "$APP/embedded.mobileprovision"

# Entitlements must match the profile exactly, or iOS kills the app on launch
# with "invalid code signature". Pulling them out of the profile is safer than
# hand-writing a plist.
echo "==> Extracting entitlements from the profile"
cat > "$WORK/entitlements.plist" <<'PLIST_HEADER'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict/>
</plist>
PLIST_HEADER
/usr/libexec/PlistBuddy -c "Print :Entitlements" -x "$PROFILE_PLIST" \
  | sed -n '/<dict>/,/<\/dict>/p' > "$WORK/entitlements.body" || true
if [[ -s "$WORK/entitlements.body" ]]; then
  {
    echo '<?xml version="1.0" encoding="UTF-8"?>'
    echo '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">'
    echo '<plist version="1.0">'
    cat "$WORK/entitlements.body"
    echo '</plist>'
  } > "$WORK/entitlements.plist"
fi

# Sign deepest first: a signature over a bundle whose nested code is unsigned
# is rejected.
echo "==> Signing nested code"
find "$APP" -depth \
     \( -name '*.dylib' -o -name '*.so' -o -name '*.appex' -o -name '*.framework' \) \
     -print0 | while IFS= read -r -d '' nested; do
  echo "    codesign $(basename "$nested")"
  codesign --force --timestamp=none --sign "$IDENTITY" "$nested"
done

if [[ -d "$APP/Frameworks" ]]; then
  find "$APP/Frameworks" -maxdepth 1 -mindepth 1 -print0 \
    | while IFS= read -r -d '' item; do
    echo "    codesign Frameworks/$(basename "$item")"
    codesign --force --timestamp=none --sign "$IDENTITY" "$item"
  done
fi

echo "==> Signing the app"
codesign --force --timestamp=none \
  --sign "$IDENTITY" \
  --entitlements "$WORK/entitlements.plist" \
  --generate-entitlement-der \
  "$APP"

echo "==> Re-zipping"
mkdir -p "$WORK/repack"
cp -R "$APP" "$WORK/repack/"
mkdir -p "$WORK/repack/Payload"
mv "$WORK/repack/$(basename "$APP")" "$WORK/repack/Payload/"
( cd "$WORK/repack" && zip -qry "$OUT" Payload )

echo "==> Verifying the result"
codesign --verify --deep --strict --verbose=2 "$APP" || {
  echo "warning: verification reported problems (see above)" >&2
}

echo
echo "Signed: $OUT"
echo "Install with Xcode (Window → Devices and Simulators) or Apple Configurator."
echo "The device must be listed in the provisioning profile."
