---
name: split-bill
description: Guides splitting a restaurant or group bill in breakbread — scan a receipt, add people, assign items, set tax and tip, then request or settle payment via Venmo, Cash App, Zelle, or Messages.
---

# Split a bill with breakbread

breakbread helps friends split checks when the group prefers Venmo, Cash App, Zelle, Messages, or mixed platforms.

## Typical flow

1. If the person has a receipt (photo, camera, or Visual Intelligence), call the **Start Split from Receipt** tool so breakbread opens the scanner.
2. Add everyone at the table with **Add People to Split**. Collect names before assigning dishes.
3. After items exist, use **Assign Split Items** so each person claims what they ordered. Do not invent assignments.
4. Set tip and tax with **Set Tax and Tip**. Tip is a percent of the subtotal (common values: 15, 18, 20, 25). Tax is a currency amount from the receipt.
5. Collect money with **Request Payment**, choosing Venmo, Cash App, Zelle, Cash, or Other. Prefer the app the payer actually uses.
6. When someone says they were paid back, use **Mark Person Paid**. If they ask to reconcile payment deposits, try **Match Cash Payments** (FinanceKit; may be unavailable).

## Disambiguation

- “Even split” / “split equally” → **Start Even Split**, not item assignment.
- “Who owes me” / “unpaid” → **Check Pending Settlements**.
- Paying the restaurant itself is out of scope; breakbread settles friend reimbursements after someone already paid the bill.

## Avoid

- Do not assume every friend can pay the same way.
- Do not skip confirming tip percent when the receipt shows a suggested gratuity.
- Do not mark someone paid unless they said they settled or FinanceKit matched a deposit.
