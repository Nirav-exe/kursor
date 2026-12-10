#!/usr/bin/env bash
# Builds Kursor.app from source, signs it, and (with --zip) packages it with a checksum.
# Usage: scripts/bundle.sh [--zip]
set -euo pipefail

cd "$(dirname "$0")/.."
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Resources/Info.plist)
APP=dist/Kursor.app
# Signing identity, in order of preference:
#   1. SIGN_IDENTITY from the environment (release builds set it to the
#      "Kursor Release Signing" certificate from the repository's secrets);
#   2. "Kursor Local Signing" from the login keychain, if scripts/make-signing-cert.sh made it.
#      A stable identity keeps macOS permissions (Input Monitoring) across rebuilds;
#   3. "-", ad-hoc signing (no certificate).
LOCAL_IDENTITY="Kursor Local Signing"
if [[ -z "${SIGN_IDENTITY:-}" && -z "${CI:-}" ]] \
    && security find-identity -p codesigning 2>/dev/null | grep -q "\"$LOCAL_IDENTITY\""; then
    SIGN_IDENTITY="$LOCAL_IDENTITY"
fi
SIGN_IDENTITY="${SIGN_IDENTITY:--}"

# Map the source folder to "." so the binary does not carry the builder's home path.
PREFIX_MAP=(-Xswiftc -file-prefix-map -Xswiftc "$PWD=.")

echo "==> Building Kursor $VERSION (release, Apple silicon)"
swift build -c release --arch arm64 --product KursorApp "${PREFIX_MAP[@]}"
BIN=$(swift build -c release --arch arm64 --show-bin-path "${PREFIX_MAP[@]}")/KursorApp

echo "==> Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Kursor"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"   # made by scripts/make-icon.swift

# Drop extended attributes (Finder info, quarantine) so the zip carries no AppleDouble
# ._ files that would land inside the bundle and break its signature when unzipped.
xattr -cr "$APP"

echo "==> Signing (identity: $SIGN_IDENTITY, hardened runtime on)"
codesign --force --options runtime --timestamp=none \
    --entitlements Resources/Kursor.entitlements \
    --sign "$SIGN_IDENTITY" "$APP"
codesign --verify --strict --verbose=2 "$APP"

if [[ "${1:-}" == "--zip" ]]; then
    ZIP="dist/Kursor-$VERSION-arm64.zip"
    echo "==> Packaging $ZIP"
    rm -f "$ZIP"
    ditto -c -k --norsrc --noextattr --keepParent "$APP" "$ZIP"
    (cd dist && shasum -a 256 "$(basename "$ZIP")" > "$(basename "$ZIP").sha256")
    cat "$ZIP.sha256"
fi

echo "==> Done: $APP"
