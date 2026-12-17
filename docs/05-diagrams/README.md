# UniCircle Architecture Diagrams (`docs/05-diagrams/`)

- **Maintainers:** `@AbooSalh` (Area 1: Solution Architect) & `@Omaral-Mukhtar` (Area 2: AWS Compute & Networking)
- **Diagram Skill & Guardrails:** [`.agents/skills/cloud-diagrams/SKILL.md`](../../.agents/skills/cloud-diagrams/SKILL.md) (100% offline-safe PlantUML, PNG-only `< 4096px`, zero remote `!include https://...`, zero real IPs/secrets)

---

## 1. Diagram Index (HLD vs. LLD)

| Diagram | PlantUML Source | Rendered PNG | Dimensions | Audience & Scope |
| :--- | :--- | :--- | :---: | :--- |
| **Core HLD (MVP Baseline)** | [`architecture-hld-core.puml`](./architecture-hld-core.puml) | [`architecture-hld-core.png`](./architecture-hld-core.png) | `2126 × 1178` | **C4-Deployment HLD (Without Bonus):** Single-EC2 core baseline (`Caddy 2`, `ASP.NET Core + React`, `PostgreSQL 16` on internal Docker network + EBS `/mnt/db-data`), reserved private subnet, private versioned S3 (`Posters`, `Rulebooks v1->v2`, `Synthetic CVs`, `Attendee CSV Exports`), `LabInstanceProfile`, and CloudWatch (`R8`). |
| **Full HLD (With Bonus)** | [`architecture-hld-bonus.puml`](./architecture-hld-bonus.puml) | [`architecture-hld-bonus.png`](./architecture-hld-bonus.png) | `2618 × 2502` | **M4 Bonus Architecture (2-EC2 VPC + Remote MCP Server & In-App AI Agent):** Shows all 3 clients (Student Browser + In-App AI Assistant, Claude Custom Connector, Codex MCP Client), Cloudflare DNS-only (`ADR-006`), External OpenAI-Compatible LLM API (`LLM_API_KEY` isolated to `agent`), 4-container `unicircle-app-ec2` (`Caddy 2`, `agent:8091`, `mcp:8090`, `api:8080`) on `app_net`, private `unicircle-db-ec2` (`PostgreSQL 16` + `/mnt/db-data` EBS), private versioned S3, `LabInstanceProfile` (IMDSv2), and explicit authentication boundaries on every hop (`ADR-005`, `ADR-007`). |
| **Proposal HLD Alias** | [`architecture-initial.puml`](./architecture-initial.puml) | [`architecture-initial.png`](./architecture-initial.png) | `2324 × 1307` | Mirrors `architecture-hld-bonus` so existing Milestone A Proposal and report links to `architecture-initial.png` render the crisp, A4-scaled C4-Deployment HLD automatically. |
| **Detailed M2/M3 LLD** | [`architecture-detailed-m2.puml`](./architecture-detailed-m2.puml) | [`architecture-detailed-m2.png`](./architecture-detailed-m2.png) | `1841 × 2415` | **Low-Level Network & Security Design (M2/M3 Reference):** Full CIDR blocks (`10.0.0.0/16`, `10.0.1.0/24`, `10.0.2.0/24`), explicit route tables (`rtb-public`, `rtb-private`), Security Group rules (`unicircle-sg-app` / `unicircle-sg-db`), Bastion SSH hop, `LabInstanceProfile` on both hosts, `pl-63a5400a` S3 Gateway Endpoint, and `T1`/`T6` boundaries. |
| **Final M3 Deployment (Verified)** | [`architecture-final-m3.puml`](./architecture-final-m3.puml) | [`architecture-final-m3.png`](./architecture-final-m3.png) | `1735 × 2791` | **As-Deployed M3 Topology (Verified 2026-12-17 against `#55`, `T6`/`#59`, `T4`/`#57`, and `ADR-006`):** `us-east-1` (`us-east-1a`), `unicircle-vpc` (`10.0.0.0/16`), public/private subnets, `unicircle-igw`, `rtb-public`/`rtb-private`, `$0/hr` `vpce-s3` (attached to `rtb-private`), `sg-app`/`sg-db`, `unicircle-app-ec2` (`t3.small`, `unicircle-proxy-1` Caddy 2 Let's Encrypt TLS + `unicircle-api-1` on `127.0.0.1:8080`), `unicircle-db-ec2` (`t3.micro`, no public IP, `unicircle-db-1` PostgreSQL 16 bound to `<EC2_DB_PRIVATE_IP>:5432` + encrypted 10 GiB `gp3` EBS `/mnt/db-data`), `LabInstanceProfile` (`LabRole`, IMDSv2 enforced) on both hosts, private versioned SSE-S3 bucket with CORS for `https://<APP_DOMAIN>`, Cloudflare DNS-only A record (`ADR-006`), numbered data flows, and zero NAT Gateway / zero Elastic IPs. |
| **Final M3 Simplified HLD (Presentation)** | [`architecture-hld-m3.puml`](./architecture-hld-m3.puml) | [`architecture-hld-m3.png`](./architecture-hld-m3.png) | `1687 × 1018` | **Horizontal Presentation HLD (As-Deployed M3):** Simplified 16:10 view of the live 2-EC2 split deployment (`Cloudflare DNS-Only`, `IGW`, Public Subnet `unicircle-app-ec2` with `Caddy 2` + `.NET 10 API` on `unicircle_app_net:8080`, Private Subnet `unicircle-db-ec2` with `PostgreSQL 16` + `10 GiB gp3 EBS` + `$0/hr` `vpce-s3`, Private Versioned SSE-S3, EBS Snapshots, and `LabInstanceProfile`) designed for slide legibility (Issue `#66`). |

---

## 2. Visual Standards (HLD Diagrams)

- **C4-Deployment + Official AWS Offline Sprites:** Uses PlantUML's bundled offline `<awslib14/...>` AWS Architecture Icons (zero Internet calls) combined with flat C4-Deployment styling and official AWS category colors:
  - AWS Cloud (`#232F3E` / `#FFFFFF`), VPC & Networking (`#8C4FFF`), Public Subnet (`#248814`), Private Subnet (`#0073BB`), Compute (`#ED7100`), Database (`#3B48CC`), Storage (`#3F8624`), IAM & Observability (`#DD344C`).
- **A4 PDF Readability:** `left to right direction`, single End User actor connecting cleanly to both HTTPS ingress and S3 Presigned URLs, 2–3 max nesting levels, and concise 1–2 line labels.

---

## 3. Re-Rendering Diagrams Locally (PNG-Only)

Render all `.puml` sources cleanly offline and validate `< 4096px` dimensions:

```bash
bash .agents/skills/cloud-diagrams/scripts/render_png.sh docs/05-diagrams
```

Always commit both the `.puml` source and its rendered `.png` output together.
