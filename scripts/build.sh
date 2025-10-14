#!/usr/bin/env bash
set -euo pipefail

# Build a macOS app bundle from Swift sources without Xcode.
# Produces: ./build/Grammarly Desktop (Unofficial).app
# Optional env vars:
#   APP_NAME, BUNDLE_ID, VERSION, BUILD, MIN_OS, DEFAULT_URL, SIGN_IDENTITY
#   UNIVERSAL=1 to build a universal (arm64 + x86_64) binary

APP_NAME=${APP_NAME:-"Grammarly Desktop (Unofficial)"}
BUNDLE_ID=${BUNDLE_ID:-"com.example.grammarly-desktop-unofficial"}
VERSION=${VERSION:-"1.0.0"}
BUILD=${BUILD:-"1"}
MIN_OS=${MIN_OS:-"13.0"}
DEFAULT_URL=${DEFAULT_URL:-"https://app.grammarly.com/?source=doc-title-bar"}
UNIVERSAL=${UNIVERSAL:-0}

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)
SRC_DIR="$ROOT_DIR/Sources"
OUT_DIR="$ROOT_DIR/build"
APP_DIR="$OUT_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
PLIST_PATH="$CONTENTS_DIR/Info.plist"

mkdir -p "$OUT_DIR" "$MACOS_DIR" "$RESOURCES_DIR"

# Compile Swift sources
SDK_PATH=$(xcrun --show-sdk-path --sdk macosx)
SWIFTC="xcrun --sdk macosx swiftc"
COMMON_FLAGS=(
  -sdk "$SDK_PATH"
  -target arm64-apple-macosx$MIN_OS
  -O
  -parse-as-library
  -framework Cocoa
  -framework WebKit
  -framework SwiftUI
  -framework Combine
  -framework Security
  -D DEFAULT_URL_STRING=\"$DEFAULT_URL\"
)

ARM64_BIN="$OUT_DIR/App-arm64"
X86_BIN="$OUT_DIR/App-x86_64"
FINAL_BIN="$MACOS_DIR/$APP_NAME"

