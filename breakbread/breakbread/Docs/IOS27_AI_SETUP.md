# iOS 27 AI / Apple Intelligence setup (manual steps)

This document lists work Myles must do outside git — entitlements, signing, and TestFlight. Do **not** submit to the App Store from the cloud agent.

## Build requirements

- **Xcode 27.3+** (Siri AI Developer Preview: `@AppIntent(.tool)`, `SnippetRepresentableEntity`, `Skills.skillsbundle`)
- Device with **Apple Intelligence** for Foundation Models image parsing and Siri AI tools
- Deployment target remains **iOS 18.0**; new APIs are gated with `@available` / runtime checks

This Linux cloud environment **cannot run Xcode**. Build and run on a Mac before TestFlight.

## Siri AI tools + App Skill

Already in the app target (file-system synchronized group):

- Tool intents under `Intents/Tools/` (`@AppIntent(.tool)`)
- `Skills.skillsbundle/Skills/split-bill/SKILL.md`
- `BreakbreadShortcuts` for Spotlight / Action button phrases

### Myles checklist

1. Build with Xcode 27.3+ on a physical Apple Intelligence device (not Simulator for Siri AI).
2. Confirm `Skills.skillsbundle` is in **Copy Bundle Resources** (synchronized groups usually pick it up; if skills don’t appear, add the bundle manually).
3. Siri AI tools work in **development** and **internal TestFlight** during the preview — not external TestFlight / App Store until Apple opens submission (spring 2027 per preview notes).
4. Adding `.tool` may suppress classic App Shortcut phrases **inside Siri**; Spotlight / Action button shortcuts remain. Tool intents cover the same actions.

## Visual Intelligence

- `ReceiptVisualIntelligenceQuery` (`IntentValueQuery` + `SemanticContentDescriptor`) — iOS 26+
- `OpenReceiptSplitIntent` / `OpenSplitIntent` required so results can open the app

### Myles checklist

1. Run on iOS 26+ device and use Visual Intelligence camera / screenshot on a receipt.
2. Confirm breakbread appears and tapping opens receipt capture.

## Foundation Models receipt parsing

- `FoundationModelsReceiptService` uses on-device `LanguageModelSession` + `Attachment(image)` + `@Generable` drafts (iOS 27+)
- `OCRService` tries Foundation Models first, then backend → cloud AI → Vision OCR

No extra entitlement. Requires Apple Intelligence enabled on device.

## FinanceKit (Apple Cash / Card matching)

**Default (App Store builds): FinanceKit is not compiled or linked.**

`FinanceKitSettlementService` wraps every `import FinanceKit` / API call in
`#if BREAKBREAD_FINANCEKIT_ENABLED && canImport(FinanceKit)`. Leaving
`BREAKBREAD_FINANCEKIT_ENABLED` **undefined** means the framework is absent from
the binary (`otool -L` must not show `FinanceKit.framework`). That matters because
with `IPHONEOS_DEPLOYMENT_TARGET >= 17.4`, a plain `canImport(FinanceKit)` still
emits a **strong** `LC_LOAD_DYLIB` — and FinanceKit is missing on physical iPadOS,
which crashes App Review’s automated launch.

### Enabling after Apple grants the managed entitlement (Myles only)

1. App must be **Finance** category (or meet Apple’s FinanceKit eligibility) in App Store Connect.
2. Account Holder requests the managed entitlement: [Get Started with FinanceKit](https://developer.apple.com/financekit/)
3. After Apple grants it, enable FinanceKit on the App ID in **Certificates, Identifiers & Profiles**.
4. Merge keys from `breakbread.financekit.entitlements.example` into `breakbread.entitlements` after grant (do **not** enable until granted — signing fails otherwise):

```xml
<key>com.apple.developer.financekit</key>
<true/>
```

Confirm against Apple’s grant email / portal if the portal UI shows additional FinanceKit keys.

5. Add `BREAKBREAD_FINANCEKIT_ENABLED` to **Swift Active Compilation Conditions** (`SWIFT_ACTIVE_COMPILATION_CONDITIONS`) for Debug **and** Release in `breakbread.xcodeproj`.
6. Restore the usage string in `InfoAdditions.plist` (removed while the flag is off):

```xml
<key>NSFinancialDataUsageDescription</key>
<string>breakbread reads Apple Cash and Apple Card transactions you choose to share so it can auto-mark friends as paid when their reimbursements arrive.</string>
```

7. Re-archive and confirm with `otool -L …/breakbread.app/breakbread | grep -i finance` that FinanceKit is present only after the flag is on — and only ship to devices that have the framework (or keep iPhone-only until iPad support is clear).
8. Settings → **apple cash matching** exercises the gated flow.

US (iOS 17.4+) / UK open banking (iOS 18.4+) per Apple’s docs. Without the flag + entitlement, the UI shows unavailable and intents return a graceful message.

## Secrets

Keep API keys in gitignored `Secrets.plist` / env — never commit. Empty keys in `InfoAdditions.plist` are placeholders only.

## Suggested local verify order

1. Xcode build (iOS 27.3 SDK)
2. Scan receipt on Apple Intelligence device (Foundation Models path)
3. Spotlight: “Split a bill with breakbread”
4. Siri AI (dev/internal TF): “Split this receipt with breakbread”
5. Visual Intelligence on a paper receipt
6. FinanceKit match after entitlement grant
