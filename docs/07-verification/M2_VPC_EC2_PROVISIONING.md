# Milestone B Verification Record — VPC, EC2 Provisioning & `T6` Network Isolation

- **Owner / Executor:** `@Omaral-Mukhtar` (Role 2: AWS Compute & Networking)
- **Linked Architecture Spec:** [`docs/03-architecture/VPC_NETWORKING.md`](../03-architecture/VPC_NETWORKING.md)
- **Automation Scripts:** [`infra/README.md`](../../infra/README.md) (`provision_vpc.sh`, `provision_ec2.sh`, `manage_instances.sh`, `verify_milestone_b.sh`, `teardown.sh`)
- **CSE363 Scope:** Core `R1` (EC2 Compute), `R2` (Custom VPC & Network Isolation), `R3` (Least-Privilege Security Groups), `R8`/`T7` (Teardown & Credit Hygiene) · Verification: `T1`, `T6`, `T7`
- **Overall Status:** **`Passed`** *(Milestone B live VPC + 2-EC2 Bonus provisioning, S3 Gateway VPC Endpoint, Bastion SSH, and core `T6` isolation probes verified on `2026-12-12`; app-layer `T6-A1`, secondary-IP `T6-B2`, and final post-demo `T7-NET` teardown remain tracked for M2/M3 app integration)*

> **Credit Hygiene Note:** Immediately after capturing the verified Milestone B evidence below, both EC2 instances (`i-098f2d50376989004` and `i-00987a0867cf5f129`) were stopped cleanly via `./infra/ec2/manage_instances.sh stop` to conserve AWS Academy Learner Lab credits.
>
> **Security & Redaction Audit:** All 12-digit AWS Account IDs (`<REDACTED_ACCOUNT_ID>`), operator public IPv4 (`<OPERATOR_IP>/32`), and the ephemeral EC2 public IPv4 (`<EC2_APP_PUBLIC_IP>`) are redacted. Zero AWS keys, session tokens, passwords, or `.pem` key contents appear in this document.

---

## 1. Provisioning Summary & `[measured]` Boot-Time Metrics

Real observed results from `./infra/vpc/provision_vpc.sh` and `./infra/ec2/provision_ec2.sh` in live AWS Academy Learner Lab:

| Metric / Parameter | Recorded Value | Evidence Tag | Notes |
| :--- | :--- | :---: | :--- |
| **Execution Date (UTC)** | `2026-12-12T14:26:28Z` | `[measured]` | Live AWS Academy Learner Lab session |
| **AWS Region / AZ** | `us-east-1` / `us-east-1a` | `[measured]` | Confirmed via `describe-subnets` & `describe-instances` |
| **Deploy Mode** | `2-ec2` *(Bonus Topology)* | `[measured]` | Public App EC2 + Private DB EC2 (zero public DB IP) |
| **Resolved AL2023 AMI ID** | `ami-077b05da33b42e8ba` | `[measured]` | Resolved dynamically via SSM `/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64` |
| **Custom VPC / IGW** | `vpc-09ccda35131f04148` (`10.0.0.0/16`) · `igw-0374de3263f5bdc14` | `[measured]` | Tagged `Project=CSE363`, `ManagedBy=cli` |
| **Subnets (`us-east-1a`)** | Public: `subnet-0347009ca0d6620a5` (`10.0.1.0/24`)<br>Private: `subnet-0db3fbfccb63a93f5` (`10.0.2.0/24`) | `[measured]` | Public `MapPublicIpOnLaunch=true`; Private `MapPublicIpOnLaunch=false` |
| **Route Tables & S3 VPCE** | `rtb-08a932c15099277a6` (`rtb-public`) · `rtb-0f47baf65b5bad907` (`rtb-private`) · `vpce-021eea1a23c581fdf` (`$0/hr`) | `[measured]` | `rtb-private` has local + `pl-63a5400a -> vpce-s3` ONLY (no IGW/NAT) |
| **Security Groups** | `sg-026d4cdb0a5d7898f` (`unicircle-sg-app`, `Name=sg-app`)<br>`sg-018c61114af9a0a59` (`unicircle-sg-db`, `Name=sg-db`) | `[measured]` | Explicit least-privilege egress; SG-to-SG DB isolation |
| **`unicircle-app-ec2` Cold Boot (`instance-running`)** | `23s` | `[measured]` | `i-098f2d50376989004` (`t3.small`, `10.0.1.237`, IMDSv2 hop=2, `LabInstanceProfile`) |
| **`unicircle-app-ec2` Ready (`instance-status-ok`)** | `176s` | `[measured]` | 2/2 status checks passed |
| **`unicircle-db-ec2` Cold Boot (`instance-running`)** | `19s` | `[measured]` | `i-00987a0867cf5f129` (`t3.micro`, `10.0.2.177`, `PublicIpAddress: null`) |
| **`unicircle-db-ec2` Ready (`instance-status-ok`)** | `172s` | `[measured]` | 2/2 status checks passed |
| **Post-Verification Credit Hygiene** | Both instances stopped via `./infra/ec2/manage_instances.sh stop` | `[measured]` | Ephemeral public IPv4 released; zero NAT GW / zero EIPs |

