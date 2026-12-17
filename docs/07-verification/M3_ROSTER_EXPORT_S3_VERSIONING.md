# Milestone C Verification Record — Roster CSV Export to Versioned S3 (`#51`)

- **Owner / Executor:** `@AbooSalh` (Issue `#51`, attendee roster export; executed as a dispatched agent worker)
- **Date (UTC):** `2026-12-17T08:34Z` *(live AWS Academy Learner Lab `us-east-1` session, fresh-clone redeploy of `#64`)*
- **Environment:** organizer browser session (`organizer1@example.test`) on `https://<APP_DOMAIN>` + AWS CLI v2 against the private bucket
- **Related Record:** [`M3_ORGANIZER_BROWSER_WORKFLOW.md`](./M3_ORGANIZER_BROWSER_WORKFLOW.md) (`#52`, the UI steps that produced the export)
- **Redacted Evidence Captures:** [`evidence/m3/64/13-s3-list-object-versions.json`](./evidence/m3/64/13-s3-list-object-versions.json) · [`14-roster-export.csv`](./evidence/m3/64/14-roster-export.csv) · [`10-organizer-workflow.json`](./evidence/m3/64/10-organizer-workflow.json)
- **CSE363 Scope:** `R5` (S3 object storage, versioning, protected sharing via presigned URL), `R1` (user workflow), `R8` (observable operations)
- **Overall Status:** **`PASS`** — the exported CSV is a real S3 object with a `VersionId`, downloaded through the presigned URL (`HTTP 200`), and contains synthetic data only.

> **Redaction:** `<S3_BUCKET_NAME>`, `<APP_DOMAIN>` and `<EC2_APP_PUBLIC_IP>` replace the real values. The presigned download URL (query string) was never printed or committed. The activity UUID, export UUID, S3 key, `VersionId` and CSV row are non-sensitive synthetic test data and are kept verbatim.

---

## 1. Goal

Prove that the organizer **Export roster (CSV)** action:

1. writes the CSV to the private S3 bucket (not to the local disk / DB),
2. produces a versioned object (`VersionId` present because bucket versioning is enabled),
3. returns a short-lived presigned URL that actually downloads the file, and
4. contains synthetic attendee data only.

## 2. Steps Executed

1. `organizer1@example.test` created activity `10d6791a-783e-4421-9738-884ad48cea2c` through the UI and edited its capacity (`#52`).
2. `student1@example.test` registered for that activity in a second browser context (so the roster has a real attendee row).
3. In the organizer UI: **Export roster (CSV)** → success notice `Roster CSV ready` (1 attendee) → **Download CSV** link opened; the presigned GET returned `HTTP 200` and the body was saved.
4. On the workstation:

```bash
aws s3api list-object-versions \
  --bucket <S3_BUCKET_NAME> \
  --prefix activities/10d6791a-783e-4421-9738-884ad48cea2c/rosters/ \
  --query 'Versions[].{Key:Key,VersionId:VersionId,Size:Size,LastModified:LastModified}' \
  --output json
```

## 3. Result

**`list-object-versions` (`13-s3-list-object-versions.json`):**

| Key | VersionId | Size | LastModified |
| :--- | :--- | ---: | :--- |
| `activities/10d6791a-783e-4421-9738-884ad48cea2c/rosters/63635734-fb3c-4f11-9939-09cc916a4c81.csv` | `mu__KOGvIQdLqGLgbWDPWQTHsg4p2sor` | 150 B | `2026-12-17T08:34:11+00:00` |

**CSV content (`14-roster-export.csv`):**

```csv
registration_id,student_email,registered_at,status
807a170f-c6ef-459c-9829-441edc4bd71a,student1@example.test,2026-12-17T08:34:10.6055950Z,registered
```

**Synthetic-data check:** the header is `registration_id,student_email,registered_at,status`; the only row is the seeded synthetic student `student1@example.test` with a generated registration UUID and timestamp. No real names, e-mails or student records are present.

## 4. Observations

- The export prefix is **`activities/<activityId>/rosters/`** (not `exports/`): `RosterCsvBuilder.ObjectKey` includes a fresh UUID per export, so each export is a **new key** whose first version is `VersionId` #1. Re-uploading to the same key would add another version; a second export creates another object instead.
- The bucket is private with Block Public Access and SSE-S3 enabled (verified in `T4`); the only way to fetch the CSV is the short-lived presigned URL returned by the API, which is what the UI download used.
- The API also records the export (key + `VersionId`) in the `attachments` table, so the object and the UI download link are traceable to the same export.

## 5. Conclusion

`#51` is verified on the fresh redeploy: the roster CSV exists in S3 with a `VersionId`, downloads through the presigned URL, and contains only synthetic `@example.test` data.
