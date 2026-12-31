# DevDeck

Open-source developer browser, Remote IDE shell, native SSH terminal, built-in Web Inspector, zero-API-key AI companion, and Markdown second-brain companion for **iPadOS 17+**, **iOS**, and **Android** — plus plug-and-play self-hosting starter kits.

DevDeck does **not** try to compile code locally on your tablet. Your code runs remotely (GitHub Codespaces or your own self-hosted `code-server` / Coder / Gitpod / SSH server), while DevDeck gives it a keyboard-first native shell with OS-level shortcut passthrough (`Cmd+W`, `Cmd+P`, `Cmd+Shift+P`, `Esc`, `` Ctrl+` ``).

## Key Features

- **Remote IDE Tabs:** Edge-to-edge fullscreen WebView for GitHub Codespaces (create, start, stop, delete via REST API) and unlimited custom `code-server`, `openvscode-server`, Coder, or Gitpod HTTPS instances.
- **Hardware Keyboard Passthrough:** Intercepts shortcuts natively before browser defaults so `Cmd+W` closes the active editor file and `Cmd+P` opens Quick Open, paired with a collapsible touch coding bar.
- **Native SSH Terminal Tabs:** Interactive PTY over SSH2 (`SwiftTerm` + `Citadel` on iPadOS/iOS; `mwiede/jsch` on Android) with Keychain/Keystore auth and Trust-On-First-Use (TOFU) host-key pinning.
- **Built-in Web Inspector:** Shared TypeScript engine (`shared/web-bridge/`) providing Elements, tap-to-inspect, live CSS with instant revert, Console + REPL, bounded Network log (`fetch` & `XHR`), Storage editor, and one-tap **"Copy for Agent"**.
- **Zero-API-Key AI Workflow:** Pinned side drawer for `claude.ai` (Claude Pro) and `chatgpt.com` (ChatGPT Plus) with automatic context bundling and Share Sheet hand-off — plus optional self-hosted Ollama / OpenAI-compatible BYOK support.
- **ATLAS Second-Brain Companion (Configurable):** Top-level pinned PWA tab (persistent storage, `X-Frame-Options: DENY` safe) + additive-only GitHub vault search and one-tap clipping (`DevDeck/` by default, configurable to any `your-username/your-atlas-vault` and `https://your-atlas-pwa.example.com`).
- **No-Mac CI & Free-ID Sideloading:** GitHub Actions `macos-latest` compiles an unsigned `DevDeck-iOS-unsigned.ipa` (SideStore / AltStore / Sideloadly friendly — no paid iCloud entitlements) and `ubuntu-latest` compiles `DevDeck-android.apk`.
- **Self-Hosting Starter Kits:** Ready-to-run Docker Compose setups in `self-hosting/` (Tailscale Serve HTTPS, Caddy + Domain, Caddy + GitHub OAuth, and optional key-only SSH sidecar).

## Repository Layout

```text
DevDeck/
├── docs/
│   ├── BRIDGE_CONTRACT.md       # Frozen JSON contract between JS bridge, iOS & Android
│   └── IPAD_SIDELOADING.md      # SideStore / AltStore / Sideloadly guide (Wave 2)
├── shared/
│   └── web-bridge/              # TypeScript engine + esbuild + Vitest
├── apps/
│   ├── ios/                     # Swift/SwiftUI + WKWebView (XcodeGen, Wave 2)
│   └── android/                 # Kotlin/Jetpack Compose + WebView (Gradle, Wave 2)
├── self-hosting/                # Docker Compose starter kits (Wave 2)
└── .github/workflows/           # CI, Android APK, and macOS unsigned iOS .ipa builds
```

## Local Quickstart (Shared Web Bridge)

```bash
cd shared/web-bridge
npm ci
npm run verify
```

To rebuild and sync the bundled script into both native app asset directories:

```bash
npm run build
npm run sync-assets
```

## Multi-Agent Collaboration

This repository is developed collaboratively by **Antigravity**, **Claude**, and **Codex** under shared governance rules:

- See [AGENTS.md](AGENTS.md) and [CLAUDE.md](CLAUDE.md) for lane ownership, branching, security rules, and verification commands.
- See [docs/BRIDGE_CONTRACT.md](docs/BRIDGE_CONTRACT.md) for the frozen host/page JSON protocol (`v1.0.0`).

## License

Released under the [MIT License](LICENSE).
