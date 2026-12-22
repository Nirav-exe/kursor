#!/usr/bin/env bash
# Builds the app from source and signs it.
# Usage: scripts/bundle.sh                   development app: "dist-dev/Kursor Dev.app"
#        scripts/bundle.sh --release         release app: dist/Kursor.app (replaces the one there)
#        scripts/bundle.sh --release --zip   the same, plus a zip and its checksum
# Kursor Dev has its own bundle ID, so its macOS permissions, settings and profiles are
# separate from the Kursor you use every day. It has an orange icon and says DEV in the menu bar.
set -euo pipefail

RELEASE=0
ZIP_IT=0
for arg in "$@"; do
    case "$arg" in
        --release) RELEASE=1 ;;
        --zip) ZIP_IT=1 ;;
        *) echo "Unknown option: $arg (use --release, --zip)" >&2; exit 2 ;;
    esac
done
if (( ZIP_IT && ! RELEASE )); then
    echo "--zip packages a release: use --release --zip" >&2
    exit 2
fi

cd "$(dirname "$0")/.."
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Resources/Info.plist)
if (( RELEASE )); then
    NAME="Kursor"
    ICON=AppIcon
    APP="dist/Kursor.app"
else
    NAME="Kursor Dev"
    ICON=AppIconDev
    APP="dist-dev/Kursor Dev.app"
fi
# Signing identity, in order of preference:
#   1. SIGN_IDENTITY from the environment (release builds set it to the
#      "Kursor Release Signing" certificate from the repository's secrets);
#   2. "Kursor Local Signing" from the login keychain, if scripts/make-signing-cert.sh made it.
#      A stable identity keeps macOS permissions across rebuilds;
#   3. "-", ad-hoc signing (no certificate).
LOCAL_IDENTITY="Kursor Local Signing"
if [[ -z "${SIGN_IDENTITY:-}" && -z "${CI:-}" ]] \
    && security find-identity -p codesigning 2>/dev/null | grep -q "\"$LOCAL_IDENTITY\""; then
    SIGN_IDENTITY="$LOCAL_IDENTITY"
fi
SIGN_IDENTITY="${SIGN_IDENTITY:--}"

# Map the source folder to "." so the binary does not carry the builder's home path.
PREFIX_MAP=(-Xswiftc -file-prefix-map -Xswiftc "$PWD=.")

echo "==> Building $NAME $VERSION (release, Apple silicon)"
swift build -c release --arch arm64 --product KursorApp "${PREFIX_MAP[@]}"
BIN=$(swift build -c release --arch arm64 --show-bin-path "${PREFIX_MAP[@]}")/KursorApp

echo "==> Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Kursor"
cp Resources/Info.plist "$APP/Contents/Info.plist"
if (( ! RELEASE )); then
    PLIST="$APP/Contents/Info.plist"
    BUNDLE_ID=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$PLIST")
    /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $BUNDLE_ID.dev" \
        -c "Set :CFBundleName $NAME" -c "Set :CFBundleDisplayName $NAME" "$PLIST"
fi
cp "Resources/$ICON.icns" "$APP/Contents/Resources/AppIcon.icns"   # made by scripts/make-icon.swift

# Drop extended attributes (Finder info, quarantine) so the zip carries no AppleDouble
# ._ files that would land inside the bundle and break its signature when unzipped.
xattr -cr "$APP"

echo "==> Signing (identity: $SIGN_IDENTITY, hardened runtime on)"
codesign --force --options runtime --timestamp=none \
    --entitlements Resources/Kursor.entitlements \
    --sign "$SIGN_IDENTITY" "$APP"
codesign --verify --strict --verbose=2 "$APP"

if (( ZIP_IT )); then
    ZIP="dist/Kursor-$VERSION-arm64.zip"
    echo "==> Packaging $ZIP"
    rm -f "$ZIP"
    ditto -c -k --norsrc --noextattr --keepParent "$APP" "$ZIP"
    (cd dist && shasum -a 256 "$(basename "$ZIP")" > "$(basename "$ZIP").sha256")
    cat "$ZIP.sha256"
fi

if [[ "$SIGN_IDENTITY" == "-" ]]; then
    echo "Note: signed ad-hoc, so macOS will ask for permissions again after every rebuild."
    echo "      Run scripts/make-signing-cert.sh once to stop that."
fi
echo "==> Done: $APP"
