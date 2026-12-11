# DevOps with Docker, Fall 2026 - Security and Optimization

## 4.1 Official Images and trust

### Key takeaways

- **"Official" ≠ safe.** It's a label, approved via PRs to [docker-library/official-images](https://github.com/docker-library/official-images).
- **Builds are public**, so you can verify them. Ubuntu = `FROM scratch` + `ADD` one tarball.
- **Every image has vulnerabilities.** What matters is severity and whether a fix exists.

### Checking an image

#### 1. Scan ⭐ main check

```bash
docker scout cves registry://ubuntu:24.04                                # all
docker scout cves --only-severity critical,high registry://ubuntu:24.04  # serious only
```

```text
   0C     1H     0M     0L  glibc 2.39-0ubuntu8.12   ← package + version in the image
    ✗ HIGH CVE-2026-136270                           ← severity + ID
      Fixed version  : 2.39-0ubuntu8.13              ← fix exists (or "not fixed")
```

- **Critical/High** → act. Medium/Low → normal.
- **Fixed version** = a newer version of that _package_ (not of Ubuntu). `apt-get upgrade` gets it.

#### 2. Get the digest

```bash
docker buildx imagetools inspect ubuntu:24.04
```

- `Name` has `library/` → official.
- Copy the top `Digest:`. Tags move, digests don't.

#### 3. Check build steps (optional)

```bash
docker buildx imagetools inspect ubuntu:24.04 --format '{{json .Image}}'
```

- Steps match the Dockerfile, nothing extra.
- No `User` → runs as root.

#### 4. Pull by digest

```bash
docker pull ubuntu@sha256:<digest>
```

### Example: ubuntu:24.04 (9 Dec 2026)

- 0 Critical, **1 High** (glibc, fix available), 37 Medium, 3 Low
- Runs as **root**
- All vulnerabilities are in the one `ADD` layer

Fix in your Dockerfile:

```dockerfile
FROM ubuntu:24.04@sha256:168a88cc61bdd95c8f871e3903d4e0a525e340c2b28a70dadd6d1503ecc7c391
RUN apt-get update && apt-get upgrade -y   # 1 High → 0 (tested)
USER ubuntu                                # not root
```

### Other commands

```bash
docker scout cves ubuntu@sha256:<digest>        # scan a pulled image
docker image history --no-trunc ubuntu:24.04    # build steps (bottom = first)
docker image ls --digests                       # local images + digests
```

- `<missing>` in history is normal: step IDs aren't included when you pull.

### Troubleshooting

