# Self-Hosting Kit: `code-server` + Tailscale Serve (HTTPS)

Best for a **home PC, Mac Mini, or private server** — zero router port-forwarding, private to your own tailnet devices, with automatic trusted HTTPS (`*.ts.net`).

## Prerequisites

1. Docker Engine + Docker Compose v2 installed on your host machine.
2. A free [Tailscale](https://tailscale.com) account with **MagicDNS** and **HTTPS Certificates** enabled in **DNS Settings** of the Tailscale admin console.
3. Tailscale installed and signed in on your iPad / iPhone / Android device.

## Quick Start

```bash
cd self-hosting/tailscale
cp .env.example .env
# Edit .env: set TS_AUTHKEY and a strong CODE_SERVER_PASSWORD
mkdir -p workspace
docker compose up -d
```

Or run the interactive generator from `self-hosting/`:

```bash
./setup.sh --kit tailscale
```

## Find Your HTTPS URL

```bash
docker exec devdeck-tailscale tailscale status
docker exec devdeck-tailscale tailscale serve status
```

Your private editor URL will look like:

```text
https://devdeck-ide.<your-tailnet>.ts.net
```

## Connect in DevDeck

1. Make sure Tailscale is **Connected** on your iPad / Android tablet.
2. Open DevDeck → **Workspaces → Add Custom Server**.
3. Paste `https://devdeck-ide.<your-tailnet>.ts.net` and sign in with `CODE_SERVER_PASSWORD`.
4. Enjoy edge-to-edge VS Code with `Cmd+W`, `Cmd+P`, and `Cmd+Shift+P` routed straight to the editor.

## Security Notes

- `AllowFunnel` is explicitly `false`, so your editor is **not** exposed to the public internet.
- `code-server` binds strictly to `127.0.0.1:8080` inside the Tailscale container network namespace — zero ports are published on the Docker host.
- Replace `TS_AUTHKEY` with a **one-off** key when possible (Tailscale stores persistent identity in the `tailscale-state` volume).
