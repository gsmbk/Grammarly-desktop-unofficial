#!/usr/bin/env bash
set -euo pipefail

# Create a signed DMG from the built .app. Notarize if credentials provided.
# Requires the app at ./build/<APP_NAME>.app
# Env vars:
#   APP_NAME, SIGN_IDENTITY (optional), TEAM_ID (optional), ASC_KEYCHAIN_PROFILE (optional)
#   NOTARIZE=1 to submit to notarization using xcrun notarytool

APP_NAME=${APP_NAME:-"Grammarly Desktop (Unofficial)"}
ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)
OUT_DIR="$ROOT_DIR/build"
APP_DIR="$OUT_DIR/$APP_NAME.app"
DMG_PATH="$OUT_DIR/$APP_NAME.dmg"

if [[ ! -d "$APP_DIR" ]]; then
  echo "App not found: $APP_DIR" >&2
  exit 1
fi

# Optionally re-sign (deep) to ensure nested frameworks are signed
if [[ -n "${SIGN_IDENTITY:-}" ]]; then
  echo "Codesigning app before DMG: $SIGN_IDENTITY"
  codesign --force --deep --options runtime --sign "$SIGN_IDENTITY" "$APP_DIR"
  codesign --verify --deep --strict "$APP_DIR"
fi

# Create DMG
rm -f "$DMG_PATH"
hdiutil create -fs HFS+ -volname "$APP_NAME" -srcfolder "$APP_DIR" "$DMG_PATH"
echo "DMG created: $DMG_PATH"

if [[ "${NOTARIZE:-0}" -eq 1 ]]; then
  if [[ -z "${ASC_KEYCHAIN_PROFILE:-}" ]]; then
    echo "ASC_KEYCHAIN_PROFILE not set. Skipping notarization." >&2
    exit 0
  fi
  echo "Submitting for notarization..."
  xcrun notarytool submit "$DMG_PATH" --keychain-profile "$ASC_KEYCHAIN_PROFILE" --wait
  echo "Stapling ticket..."
  xcrun stapler staple "$DMG_PATH"
  echo "Notarization complete."
fi

