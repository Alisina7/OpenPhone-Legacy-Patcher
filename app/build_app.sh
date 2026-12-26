#!/bin/zsh
# build_app.sh: Build OpenPhone Legacy Patcher.app (Universal 2: x86_64 macOS 10.15+ & arm64 macOS 11.0+)
set -euo pipefail

BUNDLE_PAYLOAD=0
if [[ "${1:-}" == "--bundle-payload" ]]; then
	BUNDLE_PAYLOAD=1
fi

APP_DIR=${0:A:h}
REPO_ROOT=${APP_DIR:h}
APP_NAME="OpenPhone Legacy Patcher"
OUT_APP="$REPO_ROOT/$APP_NAME.app"
BUILD_DIR="$APP_DIR/.build"

rm -rf "$BUILD_DIR" "$OUT_APP"
mkdir -p "$BUILD_DIR" "$OUT_APP/Contents/MacOS" "$OUT_APP/Contents/Resources"

echo "[1/4] Generating AppIcon.icns..."
ICONSET="$BUILD_DIR/AppIcon.iconset"
swift "$APP_DIR/Resources/make_icon.swift" "$ICONSET"
iconutil -c icns "$ICONSET" -o "$OUT_APP/Contents/Resources/AppIcon.icns"

SOURCES=("$APP_DIR"/Sources/*.swift)

echo "[2/4] Compiling x86_64 (macOS 10.15 Catalina+)..."
swiftc -O -target x86_64-apple-macos10.15 -framework Cocoa \
	"${SOURCES[@]}" -o "$BUILD_DIR/app_x86_64"

echo "[3/4] Compiling arm64 (macOS 11.0 Big Sur+)..."
swiftc -O -target arm64-apple-macos11.0 -framework Cocoa \
	"${SOURCES[@]}" -o "$BUILD_DIR/app_arm64"

echo "[4/4] Combining Universal 2 binary & signing bundle..."
lipo -create "$BUILD_DIR/app_x86_64" "$BUILD_DIR/app_arm64" \
	-output "$OUT_APP/Contents/MacOS/$APP_NAME"
chmod 755 "$OUT_APP/Contents/MacOS/$APP_NAME"
cp "$APP_DIR/Info.plist" "$OUT_APP/Contents/Info.plist"

if [[ $BUNDLE_PAYLOAD -eq 1 ]]; then
	echo "Bundling standalone Payload/ inside app bundle..."
	PAYLOAD="$OUT_APP/Contents/Resources/Payload"
	mkdir -p "$PAYLOAD"
	rsync -a \
		--exclude='.DS_Store' \
		--exclude='*.log' \
		--exclude='portssh_key' \
		--exclude='portssh_key.pub' \
		"$REPO_ROOT/run.tool" "$REPO_ROOT/artifacts" "$REPO_ROOT/tools" "$PAYLOAD/"
fi

codesign -f -s - --deep "$OUT_APP"

echo "Built: $OUT_APP"
lipo -info "$OUT_APP/Contents/MacOS/$APP_NAME"
rm -rf "$BUILD_DIR"
