# PennyVoice on Raspberry Pi 5 — setup

Chosen by Pawan on 2027-01-01: free hosting on his Pi 5, public URL
https://pennyvoice.pawanmishra.link via Cloudflare Tunnel. No AWS, no bill.
The subdomain, DNS record, tunnel and HTTPS are all free on Cloudflare's
free plan. Containers are memory-capped (app 1 GB, Postgres 512 MB,
cloudflared 128 MB) so PennyVoice coexists with the robot home-brain.

## Step 1 — Create the tunnel in Cloudflare (2 minutes, in your browser)

This part is manual in the Cloudflare dashboard:

1. Cloudflare dashboard → Zero Trust → Networks → Tunnels → Create a tunnel
2. Name: `pennyvoice`
3. Add public hostname: subdomain `pennyvoice`, domain `pawanmishra.link`,
   service `http://app:8080`
   (Cloudflare creates the DNS record automatically.)
4. Copy the tunnel token shown in the install command. Keep it private —
   do not paste it in chat. The install script asks for it with hidden input.

## Step 2 — Install on the Pi

SSH into the Pi, clone this repo, and run the installer:

```sh
git clone https://github.com/pawankm21/pennyvoice.git ~/pennyvoice
cd ~/pennyvoice
bash install-pi.sh
```

The script installs Docker if needed, clones the repo to `~/pennyvoice`,
generates DB/JWT secrets on the Pi, prompts for the tunnel token (hidden),
builds the image (first build takes several minutes on a Pi), starts
app + Postgres + tunnel with restart-on-boot, and waits until the app
answers on `http://127.0.0.1:8080/`.

## Step 3 — Verify

- Open https://pennyvoice.pawanmishra.link on your phone
- Sign up, save an expense, sign out and back in (tests the refresh cookie)
- Install the PWA (Add to Home Screen), test speech entry and offline save
- Note: the new hostname is a new browser-storage origin — export/import
  any existing local ledger explicitly from Settings

## Day-to-day

- Logs: `cd ~/pennyvoice && docker compose -f compose.prod.yaml logs -f app`
- Update: `cd ~/pennyvoice && git pull && ./deploy.sh`
- Backup: `cd ~/pennyvoice && ./backup.sh` (keeps newest 14 dumps in
  `~/pennyvoice-backups/`; copy them off the Pi occasionally)
- The app is only reachable through the tunnel — no router ports to open.
  It is down when the Pi/home internet is down; local PWA ledger still works.
