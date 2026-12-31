import type { AtlasClipPayload, AtlasClipResult, ReaderExtractResult } from '../types';

const STRIP_TAGS = new Set(['script', 'style', 'noscript', 'nav', 'footer', 'aside', 'svg', 'iframe']);
const FIND_ATTR = 'data-devdeck-find';

function convertNodeToMarkdown(node: Node): string {
  if (node.nodeType === Node.TEXT_NODE) {
    return (node.textContent ?? '').replace(/\s+/g, ' ');
  }
  if (node.nodeType !== Node.ELEMENT_NODE) {
    return '';
  }

  const el = node as Element;
  const tag = el.tagName.toLowerCase();
  if (STRIP_TAGS.has(tag)) return '';

  const inner = (): string => Array.from(el.childNodes).map(convertNodeToMarkdown).join('');

  switch (tag) {
    case 'h1':
      return `\n\n# ${inner().trim()}\n\n`;
    case 'h2':
      return `\n\n## ${inner().trim()}\n\n`;
    case 'h3':
      return `\n\n### ${inner().trim()}\n\n`;
    case 'h4':
      return `\n\n#### ${inner().trim()}\n\n`;
    case 'p':
      return `\n\n${inner().trim()}\n\n`;
    case 'br':
      return '\n';
    case 'strong':
    case 'b': {
      const t = inner().trim();
      return t ? `**${t}**` : '';
    }
    case 'em':
    case 'i': {
      const t = inner().trim();
      return t ? `*${t}*` : '';
    }
    case 'code': {
      if (el.parentElement?.tagName.toLowerCase() === 'pre') {
        return el.textContent ?? '';
      }
      const t = (el.textContent ?? '').trim();
      return t ? `\`${t}\`` : '';
    }
    case 'pre': {
      const codeEl = el.querySelector('code');
      const langClass = codeEl?.className ?? el.className ?? '';
      const langMatch = langClass.match(/language-([a-zA-Z0-9_-]+)/);
      const lang = langMatch ? langMatch[1] : '';
      const content = (codeEl?.textContent ?? el.textContent ?? '').replace(/\n+$/, '');
      return `\n\n\`\`\`${lang}\n${content}\n\`\`\`\n\n`;
    }
    case 'a': {
      const text = inner().trim();
      const href = el.getAttribute('href')?.trim();
      if (!text) return '';
      if (!href || href.startsWith('javascript:')) return text;
      return `[${text}](${href})`;
    }
    case 'blockquote': {
      const lines = inner()
        .trim()
        .split('\n')
        .map((line) => `> ${line}`);
      return `\n\n${lines.join('\n')}\n\n`;
    }
    case 'ul': {
      const items = Array.from(el.children)
        .filter((child) => child.tagName.toLowerCase() === 'li')
        .map((li) => `- ${convertNodeToMarkdown(li).trim()}`);
      return `\n\n${items.join('\n')}\n\n`;
    }
    case 'ol': {
      const items = Array.from(el.children)
        .filter((child) => child.tagName.toLowerCase() === 'li')
        .map((li, i) => `${i + 1}. ${convertNodeToMarkdown(li).trim()}`);
      return `\n\n${items.join('\n')}\n\n`;
    }
    case 'li':
      return inner().trim();
    default:
      return inner();
  }
}