---

## 2. Redacted AWS CLI Infrastructure Snapshot (`verify_milestone_b.sh`)

- **Captured At (UTC):** `2026-12-12T14:26:28Z`
- **AWS Region:** `us-east-1` · **Project Tag:** `Project=CSE363` · **Deploy Mode:** `2-ec2`

### 2.1 Custom VPC (`unicircle-vpc`)

```bash
aws ec2 describe-vpcs --region "$AWS_REGION" --filters Name=tag:Project,Values=CSE363 --output json
```

```json
[
    {
        "VpcId": "vpc-09ccda35131f04148",
        "CidrBlock": "10.0.0.0/16",
        "State": "available",
        "Tags": [
            { "Key": "Role", "Value": "vpc" },
            { "Key": "ManagedBy", "Value": "cli" },
            { "Key": "Project", "Value": "CSE363" },
            { "Key": "Name", "Value": "unicircle-vpc" }
        ]
    }
]
```

### 2.2 Public & Private Subnets

```bash
aws ec2 describe-subnets --region "$AWS_REGION" --filters Name=tag:Project,Values=CSE363 --output json
```

```json
[
    {
        "SubnetId": "subnet-0347009ca0d6620a5",
        "CidrBlock": "10.0.1.0/24",
        "AZ": "us-east-1a",
        "MapPublicIpOnLaunch": true,
        "Tags": [
            { "Key": "Name", "Value": "unicircle-public-subnet" },
            { "Key": "Project", "Value": "CSE363" },
            { "Key": "Role", "Value": "network" },
            { "Key": "ManagedBy", "Value": "cli" }
        ]
    },
    {
        "SubnetId": "subnet-0db3fbfccb63a93f5",
        "CidrBlock": "10.0.2.0/24",
        "AZ": "us-east-1a",
        "MapPublicIpOnLaunch": false,
        "Tags": [
            { "Key": "Role", "Value": "network" },
            { "Key": "Project", "Value": "CSE363" },
            { "Key": "Name", "Value": "unicircle-private-subnet" },
            { "Key": "ManagedBy", "Value": "cli" }
        ]
    }
]
```

### 2.3 Explicit Route Tables (`rtb-public` & `rtb-private`)

```bash
aws ec2 describe-route-tables --region "$AWS_REGION" --filters Name=tag:Project,Values=CSE363 --output json
```

