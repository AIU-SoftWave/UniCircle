# Milestone C Verification Record — T4: Storage Protection (`R5` — S3 Versioning, Block Public Access & Presigned Access)

- **Owner / Executor:** `@AbooSalh` (Issue `#57`, Milestone C live verification)
- **Date (UTC):** `2026-12-17T07:00Z – 2026-12-17T07:16Z` *(live AWS Academy Learner Lab `us-east-1` / `us-east-1a` session)*
- **Linked Architecture & Infra Docs:** [`STORAGE.md`](../03-architecture/STORAGE.md) · [`ADR-002`](../04-adr/ADR-002-storage-ebs-vs-s3.md) · [`SRS.md`](../02-srs/SRS.md) · [`M3_FINAL_DEPLOYMENT.md`](./M3_FINAL_DEPLOYMENT.md) (`#55`)
- **Application Code Verified:** [`AttachmentEndpoints.cs`](../../src/api/UniCircle.Api/Attachments/AttachmentEndpoints.cs) · [`AttachmentValidation.cs`](../../src/api/UniCircle.Api/Attachments/AttachmentValidation.cs) · [`AttachmentContracts.cs`](../../src/api/UniCircle.Api/Attachments/AttachmentContracts.cs)
- **Redacted Evidence Captures:**
  - [`evidence/m3/57/01-upload-confirm-versions.txt`](./evidence/m3/57/01-upload-confirm-versions.txt)
  - [`evidence/m3/57/02-presigned-get-and-direct-denied.txt`](./evidence/m3/57/02-presigned-get-and-direct-denied.txt)
  - [`evidence/m3/57/03-bucket-security-config.txt`](./evidence/m3/57/03-bucket-security-config.txt)
  - [`evidence/m3/57/04-unauthorized-access-checks.txt`](./evidence/m3/57/04-unauthorized-access-checks.txt)
- **CSE363 Scope:** `R5` (S3: private versioned object storage, SSE-S3 encryption, Block Public Access ON, presigned URL access via `LabInstanceProfile`) · Mandatory Verification Test **`T4`**
- **Overall Status:** **`PASS`**

> **DNS & Clock Note:** During this session, the workstation's WSL local stub resolver retained a negative cache entry for `<APP_DOMAIN>`, so workstation `curl` calls used `--resolve <APP_DOMAIN>:443:<EC2_APP_PUBLIC_IP>` (public DNS-over-HTTPS already resolved `<APP_DOMAIN>` to `<EC2_APP_PUBLIC_IP>`, as documented in `M3_FINAL_DEPLOYMENT.md`). Additionally, the EC2/S3 UTC clock was ~70 seconds behind the workstation clock; both timestamps are recorded verbatim in the evidence files.
>
> **Security & Redaction Audit (`PASS`):** `<APP_DOMAIN>`, `<S3_BUCKET>`, `<EC2_APP_PUBLIC_IP>`, `<EC2_DB_PRIVATE_IP>`, `<AWS_ACCOUNT_ID>`, cookies, CSRF tokens, passwords, and all presigned URL query parameters (`X-Amz-Signature`, `X-Amz-Credential`, `X-Amz-Security-Token`) are redacted. Only synthetic test users (`organizer1@example.test`, `organizer2@example.test`, `student1@example.test`) and synthetic PDFs were used.

---

## 1. Summary of `[measured]` T4 Checks

