# 13. Payments

**Last checked against the code:** 2026-12-30

## In short

- Donations are paid through **Cashfree** by UPI, card or net banking. BlueDot never sees or stores card numbers.
- A donation counts only after **BlueDot's server confirms it with Cashfree**. The app saying "paid" is never enough.
- If you paid but the app shows Pending, **do not pay again**. Open Settings → 80G Tax Vault and tap **Verify Bank Settlement**. The server also re-checks recent payments by itself.
- PAN is not needed to donate.

The full payment reference, including setup, test records and open tasks, is in the private repository: [Cashfree guide](https://github.com/Thirdeyecreative/bluedot_apis/blob/main/Documentation/Cashfree_Payment_Gateway.md).

## 1. The steps

```mermaid
sequenceDiagram
    participant App
    participant Server as BlueDot server
    participant CF as Cashfree
    App->>Server: 1. Start a donation (amount, campaign or event)
    Server->>CF: 2. Create the order
    CF-->>Server: 3. Payment session
    Server-->>App: 4. Order ID and session
    App->>CF: 5. Donor pays on Cashfree's page
    App->>Server: 6. Please check this order
    Server->>CF: 7. Is it paid, with the same amount?
    CF-->>Server: 8. Yes
    Server-->>App: 9. Donation complete, with XP
    CF->>Server: 10. Signed message as a backup
```

## 2. What each status means

| Status | Meaning | What the donor should do |
|---|---|---|
| Pending | The bank has not confirmed yet | Wait, then check again. Do not pay twice |
| Under review | Cashfree is checking the payment | Wait |
| Completed | Paid and confirmed | Nothing |
| Failed or Cancelled | No confirmed payment | Try again. If money left the account, contact support with the order ID |
| Refunded | Money was returned | Allow time for the bank to show it |

## 3. What happens on completion

Everything is saved together or not at all: the donation is completed, the campaign total goes up, XP and tree credits are added, and an 80G receipt is created if the donation [qualifies](14_section_80g_statutory_compliance.md). Repeat confirmations are ignored, so nobody is credited twice.

The rules in force when the order was created apply to that donation, even if an admin changes them later.

## 4. Refunds

Only a Super Admin can start a refund. The money goes back to the original payment method, and XP is reduced in proportion. The total refunded can never exceed the donation.

## 5. Endpoints

| Method | Endpoint | Sign-in | Purpose |
|---|---|---|---|
| `GET` | `/api/v1/app/donations/policy` | No | Limits, suggested amounts, receipt availability |
| `GET` | `/api/v1/app/donations` | Yes | Your donations |
| `POST` | `/api/v1/app/donations/initiate` | Yes | Create the order |
| `POST` | `/api/v1/app/donations/verify` | Yes, owner only | Confirm with Cashfree |
| `GET` | `/api/v1/app/donations/receipts/{number}/download` | Yes, owner only | Receipt PDF |

## 6. Safety rules for developers

- Never put a Cashfree secret in the app or in this repository. The app receives only a short-lived payment session.
- Never mark a donation as paid from an app callback. Always call `/verify`.
- If checkout gives no answer for 10 minutes, the app calls `/verify` and the server decides.
- Code: `lib/core/services/cashfree_payment_service.dart`, `lib/core/services/payment_state_sync.dart`, `lib/features/action_hub/widgets/checkout_pan_field.dart`.
