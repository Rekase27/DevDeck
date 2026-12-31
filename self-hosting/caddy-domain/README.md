# Self-Hosting Kit: `code-server` + Caddy (Custom Domain & Let's Encrypt)

Best for a **VPS with your own domain name** where you want automatic trusted HTTPS certificates managed by Caddy and Argon2 hashed password auth.

## Prerequisites

1. A VPS with Docker Engine + Docker Compose v2 and ports **80** and **443** open.
2. A DNS `A` (and optional `AAAA`) record pointing `code.example.com` to your VPS IP.

## Generate an Argon2 Password Hash

```bash
# Example using the argon2 CLI:
printf '%s' 'YourStrongPasswordHere' | argon2 "$(openssl rand -hex 16)" -id -e
```

> **Important:** In `.env` files parsed by Docker Compose, escape every literal `$` as `$$` (for example `$$argon2id$$v=19$$...`).

## Quick Start

```bash
cd self-hosting/caddy-domain
cp .env.example .env
# Edit .env: set DEVDECK_DOMAIN and CODE_SERVER_HASHED_PASSWORD
mkdir -p workspace
docker compose up -d
```

## Connect in DevDeck

1. Open `https://code.example.com` — Caddy issues a Let's Encrypt certificate automatically on first start.
2. Add the URL under **DevDeck → Workspaces → Add Custom Server** and log in with your password.

## Security Notes

- `code-server` is only reachable inside the internal Docker network (`expose: 8080`, no host port binding).
- Caddy enables HSTS, `X-Content-Type-Options: nosniff`, and WebSocket proxying automatically.
- Pair with [`../ssh-sidecar/`](../ssh-sidecar/) if you also want native DevDeck SSH tabs.