| Check ID | Scope | What Was Verified | Observed Outcome (`[measured]`) | Status | Evidence Ref |
| :---: | :---: | :--- | :--- | :---: | :--- |
| **`T4-1`** | `R5` | Organizer uploads synthetic rulebook PDF v1 & v2 via presigned POST + API confirm | Both uploads returned S3 `HTTP 204` and API confirm `HTTP 200` on deterministic key `activities/dc22f322-6d62-47c0-82cb-4d5fecc7164f/rulebooks/rulebook.pdf` | **`PASS`** | [`01-upload-confirm-versions.txt`](./evidence/m3/57/01-upload-confirm-versions.txt) |
| **`T4-2`** | `R5` | S3 `list-object-versions` and DB/API `s3_version_id` tracking | S3 lists 2 versions (`mPtPJhL8qV3LH345P5Xl..issVENU5Ix` `IsLatest:true` 642 B; `FQ.TRTX3HJeipW1KjvseEaMUfTICvWpM` `IsLatest:false` 630 B); API list returns v2 and PostgreSQL `attachments` records both `s3_version_id` rows | **`PASS`** | [`01-upload-confirm-versions.txt`](./evidence/m3/57/01-upload-confirm-versions.txt) |
| **`T4-3`** | `R5` | Presigned GET works within 15-minute lifetime (`AttachmentRules.DownloadUrlLifetime`) | Immediate `curl` at `2026-12-17T07:00:10Z` returned `HTTP 200` (642 B); SHA-256 `2f317e8a5e79ef0c3c260f89e2cde3acd72fc6131f2839e1e34a370f00aeaac3` matches `rulebook_v2.pdf` | **`PASS`** | [`02-presigned-get-and-direct-denied.txt`](./evidence/m3/57/02-presigned-get-and-direct-denied.txt) |
| **`T4-4`** | `R5` | Presigned GET fails after 15-minute expiry | Re-requesting the exact same URL at `2026-12-17T07:16:17Z` (S3 `ServerTime` `07:15:07Z`, past `Expires` `07:13:59Z`) returned `HTTP 403 Forbidden` (`<Code>AccessDenied</Code>`, `<Message>Request has expired</Message>`, `<X-Amz-Expires>900</X-Amz-Expires>`) | **`PASS`** | [`02-presigned-get-and-direct-denied.txt`](./evidence/m3/57/02-presigned-get-and-direct-denied.txt) |
| **`T4-5`** | `R5` | Direct unsigned S3 URL denied | `GET https://<S3_BUCKET>.s3.amazonaws.com/activities/.../rulebook.pdf` returned `HTTP 403 Forbidden` (`<Code>AccessDenied</Code>`) | **`PASS`** | [`02-presigned-get-and-direct-denied.txt`](./evidence/m3/57/02-presigned-get-and-direct-denied.txt) |
| **`T4-6`** | `R5` | Bucket security posture (`aws s3api`) | Block Public Access: all 4 flags `true`; Versioning: `Enabled`; Encryption: `AES256` (`BucketKeyEnabled: true`); Ownership: `BucketOwnerEnforced`; CORS: `https://<APP_DOMAIN>` (`GET`, `POST`) | **`PASS`** | [`03-bucket-security-config.txt`](./evidence/m3/57/03-bucket-security-config.txt) |
| **`T4-7`** | `R5` | Application authorization on attachment endpoints | `student1` upload-url → `HTTP 403` (`FORBIDDEN`); `organizer2` upload-url on `organizer1`'s activity → `HTTP 403` (`NOT_FAMILY_ORGANIZER`); `student1` download-url on non-published (`archived`) activity → `HTTP 404` (`NOT_FOUND`) | **`PASS`** | [`04-unauthorized-access-checks.txt`](./evidence/m3/57/04-unauthorized-access-checks.txt) |

---

## 2. Individual Test Record (`TEST_RECORD_TEMPLATE.md` §2 Format)

