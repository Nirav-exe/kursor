#!/usr/bin/env bash
# Builds Kursor.app from source, signs it, and (with --zip) packages it with a checksum.
# Usage: scripts/bundle.sh [--zip]
set -euo pipefail

cd "$(dirname "$0")/.."
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Resources/Info.plist)
APP=dist/Kursor.app
# "-" means ad-hoc signing (no Apple Developer account). Set SIGN_IDENTITY to a
# "Developer ID Application: ..." identity later to sign for notarization instead.
SIGN_IDENTITY="${SIGN_IDENTITY:--}"

echo "==> Building Kursor $VERSION (release, Apple silicon)"
swift build -c release --arch arm64 --product KursorApp
BIN=$(swift build -c release --arch arm64 --show-bin-path)/KursorApp

echo "==> Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Kursor"
cp Resources/Info.plist "$APP/Contents/Info.plist"

echo "==> Signing (identity: $SIGN_IDENTITY, hardened runtime on)"
codesign --force --options runtime --timestamp=none \
    --entitlements Resources/Kursor.entitlements \
    --sign "$SIGN_IDENTITY" "$APP"
codesign --verify --strict --verbose=2 "$APP"

if [[ "${1:-}" == "--zip" ]]; then
    ZIP="dist/Kursor-$VERSION-arm64.zip"
    echo "==> Packaging $ZIP"
    rm -f "$ZIP"
    ditto -c -k --keepParent "$APP" "$ZIP"
    (cd dist && shasum -a 256 "$(basename "$ZIP")" > "$(basename "$ZIP").sha256")
    cat "$ZIP.sha256"
fi

echo "==> Done: $APP"
