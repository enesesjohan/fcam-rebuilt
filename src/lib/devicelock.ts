// R43: kunci layar per perangkat — PIN 6 digit + sidik jari WebAuthn (fallback PIN).
// Jawaban masukan lapangan #7 (HP staf dicuri/hilang; kelanjutan kick-off R42).
// LINGKUP JUJUR: kunci ini melindungi SESI TERBUKA di perangkat ini (galeri,
// kamera, draf). Tidak mengubah server — sesi tetap dijaga PIN workspace, dan
// admin tetap bisa memutus perangkat lewat R42 (keluarkan perangkat).
// Penyimpanan: localStorage `sl.lock` (per perangkat, tidak ikut sinkron).
// PIN disimpan sebagai hash PBKDF2-SHA256 (60.000 iterasi, salt acak) — bukan
// teks asli. Sidik jari memakai WebAuthn platform authenticator (gesture
// perangkat; data biometrik tidak pernah menyentuh aplikasi/browser/server).
//
// R46 FIX LOOP (masukan staf lapangan): dulu tick() membandingkan
// cfg.lastActive yang hanya dibaca saat boot dan TIDAK pernah diperbarui di
// memori — unlockApp() hanya menyegarkan actMem + localStorage, sehingga
// <=2 detik setelah layar dibuka tick() masih melihat "sudah lama tidak aktif"
// dan MENGUNCI ULANG (loop tanpa akhir). Kini tick() membandingkan aktivitas
// LANGSUNG (actMem), dan activity()/unlockApp() ikut menyegarkan
// cfg.lastActive di memori supaya tidak ada pembaca nilai basi lagi.
export interface LockCfg {
  on: boolean;        // hanya true eksplisit yang mengaktifkan
  salt: string;       // base64url 16 byte acak
  pinHash: string;    // hex 64 = PBKDF2-SHA256(PIN, salt, 60.000 iter)
  credId: string;     // base64url rawId kredensial WebAuthn ('' = belum daftar)
  autoMs: number;     // 0 = kunci tiap aplikasi dibuka; else jeda tidak aktif
  fails: number;      // PIN salah beruntun (jeda hukuman pada >= 5)
  lockUntil: number;  // epoch ms: sebelum waktu ini terkunci paksa (hukuman)
  lastActive: number; // epoch ms aktivitas terakhir (dipakai saat boot)
}

const LOCK_KEY = 'sl.lock';

/** Pilihan jeda otomatis (ms -> label) untuk Pengaturan. */
export const AUTO_OPTS: [number, string][] = [
  [0, 'Saat dibuka'], [60000, '1 menit'], [300000, '5 menit'], [900000, '15 menit'], [1800000, '30 menit'],
];
const AUTO_SET = new Set(AUTO_OPTS.map((o) => o[0]));

const DEFAULT_LOCK: LockCfg = { on: false, salt: '', pinHash: '', credId: '', autoMs: 300000, fails: 0, lockUntil: 0, lastActive: 0 };

/** Bersihkan nilai dari luar (localStorage lama / rusak) agar selalu valid. */
export function sanitizeLock(v: unknown): LockCfg {
  const o = (v && typeof v === 'object' ? v : {}) as Record<string, unknown>;
  const str = (x: unknown, cap: number): string => (typeof x === 'string' ? x.slice(0, cap) : '');
  const num = (x: unknown): number => (typeof x === 'number' && Number.isFinite(x) && x >= 0 ? Math.floor(x) : 0);
  return {
    on: o.on === true,
    salt: str(o.salt, 64),
    pinHash: str(o.pinHash, 128),
    credId: str(o.credId, 256),
    autoMs: AUTO_SET.has(o.autoMs as number) ? (o.autoMs as number) : 300000,
    fails: Math.min(999, num(o.fails)),
    lockUntil: num(o.lockUntil),
    lastActive: num(o.lastActive),
  };
}

export function loadLock(): LockCfg {
  try { return sanitizeLock(JSON.parse(localStorage.getItem(LOCK_KEY) || 'null')); }
  catch { return { ...DEFAULT_LOCK }; }
}
function persistLock(c: LockCfg): void { try { localStorage.setItem(LOCK_KEY, JSON.stringify(c)); } catch { /* */ } }

