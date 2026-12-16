# Milestone C Verification Record — Docker Image & Runtime Improvements (Issue #54)

- **Issue:** [#54](https://github.com/AIU-SoftWave/UniCircle/issues/54) (`R6` + §6 measured decision evidence)
- **Date (local / UTC):** `2026-12-16` (`~21:57`–`22:01 EET` / `19:57`–`20:01 UTC`)
- **Branch:** `infra/54-image-runtime-improvements`
- **Linked Specs:** [`ADR-000`](../04-adr/ADR-000-tech-stack.md) · [`src/api/Dockerfile`](../../src/api/Dockerfile) · [`src/api/.dockerignore`](../../src/api/.dockerignore) · [`.agents/rules/docker-compose-standards.md`](../../.agents/rules/docker-compose-standards.md)
- **CSE363 Scope:** `R6` (Docker multi-container solution, image/runtime improvements), `R8` (operational image size/rebuild cost awareness), and §6 research evidence (at least one `[measured]` architectural decision input)
- **Overall Status:** **`Passed`** — all measurements below were executed locally on WSL2 Docker; no AWS deployment or T1–T8 live test is claimed here.

> **Machine / Environment Note (WSL2 local Docker):** `Linux 6.18.58.1-microsoft-standard-WSL2 x86_64` (Ubuntu 26.04 LTS), Docker Engine `29.1.3` using the default local Unix socket `/var/run/docker.sock` (legacy builder; `buildx` is not installed), .NET SDK `10.0.116`. Base images `mcr.microsoft.com/dotnet/sdk:10.0` and `mcr.microsoft.com/dotnet/aspnet:10.0-alpine` were pulled before timing so pull time is excluded from both builds. The baseline Dockerfile lived outside Git in `/tmp/opencode/unicircle-54/` and is not committed.

---

## 1. Improvements Evaluated

| # | Improvement | What changed / implemented | Why it matters |
| :---: | :--- | :--- | :--- |
| **1** | **Multi-stage build with a slim Alpine runtime** | `src/api/Dockerfile` keeps the SDK stage (`mcr.microsoft.com/dotnet/sdk:10.0 AS build`) for restore/publish and copies only the published `/app` output into the runtime stage (`mcr.microsoft.com/dotnet/aspnet:10.0-alpine`). | The compiler, SDK, NuGet cache and build OS layers are not shipped to production. The runtime image drops from the full SDK footprint to the ASP.NET runtime + app only, reducing registry/EBS disk use and image pull/startup cost on Learner Lab `t3.small` hosts (`R6`, `R8`). |
| **2** | **Non-root container execution** | The final stage ends with `USER $APP_UID`; the official `aspnet:10.0-alpine` image defines `APP_UID=1654` (`app`). | Limits the blast radius of an application/container compromise; the process cannot write to root-owned paths or run as UID 0. Matches `.agents/rules/docker-compose-standards.md` rule 5 and the security rationale in `ADR-000`. |
| **3 (optional hardening)** | **Tighter `src/api/.dockerignore`** | Added `**/.git/`, `**/.vs/`, `**/.vscode/`, `**/*.user`, `**/.DS_Store`, and `.env.*` alongside the existing `bin/`, `obj/`, test-project, Markdown and `.env` ignores. | Prevents local IDE/VCS/user files and local env files from ever entering the build context if present; does not change runtime behaviour or the compiled output. No `docker build` slowdown or image-size change was observed. |

> The required Dockerfile improvements were already present from Issue #24; this branch deliberately leaves `src/api/Dockerfile` untouched to avoid conflicting with the concurrent Issue #47 change on the `COPY --from=build` line. Only `.dockerignore` was tightened.

---

## 2. Baseline Definition (Temporary, Not Committed)

Temporary single-stage Dockerfile at `/tmp/opencode/unicircle-54/Dockerfile.baseline`, built with the same `src/api` context:

```dockerfile
FROM mcr.microsoft.com/dotnet/sdk:10.0
WORKDIR /src
COPY UniCircle.Api/UniCircle.Api.csproj UniCircle.Api/
RUN dotnet restore UniCircle.Api/UniCircle.Api.csproj
COPY UniCircle.Api/ UniCircle.Api/
RUN dotnet publish UniCircle.Api/UniCircle.Api.csproj -c Release -o /app --no-restore
WORKDIR /app
EXPOSE 8080
ENTRYPOINT ["dotnet", "UniCircle.Api.dll"]
```

Base-image preparation (not part of either build timing):

```bash
docker pull mcr.microsoft.com/dotnet/sdk:10.0
docker pull mcr.microsoft.com/dotnet/aspnet:10.0-alpine
```

---

## 3. Exact Commands & Raw Outputs (`[measured]`)

### 3.1 Baseline — single-stage `sdk:10.0`, cold build

Command:

```bash
TIMEFORMAT="real %3R s | user %3U s | sys %3S s"
time docker build --no-cache -t unicircle-api:m3-baseline \
  -f /tmp/opencode/unicircle-54/Dockerfile.baseline src/api
```

Raw timing output (`[measured]`):

```text
real 29.838 s | user 0.022 s | sys 0.027 s
```

Raw build log excerpt (`[measured]`):

```text
Sending build context to Docker daemon  41.31kB
Step 1/9 : FROM mcr.microsoft.com/dotnet/sdk:10.0
 ---> 8e275ae10c1e
...
Step 4/9 : RUN dotnet restore UniCircle.Api/UniCircle.Api.csproj
 ---> Running in 93cb882566f5
  Determining projects to restore...
  Restored /src/UniCircle.Api/UniCircle.Api.csproj (in 4.61 sec).
...
Step 9/9 : ENTRYPOINT ["dotnet", "UniCircle.Api.dll"]
 ---> Running in 144a04abfe38
 ---> Removed intermediate container 144a04abfe38
 ---> 1c9bbf982b2d
Successfully built 1c9bbf982b2d
Successfully tagged unicircle-api:m3-baseline
```

### 3.2 Current — multi-stage `sdk:10.0` → `aspnet:10.0-alpine`, cold build

Command:

```bash
TIMEFORMAT="real %3R s | user %3U s | sys %3S s"
time docker build --no-cache -t unicircle-api:m3-current src/api
```

Raw timing output (`[measured]`):

```text
real 27.020 s | user 0.023 s | sys 0.032 s
```

Raw build log excerpt (`[measured]`):

```text
DEPRECATED: The legacy builder is deprecated and will be removed in a future release.
Sending build context to Docker daemon  41.47kB
Step 1/12 : FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
 ---> 8e275ae10c1e
Step 2/12 : WORKDIR /src
 ---> Running in 4c2c1bf9f9cf
...
Step 4/12 : RUN dotnet restore UniCircle.Api/UniCircle.Api.csproj
 ---> Running in 24f607e976a4
  Determining projects to restore...
  Restored /src/UniCircle.Api/UniCircle.Api.csproj (in 4.01 sec).
...
Step 6/12 : RUN dotnet publish UniCircle.Api/UniCircle.Api.csproj -c Release -o /app --no-restore
...
Step 7/12 : FROM mcr.microsoft.com/dotnet/aspnet:10.0-alpine
 ---> 9dd98219c969
Step 8/12 : WORKDIR /app
...
Step 9/12 : COPY --from=build /app .
 ---> 856d077f095c
Step 10/12 : USER $APP_UID
...
Step 12/12 : ENTRYPOINT ["dotnet", "UniCircle.Api.dll"]
 ---> 61664718d3a3
Successfully built 61664718d3a3
Successfully tagged unicircle-api:m3-current
```

### 3.3 Current — warm rebuild after touching one `.cs` file

First, a metadata-only `touch src/api/UniCircle.Api/Program.cs` was tested. The legacy Docker builder reported `Using cache` for every step, so that run completed in `0.480 s` (`[measured]`) without recompiling. To measure a real warm source rebuild, a temporary one-line comment was appended to `src/api/UniCircle.Api/Program.cs` and immediately reverted after the build.

Commands:

```bash
touch src/api/UniCircle.Api/Program.cs
time docker build -t unicircle-api:m3-current src/api   # 0.480 s, all layers cached

printf '\n// temporary measurement cache-bust; reverted immediately\n' >> src/api/UniCircle.Api/Program.cs
TIMEFORMAT="real %3R s | user %3U s | sys %3S s"
time docker build -t unicircle-api:m3-current src/api
# restore original Program.cs from backup; final tagged build rebuilt the original image 61664718d3a3
```

Raw timing output for the source-change rebuild (`[measured]`):

```text
real 12.756 s | user 0.009 s | sys 0.043 s
```

Raw build log excerpt proving the restore layer stayed cached while publish re-ran (`[measured]`):

```text
Step 3/12 : COPY UniCircle.Api/UniCircle.Api.csproj UniCircle.Api/
 ---> Using cache
 ---> 38d19bc57774
Step 4/12 : RUN dotnet restore UniCircle.Api/UniCircle.Api.csproj
 ---> Using cache
 ---> 32a224c7319f
Step 5/12 : COPY UniCircle.Api/ UniCircle.Api/
 ---> 8e776c2efb26
Step 6/12 : RUN dotnet publish UniCircle.Api/UniCircle.Api.csproj -c Release -o /app --no-restore
 ---> Running in e4feb4c43667
  UniCircle.Api -> /src/UniCircle.Api/bin/Release/net10.0/UniCircle.Api.dll
  UniCircle.Api -> /app/
...
Successfully built 1f0d8c7f86d2
Successfully tagged unicircle-api:m3-current
```

The temporary comment was reverted; the final image tag was rebuilt from the original source (`61664718d3a3`) before the remaining checks.

### 3.4 Image sizes

Command:

```bash
docker images --format 'table {{.Repository}}:{{.Tag}}\t{{.Size}}\t{{.ID}}' | grep -E 'REPOSITORY|unicircle-api:m3-'
```

Raw output (`[measured]`):

```text
REPOSITORY:TAG                                SIZE      IMAGE ID
unicircle-api:m3-current                      189MB     61664718d3a3
unicircle-api:m3-baseline                     1.33GB    1c9bbf982b2d
```

### 3.5 Non-root runtime execution proof

Commands:

```bash
docker run --rm --entrypoint id unicircle-api:m3-current
docker run --rm --entrypoint id unicircle-api:m3-baseline
```

Raw output (`[measured]`):

```text
$ docker run --rm --entrypoint id unicircle-api:m3-current
uid=1654(app) gid=1654(app) groups=1654(app),1654(app)

$ docker run --rm --entrypoint id unicircle-api:m3-baseline
uid=0(root) gid=0(root) groups=0(root)
```

### 3.6 Final build acceptance & regression checks

Commands:

```bash
docker build src/api
dotnet build src/api/UniCircle.Api.Tests/UniCircle.Api.Tests.csproj -c Release \
  -p:RunAnalyzersDuringBuild=true -p:EnforceCodeStyleInBuild=true --warnaserror
dotnet test src/api/UniCircle.Api.Tests/UniCircle.Api.Tests.csproj -c Release
```

Raw outputs (`[measured]`):

```text
$ docker build src/api
...
Step 12/12 : ENTRYPOINT ["dotnet", "UniCircle.Api.dll"]
 ---> Using cache
 ---> 61664718d3a3
Successfully built 61664718d3a3

$ dotnet build src/api/UniCircle.Api.Tests/UniCircle.Api.Tests.csproj -c Release \
    -p:RunAnalyzersDuringBuild=true -p:EnforceCodeStyleInBuild=true --warnaserror
Build succeeded.
    0 Warning(s)
    0 Error(s)
Time Elapsed 00:00:03.87

$ dotnet test src/api/UniCircle.Api.Tests/UniCircle.Api.Tests.csproj -c Release
Passed!  - Failed:     0, Passed:    13, Skipped:     0, Total:    13, Duration: 70 ms - UniCircle.Api.Tests.dll (net10.0)
```

**Post-rebase rerun onto `main` after PR #82 / Issue #47 merged (2026-12-16):** all three commands were re-executed on the rebased branch and passed again `[measured]` — `docker build src/api` → `Successfully built b2a2a48d529e` (now 13 Dockerfile steps including Issue #47's `/var/lib/unicircle/keys` layer); `dotnet build ... --warnaserror` → `Build succeeded. 0 Warning(s) 0 Error(s)`; `dotnet test ... -c Release` → `Passed! - Failed: 0, Passed: 49, Skipped: 0, Total: 49`.

---

## 4. Measured Comparison Summary (`[measured]`)

| Metric | Baseline: single-stage `sdk:10.0` | Current: multi-stage `sdk:10.0` → `aspnet:10.0-alpine` + non-root | Change | Evidence |
| :--- | :---: | :---: | :--- | :---: |
| **Image size (`docker images`)** | `1.33GB` | `189MB` | ~86% smaller (~7.0× smaller) | `[measured]` |
| **Cold build (`--no-cache`)** | `29.838 s` | `27.020 s` | `-2.818 s` (~9.4% faster) | `[measured]` |
| **Warm rebuild after `.cs` source change** | Not measured (single-stage baseline) | `12.756 s` (restore layer cached; publish re-ran) | Restore layer reused | `[measured]` |
| **Touch-only metadata rebuild** | Not measured | `0.480 s` (all layers cached by legacy builder) | No code recompiled | `[measured]` |
| **Runtime UID (`--entrypoint id`)** | `uid=0(root)` | `uid=1654(app)` | Non-root enforced | `[measured]` |
| **Automated tests (`dotnet test`)** | — | `13/13` passed | `0` failed | `[measured]` |

**Conclusion (`[measured]`):** The multi-stage Alpine runtime reduces the image size from `1.33GB` to `189MB` (~86% smaller) versus the single-stage `sdk:10.0` baseline, keeps a `12.756 s` warm source rebuild by caching the restore layer, and runs as non-root `app` UID `1654` instead of `root`. If the Alpine runtime size or rebuild time regresses beyond the Learner Lab `t3.small` constraints, revisit the runtime base image selection in `ADR-000`.
