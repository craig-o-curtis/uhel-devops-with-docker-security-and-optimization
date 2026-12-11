# DevOps with Docker: Security and Optimization

University of Helsinki MOOC, Fall 2026, chapter 4.

## Contents

| Path                                 | What                                                  |
| ------------------------------------ | ----------------------------------------------------- |
| `NOTES.md`                           | Study notes                                           |
| `3_1/`                               | **Exercise 3.1:** demo Node.js app + its pipeline     |
| `3_2/`                               | **Exercise 3.2:** deploy the same app to Render       |
| `3_3/`                               | **Exercise 3.3:** builder script (clone, build, push) |
| `3_4/`                               | **Exercise 3.4:** the builder script in a container   |
| `3_5/`                               | **Exercise 3.5:** frontend + backend as non-root      |
| `3_6/`                               | **Exercise 3.6:** smaller frontend + backend images   |
| `3_7/`                               | **Exercise 3.7:** Alpine-based Node and Go images     |
| `3_89/`                              | **Exercises 3.8–3.9:** multi-stage frontend + backend |
| `3_10/`                              | **Exercise 3.10:** what belongs in `.dockerignore`    |
| `.dockerignore`                      | Allowlist build context for 3.5–3.7 (only `code/`)    |
| `code/`                              | Course example apps (from the template)               |
| `tests/`                             | Course tests for 3.3–3.9                              |
| `.github/workflows/express-app.yaml` | 3.1 + 3.2 pipeline: check, push, deploy to Render     |
| `.github/workflows/tests.yml`        | Course tests, run on every push                       |

## Exercise 3.1: Deployment pipeline

```text
git push → GitHub Actions → Docker Hub → Watchtower → updated container
```

1. Every push or PR that changes `3_1/` runs a **check** job: build the image and test it (health check, non-root, no npm). Nothing is pushed.
2. On `main`, if the checks pass, a **release** job builds the image for amd64 + arm64 and pushes it to Docker Hub as `craigocurtis/demo-express-app`.
3. Watchtower, running locally, sees the new `latest` image and restarts the app with it.

