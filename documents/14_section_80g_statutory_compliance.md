# 14. 80G Tax Receipts and Form 10BD

**Last checked against the code:** 2026-12-30

> This page explains what the BlueDot software does. Tax rules change, and only the NGO's chartered accountant can confirm what applies to a donor or a filing.

## In short

An 80G receipt helps an eligible donor claim an Indian income-tax deduction. BlueDot issues one only when **all** of these are true:

1. The donation was paid through Cashfree, or recorded by an admin as an offline donation.
2. The donor's PAN was **verified through DigiLocker** at checkout. A typed PAN is not accepted.
3. The amount is at least the minimum set by the NGO. It was **₹500** on 2026-12-30.
4. Receipts are switched on and the NGO's registration details are complete.

Without a verified PAN you can still donate, but no 80G receipt is issued.

## 1. For donors

1. Before donating, open Settings → PAN Management and verify with DigiLocker.
2. Donate. The receipt uses the name on your PAN.
3. Download it from Settings → 80G Tax Vault → **Download 80G PDF**.
4. After the financial year, the NGO files Form 10BD with the Income Tax Department. The official certificate for the donor is **Form 10BE**.

Changing your PAN later does not change earlier receipts.

## 2. For the finance team

| Task | Where in the admin panel |
|---|---|
| Enter legal name, address, NGO PAN, 80G number and approval date | Settings → NGO Details |
| Set the minimum, deduction rate, and switch receipts on | Settings → Tax Rules |
| View or download receipts | Finance → 80G Receipts |
| Generate a receipt | Finance (Super Admin) |
| Export Form 10BD | Finance → Export Form 10BD |
| Record the government acknowledgement number | Finance (Super Admin) |

**Each financial year** (April to March):

1. Export the Form 10BD CSV and have the NGO's accountant check it before filing.
2. File it on [incometax.gov.in](https://www.incometax.gov.in). The usual due date is 31 May after the financial year. Late filing can lead to fees and penalties.
3. Record the acknowledgement number against the receipts.

The export has 12 columns: serial number, receipt number, ID code, donor ID, section code, NGO registration number (URN), URN date, donor name, address, donation type, mode of receipt and amount. The address column currently contains only "India", so confirm with the accountant whether full donor addresses are needed.

Receipt numbers look like `BD/80G/2026-27/…`. Each receipt keeps the NGO details used on the day it was issued.

## 3. For developers

| Endpoint | Purpose |
|---|---|
| `POST /api/v1/app/profile/pan/verification/start` | Returns a Cashfree consent link |
| `POST /api/v1/app/profile/pan/verification/finish` | Checks the PAN document and saves the result |
| `GET /api/v1/app/donations/receipts/{number}/download` | Donor's own PDF |
| `GET /api/v1/admin/finance/export/form-10bd` | CSV export |
| `POST /api/v1/admin/finance/receipts/mark-10bd-filed` | Save the acknowledgement number |

- PAN results from the test environment never produce a real receipt.
- Never use a real PAN in code, tests, screenshots or documents.
- Receipt data is in `80g_receipts` and `donor_pan_verifications`.
