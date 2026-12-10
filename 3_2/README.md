# Exercise 3.2: Deployment pipeline to a cloud service

**Live app:** [https://uhel-devops-express-app.onrender.com/](https://uhel-devops-express-app.onrender.com/)

(Render free plan: the first request after a quiet period can take 30–60 s while the app wakes up.)

## How it works

```text
git push → GitHub Actions → Docker Hub → Render deploy hook → Render pulls the new image
```

Every push to `main` that changes the app (`3_1/`) runs [the workflow](../.github/workflows/express-app.yaml):

1. **check:** builds the image and tests it (health check, non-root user, no npm, hardened run). Nothing is pushed.
2. **release** (only on `main`, only if check passes):
   - builds for amd64 + arm64 and pushes `craigocurtis/demo-express-app` to Docker Hub
   - calls Render's deploy hook with the image's **digest**, so Render deploys exactly the image that was just built and tested

No extra GitHub Action is used: Render's deploy hook is a single HTTPS call, so a `curl` step does it without adding another third-party dependency.

## Differences from the lesson

| Lesson                            | Here                                     | Why                                                                              |
| --------------------------------- | ---------------------------------------- | -------------------------------------------------------------------------------- |
| Deploy the app from exercise 1.16 | Deploy the hardened Express app from 3.1 | One app, one image, one pipeline. The 1.16 app is left untouched at its own URL. |
| Use a ready-made deploy Action    | `curl` to Render's deploy hook           | Fewer third-party dependencies with access to secrets.                           |
| (not covered)                     | Deploy by image digest, not `:latest`    | Render runs exactly the image that passed the checks, even if `latest` changes.  |
| (not covered)                     | Deploy hook stored as a GitHub secret    | Anyone with the hook URL can trigger deploys.                                    |

## Setup (one time)

1. Render: **New → Web Service → Existing image**, `docker.io/craigocurtis/demo-express-app:latest`, Free plan, env var `PORT=8080`.
2. Render: copy **Settings → Deploy Hook**.
3. GitHub: `gh secret set RENDER_DEPLOY_HOOK` and paste the hook.
