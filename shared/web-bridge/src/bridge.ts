import {
  BRIDGE_VERSION,
  type AtlasClipPayload,
  type BridgeRequest,
  type BridgeResponse,
  type DevDeckHostBridge,
  type ErrorCode,
  type KeyboardDispatchPayload,
  type StorageScope,
} from './types';
import { BridgeTransport } from './transport';
import { dispatchKeyboard } from './keyboard/dispatcher';
import { captureDomSnapshot, ElementPicker } from './inspector/dom';
import { StyleEditor } from './inspector/styles';
import { ConsoleInterceptor } from './inspector/console';
import { NetworkInterceptor } from './inspector/network';
import { deleteStorageEntry, getStorageSnapshot, setStorageEntry } from './inspector/storage';
import { buildAgentBundle } from './inspector/agentBundle';
import {
  buildAtlasClipMarkdown,
  clearFindHighlights,
  extractReaderMarkdown,
  highlightFindMatches,
} from './clipper/reader';

declare global {
  interface Window {
    __devdeck?: DevDeckHostBridge;
  }
}

export interface BridgeInstance extends DevDeckHostBridge {
  readonly transport: BridgeTransport;
}

export function createDevDeckBridge(): BridgeInstance {
  const transport = new BridgeTransport();
  const picker = new ElementPicker();
  const styleEditor = new StyleEditor();
  const consoleInterceptor = new ConsoleInterceptor();
  const networkInterceptor = new NetworkInterceptor();
  let inspectorEnabled = false;

  const ok = (id: string, result: unknown): BridgeResponse => ({
    kind: 'response',
    version: BRIDGE_VERSION,
    id,
    ok: true,
    result,
  });

  const fail = (id: string, code: ErrorCode, message: string): BridgeResponse => ({
    kind: 'response',
    version: BRIDGE_VERSION,
    id,
    ok: false,
    error: { code, message },
  });

  const enableInspector = (): void => {
    if (inspectorEnabled) return;
    inspectorEnabled = true;
    consoleInterceptor.install((entry) => {
      if (inspectorEnabled) transport.emitEvent('inspector.consoleEvent', entry);
    });
    networkInterceptor.install((entry) => {
      if (inspectorEnabled) transport.emitEvent('inspector.networkEvent', entry);
    });
  };

  const disableInspector = (): void => {
    inspectorEnabled = false;
    picker.stop();
    consoleInterceptor.uninstall();
    networkInterceptor.uninstall();
  };

  const execute = (req: BridgeRequest): BridgeResponse => {
    const payload = req.payload ?? {};

    switch (req.command) {
      case 'keyboard.dispatch': {
        const res = dispatchKeyboard(payload as KeyboardDispatchPayload);
        return ok(req.id, res);
      }

      case 'inspector.enable': {
        enableInspector();
        return ok(req.id, { enabled: true });
      }

      case 'inspector.disable': {
        disableInspector();
        return ok(req.id, { enabled: false });
      }

      case 'inspector.getDomSnapshot': {
        const res = captureDomSnapshot({
          maxDepth: typeof payload.maxDepth === 'number' ? payload.maxDepth : undefined,
          maxChildren: typeof payload.maxChildren === 'number' ? payload.maxChildren : undefined,
          maxNodes: typeof payload.maxNodes === 'number' ? payload.maxNodes : undefined,
        });
        return ok(req.id, res);
      }

      case 'inspector.startElementPicker': {
        picker.start((picked) => {
          transport.emitEvent('inspector.elementPicked', picked);
        });
        return ok(req.id, { picking: true });
      }

      case 'inspector.stopElementPicker': {
        picker.stop();
        return ok(req.id, { picking: false });
      }

      case 'inspector.getStyles': {
        if (typeof payload.selector !== 'string' || !payload.selector) {
          return fail(req.id, 'INVALID_PAYLOAD', 'selector is required.');
        }
        return ok(req.id, styleEditor.getStyles(payload.selector));
      }

      case 'inspector.applyStyle': {
        if (
          typeof payload.selector !== 'string' ||
          typeof payload.property !== 'string' ||
          typeof payload.value !== 'string'
        ) {
          return fail(req.id, 'INVALID_PAYLOAD', 'selector, property, and value strings are required.');
        }
        return ok(req.id, styleEditor.applyStyle(payload.selector, payload.property, payload.value));
      }

      case 'inspector.revertStyle': {
        if (typeof payload.selector !== 'string' || typeof payload.property !== 'string') {
          return fail(req.id, 'INVALID_PAYLOAD', 'selector and property strings are required.');
        }
        return ok(req.id, { reverted: styleEditor.revertStyle(payload.selector, payload.property) });
      }

      case 'inspector.revertAllStyles': {
        return ok(req.id, { revertedCount: styleEditor.revertAll() });
      }

      case 'inspector.evalConsole': {
        if (typeof payload.expression !== 'string') {
          return fail(req.id, 'INVALID_PAYLOAD', 'expression string is required.');
        }
        return ok(req.id, consoleInterceptor.evalExpression(payload.expression));
      }

      case 'inspector.getConsoleLogs': {
        return ok(req.id, { entries: consoleInterceptor.getLogs() });
      }

      case 'inspector.clearConsoleLogs': {
        consoleInterceptor.clear();
        return ok(req.id, { cleared: true });
      }

      case 'inspector.getNetworkLogs': {
        return ok(req.id, { entries: networkInterceptor.getLogs() });
      }

      case 'inspector.clearNetworkLogs': {
        networkInterceptor.clear();
        return ok(req.id, { cleared: true });
      }

      case 'inspector.getStorage': {
        const scope = (payload.scope as 'all' | StorageScope | undefined) ?? 'all';
        return ok(req.id, getStorageSnapshot(scope));
      }

      case 'inspector.setStorage': {
        if (
          (payload.scope !== 'localStorage' &&
            payload.scope !== 'sessionStorage' &&
            payload.scope !== 'cookies') ||
          typeof payload.key !== 'string' ||
          typeof payload.value !== 'string'
        ) {
          return fail(req.id, 'INVALID_PAYLOAD', 'scope, key, and value are required.');
        }
        setStorageEntry(payload.scope, payload.key, payload.value);
        return ok(req.id, { updated: true });
      }

      case 'inspector.deleteStorage': {
        if (
          (payload.scope !== 'localStorage' &&
            payload.scope !== 'sessionStorage' &&
            payload.scope !== 'cookies') ||
          typeof payload.key !== 'string'
        ) {
          return fail(req.id, 'INVALID_PAYLOAD', 'scope and key are required.');
        }
        return ok(req.id, { deleted: deleteStorageEntry(payload.scope, payload.key) });
      }

      case 'inspector.buildAgentBundle': {
        return ok(
          req.id,
          buildAgentBundle({
            selector: typeof payload.selector === 'string' ? payload.selector : undefined,
            note: typeof payload.note === 'string' ? payload.note : undefined,
            maxChars: typeof payload.maxChars === 'number' ? payload.maxChars : undefined,
            consoleLogs: consoleInterceptor.getLogs(),
            networkLogs: networkInterceptor.getLogs(),
          }),
        );
      }

      case 'reader.extract': {
        return ok(
          req.id,
          extractReaderMarkdown({
            selectionOnly: Boolean(payload.selectionOnly),
            maxChars: typeof payload.maxChars === 'number' ? payload.maxChars : undefined,
          }),
        );
      }

      case 'clipper.buildAtlasNote': {
        return ok(req.id, buildAtlasClipMarkdown(payload as AtlasClipPayload));
      }

      case 'find.highlight': {
        if (typeof payload.query !== 'string') {
          return fail(req.id, 'INVALID_PAYLOAD', 'query string is required.');
        }
        const matchCount = highlightFindMatches(payload.query, Boolean(payload.caseSensitive));
        return ok(req.id, { query: payload.query, matchCount });
      }

      case 'find.clear': {
        clearFindHighlights();
        return ok(req.id, { cleared: true });
      }

      default:
        return fail(req.id, 'UNKNOWN_COMMAND', `Unknown bridge command: ${req.command}`);
    }
  };

  const handleHostMessage = (raw: string | BridgeRequest): string => {
    let req: BridgeRequest;
    try {
      req = typeof raw === 'string' ? (JSON.parse(raw) as BridgeRequest) : raw;
    } catch {
      return transport.send(fail('unknown', 'INVALID_PAYLOAD', 'Malformed JSON message.'));
    }

    if (!req || req.kind !== 'request' || typeof req.id !== 'string' || typeof req.command !== 'string') {
      return transport.send(fail(req?.id ?? 'unknown', 'INVALID_PAYLOAD', 'Invalid BridgeRequest envelope.'));
    }

    try {
      return transport.send(execute(req));
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      const code: ErrorCode = msg.includes('not found')
        ? 'NOT_FOUND'
        : msg.includes('Unsafe') || msg.includes('Forbidden')
          ? 'SECURITY_ERROR'
          : 'EXECUTION_ERROR';
      return transport.send(fail(req.id, code, msg));
    }
  };

  const destroy = (): void => {
    disableInspector();
    clearFindHighlights();
    styleEditor.revertAll();
    if (window.__devdeck === bridge) {
      delete window.__devdeck;
    }
  };

  const bridge: BridgeInstance = {
    version: BRIDGE_VERSION,
    transport,
    handleHostMessage,
    destroy,
  };

  return bridge;
}

export function installDevDeckBridge(): DevDeckHostBridge {
  if (typeof window !== 'undefined' && window.__devdeck) {
    return window.__devdeck;
  }
  const instance = createDevDeckBridge();
  window.__devdeck = instance;
  instance.transport.emitEvent('bridge.ready', {
    version: BRIDGE_VERSION,
    url: document.location?.href ?? '',
    title: document.title ?? '',
  });
  return instance;
}

if (typeof window !== 'undefined' && typeof document !== 'undefined') {
  installDevDeckBridge();
}
