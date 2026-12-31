#!/bin/bash
set -e

cd "$(dirname "$0")/.."

# UNIVERSAL=1 builds for both Apple silicon and Intel, which needs Xcode.
BUILD_FLAGS=(-c release)
if [ "${UNIVERSAL:-0}" = "1" ]; then BUILD_FLAGS+=(--arch arm64 --arch x86_64); fi

echo "🚀 Building pCosmos in release mode..."
swift build "${BUILD_FLAGS[@]}"
BIN_DIR="$(swift build "${BUILD_FLAGS[@]}" --show-bin-path)"

APP_NAME="pCosmos"
BUNDLE_DIR="$APP_NAME.app"
CONTENTS_DIR="$BUNDLE_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

echo "📦 Assembling $BUNDLE_DIR..."
rm -rf "$BUNDLE_DIR"
mkdir -p "$MACOS_DIR"
mkdir -p "$RESOURCES_DIR"

# Copy binary
cp "$BIN_DIR/$APP_NAME" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"

# Generate icon if Assets/AppIcon.icns is missing or out of date
if [ -f "scripts/generate_transparent_icon.swift" ] && { [ ! -f "Assets/AppIcon.icns" ] || [ "scripts/generate_transparent_icon.swift" -nt "Assets/AppIcon.icns" ]; }; then
    echo "🎨 Generating AppIcon.icns..."
    swift scripts/generate_transparent_icon.swift || true
fi

# Copy icons & resources
if [ -f "Assets/AppIcon.icns" ]; then
    cp "Assets/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"
fi
if [ -f "Assets/app_icon.png" ]; then
    cp "Assets/app_icon.png" "$RESOURCES_DIR/app_icon.png"
fi

# Create Info.plist with AppIcon
cat <<EOF > "$CONTENTS_DIR/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>$APP_NAME</string>
    <key>CFBundleIdentifier</key>
    <string>com.alexstoia.pCosmos</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.3.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSUserNotificationAlertStyle</key>
    <string>alert</string>
</dict>
</plist>
EOF

# Ad-hoc sign the app bundle for macOS notification permissions
echo "🔏 Code signing $BUNDLE_DIR..."
codesign --force --deep --sign - "$BUNDLE_DIR"

echo "✨ Build succeeded! $BUNDLE_DIR."
