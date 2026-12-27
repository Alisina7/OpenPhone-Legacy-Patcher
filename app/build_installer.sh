#!/bin/zsh
# build_installer.sh: Build standalone Universal 2 .app, compressed .dmg, macOS .pkg installer, and SHA256SUMS.txt.
set -euo pipefail

APP_DIR=${0:A:h}
REPO_ROOT=${APP_DIR:h}
APP_NAME="OpenPhone Legacy Patcher"
VERSION="1.0.1"
APP_PATH="$REPO_ROOT/$APP_NAME.app"
DIST_DIR="$REPO_ROOT/dist"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

echo "=== Building standalone Universal 2 app bundle ==="
"$APP_DIR/build_app.sh" --bundle-payload

rm -rf "$DIST_DIR"
mkdir -p "$DIST_DIR"

DMG_NAME="OpenPhone-Legacy-Patcher-${VERSION}-macOS-Universal.dmg"
PKG_NAME="OpenPhone-Legacy-Patcher-${VERSION}-macOS-Universal.pkg"
DMG_PATH="$DIST_DIR/$DMG_NAME"
PKG_PATH="$DIST_DIR/$PKG_NAME"

echo "=== Creating DMG image: $DMG_NAME ==="
DMG_STAGE="$STAGE/dmg"
mkdir -p "$DMG_STAGE"
ditto "$APP_PATH" "$DMG_STAGE/$APP_NAME.app"
ln -s /Applications "$DMG_STAGE/Applications"
cat > "$DMG_STAGE/INSTALL.txt" <<'EOF'
OpenPhone Legacy Patcher v1.0.1
================================

1. Drag "OpenPhone Legacy Patcher.app" into the Applications folder.
2. Launch it from Applications. If macOS Gatekeeper warns about an
   unsigned/ad-hoc open-source build, right-click the app and choose Open
   (or run: xattr -dr com.apple.quarantine "/Applications/OpenPhone Legacy Patcher.app").
3. Supports macOS 10.15 Catalina through macOS 15 (Intel x86_64 and Apple Silicon arm64).
4. Project page: https://github.com/Alisina7/OpenPhone-Legacy-Patcher
EOF
hdiutil create -volname "$APP_NAME" -srcfolder "$DMG_STAGE" -ov -format UDZO "$DMG_PATH"

echo "=== Creating macOS PKG installer: $PKG_NAME ==="
PKG_STAGE="$STAGE/pkg"
PKG_RES="$STAGE/pkg_res"
mkdir -p "$PKG_STAGE" "$PKG_RES"

COMPONENT_PKG="$PKG_STAGE/component.pkg"
pkgbuild \
	--component "$APP_PATH" \
	--install-location "/Applications" \
	--identifier "org.openphone.legacy-patcher.pkg" \
	--version "$VERSION" \
	"$COMPONENT_PKG"

cat > "$PKG_RES/welcome.html" <<'EOF'
<!DOCTYPE html>
<html>
<head><meta charset="utf-8"><style>
body { font-family: -apple-system, BlinkMacSystemFont, sans-serif; font-size: 13px; color: #222; }
h1 { font-size: 18px; margin-bottom: 8px; }
p { line-height: 1.5; }
</style></head>
<body>
<h1>OpenPhone Legacy Patcher 1.0.1</h1>
<p>This installer copies <strong>OpenPhone Legacy Patcher.app</strong> into your <strong>Applications</strong> folder.</p>
<p>Includes standalone payload support for installing, tethered-booting, and live-patching iOS 18.7.12 on iPhone 7 and iPhone 7 Plus (A10 / T8010), including the AirPods Bluetooth audio crash-loop fix and rewritten D79 uplink microphone tunings.</p>
<p>Supports macOS 10.15 Catalina and later (Universal 2: Intel x86_64 and Apple Silicon arm64).</p>
</body>
</html>
EOF

cat > "$PKG_RES/conclusion.html" <<'EOF'
<!DOCTYPE html>
<html>
<head><meta charset="utf-8"><style>
body { font-family: -apple-system, BlinkMacSystemFont, sans-serif; font-size: 13px; color: #222; }
h1 { font-size: 18px; margin-bottom: 8px; }
p { line-height: 1.5; }
code { background: #f2f2f2; padding: 1px 4px; border-radius: 3px; }
</style></head>
<body>
<h1>Installation Complete</h1>
<p>Launch <strong>OpenPhone Legacy Patcher</strong> from your Applications folder.</p>
<p>Runtime firmware downloads and boot caches are stored cleanly under:<br>
<code>~/Library/Application Support/OpenPhone Legacy Patcher/</code></p>
<p>Documentation and updates: https://github.com/Alisina7/OpenPhone-Legacy-Patcher</p>
</body>
</html>
EOF

cp "$REPO_ROOT/LICENSE" "$PKG_RES/LICENSE.txt"

DIST_XML="$PKG_STAGE/distribution.xml"
cat > "$DIST_XML" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<installer-gui-script minSpecVersion="2">
    <title>OpenPhone Legacy Patcher</title>
    <welcome file="welcome.html"/>
    <license file="LICENSE.txt"/>
    <conclusion file="conclusion.html"/>
    <options customize="never" require-scripts="false" hostArchitectures="x86_64,arm64"/>
    <volume-check>
        <allowed-os-versions>
            <os-version min="10.15"/>
        </allowed-os-versions>
    </volume-check>
    <choices-outline>
        <line choice="default">
            <line choice="org.openphone.legacy-patcher.pkg"/>
        </line>
    </choices-outline>
    <choice id="default"/>
    <choice id="org.openphone.legacy-patcher.pkg" visible="false">
        <pkg-ref id="org.openphone.legacy-patcher.pkg"/>
    </choice>
    <pkg-ref id="org.openphone.legacy-patcher.pkg" version="${VERSION}" onConclusion="none">component.pkg</pkg-ref>
</installer-gui-script>
EOF

productbuild \
	--distribution "$DIST_XML" \
	--resources "$PKG_RES" \
	--package-path "$PKG_STAGE" \
	"$PKG_PATH"

echo "=== Writing SHA256SUMS.txt ==="
(cd "$DIST_DIR" && shasum -a 256 "$DMG_NAME" "$PKG_NAME" > SHA256SUMS.txt)
cat "$DIST_DIR/SHA256SUMS.txt"
ls -lh "$DIST_DIR"
