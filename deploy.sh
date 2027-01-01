#!/usr/bin/env bash
# PennyVoice server bootstrap/deploy. Run on the AWS host (Ubuntu) from the
# repo root after copying Dockerfile, compose.prod.yaml, .dockerignore and
# this script in. Idempotent: existing .env secrets are never overwritten.
set -euo pipefail
cd "$(dirname "$0")"

if ! command -v docker >/dev/null 2>&1; then
  echo "Docker not found. Install it first: https://docs.docker.com/engine/install/ubuntu/" >&2
  exit 1
fi

if [ ! -f .env ]; then
  echo "Generating .env with fresh secrets (kept only on this server)..."
  umask 077
  {
    echo "DATABASE_PASSWORD=$(openssl rand -base64 24 | tr -d '\n')"
    echo "PENNYVOICE_JWT_SECRET=$(openssl rand -base64 32 | tr -d '\n')"
    echo "CLOUDFLARED_TOKEN=${CLOUDFLARED_TOKEN:-replace-me}"
  } > .env
  chmod 600 .env
fi

if grep -q 'CLOUDFLARED_TOKEN=replace-me' .env; then
  echo "Set CLOUDFLARED_TOKEN in .env (Cloudflare Zero Trust tunnel token), then re-run." >&2
  echo "Starting app + database without the tunnel for now..."
  docker compose -f compose.prod.yaml up -d --build
else
  docker compose -f compose.prod.yaml --profile tunnel up -d --build
fi

echo "Waiting for the app on http://127.0.0.1:8080/ ..."
for i in $(seq 1 30); do
  if curl -fsS -o /dev/null http://127.0.0.1:8080/; then
    echo "PennyVoice is up locally. Public URL: https://pennyvoice.pawanmishra.link (once the tunnel route is set)"
    docker compose -f compose.prod.yaml ps
    exit 0
  fi
  sleep 2
done

echo "App did not come up in time. Recent logs:" >&2
docker compose -f compose.prod.yaml logs --tail=50 app >&2
exit 1
