---
name: cloud-diagrams
description: >-
  Strictly for AWS cloud infrastructure, VPC/subnet/security-group boundaries
  (CSE363 Figure 1), deployment topologies, sequence diagrams, and Entity
  Relationship Diagrams (ERDs) using offline-safe PlantUML with PNG-only export.
  Do NOT use this skill for 4-level UML 2.x software architecture diagrams
  (use uml-architecture-diagrams instead).
---

# Cloud, Deployment, Sequence & ERD Diagrams (PNG-Only)

Author crisp, print-friendly, offline-safe PlantUML diagrams for **AWS infrastructure, networking boundaries, deployment topologies, runtime sequences, and data models (ERDs)**, exporting **strictly to PNG** via `./scripts/render_png.sh`.

> **Routing Boundary:** Use this skill for **infrastructure, cloud topology (CSE363 Figure 1), deployment, sequence, and ERD** diagrams. For 4-level UML 2.x software architecture diagrams (Level 0 Context, Level 1 Container, Level 2 Component, Level 3 Class), use `.agents/skills/uml-architecture-diagrams/SKILL.md`.

## CSE363 Figure 1 Required Elements

Every logical AWS architecture diagram for CSE363 (Figure 1) MUST clearly depict:
1. **Actors / Clients:** End Users, Cloud Operator (CLI/SSH), and — if Bonus is included — AI Agent and Claude Code / Codex MCP Clients.
2. **Network Boundaries (R2, R3):** AWS Region (`us-east-1` or `us-west-2`), Custom VPC, Internet Gateway (IGW), Public Subnet (and Private Subnet if deployed, with **no NAT Gateway**), and Security Group boundaries with explicit allowed ports/protocols.
3. **Compute & Containers (R1, R6):** EC2 Instance with attached **`LabInstanceProfile` (`LabRole`)**, containerized multi-tier services, and the internal Docker network showing that the **Database port is never published** to the host or Internet.
4. **Storage & Persistence (R4, R5):** Attached EBS Volume (`gp3`) + EBS Snapshots for backup/restore, and Amazon S3 (private bucket accessed via `LabInstanceProfile`).
5. **Observability (R8):** Logging / metrics destination (e.g., CloudWatch Logs/Metrics or ADR-approved stack).
6. **Bonus Trust Boundary (if applicable):** Reverse Proxy / HTTPS ingress, Remote MCP Server calling **Application API only** (explicitly separated from the Database network), and per-user auth flow.

## Workflow

### 1. Verify Renderer (Smoke Test)
Run the bundled smoke test to verify modern PlantUML (`~/.local/bin/plantuml` preferred over `PATH`) and PNG dimension validation:
```bash
.agents/skills/cloud-diagrams/scripts/render_png.sh --smoke-test
```

### 2. Start from the Offline-Safe Template
- **AWS Logical Architecture (Figure 1):** [aws-logical-architecture.puml](./templates/aws-logical-architecture.puml)
- Follow the same clean light theme (`backgroundColor #FFFFFF`, `shadowing false`, `defaultFontName Segoe UI`) for deployment, sequence, and ERD diagrams so all figures share a cohesive academic report style.

### 3. Enforce Diagram Hygiene Rules
1. **100% Offline-Safe:** NEVER use `!include https://...` or remote icon sprites that require live Internet access during CI/local rendering. Use native PlantUML shapes, stereotypes, and color-coded packages/nodes.
2. **Stack-Agnostic & ADR-Aligned:** Only label concrete frameworks, databases, proxies, or MCP SDKs after their ADR is `Accepted` in `docs/04-adr/`. Use generic tier labels until decided.
3. **Zero Real Secrets or Ephemeral IPs:** Never embed real AWS account IDs, real bucket ARNs with personal identifiers, private IPs/public IPs from personal sessions, or personal emails. Use RFC 1918 CIDRs (`10.0.0.0/16`) and placeholders (`<EC2_PUBLIC_IP>`, `<S3_BUCKET>`).
4. **Clean Legends & Filenames:** Omit `<name>` in `@startuml` so the output PNG matches the `.puml` basename. Never place raw Markdown backticks in PlantUML `legend` blocks.

### 4. Render to PNG & Validate (PNG-Only)
Render individual `.puml` files or entire directories strictly to PNG:
```bash
.agents/skills/cloud-diagrams/scripts/render_png.sh path/to/diagram.puml
.agents/skills/cloud-diagrams/scripts/render_png.sh docs/03-architecture/diagrams
```

The script automatically:
1. Prefers `~/.local/bin/plantuml` over older system packages.
2. Rejects remote `!include http(s)://` directives that break offline rendering.
3. Runs `plantuml -tpng` and checks exit code `0`.
4. Validates every generated PNG has width `< 4096px` and height `< 4096px`.

Visually inspect each rendered PNG to verify readable typography, clear trust boundaries, zero overlapping arrows, and unclipped legends.
