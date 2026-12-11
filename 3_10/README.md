# Exercise 3.10: .dockerignore

Image inspected: `devopsdockeruh/dockerignore_exercise` (620 MB). Its Dockerfile runs `COPY . .` and its `.dockerignore` is empty, so everything in the project folder ended up in the image.

## What I found in the image

| Found                                    | Problem                                                                                     |
| ---------------------------------------- | ------------------------------------------------------------------------------------------- |
| `.env` with `API_KEY` and `SECRET`       | Secrets are baked into the image. Anyone who can pull it can read them                      |
| `backup/` with an `.sql` file and a dump | Database backups: in a real project, full user data                                         |
| `.git/` (9 commits)                      | Full history plus the author's name and email, even if the repository were private         |
| `node_modules/` (88 MB)                  | Copied from the developer's machine, then `npm ci` installs it again: stored twice          |
| `documentation/`, `README.md`            | Not needed to run the app                                                                   |
| `tests/`, `.github/`                     | Not needed to run the app, and shows how the project is tested and deployed                 |
| `Dockerfile`, `.dockerignore`            | Build files, not needed inside the image                                                    |

The project's `.gitignore` already excludes `.env`, `node_modules` and `backup`. The developers knew these were private, but `.gitignore` has no effect on `docker build`, so they were copied in anyway.

## Answer: what to add to `.dockerignore`

```text
# secrets
.env
.env.*

# data
backup

# version control
.git

# dependencies (installed inside the image by npm ci)
node_modules

# docs, tests, CI
documentation
README.md
tests
.github

# build files
Dockerfile
.dockerignore
```

- **Privacy:** `.git` (authors, emails, history), `backup` (user data).
- **Security:** `.env` (API keys and secrets), `backup`.
- **Size:** `node_modules` (88 MB, installed twice), docs and tests.

## Also add by default

- Everything in `.gitignore`: logs (`*.log`, `logs`), `dist`, `*.local`, `.npm`, `.eslintcache`, editor folders (`.vscode`, `.idea`, `.DS_Store`).
- Keys and certificates: `*.pem`, `*.key`, `*.crt`.
- Package manager config that can hold registry tokens: `.npmrc` (only if the build doesn't need it).
- Local overrides: `docker-compose*.yml`, `*.override.*`.

Even better: an allowlist. Ignore everything with `*`, then let in only what the build needs (for example `!src/`, `!public/`, `!package.json`, `!package-lock.json`, `!index.html`, `!vite.config.ts`, `!tsconfig*.json`). New files are then private by default, instead of public until someone remembers to exclude them.

Other things noticed in the image, outside `.dockerignore`: `FROM ubuntu:latest` (not pinned), Node installed by piping a script to `bash` as root, no non-root `USER`, and the dev server (`npm run dev`) instead of a production build.

## Applied to this repo

Exercises 3.5–3.7 build with the repo root as context (`docker build -f Dockerfile.frontend ..`). Without a root `.dockerignore`, every build sent the whole repo to Docker, including my real `.env`, `.git`, `tests/` and notes. The Dockerfiles only `COPY` from `code/`, so none of it reached the images, but it shouldn't be sent at all.

I added an allowlist [`.dockerignore`](../.dockerignore) at the repo root:

```text
*
!code/
**/node_modules
**/build
**/.env*
```

| Build context | Size    | Contents                                                       |
| ------------- | ------- | -------------------------------------------------------------- |
| Before        | 26.3 MB | `.env`, `.git`, `.github`, `tests`, notes, every exercise, ... |
| After         | 892 KB  | `code/` only                                                   |

All course tests for 3.5–3.9 still pass. The 3.8/3.9 Dockerfiles keep their own `Dockerfile.*.dockerignore` files, which replace the root one for those builds.

To check what a build context contains:

```sh
printf 'FROM busybox\nCOPY . /ctx\nRUN find /ctx -maxdepth 1 | sort && du -sh /ctx\n' > /tmp/ctx.Dockerfile
docker build --no-cache --progress=plain -f /tmp/ctx.Dockerfile .
```