```json
[
    {
        "RouteTableId": "rtb-0f47baf65b5bad907",
        "Routes": [
            {
                "DestinationCidrBlock": "10.0.0.0/16",
                "GatewayId": "local",
                "Origin": "CreateRouteTable",
                "State": "active"
            },
            {
                "DestinationPrefixListId": "pl-63a5400a",
                "GatewayId": "vpce-021eea1a23c581fdf",
                "Origin": "CreateRoute",
                "State": "active"
            }
        ],
        "Associations": [
            { "SubnetId": "subnet-0db3fbfccb63a93f5", "Main": false }
        ],
        "Tags": [
            { "Key": "ManagedBy", "Value": "cli" },
            { "Key": "Role", "Value": "network" },
            { "Key": "Name", "Value": "rtb-private" },
            { "Key": "Project", "Value": "CSE363" }
        ]
    },
    {
        "RouteTableId": "rtb-08a932c15099277a6",
        "Routes": [
            {
                "DestinationCidrBlock": "10.0.0.0/16",
                "GatewayId": "local",
                "Origin": "CreateRouteTable",
                "State": "active"
            },
            {
                "DestinationCidrBlock": "0.0.0.0/0",
                "GatewayId": "igw-0374de3263f5bdc14",
                "Origin": "CreateRoute",
                "State": "active"
            }
        ],
        "Associations": [
            { "SubnetId": "subnet-0347009ca0d6620a5", "Main": false }
        ],
        "Tags": [
            { "Key": "Role", "Value": "network" },
            { "Key": "ManagedBy", "Value": "cli" },
            { "Key": "Name", "Value": "rtb-public" },
            { "Key": "Project", "Value": "CSE363" }
        ]
    }
]
```

### 2.4 S3 Gateway VPC Endpoint (`vpce-s3`)

```bash
aws ec2 describe-vpc-endpoints --region "$AWS_REGION" --filters Name=tag:Project,Values=CSE363 --output json
```

```json
[
    {
        "VpcEndpointId": "vpce-021eea1a23c581fdf",
        "VpcEndpointType": "Gateway",
        "ServiceName": "com.amazonaws.us-east-1.s3",
        "State": "available",
        "RouteTableIds": [
            "rtb-0f47baf65b5bad907"
        ],
        "Tags": [
            { "Key": "Role", "Value": "network" },
            { "Key": "Project", "Value": "CSE363" },
            { "Key": "ManagedBy", "Value": "cli" },
            { "Key": "Name", "Value": "vpce-s3" }
        ]
    }
]
```

### 2.5 Security Groups (`unicircle-sg-app` [`Name=sg-app`] & `unicircle-sg-db` [`Name=sg-db`])

```bash
aws ec2 describe-security-groups --region "$AWS_REGION" --filters Name=tag:Project,Values=CSE363 --output json
```

