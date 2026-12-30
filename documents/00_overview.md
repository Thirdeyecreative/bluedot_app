# BlueDot App: Start Here

**Last checked against the code:** 2026-12-30 (app version 1.0.0+3)

BlueDot is a mobile app that helps people look after nature. With it you can identify trees with your camera, see trees on a map, join plantation drives, donate, and earn points and certificates.

This folder explains every part of the app. **Each page opens with an "In short" section in plain language.** The technical detail comes after it, so stop reading wherever you like.

---

## 1. Which page do I need?

| Page | What it explains | Useful for |
|---|---|---|
| [01 Sign-in](01_auth.md) | Phone number, OTP and first-time profile | Everyone |
| [02 Home](02_home.md) | What each part of the Home screen shows | Everyone |
| [03 Green Lens scanner](03_scanner_green_lens.md) | How tree scanning works and what earns points | Everyone |
| [04 Eco Garden map](04_eco_garden_map.md) | The tree map and its privacy rules | Everyone |
| [05 Profile and settings](05_profile.md) | Points, levels, badges, certificates, tax vault, settings | Everyone |
| [06 Leaderboard](06_leaderboard.md) | How rankings work | Everyone |
| [07 Action Hub](07_action_hub_events.md) | Drives, volunteering, check-in, site suggestions, donations | Everyone |
| [08 Tree directory](08_directory.md) | The tree encyclopedia | Everyone |
| [09 Navigation](09_navigation.md) | Every screen and its address inside the app | Designers, testers, developers |
| [10 Tree data](10_database_schema_trees.md) | How trees and species are stored | Developers |
| [11 App structure](11_app_architecture_and_directory.md) | Folders, libraries, environments | Developers |
| [12 Legal and privacy](12_legal_and_compliance.md) | Terms, consent, data requests | Everyone |
| [13 Payments](13_cashfree_payment_gateway.md) | How a donation is paid and confirmed | Finance, support, developers |
| [14 80G receipts](14_section_80g_statutory_compliance.md) | Tax receipts and Form 10BD | Finance, donors |
| [15 Donation alerts](15_transactional_donation_alerts.md) | Push, SMS and email after a donation | Support, developers |

## 2. Points at a glance

| Action | Points (XP) |
|---|---|
| Tag a tree whose species is already in the directory | 50 |
| Tag a tree whose species is new to the directory | 25 |
| Scan a tree that is already tagged at that spot (within 8 m) | 0 |
| Check in at an event | 10 |
| Check out as a volunteer who qualifies for a certificate | 30, plus 20 per eligible hour |
| Suggest a site | 5, plus 20 if it is approved |
| Donate | 100, plus 1 for every ₹10 |

## 3. Words used in these pages

| Word | Meaning |
|---|---|
| **XP / impact points** | Points earned for actions in the app |
| **Tag** | A tree you scanned that was saved on the map |
| **Species** | A kind of tree, for example Neem |
| **Drive** | A plantation or clean-up event |
| **OTP** | The one-time code sent by SMS when you sign in |
| **80G receipt** | A receipt an eligible donor can use for an Indian income-tax deduction |
| **PAN** | Indian tax identity number, needed only for an 80G receipt |
| **API / server** | The BlueDot computer system the app talks to |
| **Endpoint** | One address on the server, such as `/api/v1/app/events` |
| **Provider** | A piece of app code that holds data for screens (Riverpod) |

## 4. Rules for editing these pages

- **This repository is public.** Never add passwords, keys, tokens, test codes, real donor details, server project names or known security weaknesses.
- Server, deployment and security documents live in the private API repository: [API documentation](https://github.com/Thirdeyecreative/bluedot_apis/blob/main/Documentation/README.md). You need access to that repository, otherwise GitHub shows "404".
- Link to files inside this repository with relative links. Link to other repositories with full `https://github.com/...` addresses. Never use `file:///C:/...` links, because they open only on one computer.
- Change the "Last checked" date only after comparing the page with the code.
