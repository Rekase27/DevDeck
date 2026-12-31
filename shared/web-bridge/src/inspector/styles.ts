import type { ApplyStyleResult, StylesResult } from '../types';

export const KEY_STYLE_PROPERTIES = [
  'display',
  'position',
  'width',
  'height',
  'margin',
  'padding',
  'color',
  'background-color',
  'font-family',
  'font-size',
  'font-weight',
  'line-height',
  'border',
  'border-radius',
  'flex-direction',
  'justify-content',
  'align-items',
  'gap',
  'opacity',
  'z-index',
] as const;

export function readKeyComputedStyles(el: Element): Record<string, string> {
  const computed: Record<string, string> = {};
  const style = window.getComputedStyle(el);
  for (const prop of KEY_STYLE_PROPERTIES) {
    const val = style.getPropertyValue(prop);
    if (val) computed[prop] = val;
  }
  return computed;
}

export class StyleEditor {
  // selector -> property -> original inline value (captured before first edit)
  private readonly originals = new Map<string, Map<string, string>>();

  getStyles(selector: string, doc: Document = document): StylesResult {
    const el = doc.querySelector(selector);
    if (!el) {
      throw new Error(`Element not found for selector: ${selector}`);
    }

    const computed = readKeyComputedStyles(el);
    const inline: Record<string, string> = {};
    if (el instanceof HTMLElement || el instanceof SVGElement) {
      for (let i = 0; i < el.style.length; i += 1) {
        const name = el.style.item(i);
        inline[name] = el.style.getPropertyValue(name);
      }
    }

    return { selector, computed, inline };
  }

  applyStyle(
    selector: string,
    property: string,
    value: string,
    doc: Document = document,
  ): ApplyStyleResult {
    const el = doc.querySelector(selector);
    if (!el || !(el instanceof HTMLElement || el instanceof SVGElement)) {
      throw new Error(`Editable element not found for selector: ${selector}`);
    }

    const normalizedProp = property.trim().toLowerCase();
    const previousValue = el.style.getPropertyValue(normalizedProp);

    let propMap = this.originals.get(selector);
    if (!propMap) {
      propMap = new Map<string, string>();
      this.originals.set(selector, propMap);
    }
    if (!propMap.has(normalizedProp)) {
      propMap.set(normalizedProp, previousValue);
    }

    el.style.setProperty(normalizedProp, value);
    return {
      selector,
      property: normalizedProp,
      value,
      previousValue,
    };
  }

  revertStyle(selector: string, property: string, doc: Document = document): boolean {
    const propMap = this.originals.get(selector);
    const normalizedProp = property.trim().toLowerCase();
    if (!propMap || !propMap.has(normalizedProp)) {
      return false;
    }

    const original = propMap.get(normalizedProp) ?? '';
    const el = doc.querySelector(selector);
    if (el && (el instanceof HTMLElement || el instanceof SVGElement)) {
      if (original) {
        el.style.setProperty(normalizedProp, original);
      } else {
        el.style.removeProperty(normalizedProp);
      }
    }

    propMap.delete(normalizedProp);
    if (propMap.size === 0) {
      this.originals.delete(selector);
    }
    return true;
  }

  revertAll(doc: Document = document): number {
    let count = 0;
    for (const [selector, propMap] of this.originals.entries()) {
      const el = doc.querySelector(selector);
      for (const [prop, original] of propMap.entries()) {
        if (el && (el instanceof HTMLElement || el instanceof SVGElement)) {
          if (original) {
            el.style.setProperty(prop, original);
          } else {
            el.style.removeProperty(prop);
          }
        }
        count += 1;
      }
    }
    this.originals.clear();
    return count;
  }
}
