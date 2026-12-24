# App Store archive checklist (1.2 / build 4)

Prepared on `cursor/social-dining-home-1490` for App Store Connect.

## Versions

| Setting | Previous | New |
| --- | --- | --- |
| `MARKETING_VERSION` | `1.1.2` (live) | `1.2` (Prepare for Submission) |
| `CURRENT_PROJECT_VERSION` | `3` | `4` |

## App icon

- Source: Myles’s Round 4 Icon #2 `icon-r4-creased-receipt.png` (stacked `break` / `bread.`, double rule, `TOTAL $162.60`, corner crease)
- Installed: `Assets.xcassets/AppIcon.appiconset/` (all 46 iOS / Mac / watchOS slots)
- Marketing / App Store slot: `icon-ios-1024x1024.png` — **1024×1024, RGB, no alpha** (PNG color type 2, no `tRNS`)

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
4. App Store Connect: create / use version **1.2**, upload build **4**, refresh screenshots if needed (PR mockups are reference only).
5. Export compliance: with `ITSAppUsesNonExemptEncryption = NO`, the “uses encryption” questionnaire should skip / answer no for custom crypto.
6. TestFlight: smoke tonight / party / who pays / scan + even-split entry before submitting for review.

## Optional later

- After FinanceKit grant: merge keys from `breakbread.financekit.entitlements.example` into `breakbread.entitlements`, enable capability on the App ID, bump build, re-archive.