### Test Record: `T4 — Storage Protection (S3 Versioning, Block Public Access & Presigned URLs)`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R5` / `T4`: UniCircle stores activity rulebooks in a private, versioned, SSE-encrypted S3 bucket with Block Public Access enabled; replacing a rulebook preserves prior S3 object versions (`IsLatest: false`); downloads work via short-lived (15-minute) presigned GET URLs issued through `LabInstanceProfile` and fail with `403` after expiry; direct unsigned S3 URLs are denied with `403 AccessDenied`; and unauthorized app users cannot mint upload or non-published download URLs. |
| **Input / Steps** | 1. Log in as `organizer1@example.test` (`POST /api/auth/login`), select `Synthetic Cultural Club`, and create a published synthetic activity (`dc22f322-6d62-47c0-82cb-4d5fecc7164f`).<br>2. Generate two distinct synthetic PDFs (`rulebook_v1.pdf`, 630 B; `rulebook_v2.pdf`, 642 B). For each, request a presigned POST (`POST /api/activities/{id}/attachments/upload-url`), upload via multipart `curl -F` to S3, and confirm via `POST /api/activities/{id}/attachments/{attachmentId}/confirm`.<br>3. Inspect S3 versions via `aws s3api list-object-versions --bucket <S3_BUCKET> --prefix activities/.../rulebook.pdf`, list attachments via `GET /api/activities/{id}/attachments`, and run a read-only `psql` query on `unicircle-db-1` (`SELECT ... FROM attachments WHERE activity_id = ...`).<br>4. Request a presigned GET URL (`GET /api/activities/{id}/attachments/{v2Id}/download-url`), immediately `curl` it and verify SHA-256 against `rulebook_v2.pdf`, wait >15 minutes past `expires_at`, and `curl` the exact same URL again.<br>5. Request the direct unsigned S3 URL (`https://<S3_BUCKET>.s3.amazonaws.com/<key>`).<br>6. Audit bucket settings via `aws s3api get-public-access-block`, `get-bucket-versioning`, `get-bucket-encryption`, `get-bucket-ownership-controls`, and `get-bucket-cors`.<br>7. Run negative authorization checks as `student1@example.test` (upload-url on published activity; download-url on archived/non-published activity) and `organizer2@example.test` (upload-url on `organizer1`'s activity). |
| **Expected Output** | - Presigned POST uploads return `204`; API confirmations return `200` with distinct `s3_version_id` values.<br>- `list-object-versions` shows ≥2 versions for the same key (v2 `IsLatest: true`, v1 `IsLatest: false`), matching the `s3_version_id` values recorded by the app/DB.<br>- Presigned GET returns `200` with matching v2 SHA-256 within 15 minutes, and `403` (`Request has expired`) after 15 minutes.<br>- Direct unsigned S3 URL returns `403 AccessDenied`.<br>- Block Public Access has all 4 flags `true`, Versioning `Enabled`, SSE `AES256`, Ownership `BucketOwnerEnforced`, CORS scoped to `https://<APP_DOMAIN>`.<br>- Unauthorized upload-url requests return `403`; non-published activity download-url returns `404`. |
| **Actual Result** | `[measured]` All 7 checks passed. Both synthetic PDFs uploaded cleanly (`HTTP 204` to S3, `HTTP 200` on API confirm) to `activities/dc22f322-6d62-47c0-82cb-4d5fecc7164f/rulebooks/rulebook.pdf`. `list-object-versions` returned 2 versions (`mPtPJhL8qV3LH345P5Xl..issVENU5Ix` `IsLatest: true` 642 B and `FQ.TRTX3HJeipW1KjvseEaMUfTICvWpM` `IsLatest: false` 630 B), matching both PostgreSQL `attachments` rows and the API's active attachment response. Immediate presigned GET returned `HTTP 200` with exact SHA-256 match (`2f317e8a...0aeaac3`); re-requesting the exact same URL after >15 minutes (`2026-12-17T07:16:17Z`, S3 `ServerTime` `07:15:07Z` > `Expires` `07:13:59Z`) returned `HTTP 403 Forbidden` (`Request has expired`). Direct unsigned URL returned `HTTP 403 Forbidden` (`AccessDenied`). Bucket audit confirmed all 4 Block Public Access flags `true`, `Status: Enabled`, `AES256` with `BucketKeyEnabled: true`, `BucketOwnerEnforced`, and CORS restricted to `https://<APP_DOMAIN>`. Negative auth checks returned `403` (`student1` upload), `403` (`organizer2` cross-family upload), and `404` (`student1` non-published activity download). |
| **Pass / Fail** | **`PASS`** |
| **Date** | `2026-12-17` |
| **Evidence Ref** | [`evidence/m3/57/01-upload-confirm-versions.txt`](./evidence/m3/57/01-upload-confirm-versions.txt), [`02-presigned-get-and-direct-denied.txt`](./evidence/m3/57/02-presigned-get-and-direct-denied.txt), [`03-bucket-security-config.txt`](./evidence/m3/57/03-bucket-security-config.txt), [`04-unauthorized-access-checks.txt`](./evidence/m3/57/04-unauthorized-access-checks.txt) |

#### Redacted Command / Output Snippet

```text
# S3 version history (same deterministic key, 2 versions preserved)
$ aws s3api list-object-versions --region us-east-1 --bucket <S3_BUCKET> \
    --prefix "activities/dc22f322-6d62-47c0-82cb-4d5fecc7164f/rulebooks/rulebook.pdf"
{
    "Versions": [
        {
            "Key": "activities/dc22f322-6d62-47c0-82cb-4d5fecc7164f/rulebooks/rulebook.pdf",
            "VersionId": "mPtPJhL8qV3LH345P5Xl..issVENU5Ix",
            "IsLatest": true,
            "Size": 642
        },
        {
            "Key": "activities/dc22f322-6d62-47c0-82cb-4d5fecc7164f/rulebooks/rulebook.pdf",
            "VersionId": "FQ.TRTX3HJeipW1KjvseEaMUfTICvWpM",
            "IsLatest": false,
            "Size": 630
        }
    ]
}

# Direct unsigned URL -> 403 AccessDenied
$ curl -sS -i "https://<S3_BUCKET>.s3.amazonaws.com/activities/dc22f322-6d62-47c0-82cb-4d5fecc7164f/rulebooks/rulebook.pdf"
HTTP/1.1 403 Forbidden
<Error><Code>AccessDenied</Code><Message>Access Denied</Message>...</Error>
```

---

## 3. Why S3 for Objects vs EBS for Database Data (`ADR-002`)

Per [`ADR-002`](../04-adr/ADR-002-storage-ebs-vs-s3.md), UniCircle intentionally splits persistence between **Amazon EBS** (for PostgreSQL) and **Amazon S3** (for binary attachments such as rulebooks, posters, CVs, and CSV exports):

1. **Access Pattern & POSIX Semantics:** PostgreSQL requires low-latency, random-access block storage with POSIX file locking and `fsync` durability (`ext4` mounted at `/mnt/db-data` on `unicircle-db-ec2`). Amazon S3 is an HTTP object store—it does not provide POSIX random block writes and cannot safely host live relational database files.
2. **Native Object Versioning & Controlled Sharing (`R5` / `T4`):** S3 provides native per-object versioning (`VersionId` history on a deterministic key without manual filename suffixes on disk), server-side encryption (`AES256`), Block Public Access, and short-lived **presigned POST/GET URLs** signed via `LabInstanceProfile` (zero static AWS keys). Offloading binary transfers directly between the browser and S3 also keeps large file I/O off the `t3.small` App EC2 host and out of the 10 GiB database EBS volume.
3. **AZ-Local Block Recovery vs Regional Object Durability (`R4` / `T5`):** EBS volumes are Availability Zone-local (`us-east-1a`) and pair cleanly with point-in-time EBS snapshots for database disaster recovery (`T5`). S3 objects are redundantly stored across multiple AZs within `us-east-1` and scale independently of the fixed EBS volume size, keeping Learner Lab costs minimal (`[estimated]` well within the project budget).

---

## 4. Acceptance Criteria → Evidence Map (Issue `#57`)

| # | Acceptance Criterion (`#57`) | Recorded Evidence | Status |
| :-: | :--- | :--- | :---: |
| 1 | **T4 record complete and redacted** | `T4-1`–`T4-7`: v1/v2 upload + confirm, `list-object-versions` with `IsLatest: false` prior version, DB/API `s3_version_id`, presigned GET valid (`200`) + expired (`403`), direct URL denied (`403`), unauthorized app checks (`403`/`404`), and S3 vs EBS rationale referencing `ADR-002` | **`PASS`** |
| 2 | **Block Public Access status captured** | `T4-6` (`03-bucket-security-config.txt`): `get-public-access-block` shows all 4 flags `true`, alongside `Versioning: Enabled`, `AES256`, `BucketOwnerEnforced`, and origin-scoped CORS | **`PASS`** |

---

## 5. Pre-Commit Redaction Checklist

- [x] `<APP_DOMAIN>`, `<S3_BUCKET>`, `<EC2_APP_PUBLIC_IP>`, `<EC2_DB_PRIVATE_IP>`, and `<AWS_ACCOUNT_ID>` replaced with placeholders
- [x] Zero cookies, CSRF tokens, passwords, AWS access keys, session tokens, or presigned URL query signatures (`X-Amz-Signature`, `X-Amz-Credential`, `X-Amz-Security-Token`)
- [x] Only synthetic users (`*@example.test`) and synthetic PDFs used
- [x] Pre-commit grep check for real domain, `state.env` IPs, and 12-digit numbers returned 0 matches
