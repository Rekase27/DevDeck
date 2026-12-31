import type { ConsoleEntry, ConsoleLevel } from '../types';

export const MAX_CONSOLE_ENTRIES = 200;

export function safeSerialize(value: unknown): string {
  if (typeof value === 'string') return value;
  if (value instanceof Error) {
    return value.stack ? `${value.name}: ${value.message}\n${value.stack}` : `${value.name}: ${value.message}`;
  }
  if (typeof value === 'undefined') return 'undefined';
  if (value === null || typeof value === 'number' || typeof value === 'boolean' || typeof value === 'bigint') {
    return String(value);
  }
  if (typeof value === 'symbol') return value.toString();
  if (typeof value === 'function') return `[Function ${value.name || 'anonymous'}]`;

  const seen = new WeakSet<object>();
  try {
    return JSON.stringify(
      value,
      (_key, val: unknown) => {
        if (typeof val === 'object' && val !== null) {
          if (seen.has(val)) return '[Circular]';
          seen.add(val);
        }
        if (typeof val === 'bigint') return val.toString();
        return val;
      },
      2,
    );
  } catch {
    return Object.prototype.toString.call(value);
  }
}

export class ConsoleInterceptor {
  private readonly entries: ConsoleEntry[] = [];
  private nextId = 1;
  private installed = false;
  private onEvent: ((entry: ConsoleEntry) => void) | null = null;
  private readonly originals = new Map<ConsoleLevel, (...args: unknown[]) => void>();

  private readonly handleError = (event: ErrorEvent): void => {
    this.record('error', event.error ?? event.message, event.filename ? `${event.filename}:${event.lineno}` : undefined);
  };

  private readonly handleRejection = (event: PromiseRejectionEvent): void => {
    this.record('error', `Unhandled promise rejection: ${safeSerialize(event.reason)}`);
  };

  install(onEvent: (entry: ConsoleEntry) => void): void {
    this.onEvent = onEvent;
    if (this.installed) return;
    this.installed = true;

    const levels: ConsoleLevel[] = ['log', 'info', 'warn', 'error', 'debug'];
    for (const level of levels) {
      const original = console[level].bind(console);
      this.originals.set(level, original);
      console[level] = (...args: unknown[]) => {
        const message = args.map((item) => safeSerialize(item)).join(' ');
        this.record(level, message);
        original(...args);
      };
    }

    window.addEventListener('error', this.handleError);
    window.addEventListener('unhandledrejection', this.handleRejection);
  }

  uninstall(): void {
    if (!this.installed) return;
    this.installed = false;

    for (const [level, original] of this.originals.entries()) {
      console[level] = original;
    }
    this.originals.clear();
    window.removeEventListener('error', this.handleError);
    window.removeEventListener('unhandledrejection', this.handleRejection);
    this.onEvent = null;
  }

  getLogs(): ConsoleEntry[] {
    return [...this.entries];
  }

  clear(): void {
    this.entries.length = 0;
  }

  evalExpression(expression: string): { ok: boolean; value: string; level: 'log' | 'error' } {
    try {
      // eslint-disable-next-line no-new-func
      const fn = new Function(`"use strict"; return (${expression});`);
      const value = fn();
      const text = safeSerialize(value);
      this.record('log', `> ${expression}\n${text}`);
      return { ok: true, value: text, level: 'log' };
    } catch (err) {
      const message = safeSerialize(err);
      this.record('error', `> ${expression}\n${message}`);
      return { ok: false, value: message, level: 'error' };
    }
  }

  private record(level: ConsoleLevel, raw: unknown, source?: string): void {
    const message = typeof raw === 'string' ? raw : safeSerialize(raw);
    const truncated = message.length > 4000 ? `${message.slice(0, 3997)}...` : message;

    const entry: ConsoleEntry = {
      id: this.nextId,
      timestamp: new Date().toISOString(),
      level,
      message: truncated,
    };
    if (source) entry.source = source;
    this.nextId += 1;

    if (this.entries.length >= MAX_CONSOLE_ENTRIES) {
      this.entries.shift();
    }
    this.entries.push(entry);

    if (this.onEvent) {
      this.onEvent(entry);
    }
  }
}
