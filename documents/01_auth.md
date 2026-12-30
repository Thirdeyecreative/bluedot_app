# 01. Sign-in and First-Time Profile

**Last checked against the code:** 2026-12-30

## In short

- You sign in with an Indian mobile number and a 6-digit code (OTP) sent by SMS. There is no password.
- The first time, the app asks for your **name and email**. A photo is optional. It does **not** ask for PAN.
- If you donated offline before using the app and the NGO recorded your phone number, signing in with that number connects you to those records.
- The code is valid for 10 minutes. Never share it with anyone, including BlueDot staff.

## 1. What the user sees

| Step | Screen | What happens |
|---|---|---|
| 1 | Splash (`/splash`) | Checks whether you are already signed in |
| 2 | Login (`/login`) | Enter a 10-digit number. `+91` is added for you. Links open the Terms and Privacy Policy |
| 3 | OTP (`/otp`) | Enter or paste 6 digits. It submits by itself after the last digit. Resend is available after 30 seconds |
| 4 | Complete profile (`/complete-profile`) | Shown only if your name is missing |
| 5 | Home (`/home`) | You are signed in |

## 2. How it works

1. The app asks Supabase Auth to send a code to the number.
2. Supabase creates the code and asks the BlueDot API to deliver it by SMS.
3. The user enters the code. Supabase checks it and returns a session.
4. The app loads the profile from `GET /api/v1/app/profile`. The API finds the person by **verified phone number**, or creates a new record.
5. The app records acceptance of the Terms and the Privacy Policy. See [12 Legal and privacy](12_legal_and_compliance.md).

SMS setup is described in the private [OTP guide](https://github.com/Thirdeyecreative/bluedot_apis/blob/main/Documentation/OTP_Implementation_Guide.md).

## 3. Endpoints

All need a signed-in user.

| Method | Endpoint | Purpose |
|---|---|---|
| `GET` | `/api/v1/app/profile` | Load the profile, creating it on first sign-in |
| `PUT` | `/api/v1/app/profile` | Change name, email, city or preferences |
| `POST` | `/api/v1/app/profile/avatar` | Upload a profile photo |
| `DELETE` | `/api/v1/app/profile` | Delete the account: personal details are anonymised and the sign-in identity is removed |

`PUT` refuses a changed PAN with error 409. PAN can be changed only through DigiLocker. See [14 80G receipts](14_section_80g_statutory_compliance.md).

## 4. For developers

| File | Role |
|---|---|
| `lib/features/auth/pages/` | Splash, login, OTP and complete-profile screens |
| `lib/features/auth/providers/auth_provider.dart` | Sign-in state |
| `lib/features/auth/data/auth_repository.dart` | Profile calls |
| `lib/features/auth/services/supabase_auth_service.dart` | Supabase calls |
| `lib/core/services/api_client.dart` | Adds the session to each request |

- `authStateProvider` restores the session at launch. If the session exists but the profile cannot load, the app signs out.
- `currentUserProvider` holds the current user. "Signed in" means this is not null; a Supabase session alone is not enough.
- `authNotifierProvider` runs `sendOtp`, `verifyOtp` and `updateProfile`.
- `ApiClient` refreshes a session that expires within 60 seconds. Requests made together share one refresh, because Supabase replaces the refresh token each time.
- Route rules are in [09 Navigation](09_navigation.md).
