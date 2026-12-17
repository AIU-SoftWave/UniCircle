# Milestone C Verification Record — Organizer Browser Workflow (`#52`)

- **Owner / Executor:** `@AbooSalh` (Issue `#52`, SRS browser workflows; executed as a dispatched agent worker)
- **Date (UTC):** `2026-12-17T08:32Z – 2026-12-17T08:35Z` *(live AWS Academy Learner Lab `us-east-1` session, fresh-clone redeploy of `#64`)*
- **Environment:** headless Chromium from `mcr.microsoft.com/playwright/python:v1.49.0-noble`, driven by Playwright for Python `1.49.0`, against `https://<APP_DOMAIN>`
- **Related Record:** [`M3_FRESH_CLONE_REDEPLOY.md`](./M3_FRESH_CLONE_REDEPLOY.md) (deployment under test) · [`M3_ROSTER_EXPORT_S3_VERSIONING.md`](./M3_ROSTER_EXPORT_S3_VERSIONING.md) (`#51`, roster CSV in S3)
- **Redacted Evidence Captures:** [`evidence/m3/64/10-organizer-workflow.json`](./evidence/m3/64/10-organizer-workflow.json) · [`11-csp-upload-defect.txt`](./evidence/m3/64/11-csp-upload-defect.txt) · [`12-csp-fix-applied.txt`](./evidence/m3/64/12-csp-fix-applied.txt) · screenshots [`evidence/m3/64/shots/01`–`06`](./evidence/m3/64/shots/)
- **CSE363 Scope:** `R1` (public endpoint & real user workflow), `R5` (S3 presigned upload), `R6` (multi-container cooperation), `R7`/`R8` (repeatable operations)
- **Overall Status:** **`PASS`** after one defect was found and fixed — all six organizer steps completed in a real browser with a screenshot each.

> **Redaction:** `<APP_DOMAIN>` and `<EC2_APP_PUBLIC_IP>` replace the real hostname and address. Screenshots were reviewed: they contain no domain, IPv4 address, token, cookie, password or presigned query string. Synthetic accounts (`organizer1@example.test`, `student1@example.test`) and synthetic activity data only.

---

## 1. Goal & Technique

**Goal (`#52`):** run the organizer half of the two SRS workflows in a real browser (the student half was captured earlier in `T1`), with one screenshot per step:

1. log in as `organizer1@example.test`
2. create an activity
3. edit its capacity
4. upload a poster through the UI
5. export the roster through the UI and download the CSV
6. archive the activity

**Technique (same as [`M3_T1_REACHABILITY.md`](./M3_T1_REACHABILITY.md)):** the containerized Chromium is launched with

```text
--host-resolver-rules="MAP <APP_DOMAIN> <EC2_APP_PUBLIC_IP>"
```

so the fresh-clone hostname resolves to the new EC2 public IPv4 without touching any DNS or `/etc/hosts`. The real Let's Encrypt certificate validates normally.

**Environment note:** the `mcr.microsoft.com/playwright/python:v1.49.0-noble` image on this machine ships the browsers but not the `playwright` Python package; the workflow container ran `pip install playwright==1.49.0` (matching the image's Chromium build `1148`) first. This is an environment quirk, not a README gap.

**Extra step for a meaningful roster:** `student1@example.test` registered for the created activity in a second browser context before the export, so the CSV contains one real attendee row instead of only the header.

---

## 2. Step Results

| # | Step (UI) | Action | Observed result | Screenshot |
| :---: | :--- | :--- | :--- | :--- |
| 1 | Sign in as organizer | `/login` → email + password → **Sign in** | redirected to `/activities`, session as `organizer1@example.test` / `Organizer` | [`01_organizer_signed_in.png`](./evidence/m3/64/shots/01_organizer_signed_in.png) |
| 2 | Create activity | Organizer Studio → **+ Create Activity** → family preselected → title `Synthetic M3 Fresh-Clone Workshop`, 2027-02-10 10:00–12:00, venue `AIU Campus Hall B`, capacity `40` → **Create & Publish Activity** | created and redirected to `/organizer/activities/<id>`; `Status: published` | [`02_activity_created.png`](./evidence/m3/64/shots/02_activity_created.png) |
| 3 | Edit capacity | Seat Capacity `40` → `55` → **Save Changes** | `Saved` / `Activity updated.`; capacity meter shows `0 / 55 seats taken` | [`03_capacity_edited.png`](./evidence/m3/64/shots/03_capacity_edited.png) |
| 4 | Upload poster | file input `poster.png` (synthetic 480×270 PNG) → **Upload poster** | `poster uploaded`, attachment listed (S3 version confirmed via `HeadObject`) — **after** fixing the CSP defect below | [`04_poster_uploaded.png`](./evidence/m3/64/shots/04_poster_uploaded.png) |
| 5 | Export roster | **Export roster (CSV)** → **Download CSV** | `Roster CSV ready` (1 attendee); presigned download `HTTP 200`; CSV saved (see `#51` record) | [`05_roster_exported.png`](./evidence/m3/64/shots/05_roster_exported.png) |
| 6 | Archive activity | **Archive Activity** | `Activity archived`; activity hidden from students, archive button disabled | [`06_activity_archived.png`](./evidence/m3/64/shots/06_activity_archived.png) |

**Workflow script result (`10-organizer-workflow.json`):**

```json
{
  "steps": [
    "01_organizer_signed_in.png",
    "02_activity_created.png",
    "03_capacity_edited.png",
    "04_poster_uploaded.png",
    "05_roster_exported.png",
    "06_activity_archived.png"
  ],
  "activity_id": "<ACTIVITY_ID>",
  "student_registered": true,
  "roster_status": 200
}
```

*(the activity UUID is a non-sensitive test identifier; it is kept verbatim in the evidence JSON)*

---

## 3. Defect Found and Fixed During This Workflow

**D1 — invalid CSP source blocked the S3 poster upload.** On the first run, step 4 showed `Failed to fetch`. Chromium's console reported that `https://*.s3.*.amazonaws.com` is an **invalid** CSP source (a `*` is only legal as the leftmost host label) and therefore refused the connection to the regional S3 endpoint `https://<S3_BUCKET_NAME>.s3.us-east-1.amazonaws.com/` (`11-csp-upload-defect.txt`).

- **Root cause:** `infra/caddy/Caddyfile` listed a middle wildcard in `img-src`, `connect-src` and `form-action`; `https://*.s3.amazonaws.com` does not cover the regional virtual-hosted endpoint.
- **Fix:** replace it with `https://*.s3.us-east-1.amazonaws.com https://*.s3.us-west-2.amazonaws.com` (both Learner Lab regions).
- **Verification:** the proxy was rebuilt on the app host and the workflow reran from scratch (`01`–`06` all captured, `roster_status: 200`). The fix is included in this PR.

---

## 4. Conclusion

The organizer workflow passes end-to-end in a real browser on the freshly redeployed stack: activity creation, capacity edit, poster upload (presigned POST + `HeadObject` confirm), roster CSV export/download, and archive. The run also proved the value of the browser-level check: the CSP defect was invisible to API/`curl` tests but broke the upload in Chromium.
