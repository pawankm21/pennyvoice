#!/usr/bin/env bash
# Install a GitHub Actions self-hosted runner on the Pi, labelled
# pennyvoice-pi, so the Deploy to Pi workflow can run here.
#
# Before running: GitHub repo > Settings > Actions > Runners >
# New self-hosted runner > Linux / ARM64, and copy the registration token.
# It expires quickly and is asked for with hidden input; never paste it in chat.
#
# SECURITY: this repo is public. The deploy workflow is restricted to
# main/manual runs, never pull requests, so fork code never reaches this
# runner. Keep it that way, or make the repo private.
set -euo pipefail

RUNNER_DIR="$HOME/actions-runner"
REPO_URL="https://github.com/pawankm21/pennyvoice"
mkdir -p "$RUNNER_DIR"
cd "$RUNNER_DIR"

if [ ! -x ./config.sh ]; then
  echo "Downloading latest actions-runner (linux-arm64)..."
  URL="$(curl -fsSL https://api.github.com/repos/actions/runner/releases/latest \
    | python3 -c "import sys,json; r=json.load(sys.stdin); print(next(a['browser_download_url'] for a in r['assets'] if 'linux-arm64' in a['name'] and a['name'].endswith('.tar.gz')))")"
  curl -fsSL -o runner.tar.gz "$URL"
  tar xzf runner.tar.gz
  rm runner.tar.gz
  sudo ./bin/installdependencies.sh || true
fi

read -rsp "Paste runner registration token (input hidden): " TOKEN
echo
./config.sh --url "$REPO_URL" --token "$TOKEN" \
  --name pennyvoice-pi --labels pennyvoice-pi \
  --unattended --replace
unset TOKEN

sudo ./svc.sh install "$USER"
sudo ./svc.sh start
sudo ./svc.sh status
echo "Runner installed. It should show as Idle under Settings > Actions > Runners."
