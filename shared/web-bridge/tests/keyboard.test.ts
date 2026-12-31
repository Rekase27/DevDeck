import { describe, expect, it, vi, beforeEach } from 'vitest';
import { dispatchKeyboard, normalizeShortcut, resolveKeyTarget } from '../src/keyboard/dispatcher';

describe('keyboard dispatcher', () => {
  beforeEach(() => {
    document.body.innerHTML = '';
  });

  it('normalizes Apple cmd shortcuts to metaKey and PC cmd shortcuts to ctrlKey', () => {
    const apple = normalizeShortcut('cmd+shift+p', 'apple');
    expect(apple).toEqual({
      key: 'P',
      code: 'KeyP',
      metaKey: true,
      ctrlKey: false,
      altKey: false,
      shiftKey: true,
    });

    const pc = normalizeShortcut('cmd+w', 'pc');
    expect(pc).toEqual({
      key: 'w',
      code: 'KeyW',
      metaKey: false,
      ctrlKey: true,
      altKey: false,
      shiftKey: false,
    });
  });

  it('prefers Monaco inputarea when no element is focused', () => {
    document.body.innerHTML = '<div class="monaco-editor"><textarea class="inputarea"></textarea></div>';
    const monaco = document.querySelector('textarea.inputarea')!;
    expect(resolveKeyTarget()).toBe(monaco);
  });

  it('falls back to xterm helper textarea when Monaco is absent', () => {
    document.body.innerHTML = '<div class="xterm"><textarea class="xterm-helper-textarea"></textarea></div>';
    const xterm = document.querySelector('.xterm-helper-textarea')!;
    expect(resolveKeyTarget()).toBe(xterm);
  });

  it('dispatches bubbles/cancelable/composed keydown and keyup events to active element', () => {
    document.body.innerHTML = '<input id="editor" type="text" />';
    const input = document.getElementById('editor') as HTMLInputElement;
    input.focus();

    const downSpy = vi.fn((event: KeyboardEvent) => {
      expect(event.metaKey).toBe(true);
      expect(event.key).toBe('w');
      expect(event.bubbles).toBe(true);
      expect(event.cancelable).toBe(true);
      expect(event.composed).toBe(true);
      event.preventDefault();
    });
    const upSpy = vi.fn();

    input.addEventListener('keydown', downSpy);
    input.addEventListener('keyup', upSpy);

    const res = dispatchKeyboard({ shortcut: 'cmd+w', platform: 'apple' });
    expect(res).toEqual({
      dispatched: true,
      targetTag: 'input',
      key: 'w',
      defaultPrevented: true,
    });
    expect(downSpy).toHaveBeenCalledTimes(1);
    expect(upSpy).toHaveBeenCalledTimes(1);
  });

  it('supports raw key events and throws on missing specs', () => {
    const spy = vi.fn();
    document.body.addEventListener('keydown', spy);

    const res = dispatchKeyboard({
      raw: { key: '`', code: 'Backquote', ctrlKey: true },
    });
    expect(res.dispatched).toBe(true);
    expect(res.key).toBe('`');
    expect(spy).toHaveBeenCalledTimes(1);

    expect(() => dispatchKeyboard({})).toThrow();
  });
});
