import type { StorageEntry, StorageScope, StorageSnapshotResult } from '../types';

function readWebStorage(storage: Storage): StorageEntry[] {
  const entries: StorageEntry[] = [];
  for (let i = 0; i < storage.length; i += 1) {
    const key = storage.key(i);
    if (key !== null) {
      entries.push({ key, value: storage.getItem(key) ?? '' });
    }
  }
  return entries.sort((a, b) => a.key.localeCompare(b.key));
}

function readCookies(doc: Document): StorageEntry[] {
  const raw = doc.cookie;
  if (!raw) return [];
  return raw
    .split(';')
    .map((part) => part.trim())
    .filter(Boolean)
    .map((part) => {
      const idx = part.indexOf('=');
      if (idx === -1) return { key: part, value: '' };
      return {
        key: part.slice(0, idx).trim(),
        value: decodeURIComponent(part.slice(idx + 1).trim()),
      };
    });
}

export function getStorageSnapshot(
  scope: 'all' | StorageScope = 'all',
  doc: Document = document,
): StorageSnapshotResult {
  const result: StorageSnapshotResult = {
    localStorage: [],
    sessionStorage: [],
    cookies: [],
    errors: [],
  };

  if (scope === 'all' || scope === 'localStorage') {
    try {
      result.localStorage = readWebStorage(window.localStorage);
    } catch (err) {
      result.errors.push(`localStorage: ${err instanceof Error ? err.message : String(err)}`);
    }
  }

  if (scope === 'all' || scope === 'sessionStorage') {
    try {
      result.sessionStorage = readWebStorage(window.sessionStorage);
    } catch (err) {
      result.errors.push(`sessionStorage: ${err instanceof Error ? err.message : String(err)}`);
    }
  }

  if (scope === 'all' || scope === 'cookies') {
    try {
      result.cookies = readCookies(doc);
    } catch (err) {
      result.errors.push(`cookies: ${err instanceof Error ? err.message : String(err)}`);
    }
  }

  return result;
}

export function setStorageEntry(
  scope: StorageScope,
  key: string,
  value: string,
  doc: Document = document,
): void {
  if (!key) {
    throw new Error('Storage key must be non-empty.');
  }
  if (scope === 'localStorage') {
    window.localStorage.setItem(key, value);
    return;
  }
  if (scope === 'sessionStorage') {
    window.sessionStorage.setItem(key, value);
    return;
  }
  doc.cookie = `${encodeURIComponent(key)}=${encodeURIComponent(value)}; path=/`;
}

export function deleteStorageEntry(
  scope: StorageScope,
  key: string,
  doc: Document = document,
): boolean {
  if (scope === 'localStorage') {
    const existed = window.localStorage.getItem(key) !== null;
    window.localStorage.removeItem(key);
    return existed;
  }
  if (scope === 'sessionStorage') {
    const existed = window.sessionStorage.getItem(key) !== null;
    window.sessionStorage.removeItem(key);
    return existed;
  }
  const existed = readCookies(doc).some((c) => c.key === key);
  doc.cookie = `${encodeURIComponent(key)}=; expires=Thu, 01 Jan 1970 00:00:00 GMT; path=/`;
  return existed;
}
