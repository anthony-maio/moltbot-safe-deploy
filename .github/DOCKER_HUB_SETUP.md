# Docker Hub Setup (Maintainer Notes)

The GitHub Action `.github/workflows/docker-publish.yml` automatically builds and pushes images to Docker Hub.

## Required Secrets

Add these in GitHub repo settings → Secrets and variables → Actions:

1. **DOCKERHUB_USERNAME**: `amaio21`
2. **DOCKERHUB_TOKEN**: A Docker Hub access token (not your password)

## Creating a Docker Hub Access Token

1. Go to https://hub.docker.com/settings/security
2. Click "New Access Token"
3. Name it something like `github-actions-moltbot-safe`
4. Set permissions to "Read & Write"
5. Copy the token and add it as `DOCKERHUB_TOKEN` in GitHub secrets

## When Builds Happen

- **On tags**: Push a tag like `v1.0.0` to trigger a release build
- **Weekly**: Every Sunday at 3am UTC, the image rebuilds to pick up upstream security updates
- **Manual**: Go to Actions → "Build and Push Docker Image" → "Run workflow"

## Image Tags

- `amaio21/moltbot-safe:latest` - Always points to most recent build
- `amaio21/moltbot-safe:1.0.0` - Specific release version
- `amaio21/moltbot-safe:weekly-YYYYMMDD` - Scheduled rebuild snapshots

## First Release

After setting up secrets:

```bash
git tag v1.0.0
git push origin v1.0.0
```

This triggers the first build and pushes `latest` + `1.0.0` tags to Docker Hub.
