# Demo Node app (Express)

[![Release Node.js app](https://github.com/craig-o-curtis/uhel-devops-with-docker-security-and-optimization/actions/workflows/express-app.yaml/badge.svg)](https://github.com/craig-o-curtis/uhel-devops-with-docker-security-and-optimization/actions/workflows/express-app.yaml)

A hello-world Express app for exercise 3.1, based on the course's `express-app` example and hardened for security.

## Run

```bash
docker compose up -d     # starts the app + Watchtower
```

Open <http://localhost:8080>.

Without Docker (local development):

```bash
pnpm install
node index.js
```

## How it's built

| Job                | Where                                                         |
| ------------------ | ------------------------------------------------------------- |
| Install packages   | `Dockerfile` stage 1: `pnpm install --prod --frozen-lockfile` |
| Start the app      | `Dockerfile`: `CMD ["node", "index.js"]`                      |
| Build + push image | `.github/workflows/express-app.yaml`                          |
| Run + auto-update  | `docker-compose.yaml` (app + Watchtower)                      |

## Security upgrades

Compared with the course example:

| Area            | Course example                    | This version                                                     | Why                                                        |
| --------------- | --------------------------------- | ---------------------------------------------------------------- | ---------------------------------------------------------- |
| Base image      | `node:16`                         | `node:26-alpine`                                                 | Node 16 is end-of-life. Alpine has far fewer packages      |
| Dependencies    | Express 4.18.2                    | Express 5.3.0                                                    | 8 known vulnerabilities (1 critical, 3 high) → 0           |
| Package manager | `npm install`                     | pnpm, in a throwaway build stage                                 | Blocks dependency install scripts. Exact lockfile versions |
| Runtime image   | Includes npm                      | No package manager                                               | npm's bundled `tar` had 22 High vulnerabilities            |
| User            | root                              | `node`                                                           | A compromised app isn't root and can't modify its own code |
| Build context   | `COPY . .`                        | `.dockerignore` allowlist + 3 named files                        | No stray files or secrets in the image                     |
| CI credentials  | Docker Hub password               | 2FA + short-lived, limited access token                          | A leaked token is limited and expires                      |
| CI actions      | Old tags (`@v3`)                  | Latest versions, pinned to commit SHAs                           | A tag can be moved to malicious code; a commit can't       |
| CI permissions  | Default                           | Read-only, no persisted Git credentials                          | A compromised step can't change the repo                   |
| Image metadata  | `latest` only                     | `latest` + commit SHA tag, SBOM, provenance                      | Roll back to any build, trace how it was built             |
| Watchtower      | Updates every container, unpinned | Only the labeled app, pinned `1.25.0`                            | Limits what a malicious pushed image can replace           |
| Port            | `8080` open to the network        | `127.0.0.1:8080` only                                            | Not reachable from other machines                          |
| Container       | Defaults                          | Read-only filesystem, no Linux capabilities, `no-new-privileges` | Limits what a compromised app can do                       |

**Result:** Docker Scout reports **0 critical, 0 high, 0 medium, 0 low** (9 Dec 2026).

Check it yourself:

```bash
docker scout cves registry://craigocurtis/demo-express-app:latest
```
