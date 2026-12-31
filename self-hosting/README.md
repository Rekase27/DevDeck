# DevDeck Self-Hosting Starter Kits

Choose any kit below to run your own **HTTPS Remote IDE** (`code-server`) and/or **key-only SSH terminal** for DevDeck on iPad, iPhone, or Android.

| Kit | Who Can Access | Best For | URL Shape |
| :--- | :--- | :--- | :--- |
| [`tailscale/`](tailscale/) | Only devices on your private Tailscale network | Home PC / server, **zero open router ports** | `https://devdeck-ide.<tailnet>.ts.net` |
| [`caddy-domain/`](caddy-domain/) | Anyone with your Argon2-hashed password | VPS with a custom domain | `https://code.example.com` |
| [`caddy-github-oauth/`](caddy-github-oauth/) | Only allowlisted GitHub usernames | VPS with a domain, no password to remember | `https://code.example.com` |
| [`ssh-sidecar/`](ssh-sidecar/) | Anyone with your Ed25519 private key | Pairing native DevDeck SSH tabs (`tmux`, Claude Code, Codex CLI) | `ssh://dev@<host>:2222` |

## Interactive Setup

```bash
chmod +x self-hosting/setup.sh
./self-hosting/setup.sh
```

Or specify a kit directly:

```bash
./self-hosting/setup.sh --kit tailscale
```

`setup.sh` refuses to overwrite an existing `.env`, sets `umask 077`, generates strong random secrets where applicable, and creates a `workspace/` directory.

## Connecting from DevDeck (iPad / iPhone / Android)

1. Verify your HTTPS URL loads with a **trusted certificate** (no self-signed certificate warnings — Tailscale Serve and Caddy Let's Encrypt both handle this automatically).
2. In DevDeck, open **Workspaces → Add Custom Server** and paste the `https://...` URL.
3. For native SSH tabs, add your host under **SSH → Add Server**, import your private key (stored in Keychain / Keystore), and verify the **TOFU SHA-256 fingerprint** on first connect.
4. Keep **Keep Screen Awake** toggled on during long builds or test runs.

## Security Checklist

- Never commit `.env` files or private keys to Git.
- Prefer **Tailscale** (`tailscale/`) when self-hosting at home so no ports are exposed to the public internet.
- On `caddy-github-oauth/`, always keep `GITHUB_ALLOWED_USERS` set to explicit usernames.
- On `ssh-sidecar/`, keep `PASSWORD_ACCESS=false` and `SUDO_ACCESS=false`.