- `unsupported scheme: registry` → update Docker Desktop.
- Local digest ≠ Docker Hub page digest → normal (Hub shows one platform's digest).

## Coming up in chapter 4

- Not running as root
- Smaller images (Alpine vs Ubuntu)

## 4.2 Deployment pipelines

### Watchtower

Watches your running containers, pulls new images, restarts them.

**Risks:**

- Needs `/var/run/docker.sock` → full control of Docker (= root).
- Auto-deploys whatever gets pushed. Hacked Docker Hub account = their code runs on your machine.
- `containrrr/watchtower` is **archived** (Dec 2025) and **broken on Docker 29+** (`client version 1.25 is too old`).

**Safe enough for the exercise if:**

- Use the maintained fork `nickfedor/watchtower` (the lesson already does).
- Watch only your container (pass its name), not everything.
- Docker Hub: 2FA on, CI uses an access token, not your password.
- Stop it when done: `docker rm -f watchtower`.

### Repo: one repo for everything

This repo is also the **submission repo**: it holds the course template (`tests/`, `code/`, `3_3/` … `3_89/`, `.github/workflows/tests.yml`) plus our own folders.

| Exercise                   | Folder                                          |
| -------------------------- | ----------------------------------------------- |
| 3.1 pipeline               | `3_1/` (+ `.github/workflows/express-app.yaml`) |
| 3.2 cloud deploy           | `3_2/` (to do)                                  |
| 3.3+ scripts & Dockerfiles | `3_3/` … `3_89/` (auto-tested)                  |

- Tests find files from the repo root (`3_3/builder.sh`, …), so extra folders don't affect them.
- `tests.yml` runs every test on every push: tests for unfinished exercises fail until they're done.

### 3.1 progress

| #   | Step                                                | Status |
| --- | --------------------------------------------------- | ------ |
| 1   | Docker Hub: 2FA, token, `demo-express-app` repo     | ✅     |
| 2   | GitHub: `DOCKERHUB_TOKEN` secret + username var     | ✅     |
| 3   | Harden app + Dockerfile (0C 0H 0M 0L)               | ✅     |
| 4   | Workflow `.github/workflows/express-app.yaml`       | ✅     |
| 5   | `docker-compose.yaml`: app + locked-down Watchtower | ✅     |
| 6   | Push, test the pipeline, stop Watchtower            | ✅     |

- **Only 1 submission try.** Repo is public, so no collaborator needed.

### How the pipeline works

```text
git push → GitHub Actions builds the Dockerfile → Docker Hub → Watchtower → new container on my Mac
```

| Job                | Done by                                                     |
| ------------------ | ----------------------------------------------------------- |
| Install packages   | Dockerfile stage 1: `pnpm install --prod --frozen-lockfile` |
| Start the app      | Dockerfile: `CMD ["node", "index.js"]`                      |
| Build + push image | Workflow (no Node/pnpm needed, only Docker)                 |
| Run it locally     | `docker compose up -d`                                      |
| Update it          | Watchtower polls Docker Hub, restarts on a new `latest`     |

### 3.1: where we diverge from the lesson (and why)

| Lesson                 | Us                                              | Why                                                         |
| ---------------------- | ----------------------------------------------- | ----------------------------------------------------------- |
| Docker Hub password    | 2FA + token (Read & Write, 30 days)             | Watchtower trusts Docker Hub. Leaked token = limited        |
| Username as a secret   | Username = variable, token = secret             | Only real secrets in secrets                                |
| `node:16`              | `node:26-alpine`                                | 16 gets no security fixes. Alpine = fewer packages          |
| Express 4.18.2         | Express 5.3.0                                   | 8 vulns (1 critical) → 0                                    |
| `npm install`          | pnpm, in a throwaway build stage                | Blocks package install scripts. Exact versions only         |
| npm in the image       | npm deleted                                     | Its `tar` had 22 High. Not needed at runtime                |
| Runs as root           | `USER node`                                     | Hacked app ≠ root. Can't modify its own code                |
| `COPY . .`             | `.dockerignore` allowlist, 3 named files        | No stray files (e.g. `.env`) in the image                   |
| Actions `@v3`, `@v6`   | Latest, pinned to a commit SHA                  | Tags can be moved to bad code. Commits can't                |
| Default permissions    | `permissions: contents: read`                   | A bad step can't change the repo                            |
| Checkout keeps a token | `persist-credentials: false`                    | No GitHub token left on the build machine                   |
| amd64 image only       | `linux/amd64,linux/arm64` (QEMU)                | Runs on Apple Silicon                                       |
| Just `latest` tag      | `latest` + commit SHA tag, SBOM, provenance     | Roll back to any version. Scout can trace the build         |
| Watchtower updates all | Only the labeled app, pinned `1.25.0`           | Limits what a bad image can replace                         |
| Port open to network   | `127.0.0.1:8080` only                           | Not reachable from other machines                           |
| Container defaults     | Read-only, no capabilities, `no-new-privileges` | Limits what a hacked app can do                             |
| Node as PID 1          | `init: true`                                    | Updates restart in 0.4s, not 30s (Node ignored stop signal) |

**Result:** final image scans **0C 0H 0M 0L**.

**Docker Hub token:** app.docker.com → Account settings → Personal access tokens. Delete it after the course.

Check the express app after ci job

```bash
docker scout cves --only-severity critical,high registry://craigocurtis/demo-express-app:latest
```

start in watchtower

```bash
cd 3_1
docker compose up -d
```

Check `localhost:8080`

Stop with `docker compose stop watchtower && docker compose stop express-app`

## Git email privacy

Every commit records the author's email. On a public repo, **anyone can read it** (e.g. add `.patch` to a commit URL). Spammers scrape these.

### Prevent it (once)

1. GitHub → Settings → Emails → tick **Keep my email addresses private** and **Block command line pushes that expose my email**.
2. Use GitHub's private address for commits:

```bash
git config --global user.email "ID+username@users.noreply.github.com"   # exact address is shown on that Settings page
git log -1 --format='%ae'                                            # check
```

### Remove it from existing history

```bash
git bundle create backup.bundle --all                       # backup first
echo 'Name <ID+username@users.noreply.github.com> <old@gmail.com>' > mailmap
git filter-repo --mailmap mailmap --refs main other-branch --force
git push --force-with-lease origin main other-branch
```

- Changes every commit SHA. Anyone else with a clone must re-clone.
- **Pull requests keep their own copy** of the old commits. Only GitHub Support (or deleting the repo) removes those.
- Assume the old email was already scraped. Rewriting stops future exposure, it can't undo past exposure.

### Review tips

- Make a script executable: `chmod +x dir/script-name.sh` (git keeps the flag).

## Building images from inside a container

### 3.3: builder script (`3_3/builder.sh`)

`./builder.sh <github-owner/repo> <dockerhub-user/repo>`: clone → build → push.

- `set -eu`: stop on the first error (never push after a failed build).
- `mktemp -d` + `trap … EXIT`: unique temp folder, always deleted.
- `git clone --depth 1 "https://github.com/$1"`: latest commit only.
- Quote every variable. `#!/bin/sh`, not bash (3.4's Alpine image may not have bash).
- Test: `bash tests/test_3_03_builder_script.sh`. It fakes `git`/`docker`, so nothing is really pushed.

### 3.4: the same script inside a container (`3_4/`)

The container gets the host's Docker by mounting the socket: `-v /var/run/docker.sock:/var/run/docker.sock`.

#### Security audit of the lesson

| Lesson does                   | Risk                                                                       | Our fix                                                                |
| ----------------------------- | -------------------------------------------------------------------------- | ---------------------------------------------------------------------- |
| Mounts `docker.sock`          | Container controls host Docker = root on the host. `:ro` does NOT limit it | Unavoidable here. `--rm`, run only when needed, trusted repos only     |
| `-e DOCKER_PWD=password_here` | Password in shell history, `ps`, `docker inspect`                          | Token typed into a hidden prompt, passed as `-e DOCKER_PWD` (no value) |
| Real password                 | Can't revoke without changing your password                                | Separate Read & Write token, delete after the course                   |
| Base image `docker:git`       | Stale tag: **45 critical, 160 high**; ships a full Docker daemon           | `docker:29.10.1-cli` pinned by digest: **0 critical, 7 high**          |
| Builds any repo's Dockerfile  | Its commands run on your Docker                                            | Only build repos you trust                                             |
| (login not covered)           | Password as a command argument leaks                                       | `docker login --password-stdin`, `docker logout` on exit               |

- The 7 high in `docker:cli` are in Docker's own Go tools: 5 have no fix yet, 2 need a new Docker release.
- Non-root user: skipped. With the socket mounted the container is root-equivalent anyway.
- `.dockerignore` allowlist (`*`, `!builder.sh`): only the script goes into the image.
- **No credentials stored** for 3.4: not in the repo, `.env` or GitHub secrets. The course test uses dummy values.

#### Run it

```sh
bash tests/test_3_04_dockerized_builder.sh   # course test (needs Docker running)

docker build -t builder 3_4
read -rs DOCKER_PWD && export DOCKER_PWD   # paste an access token; nothing is shown
docker run --rm -e DOCKER_USER=craigocurtis -e DOCKER_PWD \
  -v /var/run/docker.sock:/var/run/docker.sock \
  builder mluukkai/express_app craigocurtis/testing
unset DOCKER_PWD
```

- Check an image before using it: `docker scout quickview registry://docker:git`.

## Optimized project (3.5–3.9)

### 3.5: Non-root user (`3_5/`)

**TL;DR:** build as root, then switch to a normal user right before `CMD`.

```Dockerfile
# ... install + build as root ...
RUN useradd -m appuser
USER appuser
CMD [...]
```

- No `chown`: the app can run its files but not change them.
- Alpine: `adduser -D appuser`. `node` images: `USER node`. `scratch`: `USER 10001`.
- Check: `docker exec <container> id -u` must not be `0`.
- Test: `bash tests/test_3_05_nonroot_dockerfiles.sh`.

#### `chown` vs `chmod`

Every file has an **owner** and **permissions** (what the owner, the group and everyone else may do).

| Command | Changes                | Example                         | Meaning                                   |
| ------- | ---------------------- | ------------------------------- | ----------------------------------------- |
| `chown` | **who** owns the file  | `chown appuser .`               | `appuser` now owns the current folder     |
| `chmod` | **what** people can do | `chmod a+rx /usr/local/bin/app` | everyone (`a`) can read (`r`) + run (`x`) |

- `chown` = **ch**ange **own**er. `chmod` = **ch**ange **mod**e (permissions).
- `chmod` letters: `u` owner, `g` group, `o` others, `a` all. `r` read, `w` write, `x` execute (run a file / enter a folder). `+` adds, `-` removes.
- Numbers mean the same: `chmod 755` = owner `rwx`, everyone else `r-x`. `644` = owner `rw-`, everyone else `r--`.
- See both: `ls -l` → `-rwxr-xr-x 1 root root ... app` = permissions, then owner, then group.

In Dockerfiles:

- `chmod a+x` after downloading a program: files arrive without the "run" permission.
- `chown appuser <folder>` only for a folder the app must **write** to (yt-dlp saving videos to `/mydir`).
- Our 3.5/3.6 apps only read their files, so no `chown`: root owns them, `appuser` can read and run them but not change them.

### 3.6: Optimizing images

**TL;DR:** smaller image = faster pulls + less to attack. Same `yt-dlp` image, step by step:

| Step                                        | Size   |
| ------------------------------------------- | ------ |
| Lesson start: Ubuntu, one `RUN` per command | 869 MB |
| Merge `RUN`s into one                       | 866 MB |
| + delete apt lists, purge `curl`            | 803 MB |
| + `--no-install-recommends` (ours)          | 575 MB |
| Alpine + `pip install` (ours, best)         | 195 MB |

#### Rules

1. **One `RUN` per job, cleanup in the same `RUN`.** A file deleted in a later `RUN` still sits in the earlier layer.
2. **Install only what you need:** `apt-get install --no-install-recommends`, `apk add --no-cache`.
3. **Remove build tools after use:** `apt-get purge -y --auto-remove curl`.
4. **Small base image:** `alpine` or `slim`. Never `:onbuild` or the full image.
5. **Multi-stage** (3.8/3.9): build in a big image, copy only the result into a small one (`alpine`, `scratch`).
6. **Pin versions** (`yt-dlp==2026.12.06`), not `latest`: builds repeat the same way.

#### Best Ubuntu version (575 MB)

```Dockerfile
FROM ubuntu:24.04
WORKDIR /mydir
RUN apt-get update && \
    apt-get install -y --no-install-recommends ca-certificates curl python3 ffmpeg && \
    curl -fL https://github.com/yt-dlp/yt-dlp/releases/download/2026.12.06/yt-dlp -o /usr/local/bin/yt-dlp && \
    chmod a+rx /usr/local/bin/yt-dlp && \
    apt-get purge -y --auto-remove curl && \
    rm -rf /var/lib/apt/lists/* && \
    useradd -m appuser && \
    chown appuser .
USER appuser
ENTRYPOINT ["/usr/local/bin/yt-dlp"]
```

- `curl -f`: fail on a 404 instead of saving the error page as the program.
- `chown appuser .` is needed here: yt-dlp writes downloads into `/mydir`.

#### Most optimized (195 MB)

```Dockerfile
FROM python:3.13-alpine
WORKDIR /mydir
# --no-cache: don't keep apk's package list in the image (see 3.7 below)
RUN apk add --no-cache ffmpeg && \
    # --no-cache-dir: same idea for pip, don't keep downloaded packages
    pip install --no-cache-dir yt-dlp==2026.12.06 && \
    adduser -D appuser && \
    chown appuser .
USER appuser
ENTRYPOINT ["yt-dlp"]
```

- No `curl` at all: `pip` downloads over HTTPS and checks the package.
- Check sizes: `docker image ls`. Find the big layer: `docker image history <image>`.

#### Builder pattern (Go example, for 3.9)

```Dockerfile
FROM golang:alpine AS build
WORKDIR /app
COPY . .
# CGO_ENABLED=0 = pure Go, no C libraries: the binary needs nothing else to run
RUN CGO_ENABLED=0 go build -o goapp

# scratch = a totally empty image (no shell, no OS files, nothing to attack)
FROM scratch
COPY --from=build /app/goapp /goapp
# 10001 = any non-root user id (root is 0). scratch has no useradd, so use a number
USER 10001
EXPOSE 8080
ENTRYPOINT ["/goapp"]
```

- **`CGO_ENABLED=0`:** Go normally links some C system libraries (for DNS, for example). `scratch` has none, so a binary built with C libraries fails to start there. `0` turns that off, so the binary is self-contained.
- **`scratch`:** the final image holds only `goapp`, a few MB. No shell either, so `docker exec ... sh` won't work. That's the point: an attacker gets no tools.
- **`10001`:** a made-up user id. It doesn't need to exist in `/etc/passwd`: Docker just runs the process with that number. Anything except `0` is non-root. A high number avoids clashing with real users on the host (those start at 1000).
- Use `COPY`, not `ADD` (`ADD` can also fetch URLs and unpack archives, which is surprising). Write `ENTRYPOINT`/`CMD` as `["a", "b"]` (exec form), so the app gets stop signals directly.

#### Exercise 3.6: our frontend + backend (`3_6/`)

**TL;DR:** same base images (Ubuntu / Go), one `RUN`, delete what's not needed at runtime **in that same `RUN`**.

| Image    | 3.5    | 3.6    |
| -------- | ------ | ------ |
| Frontend | 622 MB | 220 MB |
| Backend  | 934 MB | 884 MB |

Frontend:

- `COPY` + `ENV` moved **above** the single `RUN` (the build needs the code and `REACT_APP_BACKEND_URL`).
- `--no-install-recommends`: biggest saving. Needs `ca-certificates` added so `curl` trusts HTTPS.
- `npm ci`: installs exactly what's in `package-lock.json`.
- After the build, delete `src`, `node_modules`, the npm cache, `curl` and the apt lists. Only `build/` + `serve` are left.
- Downside: any code change re-runs the whole install (no layer caching). Fine here, multi-stage (3.8) fixes it.

Backend:

- `go build -o /usr/local/bin/server`, then `rm -rf /myproject/*`: all source gone, including `cache/`.
- Also delete Go's build cache (`/root/.cache`) and modules (`/go/pkg/mod`).
- Still big: the `golang` image itself is ~800 MB. 3.7 (Alpine) and 3.9 (`scratch`) fix that.

Security extras (beyond the exercise):

- Newer bases: `ubuntu:24.04`, `golang:1.25` (20.04 and 1.16 get no more fixes). Costs ~35 MB / ~77 MB.
- `serve@14.2.8` pinned: a global install of "latest" can pull in a hijacked release.
- `useradd -r -s /usr/sbin/nologin appuser`: system user, no home folder, no login shell.
- **Kept on purpose:** Node 16 (`react-scripts 4` needs it), `curl | bash` for NodeSource (the course's install, gone in 3.7).
- Not pnpm: the app has `package-lock.json` (npm). pnpm would pick fresh versions and could break the old build.

Test: `bash tests/test_3_06_optimized_images.sh`. It checks the base images, 1 `RUN` in the frontend, no `/myapp/src` and no `/myproject/cache`, then presses the button.

### 3.7: Alpine + preinstalled images

**TL;DR:** swap the base image for a tiny one. Same `yt-dlp` image:

| Base                                | Size   |
| ----------------------------------- | ------ |
| `ubuntu:24.04` (lesson, cleaned up) | 803 MB |
| `alpine:3.21` + `apk add python3`   | 176 MB |
| `python:3.12-alpine` (Python ready) | 181 MB |

**Alpine** = ~8 MB Linux. Small because it uses `musl` (instead of `glibc`) and `busybox` (one small program for all the basic commands). Catch: some software built for normal Linux doesn't run on it.

#### Alpine version

```Dockerfile
FROM alpine:3.21

WORKDIR /mydir

# apk = Alpine's package manager (like apt-get on Ubuntu). add = install
# --no-cache = download the package list, use it, then throw it away.
#   Same result as Ubuntu's "apt-get update ... && rm -rf /var/lib/apt/lists/*",
#   but in one flag: no "apk update" before, no cleanup after
RUN apk add --no-cache curl ffmpeg python3 ca-certificates && \
    curl -L https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp -o /usr/local/bin/yt-dlp && \
    chmod a+x /usr/local/bin/yt-dlp && \
    # no useradd on Alpine. -D = no password, don't ask questions
    adduser -D appuser && \
    chown appuser . && \
    # apk del = uninstall (curl was only needed for the download)
    apk del curl

USER appuser

ENTRYPOINT ["/usr/local/bin/yt-dlp"]
```

```bash
docker build -t yt-dlp:alpine-3.21 -f Dockerfile.alpine .
docker run -v "$(pwd):/mydir" yt-dlp:alpine-3.21 <video-url>
docker image history yt-dlp:alpine-3.21   # which layer is big
```

- Package names are mostly the same as Ubuntu. Look them up: [pkgs.alpinelinux.org](https://pkgs.alpinelinux.org/packages).
- Lesson's version downloads `latest` with `curl -L` (no `-f`). Better: pin the version, `curl -fL` (see 3.6's "Most optimized").

#### Preinstalled environment: `python:3.12-alpine`

Same Dockerfile, two changes: `FROM python:3.12-alpine`, and drop `python3` from `apk add` (already in the image).

- 5 MB bigger than installing Python yourself, but less to maintain: the image's makers keep Python set up and updated.
- Same idea for other languages: `node:16-alpine`, `golang:1.25-alpine`.

#### Tags: publish variants side by side

```bash
docker image tag yt-dlp:alpine-3.21 <username>/yt-dlp:alpine-3.21
docker image push <username>/yt-dlp:alpine-3.21

# or replace :latest (careful: people using it get Alpine instead of Ubuntu)
docker image tag yt-dlp:python-alpine <username>/yt-dlp
docker image push <username>/yt-dlp
```

- No tag = `:latest`. It just means "last one pushed", not "newest version" or "stable". Pin real tags in `FROM`.

#### Exercise 3.7: our frontend + backend (`3_7/`)

**TL;DR:** official images with Node / Go already installed, Alpine flavor. No more installing Node by hand.

| Image    | 3.6    | 3.7    | Base                 |
| -------- | ------ | ------ | -------------------- |
| Frontend | 220 MB | 121 MB | `node:16-alpine`     |
| Backend  | 884 MB | 232 MB | `golang:1.25-alpine` |

Frontend:

```Dockerfile
FROM node:16-alpine
WORKDIR /myapp
COPY code/example-frontend .
ENV REACT_APP_BACKEND_URL=http://localhost:8080
RUN npm ci && \
    npm run build && \
    npm i -g serve@14.2.8 && \
    rm -rf src node_modules /root/.npm
# the node image already has a non-root user called "node" (uid 1000)
USER node
EXPOSE 5001
CMD ["serve", "-s", "-l", "5001", "build"]
```

- Gone: `apt-get`, `curl`, the NodeSource `curl | bash` script. The test fails if `apt` or `nodesource` appears anywhere.
- Node must stay 16 (`node:16-alpine`): `react-scripts 4` breaks on newer Node.

Backend: same as 3.6, only two lines change:

```Dockerfile
FROM golang:1.25-alpine
...
    adduser -S -D -H -s /sbin/nologin appuser
```

| `adduser` flag     | Meaning                            | Ubuntu `useradd` equivalent |
| ------------------ | ---------------------------------- | --------------------------- |
| `-S`               | system user                        | `-r`                        |
| `-D`               | no password, no questions          | (default)                   |
| `-H`               | no home folder                     | (default with `-r`)         |
| `-s /sbin/nologin` | no login shell (`/sbin` on Alpine) | `-s /usr/sbin/nologin`      |

- Still 232 MB: the Go compiler is in the image, but the app only needs the binary. 3.9 fixes it (`FROM scratch`).

Test: `bash tests/test_3_07_prebuilt_images.sh`. Checks `node:16*alpine*`, `golang:*alpine*`, no `apt`/`nodesource`, non-root (frontend uid 1000, backend uid 100), then presses the button. Passes locally.

### 3.8: Multi-stage builds

**TL;DR:** build in a big image with all the tools, then copy **only the result** into a small, clean image. The tools never reach production.

```text
Stage 1 "build": compiler, dev deps, source  ──(COPY --from=build)──▶  Stage 2: runtime + built files only
```

- Each `FROM` starts a new stage. Only the **last** stage becomes the image.
- `FROM ... AS build` names a stage. `COPY --from=build <src> <dest>` copies files out of it.
- `--from` also works with any image: `COPY --from=nginx:1.30-alpine /etc/nginx/nginx.conf .`
- Build just one stage (to debug it): `docker build --target build -t app:build .`
- Smallest + safest last stage: `scratch` (empty). Fine for a Go binary (3.9), not for a website (needs a web server).

#### Lesson example (Jekyll → nginx), adjusted

```Dockerfile
FROM ruby:3 AS build-stage
WORKDIR /usr/app
RUN gem install jekyll && jekyll new . && jekyll build

FROM nginx:1.19-alpine
COPY --from=build-stage /usr/app/_site/ /usr/share/nginx/html
```

- 1.57 GB (Ruby) → 35 MB (nginx + HTML).
- `docker build -t jekyll:nginx . && docker run -p 8080:80 jekyll:nginx`
- No `CMD` needed: the nginx image already has one. (Don't add the Jekyll `CMD`: Ruby isn't in the nginx stage.)
- Outdated: `nginx:1.19` is from 2020 and runs as root on port 80. Modern version below.

#### Modern example: SvelteKit 3 static site → unprivileged nginx

Tested: build stage 384 MB → final image **60 MB**, runs as uid 101.

```sh
npx sv create my-site --template minimal --types ts \
  --add sveltekit-adapter="adapter:static" --install pnpm
cd my-site
echo 'export const prerender = true;' > src/routes/+layout.ts   # build every page to HTML
```

`Dockerfile`:

```Dockerfile
# ---- build stage: Node, pnpm, all dev dependencies ----
FROM node:26.15-alpine AS build
WORKDIR /app
RUN npm install -g pnpm@12.18.0
# package files first: deps are only re-installed when these change
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml ./
RUN pnpm install --frozen-lockfile
COPY . .
RUN pnpm build

# ---- final stage: nginx + the built files, nothing else ----
FROM nginxinc/nginx-unprivileged:1.30-alpine
COPY --from=build /app/build /usr/share/nginx/html
EXPOSE 8080
```

`.dockerignore`:

```text
node_modules
.svelte-kit
build
.git
.env*
```

```sh
docker build -t my-site .
docker run --rm -p 8080:8080 my-site   # http://localhost:8080
```

Why it's better than the lesson:

| Lesson                         | Modern                                    | Why                                                     |
| ------------------------------ | ----------------------------------------- | ------------------------------------------------------- |
| `nginx:1.19-alpine` (2020)     | `nginxinc/nginx-unprivileged:1.30-alpine` | Current stable, runs as non-root on port 8080           |
| `RUN gem install jekyll` (any) | `pnpm install --frozen-lockfile`          | Exact versions from the lock file, fails if out of sync |
| Everything in one `COPY`/`RUN` | Package files copied first                | Layer cache: code edits don't re-download dependencies  |
| No `.dockerignore`             | `.dockerignore`                           | Local `node_modules`, `.env` secrets, `.git` stay out   |

- `adapter-static` + `prerender = true`: every page becomes a plain HTML file in `build/`. No Node server needed at runtime.
- Need server code (form actions, API routes)? Use `adapter-node` instead, and a `node:26-alpine` last stage running `node build`.
- SvelteKit 3: the adapter is set in `vite.config.ts` (it used to be `svelte.config.js`).

#### Exercise 3.8: multi-stage frontend (`3_89/Dockerfile.frontend`)

What the test checks in the **last stage**: a `COPY --from=`, no `npm install` (except `-g`), no `npm run build`, no `COPY code/example-frontend`, and a non-root `USER`.

Feedback for the course: please use more modern tech. Jekyll + `nginx:1.19` is very legacy.

### 3.9: Multi-stage backend → `FROM scratch` (`3_89/Dockerfile.backend`)

**TL;DR:** Go compiles to one file. Build it in the Go image, copy just that file into an **empty** image.

| Image   | 3.7    | 3.9     |
| ------- | ------ | ------- |
| Backend | 232 MB | 13.6 MB |

```Dockerfile
FROM golang:1.25-alpine AS build
WORKDIR /src
# modules first: cached until go.mod / go.sum change
COPY code/example-backend/go.mod code/example-backend/go.sum ./
RUN go mod download
COPY code/example-backend .
# CGO_ENABLED=0 = self-contained binary (required for scratch)
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /server

# scratch = empty image: no OS, no shell, no package manager
FROM scratch
COPY --from=build /server /server
ENV PORT=8080
ENV REQUEST_ORIGIN=http://localhost:5001
# no adduser in scratch: any non-zero number = non-root
USER 10001
EXPOSE 8080
ENTRYPOINT ["/server"]
```

| Part                     | Meaning                                                                  |
| ------------------------ | ------------------------------------------------------------------------ |
| `CGO_ENABLED=0`          | No C libraries. Without it the binary crashes on `scratch` ("not found") |
| `-trimpath`              | Leaves my local folder paths out of the binary                           |
| `-ldflags="-s -w"`       | Strips debug info: smaller binary                                        |
| `ENV` in the last stage  | Settings belong to the image that runs, not the build stage              |
| `ENTRYPOINT ["/server"]` | Exec form is a must: there's no shell to run `CMD server`                |

Living with `scratch`:

- No shell: `docker exec ... sh` fails. Debug with `docker logs <container>`.
- No CA certificates: fine here (only plain-HTTP Redis/Postgres). An app calling **HTTPS** APIs needs them copied in: `COPY --from=build /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/`.
- No time zone data: Go can embed it with `-tags timetzdata` if the app needs it.
- Alternative with the same idea + those basics: `gcr.io/distroless/static` (certs, tzdata, `nonroot` user, still no shell).

Test: `bash tests/test_3_09_multistage_backend.sh`. Checks the last `FROM` is `scratch`, `COPY --from=` in it, no `go build` / source in it, the container stays up (catches missing `CGO_ENABLED=0`), then presses the button with the 3.8 frontend. `REQUEST_ORIGIN`'s port must match where the frontend is published (5001).
