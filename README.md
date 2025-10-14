# Grammarly Desktop (Unofficial)

A minimal macOS SwiftUI app that wraps Grammarly Docs in a desktop window using WKWebView.

Features
- SwiftUI app targeting macOS 13+
- WKWebView with persistence (cookies, localStorage) using the default website data store
- Navigation restricted to grammarly.com and subdomains
- External links open in the default browser
- Toolbar: Back, Forward, Reload, Home
- Download handling via NSSavePanel (WKDownloadDelegate, macOS 12+)
- Placeholder permissions in Info.plist for camera, microphone, location
- Build without Xcode via scripts/build.sh, package DMG via scripts/package.sh

Building
1) Create sources and scripts (already present in this repo).
2) Build the .app:

```bash
APP_NAME="Grammarly Desktop (Unofficial)" \
BUNDLE_ID="com.example.grammarly-desktop-unofficial" \
MIN_OS=13.0 \
DEFAULT_URL="https://app.grammarly.com/?source=doc-title-bar" \
bash scripts/build.sh
```

The built app will be at: build/Grammarly Desktop (Unofficial).app

Running
- Double-click the app bundle from Finder: build/Grammarly Desktop (Unofficial).app

Signing (optional, recommended)
- Provide your Developer ID Application identity to sign the app during build:

```bash
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
APP_NAME="Grammarly Desktop (Unofficial)" \
bash scripts/build.sh
```

Packaging a DMG

```bash
APP_NAME="Grammarly Desktop (Unofficial)" bash scripts/package.sh
```

Notarization (optional)
- First configure a notarytool keychain profile (one time):

```bash
xcrun notarytool store-credentials "notary-profile" --apple-id your@appleid.com --team-id TEAMID --password "@keychain:AC_PASSWORD"
```

- Then notarize and staple:

```bash
APP_NAME="Grammarly Desktop (Unofficial)" \
ASC_KEYCHAIN_PROFILE="notary-profile" \
NOTARIZE=1 \
bash scripts/package.sh
```

Notes
- This project uses a minimal script-based build (swiftc) instead of a full Xcode project for simplicity. You can still create/open an Xcode project later and import the Sources directory.
- If Grammarly requires specific permissions (camera/microphone) for real-time features, macOS will prompt based on Info.plist keys already included.
- If downloads don’t trigger automatically, ensure the page is initiating a download and that you’re on macOS 12+ (WKDownloadDelegate support).

