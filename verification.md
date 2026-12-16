# Verification

Checked locally on an Apple Silicon Mac on 2026-12-16.

| Check | Result |
| --- | --- |
| Native arm64 compilation with macOS 13 deployment target | Passed |
| Info.plist name, bundle identifier, short/build versions | Passed; version 1.0.0 |
| Code signature integrity | Passed; ad hoc signature, not Developer ID |
| Native power assertion acquisition, property lookup, and release | Passed for all three modes |
| Pause, mode changes, timer expiry, indefinite resume, saved settings | Passed executable model tests |
| Real app window launch and rendered controls | Passed; inspected generated preview |
| DMG creation, checksum verification, read-only mounting, Applications link | Passed |
| Fresh app copy from mounted DMG into isolated Applications folder | Passed; installed executable launched |
| Upgrade from 0.0.0 metadata fixture to 1.0.0 from mounted DMG | Passed; version detected and test settings preserved |
| Actual prior production-version upgrade | Not applicable; first release. Fixture uses same binary with older metadata |
| Launch-at-login registration and actual logout/login | Unverified; did not change the user's login items or interrupt their session |
| Overnight operation and idle logout prevention | Unverified; policy dependent |
| Gatekeeper flow for a quarantined public download | Unverified; initial release is not notarized |
| Sweet Suite installed-app discovery | Passed against the manager’s discovery module; recognizes name, version, and launch path |
| GitHub Actions build and Pages deployment | Passed: [v1.0.0 workflow](https://github.com/MichaelBrandonFalk/stay-awake/actions/runs/49903505702) |
| Live landing page, icon, manifest, public installer SHA-256 | Passed; checked after deployment |
| Windows / Linux | Unsupported; no installers advertised |

The upgrade check preserves an isolated preferences domain with the same keys used by the real app. It does not modify the user's real preferences or existing Shortcut. The original Stay Awake Toggle.app contains a Shortcut launcher, not its action definitions; access to the system-protected Shortcuts database was denied.

GitHub Actions repeats compilation, DMG verification, and installation/upgrade fixture checks. Release publishing downloads the public installer and verifies its SHA-256 before generating Pages and the manifest. See the repository's Actions history for cloud execution results.

Published installer SHA-256: `21792279f4ee0a59a348aacfcbb2987e6da7040383a558c2cd2a12ce16256b3b`. This is the CI-built public installer; local builds can differ.
