import { describe, expect, it, beforeEach, afterEach, vi } from 'vitest';
import { captureDomSnapshot, ElementPicker } from '../src/inspector/dom';
import { StyleEditor } from '../src/inspector/styles';
import { ConsoleInterceptor, MAX_CONSOLE_ENTRIES, safeSerialize } from '../src/inspector/console';
import { MAX_NETWORK_ENTRIES, MAX_PREVIEW_CHARS, NetworkInterceptor, redactHeaders } from '../src/inspector/network';
import { deleteStorageEntry, getStorageSnapshot, setStorageEntry } from '../src/inspector/storage';
import { buildAgentBundle } from '../src/inspector/agentBundle';

describe('inspector modules', () => {
  beforeEach(() => {
    document.body.innerHTML = '';
    localStorage.clear();
    sessionStorage.clear();
  });

  afterEach(() => {
    vi.restoreAllMocks();
  });

  it('bounds DOM snapshot node count and depth', () => {
    const items = Array.from({ length: 50 }, (_, i) => `<span>item-${i}</span>`).join('');
    document.body.innerHTML = `<main id="app"><div>${items}</div></main>`;

    const snap = captureDomSnapshot({ maxDepth: 2, maxChildren: 10, maxNodes: 12 });
    expect(snap.totalNodes).toBeLessThanOrEqual(12);
    expect(snap.truncated).toBe(true);
    expect(snap.root?.tag).toBe('body');
  });

  it('picks an element via click overlay and cleans up listener', () => {
    document.body.innerHTML = '<button id="cta">Save</button>';
    const picker = new ElementPicker();
    const picked = vi.fn();

    picker.start(picked);
    expect(picker.isActive()).toBe(true);

    const btn = document.getElementById('cta')!;
    btn.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true }));

    expect(picked).toHaveBeenCalledTimes(1);
    expect(picked.mock.calls[0]?.[0].selector).toBe('#cta');
    expect(picker.isActive()).toBe(false);
    expect(document.querySelector('[data-devdeck-picker-overlay]')).toBeNull();
  });

  it('applies live inline CSS edits and reverts cleanly', () => {
    document.body.innerHTML = '<div id="box" style="color: red;">Hello</div>';
    const editor = new StyleEditor();

    const first = editor.applyStyle('#box', 'color', 'blue');
    expect(first.previousValue).toBe('red');
    expect((document.getElementById('box') as HTMLElement).style.color).toBe('blue');

    editor.applyStyle('#box', 'background-color', 'black');
    expect(editor.revertStyle('#box', 'color')).toBe(true);
    expect((document.getElementById('box') as HTMLElement).style.color).toBe('red');
    expect(editor.revertAll()).toBe(1);
    expect((document.getElementById('box') as HTMLElement).style.backgroundColor).toBe('');
  });

  it('caps console ring buffer at 200 entries and handles circular objects safely', () => {
    const obj: Record<string, unknown> = { name: 'loop' };
    obj.self = obj;
    expect(safeSerialize(obj)).toContain('[Circular]');

    const origLogSpy = vi.spyOn(console, 'log').mockImplementation(() => {});
    const events: number[] = [];
    const interceptor = new ConsoleInterceptor();
    interceptor.install((entry) => events.push(entry.id));

    for (let i = 0; i < MAX_CONSOLE_ENTRIES + 25; i += 1) {
      console.log(`msg-${i}`);
    }

    const logs = interceptor.getLogs();
    expect(logs).toHaveLength(MAX_CONSOLE_ENTRIES);
    expect(logs[0]?.message).toBe('msg-25');
    expect(events).toHaveLength(MAX_CONSOLE_ENTRIES + 25);
    expect(origLogSpy).toHaveBeenCalledTimes(MAX_CONSOLE_ENTRIES + 25);

    const repl = interceptor.evalExpression('21 * 2');
    expect(repl).toEqual({ ok: true, value: '42', level: 'log' });

    interceptor.uninstall();
  });

  it('redacts sensitive network headers and bounds fetch ring buffer & previews', async () => {
    const redacted = redactHeaders({
      Authorization: 'Bearer secret-token',
      'X-API-Key': 'abc',
      Cookie: 'sid=xyz',
      'Set-Cookie': 'sid=new',
      'Proxy-Authorization': 'Basic aaa',
      'Content-Type': 'application/json',
    });
    expect(redacted.authorization).toBe('[REDACTED]');
    expect(redacted['x-api-key']).toBe('[REDACTED]');
    expect(redacted.cookie).toBe('[REDACTED]');
    expect(redacted['set-cookie']).toBe('[REDACTED]');
    expect(redacted['proxy-authorization']).toBe('[REDACTED]');
    expect(redacted['content-type']).toBe('application/json');

    const longBody = 'x'.repeat(MAX_PREVIEW_CHARS + 500);
    const originalFetch = window.fetch;
    window.fetch = vi.fn(async () => new Response(longBody, { status: 200, headers: { 'Set-Cookie': 'hidden=1' } }));

    const interceptor = new NetworkInterceptor();
    interceptor.install(() => {});

    for (let i = 0; i < MAX_NETWORK_ENTRIES + 5; i += 1) {
      await window.fetch(`https://example.com/api/${i}`, {
        headers: { Authorization: 'Bearer top-secret' },
      });
    }

    const logs = interceptor.getLogs();
    expect(logs).toHaveLength(MAX_NETWORK_ENTRIES);
    expect(logs[0]?.url).toContain('/api/5');
    expect(logs[0]?.requestHeaders.authorization).toBe('[REDACTED]');
    expect(logs[0]?.responseHeaders['set-cookie']).toBe('[REDACTED]');
    expect(logs[0]?.responsePreview.length).toBeLessThanOrEqual(MAX_PREVIEW_CHARS);

    interceptor.uninstall();
    window.fetch = originalFetch;
  });

  it('reads, updates, and deletes storage entries safely', () => {
    setStorageEntry('localStorage', 'theme', 'dark');
    setStorageEntry('sessionStorage', 'tab', 'ide');
    setStorageEntry('cookies', 'devdeck_mode', 'code');

    const snap = getStorageSnapshot('all');
    expect(snap.localStorage).toEqual([{ key: 'theme', value: 'dark' }]);
    expect(snap.sessionStorage).toEqual([{ key: 'tab', value: 'ide' }]);
    expect(snap.cookies.some((c) => c.key === 'devdeck_mode' && c.value === 'code')).toBe(true);

    expect(deleteStorageEntry('localStorage', 'theme')).toBe(true);
    expect(getStorageSnapshot('localStorage').localStorage).toEqual([]);
  });

  it('builds a Copy for Agent Markdown packet with element CSS, console errors, and failed requests', () => {
    document.title = 'Preview App';
    document.body.innerHTML = '<div id="card">Broken Card</div>';

    const bundle = buildAgentBundle({
      selector: '#card',
      note: 'Card overflows on iPad Split View',
      consoleLogs: [
        { id: 1, timestamp: '2026-12-31T00:00:00Z', level: 'log', message: 'boot ok' },
        { id: 2, timestamp: '2026-12-31T00:00:01Z', level: 'error', message: 'TypeError: x is undefined' },
      ],
      networkLogs: [
        {
          id: 1,
          timestamp: '2026-12-31T00:00:02Z',
          method: 'GET',
          url: 'https://example.com/api/items',
          status: 500,
          ok: false,
          durationMs: 42,
          requestHeaders: {},
          responseHeaders: {},
          responsePreview: '{"error":"boom"}',
          kind: 'fetch',
        },
      ],
    });

    expect(bundle.errorCount).toBe(1);
    expect(bundle.failedRequestCount).toBe(1);
    expect(bundle.markdown).toContain('# DevDeck Debug Context');
    expect(bundle.markdown).toContain('Card overflows on iPad Split View');
    expect(bundle.markdown).toContain('#card');
    expect(bundle.markdown).toContain('TypeError: x is undefined');
    expect(bundle.markdown).toContain('GET https://example.com/api/items');
    expect(bundle.markdown).toContain('500');
  });
});
