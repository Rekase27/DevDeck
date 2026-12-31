import type { KeyboardDispatchPayload, KeyboardDispatchResult, RawKeyEventSpec, ShortcutId } from '../types';

interface ShortcutSpec {
  key: string;
  code: string;
  cmd?: boolean;
  ctrl?: boolean;
  alt?: boolean;
  shift?: boolean;
}

export const SHORTCUT_MAP: Record<ShortcutId, ShortcutSpec> = {
  'cmd+w': { key: 'w', code: 'KeyW', cmd: true },
  'cmd+p': { key: 'p', code: 'KeyP', cmd: true },
  'cmd+shift+p': { key: 'P', code: 'KeyP', cmd: true, shift: true },
  'cmd+n': { key: 'n', code: 'KeyN', cmd: true },
  'cmd+s': { key: 's', code: 'KeyS', cmd: true },
  'cmd+k': { key: 'k', code: 'KeyK', cmd: true },
  'cmd+b': { key: 'b', code: 'KeyB', cmd: true },
  'cmd+f': { key: 'f', code: 'KeyF', cmd: true },
  'cmd+shift+f': { key: 'F', code: 'KeyF', cmd: true, shift: true },
  'cmd+z': { key: 'z', code: 'KeyZ', cmd: true },
  'cmd+shift+z': { key: 'Z', code: 'KeyZ', cmd: true, shift: true },
  'ctrl+backtick': { key: '`', code: 'Backquote', ctrl: true },
  'ctrl+c': { key: 'c', code: 'KeyC', ctrl: true },
  'ctrl+d': { key: 'd', code: 'KeyD', ctrl: true },
  esc: { key: 'Escape', code: 'Escape' },
  tab: { key: 'Tab', code: 'Tab' },
  'shift+tab': { key: 'Tab', code: 'Tab', shift: true },
  arrow_up: { key: 'ArrowUp', code: 'ArrowUp' },
  arrow_down: { key: 'ArrowDown', code: 'ArrowDown' },
  arrow_left: { key: 'ArrowLeft', code: 'ArrowLeft' },
  arrow_right: { key: 'ArrowRight', code: 'ArrowRight' },
};

export function resolveKeyTarget(doc: Document = document): EventTarget {
  const active = doc.activeElement;
  if (active && active !== doc.body && active !== doc.documentElement) {
    return active;
  }

  const monaco = doc.querySelector('.monaco-editor textarea.inputarea');
  if (monaco) {
    return monaco;
  }

  const xterm = doc.querySelector('.xterm-helper-textarea');
  if (xterm) {
    return xterm;
  }

  return doc.body ?? doc;
}

function buildKeyboardInit(spec: RawKeyEventSpec): KeyboardEventInit {
  return {
    key: spec.key,
    code: spec.code,
    metaKey: Boolean(spec.metaKey),
    ctrlKey: Boolean(spec.ctrlKey),
    altKey: Boolean(spec.altKey),
    shiftKey: Boolean(spec.shiftKey),
    bubbles: true,
    cancelable: true,
    composed: true,
  };
}

export function normalizeShortcut(
  shortcut: ShortcutId,
  platform: 'apple' | 'pc' = 'apple',
): RawKeyEventSpec {
  const def = SHORTCUT_MAP[shortcut];
  if (!def) {
    throw new Error(`Unsupported shortcut: ${String(shortcut)}`);
  }
  const useMeta = Boolean(def.cmd) && platform === 'apple';
  const useCtrl = Boolean(def.ctrl) || (Boolean(def.cmd) && platform === 'pc');
  return {
    key: def.key,
    code: def.code,
    metaKey: useMeta,
    ctrlKey: useCtrl,
    altKey: Boolean(def.alt),
    shiftKey: Boolean(def.shift),
  };
}

export function dispatchKeyboard(
  payload: KeyboardDispatchPayload,
  doc: Document = document,
): KeyboardDispatchResult {
  const platform = payload.platform ?? 'apple';
  let spec: RawKeyEventSpec;

  if (payload.shortcut) {
    if (!(payload.shortcut in SHORTCUT_MAP)) {
      throw new Error(`Unknown shortcut ID: ${String(payload.shortcut)}`);
    }
    spec = normalizeShortcut(payload.shortcut, platform);
  } else if (payload.raw && typeof payload.raw.key === 'string' && typeof payload.raw.code === 'string') {
    spec = payload.raw;
  } else {
    throw new Error('Either a valid "shortcut" or "raw" key event spec is required.');
  }

  const target = resolveKeyTarget(doc);
  const init = buildKeyboardInit(spec);

  const keyDown = new KeyboardEvent('keydown', init);
  const keyUp = new KeyboardEvent('keyup', init);

  const notCancelled = target.dispatchEvent(keyDown);
  target.dispatchEvent(keyUp);

  const targetTag = target instanceof Element ? target.tagName.toLowerCase() : 'document';

  return {
    dispatched: true,
    targetTag,
    key: spec.key,
    defaultPrevented: !notCancelled || keyDown.defaultPrevented,
  };
}
