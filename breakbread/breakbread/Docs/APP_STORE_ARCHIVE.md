# App Store archive checklist (2.2 / build 7)

Prepared on `cursor/social-dining-home-1490` for App Store Connect.

## Versions

| Setting | Previous | New |
| --- | --- | --- |
| `MARKETING_VERSION` | `2.1.2` (approved) | `2.2` |
| `CURRENT_PROJECT_VERSION` | `6` | `7` |

Apple rejected uploading `1.2` because a previously approved build already shipped `CFBundleShortVersionString = 2.1.2`. Marketing version must stay ≥ that lineage.

Build **5** was rejected with **ITMS-90626 Invalid Siri Support** (App Intent descriptions contained “apple”). Build **6** crashed on App Review’s automated launch because `FinanceKit.framework` was strongly linked and is missing on physical iPadOS. Build **7** keeps FinanceKit out of the binary via `#if BREAKBREAD_FINANCEKIT_ENABLED`.

## App icon + splash

- App icon source: Myles’s final table artwork `icon-breakbread-table-1024.png` (overhead B&W hands + bread)
- Installed: `Assets.xcassets/AppIcon.appiconset/` (all 46 iOS / Mac / watchOS slots, Lanczos resize, opaque RGB)
- Marketing / App Store slot: `icon-ios-1024x1024.png` — **1024×1024, RGB, no alpha** (PNG color type 2, no `tRNS`)
- Splash: original `launch.imageset` (`Artboard 3-100 Medium.jpeg`) + SwiftUI `SplashScreen` / empty `UILaunchScreen` (not the table artwork)

## What this branch already has

- Usage strings in `InfoAdditions.plist`: Camera, Photo Library, Contacts
- URL scheme `breakbread://` + `LSApplicationQueriesSchemes` for Venmo / Cash App / SMS
- `ITSAppUsesNonExemptEncryption = NO` (standard HTTPS only — confirm if that ever changes)
- Active entitlements (`breakbread.entitlements`): **Sign in with Apple only**
- FinanceKit is **not** compiled/linked (`BREAKBREAD_FINANCEKIT_ENABLED` undefined) and **not** in signed entitlements (example file only). See `Docs/IOS27_AI_SETUP.md` to re-enable after grant.
- Docs + mockup PNGs + `breakbread.financekit.entitlements.example` are membership exceptions so they are **not** copied into the app bundle.

## On Myles’s Mac — before Archive

1. Open the PR branch in Xcode; select **Any iOS Device (arm64)** (not a simulator).
2. **Signing & Capabilities**
   - Team `7PJNZT4YR2`, bundle id `sourwheat.breakbread` unchanged.
   - Confirm **Sign in with Apple** is present.
   - Do **not** add FinanceKit / `BREAKBREAD_FINANCEKIT_ENABLED` until Apple grants the managed entitlement (see `Docs/IOS27_AI_SETUP.md`).
3. **Product → Archive**, then **Distribute App → App Store Connect**.
4. Optional sanity check: `otool -L` on the archived binary must **not** list `FinanceKit.framework`.
5. App Store Connect: create / use version **2.2**, upload build **7**, refresh screenshots if needed (PR mockups are reference only).
6. Export compliance: with `ITSAppUsesNonExemptEncryption = NO`, the “uses encryption” questionnaire should skip / answer no for custom crypto.
7. TestFlight: smoke tonight / party / who pays / scan + even-split entry before submitting for review.

## Optional later

- After FinanceKit grant: merge keys from `breakbread.financekit.entitlements.example`, set `BREAKBREAD_FINANCEKIT_ENABLED`, restore `NSFinancialDataUsageDescription`, bump build, re-archive.