```json
[
    {
        "GroupId": "sg-018c61114af9a0a59",
        "GroupName": "unicircle-sg-db",
        "Tags": [
            { "Key": "Role", "Value": "db" },
            { "Key": "Project", "Value": "CSE363" },
            { "Key": "Name", "Value": "sg-db" },
            { "Key": "ManagedBy", "Value": "cli" }
        ],
        "IpPermissions": [
            {
                "IpProtocol": "tcp",
                "FromPort": 5432,
                "ToPort": 5432,
                "UserIdGroupPairs": [
                    {
                        "Description": "DB access from sg-app only",
                        "UserId": "<REDACTED_ACCOUNT_ID>",
                        "GroupId": "sg-026d4cdb0a5d7898f"
                    }
                ],
                "IpRanges": [],
                "Ipv6Ranges": [],
                "PrefixListIds": []
            },
            {
                "IpProtocol": "tcp",
                "FromPort": 22,
                "ToPort": 22,
                "UserIdGroupPairs": [
                    {
                        "Description": "Bastion SSH from sg-app only",
                        "UserId": "<REDACTED_ACCOUNT_ID>",
                        "GroupId": "sg-026d4cdb0a5d7898f"
                    }
                ],
                "IpRanges": [],
                "Ipv6Ranges": [],
                "PrefixListIds": []
            }
        ],
        "IpPermissionsEgress": [
            {
                "IpProtocol": "tcp",
                "FromPort": 53,
                "ToPort": 53,
                "IpRanges": [
                    {
                        "Description": "VPC Route 53 Resolver DNS (TCP) for S3 endpoint",
                        "CidrIp": "10.0.0.2/32"
                    }
                ]
            },
            {
                "IpProtocol": "udp",
                "FromPort": 53,
                "ToPort": 53,
                "IpRanges": [
                    {
                        "Description": "VPC Route 53 Resolver DNS (UDP) for S3 endpoint",
                        "CidrIp": "10.0.0.2/32"
                    }
                ]
            },
            {
                "IpProtocol": "tcp",
                "FromPort": 443,
                "ToPort": 443,
                "PrefixListIds": [
                    {
                        "Description": "S3 Gateway VPC Endpoint (offline pull/backups)",
                        "PrefixListId": "pl-63a5400a"
                    }
                ]
            }
        ]
    },
    {
        "GroupId": "sg-026d4cdb0a5d7898f",
        "GroupName": "unicircle-sg-app",
        "Tags": [
            { "Key": "Role", "Value": "app" },
            { "Key": "Project", "Value": "CSE363" },
            { "Key": "Name", "Value": "sg-app" },
            { "Key": "ManagedBy", "Value": "cli" }
        ],
        "IpPermissions": [
            {
                "IpProtocol": "tcp",
                "FromPort": 80,
                "ToPort": 80,
                "IpRanges": [
                    { "Description": "HTTP redirect and ACME HTTP-01", "CidrIp": "0.0.0.0/0" }
                ]
            },
            {
                "IpProtocol": "tcp",
                "FromPort": 22,
                "ToPort": 22,
                "IpRanges": [
                    { "Description": "Operator SSH and bastion entry", "CidrIp": "<OPERATOR_IP>/32" }
                ]
            },
            {
                "IpProtocol": "tcp",
                "FromPort": 443,
                "ToPort": 443,
                "IpRanges": [
                    { "Description": "HTTPS public ingress", "CidrIp": "0.0.0.0/0" }
                ]
            }
        ],
        "IpPermissionsEgress": [
            {
                "IpProtocol": "tcp",
                "FromPort": 5432,
                "ToPort": 5432,
                "UserIdGroupPairs": [
                    {
                        "Description": "App to Private DB",
                        "UserId": "<REDACTED_ACCOUNT_ID>",
                        "GroupId": "sg-018c61114af9a0a59"
                    }
                ]
            },
            {
                "IpProtocol": "tcp",
                "FromPort": 22,
                "ToPort": 22,
                "UserIdGroupPairs": [
                    {
                        "Description": "Bastion SSH jump to Private DB",
                        "UserId": "<REDACTED_ACCOUNT_ID>",
                        "GroupId": "sg-018c61114af9a0a59"
                    }
                ]
            },
            {
                "IpProtocol": "tcp",
                "FromPort": 53,
                "ToPort": 53,
                "IpRanges": [
                    { "Description": "VPC Route 53 Resolver DNS (TCP)", "CidrIp": "10.0.0.2/32" }
                ]
            },
            {
                "IpProtocol": "udp",
                "FromPort": 53,
                "ToPort": 53,
                "IpRanges": [
                    { "Description": "VPC Route 53 Resolver DNS (UDP)", "CidrIp": "10.0.0.2/32" }
                ]
            },
            {
                "IpProtocol": "udp",
                "FromPort": 123,
                "ToPort": 123,
                "IpRanges": [
                    { "Description": "Amazon Time Sync Service (NTP)", "CidrIp": "169.254.169.123/32" }
                ]
            },
            {
                "IpProtocol": "tcp",
                "FromPort": 443,
                "ToPort": 443,
                "IpRanges": [
                    { "Description": "AWS APIs, ACME, container registries, OS updates", "CidrIp": "0.0.0.0/0" }
                ]
            }
        ]
    }
]
```

### 2.6 EC2 Instances (`unicircle-app-ec2` & `unicircle-db-ec2`)

```bash
aws ec2 describe-instances --region "$AWS_REGION" --filters Name=tag:Project,Values=CSE363 --output json
```

