---
name: docker-compose-standards
description: Enforces container security, network isolation, healthchecks, persistence, and stack-agnostic best practices for Docker and Compose files.
applies_to:
  - "**/Dockerfile*"
  - "**/compose*.yml"
  - "**/compose*.yaml"
  - "**/docker-compose*.yml"
  - "**/docker-compose*.yaml"
  - "**/.env.example"
---

# Rule: Docker & Compose Standards

All container definitions and Compose files MUST follow these standards regardless of the application stack approved via ADR:

1. **Database Port NEVER Published to Host or Internet:**
   - Database services MUST NOT declare host-bound `ports:` mappings (e.g., never `"5432:5432"`, `"3306:3306"`, `"27017:27017"`, or `"0.0.0.0:<port>:<port>"`).
   - Use `expose:` (documentation/internal only) or omit `ports:` entirely, and attach the database exclusively to an isolated internal Docker network (e.g., `backend_net` with `internal: true` where possible).
   - **Only exception — two-EC2 topology, DB host only:** the Compose file that runs on the private DB EC2 (`unicircle-db-ec2`, no public IPv4) MAY publish the database port **bound to that host's private VPC IPv4 only**, taken from an untracked `.env` variable, e.g. `ports: ["${DB_BIND_IP:?set DB_BIND_IP}:${DB_PORT:-5432}:5432"]` with `DB_BIND_IP=<EC2_DB_PRIVATE_IP>` (`10.0.2.x`). All of these MUST hold:
     - Never bind to `0.0.0.0`, `::`, a public IP, or omit the host IP (a bare `"5432:5432"` binds every interface).
     - `sg-db` allows `<DB_PORT>/tcp` from `sg-app` only (SG-to-SG; zero `0.0.0.0/0` or `::/0` rules), and `sg-app` has zero DB port rules.
     - The app-tier Compose file and the single-EC2 fallback still publish no DB port (App-to-DB stays on the internal Compose network).

2. **Network Segmentation:**
   - Separate public-facing ingress/proxy/app tiers (`edge_net` / `app_net`) from internal persistence tiers (`data_net`).
   - If the Bonus Remote MCP server runs in Compose, place it on the API-facing network ONLY—NEVER attach the MCP container to the database network.

3. **Zero Secrets in Compose or Dockerfiles:**
   - Never hardcode passwords, JWT secrets, API keys, or AWS credentials in `Dockerfile` or `compose.yaml`.
   - Reference runtime secrets via environment variables loaded from an untracked `.env` file (gitignored) and maintain an up-to-date `.env.example` with clearly synthetic placeholders.

4. **Reproducibility & Resilience:**
   - Pin explicit image versions (e.g., `image: <repo>:<major.minor>` or digest); do NOT use unpinned `:latest`.
   - Define `restart: unless-stopped` on long-running services.
   - Define explicit `healthcheck:` blocks for every core service (app, database, proxy, MCP server) and use `depends_on` with `condition: service_healthy` where startup ordering matters.

5. **Persistence & Log Hygiene:**
   - Mount database and stateful data on named Docker volumes (backed by host EBS storage on EC2)—never rely on ephemeral container filesystems.
   - Configure bounded container logging (`max-size`, `max-file`) so logs cannot exhaust the EC2 root/EBS volume.
   - Prefer running application containers as a non-root user whenever supported by the chosen runtime.
