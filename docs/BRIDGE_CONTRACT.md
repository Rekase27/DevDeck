# DevDeck Shared Web Bridge Contract (`v1.0.0`)

This document freezes the JSON message contract between the shared TypeScript engine (`shared/web-bridge/`) and both native hosts (`apps/ios/` `WKWebView` and `apps/android/` `WebView`).

**Contract Version:** `1.0.0`  
**Injected Asset:** `devdeck-bridge.js` (IIFE, zero external runtime dependencies)  
**Global Namespace:** `window.__devdeck`

---

## 1. Transport Bindings

### Page → Host

The bridge detects the active native transport automatically:

- **iPadOS / iOS (`WKWebView`):**
  ```js
  window.webkit.messageHandlers.devdeck.postMessage(jsonString);
  ```
- **Android (`WebView`):**
  ```js
  window.DevDeckNative.postMessage(jsonString);
  ```

Both transports receive a **JSON-encoded string** containing either a `BridgeResponse` or a `BridgeEvent`.

### Host → Page

The native host evaluates JavaScript calling:

```js
window.__devdeck.handleHostMessage(jsonString);
```

Injection is **idempotent**: injecting `devdeck-bridge.js` multiple times on the same page will not double-wrap `console`, `fetch`, or `XMLHttpRequest`.

---

## 2. Envelope Shapes

### `BridgeRequest` (Host → Page)

```json
{
  "kind": "request",
  "version": "1.0.0",
  "id": "req-123",
  "command": "inspector.getDomSnapshot",
  "payload": { "maxDepth": 6, "maxChildren": 40, "maxNodes": 400 }
}
```

### `BridgeResponse` (Page → Host)

```json
{
  "kind": "response",
  "version": "1.0.0",
  "id": "req-123",
  "ok": true,
  "result": {}
}
```

On failure:

```json
{
  "kind": "response",
  "version": "1.0.0",
  "id": "req-123",
  "ok": false,
  "error": {
    "code": "INVALID_PAYLOAD",
    "message": "Human-readable description"
  }
}
```

Error codes: `UNKNOWN_COMMAND`, `INVALID_PAYLOAD`, `SECURITY_ERROR`, `NOT_FOUND`, `EXECUTION_ERROR`.

### `BridgeEvent` (Page → Host, unsolicited push)

```json
{
  "kind": "event",
  "version": "1.0.0",
  "event": "inspector.consoleEvent",
  "payload": {}
}
```

---

## 3. Command Catalog

### 3.1 Keyboard Passthrough

| Command | Payload | Result |
| :--- | :--- | :--- |
| `keyboard.dispatch` | `{ shortcut?: ShortcutId, raw?: RawKeyEvent, platform?: "apple" \| "pc" }` | `{ dispatched: boolean, targetTag: string, key: string, defaultPrevented: boolean }` |

**Supported `ShortcutId` values:**
`cmd+w`, `cmd+p`, `cmd+shift+p`, `cmd+n`, `cmd+s`, `cmd+k`, `cmd+b`, `cmd+f`, `cmd+shift+f`, `cmd+z`, `cmd+shift+z`, `ctrl+backtick`, `ctrl+c`, `ctrl+d`, `esc`, `tab`, `shift+tab`, `arrow_up`, `arrow_down`, `arrow_left`, `arrow_right`.

**`RawKeyEvent` shape** (optional alternative to `shortcut`):
```json
{
  "key": "p",
  "code": "KeyP",
  "metaKey": true,
  "ctrlKey": false,
  "altKey": false,
  "shiftKey": false
}
```

**Modifier normalization:** When `platform: "pc"` is passed for `cmd+*` shortcuts, `cmd` maps to `ctrlKey: true` (useful for Linux/Windows remote targets or Android keyboards). When `platform: "apple"` (default), `cmd` maps to `metaKey: true`.

**Target resolution priority:**
1. Active editable element (`document.activeElement` if not `body`/`html`)
2. Monaco / VS Code input textarea (`.monaco-editor textarea.inputarea`)
3. `xterm.js` terminal textarea (`.xterm-helper-textarea`)
4. `document.body`

Dispatches both `keydown` and `keyup` (`bubbles: true`, `cancelable: true`, `composed: true`).

---

### 3.2 Built-in Web Inspector