This version is hardened compared with the course example, and the final image scans with **0 known vulnerabilities**.
See [Demo Node app: security upgrades](3_1/README.md#security-upgrades).

## Exercise 3.2: Deployment pipeline to a cloud service

**Live app:** [https://uhel-devops-express-app.onrender.com/](https://uhel-devops-express-app.onrender.com/)

```text
git push → GitHub Actions → Docker Hub → Render deploy hook → updated app on Render
```

- **What triggers a deploy:** every push to `main` that changes the app (`3_1/`) or the workflow. Pushes that change only docs don't redeploy, because there's nothing new to deploy.
- **How:** the same GitHub Actions workflow as 3.1 ([express-app.yaml](.github/workflows/express-app.yaml)). After pushing the image to Docker Hub, its last step calls Render's deploy hook with the new image's digest, so Render runs exactly the image that passed the checks. It's a single `curl` call, so no extra third-party Action is needed.
- **Which app:** instead of the 1.16 app, this deploys the hardened Express app from 3.1 to a new Render service. The 1.16 app is left untouched at its own URL (see Project links).

Details and setup: [3_2/README.md](3_2/README.md).

## Exercise 3.3: Builder script

[`3_3/builder.sh`](3_3/builder.sh) clones a GitHub repo, builds the Dockerfile in its root, and pushes the image to Docker Hub:

```sh
./3_3/builder.sh mluukkai/express_app craigocurtis/testing
```

It stops at the first error, so it never pushes after a failed clone or build. It clones into a temp folder that is always deleted afterwards.

## Exercise 3.4: Building images from inside a container

[`3_4/`](3_4/) packages the builder script in an image. The container uses the host's Docker through the mounted socket.

```sh
docker build -t builder 3_4
read -rs DOCKER_PWD && export DOCKER_PWD   # paste an access token; nothing is shown
docker run --rm -e DOCKER_USER=craigocurtis -e DOCKER_PWD \
  -v /var/run/docker.sock:/var/run/docker.sock \
  builder mluukkai/express_app craigocurtis/testing
unset DOCKER_PWD
```

**No Docker Hub credentials are stored for this exercise**: not in the repo, not in a `.env` file, not in GitHub secrets.

- The course test (local and in GitHub Actions) uses fake `git`/`docker` commands with dummy credentials, so it needs none.
- For a real run, the access token is typed into a hidden prompt (`read -rs`) and exists only in that terminal session.
- `-e DOCKER_PWD` with no `=value` passes it from the shell, so it never appears on the command line or in shell history.
- `DOCKER_USER` / `DOCKER_PWD` are the names the course requires. `DOCKER_PWD` holds a revocable **access token**, never the account password.

### Security choices

| Lesson                                       | Here                                                         | Why                                                                                                                                                |
| -------------------------------------------- | ------------------------------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------- |
| Base image `docker:git`                      | `docker:29.10.1-cli`, pinned by digest                       | `docker:git` is a stale tag with 45 critical and 160 high vulnerabilities, plus a full Docker daemon. The CLI image has git, no daemon, 0 critical |
| `-e DOCKER_PWD=password` on the command line | Access token from a hidden prompt, passed as `-e DOCKER_PWD` | Never stored on disk, in history or in CI; the token can be revoked                                                                                |
| (login not specified)                        | `docker login --password-stdin`, `docker logout` on exit     | The token never appears as a command argument or stays saved in the container                                                                      |
| (not covered)                                | `.dockerignore` allowlist: only `builder.sh`                 | Nothing but the script can ever end up in the image                                                                                                |

Mounting `docker.sock` gives the container full control of the host's Docker, which is effectively root. The exercise requires it, so the container is run with `--rm` only when needed, and only for repos I trust.

## Exercises 3.5–3.9: Course example frontend and backend

These exercises build the course's example apps from [`code/`](code/), using the repo root as build context:

```sh
cd 3_7   # or 3_5, 3_6 (for 3_89, see 3.9 below)
docker build -t frontend -f Dockerfile.frontend ..
docker build -t backend -f Dockerfile.backend ..
docker run -d -p 8080:8080 backend
docker run -d -p 5001:5001 frontend   # open http://localhost:5001
```

The frontend runs on port 5001 (5000 is taken by AirPlay on macOS), and the backend allows requests from it with `REQUEST_ORIGIN=http://localhost:5001`.

### 3.5: Non-root user

[`3_5/`](3_5/) builds as root, then switches to `appuser` before starting the app. App files stay owned by root, so the running app can read its code but can't change it.

### 3.6: Smaller images

[`3_6/`](3_6/) keeps the same kind of base images (Ubuntu for the frontend, Go for the backend), joins the build into a single `RUN` and deletes everything not needed at runtime in that same step.

| Image    | 3.5    | 3.6    | What was removed                                        |
| -------- | ------ | ------ | ------------------------------------------------------- |
| Frontend | 622 MB | 220 MB | `src`, `node_modules`, npm cache, `curl`, apt lists     |
| Backend  | 934 MB | 884 MB | All source (incl. `cache/`), Go build cache, Go modules |

The backend stays large because the `golang` base image alone is about 800 MB. Exercises 3.7–3.9 replace it.

Security choices beyond the exercise:

| Course version                  | Here                                      | Why                                                        |
| ------------------------------- | ----------------------------------------- | ---------------------------------------------------------- |
| `ubuntu:20.04`, `golang:1.16`   | `ubuntu:24.04`, `golang:1.25`             | The old versions no longer get security fixes              |
| `npm install -g serve` (latest) | `serve@14.2.8`, pinned                    | A build can't silently pull in a new, possibly bad release |
| `useradd -m appuser`            | `useradd -r -s /usr/sbin/nologin appuser` | System user with no home folder and no login shell         |

Node.js stays on version 16 because the app's `react-scripts 4` doesn't build on newer versions.

### 3.7: Preinstalled Alpine images

[`3_7/`](3_7/) swaps the base images for official ones that already include Node.js or Go, in their small Alpine Linux variants. The manual Node.js install (apt, curl, the NodeSource script run as root) is gone completely.

| Image    | 3.6    | 3.7    | Base image           |
| -------- | ------ | ------ | -------------------- |
| Frontend | 220 MB | 121 MB | `node:16-alpine`     |
| Backend  | 884 MB | 232 MB | `golang:1.25-alpine` |

- **Frontend** runs as the image's built-in `node` user, so no user needs to be created.
- **Backend** creates a system user with Alpine's `adduser -S -D -H -s /sbin/nologin appuser`: no password, no home folder, no login shell.
- The 3.6 cleanup stays: one `RUN`, then delete the source, `node_modules` and build caches.

The backend still contains the whole Go compiler, which isn't needed to run the app. Exercise 3.9 removes it with a multi-stage build.

### 3.8: Multi-stage frontend

[`3_89/Dockerfile.frontend`](3_89/Dockerfile.frontend) builds the app in a Node stage, then copies only the built files into a small nginx image. Node, npm packages and the source never reach the final image.

| Image    | 3.7    | 3.8   |
| -------- | ------ | ----- |
| Frontend | 121 MB | 61 MB |

Lesson vs my adjustments:

| Lesson                                    | Here                                                      | Why                                                                             |
| ----------------------------------------- | --------------------------------------------------------- | ------------------------------------------------------------------------------- |
| `nginx:1.19-alpine` (2020), root, port 80 | `nginxinc/nginx-unprivileged:1.30-alpine`, port 8080      | Current stable nginx, runs as the non-root `nginx` user                         |
| Exercise suggests keeping `serve`         | nginx instead                                             | No Node.js at runtime: half the size and less to attack                         |
| One `COPY` of the whole app               | `package.json` + lock file first, `npm ci`, then the code | Code changes reuse the cached `npm ci` layer, so rebuilds are faster            |
| No `.dockerignore`                        | `Dockerfile.frontend.dockerignore`                        | Local `node_modules`, old builds, `.git` and `.env` files stay out of the build |

Run it with `-p 5001:8080`: the browser still uses port 5001, so the backend's `REQUEST_ORIGIN` doesn't change.

### 3.9: Multi-stage backend

[`3_89/Dockerfile.backend`](3_89/Dockerfile.backend) compiles the Go app in a Go stage, then copies only the finished program into `FROM scratch`, an empty image with no operating system, shell or package manager.

| Image   | 3.7    | 3.9     |
| ------- | ------ | ------- |
| Backend | 232 MB | 13.6 MB |

- `CGO_ENABLED=0` builds a self-contained binary. Without it, the program can't start in an empty image.
- `-trimpath -ldflags="-s -w"` leaves local paths and debug info out of the binary.
- `go.mod` and `go.sum` are copied first, so downloaded modules stay cached between builds.
- Runs as user `10001` (non-root). `scratch` has no tool to create users, so a number is used.
- No shell means an attacker who gets in has no tools. The tradeoff: debugging is through `docker logs` only.

```sh
cd 3_89
docker build -t backend -f Dockerfile.backend ..
docker build -t frontend -f Dockerfile.frontend ..
docker run -d -p 8080:8080 backend
docker run -d -p 5001:8080 frontend   # open http://localhost:5001
```

### Image sizes, 3.5 → 3.9

| Image    | 3.5    | 3.6    | 3.7    | 3.8 / 3.9 |
| -------- | ------ | ------ | ------ | --------- |
| Frontend | 622 MB | 220 MB | 121 MB | 61 MB     |
| Backend  | 934 MB | 884 MB | 232 MB | 13.6 MB   |

## Project links

- Exercise 3.2 on Render: [https://uhel-devops-express-app.onrender.com/](https://uhel-devops-express-app.onrender.com/)
- Exercise 1.16 on Render: [https://uhel-devops-with-docker.onrender.com/](https://uhel-devops-with-docker.onrender.com/)

## AI usage

I work through the lessons and exercises myself, using AI (Claude Code) as an assistant:

- **Explaining:** walking through exercises and concepts I'm unsure about (multi-stage builds, file permissions, Alpine vs Ubuntu).
- **Drafting:** first versions of Dockerfiles, workflows and docs, which I review, edit and trim.
- **Research:** current docs, image versions and CVEs, and comparing options.
- **Testing and checks:** running the course tests locally, debugging CI failures, vulnerability scans (Docker Scout), and checking the repo for secrets and personal data.

I make every decision. I choose the tools, approve each change and verify the results. Where I diverge from the course on purpose, such as newer pinned base images, non-root users or nginx instead of `serve`, those choices are mine and are documented with the reasons.
