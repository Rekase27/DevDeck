export const BRIDGE_VERSION = '1.0.0' as const;

export type ErrorCode =
  | 'UNKNOWN_COMMAND'
  | 'INVALID_PAYLOAD'
  | 'SECURITY_ERROR'
  | 'NOT_FOUND'
  | 'EXECUTION_ERROR';

export interface BridgeError {
  code: ErrorCode;
  message: string;
}

export interface BridgeRequest {
  kind: 'request';
  version: string;
  id: string;
  command: string;
  payload?: Record<string, unknown>;
}

export interface BridgeResponse {
  kind: 'response';
  version: typeof BRIDGE_VERSION;
  id: string;
  ok: boolean;
  result?: unknown;
  error?: BridgeError;
}

export interface BridgeEvent {
  kind: 'event';
  version: typeof BRIDGE_VERSION;
  event: string;
  payload: unknown;
}

export type ShortcutId =
  | 'cmd+w'
  | 'cmd+p'
  | 'cmd+shift+p'
  | 'cmd+n'
  | 'cmd+s'
  | 'cmd+k'
  | 'cmd+b'
  | 'cmd+f'
  | 'cmd+shift+f'
  | 'cmd+z'
  | 'cmd+shift+z'
  | 'ctrl+backtick'
  | 'ctrl+c'
  | 'ctrl+d'
  | 'esc'
  | 'tab'
  | 'shift+tab'
  | 'arrow_up'
  | 'arrow_down'
  | 'arrow_left'
  | 'arrow_right';

export interface RawKeyEventSpec {
  key: string;
  code: string;
  metaKey?: boolean;
  ctrlKey?: boolean;
  altKey?: boolean;
  shiftKey?: boolean;
}

export interface KeyboardDispatchPayload {
  shortcut?: ShortcutId;
  raw?: RawKeyEventSpec;
  platform?: 'apple' | 'pc';
}

export interface KeyboardDispatchResult {
  dispatched: boolean;
  targetTag: string;
  key: string;
  defaultPrevented: boolean;
}

export interface DomNodeSnapshot {
  tag: string;
  id?: string;
  classes?: string[];
  selector: string;
  textPreview?: string;
  childCount: number;
  children?: DomNodeSnapshot[];
  truncated?: boolean;
}

export interface DomSnapshotResult {
  root: DomNodeSnapshot | null;
  totalNodes: number;
  truncated: boolean;
}

export interface ElementPickedPayload {
  selector: string;
  tag: string;
  textPreview: string;
  rect: { x: number; y: number; width: number; height: number };
  computed: Record<string, string>;
}

export interface StylesResult {
  selector: string;
  computed: Record<string, string>;
  inline: Record<string, string>;
}

export interface ApplyStyleResult {
  selector: string;
  property: string;
  value: string;
  previousValue: string;
}

export type ConsoleLevel = 'log' | 'info' | 'warn' | 'error' | 'debug';

export interface ConsoleEntry {
  id: number;
  timestamp: string;
  level: ConsoleLevel;
  message: string;
  source?: string;
}

export interface NetworkEntry {
  id: number;
  timestamp: string;
  method: string;
  url: string;
  status: number;
  ok: boolean;
  durationMs: number;
  requestHeaders: Record<string, string>;
  responseHeaders: Record<string, string>;
  responsePreview: string;
  error?: string;
  kind: 'fetch' | 'xhr';
}

export interface StorageEntry {
  key: string;
  value: string;
}

export type StorageScope = 'localStorage' | 'sessionStorage' | 'cookies';

export interface StorageSnapshotResult {
  localStorage: StorageEntry[];
  sessionStorage: StorageEntry[];
  cookies: StorageEntry[];
  errors: string[];
}

export interface AgentBundleResult {
  markdown: string;
  url: string;
  title: string;
  errorCount: number;
  failedRequestCount: number;
}

export interface ReaderExtractResult {
  title: string;
  url: string;
  markdown: string;
  wordCount: number;
  excerpt: string;
}

export interface AtlasClipPayload {
  title?: string;
  folder?: string;
  tags?: string[];
  related?: string[];
  selectionOnly?: boolean;
  extraNotes?: string;
}

export interface AtlasClipResult {
  path: string;
  filename: string;
  markdown: string;
  sourceUrl: string;
}

export interface DevDeckHostBridge {
  readonly version: typeof BRIDGE_VERSION;
  handleHostMessage(raw: string | BridgeRequest): string;
  destroy(): void;
}
