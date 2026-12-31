import { describe, expect, it, beforeEach, afterEach, vi } from 'vitest';
import { createDevDeckBridge, installDevDeckBridge } from '../src/bridge';
import { BRIDGE_VERSION } from '../src/types';

describe('DevDeck bridge host protocol', () => {
  beforeEach(() => {
    document.body.innerHTML = '<div id="root">Hello</div>';
    delete window.__devdeck;
    delete window.webkit;
    delete window.DevDeckNative;
  });

  afterEach(() => {
    window.__devdeck?.destroy();
    delete window.webkit;
    delete window.DevDeckNative;
  });

  it('installs idempotently and sends bridge.ready via iOS WKWebView handler', () => {
    const iosPost = vi.fn();
    window.webkit = { messageHandlers: { devdeck: { postMessage: iosPost } } };

    const first = installDevDeckBridge();
    const second = installDevDeckBridge();

    expect(second).toBe(first);
    expect(iosPost).toHaveBeenCalledTimes(1);
    const event = JSON.parse(iosPost.mock.calls[0]![0]);
    expect(event.kind).toBe('event');
    expect(event.event).toBe('bridge.ready');
    expect(event.version).toBe(BRIDGE_VERSION);
  });

  it('posts responses to Android JavascriptInterface handler', () => {
    const androidPost = vi.fn();
    window.DevDeckNative = { postMessage: androidPost };

    const bridge = createDevDeckBridge();
    bridge.handleHostMessage(
      JSON.stringify({
        kind: 'request',
        version: BRIDGE_VERSION,
        id: 'req-1',
        command: 'inspector.enable',
        payload: {},
      }),
    );

    expect(androidPost).toHaveBeenCalledTimes(1);
    const res = JSON.parse(androidPost.mock.calls[0]![0]);
    expect(res).toEqual({
      kind: 'response',
      version: BRIDGE_VERSION,
      id: 'req-1',
      ok: true,
      result: { enabled: true },
    });

    bridge.destroy();
  });

  it('returns structured errors for malformed JSON, unknown commands, and forbidden ATLAS paths', () => {
    const bridge = createDevDeckBridge();

    const badJson = JSON.parse(bridge.handleHostMessage('{broken'));
    expect(badJson.ok).toBe(false);
    expect(badJson.error.code).toBe('INVALID_PAYLOAD');

    const unknown = JSON.parse(
      bridge.handleHostMessage({
        kind: 'request',
        version: BRIDGE_VERSION,
        id: 'req-2',
        command: 'nope.command',
      }),
    );
    expect(unknown.ok).toBe(false);
    expect(unknown.error.code).toBe('UNKNOWN_COMMAND');

    const unsafeClip = JSON.parse(
      bridge.handleHostMessage({
        kind: 'request',
        version: BRIDGE_VERSION,
        id: 'req-3',
        command: 'clipper.buildAtlasNote',
        payload: { folder: '.atlas/secret' },
      }),
    );
    expect(unsafeClip.ok).toBe(false);
    expect(unsafeClip.error.code).toBe('SECURITY_ERROR');

    bridge.destroy();
  });
});