export function extractReaderMarkdown(
  options: { selectionOnly?: boolean; maxChars?: number } = {},
  doc: Document = document,
): ReaderExtractResult {
  const url = doc.location?.href ?? '';
  const title = (doc.title || doc.querySelector('h1')?.textContent || 'Untitled Page').trim();
  const maxChars = Math.max(200, Math.min(options.maxChars ?? 30000, 100000));

  let markdown = '';

  if (options.selectionOnly) {
    const selection = window.getSelection();
    if (selection && selection.rangeCount > 0 && selection.toString().trim()) {
      const wrapper = doc.createElement('div');
      wrapper.appendChild(selection.getRangeAt(0).cloneContents());
      markdown = convertNodeToMarkdown(wrapper);
    }
  }

  if (!markdown.trim()) {
    const root = doc.querySelector('article') ?? doc.querySelector('main') ?? doc.body ?? doc.documentElement;
    markdown = root ? convertNodeToMarkdown(root) : '';
  }

  markdown = markdown.replace(/[ \t]+\n/g, '\n').replace(/\n{3,}/g, '\n\n').trim();
  if (markdown.length > maxChars) {
    markdown = `${markdown.slice(0, maxChars - 20)}\n\n...(truncated)`;
  }

  const words = markdown ? markdown.split(/\s+/).filter(Boolean).length : 0;
  const excerpt = markdown.replace(/[#>*`[\]()]/g, '').replace(/\s+/g, ' ').trim().slice(0, 200);

  return {
    title,
    url,
    markdown,
    wordCount: words,
    excerpt,
  };
}

export function sanitizeVaultFolder(folder: string | undefined): string {
  const cleaned = (folder ?? 'DevDeck').trim().replace(/\/+$/, '');
  if (!cleaned) return 'DevDeck';
  if (
    cleaned.startsWith('/') ||
    cleaned.includes('\\') ||
    cleaned.includes('..') ||
    /[\x00-\x1f]/.test(cleaned)
  ) {
    throw new Error(`Unsafe vault folder path: ${folder}`);
  }
  const segments = cleaned.split('/');
  if (segments.some((seg) => seg === '' || seg === '.' || seg === '..' || seg.toLowerCase() === '.atlas')) {
    throw new Error(`Forbidden vault folder path: ${folder}`);
  }
  return segments.join('/');
}

export function sanitizeNoteFilename(title: string): string {
  const safe = title
    .replace(/[\\/:*?"<>|\x00-\x1f]/g, '-')
    .replace(/\.\.+/g, '.')
    .replace(/\s+/g, ' ')
    .trim()
    .slice(0, 80);
  const stem = safe.replace(/\.md$/i, '').replace(/^\.+/, '').trim() || 'Web Clip';
  return `${stem}.md`;
}

export function buildAtlasClipMarkdown(
  payload: AtlasClipPayload = {},
  doc: Document = document,
  now: Date = new Date(),
): AtlasClipResult {
  const extracted = extractReaderMarkdown({ selectionOnly: payload.selectionOnly }, doc);
  const title = (payload.title?.trim() || extracted.title || 'Web Clip').trim();
  const folder = sanitizeVaultFolder(payload.folder);
  const filename = sanitizeNoteFilename(title);
  const path = `${folder}/${filename}`;

  const tags = Array.from(new Set(['devdeck', 'web-clip', ...(payload.tags ?? [])]))
    .map((t) => t.replace(/[^a-zA-Z0-9_-]/g, '-').toLowerCase())
    .filter(Boolean);

  const related = (payload.related ?? [])
    .map((item) => item.trim())
    .filter(Boolean)
    .map((item) => (item.startsWith('[[') && item.endsWith(']]') ? item : `[[${item}]]`));

  const frontmatter: string[] = [
    '---',
    'type: Web clip',
    'status: Inbox',
    `source_url: ${extracted.url}`,
    `clipped_at: ${now.toISOString()}`,
    `tags: [${tags.join(', ')}]`,
  ];

  if (related.length > 0) {
    frontmatter.push('related:');
    for (const rel of related) {
      frontmatter.push(`  - "${rel.replace(/"/g, '')}"`);
    }
  }
  frontmatter.push('---');

  const body: string[] = [
    `# ${title}`,
    '',
    extracted.url ? `> Source: [${title}](${extracted.url})` : '',
  ].filter((line, idx) => !(idx === 2 && line === ''));

  if (payload.extraNotes?.trim()) {
    body.push('', '## Notes', '', payload.extraNotes.trim());
  }

  if (extracted.markdown) {
    body.push('', extracted.markdown);
  }

  return {
    path,
    filename,
    markdown: `${frontmatter.join('\n')}\n${body.join('\n')}\n`,
    sourceUrl: extracted.url,
  };
}

export function clearFindHighlights(doc: Document = document): void {
  const marks = Array.from(doc.querySelectorAll(`mark[${FIND_ATTR}="true"]`));
  for (const mark of marks) {
    const parent = mark.parentNode;
    if (!parent) continue;
    const text = doc.createTextNode(mark.textContent ?? '');
    parent.replaceChild(text, mark);
    parent.normalize();
  }
}

export function highlightFindMatches(
  query: string,
  caseSensitive = false,
  doc: Document = document,
): number {
  clearFindHighlights(doc);
  if (!query) return 0;

  const root = doc.body;
  if (!root) return 0;

  const needle = caseSensitive ? query : query.toLowerCase();
  const walker = doc.createTreeWalker(root, NodeFilter.SHOW_TEXT, {
    acceptNode(node) {
      const parentTag = node.parentElement?.tagName.toLowerCase() ?? '';
      if (STRIP_TAGS.has(parentTag) || node.parentElement?.hasAttribute(FIND_ATTR)) {
        return NodeFilter.FILTER_REJECT;
      }
      return NodeFilter.FILTER_ACCEPT;
    },
  });

  const targets: Text[] = [];
  let current = walker.nextNode();
  while (current) {
    if (current instanceof Text && current.nodeValue) {
      const hay = caseSensitive ? current.nodeValue : current.nodeValue.toLowerCase();
      if (hay.includes(needle)) {
        targets.push(current);
      }
    }
    current = walker.nextNode();
  }

  let matchCount = 0;
  for (const textNode of targets) {
    const original = textNode.nodeValue ?? '';
    const compare = caseSensitive ? original : original.toLowerCase();
    const frag = doc.createDocumentFragment();
    let cursor = 0;
    let idx = compare.indexOf(needle, cursor);

    while (idx !== -1) {
      if (idx > cursor) {
        frag.appendChild(doc.createTextNode(original.slice(cursor, idx)));
      }
      const mark = doc.createElement('mark');
      mark.setAttribute(FIND_ATTR, 'true');
      mark.style.backgroundColor = '#FACC15';
      mark.style.color = '#0B1020';
      mark.style.borderRadius = '2px';
      mark.textContent = original.slice(idx, idx + query.length);
      frag.appendChild(mark);
      matchCount += 1;
      cursor = idx + query.length;
      idx = compare.indexOf(needle, cursor);
    }

    if (cursor < original.length) {
      frag.appendChild(doc.createTextNode(original.slice(cursor)));
    }
    textNode.parentNode?.replaceChild(frag, textNode);
  }

  return matchCount;
}
