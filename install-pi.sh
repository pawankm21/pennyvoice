#!/usr/bin/env bash
# PennyVoice on Raspberry Pi 5 — one-command install.
# Run ON THE PI, from the extracted pennyvoice-pi package directory:
#   ./install-pi.sh
# It installs Docker if needed, clones/updates the repo to ~/pennyvoice,
# generates secrets on the Pi, asks for the Cloudflare Tunnel token
# (typed hidden, stored only in ~/pennyvoice/.env), builds and starts
# app + Postgres + tunnel, then waits until the app answers locally.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
TARGET_DIR="${1:-$HOME/pennyvoice}"
REPO_URL="https://github.com/pawankm21/pennyvoice.git"

echo "== PennyVoice Pi install =="
echo "Architecture: $(uname -m)  (expect aarch64 on Pi 5 64-bit OS)"
TOTAL_MB="$(free -m | awk '/^Mem:/{print $2}')"
echo "RAM: ${TOTAL_MB} MB"
if [ "${TOTAL_MB:-0}" -lt 1800 ]; then
  echo "WARNING: under 2 GB RAM — the build may swap heavily. Continuing anyway."
fi
df -h "$HOME" | tail -1

# --- Docker ---
if ! command -v docker >/dev/null 2>&1; then
  echo "Installing Docker (official convenience script)..."
  curl -fsSL https://get.docker.com | sudo sh
fi
sudo systemctl enable --now docker >/dev/null 2>&1 || true
if docker ps >/dev/null 2>&1; then
  DOCKER="docker"
else
  sudo usermod -aG docker "$USER" || true
  echo "Added $USER to the docker group (takes effect next login); using sudo for now."
  DOCKER="sudo docker"
fi
$DOCKER compose version >/dev/null

# --- Repo ---
if [ -d "$TARGET_DIR/.git" ]; then
  echo "Updating existing checkout in $TARGET_DIR..."
  git -C "$TARGET_DIR" pull --ff-only
else
  echo "Cloning $REPO_URL to $TARGET_DIR..."
  git clone "$REPO_URL" "$TARGET_DIR"
fi

# --- Deployment files from this package ---
for f in Dockerfile compose.prod.yaml .dockerignore deploy.sh backup.sh; do
  if [ -f "$SCRIPT_DIR/$f" ] && [ "$SCRIPT_DIR/$f" != "$TARGET_DIR/$f" ]; then
    cp "$SCRIPT_DIR/$f" "$TARGET_DIR/$f"
  fi
done
chmod +x "$TARGET_DIR/deploy.sh" "$TARGET_DIR/backup.sh" 2>/dev/null || true
cd "$TARGET_DIR"

# --- Secrets + tunnel token (Pi-only, never printed) ---
if [ ! -f .env ]; then
  echo "Generating .env with fresh secrets..."
  umask 077
  {
    echo "DATABASE_PASSWORD=$(openssl rand -base64 24 | tr -d '\n')"
    echo "PENNYVOICE_JWT_SECRET=$(openssl rand -base64 32 | tr -d '\n')"
    echo "CLOUDFLARED_TOKEN=replace-me"
  } > .env
  chmod 600 .env
fi

if grep -q '^CLOUDFLARED_TOKEN=replace-me' .env; then
  if [ -n "${CLOUDFLARED_TOKEN:-}" ]; then
    TOKEN="$CLOUDFLARED_TOKEN"
  else
    echo
    echo "Create the tunnel first if you haven't: Cloudflare dashboard >"
    echo "Zero Trust > Networks > Tunnels > Create tunnel (name: pennyvoice),"
    echo "add public hostname pennyvoice.pawanmishra.link -> http://app:8080,"
    echo "then copy the tunnel token."
    read -rsp "Paste Cloudflare Tunnel token (input hidden): " TOKEN
    echo
  fi
  if [ -z "${TOKEN:-}" ]; then
    echo "No token given — starting app + database only, no public URL yet." >&2
    echo "Re-run ./install-pi.sh later to add the tunnel." >&2
  else
    # Replace placeholder without ever echoing the token.
    python3 - "$TOKEN" <<'PY'
import pathlib, sys
p = pathlib.Path('.env')
lines = [l for l in p.read_text().splitlines() if not l.startswith('CLOUDFLARED_TOKEN=')]
lines.append('CLOUDFLARED_TOKEN=' + sys.argv[1])
p.write_text('\n'.join(lines) + '\n')
PY
    chmod 600 .env
    unset TOKEN
  fi
fi

# --- Build + start (first build on a Pi takes several minutes) ---
echo "Building and starting containers (first build downloads Maven/Node deps)..."
if grep -q '^CLOUDFLARED_TOKEN=replace-me' .env; then
  $DOCKER compose -f compose.prod.yaml up -d --build
else
  $DOCKER compose -f compose.prod.yaml --profile tunnel up -d --build
fi

echo "Waiting for http://127.0.0.1:8080/ (JVM start on Pi can take a minute)..."
for i in $(seq 1 60); do
  if curl -fsS -o /dev/null http://127.0.0.1:8080/; then
    echo
    echo "PennyVoice is up on the Pi."
    $DOCKER compose -f compose.prod.yaml ps
    echo
    echo "Public URL: https://pennyvoice.pawanmishra.link"
    echo "Verify: open it on your phone, sign up, save an entry, sign out/in."
    echo "Logs:   cd $TARGET_DIR && docker compose -f compose.prod.yaml logs -f app"
    echo "Backup: cd $TARGET_DIR && ./backup.sh"
    echo "Note: a new hostname is a new browser-storage origin — export/import"
    echo "any existing local ledger explicitly from Settings."
    exit 0
  fi
  sleep 2
done

echo "App did not answer in time. Recent logs:" >&2
$DOCKER compose -f compose.prod.yaml logs --tail=50 app >&2 || true
exit 1