```json
[
    {
        "InstanceId": "i-00987a0867cf5f129",
        "Name": "unicircle-db-ec2",
        "InstanceType": "t3.micro",
        "ImageId": "ami-077b05da33b42e8ba",
        "State": "running",
        "AZ": "us-east-1a",
        "SubnetId": "subnet-0db3fbfccb63a93f5",
        "PrivateIpAddress": "10.0.2.177",
        "PublicIpAddress": null,
        "IamInstanceProfile": "arn:aws:iam::<REDACTED_ACCOUNT_ID>:instance-profile/LabInstanceProfile",
        "MetadataOptions": {
            "State": "applied",
            "HttpTokens": "required",
            "HttpPutResponseHopLimit": 2,
            "HttpEndpoint": "enabled",
            "HttpProtocolIpv6": "disabled",
            "InstanceMetadataTags": "disabled"
        },
        "SecurityGroups": [
            { "GroupId": "sg-018c61114af9a0a59", "GroupName": "unicircle-sg-db" }
        ]
    },
    {
        "InstanceId": "i-098f2d50376989004",
        "Name": "unicircle-app-ec2",
        "InstanceType": "t3.small",
        "ImageId": "ami-077b05da33b42e8ba",
        "State": "running",
        "AZ": "us-east-1a",
        "SubnetId": "subnet-0347009ca0d6620a5",
        "PrivateIpAddress": "10.0.1.237",
        "PublicIpAddress": "<EC2_APP_PUBLIC_IP>",
        "IamInstanceProfile": "arn:aws:iam::<REDACTED_ACCOUNT_ID>:instance-profile/LabInstanceProfile",
        "MetadataOptions": {
            "State": "applied",
            "HttpTokens": "required",
            "HttpPutResponseHopLimit": 2,
            "HttpEndpoint": "enabled",
            "HttpProtocolIpv6": "disabled",
            "InstanceMetadataTags": "disabled"
        },
        "SecurityGroups": [
            { "GroupId": "sg-026d4cdb0a5d7898f", "GroupName": "unicircle-sg-app" }
        ]
    }
]
```

### 2.7 Learner Lab Cost Guardrail Check (Zero NAT Gateways & Zero Elastic IPs)

```bash
aws ec2 describe-nat-gateways --region "$AWS_REGION" --filter Name=state,Values=pending,available,deleting && aws ec2 describe-addresses --region "$AWS_REGION"
```

```json
{
  "ActiveNatGateways": [],
  "AllocatedElasticIps": []
}
```

---

## 3. `T6` Security, Bastion & Network Isolation Test Matrix

| Test ID | Scope | Test Title | Status | Last Run Date | Executed By | Evidence Ref |
| :---: | :---: | :--- | :---: | :---: | :---: | :--- |
| **`T6-A2`** | `R1`, `R2`, `R3` | Allowed Path: Operator Two-Hop Bastion SSH + Private Subnet Offline / S3 Gateway Endpoint (`vpce-s3`) | **`Pass`** | `2026-12-12` | `@Omaral-Mukhtar` | §4 (`T6-A2`) & §2.3–2.6 |
| **`T6-B1`** | `R2`, `R3` | Blocked Path 1: External DB Port Probe (`5432/tcp`) Rejected & Zero Public DB IP | **`Pass`** | `2026-12-12` | `@Omaral-Mukhtar` | §4 (`T6-B1`) & §2.5–2.6 |
| **`T6-B3`** | `R2`, `R3` | Blocked Path 2: Direct Private DB SSH Unreachable & Direct Public Internet Egress Blocked | **`Pass`** | `2026-12-12` | `@Omaral-Mukhtar` | §4 (`T6-B3`) & §2.3, §2.6 |
| **`T6-A1`** | `R1`, `R3` | Allowed Path (App Layer): Public HTTPS (`443/tcp`) & Live App-to-DB Health Check | `Pending` *(awaiting Area 4 Compose deployment)* | *TBD (M2/M3)* | `@Omaral-Mukhtar` | SG rules verified in §2.5 |
| **`T6-B2`** | `R3` | Blocked Path (Secondary External IP): Unauthorized SSH (`22/tcp`) Outside `<OPERATOR_IP>/32` | `Pending` *(cross-IP probe in M3)* | *TBD (M3)* | `@Omaral-Mukhtar` | `/32` SG rule verified in §2.5 |
| **`T7-NET`** | `R8` | Final Post-Demo Reverse-Dependency Teardown (`./infra/teardown.sh`) | `Pending` *(hosts stopped to save credits)* | *TBD (Post-Demo)* | `@Omaral-Mukhtar` | Hosts stopped `2026-12-12` |

