#!/bin/sh

if [ "$#" -ne 2 ]; then
  echo "Usage: ./builder.sh <github-owner/repo> <dockerhub-user/repo>"
  exit 1
fi

# Stop at the first failed command, and treat unset variables as errors
set -eu

GITHUB_REPO="$1"
DOCKER_REPO="$2"

# Fresh temp folder for the clone, always deleted when the script ends
WORKDIR="$(mktemp -d)"
trap 'rm -rf "$WORKDIR"' EXIT

# 1. Download the repository over HTTPS (latest commit only)
git clone --depth 1 "https://github.com/$GITHUB_REPO" "$WORKDIR"

# 2. Build the Dockerfile in the repo root, tagged as the Docker Hub repo
docker build -t "$DOCKER_REPO" "$WORKDIR"

# 3. Publish to Docker Hub (assumes you are already logged in)
docker push "$DOCKER_REPO"