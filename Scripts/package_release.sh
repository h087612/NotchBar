#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="NotchBar"
APP_PATH="$ROOT_DIR/dist/$APP_NAME.app"
VERSION="${VERSION:-$(tr -d '[:space:]' < "$ROOT_DIR/VERSION")}"

if [[ ! -d "$APP_PATH" ]]; then
    echo "Error: $APP_PATH not found. Run Scripts/build_app.sh first." >&2
    exit 1
fi

ARCH_INFO="$(lipo -archs "$APP_PATH/Contents/MacOS/$APP_NAME")"
if [[ "$ARCH_INFO" == *"arm64"* && "$ARCH_INFO" == *"x86_64"* ]]; then
    ARCH_LABEL="universal"
else
    ARCH_LABEL="${ARCH_INFO// /-}"
fi

BASE_NAME="${APP_NAME}-${VERSION}-${ARCH_LABEL}"
ZIP_PATH="$ROOT_DIR/dist/${BASE_NAME}.zip"
DMG_PATH="$ROOT_DIR/dist/${BASE_NAME}.dmg"
CHECKSUM_PATH="$ROOT_DIR/dist/SHA256SUMS.txt"

rm -f "$ZIP_PATH" "$DMG_PATH" "$CHECKSUM_PATH"

echo "==> Packaging $ZIP_PATH..."
ditto -c -k --sequesterRsrc --keepParent "$APP_PATH" "$ZIP_PATH"

echo "==> Packaging $DMG_PATH..."
DMG_STAGING="$(mktemp -d "$ROOT_DIR/.build/dmg-staging.XXXXXX")"
trap 'rm -rf "$DMG_STAGING"' EXIT
cp -R "$APP_PATH" "$DMG_STAGING/$APP_NAME.app"
ln -s /Applications "$DMG_STAGING/Applications"
hdiutil create \
    -volname "$APP_NAME $VERSION" \
    -srcfolder "$DMG_STAGING" \
    -ov \
    -format UDZO \
    "$DMG_PATH"

echo "==> Generating SHA-256 checksums..."
(
    cd "$ROOT_DIR/dist"
    shasum -a 256 "$(basename "$DMG_PATH")" "$(basename "$ZIP_PATH")" > "$CHECKSUM_PATH"
)

cat "$CHECKSUM_PATH"
ls -lh "$DMG_PATH" "$ZIP_PATH"