---

## 4. Individual Test Records

### Test Record: `T6-A2 — Allowed Path: Two-Hop Bastion SSH & Private Subnet S3 Gateway Verification`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R1`/`R2`/`R3`: operator at `<OPERATOR_IP>/32` can reach `unicircle-db-ec2` (`10.0.2.177`) via two-hop Bastion SSH through `unicircle-app-ec2` without storing `.pem` keys on the bastion host, and confirm `unicircle-db-ec2` has zero public Internet egress while reaching Amazon S3 privately via `vpce-s3`. |
| **Input / Steps** | 1. Jump into `10.0.2.177` from local operator machine using `ProxyCommand` (`-i <PATH_TO_KEY.pem> -o IdentitiesOnly=yes`).<br>2. Verify hostname and private IPv4 (`10.0.2.177`).<br>3. Probe public Internet: `curl -sI --max-time 5 https://aws.amazon.com`.<br>4. Probe private S3 Gateway VPC Endpoint: `curl -sI --max-time 5 https://s3.us-east-1.amazonaws.com`. |
| **Expected Output** | Two-hop SSH succeeds (`ip-10-0-2-177.ec2.internal` / `10.0.2.177`); public Internet `curl` times out (no IGW/NAT); S3 endpoint responds over private `vpce-s3` (`HTTP/1.1 405 Method Not Allowed` for unauthenticated `HEAD`). |
| **Actual Result** | Two-hop SSH succeeded cleanly into `ip-10-0-2-177.ec2.internal` (`10.0.2.177`). `curl -sI --max-time 5 https://aws.amazon.com` timed out (`INTERNET_BLOCKED_AS_EXPECTED_NO_NAT`), confirming zero IGW/NAT Internet route. `curl -sI --max-time 5 https://s3.us-east-1.amazonaws.com` returned `HTTP/1.1 405 Method Not Allowed`, proving live private S3 routing over `$0/hr` `vpce-021eea1a23c581fdf`. |
| **Pass / Fail** | **`Pass`** |
| **Date** | `2026-12-12` |
| **Evidence Ref** | Section 2.3–2.6 (`rtb-0f47baf65b5bad907`, `vpce-021eea1a23c581fdf`, `i-00987a0867cf5f129`) & redacted snippet below |

#### Redacted Command / Output Snippet
```text
$ ssh -i "<PATH_TO_KEY.pem>" -o IdentitiesOnly=yes \
    -o ProxyCommand="ssh -i <PATH_TO_KEY.pem> -o IdentitiesOnly=yes -W %h:%p ec2-user@<EC2_APP_PUBLIC_IP>" \
    ec2-user@10.0.2.177 \
    'hostname && hostname -I && (curl -sI --max-time 5 https://aws.amazon.com || echo INTERNET_BLOCKED_AS_EXPECTED_NO_NAT) && curl -sI --max-time 5 https://s3.us-east-1.amazonaws.com | head -n 1'

ip-10-0-2-177.ec2.internal
10.0.2.177
INTERNET_BLOCKED_AS_EXPECTED_NO_NAT
HTTP/1.1 405 Method Not Allowed
```

---

