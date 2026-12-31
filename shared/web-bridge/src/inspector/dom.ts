import type { DomNodeSnapshot, DomSnapshotResult, ElementPickedPayload } from '../types';
import { readKeyComputedStyles } from './styles';

const SKIP_TAGS = new Set(['script', 'style', 'noscript']);
const OVERLAY_ATTR = 'data-devdeck-picker-overlay';

export interface DomSnapshotOptions {
  maxDepth?: number;
  maxChildren?: number;
  maxNodes?: number;
}

function escapeCssIdent(value: string): string {
  if (typeof CSS !== 'undefined' && typeof CSS.escape === 'function') {
    return CSS.escape(value);
  }
  return value.replace(/[^a-zA-Z0-9_-]/g, (ch) => `\\${ch}`);
}

export function buildCssSelector(el: Element): string {
  if (el.id) {
    return `#${escapeCssIdent(el.id)}`;
  }

  const parts: string[] = [];
  let current: Element | null = el;

  while (current && current.nodeType === Node.ELEMENT_NODE && parts.length < 6) {
    const tag = current.tagName.toLowerCase();
    if (tag === 'html') {
      parts.unshift('html');
      break;
    }
    if (tag === 'body') {
      parts.unshift('body');
      break;
    }
    if (current.id) {
      parts.unshift(`#${escapeCssIdent(current.id)}`);
      break;
    }

    let segment = tag;
    const parent: Element | null = current.parentElement;
    if (parent) {
      const sameTagSiblings = Array.from(parent.children).filter(
        (child) => child.tagName === current!.tagName,
      );
      if (sameTagSiblings.length > 1) {
        const index = sameTagSiblings.indexOf(current) + 1;
        segment += `:nth-of-type(${index})`;
      }
    }
    parts.unshift(segment);
    current = parent;
  }

  return parts.join(' > ') || el.tagName.toLowerCase();
}

function getDirectTextPreview(el: Element): string | undefined {
  let text = '';
  for (const node of Array.from(el.childNodes)) {
    if (node.nodeType === Node.TEXT_NODE && node.textContent) {
      text += node.textContent;
    }
  }
  const normalized = text.replace(/\s+/g, ' ').trim();
  if (!normalized) return undefined;
  return normalized.length > 80 ? `${normalized.slice(0, 77)}...` : normalized;
}

export function captureDomSnapshot(
  options: DomSnapshotOptions = {},
  doc: Document = document,
): DomSnapshotResult {
  const maxDepth = Math.max(1, Math.min(options.maxDepth ?? 6, 12));
  const maxChildren = Math.max(1, Math.min(options.maxChildren ?? 40, 200));
  const maxNodes = Math.max(1, Math.min(options.maxNodes ?? 400, 2000));

  const rootEl = doc.body ?? doc.documentElement;
  if (!rootEl) {
    return { root: null, totalNodes: 0, truncated: false };
  }

  let totalNodes = 0;
  let truncated = false;

  const walk = (el: Element, depth: number): DomNodeSnapshot | null => {
    if (el.hasAttribute(OVERLAY_ATTR)) return null;
    if (totalNodes >= maxNodes) {
      truncated = true;
      return null;
    }

    totalNodes += 1;
    const tag = el.tagName.toLowerCase();
    const classList = Array.from(el.classList).slice(0, 6);
    const eligibleChildren = Array.from(el.children).filter(
      (child) => !SKIP_TAGS.has(child.tagName.toLowerCase()) && !child.hasAttribute(OVERLAY_ATTR),
    );

    const node: DomNodeSnapshot = {
      tag,
      selector: buildCssSelector(el),
      childCount: eligibleChildren.length,
    };

    if (el.id) node.id = el.id;
    if (classList.length > 0) node.classes = classList;

    const textPreview = getDirectTextPreview(el);
    if (textPreview) node.textPreview = textPreview;

    if (eligibleChildren.length > 0 && depth < maxDepth) {
      const children: DomNodeSnapshot[] = [];
      const limit = Math.min(eligibleChildren.length, maxChildren);
      for (let i = 0; i < limit; i += 1) {
        const childSnap = walk(eligibleChildren[i]!, depth + 1);
        if (childSnap) children.push(childSnap);
        if (totalNodes >= maxNodes) {
          truncated = true;
          break;
        }
      }
      if (eligibleChildren.length > limit) {
        node.truncated = true;
        truncated = true;
      }
      node.children = children;
    } else if (eligibleChildren.length > 0) {
      node.truncated = true;
      truncated = true;
    }

    return node;
  };

  return {
    root: walk(rootEl, 0),
    totalNodes,
    truncated,
  };
}

export class ElementPicker {
  private active = false;
  private overlay: HTMLDivElement | null = null;
  private onPicked: ((payload: ElementPickedPayload) => void) | null = null;

  private readonly handleMove = (event: MouseEvent): void => {
    if (!this.active) return;
    const el = this.targetElement(event);
    if (el) this.highlight(el);
  };

  private readonly handleClick = (event: MouseEvent): void => {
    if (!this.active) return;
    event.preventDefault();
    event.stopPropagation();

    const el = this.targetElement(event);
    this.stop();

    if (el && this.onPicked) {
      const rect = el.getBoundingClientRect();
      const textPreview = (el.textContent ?? '').replace(/\s+/g, ' ').trim().slice(0, 120);
      this.onPicked({
        selector: buildCssSelector(el),
        tag: el.tagName.toLowerCase(),
        textPreview,
        rect: {
          x: Math.round(rect.x),
          y: Math.round(rect.y),
          width: Math.round(rect.width),
          height: Math.round(rect.height),
        },
        computed: readKeyComputedStyles(el),
      });
    }
  };

  start(onPicked: (payload: ElementPickedPayload) => void): void {
    this.stop();
    this.active = true;
    this.onPicked = onPicked;

    const overlay = document.createElement('div');
    overlay.setAttribute(OVERLAY_ATTR, 'true');
    overlay.style.position = 'fixed';
    overlay.style.pointerEvents = 'none';
    overlay.style.zIndex = '2147483646';
    overlay.style.border = '2px solid #38BDF8';
    overlay.style.background = 'rgba(56, 189, 248, 0.16)';
    overlay.style.borderRadius = '4px';
    overlay.style.display = 'none';
    document.documentElement.appendChild(overlay);
    this.overlay = overlay;

    document.addEventListener('mousemove', this.handleMove, true);
    document.addEventListener('click', this.handleClick, true);
  }

  stop(): void {
    this.active = false;
    document.removeEventListener('mousemove', this.handleMove, true);
    document.removeEventListener('click', this.handleClick, true);
    if (this.overlay) {
      this.overlay.remove();
      this.overlay = null;
    }
  }

  isActive(): boolean {
    return this.active;
  }

  private targetElement(event: MouseEvent): Element | null {
    const target = event.target;
    if (!(target instanceof Element)) return null;
    if (target.hasAttribute(OVERLAY_ATTR)) return null;
    return target;
  }

  private highlight(el: Element): void {
    if (!this.overlay) return;
    const rect = el.getBoundingClientRect();
    this.overlay.style.display = 'block';
    this.overlay.style.left = `${rect.left}px`;
    this.overlay.style.top = `${rect.top}px`;
    this.overlay.style.width = `${rect.width}px`;
    this.overlay.style.height = `${rect.height}px`;
  }
}
