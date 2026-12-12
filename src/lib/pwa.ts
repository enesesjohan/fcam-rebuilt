// R29: pasang sebagai aplikasi (PWA) — status & pemicu instal di perangkat.
// - canInstall   : browser sudah menahan event instal (Chrome/Edge Android dsb.)
// - standalone   : app sedang berjalan terpasang (layar penuh, tanpa bilah browser)
// - ios          : iPhone/iPad (tanpa beforeinstallprompt — pasang manual via Safari)
export interface PwaState { canInstall: boolean; standalone: boolean; ios: boolean }

const DISMISS_KEY = 'sl.pwaDismissed';
let deferred: any = null;
const listeners = new Set<() => void>();

function detectStandalone(): boolean {
  try { return matchMedia('(display-mode: standalone)').matches || (navigator as any).standalone === true; }
  catch { return false; }
}
function detectIos(): boolean {
  try {
    const ua = navigator.userAgent;
    return /iphone|ipad|ipod/i.test(ua) || ((navigator as any).platform === 'MacIntel' && (navigator as any).maxTouchPoints > 1);
  } catch { return false; }
}

let state: PwaState = { canInstall: false, standalone: detectStandalone(), ios: detectIos() };
function emit() { for (const l of listeners) l(); }

export function subscribePwa(fn: () => void): () => void {
  listeners.add(fn);
  return () => { listeners.delete(fn); };
}
export function getPwaState(): PwaState { return state; }

export function isPwaDismissed(): boolean {
  try { return localStorage.getItem(DISMISS_KEY) === '1'; } catch { return false; }
}
export function dismissPwa() {
  try { localStorage.setItem(DISMISS_KEY, '1'); } catch { /* */ }
  emit();
}

export async function installApp(): Promise<'accepted' | 'dismissed' | 'unavailable'> {
  if (!deferred) return 'unavailable';
  try {
    await deferred.prompt();
    const choice = await deferred.userChoice;
    deferred = null;
    state = { ...state, canInstall: false };
    emit();
    return choice?.outcome === 'accepted' ? 'accepted' : 'dismissed';
  } catch { return 'dismissed'; }
}

if (typeof window !== 'undefined') {
  addEventListener('beforeinstallprompt', (e) => {
    e.preventDefault();
    deferred = e;
    state = { ...state, canInstall: true };
    emit();
  });
  addEventListener('appinstalled', () => {
    deferred = null;
    state = { ...state, canInstall: false, standalone: true };
    emit();
  });
}
