import type { AgentBundleResult, ConsoleEntry, NetworkEntry } from '../types';
import { readKeyComputedStyles } from './styles';

export const DEFAULT_AGENT_BUNDLE_MAX_CHARS = 16000;

export interface BuildAgentBundleOptions {
  selector?: string;
  note?: string;
  maxChars?: number;
  consoleLogs: ConsoleEntry[];
  networkLogs: NetworkEntry[];
  doc?: Document;
}

export function buildAgentBundle(options: BuildAgentBundleOptions): AgentBundleResult {
  const doc = options.doc ?? document;
  const maxChars = Math.max(500, Math.min(options.maxChars ?? DEFAULT_AGENT_BUNDLE_MAX_CHARS, 64000));
  const url = doc.location?.href ?? '';
  const title = doc.title || 'Untitled Page';
  const viewport = `${window.innerWidth}x${window.innerHeight}`;

  const errorLogs = options.consoleLogs.filter((entry) => entry.level === 'error' || entry.level === 'warn');
  const failedRequests = options.networkLogs.filter((entry) => !entry.ok || entry.status === 0 || entry.status >= 400);

  const sections: string[] = [
    '# DevDeck Debug Context',
    '',
    `- **URL:** ${url}`,
    `- **Title:** ${title}`,
    `- **Viewport:** ${viewport}`,
  ];

  if (options.note?.trim()) {
    sections.push('', '## Note', options.note.trim());
  }

  if (options.selector) {
    const el = doc.querySelector(options.selector);
    if (el) {
      const outer = el.outerHTML.length > 1800 ? `${el.outerHTML.slice(0, 1797)}...` : el.outerHTML;
      const styles = readKeyComputedStyles(el);
      const styleLines = Object.entries(styles).map(([k, v]) => `  ${k}: ${v};`);
      sections.push(
        '',
        '## Selected Element',
        `Selector: \`${options.selector}\``,
        '```html',
        outer,
        '```',
        '```css',
        `${options.selector} {`,
        ...styleLines,
        '}',
        '```',
      );
    }
  }

  sections.push('', `## Console Errors & Warnings (${errorLogs.length})`);
  if (errorLogs.length === 0) {
    sections.push('- None captured.');
  } else {
    for (const entry of errorLogs.slice(-15)) {
      const src = entry.source ? ` (${entry.source})` : '';
      sections.push(`- **[${entry.level.toUpperCase()}]**${src} ${entry.message.replace(/\n/g, ' ')}`);
    }
  }

  sections.push('', `## Failed Network Requests (${failedRequests.length})`);
  if (failedRequests.length === 0) {
    sections.push('- None captured.');
  } else {
    for (const req of failedRequests.slice(-15)) {
      const reason = req.error ? ` — ${req.error}` : '';
      sections.push(`- \`${req.method} ${req.url}\` → **${req.status}** (${req.durationMs}ms)${reason}`);
      if (req.responsePreview) {
        sections.push(`  > ${req.responsePreview.slice(0, 240).replace(/\n/g, ' ')}`);
      }
    }
  }

  let markdown = sections.join('\n');
  if (markdown.length > maxChars) {
    markdown = `${markdown.slice(0, maxChars - 20)}\n\n...(truncated)`;
  }

  return {
    markdown,
    url,
    title,
    errorCount: errorLogs.length,
    failedRequestCount: failedRequests.length,
  };
}
