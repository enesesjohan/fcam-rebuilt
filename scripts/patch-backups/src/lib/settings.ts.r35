export const APP_VERSION = '2.32'; // R34: bersih salinan lokal — hapus salinan lokal media tersinkron (massal + per foto); thumbnail tetap
export type Theme = 'dark' | 'light' | 'auto';
export interface PendingChild { name: string; className: string }

// ---- Rilis 18: Mode PRO ----
export type GridOpt = 'off' | 'thirds' | 'golden' | 'center' | 'level';
export type AspectOpt = 'free' | '4:3' | '16:9' | '1:1';
export type TimerOpt = 0 | 3 | 10;

/** Nilai preset — hanya hal yang relevan per adegan (geo & watermark tidak ikut preset). */
export interface ProPresetValues {
  grid: GridOpt;
  timer: TimerOpt;
  aspect: AspectOpt;
  histogram: boolean;
  peaking: boolean;
  expo: boolean;
  ev: number | null;   // null = otomatis
  iso: number | null;  // null = otomatis
  wbK: number | null;  // null = otomatis
}

// ---- Rilis 19: tema tampilan kamera ----
export type CamTheme = 'focas' | 'minimal' | 'dslr' | 'lumix';
export const CAM_THEMES: CamTheme[] = ['focas', 'minimal', 'dslr', 'lumix'];
export const CAM_THEME_LABEL: Record<CamTheme, string> = { focas: 'FOCAS', minimal: 'Minimal', dslr: 'DSLR', lumix: 'Lumix' };

export interface ProSettings extends ProPresetValues {
  preset: string;                 // id preset aktif ('standar' | 'potret' | 'aksi' | 'malam' | 'kustom')
  custom: ProPresetValues | null; // preset kustom tersimpan pengguna
  geo: boolean;                   // tanda lokasi (butuh izin lokasi browser)
  wmOn: boolean;                  // watermark aktif
  watermark: string;              // teks watermark (maks 40 kar.)
  camTheme: CamTheme;             // tema tampilan layar kamera (kosmetik saja)
}

export interface Settings {
  theme: Theme; facing: 'environment' | 'user'; grid: boolean;
  activityName: string; lastCode: string;
  pendingChild: PendingChild | null;
  seq: boolean;
  pro: ProSettings;
}
const KEY = 'sl.settings';

const GRID_OPTS: GridOpt[] = ['off', 'thirds', 'golden', 'center', 'level'];
const ASPECT_OPTS: AspectOpt[] = ['free', '4:3', '16:9', '1:1'];

export const DEFAULT_PRO: ProSettings = {
  grid: 'off', timer: 0, aspect: 'free', histogram: false, peaking: false, expo: true,
  ev: null, iso: null, wbK: null, preset: 'standar', custom: null,
  geo: false, wmOn: false, watermark: '', camTheme: 'focas',
};

const DEFAULTS: Settings = { theme: 'dark', facing: 'environment', grid: false, activityName: '', lastCode: '', pendingChild: null, seq: true, pro: DEFAULT_PRO };

/** Bersihkan nilai pro dari luar (localStorage lama / rusak) agar selalu valid. */
function sanitizePro(v: unknown): ProSettings {
  const p = (v && typeof v === 'object' ? v : {}) as Record<string, unknown>;
  const num = (x: unknown): number | null => (typeof x === 'number' && Number.isFinite(x) ? x : null);
  const timer: TimerOpt = p.timer === 3 || p.timer === 10 ? p.timer : 0;
  return {
    grid: GRID_OPTS.includes(p.grid as GridOpt) ? (p.grid as GridOpt) : 'off',
    timer,
    aspect: ASPECT_OPTS.includes(p.aspect as AspectOpt) ? (p.aspect as AspectOpt) : 'free',
    histogram: p.histogram === true,
    peaking: p.peaking === true,
    expo: p.expo !== false, // verifikasi eksposur aktif secara bawaan
    ev: num(p.ev),
    iso: num(p.iso),
    wbK: num(p.wbK),
    preset: typeof p.preset === 'string' && p.preset ? p.preset.slice(0, 20) : 'standar',
    custom: p.custom && typeof p.custom === 'object' ? sanitizePresetValues(p.custom) : null,
    geo: p.geo === true,
    wmOn: p.wmOn === true,
    watermark: typeof p.watermark === 'string' ? p.watermark.slice(0, 40) : '',
    camTheme: CAM_THEMES.includes(p.camTheme as CamTheme) ? (p.camTheme as CamTheme) : 'focas',
  };
}

function sanitizePresetValues(v: unknown): ProPresetValues {
  const s = sanitizePro({ ...DEFAULT_PRO, ...(v as object) });
  return { grid: s.grid, timer: s.timer, aspect: s.aspect, histogram: s.histogram, peaking: s.peaking, expo: s.expo, ev: s.ev, iso: s.iso, wbK: s.wbK };
}

export function loadSettings(): Settings {
  try {
    const raw = JSON.parse(localStorage.getItem(KEY) || '{}');
    return { ...DEFAULTS, ...raw, pro: sanitizePro(raw.pro) };
  } catch { return { ...DEFAULTS }; }
}
export function saveSettings(s: Settings) { try { localStorage.setItem(KEY, JSON.stringify(s)); } catch { /* */ } }

export const resolveTheme = (t: Theme, prefersLight: boolean): 'dark' | 'light' => (t === 'auto' ? (prefersLight ? 'light' : 'dark') : t);

export function applyTheme(t: Theme) {
  const mq = matchMedia('(prefers-color-scheme: light)');
  const apply = () => {
    const r = resolveTheme(t, mq.matches);
    document.documentElement.dataset.theme = r;
    document.querySelector('meta[name=theme-color]')?.setAttribute('content', r === 'dark' ? '#000000' : '#F8F9FA');
  };
  apply();
  if (t !== 'auto') return () => {};
  mq.addEventListener('change', apply);
  return () => mq.removeEventListener('change', apply);
}

const ACC = 'sl.account';
export interface CachedAccount { id: string; code: string; name: string; compression?: string }
export const cacheAccount = (a: CachedAccount | null) => {
  try { a ? localStorage.setItem(ACC, JSON.stringify(a)) : localStorage.removeItem(ACC); } catch { /* */ }
};
export const loadCachedAccount = (): CachedAccount | null => {
  try { return JSON.parse(localStorage.getItem(ACC) || 'null'); } catch { return null; }
};

// ---- Identitas perangkat ----
export interface DeviceIdentity { id: string; label: string }
const DKEY = 'sl.device';
export function loadDevice(): DeviceIdentity {
  try {
    const d = JSON.parse(localStorage.getItem(DKEY) || 'null');
    if (d && typeof d.id === 'string' && d.id) return { id: d.id, label: typeof d.label === 'string' ? d.label : '' };
  } catch { /* */ }
  const d = { id: crypto.randomUUID(), label: '' };
  try { localStorage.setItem(DKEY, JSON.stringify(d)); } catch { /* */ }
  return d;
}
export function saveDeviceLabel(label: string): DeviceIdentity {
  const d = loadDevice();
  const n = { id: d.id, label: label.trim().slice(0, 40) };
  try { localStorage.setItem(DKEY, JSON.stringify(n)); } catch { /* */ }
  return n;
}
