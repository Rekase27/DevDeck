# Self-Hosting Kit: `code-server` + Caddy + GitHub OAuth

Best for a **VPS with a domain** where you want **GitHub sign-in** (restricted to an explicit allowlist of GitHub usernames) instead of managing a `code-server` password.

## 1. Create a GitHub OAuth App

Go to **GitHub → Settings → Developer settings → OAuth Apps → New OAuth App**:

- **Application name:** `DevDeck IDE`
- **Homepage URL:** `https://code.example.com`
- **Authorization callback URL:** `https://code.example.com/oauth2/callback`

Copy the **Client ID** and generate a **Client Secret**.

## 2. Configure & Launch

```bash
cd self-hosting/caddy-github-oauth
cp .env.example .env
# Or run ../setup.sh --kit caddy-github-oauth to auto-generate OAUTH2_COOKIE_SECRET
mkdir -p workspace
docker compose up -d
```

Set `GITHUB_ALLOWED_USERS` to your exact GitHub login (comma-separated for multiple allowed collaborators).

## 3. Connect in DevDeck

1. Open DevDeck → **Workspaces → Add Custom Server**.
2. Paste `https://code.example.com`.
3. Sign in with GitHub once; `oauth2-proxy` stores a secure HTTP-only session cookie inside DevDeck's persistent WebView store.

## Security Notes

- `code-server` runs with `--auth none` **strictly inside the isolated Docker bridge network** (`expose: 8080`, never published to the host). All external requests must pass through Caddy + `oauth2-proxy`.
- Always set `GITHUB_ALLOWED_USERS` to prevent arbitrary GitHub accounts from signing in.
- Keep `OAUTH2_COOKIE_SECRET` private and generated randomly (32 bytes URL-safe base64).
