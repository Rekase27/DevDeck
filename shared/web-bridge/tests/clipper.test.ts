import { describe, expect, it, beforeEach } from 'vitest';
import {
  buildAtlasClipMarkdown,
  clearFindHighlights,
  extractReaderMarkdown,
  highlightFindMatches,
  sanitizeNoteFilename,
  sanitizeVaultFolder,
} from '../src/clipper/reader';

describe('reader, ATLAS clipper & find-on-page', () => {
  beforeEach(() => {
    document.title = 'Sample Docs';
    document.body.innerHTML = `
      <nav><a href="/home">Ignore Nav</a></nav>
      <article>
        <h1>Getting Started</h1>
        <p>Use <strong>DevDeck</strong> on <a href="https://example.com">iPad</a>.</p>
        <pre><code class="language-ts">const ok = true;</code></pre>
        <ul><li>First item</li><li>Second item</li></ul>
      </article>
      <footer>Footer noise</footer>
      <script>console.log("ignore")</script>
    `;
  });

  it('extracts clean Markdown while stripping nav, footer, and script tags', () => {
    const res = extractReaderMarkdown();
    expect(res.title).toBe('Sample Docs');
    expect(res.markdown).toContain('# Getting Started');
    expect(res.markdown).toContain('**DevDeck**');
    expect(res.markdown).toContain('[iPad](https://example.com)');
    expect(res.markdown).toContain('```ts\nconst ok = true;\n```');
    expect(res.markdown).toContain('- First item');
    expect(res.markdown).not.toContain('Ignore Nav');
    expect(res.markdown).not.toContain('Footer noise');
    expect(res.markdown).not.toContain('console.log');
    expect(res.wordCount).toBeGreaterThan(5);
  });

  it('rejects unsafe ATLAS vault folder paths and sanitizes filenames', () => {
    expect(sanitizeVaultFolder(undefined)).toBe('DevDeck');
    expect(sanitizeVaultFolder('DevDeck/Clips')).toBe('DevDeck/Clips');
    expect(() => sanitizeVaultFolder('.atlas')).toThrow();
    expect(() => sanitizeVaultFolder('notes/.atlas/internal')).toThrow();
    expect(() => sanitizeVaultFolder('../outside')).toThrow();
    expect(() => sanitizeVaultFolder('/root')).toThrow();
    expect(() => sanitizeVaultFolder('bad\\path')).toThrow();

    expect(sanitizeNoteFilename('Hello: World? / Test')).toBe('Hello- World- - Test.md');
  });

  it('builds ATLAS clip Markdown with frontmatter and wikilinks', () => {
    const clip = buildAtlasClipMarkdown(
      {
        title: 'My Reference Note',
        folder: 'DevDeck',
        tags: ['ipad', 'docs'],
        related: ['Project Hub', '[[Already Linked]]'],
        extraNotes: 'Worth revisiting.',
      },
      document,
      new Date('2026-12-31T12:00:00Z'),
    );

    expect(clip.path).toBe('DevDeck/My Reference Note.md');
    expect(clip.markdown).toContain('type: Web clip');
    expect(clip.markdown).toContain('clipped_at: 2026-12-31T12:00:00.000Z');
    expect(clip.markdown).toContain('tags: [devdeck, web-clip, ipad, docs]');
    expect(clip.markdown).toContain('- "[[Project Hub]]"');
    expect(clip.markdown).toContain('- "[[Already Linked]]"');
    expect(clip.markdown).toContain('Worth revisiting.');
    expect(clip.markdown).toContain('# Getting Started');
  });

  it('highlights matches and unwraps cleanly on clear', () => {
    const beforeText = document.body.innerHTML;
    const count = highlightFindMatches('item', false);
    expect(count).toBe(2);
    expect(document.querySelectorAll('mark[data-devdeck-find="true"]')).toHaveLength(2);

    clearFindHighlights();
    expect(document.querySelectorAll('mark[data-devdeck-find="true"]')).toHaveLength(0);
    expect(document.body.innerHTML).toBe(beforeText);
  });
});
