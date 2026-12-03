---
marp: true
theme: aiu-cse363
paginate: true
size: 16:9
footer: "AIU · CSE363 Cloud Computing"
---

<!-- _class: lead -->

# Project Title: Cloud-Native System Name

## CSE363 Cloud Computing — Live Demo Presentation

**Alamein International University (AIU)** · Faculty of Computer Science & Engineering
**Team Members:** Member 1 · Member 2 · Member 3 · Member 4
**Date:** Term / Academic Year

<!--
Speaker Notes (0:30):
- Welcome the instructors and audience.
- Introduce the team and briefly preview the 12-15 minute live demo agenda across all 5 CSE363 sections.
-->

---

# 1. Problem Statement & System Architecture

- **Problem:** Summarize the real-world gap, target users, and why a cloud-native architecture is required.
- **Core Capabilities:** List 3–4 primary capabilities delivered by the platform.
- **Architecture Style:** High-level breakdown (client tier, stateless API tier, managed database, object storage, async workers).
- **Cloud Design Drivers:** Availability, least-privilege security, horizontal scalability, and cost efficiency.

![System Architecture Diagram](../05-diagrams/system-architecture.png)

<!--
Speaker Notes (2:30):
- Walk through the architecture PNG from left (end users) to right (compute, managed database, object storage).
- Explain key trade-offs behind your chosen stack and AWS services.
-->

---

# 2. Live User Workflow Walkthrough

- **Persona & Scenario:** State the concrete user journey demonstrated live.
- **Step 1 — Authentication & Access Control:** Sign-in flow, token/session enforcement, role boundaries.
- **Step 2 — Core Domain Workflow:** Create, query, update, and process application records end-to-end.
- **Step 3 — Cloud Storage & Real-Time Feedback:** File upload/download via object storage and observable state updates.

> **Live Demo Checkpoint:** Switch to the deployed AWS HTTPS URL and walk through the full scenario (3–4 minutes).

<!--
Speaker Notes (3:30):
- Run the live demo directly on the deployed AWS endpoint.
- Keep a backup recording or screenshots ready in case of venue network issues.
-->

---

# 3. AWS Deployment & Security Architecture

| Layer | AWS Service / Mechanism | Security Control Applied |
| --- | --- | --- |
| **Network & Ingress** | VPC, Public/Private Subnets, ALB / Reverse Proxy | HTTPS (TLS), strict inbound Security Groups |
| **Compute** | EC2 / ECS / App Runner (Containerized) | Least-privilege IAM Role, no static keys on host |
| **Data Tier** | Managed RDS / DynamoDB / S3 | Private subnet isolation, encryption at rest |
| **Secrets & Monitoring** | Parameter Store / Secrets Manager, CloudWatch | Zero hardcoded credentials, structured logs & alarms |

![AWS Deployment Diagram](../05-diagrams/aws-deployment.png)

<!--
Speaker Notes (2:30):
- Highlight network segmentation (public ingress vs private data tier).
- Point out IAM least-privilege roles, security group rules, and how secrets are injected at runtime.
-->

---

# 4. Dockerization & Persistent Storage

- **Container Strategy:** Multi-stage Dockerfiles producing minimal, non-root runtime images.
- **Local-to-Cloud Parity:** `docker compose` mirrors production networking, health checks, and environment contracts.
- **Persistent Data:** Stateful database volumes / managed database separation so application containers remain stateless.
- **Object Storage:** User uploads and generated artifacts stored in S3 (or S3-compatible bucket) via pre-signed URLs or scoped IAM permissions.

![Docker & Storage Topology](../05-diagrams/docker-storage.png)

<!--
Speaker Notes (2:30):
- Show how containers are built, tagged, pushed to registry, and deployed cleanly without losing state across restarts.
-->

---

# 5. Validation, Research Findings & Limitations

| Validation Metric | Target | Measured Result | Method |
| --- | --- | --- | --- |
| **Functional Coverage** | Core flows pass | 100% pass | Automated API & E2E smoke tests |
| **Response Latency (p95)** | < 500 ms | `<value>` ms | Load test (`<N>` concurrent users) |
| **Availability / Errors** | < 1% 5xx | `<value>`% | CloudWatch metrics during stress run |
| **Estimated Monthly Cost** | Student budget | `$<value>/mo` | AWS Pricing Calculator & Billing |

- **Research Findings:** Key architectural insight or empirical comparison from your evaluation.
- **Current Limitations & Future Work:** Honest constraints (single-AZ, manual scaling, cold starts) and concrete next steps.

<!--
Speaker Notes (2:30):
- Present empirical numbers from your actual testing runs.
- Discuss limitations candidly and explain how they would be addressed in production.
-->

---

# Bonus: MCP Integration (Optional)

- **Purpose:** Expose curated project tools/resources via the Model Context Protocol (MCP) for AI-assisted workflows.
- **Security Boundary:** Read-only or scoped-token access with input validation and audit logging.
- **Demonstrated Capabilities:**
  - Tool 1: Query live application status or metrics safely.
  - Tool 2: Inspect domain records or trigger a controlled workflow action.

> **Remove this slide** if your project does not implement the optional MCP bonus track.

<!--
Speaker Notes (1:00):
- Briefly show the MCP server configuration and one live tool invocation if implemented.
-->