// ---- primitif penyandian -----------------------------------------------------
const HEXC = '0123456789abcdef';
function hex(b: Uint8Array): string {
  let s = '';
  for (let i = 0; i < b.length; i++) s += HEXC[b[i] >> 4] + HEXC[b[i] & 15];
  return s;
}
export function b64uEncode(b: Uint8Array): string {
  let s = '';
  for (let i = 0; i < b.length; i++) s += String.fromCharCode(b[i]);
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}
export function b64uDecode(s: string): Uint8Array {
  const t = s.replace(/-/g, '+').replace(/_/g, '/');
  const bin = atob(t + '='.repeat((4 - (t.length % 4)) % 4));
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

/** PBKDF2-SHA256 60.000 iterasi -> hex 64. Hash PIN kunci layar di perangkat. */
export async function hashPin(pin: string, salt: string): Promise<string> {
  const enc = new TextEncoder();
  const key = await crypto.subtle.importKey('raw', enc.encode(pin), 'PBKDF2', false, ['deriveBits']);
  const saltB = salt ? b64uDecode(salt) : enc.encode('focas-lock-fallback-salt');
  const bits = await crypto.subtle.deriveBits({ name: 'PBKDF2', hash: 'SHA-256', salt: saltB as BufferSource, iterations: 60000 }, key, 256);
  return hex(new Uint8Array(bits));
}

/** Bandingkan PIN dgn hash tersimpan (konstanta-waktu sederhana). */
export async function verifyPin(cfg: Pick<LockCfg, 'on' | 'salt' | 'pinHash'>, pin: string): Promise<boolean> {
  if (!cfg.on || !cfg.pinHash || !cfg.salt || !pin) return false;
  const h = await hashPin(pin, cfg.salt);
  if (h.length !== cfg.pinHash.length) return false;
  let d = 0;
  for (let i = 0; i < h.length; i++) d |= h.charCodeAt(i) ^ cfg.pinHash.charCodeAt(i);
  return d === 0;
}

/**
 * Apakah aplikasi harus terkunci pada saat `now`?
 * - freshBoot=true (aplikasi baru dibuka): autoMs=0 berarti SELALU kunci;
 *   else kunci bila aktivitas tersimpan sudah basi >= autoMs.
 * - freshBoot=false (sedang jalan): hanya jeda tidak aktif (autoMs>0) dan
 *   hukuman PIN salah (lockUntil) yang bisa mengunci.
 */
export function isLockedNow(cfg: LockCfg, now: number, freshBoot: boolean): boolean {
  if (!cfg.on) return false;
  if (cfg.lockUntil > now) return true; // hukuman PIN salah berlaku di semua mode
  if (freshBoot) return cfg.autoMs === 0 ? true : now - cfg.lastActive >= cfg.autoMs;
  return cfg.autoMs > 0 && now - cfg.lastActive >= cfg.autoMs;
}

// ---- WebAuthn (sidik jari) -----------------------------------------------------
type PkWindow = { PublicKeyCredential?: { isUserVerifyingPlatformAuthenticatorAvailable?: () => Promise<boolean> } };

/** true bila perangkat punya autentikator platform terverifikasi (sidik jari/wajah/PIN OS). */
export async function webauthnSupported(): Promise<boolean> {
  try {
    if (typeof window === 'undefined') return false;
    const pk = (window as PkWindow).PublicKeyCredential;
    if (!pk || typeof pk.isUserVerifyingPlatformAuthenticatorAvailable !== 'function') return false;
    return (await pk.isUserVerifyingPlatformAuthenticatorAvailable()) === true;
  } catch { return false; }
}

/** Daftarkan sidik jari perangkat ini -> base64url rawId utk disimpan lokal. */
export async function registerFingerprint(): Promise<string> {
  if (!(await webauthnSupported())) throw new Error('Perangkat ini tidak mendukung sidik jari (WebAuthn).');
  const cred = (await navigator.credentials.create({
    publicKey: {
      challenge: crypto.getRandomValues(new Uint8Array(32)),
      rp: { name: 'FOCAS' },
      user: { id: crypto.getRandomValues(new Uint8Array(16)) as BufferSource, name: 'staf-focas', displayName: 'Staf FOCAS' },
      pubKeyCredParams: [{ type: 'public-key', alg: -7 }, { type: 'public-key', alg: -257 }],
      authenticatorSelection: { authenticatorAttachment: 'platform', userVerification: 'required' },
      timeout: 60000,
      attestation: 'none',
    },
  }) as PublicKeyCredential | null);
  if (!cred || !cred.rawId) throw new Error('Pendaftaran sidik jari dibatalkan atau gagal.');
  return b64uEncode(new Uint8Array(cred.rawId));
}

/** Minta gesture sidik jari utk kredensial terdaftar. false = gagal/dibatalkan. */
export async function verifyFingerprint(credId: string): Promise<boolean> {
  try {
    if (!credId || !(await webauthnSupported())) return false;
    const cred = (await navigator.credentials.get({
      publicKey: {
        challenge: crypto.getRandomValues(new Uint8Array(32)),
        allowCredentials: [{ id: b64uDecode(credId) as BufferSource, type: 'public-key' }],
        userVerification: 'required',
        timeout: 60000,
      },
    }) as PublicKeyCredential | null);
    return !!cred;
  } catch { return false; } // dibatalkan / tidak dikenali / API hilang -> jujur gagal
}

// ---- toko status kunci (dipakai App.tsx via useSyncExternalStore) ---------------
let booted = false;
let installed = false;
let cfg: LockCfg = { ...DEFAULT_LOCK };
let actMem = 0;          // aktivitas terakhir SESI INI (memori)
let locked = false;      // keadaan overlay kunci saat ini
let lastPersist = 0;
let snap: LockSnap = { locked: false, on: false, salt: '', pinHash: '', credId: '', lockUntil: 0, fails: 0 };
const listeners = new Set<() => void>();

export interface LockSnap { locked: boolean; on: boolean; salt: string; pinHash: string; credId: string; lockUntil: number; fails: number }

/** Langganan keadaan kunci (pola sama dgn Dialog.tsx: snapshot referensi baru tiap perubahan). */
export function subscribeLock(fn: () => void): () => void {
  listeners.add(fn);
  return () => { listeners.delete(fn); };
}
export function getLockSnap(): LockSnap { return snap; }
function emit(): void {
  snap = { locked, on: cfg.on, salt: cfg.salt, pinHash: cfg.pinHash, credId: cfg.credId, lockUntil: cfg.lockUntil, fails: cfg.fails };
  for (const l of listeners) l();
}
function persist(): void { persistLock({ ...cfg, lastActive: actMem }); }

function activity(): void {
  if (locked) return; // ketikan PIN di layar kunci bukan "aktivitas"
  actMem = Date.now();
  cfg.lastActive = actMem; // R46: ikut disegarkan di memori (dulu tick membaca nilai basi)
  if (actMem - lastPersist > 15000) { lastPersist = actMem; persist(); }
}
function persistNow(): void { try { persist(); } catch { /* */ } }
function tick(): void {
  if (locked) return; // pembukaan SELALU manual (PIN/sidik jari) — timer tak pernah membuka
  // R46 FIX LOOP: bandingkan dgn aktivitas LANGSUNG (actMem), bukan cfg.lastActive
  // yang hanya disegarkan saat boot — dulu unlockApp() tidak menyentuhnya dan
  // tick() mengunci ulang <=2 dtk setelah dibuka (loop tanpa akhir).
  if (isLockedNow({ ...cfg, lastActive: actMem }, Date.now(), false)) { locked = true; emit(); }
}
function installListeners(): void {
  if (installed || typeof window === 'undefined') return;
  installed = true;
  const act = () => activity();
  window.addEventListener('pointerdown', act, { passive: true });
  window.addEventListener('keydown', act);
  const vis = () => { if (document.visibilityState === 'visible') activity(); else persistNow(); };
  document.addEventListener('visibilitychange', vis);
  window.addEventListener('pagehide', persistNow);
  setInterval(tick, 2000);
}

/** Pasang kunci utk sesi aplikasi ini (idempoten; dipanggil sekali dari App). */
export function initLockApp(): void {
  if (booted) return;
  booted = true;
  cfg = loadLock();
  const now = Date.now();
  actMem = cfg.lastActive > 0 && cfg.lastActive <= now + 60000 ? cfg.lastActive : now; // jam aneh -> anggap segar
  locked = isLockedNow(cfg, now, true);
  installListeners();
  emit();
}

/** Sukses PIN/sidik jari: buka, nol-kan hukuman, anggap aktif sekarang. */
export function unlockApp(): void {
  cfg.fails = 0;
  cfg.lockUntil = 0;
  actMem = Date.now();
  cfg.lastActive = actMem; // R46: konsisten — tick() tak melihat nilai basi pasca-unlock
  locked = false;
  lastPersist = actMem;
  persist();
  emit();
}

/** PIN salah di layar kunci: catat; ke-5 beruntun -> jeda hukuman 30 detik. */
export function noteFail(): void {
  cfg.fails = Math.min(999, cfg.fails + 1);
  if (cfg.fails >= 5) { cfg.lockUntil = Date.now() + 30000; locked = true; }
  persist();
  emit();
}

// ---- aksi dari Pengaturan -----------------------------------------------------
export async function setLockPin(pin: string): Promise<void> {
  const salt = b64uEncode(crypto.getRandomValues(new Uint8Array(16)));
  cfg.salt = salt;
  cfg.pinHash = await hashPin(pin, salt);
  persist();
}
export function setLockOn(on: boolean): void {
  cfg.on = on;
  if (on) { cfg.fails = 0; cfg.lockUntil = 0; actMem = Date.now(); }
  persist();
  emit();
}
export function setLockAuto(ms: number): void {
  if (!AUTO_SET.has(ms)) return; // hanya pilihan sah
  cfg.autoMs = ms;
  persist();
  emit();
}
export function registerCred(id: string): void { cfg.credId = String(id).slice(0, 256); persist(); emit(); }
export function clearCred(): void { cfg.credId = ''; persist(); emit(); }
/** Matikan kunci (butuh PIN benar): bersihkan PIN + sidik jari + hukuman. */
export async function disableLock(pin: string): Promise<boolean> {
  if (!(await verifyPin(cfg, pin))) return false;
  cfg = { ...DEFAULT_LOCK };
  locked = false;
  actMem = Date.now();
  persist();
  emit();
  return true;
}
/** Lupa PIN: hapus kunci perangkat ini (sesi ditutup terpisah oleh App). */
export function resetLockAll(): void {
  try { localStorage.removeItem(LOCK_KEY); } catch { /* */ }
  cfg = { ...DEFAULT_LOCK };
  locked = false;
  actMem = Date.now();
  emit();
}
