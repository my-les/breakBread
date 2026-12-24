# App Store archive checklist (2.2 / build 5)

Prepared on `cursor/social-dining-home-1490` for App Store Connect.

## Versions

| Setting | Previous | New |
| --- | --- | --- |
| `MARKETING_VERSION` | `2.1.2` (approved) | `2.2` |
| `CURRENT_PROJECT_VERSION` | `4` | `5` |

Apple rejected uploading `1.2` because a previously approved build already shipped `CFBundleShortVersionString = 2.1.2`. Marketing version must stay ≥ that lineage.

## App icon + splash

- Source: Myles’s Round 4 Icon #2 `icon-r4-creased-receipt.png` (stacked `break` / `bread.`, double rule, `TOTAL $162.60`, corner crease)
- Installed: `Assets.xcassets/AppIcon.appiconset/` (all 46 iOS / Mac / watchOS slots)
- Marketing / App Store slot: `icon-ios-1024x1024.png` — **1024×1024, RGB, no alpha** (PNG color type 2, no `tRNS`)
- Splash: same 1024 PNG copied into `Assets.xcassets/launch.imageset/splash-icon.png` (SwiftUI `SplashScreen` + `UILaunchScreen` `UIImageName`)

## What this branch already has

- Usage strings in `InfoAdditions.plist`: Camera, Photo Library, Contacts, Financial Data
- URL scheme `breakbread://` + `LSApplicationQueriesSchemes` for Venmo / Cash App / SMS
- `ITSAppUsesNonExemptEncryption = NO` (standard HTTPS only — confirm if that ever changes)
- Active entitlements (`breakbread.entitlements`): **Sign in with Apple only**
- FinanceKit is **not** in the signed entitlements (example file only). Code is `#if canImport` / runtime-gated so archive should not require the managed FinanceKit capability.
- Docs + mockup PNGs + `breakbread.financekit.entitlements.example` are membership exceptions so they are **not** copied into the app bundle.

## On Myles’s Mac — before Archive

1. Open the PR branch in Xcode; select **Any iOS Device (arm64)** (not a simulator).
2. **Signing & Capabilities**
   - Team `7PJNZT4YR2`, bundle id `sourwheat.breakbread` unchanged.
   - Confirm **Sign in with Apple** is present.
   - Do **not** add FinanceKit until Apple grants the managed entitlement (see `Docs/IOS27_AI_SETUP.md`). Adding it early fails validation.
3. **Product → Archive**, then **Distribute App → App Store Connect**.
4. App Store Connect: create / use version **2.2**, upload build **5**, refresh screenshots if needed (PR mockups are reference only).
5. Export compliance: with `ITSAppUsesNonExemptEncryption = NO`, the “uses encryption” questionnaire should skip / answer no for custom crypto.
6. TestFlight: smoke tonight / party / who pays / scan + even-split entry before submitting for review.

## Optional later

- After FinanceKit grant: merge keys from `breakbread.financekit.entitlements.example` into `breakbread.entitlements`, enable capability on the App ID, bump build, re-archive.
