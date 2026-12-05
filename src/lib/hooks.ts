import { useEffect, useState } from 'react';
import { onChange } from './db';

/**
 * Query IndexedDB yang dijalankan ulang setiap data berubah.
 * Perubahan DILEBUR (150 ms): burst 100 perubahan saat unggah massal = satu refresh, bukan 100.
 */
export function useDb<T>(fn: () => Promise<T>, deps: unknown[], initial: T): T {
  const [v, setV] = useState<T>(initial);
  const [tick, setTick] = useState(0);
  useEffect(() => {
    let t: ReturnType<typeof setTimeout> | null = null;
    const un = onChange(() => {
      if (t) clearTimeout(t);
      t = setTimeout(() => setTick((x) => x + 1), 150);
    });
    return () => { un(); if (t) clearTimeout(t); };
  }, []);
  useEffect(() => {
    let ok = true;
    fn().then((r) => ok && setV(r)).catch(() => {});
    return () => { ok = false; };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [tick, ...deps]);
  return v;
}

export function useOnline(): boolean {
  const [on, setOn] = useState(navigator.onLine);
  useEffect(() => {
    const a = () => setOn(true), b = () => setOn(false);
    addEventListener('online', a); addEventListener('offline', b);
    return () => { removeEventListener('online', a); removeEventListener('offline', b); };
  }, []);
  return on;
}

/** URL objek untuk Blob dengan pembersihan otomatis. */
export function useObjectUrl(blob: Blob | null | undefined): string | null {
  const [url, setUrl] = useState<string | null>(null);
  useEffect(() => {
    if (!blob) { setUrl(null); return; }
    const u = URL.createObjectURL(blob);
    setUrl(u);
    return () => URL.revokeObjectURL(u);
  }, [blob]);
  return url;
}
