# DevOps with Docker: Security and Optimization

University of Helsinki MOOC, Fall 2026, chapter 4.

## Contents

| Path                                 | What                                              |
| ------------------------------------ | ------------------------------------------------- |
| `NOTES.md`                           | Study notes                                       |
| `3_1/`                               | **Exercise 3.1:** demo Node.js app + its pipeline |
| `3_2/`                               | **Exercise 3.2:** deploy the same app to Render   |
| `3_3/` … `3_89/`                     | Exercises 3.3–3.9 (course submission layout)      |
| `code/`                              | Course example apps (from the template)           |
| `tests/`                             | Course tests for 3.3–3.9                          |
| `.github/workflows/express-app.yaml` | 3.1 + 3.2 pipeline: check, push, deploy to Render |
| `.github/workflows/tests.yml`        | Course tests, run on every push                   |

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

## Project links

- Exercise 3.2 on Render: [https://uhel-devops-express-app.onrender.com/](https://uhel-devops-express-app.onrender.com/)
- Exercise 1.16 on Render: [https://uhel-devops-with-docker.onrender.com/](https://uhel-devops-with-docker.onrender.com/)

## AI usage

I work through the lessons and exercises myself. I use AI (Claude Code) as an assistant:

- **Scaffolding:** generating boilerplate (Dockerfile, compose file, workflow) to match my own architecture and security preferences.
- **Research:** looking up current docs, image versions and CVEs, and comparing options.
- **Scans and reviews:** running vulnerability scans (Docker Scout) and checking the repo for secrets and exposed personal data.

I make every decision. I choose the tools, approve each change and verify the results. Where I diverge from the course on purpose, such as using pnpm instead of npm or hardening the container, those choices are mine and are documented with the reasons.
