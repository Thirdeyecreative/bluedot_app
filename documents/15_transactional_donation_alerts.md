# 15. Donation Alerts

**Last checked against the code:** 2026-12-30

## In short

When a donation is confirmed, BlueDot saves a message in the app inbox and then tries to send a push notification, an SMS and an email. **If an alert does not arrive, the donation is still safe.** The donation status in Settings → 80G Tax Vault is what counts.

## 1. The four alerts

| Alert | Sent when | Can the donor switch it off? |
|---|---|---|
| App inbox | Always, for a donor with an account | No |
| Push | The phone allows notifications | Yes: Push Notifications, or Donation & 80G Alerts |
| SMS | A phone number is known | No |
| Email | An email address is known and the email service is configured | Yes: Email Notifications, or Donation & 80G Alerts |

Alerts are sent **after** the donation is saved, so a failed SMS or email cannot undo a payment. Repeat payment confirmations do not create repeat alerts.

## 2. Wording

**Push and inbox**

> 🌿 Contribution Confirmed!
> Your ₹1,000 contribution to *(cause)* is confirmed! +200 XP earned 🌿

Tapping it opens the 80G Tax Vault.

**SMS**

> Thank you for donating Rs. 1000 to BlueDot for *(cause)* Project. Your donation ID is *(number)*. We appreciate your support for a greener future. - ONE BLU FOUNDATION

This exact text is registered with Indian telecom operators (DLT). Any change must be approved first, or operators will drop the message. It contains no receipt link.

**Email**

Subject: *🌱 Contribution confirmed: ₹… to (cause) | BlueDot Foundation*. It includes the amount, trees, XP and the 80G receipt number when there is one.

## 3. Inbox endpoints

All need a signed-in user.

| Method | Endpoint | Purpose |
|---|---|---|
| `GET` | `/api/v1/app/notifications` | List messages |
| `POST` | `/api/v1/app/notifications/open` | Load the first page and clear the bell dot |
| `PATCH` | `/api/v1/app/notifications/{id}/read` | Mark one as read |
| `POST` | `/api/v1/app/notifications/mark-all-read` | Mark all as read |
| `DELETE` | `/api/v1/app/notifications/{id}` | Delete one |
| `GET` `PUT` | `/api/v1/app/notifications/preferences` | Read or change choices |
| `POST` `DELETE` | `/api/v1/app/notifications/device-token` | Register or remove this phone |

## 4. For developers

- App: `lib/core/services/push_notification_service.dart` and `fcm_push_adapter.dart` (Firebase).
- Server: `dispatch_donation_settlement_alerts()` in `app/services/notification_service.py`. Messages are stored in `user_notifications`.
- Which channels are active right now is recorded in the private [current status page](https://github.com/Thirdeyecreative/bluedot_apis/blob/main/Documentation/Current_Status.md).