### Test Record: `T6-B1 — Blocked Path 1: External Database Port Probe & Zero Public DB IP`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R2`/`R3`: external TCP probes to database port `5432/tcp` against `unicircle-app-ec2` fail/time out (`sg-app` has zero inbound DB port rules), and `unicircle-db-ec2` has `PublicIpAddress: null` with zero `0.0.0.0/0` rules on `sg-db`. |
| **Input / Steps** | 1. From external operator workstation: `nc -zv -w 5 <EC2_APP_PUBLIC_IP> 5432 || echo DB_PORT_BLOCKED_AS_EXPECTED_SG_APP`<br>2. Verify `PublicIpAddress` on `i-00987a0867cf5f129` via `describe-instances` (Section 2.6). |
| **Expected Output** | `nc` times out (`DB_PORT_BLOCKED_AS_EXPECTED_SG_APP`); `unicircle-db-ec2` has `"PublicIpAddress": null`. |
| **Actual Result** | `nc -zv -w 5 <EC2_APP_PUBLIC_IP> 5432` timed out as expected (`DB_PORT_BLOCKED_AS_EXPECTED_SG_APP`), and `describe-instances` confirmed `"PublicIpAddress": null` on `i-00987a0867cf5f129` (`unicircle-db-ec2`). |
| **Pass / Fail** | **`Pass`** |
| **Date** | `2026-12-12` |
| **Evidence Ref** | Section 2.5 (`sg-026d4cdb0a5d7898f`, `sg-018c61114af9a0a59`), Section 2.6 (`i-00987a0867cf5f129`) & snippet below |

#### Redacted Command / Output Snippet
```text
$ nc -zv -w 5 <EC2_APP_PUBLIC_IP> 5432 || echo DB_PORT_BLOCKED_AS_EXPECTED_SG_APP
DB_PORT_BLOCKED_AS_EXPECTED_SG_APP
```

---

### Test Record: `T6-B3 — Blocked Path 2: Direct Private DB SSH Unreachable & Public Internet Egress Blocked`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R2`/`R3`: direct SSH from outside the VPC to `unicircle-db-ec2` (`10.0.2.177`) fails, and direct outbound public Internet access from `unicircle-db-ec2` is blocked due to zero IGW/NAT route in `rtb-private`. |
| **Input / Steps** | 1. Direct SSH attempt from local operator workstation (without Bastion jump):<br>`ssh -i "<PATH_TO_KEY.pem>" -o ConnectTimeout=5 ec2-user@10.0.2.177 || echo PRIVATE_DB_UNREACHABLE_AS_EXPECTED`<br>2. Inside `10.0.2.177` (via `T6-A2` Bastion jump): `curl -sI --max-time 5 https://aws.amazon.com || echo INTERNET_BLOCKED_AS_EXPECTED_NO_NAT` |
| **Expected Output** | Direct SSH times out (`PRIVATE_DB_UNREACHABLE_AS_EXPECTED`); outbound Internet `curl` from `10.0.2.177` times out (`INTERNET_BLOCKED_AS_EXPECTED_NO_NAT`); `rtb-0f47baf65b5bad907` contains zero `0.0.0.0/0` route. |
| **Actual Result** | Direct SSH to `10.0.2.177` timed out (`PRIVATE_DB_UNREACHABLE_AS_EXPECTED`), outbound public Internet `curl` from `10.0.2.177` timed out (`INTERNET_BLOCKED_AS_EXPECTED_NO_NAT`), and `describe-route-tables` confirmed zero `0.0.0.0/0` route on `rtb-private`. |
| **Pass / Fail** | **`Pass`** |
| **Date** | `2026-12-12` |
| **Evidence Ref** | Section 2.3 (`rtb-0f47baf65b5bad907`), Section 2.6 (`i-00987a0867cf5f129`) & snippet below |

#### Redacted Command / Output Snippet
```text
$ ssh -i "<PATH_TO_KEY.pem>" -o ConnectTimeout=5 ec2-user@10.0.2.177 || echo PRIVATE_DB_UNREACHABLE_AS_EXPECTED
PRIVATE_DB_UNREACHABLE_AS_EXPECTED

# Inside 10.0.2.177 (via Bastion):
$ curl -sI --max-time 5 https://aws.amazon.com || echo INTERNET_BLOCKED_AS_EXPECTED_NO_NAT
INTERNET_BLOCKED_AS_EXPECTED_NO_NAT
```

---

