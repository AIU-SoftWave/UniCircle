---
name: uml-architecture-diagrams
description: >-
  Strictly for 4-level UML 2.x software architecture diagrams (Level 0 System
  Context, Level 1 Container, Level 2 Component, and Level 3 Class diagrams)
  using native PlantUML 1.2023+ notation (ports, provided lollipops, required
  sockets, and ball-and-socket assembly connectors) with PNG-only export. Do
  NOT use this skill for AWS cloud infrastructure, VPC/subnet, deployment,
  sequence, or ERD diagrams (use cloud-diagrams instead).
---

# UML 2.x Software Architecture Diagrams (PNG-Only)

Produce clean, standards-compliant UML 2.x software architecture diagrams across the four levels of zoom (**Context -> Container -> Component -> Code**) using native PlantUML (`1.2023+`) instead of C4-PlantUML macros, exporting **strictly to PNG** via `./scripts/render_png.sh`.

> **Routing Boundary:** Use this skill **only** for software architecture views (Level 0–3). For AWS VPC/network boundaries, Security Groups, EC2/EBS/S3 deployment topologies, sequence diagrams, and ERDs, use `.agents/skills/cloud-diagrams/SKILL.md`.

## Workflow

### 1. Verify PlantUML Version
Native `portin`/`portout` syntax requires modern PlantUML (`1.2023+`):
- `./scripts/render_png.sh` automatically prefers `~/.local/bin/plantuml` over older system packages such as `/usr/bin/plantuml` (`1.2020.02`, which lacks `portin`/`portout`).
- Run a quick verification before authoring diagrams:
  ```bash
  .agents/skills/uml-architecture-diagrams/scripts/render_png.sh --smoke-test
  ```

### 2. Choose the Zoom Level & Template
Start from the matching stack-agnostic template in `./templates/`:
- **Level 0 — System Context:** [level0-system-context.puml](./templates/level0-system-context.puml) (`<<system>>` box, actors, provided boundary ports + lollipops, required external ports + ball-and-socket connectors to `<<external>>` systems).
- **Level 1 — Container:** [level1-container.puml](./templates/level1-container.puml) (`<<system>>` boundary enclosing `<<service>>` containers grouped by domain, boundary ports, internal `-(0-` ball-and-socket assembly connectors, `<<external>>` systems, and `<<database>>`).
- **Level 2 — Component:** [level2-component.puml](./templates/level2-component.puml) (top actor + provided lollipop + `portin` on `<<container>>`, internal `<<component>>` boxes wired via `-(0-`, bottom `portout` squares connected via `-(0-` to external `<<service>>`, `<<external>>`, and `<<database>>`).
- **Level 3 — Code (Class Diagram):** [level3-class.puml](./templates/level3-class.puml) (`<<provided>>` interfaces, `<<component>>` classes, `<<required>>` interfaces, and owned domain entities applying SOLID).

Consult [uml-notation-cheatsheet.md](./references/uml-notation-cheatsheet.md) for exact syntax, `skinparam` theme, and layout pitfalls.

### 3. Enforce Core UML 2.x Rules
1. **Component style:** Always include `skinparam componentStyle uml2` so components render with the standard UML 2.x two-tab icon.
2. **Port invariant:** Every interface crossing a `<<system>>` or `<<container>>` boundary **must** attach to a port square (`portin " "` / `portout " "`). Never leave an unconnected port or a portless boundary interface.
3. **Lollipop vs. socket direction:**
   - **Provided interface (lollipop `O`):** attached to the provider.
   - **Required interface (socket `(`):** attached to the consumer.
   - **Assembly connector:** `consumer -(0- provider : IName` (socket on `consumer`, ball on `provider`).
4. **Black-box discipline (Level 2):** Do **not** draw interfaces (`IFoo`, `IFooRepository`) or domain model lists as fake `<<component>>` boxes. Model interfaces as lollipops/assembly connectors, and list owned tables/entities inside the `<<database>>` label (leaving full entity structure for Level 3 Class Diagrams).
5. **Stack-agnostic & ADR-aligned:** Only depict technologies approved by an `Accepted` ADR in `docs/04-adr/`. Before an ADR is accepted, use generic labels (e.g., `Application API`, `Primary Database`, `Object Storage`).
6. **Preserve output filenames:** Omit `<name>` in `@startuml` so the rendered PNG matches the `.puml` basename cleanly (or preserve the exact existing `@startuml <name>` when updating an already-embedded diagram).

### 4. Apply Readability & Layout Patterns
- **Actor separation:** Always use double-dash `--(` / `)--` (never single-dash `-(`) between actors and provided interface lollipops so GraphViz places actors in a clean separate rank without overlapping interface labels.
- **High-fan-out Level 0 diagrams:** When a system exposes many provided interfaces (> 8), repeat the actor cleanly on **both left and right** grouped by functional area (3–4 interfaces per actor instance) with `-[hidden]right-` ordering links to eliminate crossing lines.
- **Dense Level 1 databases:** On multi-service Level 1 diagrams, connect service groups to a single `portout` (`IPersistence`) -> `<<database>>` to avoid crossing lines; show per-service `portout` -> `<<database>>` on Level 2 Component diagrams.
- **Clean legends:** Never put raw Markdown backticks in PlantUML `legend` blocks (they render literally).

### 5. Render to PNG & Validate (PNG-Only)
Render `.puml` files or directories strictly to PNG using `./scripts/render_png.sh`:
```bash
.agents/skills/uml-architecture-diagrams/scripts/render_png.sh path/to/diagram.puml
.agents/skills/uml-architecture-diagrams/scripts/render_png.sh docs/03-architecture/diagrams
```

The script automatically:
1. Selects `~/.local/bin/plantuml` if installed (falling back to `plantuml` in `PATH`).
2. Runs `plantuml -tpng` and enforces exit code `0`.
3. Verifies every generated PNG has width `< 4096px` and height `< 4096px` (preventing PlantUML clipping).

After rendering, **visually inspect** every PNG to verify:
- UML 2.x component icons appear on all components.
- Ports sit cleanly on boundaries with zero orphan ports.
- Socket `(` always faces the requiring side and lollipop `O` faces the providing side.
- Zero leftover `C4_` includes, zero overlapping labels, and zero clipped legends.
