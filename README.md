# Stay Awake

A native macOS menu bar app that keeps your computer awake, with optional automatic startup and no daily reset. Runs independently or installs through Mikey’s Sweet Suite.

## Everyday use

Install **Stay Awake.app** in Applications. Choose a mode and click **Keep awake**:

- **Computer:** prevent idle system sleep; the screen can turn off.
- **Screen & session:** keep the screen on and declare user activity every 15 seconds. macOS display assertions also prevent idle system sleep.
- **Both:** explicitly request both system and display assertions, plus user activity.

For automatic daily operation, choose **Until I pause — no daily reset**, then enable **Launch at login** and **Resume keeping awake when the app opens**. Login registration uses macOS Service Management; approve it in System Settings if requested. Closing the window leaves the menu bar control running. Pause stops the current session; Quit releases all assertions. Resume remains an independent preference, so reopening the app starts a new session when enabled. Timed sessions restart with their full duration on app launch when resume is enabled.

Manual lock, logout, lid closure, low battery, and managed security policies still apply. User-activity assertions are not a guarantee against every idle-logout policy. No keyboard or mouse events are injected. No Accessibility permission is required. Preferences stay locally in the app’s stable macOS defaults domain; no network requests or analytics run in the app.

## Supported platform

macOS 13+ on Apple Silicon (arm64). Windows and Linux are not supported in this first release and have no download records or package identities.

## Build and verify

Requires an Apple Silicon Mac with Xcode Command Line Tools and Python 3. SwiftUI, AppKit, IOKit, and ServiceManagement ship with macOS; there is no third-party runtime.

```sh
python3 scripts/build.py
python3 scripts/verify_dmg.py
```

The build reads only `VERSION`, compiles the app, generates its icon and Info.plist, signs the bundle, and produces `build/Stay-Awake-VERSION-macos-arm64.dmg`. By default signing is ad hoc. Set `SIGNING_IDENTITY` for Developer ID signing. The installer contains the app and an Applications shortcut. Quit and replace the existing app to upgrade; preferences live outside the bundle and are preserved.

`verify.py` checks names, version, architecture, code integrity, executable launch, native assertion acquisition/release, and settings persistence across replacing an older-version test fixture. It uses a unique test preferences domain, never the user’s real settings. This is not a substitute for a real logout/login test or an overnight idle-policy test. See `verification.md` for actual results.

## Release and Pages

Create the public GitHub repository `MichaelBrandonFalk/stay-awake`. Enable Pages with **GitHub Actions** as its source. In the `github-pages` environment, allow version tags matching `v*` as well as the main branch. Commit the code, then tag `v` followed by the exact `VERSION` value. The workflow builds and verifies a DMG, uploads it to GitHub Releases, downloads that public asset to confirm its SHA-256, and only then generates/deploys the landing page and `sweet-suite-release.json`. No placeholder hashes or URLs are published. The tag and version must match.

The workflow can optionally sign and notarize using these repository secrets: `MACOS_CERTIFICATE_P12_BASE64`, `MACOS_CERTIFICATE_PASSWORD`, `KEYCHAIN_PASSWORD`, `MACOS_SIGNING_IDENTITY`, `APPLE_ID`, `APPLE_TEAM_ID`, and `APPLE_APP_PASSWORD`. Without a certificate it publishes an ad-hoc-signed build. The initial release is not notarized; macOS may require **Privacy & Security → Open Anyway** after the first launch attempt. Update release notes and the page when distributing notarized builds.

## Sweet Suite catalog

See `sweet_suite_catalog.json` for the ready-to-add catalog record, and `catalog_details.md` for stable installed names and URLs. Sweet Suite’s current discovery matches the installed `Stay Awake.app` name and reads its Info.plist version. The manifest intentionally contains just the supported macOS arm64 DMG.
