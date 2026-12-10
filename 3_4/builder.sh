#!/bin/sh

if [ "$#" -ne 2 ]; then
  echo "Usage: $0 <github-owner/repo> <dockerhub-user/repo>" >&2
  exit 1
fi

# Stop at the first failed command, and treat unset variables as errors
set -eu

# NEW in 3.4: credentials must come from the environment, or stop here
: "${DOCKER_USER:?DOCKER_USER is not set}"
: "${DOCKER_PWD:?DOCKER_PWD is not set}"

GITHUB_REPO="$1"
DOCKER_REPO="$2"

# Fresh temp folder for the clone.
# NEW: on exit, also log out of Docker Hub so no credentials are left behind
WORKDIR="$(mktemp -d)"
trap 'docker logout >/dev/null 2>&1 || true; rm -rf "$WORKDIR"' EXIT

# 1. Download the repository over HTTPS (latest commit only)
git clone --depth 1 "https://github.com/$GITHUB_REPO" "$WORKDIR"

# 2. Build the Dockerfile in the repo root, tagged as the Docker Hub repo
docker build -t "$DOCKER_REPO" "$WORKDIR"

# 3. NEW: log in right before pushing. The token goes in through stdin,
#    so it never appears on a command line, in history or in `ps`
printf '%s' "$DOCKER_PWD" | docker login -u "$DOCKER_USER" --password-stdin

# 4. Publish to Docker Hub
docker push "$DOCKER_REPO"