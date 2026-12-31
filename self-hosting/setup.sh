#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KIT=""

usage() {
  cat <<'EOF'
DevDeck Self-Hosting Starter Kit Setup

Usage:
  ./setup.sh [--kit tailscale|caddy-domain|caddy-github-oauth|ssh-sidecar]

Safely creates <kit>/.env from <kit>/.env.example (without overwriting an
existing .env), generates random secrets where possible, and prints next steps.
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --kit)
      if [ "$#" -lt 2 ]; then
        echo "Error: --kit requires a value." >&2
        usage >&2
        exit 1
      fi
      KIT="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Error: unknown argument: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [ -z "$KIT" ]; then
  echo "Select a DevDeck self-hosting kit:"
  echo "  1) tailscale           (code-server + Tailscale HTTPS, zero open ports)"
  echo "  2) caddy-domain        (code-server + Caddy Let's Encrypt + password)"
  echo "  3) caddy-github-oauth  (code-server + Caddy + GitHub OAuth allowlist)"
  echo "  4) ssh-sidecar         (hardened key-only OpenSSH container)"
  printf "Choice [1-4]: "
  read -r choice
  case "$choice" in
    1) KIT="tailscale" ;;
    2) KIT="caddy-domain" ;;
    3) KIT="caddy-github-oauth" ;;
    4) KIT="ssh-sidecar" ;;
    *) echo "Invalid choice." >&2; exit 1 ;;
  esac
fi

case "$KIT" in
  tailscale|caddy-domain|caddy-github-oauth|ssh-sidecar) ;;
  *) echo "Error: unsupported kit '$KIT'." >&2; usage >&2; exit 1 ;;
esac

KIT_DIR="$SCRIPT_DIR/$KIT"
ENV_EXAMPLE="$KIT_DIR/.env.example"
ENV_FILE="$KIT_DIR/.env"

if [ ! -f "$ENV_EXAMPLE" ]; then
  echo "Error: missing template $ENV_EXAMPLE" >&2
  exit 1
fi

if [ -e "$ENV_FILE" ]; then
  echo "Refusing to overwrite existing $ENV_FILE"
  echo "Remove or back it up first if you want to regenerate it."
  exit 1
fi

rand_hex() {
  if command -v openssl >/dev/null 2>&1; then
    openssl rand -hex "$1"
  elif command -v python3 >/dev/null 2>&1; then
    python3 -c "import secrets; print(secrets.token_hex($1))"
  else
    echo "replace-with-random-secret"
  fi
}

rand_b64_32() {
  if command -v python3 >/dev/null 2>&1; then
    python3 -c "import base64, secrets; print(base64.urlsafe_b64encode(secrets.token_bytes(32)).decode())"
  elif command -v openssl >/dev/null 2>&1; then
    openssl rand -base64 32 | tr '+/' '-_' | tr -d '\n'
    echo
  else
    echo "replace-with-32-byte-base64-secret"
  fi
}

umask 077
cp "$ENV_EXAMPLE" "$ENV_FILE"
mkdir -p "$KIT_DIR/workspace"

case "$KIT" in
  tailscale)
    GENERATED_PW="$(rand_hex 16)"
    sed -i.bak "s|CODE_SERVER_PASSWORD=replace-with-a-strong-random-password|CODE_SERVER_PASSWORD=$GENERATED_PW|" "$ENV_FILE"
    rm -f "$ENV_FILE.bak"
    echo "Created $ENV_FILE with a generated CODE_SERVER_PASSWORD."
    echo "Next: edit TS_AUTHKEY in $ENV_FILE, then run:"
    ;;
  caddy-github-oauth)
    COOKIE_SECRET="$(rand_b64_32)"
    sed -i.bak "s|OAUTH2_COOKIE_SECRET=replace-with-32-byte-base64-secret|OAUTH2_COOKIE_SECRET=$COOKIE_SECRET|" "$ENV_FILE"
    rm -f "$ENV_FILE.bak"
    echo "Created $ENV_FILE with a generated OAUTH2_COOKIE_SECRET."
    echo "Next: edit DEVDECK_DOMAIN, GITHUB_CLIENT_ID, GITHUB_CLIENT_SECRET, and GITHUB_ALLOWED_USERS in $ENV_FILE, then run:"
    ;;
  caddy-domain)
    echo "Created $ENV_FILE."
    echo "Next: edit DEVDECK_DOMAIN and CODE_SERVER_HASHED_PASSWORD (escape '$' as '$$'!) in $ENV_FILE, then run:"
    ;;
  ssh-sidecar)
    echo "Created $ENV_FILE."
    echo "Next: edit SSH_PUBLIC_KEY (public key only) in $ENV_FILE, then run:"
    ;;
esac

echo
echo "  docker compose -f \"$KIT_DIR/docker-compose.yml\" --env-file \"$ENV_FILE\" up -d"
echo
echo "See $KIT_DIR/README.md for iPad/Android connection steps."
