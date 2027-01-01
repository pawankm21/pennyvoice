# GitHub Actions build/deploy with GitHub Secrets

Pipeline: push to `main` → CI (frontend tests/build, backend verify,
multi-arch Docker image pushed to `ghcr.io/pawankm21/pennyvoice`) →
Deploy to Pi workflow runs on a self-hosted runner on the Pi, writes
`.env` from GitHub Secrets, pulls the image, restarts, health-checks.
Public URL stays https://pennyvoice.pawanmishra.link via Cloudflare Tunnel.

## One-time setup

1. Merge the deploy-files PR so `Dockerfile`/`compose.prod.yaml` are on `main`.
2. Add the two workflow files manually (Muse's GitHub access cannot write
   `.github/workflows/`): in the GitHub web UI, Add file → Create new file →
   `.github/workflows/ci.yml` and `.github/workflows/deploy-pi.yml`,
   pasting the contents Muse provided.
3. First install on the Pi with `install-pi.sh` (generates secrets on the Pi),
   then create the same values as GitHub Secrets — repo Settings → Secrets
   and variables → Actions → New repository secret:
   - `DATABASE_PASSWORD`
   - `PENNYVOICE_JWT_SECRET`
   - `CLOUDFLARED_TOKEN`
   Values must match the Pi's `~/pennyvoice/.env` exactly, or deploys will
   change the DB password / JWT key under the running app. Never paste
   secret values in chat or commit them; GitHub Secrets are write-only.
4. Install the self-hosted runner on the Pi: repo Settings → Actions →
   Runners → New self-hosted runner (Linux/ARM64), copy the registration
   token, then on the Pi run `bash install-runner.sh` and paste the token
   at the hidden prompt.
5. Push to `main` (or run CI manually) and watch Actions: CI builds and
   pushes the image, then Deploy to Pi runs on the Pi.

## Security notes

- The repo is public and the runner is on your home Pi: the deploy workflow
  triggers only on `main`/manual dispatch, never on pull requests, so fork
  code never runs on the Pi. Do not add `pull_request` triggers to any
  self-hosted workflow. Making the repo private removes this class of risk.
- The runner user is in the `docker` group, which is root-equivalent on
  the Pi. Treat workflow changes on `main` as production access.
- Secrets exist in exactly two places: GitHub Secrets (encrypted,
  write-only) and the Pi's `.env` (600 permissions, rewritten each deploy).
