# DevOps with Docker: Security and Optimization

University of Helsinki MOOC, Fall 2026, chapter 4.

## Contents

| Path                                 | What                                                |
| ------------------------------------ | --------------------------------------------------- |
| `NOTES.md`                           | Study notes                                         |
| `3_1/`                               | **Exercise 3.1:** demo Node.js app + its pipeline   |
| `3_3/` … `3_89/`                     | Exercises 3.3–3.9 (course submission layout)        |
| `code/`                              | Course example apps (from the template)             |
| `tests/`                             | Course tests for 3.3–3.9                            |
| `.github/workflows/express-app.yaml` | Exercise 3.1 pipeline: build and push to Docker Hub |
| `.github/workflows/tests.yml`        | Course tests, run on every push                     |

## Exercise 3.1: Deployment pipeline

```text
git push → GitHub Actions → Docker Hub → Watchtower → updated container
```

1. A push to `main` that changes `3_1/` triggers the workflow.
2. GitHub Actions builds the image for amd64 + arm64 and pushes it to Docker Hub as `craigocurtis/demo-express-app`.
3. Watchtower, running locally, sees the new `latest` image and restarts the app with it.

This version is hardened compared with the course example, and the final image scans with **0 known vulnerabilities**.
See [Demo Node app: security upgrades](3_1/README.md#security-upgrades).

## Project links

- Render cloud application from 1.16 [https://uhel-devops-with-docker.onrender.com/](https://uhel-devops-with-docker.onrender.com/)

## AI usage

I work through the lessons and exercises myself. I use AI (Claude Code) as an assistant:

- **Scaffolding:** generating boilerplate (Dockerfile, compose file, workflow) to match my own architecture and security preferences.
- **Research:** looking up current docs, image versions and CVEs, and comparing options.
- **Scans and reviews:** running vulnerability scans (Docker Scout) and checking the repo for secrets and exposed personal data.

I make every decision. I choose the tools, approve each change and verify the results. Where I diverge from the course on purpose, such as using pnpm instead of npm or hardening the container, those choices are mine and are documented with the reasons.
