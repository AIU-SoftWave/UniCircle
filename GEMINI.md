# GEMINI.md

Read and strictly follow [`AGENTS.md`](./AGENTS.md) as the single source of truth for this repository.

In addition, before making changes or running commands in a matching domain, read and enforce:
- **Scoped guardrail rules:** `.agents/rules/` (`aws-learner-lab-guardrails.md`, `docker-compose-standards.md`, `mcp-security-standards.md`)
- **Project skills & scripts:** `.agents/skills/` (follow the Skills & Scripts Routing Table in `AGENTS.md`)
- **Specialist review personas:** `.agents/agents/` (`architecture-adr-reviewer.md`, `cloud-security-reviewer.md`, `qa-evidence-verifier.md`)

Key non-negotiables:
1. **ADR-first & stack-agnostic:** Do not introduce undecided frameworks, languages, databases, proxies, or MCP SDKs without an accepted ADR in `docs/04-adr/`.
2. **AWS Academy Learner Lab safe:** `us-east-1`/`us-west-2` only, `LabInstanceProfile` only (no IAM creation), no NAT Gateway or paid managed services, never hardcode ephemeral EC2 public IPs.
3. **Security & privacy:** Never publish DB ports (sole exception: the two-EC2 DB host binds to its private VPC IP only, per `docker-compose-standards.md` rule 1), MCP calls App API only (never DB directly), zero secrets in Git, synthetic data only (no personal emails/PII), never fabricate test outputs or evidence.
4. **PNG-only diagrams:** Use `.agents/skills/uml-architecture-diagrams` for 4-level UML 2.x software architecture diagrams and `.agents/skills/cloud-diagrams` for AWS/network/deployment/sequence/ERD diagrams.
