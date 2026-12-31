import { BRIDGE_VERSION, type BridgeEvent, type BridgeResponse } from './types';

export type TransportListener = (json: string, message: BridgeResponse | BridgeEvent) => void;

interface IOSMessageHandler {
  postMessage(message: string): void;
}

interface AndroidBridge {
  postMessage(message: string): void;
}

declare global {
  interface Window {
    webkit?: {
      messageHandlers?: {
        devdeck?: IOSMessageHandler;
      };
    };
    DevDeckNative?: AndroidBridge;
  }
}

export class BridgeTransport {
  private testListener: TransportListener | null = null;

  setTestListener(listener: TransportListener | null): void {
    this.testListener = listener;
  }

  send(message: BridgeResponse | BridgeEvent): string {
    const json = JSON.stringify(message);
    if (this.testListener) {
      this.testListener(json, message);
    }

    const iosHandler = window.webkit?.messageHandlers?.devdeck;
    if (iosHandler && typeof iosHandler.postMessage === 'function') {
      try {
        iosHandler.postMessage(json);
      } catch {
        // Ignore host bridge teardown errors
      }
      return json;
    }

    const androidHandler = window.DevDeckNative;
    if (androidHandler && typeof androidHandler.postMessage === 'function') {
      try {
        androidHandler.postMessage(json);
      } catch {
        // Ignore host bridge teardown errors
      }
      return json;
    }

    return json;
  }

  emitEvent(event: string, payload: unknown): string {
    const envelope: BridgeEvent = {
      kind: 'event',
      version: BRIDGE_VERSION,
      event,
      payload,
    };
    return this.send(envelope);
  }
}
