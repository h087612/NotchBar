#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="NotchBar"
UNIVERSAL=0

for arg in "$@"; do
    case "$arg" in
        --universal)
            UNIVERSAL=1
            ;;
        *)
            echo "Unknown option: $arg" >&2
            echo "Usage: $0 [--universal]" >&2
            exit 1
            ;;
    esac
done

VERSION="${VERSION:-$(tr -d '[:space:]' < "$ROOT_DIR/VERSION")}"
BUILD_NUMBER="${BUILD_NUMBER:-4}"
BUNDLE_ID="${BUNDLE_ID:-com.local.NotchBar}"
CODESIGN_IDENTITY="${CODESIGN_IDENTITY:--}"

mkdir -p "$ROOT_DIR/.build"
BUILD_DIR="$(mktemp -d "$ROOT_DIR/.build/NotchBar.XXXXXX")"
trap 'rm -rf "$BUILD_DIR"' EXIT
export CLANG_MODULE_CACHE_PATH="$ROOT_DIR/.build/clang-cache"
export BUNDLE_ID

APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

SWIFT_FLAGS=(
    --disable-sandbox
    -c release
    -Xswiftc -Osize
    -Xswiftc -gnone
    -Xlinker -dead_strip
    -Xlinker -S
    -Xlinker -x
    --package-path "$ROOT_DIR"
    --scratch-path "$ROOT_DIR/.build"
)

if [[ "$UNIVERSAL" -eq 1 ]]; then
    echo "==> [1/4] Building size-optimized Universal (arm64 + x86_64) Release binary..."
    swift build "${SWIFT_FLAGS[@]}" --triple arm64-apple-macosx
    swift build "${SWIFT_FLAGS[@]}" --triple x86_64-apple-macosx
    ARM64_BIN="$(swift build "${SWIFT_FLAGS[@]}" --triple arm64-apple-macosx --show-bin-path)/$APP_NAME"
    X64_BIN="$(swift build "${SWIFT_FLAGS[@]}" --triple x86_64-apple-macosx --show-bin-path)/$APP_NAME"
    BIN_PATH="$BUILD_DIR/$APP_NAME-universal"
    lipo -create "$ARM64_BIN" "$X64_BIN" -output "$BIN_PATH"
else
    echo "==> [1/4] Building size-optimized pure-AppKit Release binary..."
    swift build "${SWIFT_FLAGS[@]}"
    BIN_PATH="$(swift build "${SWIFT_FLAGS[@]}" --show-bin-path)/$APP_NAME"
fi

if [[ ! -f "$BIN_PATH" ]]; then
    echo "Error: compiled binary not found at $BIN_PATH" >&2
    exit 1
fi

echo "==> [2/4] Assembling $APP_NAME.app bundle (v$VERSION, build $BUILD_NUMBER)..."
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BIN_PATH" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"

if [[ -d "$ROOT_DIR/Resources" ]]; then
    for lproj in "$ROOT_DIR"/Resources/*.lproj; do
        if [[ -d "$lproj" ]]; then
            cp -R "$lproj" "$RESOURCES_DIR/"
        fi
    done
fi

echo "==> [3/4] Generating AppIcon.icns..."
swift -module-cache-path "$CLANG_MODULE_CACHE_PATH" "$ROOT_DIR/Scripts/generate_icon.swift" "$RESOURCES_DIR/AppIcon.icns"

cat > "$CONTENTS_DIR/Info.plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleLocalizations</key>
    <array>
        <string>en</string>
        <string>zh-Hans</string>
    </array>
    <key>CFBundleDisplayName</key>
    <string>NotchBar</string>
    <key>CFBundleExecutable</key>
    <string>NotchBar</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>NotchBar</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.utilities</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright © 2026 h087612. MIT License.</string>
</dict>
</plist>
EOF

echo "==> [4/4] Signing app bundle ($CODESIGN_IDENTITY)..."
plutil -lint "$CONTENTS_DIR/Info.plist"
codesign --force --sign "$CODESIGN_IDENTITY" "$APP_BUNDLE"
swift -module-cache-path "$CLANG_MODULE_CACHE_PATH" "$ROOT_DIR/Scripts/install_app.swift" "$APP_BUNDLE" "$ROOT_DIR/dist"
lipo -info "$ROOT_DIR/dist/$APP_NAME.app/Contents/MacOS/$APP_NAME"
ls -lh "$ROOT_DIR/dist/$APP_NAME.app/Contents/MacOS/$APP_NAME"
