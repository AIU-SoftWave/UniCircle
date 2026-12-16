# Milestone B Evidence Snapshot — VPC, EC2 Provisioning & Network Isolation (`R1`–`R3`, `R8`)

- **Source:** Merged Issue [#21](https://github.com/AIU-SoftWave/UniCircle/issues/21) / PR [#37](https://github.com/AIU-SoftWave/UniCircle/pull/37) verification record [`../../M2_VPC_EC2_PROVISIONING.md`](../../M2_VPC_EC2_PROVISIONING.md)
- **Executor / Date:** `@Omaral-Mukhtar` · `2026-12-12T14:26:28Z` (live AWS Academy Learner Lab, `us-east-1` / `us-east-1a`)
- **Canonical Record:** [`../../M2_VPC_EC2_PROVISIONING.md`](../../M2_VPC_EC2_PROVISIONING.md)
- **Status:** **`Passed`** for live VPC/2-EC2 provisioning and core `T6` isolation probes (`T6-A2`, `T6-B1`, `T6-B3`); `T6-A1`, `T6-B2`, `T7-NET` remain `Pending` for Milestone C

> **Snapshot & Redaction Note:** Extracted from the merged canonical record. AWS resource IDs and private IPv4 addresses are normalized to placeholders (`<VPC_ID>`, `<PUBLIC_SUBNET_ID>`, `<EC2_DB_PRIVATE_IP>`, etc.) for this snapshot; CIDR ranges, route destinations, and timings are preserved as recorded. No credentials, public IPs, or account IDs appear. This snapshot is not a new live run by Issue #27.

---

## 1. Provisioning Summary (`[measured]`)

| Parameter | Recorded Result | Evidence Tag |
| :--- | :--- | :---: |
| Execution date (UTC) | `2026-12-12T14:26:28Z` | `[measured]` |
| Region / AZ | `us-east-1` / `us-east-1a` | `[measured]` |
| Deploy mode | `2-ec2` (public App EC2 + private DB EC2) | `[measured]` |
| AMI | Amazon Linux 2023 resolved dynamically via SSM (`<AL2023_AMI_ID>`) | `[measured]` |
| Custom VPC | `<VPC_ID>` (`10.0.0.0/16`) + `unicircle-igw` `<IGW_ID>` | `[measured]` |
| Public subnet | `<PUBLIC_SUBNET_ID>` (`10.0.1.0/24`), `MapPublicIpOnLaunch=true` | `[measured]` |
| Private subnet | `<PRIVATE_SUBNET_ID>` (`10.0.2.0/24`), `MapPublicIpOnLaunch=false` | `[measured]` |
| Route tables | `rtb-public` has local + `0.0.0.0/0 -> unicircle-igw`; `rtb-private` has local + S3 prefix-list route to `vpce-s3` ONLY (no IGW/NAT) | `[measured]` |
| S3 Gateway VPC Endpoint | `<VPCE_S3_ID>` (`com.amazonaws.us-east-1.s3`, Gateway) associated to `rtb-private` | `[measured]` |
| Security Groups | `unicircle-sg-app` (`Name=sg-app`): inbound `80/443` public, `22` only `<OPERATOR_IP>/32`; outbound `5432` + `22` to `sg-db`, `443`, DNS `53`, NTP `123`. `unicircle-sg-db` (`Name=sg-db`): inbound `5432` + `22` from `sg-app` ONLY; outbound S3 prefix list `443` + DNS `53`; zero `0.0.0.0/0` DB rules | `[measured]` |
| App EC2 | `unicircle-app-ec2` (`<APP_INSTANCE_ID>`, `t3.small`, IMDSv2 hop limit 2, `LabInstanceProfile`); cold boot `23s`, status-ok `176s` | `[measured]` |
| DB EC2 | `unicircle-db-ec2` (`<DB_INSTANCE_ID>`, `t3.micro`, private subnet, `PublicIpAddress: null`, `LabInstanceProfile`); cold boot `19s`, status-ok `172s` | `[measured]` |
| Cost guardrail audit | Active NAT Gateways: `[]`; allocated Elastic IPs: `[]` | `[measured]` |
| Post-run hygiene | Both EC2 instances stopped via `./infra/ec2/manage_instances.sh stop`; no NAT/EIPs created | `[measured]` |

---

## 2. Selected Redacted AWS CLI / Host Output (from Canonical Record)

### 2.1 Isolation from `rtb-private`

```json
[
  {
    "RouteTableId": "<PRIVATE_ROUTE_TABLE_ID>",
    "Routes": [
      { "DestinationCidrBlock": "10.0.0.0/16", "GatewayId": "local", "Origin": "CreateRouteTable", "State": "active" },
      { "DestinationPrefixListId": "pl-63a5400a", "GatewayId": "<VPCE_S3_ID>", "Origin": "CreateRoute", "State": "active" }
    ],
    "Tags": [
      { "Key": "Name", "Value": "rtb-private" },
      { "Key": "Project", "Value": "CSE363" }
    ]
  }
]
```

### 2.2 Security Group Highlight

```text
unicircle-sg-db:
  inbound tcp/5432  source = sg-app only (no IpRanges)
  inbound tcp/22    source = sg-app only (no IpRanges)
unicircle-sg-app:
  inbound tcp/80    source = 0.0.0.0/0
  inbound tcp/443   source = 0.0.0.0/0
  inbound tcp/22    source = <OPERATOR_IP>/32
  inbound tcp/5432  NONE
```

### 2.3 EC2 Metadata & Profile

```json
[
  {
    "InstanceId": "<DB_INSTANCE_ID>",
    "Name": "unicircle-db-ec2",
    "InstanceType": "t3.micro",
    "State": "running",
    "AZ": "us-east-1a",
    "SubnetId": "<PRIVATE_SUBNET_ID>",
    "PrivateIpAddress": "<EC2_DB_PRIVATE_IP>",
    "PublicIpAddress": null,
    "IamInstanceProfile": "arn:aws:iam::<REDACTED_ACCOUNT_ID>:instance-profile/LabInstanceProfile",
    "MetadataOptions": { "HttpTokens": "required", "HttpPutResponseHopLimit": 2, "HttpEndpoint": "enabled" },
    "SecurityGroups": [ { "GroupId": "<SG_DB_ID>", "GroupName": "unicircle-sg-db" } ]
  },
  {
    "InstanceId": "<APP_INSTANCE_ID>",
    "Name": "unicircle-app-ec2",
    "InstanceType": "t3.small",
    "State": "running",
    "AZ": "us-east-1a",
    "SubnetId": "<PUBLIC_SUBNET_ID>",
    "PrivateIpAddress": "<EC2_APP_PRIVATE_IP>",
    "PublicIpAddress": "<EC2_APP_PUBLIC_IP>",
    "IamInstanceProfile": "arn:aws:iam::<REDACTED_ACCOUNT_ID>:instance-profile/LabInstanceProfile",
    "MetadataOptions": { "HttpTokens": "required", "HttpPutResponseHopLimit": 2, "HttpEndpoint": "enabled" },
    "SecurityGroups": [ { "GroupId": "<SG_APP_ID>", "GroupName": "unicircle-sg-app" } ]
  }
]
```

---

## 3. `T6` Network Isolation & Bastion Probes (from Canonical Record §4)

### `T6-A2` — Allowed Path: Two-Hop Bastion SSH + Private Subnet Offline S3 Endpoint (`Pass`, `2026-12-12`)

```text
$ ssh -i "<PATH_TO_KEY.pem>" -o IdentitiesOnly=yes \
    -o ProxyCommand="ssh -i <PATH_TO_KEY.pem> -o IdentitiesOnly=yes -W %h:%p ec2-user@<EC2_APP_PUBLIC_IP>" \
    ec2-user@<EC2_DB_PRIVATE_IP> \
    'hostname && hostname -I && (curl -sI --max-time 5 https://aws.amazon.com || echo INTERNET_BLOCKED_AS_EXPECTED_NO_NAT) && curl -sI --max-time 5 https://s3.us-east-1.amazonaws.com | head -n 1'

ip-10-0-2-177.ec2.internal
<EC2_DB_PRIVATE_IP>
INTERNET_BLOCKED_AS_EXPECTED_NO_NAT
HTTP/1.1 405 Method Not Allowed
```

> Two-hop Bastion SSH succeeded without storing the `.pem` key on the bastion; direct public Internet egress from the private DB host timed out; S3 API responded through `vpce-s3` over the private route table.

### `T6-B1` — Blocked Path 1: External DB Port Probe & Zero Public DB IP (`Pass`, `2026-12-12`)

```text
$ nc -zv -w 5 <EC2_APP_PUBLIC_IP> 5432 || echo DB_PORT_BLOCKED_AS_EXPECTED_SG_APP
DB_PORT_BLOCKED_AS_EXPECTED_SG_APP
```

> `describe-instances` also confirmed `"PublicIpAddress": null` for `unicircle-db-ec2`; `sg-app` has no inbound DB port rule.

### `T6-B3` — Blocked Path 2: Direct Private DB SSH Unreachable & Public Internet Egress Blocked (`Pass`, `2026-12-12`)

```text
$ ssh -i "<PATH_TO_KEY.pem>" -o ConnectTimeout=5 ec2-user@<EC2_DB_PRIVATE_IP> || echo PRIVATE_DB_UNREACHABLE_AS_EXPECTED
PRIVATE_DB_UNREACHABLE_AS_EXPECTED

# Inside <EC2_DB_PRIVATE_IP> (via Bastion):
$ curl -sI --max-time 5 https://aws.amazon.com || echo INTERNET_BLOCKED_AS_EXPECTED_NO_NAT
INTERNET_BLOCKED_AS_EXPECTED_NO_NAT
```

### Pending Network Checks (Milestone C)

- `T6-A1` (public HTTPS `443/tcp` + live App-to-DB health path) — **Pending**, awaiting reverse proxy/HTTPS deployment.
- `T6-B2` (SSH from a secondary external IP outside `<OPERATOR_IP>/32` rejected) — **Pending** cross-IP probe in M3.
- `T7-NET` (final post-demo `./infra/teardown.sh` + cleanup audit) — **Pending** post-grading teardown.

---

## 4. Interpretation & Limitations

- **Measured (`[measured]`):** Custom VPC/subnets/routes/SGs/vpce-s3 provisioning is live and idempotent; DB host has no public IP and no Internet route; SG ingress to DB is SG-to-SG only; Bastion SSH and private S3 endpoint work; external DB probe and direct private SSH are rejected; zero NAT Gateways and zero allocated Elastic IPs.
- **Not claimed:** Public HTTPS ingress (`T6-A1`), secondary-IP SSH denial (`T6-B2`), and final teardown (`T7-NET`) are not claimed as complete here.
- **Learner Lab restriction shown:** Private DB host cannot reach the public Internet (`no NAT/IGW`) and must be provisioned offline (pre-staged checkout/image) or via `vpce-s3`; no custom IAM roles are used (`LabInstanceProfile` attached to both hosts).