| Command | Payload | Result |
| :--- | :--- | :--- |
| `inspector.enable` | `{}` | `{ enabled: true }` |
| `inspector.disable` | `{}` | `{ enabled: false }` |
| `inspector.getDomSnapshot` | `{ maxDepth?: number, maxChildren?: number, maxNodes?: number }` | `{ root: DomNode \| null, totalNodes: number, truncated: boolean }` |
| `inspector.startElementPicker` | `{}` | `{ picking: true }` |
| `inspector.stopElementPicker` | `{}` | `{ picking: false }` |
| `inspector.getStyles` | `{ selector: string }` | `{ selector: string, computed: Record<string, string>, inline: Record<string, string> }` |
| `inspector.applyStyle` | `{ selector: string, property: string, value: string }` | `{ selector: string, property: string, value: string, previousValue: string }` |
| `inspector.revertStyle` | `{ selector: string, property: string }` | `{ reverted: boolean }` |
| `inspector.revertAllStyles` | `{}` | `{ revertedCount: number }` |
| `inspector.evalConsole` | `{ expression: string }` | `{ ok: boolean, value: string, level: "log" \| "error" }` |
| `inspector.getConsoleLogs` | `{}` | `{ entries: ConsoleEntry[] }` |
| `inspector.clearConsoleLogs` | `{}` | `{ cleared: true }` |
| `inspector.getNetworkLogs` | `{}` | `{ entries: NetworkEntry[] }` |
| `inspector.clearNetworkLogs` | `{}` | `{ cleared: true }` |
| `inspector.getStorage` | `{ scope?: "all" \| "localStorage" \| "sessionStorage" \| "cookies" }` | `{ localStorage: StorageEntry[], sessionStorage: StorageEntry[], cookies: StorageEntry[], errors: string[] }` |
| `inspector.setStorage` | `{ scope: "localStorage" \| "sessionStorage" \| "cookies", key: string, value: string }` | `{ updated: true }` |
| `inspector.deleteStorage` | `{ scope: "localStorage" \| "sessionStorage" \| "cookies", key: string }` | `{ deleted: boolean }` |
| `inspector.buildAgentBundle` | `{ selector?: string, note?: string, maxChars?: number }` | `{ markdown: string, url: string, title: string, errorCount: number, failedRequestCount: number }` |

#### Bounds & Redaction Guarantees

- **DOM snapshot defaults:** `maxDepth = 6`, `maxChildren = 40`, `maxNodes = 400`.
- **Console ring buffer:** Max **200 entries** (oldest evicted). Circular objects serialized safely.
- **Network ring buffer:** Max **200 entries** (oldest evicted). Response body preview truncated to **1,024 chars**.
- **Header redaction:** Header keys matching `authorization`, `cookie`, `set-cookie`, `x-api-key`, or `proxy-authorization` (case-insensitive) are ALWAYS replaced with `"[REDACTED]"`.
- **Agent bundle bound:** `maxChars` defaults to `16000`.

---

### 3.3 Reader, Find & ATLAS Clipper

| Command | Payload | Result |
| :--- | :--- | :--- |
| `reader.extract` | `{ selectionOnly?: boolean, maxChars?: number }` | `{ title: string, url: string, markdown: string, wordCount: number, excerpt: string }` |
| `clipper.buildAtlasNote` | `{ title?: string, folder?: string, tags?: string[], related?: string[], selectionOnly?: boolean, extraNotes?: string }` | `{ path: string, filename: string, markdown: string, sourceUrl: string }` |
| `find.highlight` | `{ query: string, caseSensitive?: boolean }` | `{ query: string, matchCount: number }` |
| `find.clear` | `{}` | `{ cleared: true }` |

---

## 4. Pushed Events (`BridgeEvent`)

| Event | Payload | When Emitted |
| :--- | :--- | :--- |
| `bridge.ready` | `{ version: "1.0.0", url: string, title: string }` | Immediately after `window.__devdeck` initializes |
| `inspector.elementPicked` | `{ selector: string, tag: string, textPreview: string, rect: { x, y, width, height }, computed: Record<string, string> }` | User taps an element while element picker is active |
| `inspector.consoleEvent` | `ConsoleEntry` | New console call, uncaught error, or unhandled rejection (when inspector is enabled) |
| `inspector.networkEvent` | `NetworkEntry` | `fetch` or `XMLHttpRequest` completes or fails (when inspector is enabled) |

---

## 5. ATLAS Clip Markdown Format & Safety Rules

Clipped notes written via the configurable GitHub vault connector (`your-username/your-atlas-vault`, default folder `DevDeck/`) MUST follow this Markdown structure:

```markdown
---
type: Web clip
status: Inbox
source_url: https://example.com/article
clipped_at: 2026-12-31T12:00:00Z
tags: [devdeck, web-clip]
related:
  - "[[Optional Note]]"
---
# Article Title

> Source: [Article Title](https://example.com/article)

Clean Markdown content...
```

### Mandatory Path Safety Rules (Both Bridge & Native Vault Clients)

1. **Additive-only:** Never implement delete or rename operations on vault notes.
2. **No `.atlas/` writes:** Reject any path starting with or containing a `.atlas` segment.
3. **No path traversal:** Reject paths containing `..`, `\`, control characters, or a leading `/`.
4. **User-configurable:** Never hardcode personal vault repo names, PWA URLs, or tokens in public source code.