### Test Record: `T6-A1 — Allowed Path (App Layer): HTTPS Reachability & App-to-DB Connectivity`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R1`/`R3`: once Area 4 deploys the Reverse Proxy + Application Compose stack, confirm public HTTPS (`443/tcp`) returns `200 OK` on `/health`, HTTP (`80/tcp`) redirects to HTTPS, and live App-to-DB queries succeed over `5432/tcp` (`sg-app -> sg-db`). |
| **Input / Steps** | `curl -fsSI "https://${APP_DOMAIN}/health"` + authenticated API DB round-trip check. |
| **Expected Output** | HTTP `200 OK` over TLS (`443/tcp`); HTTP `80/tcp` returns `301`/`308` redirect; DB health check passes. |
| **Actual Result** | *Pending Area 4 container stack deployment. Underlying `sg-app` (`443/tcp`, `80/tcp` inbound; `5432/tcp -> sg-db` outbound) and `sg-db` (`5432/tcp <- sg-app`) rules are already provisioned and verified in Section 2.5.* |
| **Pass / Fail** | `Pending` |
| **Date** | `TBD` |
| **Evidence Ref** | `docs/07-verification/evidence/T6-A1-https-and-db-path.txt` |

---

### Test Record: `T6-B2 — Blocked Path (Secondary External IP): Unauthorized SSH Dropped by sg-app`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R3`: SSH (`22/tcp`) attempts to `unicircle-app-ec2` from a source IP outside `<OPERATOR_IP>/32` are dropped by `unicircle-sg-app`. |
| **Input / Steps** | From a non-allowlisted network (e.g., mobile tether or teammate IP): `nc -zv -w 5 <EC2_APP_PUBLIC_IP> 22` |
| **Expected Output** | Connection times out (`Connection timed out`); no SSH banner returned. |
| **Actual Result** | *Pending cross-IP probe during Milestone C verification. Strict `<OPERATOR_IP>/32` restriction on `sg-026d4cdb0a5d7898f` (`unicircle-sg-app`) is verified in Section 2.5.* |
| **Pass / Fail** | `Pending` |
| **Date** | `TBD` |
| **Evidence Ref** | `docs/07-verification/evidence/T6-B2-unauthorized-ssh-blocked.txt` |

---

### Test Record: `T7-NET — Reverse-Dependency Teardown & Post-Cleanup Audit`

| Field | Record |
| :--- | :--- |
| **Goal** | Verify `R8`/`T7`: `./infra/teardown.sh` cleanly removes all `Project=CSE363` EC2 instances, `vpce-s3`, `unicircle-sg-app`/`unicircle-sg-db`, custom route tables, subnets, `unicircle-igw`, and `unicircle-vpc` with zero orphaned NAT Gateways or Elastic IPs. |
| **Input / Steps** | `./infra/teardown.sh --yes` *(scheduled post-grading; between sessions, instances are stopped via `./infra/ec2/manage_instances.sh stop`)*. |
| **Expected Output** | Exit code `0`; post-cleanup audit reports `<none>` for remaining `Project=CSE363` EC2 instances, VPCs, NAT Gateways, and Elastic IPs. |
| **Actual Result** | *Pending final post-demo teardown. On `2026-12-12`, both EC2 instances were stopped cleanly via `./infra/ec2/manage_instances.sh stop` to conserve Learner Lab credits, and Section 2.7 confirmed zero NAT Gateways and zero Elastic IPs.* |
| **Pass / Fail** | `Pending` *(stop hygiene verified `2026-12-12`)* |
| **Date** | `TBD` |
| **Evidence Ref** | `docs/07-verification/evidence/T7-teardown-audit.txt` |

---

## 5. Pre-Commit Redaction Checklist

- [x] All 12-digit AWS Account IDs replaced with `<REDACTED_ACCOUNT_ID>`
- [x] Operator public IPv4 replaced with `<OPERATOR_IP>/32` and ephemeral EC2 public IPv4 masked as `<EC2_APP_PUBLIC_IP>`
- [x] Zero AWS access keys (`AKIA*`/`ASIA*`), secret keys, `AWS_SESSION_TOKEN`, `.pem` contents, or passwords
- [x] `infra/config.env` and `infra/state.env` remain untracked (`.gitignore`)
- [x] Verified clean against secret-pattern regex scan prior to commit
