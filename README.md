# DevOps with Docker: Security and Optimization

University of Helsinki MOOC, Fall 2026, chapter 4.

## Contents

| Path                                 | What                                              |
| ------------------------------------ | ------------------------------------------------- |
| `NOTES.md`                           | Study notes                                       |
| `projects/express-app/`              | **Exercise 3.1:** demo Node.js app + its pipeline |
| `.github/workflows/express-app.yaml` | Exercise 3.1 GitHub Actions workflow              |

## Exercise 3.1: Deployment pipeline

```text
git push → GitHub Actions → Docker Hub → Watchtower → updated container
```

1. A push to `main` that changes `projects/express-app/` triggers the workflow.
2. GitHub Actions builds the image for amd64 + arm64 and pushes it to Docker Hub as `craigocurtis/demo-express-app`.
3. Watchtower, running locally, sees the new `latest` image and restarts the app with it.

This version is hardened compared with the course example, and the final image scans with **0 known vulnerabilities**.
See [Demo Node app: security upgrades](projects/express-app/README.md#security-upgrades).
