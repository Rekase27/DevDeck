# Self-Hosting Kit: Hardened Key-Only SSH Sidecar

Run a dedicated **OpenSSH** container pointing at the same workspace folder as your `code-server` instance — ideal for **DevDeck native SSH terminal tabs**, `tmux`, **Claude Code**, and **Codex CLI**.

## 1. Generate an Ed25519 Keypair

On your machine (or inside DevDeck):

```bash
ssh-keygen -t ed25519 -C "devdeck-ipad" -f ~/.ssh/devdeck_ed25519
cat ~/.ssh/devdeck_ed25519.pub
```

Put **only the public key** (`ssh-ed25519 ...`) into `.env` as `SSH_PUBLIC_KEY`. Import the **private key** securely into DevDeck (stored in Apple Keychain on iPadOS/iOS or Android Keystore on Android).

## 2. Launch

```bash
cd self-hosting/ssh-sidecar
cp .env.example .env
# Edit .env: set SSH_PUBLIC_KEY and point WORKSPACE_DIR to your shared repo folder
docker compose up -d
```

## 3. Connect in DevDeck

1. Open DevDeck → **SSH → Add Server**.
2. Enter your host (prefer your Tailscale IP / `*.ts.net` name instead of exposing port `2222` publicly), port `2222`, username `dev`, and your Ed25519 private key.
3. On first connect, verify the **TOFU SHA-256 host-key fingerprint** and pin it.

## Security Notes

- `PASSWORD_ACCESS=false` enforces **public-key-only** authentication.
- `SUDO_ACCESS=false` keeps the container shell unprivileged by default.
- For maximum security, bind port `2222` behind Tailscale or a firewall allowlist rather than opening it to the entire internet.
