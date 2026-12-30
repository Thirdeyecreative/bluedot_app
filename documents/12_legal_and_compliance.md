# 12. Legal and Privacy

**Last checked against the code:** 2026-12-30

## In short

- The Terms and the Privacy Policy are always available in the app, even before signing in.
- Signing in records that you accepted them. If BlueDot publishes a new version that must be accepted, the app asks you again on Home.
- You can request a copy of your data, or delete your account, in Settings.

This page describes how the software works. It is not legal advice.

## 1. How each part works

### Reading documents
The app shows the saved copy at once and checks the server for a newer one in the background. Public web versions are at `/privacy`, `/terms` and `/legal/{slug}` on the API, and on [bluedot.ngo/privacy-policy](https://bluedot.ngo/privacy-policy) and [bluedot.ngo/terms](https://bluedot.ngo/terms).

### Accepting documents
Signing in records acceptance of `terms` and `privacy`, version `1.0`. The server saves the person, document, version, time, network address and device type.

### New versions
Admins publish new versions in the admin panel under Legal and choose whether people must accept them. If so, `PolicyUpdateSheet` appears on Home. If the check cannot run, for example when offline, the app does not block the user.

> **For developers:** sign-in always records version `1.0`. When a newer version is published, this value should be updated too.

### Getting a copy of your data
Settings sends a request with type `EXPORT`. The server prepares it in the background and stores the request status.

### Deleting your account
Settings → Delete Account, then type `DELETE`. Name, phone, email, city, photo, birth date and PAN are cleared from the profile, notifications stop and the sign-in identity is removed. Trees stay on the map without a name. Donation records are kept for accounting and tax. You can sign up again with the same number as a new member.

## 2. Endpoints

| Method | Endpoint | Sign-in | Notes |
|---|---|---|---|
| `GET` | `/api/v1/app/legal/documents/{slug}` | No | Latest published version |
| `GET` | `/api/v1/app/legal/consent-status` | Yes | `requires_consent` and `pending_documents` |
| `POST` | `/api/v1/app/legal/consent` | Yes | `{"document_slug": "terms", "version": "1.0"}` |
| `POST` | `/api/v1/app/legal/privacy-request` | Yes | `{"request_type": "EXPORT"}` |
| `GET` | `/api/v1/app/legal/privacy-request/latest` | Yes | Status of the latest request |
| `DELETE` | `/api/v1/app/profile` | Yes | Delete the account |

## 3. For developers

- `lib/features/legal/services/legal_service.dart`: documents, consent, data requests. Saved copies use keys starting `bluedot_legal_cache_`.
- `lib/features/legal/widgets/policy_update_sheet.dart`: the acceptance sheet.
- `lib/features/profile/pages/legal_page.dart`: the Terms and Privacy screens.
- Server tables: `legal_documents`, `user_consents`, `data_privacy_requests`.
