# Guest claim links

Friends on any phone should open a link, claim the dishes they ordered, and have those claims land back on the host’s live split — without installing breakbread.

## Why this needs hosting

A pure on-device share (AirDrop, Messages with an app deep link) only works when the guest already has the app. “Any phone” means a **web claim surface**.

Encoding the whole receipt into a URL fragment (`#base64…`) can power a **static** claim UI with no server — the guest sees items and taps claims in the browser. That does **not** sync claims back to the host. Getting picks back requires one of:

1. **Ephemeral session store** — host POSTs a short-lived claim session; guests PATCH their assignments; host polls or subscribes. Small Node/Workers/Pages Function + KV/R2 is enough. No accounts required if the session id is an unguessable token.
2. **Host re-import** — guest taps “send back” and the page opens `breakbread://claim#…` or a share sheet with updated JSON. Fragile (guest must return results; no live multi-claimer).
3. **Paid realtime** (Pusher, Ably, etc.) — out of scope; Myles asked for no paid keys.

**Decision for this PR:** client scaffold only (`BREAKBREAD_GUEST_CLAIM_ENABLED`), behind a flag. No production sync.

## Client scaffold (shipped)

| Piece | Role |
| --- | --- |
| `GuestClaimSession` | Codable snapshot of members + line items + totals |
| `GuestClaimURLBuilder` | Builds `https://ysdwysd.com/claim#…` and `breakbread://claim#…` |
| `GuestClaimShareRow` | Share affordance on item assignment when the flag is on |
| `GuestClaimPreviewView` | In-app decode preview for deep links |
| `AppConfig.isGuestClaimEnabled` | Default **off**; set `BREAKBREAD_GUEST_CLAIM_ENABLED=1` |

## Recommended companion host: ysdwysd.com

A static page on the existing companion site is enough for v0 of the *viewer*:

1. Read `location.hash`, base64url-decode → `GuestClaimSession` JSON.
2. Render items + member chips; let the guest pick a name and claim units.
3. Write updated assignments into `localStorage` keyed by session id.
4. Show “copy results” / “open in breakbread” using the same fragment encoding.

**To close the loop** without paid services, add a tiny free-tier Worker (or equivalent) on the same origin:

```
POST   /api/claim/:id     → store session JSON (TTL 24h)
GET    /api/claim/:id     → fetch session
PATCH  /api/claim/:id     → merge one guest’s unitAssignments
```

Host app: create session on “share claim link”, poll GET every few seconds while assignment is open, then apply merges into `SplitFlowViewModel.lineItems`.

## What we are not building here

- Accounts / auth for guests
- Push notifications
- Paid BaaS
- Universal Links / AASA until the companion path is live (custom scheme stub is enough for install-base guests)

## Flag

```
BREAKBREAD_GUEST_CLAIM_ENABLED=1
BREAKBREAD_GUEST_CLAIM_ORIGIN=https://ysdwysd.com   # optional override
```
