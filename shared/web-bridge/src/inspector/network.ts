import type { NetworkEntry } from '../types';

export const MAX_NETWORK_ENTRIES = 200;
export const MAX_PREVIEW_CHARS = 1024;

const REDACTED_HEADERS = new Set([
  'authorization',
  'proxy-authorization',
  'cookie',
  'set-cookie',
  'x-api-key',
]);

function isHeadersLike(value: unknown): value is Headers {
  return (
    typeof value === 'object' &&
    value !== null &&
    typeof (value as { forEach?: unknown }).forEach === 'function' &&
    typeof (value as { get?: unknown }).get === 'function'
  );
}

export function redactHeaders(rawHeaders: Record<string, string> | Headers | undefined): Record<string, string> {
  const result: Record<string, string> = {};
  if (!rawHeaders) return result;

  if (isHeadersLike(rawHeaders)) {
    rawHeaders.forEach((value, key) => {
      result[key.toLowerCase()] = REDACTED_HEADERS.has(key.toLowerCase()) ? '[REDACTED]' : value;
    });
    return result;
  }

  for (const [key, value] of Object.entries(rawHeaders)) {
    const lower = key.toLowerCase();
    result[lower] = REDACTED_HEADERS.has(lower) ? '[REDACTED]' : String(value);
  }
  return result;
}

function parseRawHeaderString(raw: string): Record<string, string> {
  const out: Record<string, string> = {};
  for (const line of raw.split(/\r?\n/)) {
    const idx = line.indexOf(':');
    if (idx <= 0) continue;
    const key = line.slice(0, idx).trim();
    const val = line.slice(idx + 1).trim();
    out[key] = val;
  }
  return redactHeaders(out);
}

function truncatePreview(text: string): string {
  if (text.length <= MAX_PREVIEW_CHARS) return text;
  return `${text.slice(0, MAX_PREVIEW_CHARS - 3)}...`;
}

function headersInitToRecord(init: HeadersInit | undefined): Record<string, string> {
  if (!init) return {};
  if (isHeadersLike(init)) {
    return redactHeaders(init);
  }
  if (Array.isArray(init)) {
    const obj: Record<string, string> = {};
    for (const [k, v] of init) {
      obj[k] = v;
    }
    return redactHeaders(obj);
  }
  return redactHeaders(init);
}

interface XhrMeta {
  method: string;
  url: string;
  startTime: number;
  requestHeaders: Record<string, string>;
}

export class NetworkInterceptor {
  private readonly entries: NetworkEntry[] = [];
  private nextId = 1;
  private installed = false;
  private onEvent: ((entry: NetworkEntry) => void) | null = null;
  private originalFetch: typeof window.fetch | null = null;
  private originalXhrOpen: typeof XMLHttpRequest.prototype.open | null = null;
  private originalXhrSetHeader: typeof XMLHttpRequest.prototype.setRequestHeader | null = null;
  private originalXhrSend: typeof XMLHttpRequest.prototype.send | null = null;

  install(onEvent: (entry: NetworkEntry) => void): void {
    this.onEvent = onEvent;
    if (this.installed) return;
    this.installed = true;

    this.installFetch();
    this.installXhr();
  }

  uninstall(): void {
    if (!this.installed) return;
    this.installed = false;

    if (this.originalFetch) {
      window.fetch = this.originalFetch;
      this.originalFetch = null;
    }
    if (this.originalXhrOpen) {
      XMLHttpRequest.prototype.open = this.originalXhrOpen;
      this.originalXhrOpen = null;
    }
    if (this.originalXhrSetHeader) {
      XMLHttpRequest.prototype.setRequestHeader = this.originalXhrSetHeader;
      this.originalXhrSetHeader = null;
    }
    if (this.originalXhrSend) {
      XMLHttpRequest.prototype.send = this.originalXhrSend;
      this.originalXhrSend = null;
    }
    this.onEvent = null;
  }

  getLogs(): NetworkEntry[] {
    return [...this.entries];
  }

  clear(): void {
    this.entries.length = 0;
  }

