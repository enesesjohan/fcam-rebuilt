import { useSyncExternalStore } from 'react';
import { apiUrl } from './native'; // R74: URL absolut worker di APK

const KEY = 'sl.brand';
const DEFAULT_NAME = 'Sekolah Lens';
export interface BrandState { appName: string; version: number }

function loadCache(): BrandState {
  try {
    const v = JSON.parse(localStorage.getItem(KEY) || 'null');
    if (v && typeof v.appName === 'string' && v.appName) {
      return { appName: v.appName.slice(0, 40), version: Number(v.version) || 1 };
    }
  } catch { /* */ }
  return { appName: DEFAULT_NAME, version: 1 };
}

let state: BrandState = loadCache();
const subs = new Set<() => void>();
function set(p: Partial<BrandState>) { state = { ...state, ...p }; subs.forEach((f) => f()); }
export const getBrand = () => state;
export const subscribeBrand = (f: () => void) => { subs.add(f); return () => { subs.delete(f); }; };

/** Nama tampilan aplikasi (branding) — diperbarui otomatis saat admin mengubahnya. */
export function useAppName(): string {
  return useSyncExternalStore(subscribeBrand, getBrand).appName;
}

function applyDom(appName: string, version: number) {
  try {
    document.title = appName;
    document.querySelector('meta[name="apple-mobile-web-app-title"]')?.setAttribute('content', appName);
    for (const rel of ['icon', 'apple-touch-icon']) {
      document.querySelectorAll(`link[rel="${rel}"]`).forEach((l) => { (l as HTMLLinkElement).href = `/api/branding/icon?v=${version}`; });
    }
  } catch { /* */ }
}

/** Dipanggil sekali saat aplikasi dibuka: tarik nama+versi terbaru, terapkan ke judul/ikon. */
export async function initBranding() {
  applyDom(state.appName, state.version); // nilai cache dulu — tanpa kedipan
  try {
    const res = await fetch(apiUrl('/api/branding'), { credentials: 'same-origin' }); // R74: URL absolut di APK (endpoint publik — kredensial tak perlu)
    if (!res.ok) return;
    const b = await res.json();
    const appName = typeof b.appName === 'string' && b.appName.trim() ? b.appName.trim().slice(0, 40) : DEFAULT_NAME;
    const version = Number(b.version) || 1;
    if (appName !== state.appName || version !== state.version) {
      set({ appName, version });
      try { localStorage.setItem(KEY, JSON.stringify({ appName, version })); } catch { /* */ }
    }
    applyDom(appName, version);
  } catch { /* offline: pakai cache */ }
}

applyDom(state.appName, state.version); // langsung saat modul dimuat
