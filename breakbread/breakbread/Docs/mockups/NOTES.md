# PR #4 mockups

Static HTML→PNG renders (393×852 pt @3x) of the social-dining revamp. Courier Prime stands in for iOS `CourierNewPSMT`. Status bar and floating tab bar follow the current shipping home screenshot.

## Files

| PNG | Screen |
| --- | --- |
| `home-with-data@3x.png` | New home with Carbone / gang sample data |
| `home-empty@3x.png` | New home, brand-new user |
| `party-carbone@3x.png` | Party detail for carbone |
| `who-pays@3x.png` | Who pays hub seeded from carbone |
| `split-even-choice@3x.png` | Split flow search — even split / quick tip choices |
| `home-before-after@2x.png` | Side-by-side current home vs PR #4 home |

## Differences from live SwiftUI

1. **Tonight title `carbone · carbone`** — party name in sample data is “Carbone” and the last dinner’s restaurant is also “Carbone”, so `HomeView` concatenates both. A renamed party (e.g. “friday crew”) would read `carbone · friday crew`.
2. **Member names** — avatars on the old home only expose initials M / G / A; mockups expand those to myles · gianna · alex for the party members line. Live data uses whatever names were saved.
3. **Open balance / unpaid** — tonight shows `1 unpaid`; party open tab uses a single unpaid share ($54.20). Exact figures depend on `memberTotals` + request statuses on device.
4. **Fonts** — Courier Prime ≠ exact `Courier New` metrics; letter spacing may differ slightly on device.
5. **Navigation chrome** — back chevron + destination label is approximate; SwiftUI uses the system nav bar.
6. **Split search results** — Carbone / Lilia rows are illustrative sample Places data when the API key is empty (matches the fallback banner copy).
7. **Who pays** — seed (member names + last bill total) is applied inside game screens, not shown as extra body copy on the hub.
8. **Tab bar** — SF Symbols / system font on device; mock uses simple SVG + system sans for labels, matching the shipping screenshot’s tab style.
