# 07. Action Hub: Drives, Volunteering, Sites and Donations

**Last checked against the code:** 2026-12-30

## In short

- **Campaigns** raise money for a cause. **Events (drives)** are activities you attend.
- You can join a drive as an **attendee** or a **volunteer**, not both.
- Check in at the venue by scanning the organiser's QR code (+10 XP). Check-in opens **30 minutes before** the start and closes when the event ends. You can check in without registering first.
- Qualifying volunteers get a certificate and extra XP at checkout.
- You can report a place that needs cleaning or planting under **Suggest a Site**.
- Anyone can donate. PAN is optional and matters only for an 80G tax receipt.

## 1. Joining a drive

| Step | Attendee | Volunteer |
|---|---|---|
| Register | RSVP, if there is space | Register, if volunteer slots are open |
| Switch role | Not possible while registered as a volunteer | Registering as a volunteer removes an existing RSVP |
| Cancel | Before check-in only | Before check-in only |
| Check in | Scan the venue QR (+10 XP) | Scan the venue QR (+10 XP) |
| Check out | Optional | Needed for the best certificate record, and required on GPS-verified drives |

The QR contains `bluedot://event/{event_id}/checkin?token={token}`. The server checks the token, the time and whether the event is cancelled.

## 2. GPS-verified drives

The organiser can require location checks. On these drives:

1. Allow precise location and check in at the venue.
2. While the drive is running, scan at least one new tree inside the venue area using **Scan a tree for this drive**.
3. Check out at the venue, at the latest one hour after the end time.

Mock locations and old or inaccurate GPS readings are refused. If that happens, go outdoors and try again. The app does not track you in the background.

## 3. Checkout points

If your attendance qualifies for a certificate, checkout gives **30 XP plus 20 XP per eligible hour**.

## 4. Volunteer certificates

| Kind of drive | You need |
|---|---|
| GPS-verified | Registered as a volunteer, verified check-in and checkout, at least 30 minutes during the drive, and one tree tagged on site |
| QR only | A check-in and at least 30 minutes. If you forgot to check out, the scheduled end time is used after the drive is over |

Certificates are listed under Profile → Certificates.

## 5. Suggest a site

1. Choose **Cleanup** or **Plantation**.
2. Set the location by GPS or search.
3. Add up to 5 photos (8 MB each) and a description.

You get 5 XP for sending it and 20 XP if it is approved. Limits: 5 suggestions waiting for review at a time, and no second report within 100 metres of an open one.

Sites the team publishes appear below the form as **Community Cleanup Sites**, with an option to show only those within 25 km. They never show the reporter's contact details.

## 6. Donations

| Rule | Value |
|---|---|
| Smallest and largest donation | ₹10 and ₹500,000 |
| Suggested amounts, campaigns | ₹800, ₹1,000 |
| Suggested amounts, events | ₹500, ₹1,000, ₹2,500, ₹5,000 |
| Points | 100 plus 1 for every ₹10 |
| Tree credits | One for every full ₹500, unless the team changes the tree cost |

The app loads these values from the server, so they can change without an app update. See [13 Payments](13_cashfree_payment_gateway.md) and [14 80G receipts](14_section_80g_statutory_compliance.md).

## 7. Endpoints

| Method | Endpoint | Sign-in | Purpose |
|---|---|---|---|
| `GET` | `/api/v1/app/events`, `/events/{id}` | Optional | List and detail. Signing in adds your own status |
| `POST` `DELETE` | `/api/v1/app/events/{id}/rsvp` | Yes | Join or leave as attendee |
| `POST` `DELETE` | `/api/v1/app/events/{id}/volunteer` | Yes | Join or leave as volunteer |
| `POST` | `/api/v1/app/events/checkin` | Yes | Check in with the QR token |
| `POST` | `/api/v1/app/events/checkout` | Yes | Check out |
| `POST` | `/api/v1/app/events/{id}/donate` | Yes | **Retired**, returns 410. Use `/donations/initiate` with `event_id` |
| `GET` `POST` | `/api/v1/app/suggestions` | Yes | List your suggestions or send one |
| `GET` | `/api/v1/app/suggestions/community` | Yes | Published sites (`lat`, `lng`, `radius_km`, `site_type`) |

## 8. For developers

- Screens: `lib/features/action_hub/pages/` (`action_hub_page`, `event_detail_page`, `campaign_detail_page`, `event_checkin_page`, `suggest_site_page`).
- State: `providers/action_provider.dart`. Requests: `data/action_repository.dart`.
- Location readings: `lib/core/services/foreground_location.dart`.
- Organiser setup is in the private [volunteer verification guide](https://github.com/Thirdeyecreative/bluedot_apis/blob/main/Documentation/Volunteer_Location_Verification_Plan.md).