if [[ ${UNIVERSAL} -eq 1 ]]; then
  echo "Building universal binary (arm64 + x86_64)"
  $SWIFTC "${COMMON_FLAGS[@]}" -target arm64-apple-macosx$MIN_OS -o "$ARM64_BIN" "$SRC_DIR"/*.swift
  $SWIFTC "${COMMON_FLAGS[@]}" -target x86_64-apple-macosx$MIN_OS -o "$X86_BIN" "$SRC_DIR"/*.swift
  lipo -create -output "$FINAL_BIN" "$ARM64_BIN" "$X86_BIN"
else
  echo "Building arm64 binary"
  $SWIFTC "${COMMON_FLAGS[@]}" -o "$FINAL_BIN" "$SRC_DIR"/*.swift
fi

# Create minimal Info.plist
cat > "$PLIST_PATH" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleDisplayName</key>
  <string>$APP_NAME</string>
  <key>CFBundleExecutable</key>
  <string>$APP_NAME</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>$BUNDLE_ID</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>$APP_NAME</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>$VERSION</string>
  <key>CFBundleVersion</key>
  <string>$BUILD</string>
  <key>LSMinimumSystemVersion</key>
  <string>$MIN_OS</string>
  <key>LSApplicationCategoryType</key>
  <string>public.app-category.productivity</string>
  <key>NSAppTransportSecurity</key>
  <dict>
    <key>NSAllowsArbitraryLoads</key>
    <false/>
    <key>NSExceptionDomains</key>
    <dict>
      <key>grammarly.com</key>
      <dict>
        <key>NSIncludesSubdomains</key>
        <true/>
        <key>NSExceptionAllowsInsecureHTTPLoads</key>
        <false/>
        <key>NSExceptionMinimumTLSVersion</key>
        <string>TLSv1.2</string>
      </dict>
      <key>app.grammarly.com</key>
      <dict>
        <key>NSIncludesSubdomains</key>
        <true/>
        <key>NSExceptionAllowsInsecureHTTPLoads</key>
        <false/>
        <key>NSExceptionMinimumTLSVersion</key>
        <string>TLSv1.2</string>
      </dict>
      <key>gstatic.com</key>
      <dict>
        <key>NSIncludesSubdomains</key>
        <true/>
        <key>NSExceptionAllowsInsecureHTTPLoads</key>
        <false/>
        <key>NSExceptionMinimumTLSVersion</key>
        <string>TLSv1.2</string>
      </dict>
    </dict>
  </dict>
  <key>NSCameraUsageDescription</key>
  <string>Camera access is requested by the embedded website if needed.</string>
  <key>NSMicrophoneUsageDescription</key>
  <string>Microphone access is requested by the embedded website if needed.</string>
  <key>NSLocationWhenInUseUsageDescription</key>
  <string>Location access is requested by the embedded website if needed.</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>LSSupportsOpeningDocumentsInPlace</key>
  <true/>
</dict>
</plist>
PLIST

# App icon: prefer provided PNG; fallback to placeholder if missing
if [[ ! -f "$RESOURCES_DIR/AppIcon.icns" ]]; then
  ICON_SOURCE_PATH=${APP_ICON_PATH:-"$ROOT_DIR/assets/AppIcon.png"}
  TMP_ICONSET="$OUT_DIR/AppIcon.iconset"
  mkdir -p "$TMP_ICONSET"
  if [[ -f "$ICON_SOURCE_PATH" ]]; then
    echo "Building AppIcon.icns from: $ICON_SOURCE_PATH"
    # Ensure source is square 1024x1024 for best results
    SCALED_ICON="$OUT_DIR/_icon_1024.png"
    sips -s format png --resampleWidth 1024 "$ICON_SOURCE_PATH" --out "$SCALED_ICON" >/dev/null 2>&1 || cp "$ICON_SOURCE_PATH" "$SCALED_ICON"
    # Generate required sizes
    declare -a sizes=(16 32 128 256 512)
    for size in "${sizes[@]}"; do
      sips -z $size $size "$SCALED_ICON" --out "$TMP_ICONSET/icon_${size}x${size}.png" >/dev/null 2>&1 || true
      dbl=$((size*2))
      sips -z $dbl $dbl "$SCALED_ICON" --out "$TMP_ICONSET/icon_${size}x${size}@2x.png" >/dev/null 2>&1 || true
    done
    # Include 1024x1024 explicitly
    cp "$SCALED_ICON" "$TMP_ICONSET/icon_512x512@2x.png" || true
    iconutil -c icns "$TMP_ICONSET" -o "$RESOURCES_DIR/AppIcon.icns" >/dev/null 2>&1 || true
  else
    echo "No icon source found at $ICON_SOURCE_PATH, creating placeholder icon..."
    TMP_ICON="$OUT_DIR/placeholder-icon.png"
    # Use a system generic app icon as a base
    sips -s format png --resampleWidth 1024 /System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/GenericApplicationIcon.icns --out "$TMP_ICON" >/dev/null 2>&1 || true
    for size in 16 32 128 256 512; do
      sips -z $size $size "$TMP_ICON" --out "$TMP_ICONSET/icon_${size}x${size}.png" >/dev/null 2>&1 || true
      dbl=$((size*2))
      sips -z $dbl $dbl "$TMP_ICON" --out "$TMP_ICONSET/icon_${size}x${size}@2x.png" >/dev/null 2>&1 || true
    done
    cp "$TMP_ICON" "$TMP_ICONSET/icon_512x512@2x.png" || true
    iconutil -c icns "$TMP_ICONSET" -o "$RESOURCES_DIR/AppIcon.icns" >/dev/null 2>&1 || true
  fi
fi

# Codesign if identity provided
if [[ -n "${SIGN_IDENTITY:-}" ]]; then
  echo "Codesigning with identity: $SIGN_IDENTITY"
  codesign --force --deep --options runtime --sign "$SIGN_IDENTITY" "$APP_DIR"
else
  echo "Skipping codesign (no SIGN_IDENTITY provided)."
fi

echo "Built app: $APP_DIR"

