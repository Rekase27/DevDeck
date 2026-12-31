# AGENTS.md — DevDeck Multi-Agent Operating Rules

These rules apply to every AI agent working in `Rekase27/DevDeck` (**Antigravity**, **Claude**, **Codex**, and others). Keep `AGENTS.md` and `CLAUDE.md` strictly in step.

## 1. Source of Truth & Contract

1. The repository owner's explicit current instruction always takes priority.
2. Verified repository state governs implementation facts.
3. [`docs/BRIDGE_CONTRACT.md`](docs/BRIDGE_CONTRACT.md) (`v1.0.0`) is the **frozen** JSON protocol connecting `shared/web-bridge/`, `apps/ios/`, and `apps/android/`. Do not break or silently change message names or payload shapes without explicit owner approval and updating all 3 consumers in sync.

## 2. Default 3-Agent Lanes

These are default ownership lanes (not rigid walls — any agent may review or challenge another agent's PR with evidence):

| Agent | Default Ownership | Branch Prefix |
| :--- | :--- | :--- |
| **Antigravity** | `docs/BRIDGE_CONTRACT.md`, `shared/web-bridge/`, `apps/android/`, `self-hosting/`, `.github/workflows/` | `antigravity/*` |
| **Claude** | `apps/ios/` (Swift/SwiftUI/UIKit, `XcodeGen`, `SwiftTerm` + `Citadel`, Web Inspector & ATLAS/AI drawers), `docs/IPAD_SIDELOADING.md`, UX & architecture reviews | `claude/*` |
| **Codex** | Contract & security test suites (`shared/web-bridge/tests/`, native safety tests), hardening (`self-hosting/setup.sh`, TOFU & vault guardrails), `macos-latest` Swift CI debugging, PR reviews | `codex/*` |

## 3. Branch & PR Workflow

- Always work on a feature branch matching your prefix (e.g., `claude/ios-app`, `codex/security-and-contract-tests`, `antigravity/android-app`).
- **Never** push directly to `main`, force-push, merge PRs, create releases, or publish without explicit owner approval.
- Keep diffs tightly scoped to your task. Never revert or overwrite changes from another agent's lane without coordinating.
- Do not modify `apps/ios/DevDeck/Resources/WebBridge/devdeck-bridge.js` or `apps/android/app/src/main/assets/web-bridge/devdeck-bridge.js` by hand — edit `shared/web-bridge/src/` and run `npm run build && npm run sync-assets`.

## 4. Required Verification Commands

- **Shared Web Bridge (`shared/web-bridge/`):**
  ```bash
  npm ci
  npm run verify   # runs typecheck, vitest, esbuild bundle, and asset sync check
  ```
- **iPadOS / iOS (`apps/ios/`, on `macos-latest` CI):**
  ```bash
  xcodegen generate
  # simulator unit tests + unsigned Release iphoneos build (see .github/workflows/ios-build.yml)
  ```
- **Android (`apps/android/`):**
  ```bash
  ./gradlew testDebugUnitTest assembleDebug
  ```
- **Self-Hosting (`self-hosting/`):**
  ```bash
  docker compose --env-file <kit>/.env.example -f <kit>/docker-compose.yml config --quiet
  bash -n self-hosting/setup.sh
  ```

Never claim a build, test, or check passed without running it and reporting the exact output.

## 5. Security & Privacy Guardrails (Public Repository)

- **Public repo — zero secrets or personal data:** Never commit tokens, passwords, private keys, personal endpoints, or private vault repository names. Use generic placeholders (`https://your-atlas-pwa.example.com`, `your-username/your-atlas-vault`).
- **Credential storage:** Store GitHub tokens, SSH passwords/private keys, and optional AI API keys exclusively in **Apple Keychain** (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`) on iOS/iPadOS and **Android Keystore (`EncryptedSharedPreferences`)** on Android.
- **Sideloading compatibility (iOS):** Do **not** add paid-only iCloud/CloudKit entitlements; rely on local storage, JSON backup export/import, and GitHub/ATLAS sync so free Apple IDs sideload cleanly.
- **SSH host-key verification:** Enforce **Trust-On-First-Use (TOFU)** SHA-256 fingerprint pinning with explicit mismatch alerts. Never silently accept changed host keys.
- **ATLAS Vault safety:** Keep the GitHub vault connector **strictly additive-only** — no delete or rename endpoints, reject path traversal (`..`, backslashes, leading `/`), and refuse any write targeting `.atlas/`.
- **Web Inspector memory & privacy bounds:** Keep console and network ring buffers capped at **200 entries**, bound DOM serialization depth/node counts, and redact `authorization`, `cookie`, `set-cookie`, and `x-api-key` headers.