  private push(entry: Omit<NetworkEntry, 'id' | 'timestamp'>): void {
    const full: NetworkEntry = {
      id: this.nextId,
      timestamp: new Date().toISOString(),
      ...entry,
    };
    this.nextId += 1;

    if (this.entries.length >= MAX_NETWORK_ENTRIES) {
      this.entries.shift();
    }
    this.entries.push(full);

    if (this.onEvent) {
      this.onEvent(full);
    }
  }

  private installFetch(): void {
    if (typeof window.fetch !== 'function') return;
    const orig = window.fetch.bind(window);
    this.originalFetch = window.fetch;

    window.fetch = async (input: RequestInfo | URL, init?: RequestInit): Promise<Response> => {
      const startTime = Date.now();
      const url = typeof input === 'string' ? input : input instanceof URL ? input.toString() : input.url;
      const method = (init?.method ?? (input instanceof Request ? input.method : 'GET')).toUpperCase();
      const reqHeaders = headersInitToRecord(init?.headers ?? (input instanceof Request ? input.headers : undefined));

      try {
        const res = await orig(input, init);
        const durationMs = Math.max(0, Date.now() - startTime);
        let preview = '';
        try {
          const clone = res.clone();
          preview = truncatePreview(await clone.text());
        } catch {
          preview = '';
        }

        this.push({
          method,
          url,
          status: res.status,
          ok: res.ok,
          durationMs,
          requestHeaders: reqHeaders,
          responseHeaders: redactHeaders(res.headers),
          responsePreview: preview,
          kind: 'fetch',
        });
        return res;
      } catch (err) {
        const durationMs = Math.max(0, Date.now() - startTime);
        this.push({
          method,
          url,
          status: 0,
          ok: false,
          durationMs,
          requestHeaders: reqHeaders,
          responseHeaders: {},
          responsePreview: '',
          error: err instanceof Error ? err.message : String(err),
          kind: 'fetch',
        });
        throw err;
      }
    };
  }

  private installXhr(): void {
    if (typeof XMLHttpRequest === 'undefined') return;
    const self = this;
    const metaMap = new WeakMap<XMLHttpRequest, XhrMeta>();

    this.originalXhrOpen = XMLHttpRequest.prototype.open;
    this.originalXhrSetHeader = XMLHttpRequest.prototype.setRequestHeader;
    this.originalXhrSend = XMLHttpRequest.prototype.send;

    const origOpen = this.originalXhrOpen;
    const origSetHeader = this.originalXhrSetHeader;
    const origSend = this.originalXhrSend;

    XMLHttpRequest.prototype.open = function open(
      this: XMLHttpRequest,
      method: string,
      url: string | URL,
      async?: boolean,
      username?: string | null,
      password?: string | null,
    ): void {
      metaMap.set(this, {
        method: method.toUpperCase(),
        url: String(url),
        startTime: Date.now(),
        requestHeaders: {},
      });
      return origOpen.call(this, method, url, async ?? true, username, password);
    };

    XMLHttpRequest.prototype.setRequestHeader = function setRequestHeader(
      this: XMLHttpRequest,
      name: string,
      value: string,
    ): void {
      const meta = metaMap.get(this);
      if (meta) {
        meta.requestHeaders[name] = value;
      }
      return origSetHeader.call(this, name, value);
    };

    XMLHttpRequest.prototype.send = function send(
      this: XMLHttpRequest,
      body?: Document | XMLHttpRequestBodyInit | null,
    ): void {
      const meta = metaMap.get(this);
      if (meta) {
        meta.startTime = Date.now();
        this.addEventListener(
          'loadend',
          () => {
            const durationMs = Math.max(0, Date.now() - meta.startTime);
            const rawResponseHeaders = this.getAllResponseHeaders?.() ?? '';
            const preview =
              this.responseType === '' || this.responseType === 'text'
                ? truncatePreview(String(this.responseText ?? ''))
                : '';

            self.push({
              method: meta.method,
              url: meta.url,
              status: this.status,
              ok: this.status >= 200 && this.status < 400,
              durationMs,
              requestHeaders: redactHeaders(meta.requestHeaders),
              responseHeaders: parseRawHeaderString(rawResponseHeaders),
              responsePreview: preview,
              kind: 'xhr',
            });
          },
          { once: true },
        );
      }
      return origSend.call(this, body);
    };
  }
}
