#!/usr/bin/env bash
# =====================================================================
#  r95 — GANTI WORKSPACE TANPA KELUAR + REM SINKRONISASI + BAGIKAN KE OCAMI
#  ---------------------------------------------------------------------
#  3 permintaan staf lapangan (2026-11-23), SEMUA tanpa perubahan D1:
#   (A) GANTI WORKSPACE  : Pengaturan -> Akun -> "Ganti workspace cepat".
#       Daftar workspace per HP (kode+nama; PIN tak pernah disimpan).
#       Pindah = login senyap (PIN tujuan sekali) — sesi baru, gerbang
#       perangkat TETAP lolos, draf lama aman per-workspace.
#   (B) REM SINKRON      : Pengaturan -> Jaringan -> Penuh/Sedang/Lambat/
#       Berhenti. Berhenti = nol trafik; antrean aman & lanjut otomatis.
#   (C) BAGIKAN KE OCAMI : galeri Android -> Bagikan -> Ocami (PWA share
#       target) -> aplikasi terbuka di Galeri -> impor lewat jalur lama.
#       Butuh PWA terpasang (gerbang R63 sudah mewajibkannya).
#  Ikut membawa (bila belum): hotfix r94 (string confirm smart.ts) +
#  gerbang check-inline-js (node --check semua <script> inline, pra &
#  pasca deploy) — pelajaran bug SyntaxError r93.
#
#  Aman: PRECHECK md5/anchor SEBELUM menyentuh apa pun; gagal = berhenti
#  bersih. Cadangan lengkap + /root/r95-revert.sh.
#  Jalankan:  cd /opt/fcam-rebuilt && bash r95.sh
# =====================================================================
set -u -o pipefail
cd /opt/fcam-rebuilt || { echo "FATAL: repo /opt/fcam-rebuilt tidak ada"; exit 1; }

TS=$(date +%Y%m%d-%H%M%S)
BASE=${BASE:-https://ocami.alfurqon.or.id}
BACKUP=/root/r95-backup-$TS
LOGDIR=/tmp/r95
W=./node_modules/.bin/wrangler
mkdir -p "$BACKUP" "$LOGDIR" scripts/patch-backups

echo "========== r95 — GANTI WORKSPACE + REM SINKRON + BAGIKAN KE OCAMI — $(date '+%F %T') =========="
echo "  repo   : /opt/fcam-rebuilt"
echo "  base   : $BASE"
echo "  backup : $BACKUP"

ok()  { echo "[OK] $*"; }
bad() { echo "[GAGAL] $*"; }
die() { echo "[FATAL] $*"; echo "r95-DIBATALKAN — belum ada yang diubah (precheck berjalan sebelum patch)"; exit 1; }

# ---------- [0] preflight ----------
[ -x "$W" ] || die "wrangler tidak ada ($W) — jalankan dari /opt/fcam-rebuilt"
node -v >/dev/null 2>&1 || die "node tidak ada"
for f in src/lib/sync.ts src/App.tsx src/screens/AuthScreen.tsx src/screens/SettingsScreen.tsx worker/src/branding.ts src/screens/GalleryScreen.tsx src/styles/app.css public/sw.js src/lib/settings.ts; do
  [ -f "$f" ] || die "berkas target tidak ada: $f"
done
ok "[0] preflight · node $(node -v) · wrangler ok · 10 berkas target ada"

# ---------- [1] cadangan penuh ----------
for f in 'src/lib/sync.ts' 'src/App.tsx' 'src/screens/AuthScreen.tsx' 'src/screens/SettingsScreen.tsx' 'worker/src/branding.ts' 'src/lib/syncspeed.ts' 'src/lib/workspaces.ts' 'src/lib/shareinbox.ts' 'tests/r95-lapangan.test.ts' 'src/screens/GalleryScreen.tsx' 'src/styles/app.css' 'public/sw.js' 'src/lib/settings.ts' 'worker/src/smart.ts'; do
  if [ -f "$f" ]; then
    mkdir -p "$BACKUP/$(dirname "$f")"
    cp -a "$f" "$BACKUP/$f"
    cp -a "$f" "scripts/patch-backups/$(echo "$f" | tr '/' '_').r95" 2>/dev/null || true
  fi
done
ok "[1] cadangan siap :: $BACKUP + scripts/patch-backups/*.r95"

# ---------- [2] PRECHECK (nol modifikasi — gagal = berhenti bersih) ----------
PRE_FAIL=0
preq() { # preq <label> <berkas> <substring>
  if grep -qF -- "$3" "$2" 2>/dev/null; then echo "  -- [ok] $1"; else echo "  -- [GAGAL] $1 :: '$3' tidak ditemukan di $2"; PRE_FAIL=1; fi
}
# (a) berkas timpa-utuh: md5 harus persis snapshot r93 (server == snapshot)
check_md5() { # <berkas> <md5-snapshot>
  GOT=$(md5sum "$1" 2>/dev/null | awk '{print $1}')
  if [ "$GOT" = "$2" ]; then echo "  -- [ok] md5 $1"; else echo "  -- [GAGAL] md5 $1 :: server=${GOT:-?} snapshot=$2 (berkas berbeda dari dasar r93 — JANGAN ditimpa)"; PRE_FAIL=1; fi
}
check_md5 'src/lib/sync.ts' 'bf3fa381ee4cde99a0eb180caf59925e'
check_md5 'src/App.tsx' '75798598a1b915c263e665afce5e1f24'
check_md5 'src/screens/AuthScreen.tsx' '451b09616e7e3ff10842302b9baaa38d'
check_md5 'src/screens/SettingsScreen.tsx' '4c9c8b2108d45ced69720af319ef5274'
check_md5 'worker/src/branding.ts' '07dfef19665204bf529f2109c8baf22b'
# (b) GalleryScreen: 3 anchor
preq 'GS: impor photos' src/screens/GalleryScreen.tsx "async function onUpload(e: React.ChangeEvent<HTMLInputElement>) {"
preq 'GS: ekor onUpload' src/screens/GalleryScreen.tsx "if (first) go('review', first.id);"
# [r95fix-dinonaktifkan] preq 'GS: belum dipatch R95' src/screens/GalleryScreen.tsx "async function importFiles(files: File[])" && true
if grep -qF "async function importFiles(files: File[])" src/screens/GalleryScreen.tsx 2>/dev/null; then echo "  -- [GAGAL] GalleryScreen sudah berisi R95 (pernah dijalankan?)"; PRE_FAIL=1; fi
# (c) sw.js & settings.ts & smart.ts
preq 'sw.js: titik sisip POST' public/sw.js "if (req.method !== 'GET' || url.origin !== location.origin) return;"
if grep -qE "const VERSION = 'v[0-9]+';" public/sw.js; then echo "  -- [ok] sw.js VERSION ditemukan"; else echo "  -- [GAGAL] sw.js VERSION tidak ketemu"; PRE_FAIL=1; fi
if grep -q "share-inbox" public/sw.js 2>/dev/null; then echo "  -- [GAGAL] sw.js sudah berisi R95"; PRE_FAIL=1; fi
if grep -qE "APP_VERSION = '2\.9[01]';" src/lib/settings.ts; then echo "  -- [ok] settings.ts versi 2.90/2.91"; elif grep -q "APP_VERSION = '2.92';" src/lib/settings.ts; then echo "  -- [GAGAL] settings.ts sudah 2.92 (pernah dijalankan?)"; PRE_FAIL=1; else echo "  -- [GAGAL] settings.ts versi tak dikenal"; PRE_FAIL=1; fi
preq 'smart.ts r91+: bilah workspace' worker/src/smart.ts "wsList"
if grep -q "konfigurasi)? Daftar Anak TIDAK dihapus" worker/src/smart.ts 2>/dev/null; then echo "  -- [info] hotfix r94 SUDAH ada (skip nanti)"; else echo "  -- [info] hotfix r94 BELUM ada — akan diterapkan di langkah [6]"; fi
if [ "$PRE_FAIL" = "1" ]; then
  echo
  echo "PRECHECK GAGAL — tidak ada berkas yang diubah. Kirim blok ini ke asisten"
  echo "bila tidak jelas sebabnya (berkas server beda dari dasar r93)."
  exit 1
fi
ok "[2] PRECHECK LOLOS — semua anchor & md5 cocok"

# ---------- [3] berkas baru (modul murni + tes) ----------
mkdir -p 'src/lib' && cat > src/lib/syncspeed.ts <<'R95_SRC_LIB_SYNCSPEED_TS_EOF'
// R95: REM SINKRONISASI (permintaan staf lapangan 2026-11-23: "bisa nggak kita
// buat fitur untuk stop sinkronisasi even ketika kita sedang online... selain
// itu juga kita bisa memperlambatnya: full speed, medium speed, low speed,
// full stop"). Empat kedudukan rem, tersimpan per perangkat (localStorage
// 'sl.syncspeed'), tanpa perubahan server:
//   penuh    — perilaku biasa (tanpa rem).
//   sedang   — unggahan dipaksa berkelah 384 KB/bongkah @ ±96 KB/s + jeda
//              antar-item 1,5 dtk (HP tetap nyaman dipakai sambil sinkron).
//   lambat   — 128 KB/bongkah @ ±24 KB/s + jeda antar-item 8 dtk (kuota/sinyal tipis).
//   berhenti — SEMUA trafik sinkron berhenti (unggah, meta, thumbnail, tarik
//              perubahan); antrean AMAN di perangkat dan lanjut otomatis begitu
//              rem dilepas. Banner global tampil di semua layar (App.tsx).
// Pacing berkas besar presisi lewat bongkah (applySpeedCap); berkas kecil
// (satu permintaan) diatur lewat jeda antar-item. Murni — diuji di
// tests/r95-lapangan.test.ts.
export type SyncSpeed = 'penuh' | 'sedang' | 'lambat' | 'berhenti';

const KEY = 'sl.syncspeed';

export interface SpeedInfo { label: string; desc: string; chunkBytes: number; bytesPerSec: number; itemPauseMs: number }

export const SPEED_INFO: Record<SyncSpeed, SpeedInfo> = {
  penuh: { label: 'Penuh', desc: 'Kecepatan penuh — perilaku biasa, tanpa rem.', chunkBytes: 0, bytesPerSec: 0, itemPauseMs: 0 },
  sedang: { label: 'Sedang', desc: '±96 KB/s — unggahan jalan pelan; HP tetap lancar dipakai sambil menunggu.', chunkBytes: 384_000, bytesPerSec: 96_000, itemPauseMs: 1_500 },
  lambat: { label: 'Lambat', desc: '±24 KB/s — paling hemat kuota, untuk sinyal/kuota tipis.', chunkBytes: 128_000, bytesPerSec: 24_000, itemPauseMs: 8_000 },
  berhenti: { label: 'Berhenti', desc: 'Semua unggahan & tarik data DITAHAN. Antrean aman di perangkat — lanjut otomatis saat rem dilepas.', chunkBytes: 0, bytesPerSec: 0, itemPauseMs: 0 },
};

export function normSpeed(v: unknown): SyncSpeed {
  return v === 'sedang' || v === 'lambat' || v === 'berhenti' ? v : 'penuh';
}

let speed: SyncSpeed = 'penuh';
try { speed = normSpeed(JSON.parse(localStorage.getItem(KEY) ?? '""')); } catch { /* lingkungan uji tanpa DOM */ }

const subs = new Set<() => void>();
export const subscribeSpeed = (f: () => void) => { subs.add(f); return () => { subs.delete(f); }; };
export const getSyncSpeed = (): SyncSpeed => speed;

/** Dipanggil sync.ts saat registrasi agar pelepasan rem langsung menendang mesin. */
let kickHook: (() => void) | null = null;
export function setSpeedKick(fn: (() => void) | null) { kickHook = fn; }

export function setSyncSpeed(v: unknown): SyncSpeed {
  const n = normSpeed(v);
  if (n === speed) return speed;
  speed = n;
  try { localStorage.setItem(KEY, JSON.stringify(n)); } catch { /* */ }
  subs.forEach((f) => f());
  try { kickHook?.(); } catch { /* */ }
  return speed;
}

/** Rem ditarik di tengah unggah berkelah — berkas dikembalikan ke antrean UTUH. */
export class SyncPausedError extends Error {
  constructor() { super('Sinkronisasi dijeda (rem sinkron).'); this.name = 'SyncPausedError'; }
}

export interface SpeedPlan { chunked: boolean; chunkSize: number; minMsPerChunk: number }

/** R95: sadar-rem — rencana dasar (R81 berkelah + R86 hemat-kamera) diperketat
 *  sesuai kedudukan rem. Murni (tanpa import balik ke sync.ts — bebas siklus).
 *  Sedang/Lambat SELALU lebih ketat dari mode hemat-kamera R86 (200 KB/s):
 *  sedang 96 KB/s < 200 KB/s < penuh. */
export function applySpeedCap(base: SpeedPlan, size: number, sp: SyncSpeed): SpeedPlan {
  if (sp !== 'sedang' && sp !== 'lambat') return base; // penuh/berhenti: pola lama (berhenti tak pernah sampai sini)
  const cap = SPEED_INFO[sp];
  if (size <= cap.chunkBytes) return { chunked: false, chunkSize: 0, minMsPerChunk: 0 };
  const minMs = Math.round((cap.chunkBytes / cap.bytesPerSec) * 1000);
  return { chunked: true, chunkSize: cap.chunkBytes, minMsPerChunk: minMs };
}

export function speedItemPauseMs(sp: SyncSpeed): number { return SPEED_INFO[sp].itemPauseMs; }
R95_SRC_LIB_SYNCSPEED_TS_EOF
mkdir -p 'src/lib' && cat > src/lib/workspaces.ts <<'R95_SRC_LIB_WORKSPACES_TS_EOF'
// R95: GANTI WORKSPACE TANPA KELUAR (permintaan staf lapangan 2026-11-23:
// "misal kita kerja di UNIT SDIT dan Pondok... bisa switch workspace TKIT,
// lalu ke SDIT lalu ke PONDOK — tak perlu log out dulu"). Daftar workspace
// yang pernah dipakai DI PERANGKAT INI (localStorage 'sl.wslist'):
// kode + nama saja, PIN TIDAK PERNAH disimpan. Pindah = login senyap ke
// workspace tujuan (PIN tujuan ditanya sekali saat pindah) → server
// menerbitkan sesi baru; gerbang perangkat R63 TETAP lolos (registrasi
// melekat pada device_id, bukan akun). localStorage dibaca saat DIPANGGIL
// (bukan saat modul dimuat) supaya murni & mudah diuji.
export interface SavedWs { code: string; name: string; at: number }

const KEY = 'sl.wslist';
const MAX = 10;

export function normWsCode(s: unknown): string {
  return typeof s === 'string' ? s.toUpperCase().replace(/[^A-Z0-9]/g, '').slice(0, 16) : '';
}

function read(): SavedWs[] {
  try {
    const v = JSON.parse(localStorage.getItem(KEY) ?? '[]');
    if (!Array.isArray(v)) return [];
    return v
      .filter((w): w is SavedWs => !!w && typeof w === 'object' && typeof (w as SavedWs).code === 'string')
      .map((w) => ({ code: normWsCode(w.code), name: typeof w.name === 'string' ? w.name.slice(0, 60) : '', at: Number(w.at) || 0 }))
      .filter((w) => w.code);
  } catch { return []; }
}

function write(list: SavedWs[]) {
  try { localStorage.setItem(KEY, JSON.stringify(list.slice(0, MAX))); } catch { /* */ }
}

export function listSavedWs(): SavedWs[] { return read(); }

/** Catat/segarkan workspace yang baru dipakai (dipanggil setelah login sukses).
 *  Nama kosong tidak menghapus nama lama (workspace ditambah manual duluan). */
export function rememberWs(code: unknown, name: unknown): SavedWs[] {
  const c = normWsCode(code);
  if (!c) return read();
  const n = typeof name === 'string' ? name.replace(/\s+/g, ' ').trim().slice(0, 60) : '';
  const prev = read().find((w) => w.code === c);
  const out = [{ code: c, name: n || prev?.name || '', at: Date.now() }, ...read().filter((w) => w.code !== c)];
  write(out);
  return out;
}

/** Tambahkan workspace ke daftar lewat kodenya saja (nama terisi setelah
 *  pindah/login pertama yang berhasil). Idempoten. */
export function addWsByCode(code: unknown): SavedWs[] {
  const c = normWsCode(code);
  const cur = read();
  if (!c || cur.some((w) => w.code === c)) return cur;
  const out = [...cur, { code: c, name: '', at: Date.now() }];
  write(out);
  return out;
}

export function forgetWs(code: unknown): SavedWs[] {
  const c = normWsCode(code);
  write(read().filter((w) => w.code !== c));
  return read();
}
R95_SRC_LIB_WORKSPACES_TS_EOF
mkdir -p 'src/lib' && cat > src/lib/shareinbox.ts <<'R95_SRC_LIB_SHAREINBOX_TS_EOF'
// R95: KOTAK MASUK "BAGIKAN KE OCAMI" (Android share target — permintaan staf
// lapangan 2026-11-23: "dari galeri hp mereka pilih foto lalu share ke OCAMI,
// pilih workspace, done"). Alur: galeri Android → Bagikan → Ocami →
// manifest share_target POST /share-inbox → sw.js menyimpan berkas ke cache
// 'sl-share-inbox' (maks 30) lalu mengarahkan jendela ke '/' → App melihat
// ada berkas menunggu → membuka Galeri → diimpor lewat jalur impor lama
// (HEIC, kompresi video, review penamaan — semua tetap berlaku). Butuh PWA
// terpasang (Web Share Target) — gerbang perangkat R63 sudah mewajibkannya,
// jadi semua perangkat staf otomatis memenuhi syarat.
const CACHE = 'sl-share-inbox';

export const SHARE_INBOX_MAX = 30;

/** Kunci cache seragam & terurut leksikografis (share-000..share-029). */
export function shareKey(i: number): string { return 'share-' + String(Math.max(0, Math.min(i, 999))).padStart(3, '0'); }

/** Nama berkas asli disandikan di header x-sl-name (header wajib ASCII). */
export function decodeShareName(h: string | null): string {
  if (!h) return '';
  try { return decodeURIComponent(h); } catch { return h; }
}

export async function readShareInbox(): Promise<File[]> {
  try {
    if (typeof caches === 'undefined') return [];
    const c = await caches.open(CACHE);
    const keys = (await c.keys()).map((r) => new URL(r.url).pathname).filter((p) => p.startsWith('/share-')).sort();
    const out: File[] = [];
    for (const k of keys.slice(0, SHARE_INBOX_MAX)) {
      const r = await c.match(k);
      if (!r) continue;
      const blob = await r.blob();
      const name = decodeShareName(r.headers.get('x-sl-name')) || 'bagikan';
      out.push(new File([blob], name, { type: blob.type || 'application/octet-stream' }));
    }
    return out;
  } catch { return []; }
}

export async function shareInboxCount(): Promise<number> {
  try {
    if (typeof caches === 'undefined') return 0;
    const c = await caches.open(CACHE);
    return (await c.keys()).filter((r) => new URL(r.url).pathname.startsWith('/share-')).length;
  } catch { return 0; }
}

export async function clearShareInbox(): Promise<void> {
  try {
    if (typeof caches === 'undefined') return;
    const c = await caches.open(CACHE);
    for (const k of await c.keys()) await c.delete(k);
  } catch { /* */ }
}
R95_SRC_LIB_SHAREINBOX_TS_EOF
mkdir -p 'tests' && cat > tests/r95-lapangan.test.ts <<'R95_TESTS_R95_LAPANGAN_TEST_TS_EOF'
// R95: uji murni 3 fitur lapangan (semua tanpa DOM nyata):
//  (1) REM SINKRONISASI — normSpeed, applySpeedCap (bongkah & jeda Sedang/Lambat,
//      tidak pernah lebih cepat dari mode hemat-kamera R86), jeda antar-item,
//      SyncPausedError, setSyncSpeed + hook kick;
//  (2) GANTI WORKSPACE — daftar workspace per perangkat (localStorage stub):
//      rememberWs pindah ke depan & nama kosong tak menghapus nama lama,
//      addWsByCode idempoten, forgetWs, normWsCode;
//  (3) BAGIKAN KE APLIKASI — shareKey terurut leksikografis, decodeShareName
//      (sandi ulang nama + header rusak), readShareInbox tanpa caches => [].
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { applySpeedCap, getSyncSpeed, normSpeed, setSpeedKick, setSyncSpeed, SPEED_INFO, speedItemPauseMs, SyncPausedError } from '../src/lib/syncspeed';
import { uploadPlan, SLOW_CHUNK_BYTES, SLOW_BYTES_PER_SEC } from '../src/lib/sync';
import { addWsByCode, forgetWs, listSavedWs, normWsCode, rememberWs } from '../src/lib/workspaces';
import { decodeShareName, readShareInbox, SHARE_INBOX_MAX, shareKey } from '../src/lib/shareinbox';

describe('R95 rem sinkron — normSpeed', () => {
  it('nilai sah diterima; sampah apa pun jatuh ke penuh', () => {
    expect(normSpeed('penuh')).toBe('penuh');
    expect(normSpeed('sedang')).toBe('sedang');
    expect(normSpeed('lambat')).toBe('lambat');
    expect(normSpeed('berhenti')).toBe('berhenti');
    expect(normSpeed('full')).toBe('penuh');
    expect(normSpeed('')).toBe('penuh');
    expect(normSpeed(undefined)).toBe('penuh');
    expect(normSpeed(42)).toBe('penuh');
  });
});

describe('R95 rem sinkron — applySpeedCap', () => {
  it('penuh/berhenti: rencana dasar lolos apa adanya', () => {
    const base = uploadPlan(90_000_000, 'video', false); // R81: berkelah 8 MB
    expect(applySpeedCap(base, 90_000_000, 'penuh')).toBe(base);
    expect(applySpeedCap(base, 90_000_000, 'berhenti')).toBe(base);
  });
  it('sedang: berkas besar dipaksa bongkah 384 KB @ 4000 ms', () => {
    const r = applySpeedCap(uploadPlan(5_000_000, 'photo', false), 5_000_000, 'sedang');
    expect(r.chunked).toBe(true);
    expect(r.chunkSize).toBe(384_000);
    expect(r.minMsPerChunk).toBe(4000);
  });
  it('lambat: bongkah 128 KB @ ±5333 ms (24 KB/s)', () => {
    const r = applySpeedCap(uploadPlan(5_000_000, 'photo', false), 5_000_000, 'lambat');
    expect(r.chunked).toBe(true);
    expect(r.chunkSize).toBe(128_000);
    expect(r.minMsPerChunk).toBe(Math.round((128_000 / 24_000) * 1000));
  });
  it('berkas kecil (<= bongkah) tetap satu permintaan — diatur jeda antar-item', () => {
    expect(applySpeedCap(uploadPlan(200_000, 'photo', false), 200_000, 'sedang').chunked).toBe(false);
    expect(applySpeedCap(uploadPlan(100_000, 'photo', false), 100_000, 'lambat').chunked).toBe(false);
  });
  it('rem SELALU lebih ketat dari mode hemat-kamera R86 (bongkah lebih kecil / jeda lebih besar)', () => {
    const cam = uploadPlan(5_000_000, 'photo', true); // R86: 512 KB @ 200 KB/s
    expect(cam.chunked).toBe(true);
    expect(cam.chunkSize).toBe(SLOW_CHUNK_BYTES);
    for (const sp of ['sedang', 'lambat'] as const) {
      const r = applySpeedCap(cam, 5_000_000, sp);
      expect(r.chunkSize).toBeLessThan(cam.chunkSize);
      expect(r.chunkSize / ((r.minMsPerChunk || 1) / 1000)).toBeLessThanOrEqual(SLOW_BYTES_PER_SEC + 1);
    }
  });
  it('video berkelah R81 (8 MB, tanpa jeda) diperketat oleh Sedang/Lambat', () => {
    const base = uploadPlan(90_000_000, 'video', false);
    expect(base.chunked).toBe(true);
    expect(base.minMsPerChunk).toBe(0);
    expect(applySpeedCap(base, 90_000_000, 'sedang').minMsPerChunk).toBe(4000);
  });
});

describe('R95 rem sinkron — jeda antar-item & keadaan', () => {
  it('penuh & berhenti tanpa jeda; sedang 1,5 dtk; lambat 8 dtk', () => {
    expect(speedItemPauseMs('penuh')).toBe(0);
    expect(speedItemPauseMs('berhenti')).toBe(0);
    expect(speedItemPauseMs('sedang')).toBe(1500);
    expect(speedItemPauseMs('lambat')).toBe(8000);
  });
  it('SPEED_INFO lengkap 4 kedudukan + label ramah staf', () => {
    expect(Object.keys(SPEED_INFO)).toEqual(['penuh', 'sedang', 'lambat', 'berhenti']);
    expect(SPEED_INFO.sedang.label).toBe('Sedang');
    expect(SPEED_INFO.berhenti.label).toBe('Berhenti');
  });
  it('SyncPausedError adalah Error (bisa ditangkap bersama alur catch umum)', () => {
    const e = new SyncPausedError();
    expect(e).toBeInstanceOf(Error);
    expect(e.name).toBe('SyncPausedError');
  });
  it('setSyncSpeed: nilai tak sah ditolak, hook kick dipanggil saat berubah', () => {
    const fn = vi.fn();
    setSpeedKick(fn);
    try {
      setSyncSpeed('gibberish');
      expect(getSyncSpeed()).toBe('penuh');
      expect(fn).not.toHaveBeenCalled();
      setSyncSpeed('berhenti');
      expect(getSyncSpeed()).toBe('berhenti');
      expect(fn).toHaveBeenCalledTimes(1);
      setSyncSpeed('berhenti'); // tak berubah -> tak menendang lagi
      expect(fn).toHaveBeenCalledTimes(1);
      setSyncSpeed('penuh');
      expect(getSyncSpeed()).toBe('penuh');
      expect(fn).toHaveBeenCalledTimes(2);
    } finally {
      setSpeedKick(null);
    }
  });
});

describe('R95 ganti workspace — daftar per perangkat', () => {
  const mem: Record<string, string> = {};
  const stub = {
    getItem: (k: string) => (k in mem ? mem[k] : null),
    setItem: (k: string, v: string) => { mem[k] = String(v); },
    removeItem: (k: string) => { delete mem[k]; },
    clear: () => { for (const k of Object.keys(mem)) delete mem[k]; },
  };
  beforeEach(() => { for (const k of Object.keys(mem)) delete mem[k]; vi.stubGlobal('localStorage', stub); });
  afterEach(() => { vi.unstubAllGlobals(); });

  it('normWsCode: huruf besar, buang selain alfanumerik, maks 16', () => {
    expect(normWsCode('abcd1234')).toBe('ABCD1234');
    expect(normWsCode(' abcd-1234 ')).toBe('ABCD1234');
    expect(normWsCode('ABCD123456789012345')).toBe('ABCD123456789012');
    expect(normWsCode('')).toBe('');
    expect(normWsCode(null)).toBe('');
    expect(normWsCode(123)).toBe('');
  });
  it('rememberWs: menambah, paling baru di depan, nama kosong tak menghapus nama lama', () => {
    rememberWs('ABCD1111', 'TKIT');
    rememberWs('ABCD2222', 'SDIT');
    let l = rememberWs('ABCD1111', ''); // login ulang pertama (nama belum diketahui)
    expect(l[0].code).toBe('ABCD1111');
    expect(l[0].name).toBe('TKIT'); // nama lama dipertahankan
    expect(l.map((w) => w.code)).toEqual(['ABCD1111', 'ABCD2222']);
    l = rememberWs('ABCD2222', 'Pondok Modern');
    expect(l[0].name).toBe('Pondok Modern');
  });
  it('addWsByCode idempoten; forgetWs menghapus; daftar mentah tak merusak', () => {
    addWsByCode('abcd3333');
    addWsByCode('ABCD3333'); // dobel
    expect(listSavedWs().length).toBe(1);
    expect(listSavedWs()[0].name).toBe(''); // nama terisi setelah pindah/login pertama
    rememberWs('ABCD3333', 'Pondok');
    expect(listSavedWs()[0].name).toBe('Pondok');
    expect(forgetWs('abcd3333').length).toBe(0);
  });
});

describe('R95 bagikan ke aplikasi — kotak masuk SW', () => {
  it('shareKey terurut leksikografis (share-000 < share-001 < ... < share-030)', () => {
    const keys = [shareKey(2), shareKey(10), shareKey(0), shareKey(30)].sort();
    expect(keys).toEqual(['share-000', 'share-002', 'share-010', 'share-030']);
    expect(shareKey(-5)).toBe('share-000'); // pengaman
    expect(shareKey(9999)).toBe('share-999');
  });
  it('decodeShareName: sandi ulang nama berisi spasi/kurung; persen rusak jatuh ke teks mentah', () => {
    expect(decodeShareName(encodeURIComponent('Foto Anak (1).jpg'))).toBe('Foto Anak (1).jpg');
    expect(decodeShareName('IMG_1234.HEIC')).toBe('IMG_1234.HEIC');
    expect(decodeShareName('100%buruk')).toBe('100%buruk'); // decodeURIComponent gagal → mentah
    expect(decodeShareName(null)).toBe('');
    expect(decodeShareName('')).toBe('');
  });
  it('SHARE_INBOX_MAX = 30 (batas aman cache)', () => {
    expect(SHARE_INBOX_MAX).toBe(30);
  });
  it('readShareInbox tanpa Cache API (lingkungan uji) → daftar kosong, bukan error', async () => {
    await expect(readShareInbox()).resolves.toEqual([]);
  });
});
R95_TESTS_R95_LAPANGAN_TEST_TS_EOF
ok "[3] 4 berkas baru ditulis :: src/lib/syncspeed.ts, src/lib/workspaces.ts, src/lib/shareinbox.ts, tests/r95-lapangan.test.ts"

# ---------- [4] timpa-utuh (isi terverifikasi; md5 pra-cek di [2]) ----------
cat > src/lib/sync.ts <<'R95_SRC_LIB_SYNC_TS_EOF'
import { backoffMs, MAX_ATTEMPTS } from '../../shared/backoff';
import { api, ApiError } from './api';
import { getBlob, deleteBlob } from './blobstore';
import { getDb, getThumb, listActivities, listChildren, listPhotos, listProjects, putChild, putPhoto, putProject, deleteProject, emitChange } from './db';
import { mergeRemote } from './merge';
import type { PhotoRec } from './types';
import { canTransition } from '../../shared/states';
import { loadSettings, saveSettings } from './settings'; // R44: kosongkan project aktif bila tak lagi diizinkan
import { applySpeedCap, getSyncSpeed, setSpeedKick, speedItemPauseMs, SyncPausedError } from './syncspeed'; // R95: rem sinkronisasi (Penuh/Sedang/Lambat/Berhenti)
import { toast } from './toast'; // R44: kabar jujur saat pembatasan berubah
import { computePhash, hammingHex, phAll, phSave, planPhSave, PH_DUP_MAX } from './phash'; // R50: anti-dobel (hash TIDAK diunggah — janji privasi R31 tetap)

export interface UploadProgress { filename: string; loaded: number; total: number }
export interface SyncStatus { running: boolean; lastSyncAt: number | null; lastError: string | null; sessionExpired: boolean; upload: UploadProgress | null }
let status: SyncStatus = { running: false, lastSyncAt: null, lastError: null, sessionExpired: false, upload: null };
const subs = new Set<() => void>();
const set = (p: Partial<SyncStatus>) => { status = { ...status, ...p }; subs.forEach((f) => f()); };
export const getSyncStatus = () => status;
export const subscribeSync = (f: () => void) => { subs.add(f); return () => { subs.delete(f); }; };

let accountId: string | null = null;
let timer: ReturnType<typeof setInterval> | null = null;
let listening = false;

// R44: status pembatasan project per perangkat (diatur admin; disegarkan tiap siklus
// sinkronisasi dari /api/projects). Bertahan di localStorage supaya layar Daftar/Ulas
// tetap tahu batas ini segera setelah aplikasi dibuka, sebelum sinkron pertama selesai.
const PLKEY = 'sl.projlimit';
let projectLimited = false;
try { projectLimited = localStorage.getItem(PLKEY) === '1'; } catch { /* */ }
function setProjectLimited(v: boolean) {
  projectLimited = v;
  try { localStorage.setItem(PLKEY, v ? '1' : '0'); } catch { /* */ }
}
export const isProjectLimited = () => projectLimited; // R44: dipakai ListsScreen & ReviewScreen

// R49: delegasi capture per perangkat (diatur admin; disegarkan tiap siklus
// sinkronisasi dari /api/projects, sama seperti pembatasan project R44).
// '' = bebas (foto + video, perilaku lama); 'foto' = hanya foto; 'video' = hanya
// video; 'blokir' = kamera dimatikan admin. Bertahan di localStorage supaya layar
// Kamera tahu aturannya segera setelah aplikasi dibuka, sebelum sinkron pertama.
const CPKEY = 'sl.cappolicy';
export type CapPolicy = '' | 'foto' | 'video' | 'blokir';
let capPolicy: CapPolicy = '';
try { const v = localStorage.getItem(CPKEY); if (v === 'foto' || v === 'video' || v === 'blokir') capPolicy = v; } catch { /* */ }
function setCapPolicy(v: CapPolicy) {
  if (v === capPolicy) return;
  capPolicy = v;
  try { localStorage.setItem(CPKEY, v); } catch { /* */ }
  toast(v === 'foto' ? 'Perangkat Anda didelegasikan Untuk Foto — admin mematikan perekaman video di perangkat ini.'
    : v === 'video' ? 'Perangkat Anda didelegasikan Untuk Video — admin mematikan jepret foto di perangkat ini.'
    : v === 'blokir' ? 'Capture dimatikan admin untuk perangkat ini — hasil lama tetap aman.'
    : 'Delegasi capture dibuka — perangkat ini kembali bebas memotret & merekam.', 'info', 6000);
}
export const getCapPolicy = (): CapPolicy => capPolicy; // R49: dipakai CameraScreen

// ---- R86: HEMAT SAMBIL MEMOTRET (keluhan: "sendat-sendat setelah memfoto") ----
// Selama layar Kamera terbuka & aplikasi terlihat, mesin sinkronisasi menurunkan
// diri: (1) 12 dtk pertama setelah SETIAP hasil baru (noteCapture dipanggil
// photos.saveDraft) antrean unggah DITUNDA total; (2) setelahnya unggah tetap
// jalan namun DIKECEPATAN-BATASI (bongkah 512 KB + jeda antar-bongkah =
// ±200 KB/s) lewat rute berkelah R81 yang kini terbuka untuk semua jenis
// berkas; (3) tarik perubahan (metadata kecil) diberi jeda antar-halaman.
// Kamera tertutup / aplikasi tersembunyi → kecepatan penuh seperti biasa.
// Foto/video tetap aman di perangkat sebelum terunggah (janji lama R70).
const sleep = (ms: number) => new Promise<void>((r) => setTimeout(r, ms));
let cameraOpen = false;
let holdUntil = 0;
export const CAPTURE_HOLD_MS = 12_000;
export const SLOW_CHUNK_BYTES = 512_000;
export const SLOW_BYTES_PER_SEC = 200_000;
export function setCameraSyncBusy(v: boolean) { cameraOpen = v; if (!v) kick(); }
export function noteCapture() { holdUntil = Date.now() + CAPTURE_HOLD_MS; }
export function holdActiveAt(now: number, holdUntilTs: number): boolean { return now < holdUntilTs; }
export function uploadHoldActive(): boolean { return holdActiveAt(Date.now(), holdUntil); }
export function slowLinkActive(): boolean {
  if (!cameraOpen) return false;
  try { if (document.hidden) return false; } catch { return true; } // lingkungan uji tanpa DOM
  return true;
}
/** R86: rencana unggah — berkelah atau tunggal, ukuran bongkah & jeda pelan.
 *  Murni — diuji di tests/r86-lapangan.test.ts. */
export function uploadPlan(size: number, kind: 'photo' | 'video' | 'audio', slow: boolean): { chunked: boolean; chunkSize: number; minMsPerChunk: number } {
  if (slow && size > SLOW_CHUNK_BYTES) return { chunked: true, chunkSize: SLOW_CHUNK_BYTES, minMsPerChunk: Math.round((SLOW_CHUNK_BYTES / SLOW_BYTES_PER_SEC) * 1000) };
  if (kind === 'video' && size > CHUNK_UPLOAD_THRESHOLD) return { chunked: true, chunkSize: CHUNK_UPLOAD_SIZE, minMsPerChunk: 0 };
  return { chunked: false, chunkSize: 0, minMsPerChunk: 0 };
}

/** R95: rem sinkron — jeda antar aksi (unggah/meta/thumbnail) sesuai kedudukan rem. */
async function paceItem() { const ms = speedItemPauseMs(getSyncSpeed()); if (ms > 0) await sleep(ms); }

async function save(r: PhotoRec, to: PhotoRec['state'], patch: Partial<PhotoRec> = {}) {
  if (!canTransition(r.state, to)) return r;
  const n = { ...r, ...patch, state: to };
  await putPhoto(n);
  return n;
}

export async function startSync(id: string) {
  accountId = id;
  set({ sessionExpired: false, upload: null });
  // Sisa status 'uploading' (aplikasi ditutup di tengah upload) dikembalikan ke antrean.
  for (const p of await listPhotos(id)) if (p.state === 'uploading') await save(p, 'ready_to_upload');
  if (!listening) {
    listening = true;
    addEventListener('online', () => kick());
    document.addEventListener('visibilitychange', () => { if (!document.hidden) kick(); });
  }
  timer ??= setInterval(kick, 30_000);
  kick();
}
export function stopSync() { accountId = null; if (timer) clearInterval(timer); timer = null; }
export function kick() { if (accountId && !status.running && navigator.onLine && getSyncSpeed() !== 'berhenti') void run(); } // R95: rem Berhenti = mesin tidak dinyalakan

// R95: rem dilepas di Pengaturan→Jaringan → langsung coba lanjut (tanpa menunggu interval 30 dtk).
setSpeedKick(() => kick());

export async function retryAll() {
  if (!accountId) return;
  for (const p of await listPhotos(accountId)) {
    if (p.state === 'upload_failed' || p.state === 'quota_blocked') await save(p, 'ready_to_upload', { attempts: 0, nextRetryAt: 0, lastError: undefined });
  }
  kick();
}

async function syncProjects(id: string) {
  const sp = await api.projects();
  setProjectLimited(sp.deviceRestricted === true); // R44: perangkat ini dibatasi admin?
  setCapPolicy(sp.capturePolicy === 'foto' || sp.capturePolicy === 'video' || sp.capturePolicy === 'blokir' ? sp.capturePolicy : ''); // R49: delegasi capture
  let lp = await listProjects(id);
  const la = await listActivities(id); // warisan "kegiatan" rilis lama
  const names = new Set(lp.map((p) => p.name.toLowerCase()));
  for (const p of sp.projects) if (!names.has(p.name.toLowerCase())) {
    await putProject({ id: p.id, accountId: id, name: p.name, type: p.type, createdAt: p.createdAt ?? Date.now() });
  }
  const serverNames = new Set(sp.projects.map((p) => p.name.toLowerCase()));
  if (sp.deviceRestricted === true) {
    // R44: perangkat dibatasi — singkirkan project lokal di luar penetapan admin
    // (FOTO TIDAK IKUT TERHAPUS; foto lama tetap menyimpan nama projectnya), dan
    // JANGAN mendorong project lokal / konversi warisan ke server (hanya perangkat
    // bebas yang boleh membuat project di server).
    for (const p of lp) if (!serverNames.has(p.name.toLowerCase())) await deleteProject(p.id);
    const st = loadSettings();
    if (st.activityName && !serverNames.has(st.activityName.toLowerCase())) {
      saveSettings({ ...st, activityName: '' }); // R44: project aktif tak lagi diizinkan -> kosongkan
      toast('Project aktif di perangkat ini tidak diizinkan lagi oleh admin — silakan pilih project lain di tab Project.', 'info', 6000);
    }
    return;
  }
  const push = await listProjects(id); // baca ulang setelah penambahan dari server
  for (const p of push) if (!serverNames.has(p.name.toLowerCase())) await api.addProject({ id: p.id, name: p.name, type: p.type }).catch(() => {});
  // Konversi sekali (idempoten): kegiatan lama otomatis menjadi project bertipe "per anak".
  lp = await listProjects(id);
  const pn = new Set(lp.map((p) => p.name.toLowerCase()));
  for (const a of la) {
    if (pn.has(a.name.toLowerCase())) continue;
    const rec = { id: crypto.randomUUID(), accountId: id, name: a.name, type: 'per_anak' as const, createdAt: Date.now() };
    await putProject(rec);
    await api.addProject({ id: rec.id, name: rec.name, type: rec.type }).catch(() => {});
    pn.add(a.name.toLowerCase());
  }
}

async function syncLists(id: string) {
  await syncProjects(id);
  const sc = await api.children();
  const lc = await listChildren(id);
  const ck = new Set(lc.map((c) => c.name.toLowerCase()));
  const t = Date.now();
  for (const c of sc.children) if (!ck.has(c.name.toLowerCase())) await putChild({ id: c.id, accountId: id, name: c.name, className: c.className, createdAt: t, lastUsedAt: 0 });
  // R93: rombel anak berubah di server (mis. siswa naik kelas via sinkron
  // SMART) -> ikut diperbarui di perangkat ini (dulu hanya nama BARU yang
  // ditambahkan; kelas lama bertahan selamanya).
  const lokal = new Map(lc.map((c) => [c.name.toLowerCase(), c]));
  for (const c of sc.children) {
    const l = lokal.get(c.name.toLowerCase());
    if (l && c.className && l.className !== c.className) await putChild({ ...l, className: c.className });
  }
  const sck = new Set(sc.children.map((c) => c.name.toLowerCase()));
  for (const c of lc) if (!sck.has(c.name.toLowerCase())) await api.addChild({ id: c.id, name: c.name, className: c.className }).catch(() => {});
}

const curKey = (id: string) => `sl.cursor.${id}`;
const getCursor = (id: string) => { try { return Number(localStorage.getItem(curKey(id))) || 0; } catch { return 0; } };
const setCursor = (id: string, n: number) => { try { localStorage.setItem(curKey(id), String(n)); } catch { /* */ } };

/** Menarik tambah/ubah/hapus dari perangkat lain. Idempoten. */
async function pullChanges(id: string) {
  let since = getCursor(id);
  for (let page = 0; page < 1000; page++) {
    if (slowLinkActive()) await sleep(120); // R86: jeda kecil antar halaman saat kamera terbuka
    const r = await api.changes(since, 100);
    if (since > r.head) { since = 0; setCursor(id, 0); continue; } // database server pernah di-reset
    if (r.changes.length) {
      const db = await getDb();
      const tx = db.transaction('photos', 'readwrite');
      const now = Date.now();
      for (const ch of r.changes) {
        const existing = await tx.store.get(ch.id);
        const act = mergeRemote(existing, ch, id, now);
        if (act.type === 'put') await tx.store.put(act.rec);
        else if (act.type === 'delete' && existing) {
          await tx.store.delete(ch.id);
          void deleteBlob(existing.id, existing.loc); // di luar transaksi; kegagalan tidak kritis
        }
      }
      await tx.done;
      emitChange();
    }
    since = r.cursor;
    setCursor(id, since);
    if (!r.more) break;
  }
}

async function sha256(blob: Blob): Promise<string> {
  const d = await crypto.subtle.digest('SHA-256', await blob.arrayBuffer());
  return Array.from(new Uint8Array(d), (b) => b.toString(16).padStart(2, '0')).join('');
}

// ---- R81: UNGGAH BERKELAH (video besar) ----
// >50 MB dipecah 8 MB per bongkah → melewati batas body request Cloudflare,
// progress per bongkah tetap terlihat, gagal bisa lanjut dari posisi server.
const CHUNK_UPLOAD_THRESHOLD = 50_000_000;
const CHUNK_UPLOAD_SIZE = 8_000_000;

/** R86: opts.chunkSize (default 8 MB R81) + opts.minMsPerChunk — jeda minimal
 *  antar bongkah supaya kecepatan terbatas (mode hemat saat kamera terbuka). */
async function putChunked(uploadId: string, blob: Blob, mime: string, onProgress: (loaded: number, total: number) => void, opts?: { chunkSize?: number; minMsPerChunk?: number; stopCheck?: () => boolean }): Promise<void> {
  const chunkSize = Math.max(64_000, Math.round(opts?.chunkSize ?? CHUNK_UPLOAD_SIZE));
  const minMs = Math.max(0, opts?.minMsPerChunk ?? 0);
  let sent = 0;
  let part = 0;
  let resumes = 0; // anti-lilit: batasi negosiasi ulang
  for (;;) {
    const end = Math.min(blob.size, sent + chunkSize);
    if (end <= sent) break;
    const piece = blob.slice(sent, end);
    const t0 = minMs > 0 ? Date.now() : 0;
    try {
      await api.putChunk(uploadId, part, sent, piece, mime,
        (loaded) => onProgress(Math.min(sent + loaded, blob.size), blob.size));
      if (minMs > 0) { const el = Date.now() - t0; if (el < minMs) await sleep(minMs - el); } // R86: batasi kecepatan
      if (opts?.stopCheck?.()) throw new SyncPausedError(); // R95: rem ditarik di tengah berkelah — jangan kirim bongkah berikutnya
    } catch (e) {
      if (e instanceof ApiError && e.status === 409 && e.code === 'chunk_out_of_order'
          && typeof e.data?.expectPart === 'number' && typeof e.data?.expectOff === 'number') {
        if (++resumes > 8) throw e;
        part = e.data.expectPart;
        sent = e.data.expectOff;
        if (sent >= blob.size) break; // server ternyata sudah punya semuanya → finalize
        continue;
      }
      throw e;
    }
    sent = end;
    part++;
  }
}

async function run() {
  const id = accountId;
  if (!id) return;
  set({ running: true });
  try {
    if (getSyncSpeed() === 'berhenti') return; // R95: rem penuh — nol trafik (antrean aman; banner App menjelaskan)
    await syncLists(id).catch((e) => { if (e instanceof ApiError && e.status === 401) throw e; });
    await pullChanges(id).catch((e) => { if (e instanceof ApiError && (e.status === 401 || e.status === 0)) throw e; });
    for (;;) {
      if (!navigator.onLine || accountId !== id) break;
      if (getSyncSpeed() === 'berhenti') break; // R95: rem ditarik saat mesin berjalan — item berikutnya ditahan
      const all = await listPhotos(id);
      const t = Date.now();

      const del = all.find((p) => p.state === 'delete_pending');
      if (del) {
        await api.deletePhoto(del.id); // idempoten di server
        await deleteBlob(del.id, del.loc);
        await (await getDb()).delete('photos', del.id);
        emitChange();
        await paceItem(); // R95: rem sinkron — jeda antar aksi
        continue;
      }
      const dirty = all.find((p) => p.state === 'synced' && p.metaDirty);
      if (dirty) {
        await api.patchPhoto(dirty.id, { childName: dirty.childName, className: dirty.className, activityName: dirty.activityName, filename: dirty.filename, note: dirty.note ?? '', extraNames: dirty.extraNames ?? [], starred: dirty.starred ?? 0, archived: dirty.archived ?? 0 }); // R47: foto bersama; R50: favorit; R90: sampah
        await putPhoto({ ...dirty, metaDirty: false });
        await paceItem(); // R95: rem sinkron — jeda antar aksi
        continue;
      }
      // R86: jeda pasca-jepret — selama kamera terbuka, 12 dtk pertama setelah
      // hasil baru antrean unggah DITUNDA total (pratinjau stabil dulu; hitung
      // pHash anti-dobel ikut tertunda karena ada di dalam uploadOne).
      if (slowLinkActive() && uploadHoldActive()) break;
      // R50: anti-dobel — foto yang ditahan (kembar terdeteksi, menunggu keputusan
      // staf) dan yang sengaja dilewati TIDAK dipilih mesin unggah. Keputusan
      // diambil lewat galeri (banner "Tinjau" / tombol di Detail).
      const next = all.filter((p) => (p.state === 'ready_to_upload' || (p.state === 'upload_failed' && p.nextRetryAt <= t && p.attempts < MAX_ATTEMPTS)) && !p.dupHold && !p.uploadSkip)
        .sort((a, b) => a.capturedAt - b.capturedAt)[0];
      if (next) {
        if ((await uploadOne(next)) === 'stop') break;
        await paceItem(); // R95: rem sinkron — jeda antar item
        continue;
      }
      // Kirim thumbnail foto milik perangkat ini agar perangkat lain bisa menampilkan galeri.
      const needThumb = all.find((p) => p.state === 'synced' && p.loc !== 'none' && !p.thumbSynced);
      if (!needThumb) break;
      const th = await getThumb(needThumb.id);
      if (th) {
        try { await api.putThumb(needThumb.id, th); }
        catch (e) { if (e instanceof ApiError && (e.status === 0 || e.status === 401)) throw e; }
      }
      const fresh = await (await getDb()).get('photos', needThumb.id); // baca ulang agar tidak menimpa perubahan terbaru
      if (fresh) await putPhoto({ ...fresh, thumbSynced: true });
      await paceItem(); // R95: rem sinkron — jeda antar thumbnail
    }
    set({ lastSyncAt: Date.now(), lastError: null });
  } catch (e) {
    if (e instanceof ApiError && e.status === 401) set({ sessionExpired: true, lastError: 'Sesi berakhir.' });
    else set({ lastError: e instanceof ApiError ? e.message : 'Sinkronisasi gagal.' });
  } finally {
    set({ running: false });
  }
}

async function uploadOne(rec: PhotoRec): Promise<'ok' | 'stop'> {
  try {
    // R95: pengaman ganti-workspace — draf milik workspace LAIN tidak boleh
    // ikut terunggah memakai sesi yang sedang aktif (sesi = workspace baru).
    // Terjadi bila pindah tepat saat mesin sedang memilih item berikutnya.
    if (rec.accountId !== accountId) { await save(rec, 'ready_to_upload'); return 'stop'; }
    const blob = await getBlob(rec.id, rec.loc);
    if (!blob) { await save(rec, 'uploading').then((r) => save(r, 'upload_failed', { attempts: MAX_ATTEMPTS, lastError: 'Berkas lokal tidak ditemukan.' })); return 'ok'; }
    // R50: ANTI-DOBEL — sebelum unggah, hitung sidik jari visual foto ini dan
    // bandingkan dengan foto lain yang SUDAH ADA di perangkat ini (indeks pHash
    // R31; hash dihitung & disimpan di perangkat, TIDAK PERNAH diunggah).
    // Kembar terdeteksi (jarak hamming <= 6) -> foto DITAHAN (dupHold) dan
    // TIDAK diunggah sampai staf memutuskan "Tetap kirim" / "Lewati" di
    // galeri. Foto yang sudah disetujui (dupOk) dan non-foto tidak dicek.
    // Efek samping baik: setiap foto terindeks otomatis saat mau diunggah.
    if (rec.kind === 'photo' && !rec.dupOk && !rec.dupHold && !rec.uploadSkip && accountId) {
      const ph = await computePhash(blob);
      if (ph) {
        const plan = planPhSave(rec.id, accountId, ph);
        if (plan.ok && plan.entry) await phSave(plan.entry);
        const alive = new Map((await listPhotos(accountId)).filter((p) => p.state !== 'delete_pending' && p.id !== rec.id).map((p) => [p.id, p]));
        const dupOf = (await phAll())
          .filter((e) => e.accountId === accountId && e.id !== rec.id && alive.has(e.id) && hammingHex(e.hash, ph) <= PH_DUP_MAX)
          .map((e) => e.id);
        if (dupOf.length > 0) {
          await putPhoto({ ...rec, dupHold: true, dupOf });
          return 'ok'; // tahan; mesin lanjut ke foto berikutnya
        }
      }
    }
    let cur = await save(rec, 'uploading');
    let uploadId: string | undefined;
    try {
      const sha = cur.sha256 ?? (await sha256(blob));
      const plan = applySpeedCap(uploadPlan(blob.size, cur.kind, slowLinkActive()), blob.size, getSyncSpeed()); // R81 + R86 hemat-kamera + R95 rem sinkron
      const r = await api.reserve({
        photoId: cur.id, size: blob.size, mime: cur.mime, filename: cur.filename, childName: cur.childName,
        className: cur.className, activityName: cur.activityName, note: cur.note ?? '',
        extraNames: cur.extraNames ?? [], // R47: foto bersama
        capturedAt: cur.capturedAt, savedAt: cur.savedAt,
        sha256: sha, deviceId: cur.deviceId, deviceLabel: cur.deviceLabel, kind: cur.kind,
        chunked: plan.chunked, // R81 + R86 (foto pun berkelah saat kamera terbuka)
      });
      if (r.status !== 'already_synced') {
        uploadId = r.uploadId!;
        let lastPct = -1;
        const prog = (loaded: number, total: number) => {
          const pct = total > 0 ? Math.floor((loaded / total) * 100) : 0;
          if (pct !== lastPct) { lastPct = pct; set({ upload: { filename: cur.filename || 'Draft', loaded, total } }); }
        };
        // R81: video besar → unggah berkelah 8 MB per bongkah (melewati batas
        // body request); bila server menunggu bongkah lain (resume dari putaran
        // sebelumnya), lanjut dari posisi server — tidak mengulang dari nol.
        if (plan.chunked) await putChunked(uploadId, blob, cur.mime, prog, { chunkSize: plan.chunkSize, minMsPerChunk: plan.minMsPerChunk, stopCheck: () => getSyncSpeed() === 'berhenti' }); // R95: bisa dihentikan antar bongkah
        else await api.putContent(uploadId, blob, cur.mime, prog);
        await api.finalize(uploadId);
      }
      await save(cur, 'synced', { syncedAt: Date.now(), lastError: undefined, sha256: sha });
      return 'ok';
    } catch (e) {
      if (e instanceof SyncPausedError) { await save(cur, 'ready_to_upload'); return 'stop'; } // R95: rem — berkas kembali ke antrean UTUH (reservasi server hangat otomatis via cron)
      if (e instanceof ApiError) {
        if (e.status === 401) { await save(cur, 'ready_to_upload'); throw e; }
        if (e.code === 'quota_exceeded') { await save(cur, 'quota_blocked', { lastError: 'Kuota cloud penuh. Foto tetap aman di perangkat.' }); return 'ok'; }
        if (e.code === 'capture_blocked') { // R49: delegasi berubah saat antre masih ada — berhenti mencoba, data TIDAK dihapus
          await save(cur, 'upload_failed', { attempts: MAX_ATTEMPTS, lastError: `${e.message} Berkas tetap aman di perangkat dan otomatis terunggah bila admin membuka delegasi.` });
          return 'ok';
        }
        if (e.code === 'device_gate') { // R63: gerbang perangkat — mode terbatas; berhenti memutar antrean (sisanya pasti sama)
          await save(cur, 'upload_failed', { attempts: MAX_ATTEMPTS, lastError: `${e.message} Berkas aman di perangkat dan otomatis terunggah setelah perangkat selesai diatur.` });
          return 'stop';
        }
        const attempts = cur.attempts + 1;
        const msg = e.status === 0 ? 'Tidak ada koneksi. Foto aman di perangkat dan akan dicoba lagi.' : e.message;
        await save(cur, 'upload_failed', { attempts, nextRetryAt: Date.now() + backoffMs(attempts), lastError: msg });
        if (uploadId && e.code !== 'network') api.cancel(uploadId).catch(() => {});
        return e.status === 0 ? 'stop' : 'ok';
      }
      const attempts = cur.attempts + 1;
      await save(cur, 'upload_failed', { attempts, nextRetryAt: Date.now() + backoffMs(attempts), lastError: 'Kesalahan tak terduga saat mengunggah.' });
      return 'ok';
    }
  } finally {
    set({ upload: null }); // progres selesai/di-clear di semua jalur keluar
  }
}
R95_SRC_LIB_SYNC_TS_EOF
cat > src/App.tsx <<'R95_SRC_APP_TSX_EOF'
import { lazy, Suspense, useCallback, useEffect, useRef, useState, useSyncExternalStore } from 'react';
import { Smartphone } from 'lucide-react'; // R67: ikon kartu kunci portrait
import { Toaster } from './components/Toaster';
import { Sidebar } from './components/Sidebar';
import { BottomNav } from './components/BottomNav';
import { DialogHost } from './components/Dialog';
import { LockScreen } from './components/LockScreen'; // R43: kunci layar (overlay)
import { api, ApiError, type GateInfo } from './lib/api';
import { initBranding } from './lib/branding';
import { setWorkspaceCompression, setWorkspaceVideoProfile, setDeviceVideoProfile, setDevicePhotoWebp } from './lib/compression';
import { applyTheme, cacheAccount, loadCachedAccount, loadSettings, saveSettings, uiScaleFactor, type Settings } from './lib/settings';
import { getLockSnap, initLockApp, resetLockAll, subscribeLock } from './lib/devicelock'; // R43: kunci layar per perangkat
import { checkUpdate } from './lib/update'; // R46: cek pembaruan otomatis
import { toast } from './lib/toast';
import { getSyncStatus, startSync, stopSync, subscribeSync, retryAll } from './lib/sync';
import { useOnline } from './lib/hooks'; // R70: banner offline global (satu sumber kebenaran: event online/offline)
import { getSyncSpeed, subscribeSpeed } from './lib/syncspeed'; // R95: rem sinkronisasi — banner Berhenti + reaktivitas
import { shareInboxCount } from './lib/shareinbox'; // R95: berkas dari Bagikan Android (share target)
import { clearGate, gateHints, getGateSnap, refreshGate, reportGate, setGate, subscribeGate, type GateSnap } from './lib/devicegate'; // R63: gerbang perangkat
import { getPwaState } from './lib/pwa'; // R63: deteksi terpasang (standalone)
import { landBlockActive, useTouchLandscape } from './lib/orient'; // R67 lanskap ringkas + R71 keputusan murni landBlockActive
import { useDualPane } from './lib/dualpane'; // R71: layar cukup lebar utk dual pane (>=800px, real-time)
import type { Account } from './lib/types';
import { AuthScreen } from './screens/AuthScreen';
import { CameraScreen } from './screens/CameraScreen';
// R78: code splitting — layar yang jarang/besar dimuat hanya saat dibuka.
// GalleryScreen membawa cutout/OCR/semantic/denoise/kolase/A4 (puluhan KB
// kode) walau pengguna cuma memotret; sekarang chunk-nya lazy.
const ControlRoomScreen = lazy(() => import('./screens/ControlRoomScreen').then((m) => ({ default: m.ControlRoomScreen }))); // R55: Ruang Kendali (laptop)
const GalleryScreen = lazy(() => import('./screens/GalleryScreen').then((m) => ({ default: m.GalleryScreen })));
const ListsScreen = lazy(() => import('./screens/ListsScreen').then((m) => ({ default: m.ListsScreen })));
const ReviewScreen = lazy(() => import('./screens/ReviewScreen').then((m) => ({ default: m.ReviewScreen })));
const SettingsScreen = lazy(() => import('./screens/SettingsScreen').then((m) => ({ default: m.SettingsScreen })));

type Screen = 'camera' | 'review' | 'gallery' | 'lists' | 'settings' | 'kendali'; // R55: + kendali
interface Nav { screen: Screen; id?: string }

export default function App() {
  const [settings, setSettingsState] = useState<Settings>(loadSettings);
  const [account, setAccount] = useState<Account | null>(null);
  const [boot, setBoot] = useState<'loading' | 'auth' | 'ready'>('loading');
  const depth = useRef<number>(history.state?.d ?? 0);
  const [nav, setNav] = useState<Nav>(() => (history.state?.screen ? { screen: history.state.screen, id: history.state.id } : { screen: 'camera' }));
  const sync = useSyncExternalStore(subscribeSync, getSyncStatus);
  const online = useOnline(); // R70: status koneksi — pemandu banner offline global
  const syncSpeed = useSyncExternalStore(subscribeSpeed, getSyncSpeed); // R95: kedudukan rem sinkron (reaktif)
  // R43: kunci layar per perangkat — overlay di atas aplikasi; isi di baliknya tetap hidup
  const lock = useSyncExternalStore(subscribeLock, getLockSnap);
  // R63: gerbang perangkat — null = belum tahu (offline) => diperlakukan lolos
  const gate = useSyncExternalStore(subscribeGate, getGateSnap);
  useEffect(() => { initLockApp(); }, []);

  const setSettings = useCallback((p: Partial<Settings>) => setSettingsState((s) => { const n = { ...s, ...p }; saveSettings(n); return n; }), []);
  // R40: pilihan profil video perangkat ini -> modul kompresi (dipatok batas admin saat dibaca)
  useEffect(() => { setDeviceVideoProfile(settings.videoProfile); }, [settings.videoProfile]);
  // R52: format foto hemat WebP — diterapkan ke mesin kompresi (foto baru saja, foto lama utuh)
  useEffect(() => { setDevicePhotoWebp(settings.photoWebp); }, [settings.photoWebp]);

  useEffect(() => applyTheme(settings.theme), [settings.theme]);
  // R48: skala tampilan — var CSS --ui-k mengatur besar teks/tombol/jarak di
  // seluruh aplikasi (tokens.css). Nilai awal dipasang di main.tsx (tanpa
  // kedip); efek ini menjaga perubahan langsung saat staf mengganti tingkat.
  useEffect(() => {
    const k = uiScaleFactor(settings.uiScale);
    document.documentElement.style.setProperty('--ui-k', String(k));
    return () => { document.documentElement.style.removeProperty('--ui-k'); };
  }, [settings.uiScale]);
  useEffect(() => { void initBranding(); }, []);
  // R70: ketuk pintu service worker supaya app shell di cache disegarkan
  // (build yang barusan dibuka online = build yang tersedia offline nanti;
  // sw.js v17 yang mengerjakan, lengkap dengan pemangkasan aset lama).
  useEffect(() => {
    if (!import.meta.env.PROD) return;
    const sw = navigator.serviceWorker;
    if (!sw) return;
    const post = () => { try { sw.controller?.postMessage({ type: 'refresh-shell' }); } catch { /* belum ada controller */ } };
    const t = window.setTimeout(post, 3000);
    sw.addEventListener('controllerchange', post);
    return () => { window.clearTimeout(t); sw.removeEventListener('controllerchange', post); };
  }, []);
  // R46: cek pembaruan otomatis (4 dtk setelah dibuka, tiap 6 jam, saat kembali aktif
  // min. 1 jam sejak cek terakhir). Toast SEKALI per build baru (penanda di
  // sessionStorage) supaya tidak berulang; /sw.js v16 tak menghalangi (query unik).
  useEffect(() => {
    if (!import.meta.env.PROD) return;
    let seen = '';
    try { seen = sessionStorage.getItem('sl.upd.seen') || ''; } catch { /* */ }
    const notify = (sig: string) => {
      if (!sig || sig === seen) return;
      seen = sig;
      try { sessionStorage.setItem('sl.upd.seen', sig); } catch { /* */ }
      toast('Pembaruan aplikasi tersedia — buka menu Lainnya > Periksa pembaruan (HP) atau muat ulang halaman.', 'info', 7000);
    };
    let last = 0;
    const run = async (force: boolean) => {
      const now = Date.now();
      if (!force && now - last < 3600000) return;
      last = now;
      if (!navigator.onLine) return;
      try { const r = await checkUpdate(); if (r.status === 'update') notify(r.signature); } catch { /* diam: cek berikutnya */ }
    };
    const t = setTimeout(() => { void run(true); }, 4000);
    const iv = setInterval(() => { void run(false); }, 21600000);
    const vis = () => { if (document.visibilityState === 'visible') void run(false); };
    document.addEventListener('visibilitychange', vis);
    return () => { clearTimeout(t); clearInterval(iv); document.removeEventListener('visibilitychange', vis); };
  }, []);

  // R51 #4: peringatan kuota - SEKALI per hari per perangkat, hanya jika >= 80%.
  // Penanda hari disimpan HANYA setelah angka kuota berhasil didapat (offline
  // hari ini = dicoba lagi saat aplikasi dibuka berikutnya). >= 95% = merah.
  useEffect(() => {
    if (!account) return;
    const today = new Date().toISOString().slice(0, 10);
    try { if (localStorage.getItem('sl.quota.warn.day') === today) return; } catch { /* lanjut tanpa penanda */ }
    if (!navigator.onLine) return;
    api.storage().then((s) => {
      try { localStorage.setItem('sl.quota.warn.day', today); } catch { /* penanda gagal - cek lagi nanti */ }
      const pct = s.quotaBytes > 0 ? Math.floor(((s.usedBytes + s.reservedBytes) / s.quotaBytes) * 100) : 0;
      if (pct >= 95) toast(`Kuota workspace hampir habis (${pct}% terpakai) - segera hubungi admin.`, 'err', 9000);
      else if (pct >= 80) toast(`Kuota workspace sudah ${pct}% terpakai - hubungi admin bila perlu tambahan.`, 'info', 9000);
    }).catch(() => { /* diam: dicoba lagi saat aplikasi dibuka */ });
  }, [account]);

  // Rasa aplikasi asli di PC: menu klik kanan BROWSER dimatikan di seluruh aplikasi.
  // Pengecualian: kolom isian (salin/tempel tetap jalan) dan area yang memang boleh
  // disalin (panel/modal informasi sistem). Menu aplikasi sendiri dipasang per layar.
  useEffect(() => {
    const on = (e: MouseEvent) => {
      const el = e.target instanceof HTMLElement ? e.target : null;
      if (!el) return;
      if (el.closest('input, textarea, [contenteditable], .sysinfo, .allow-ctx')) return;
      e.preventDefault();
    };
    document.addEventListener('contextmenu', on);
    return () => document.removeEventListener('contextmenu', on);
  }, []);

  const go = useCallback((screen: Screen, id?: string) => {
    depth.current += 1;
    history.pushState({ screen, id, d: depth.current }, '');
    setNav({ screen, id });
  }, []);
  const back = useCallback(() => { if (depth.current > 0) history.back(); else setNav({ screen: 'camera' }); }, []);
  const toCamera = useCallback(() => { if (depth.current > 0) history.go(-depth.current); else setNav({ screen: 'camera' }); }, []);
  useEffect(() => {
    const on = (e: PopStateEvent) => {
      const s = e.state;
      if (s?.screen) { depth.current = s.d; setNav({ screen: s.screen, id: s.id }); }
      else { depth.current = 0; setNav({ screen: 'camera' }); }
    };
    addEventListener('popstate', on);
    return () => removeEventListener('popstate', on);
  }, []);

  useEffect(() => {
    (async () => {
      try {
        const s = await api.session();
        cacheAccount(s.account);
        setWorkspaceCompression(s.account.compression); // tingkat kompresi workspace ini
        setWorkspaceVideoProfile(s.account.videoProfile); // R40: batas atas profil video dari admin
        setGate(s.gate); // R63: status gerbang perangkat ini
        setAccount(s.account); setBoot('ready');
      } catch (e) {
        if (e instanceof ApiError && e.status === 401) { setBoot('auth'); return; }
        const c = loadCachedAccount();
        if (c) { setWorkspaceCompression(c.compression); setWorkspaceVideoProfile(c.videoProfile); setAccount(c); setBoot('ready'); } else setBoot('auth');
      }
    })();
  }, []);

  useEffect(() => {
    if (boot === 'ready' && account) {
      void startSync(account.id);
      navigator.storage?.persist?.().catch(() => {});
    }
  }, [boot, account]);

  useEffect(() => { if (sync.sessionExpired && boot === 'ready') { stopSync(); clearGate(); setBoot('auth'); } }, [sync.sessionExpired, boot]);

  // R95: BAGIKAN KE APLIKASI — berkas dari galeri Android (share target) sudah
  // disimpan SW ke kotak masuk; begitu ada sesi aktif, buka Galeri — layar
  // galeri membaca kotak masuk dan mengimpornya lewat jalur impor biasa
  // (HEIC/kompresi video/review penamaan tetap berlaku; workspace = yang aktif).
  useEffect(() => {
    if (boot !== 'ready' || !account) return;
    let live = true;
    void shareInboxCount().then((n) => {
      if (live && n > 0) { toast(`${n} berkas dibagikan masuk — membuka galeri untuk diimpor…`, 'info', 4000); go('gallery'); }
    });
    return () => { live = false; };
  }, [boot, account, go]);

  // R63: gerbang perangkat —
  // (a) hitung mundur mode terbatas; habis = keluar otomatis (server 401 gate_expired sebagai garis belakang)
  useEffect(() => {
    if (!account || boot !== 'ready' || !gate || gate.pass || !gate.deadline) return;
    const iv = setInterval(() => {
      if (Date.now() > gate.deadline) {
        clearInterval(iv);
        toast('Waktu pengaturan perangkat habis — silakan masuk kembali dan lengkapi pengaturannya.', 'err', 9000);
        void logout();
      }
    }, 1000);
    return () => clearInterval(iv);
  }, [account, boot, gate]);
  // (b) app berjalan TERPASANG (standalone) tapi gerbang belum lolos -> laporkan otomatis
  //     (menutup celah: pasang PWA saat sesi terbatas masih hidup, kembali ke app terpasang)
  useEffect(() => {
    if (!account || boot !== 'ready' || !gate || gate.pass) return;
    if (getPwaState().standalone) void reportGate();
  }, [account, boot, gate]);
  // (c) gerangan BARU SAJA lolos -> antrean unggahan yang tertahan dicoba ulang
  const prevPass = useRef<boolean | null>(null);
  useEffect(() => {
    const p = gate ? gate.pass : null;
    if (p === true && prevPass.current === false) void retryAll();
    prevPass.current = p;
  }, [gate]);

  const authed = (a: Account) => {
    cacheAccount(a); setWorkspaceCompression(a.compression); setWorkspaceVideoProfile(a.videoProfile);
    setAccount(a); setSettings({ lastCode: a.code }); setBoot('ready');
    history.replaceState(null, ''); depth.current = 0; setNav({ screen: 'camera' });
  };
  const logout = async (clearLock?: boolean) => {
    if (clearLock === true) resetLockAll(); // R43: jalur "Lupa PIN?" — hapus kunci perangkat ini
    await api.logout().catch(() => {}); stopSync(); clearGate(); cacheAccount(null); setAccount(null); setBoot('auth');
  };

  // R95: GANTI WORKSPACE — sesi baru diterbitkan server (login senyap ke
  // workspace tujuan); status aplikasi menyusul seperti login biasa:
  // kompresi/gerbang/nav di-reset authed(), startSync efek berjalan ulang
  // karena account berganti. Gerbang perangkat TETAP lolos (registrasi R63
  // melekat pada device_id, bukan akun). Draf workspace lama tetap aman di
  // perangkat (IndexedDB per-account) — pengaman anti-bocor ada di uploadOne.
  const onSwitched = useCallback((a: Account, g: GateInfo) => {
    setGate(g);
    authed(a);
  }, []);

  const lockGate = boot === 'ready' && !!account && lock.locked; // R43: kunci hanya saat sesi terbuka
  const gateRestricted = boot === 'ready' && !!account && !!gate && !gate.pass; // R63: mode terbatas
  // R67: mode lanskap ringkas — perangkat sentuh yang mendatar HANYA untuk
  // memotret. Layar Kamera menyusut jadi tombol penting (lihat CameraScreen:
  // rana + Foto/Video + grid + lampu + info); SEMUA layar lain (galeri, daftar,
  // pengaturan, ulas, ruang kendali) diganti kartu "putar kembali ke tegak".
  // Navigasi bawah & sidebar ikut disembunyikan supaya yang tersisa betul-betul
  // hanya kamera; tombol "Buka Kamera" di kartu jadi pintu keluar satu-satunya.
  // PC/laptop (pointer fine) & posisi tegak: aplikasi seperti sediakala.
  const land = useTouchLandscape();
  // R71 (OPSI B): kunci lanskap jadi fungsi murni landBlockActive (orient.ts,
  // diuji di tests/orient.test.ts) — GALERI dibebaskan saat layar cukup lebar
  // (>=800px dual pane); layar lain & HP kecil lanskap tetap R67 penuh.
  const dpWide = useDualPane();
  const landBlocked = boot === 'ready' && !!account && landBlockActive(nav.screen, land, dpWide);
  let body;
  if (boot === 'loading') body = <div className="empty" style={{ margin: 'auto' }}>Memuat…</div>;
  else if (boot === 'auth' || !account) body = <AuthScreen initialCode={settings.lastCode} expired={sync.sessionExpired} onAuthed={authed} />;
  else {
    const common = { account, settings, setSettings };
    body = nav.screen === 'review' && nav.id ? <ReviewScreen account={account} id={nav.id} back={back} toCamera={toCamera} settings={settings} setSettings={setSettings} />
      : nav.screen === 'gallery' ? <GalleryScreen account={account} settings={settings} back={back} go={go} />
      : nav.screen === 'lists' ? <ListsScreen {...common} back={back} />
      : nav.screen === 'kendali' ? <ControlRoomScreen account={account} back={back} /> // R55
      : nav.screen === 'settings' ? <SettingsScreen {...common} back={back} logout={logout} onSwitched={onSwitched} />
      : <CameraScreen {...common} go={go} />;
  }
  return (
    /* R82-apk Tahap 10: `camfull` — tab Kamera jadi FULLSCREEN imersif di HP
       (sidebar, nav bawah, bar & infobar disembunyikan via CSS; lihat app.css).
       Kelas di root ini, BUKAN position:fixed di .cam — fixed rapuh terhadap
       transform kontainer animasi .scr-enter. */
    <div className={'app' + (nav.screen === 'camera' ? ' camfull' : '')}>
      {account && boot === 'ready' && !lockGate && !land && <Sidebar active={nav.screen} go={go} account={account} adminShortcut={settings.adminShortcut} />}
      {/* UI1: pindah layar tanpa jejak riwayat maju/mundur — cukup ganti state */}
      <div key={`${nav.screen}:${nav.id ?? ''}`} className="screen scr-enter">
        {/* R63: banner mode terbatas — selalu terlihat di atas layar aktif (di atas Bar,
            mendorong konten turun; tak menutupi apa pun) sampai perangkat selesai diatur */}
        {gateRestricted && gate && <GateBanner g={gate} onCheck={() => void refreshGate()} />}
        {/* R70: banner offline global — satu baris konsisten di semua layar.
            Pil "Offline" di Kamera tetap (detail sinkron/antrean); banner ini
            menjelaskan ke semua layar bahwa tidak ada data yang hilang. */}
        {boot !== 'loading' && !online && !lockGate && (
          <div className="offban" role="status" aria-live="polite">
            <span className="offban-dot" aria-hidden="true" />
            Offline — foto &amp; data aman di perangkat. Unggahan &amp; sinkron lanjut otomatis saat tersambung.
          </div>
        )}
        {/* R95: rem sinkronisasi Berhenti — banner satu baris senada offline;
            antrean aman di perangkat, lanjut otomatis begitu rem dilepas */}
        {boot === 'ready' && account && syncSpeed === 'berhenti' && !lockGate && (
          <div className="offban syncban" role="status" aria-live="polite">
            <span className="offban-dot" aria-hidden="true" />
            Sinkronisasi dijeda (hemat kuota) — foto &amp; data aman di perangkat. Buka Pengaturan → Jaringan → Rem sinkronisasi untuk melanjutkan.
          </div>
        )}
        {/* R67: lanskap sentuh — layar non-kamera diganti kartu (state layar di
            belakangnya TIDAK dibongkar; begitu diputar tegak, semuanya lanjut) */}
        {landBlocked ? <LandLockCard onCamera={toCamera} /> : (
          /* R78: Suspense — layar lazy tunggu chunk-nya; fallback ringan senada boot */
          <Suspense fallback={<div className="empty" style={{ margin: 'auto' }}>Memuat…</div>}>{body}</Suspense>
        )}
      </div>
      {/* R29: navigasi bawah 5 tombol (HP/tablet) + dialog aplikasi gaya asli.
          R67: disembunyikan saat lanskap sentuh — mode itu hanya untuk kamera. */}
      {account && boot === 'ready' && !lockGate && !land && <BottomNav active={nav.screen} go={go} account={account} logout={logout} adminShortcut={settings.adminShortcut} />}
      <DialogHost />
      <Toaster />
      {lockGate && <LockScreen onLogout={(cl) => { void logout(cl === true); }} />}
    </div>
  );
}

/** R67: kartu kunci portrait — tampil MENGGANTIKAN layar non-kamera saat
 *  perangkat sentuh diputar mendatar. Mode lanskap memang sengaja dibuat
 *  "hanya memotret" (rana + Foto/Video + grid + lampu + info di CameraScreen);
 *  semua menu lain menunggu perangkat diputar tegak kembali. Kartu ini
 *  mengambil alih seluruh layar (fixed, z di bawah toast) dan menyediakan
 *  satu pintu: tombol Buka Kamera — satu-satunya layar yang hidup saat
 *  mendatar. Layar yang tertukar TIDAK dibongkar: memutar balik HP
 *  mengembalikan posisi (folder, gulir, pilihan) seperti semula. */
function LandLockCard({ onCamera }: { onCamera: () => void }) {
  return (
    <div className="landlock" role="status" aria-live="polite">
      <span className="landlock-ic" aria-hidden="true"><Smartphone size={30} /></span>
      <h2>Putar HP ke posisi tegak</h2>
      <p>Galeri, daftar, pengaturan, dan menu lainnya hanya bisa dibuka dalam posisi tegak. Mode mendatar hanya untuk memotret.</p>
      <button className="btn primary" onClick={onCamera}>Buka Kamera</button>
      <span className="landlock-hint">Foto &amp; video yang sudah diambil aman — tidak ada yang hilang.</span>
    </div>
  );
}

/** R63: banner gerbang perangkat — mode terbatas (galeri kabur, tulis dimatikan).
 *  Menampilkan dua langkah yang belum selesai + hitung mundur sesi tamu.
 *  Teks TIDAK menyebut aturan panjang nama (aturan dirahasiakan). */
function GateBanner({ g, onCheck }: { g: GateSnap; onCheck: () => void }) {
  const [left, setLeft] = useState(() => Math.max(0, g.deadline - Date.now()));
  useEffect(() => {
    const iv = setInterval(() => setLeft(Math.max(0, g.deadline - Date.now())), 500);
    return () => clearInterval(iv);
  }, [g.deadline]);
  const mm = Math.floor(left / 60000);
  const ss = Math.floor((left % 60000) / 1000);
  const h = gateHints(g);
  return (
    <div className="gban" role="status" aria-live="polite">
      <b className="gban-t">Mode terbatas — perangkat belum selesai diatur</b>
      <ul>
        <li className={g.nameOk ? 'ok' : ''}><i aria-hidden="true">{g.nameOk ? '✓' : '•'}</i>{h.name}</li>
        <li className={g.pwaOk ? 'ok' : ''}><i aria-hidden="true">{g.pwaOk ? '✓' : '•'}</i>{h.install}</li>
      </ul>
      <div className="gban-foot">
        <span className="gban-time">Sesi tamu berakhir {left > 0 ? `dalam ${mm}:${String(ss).padStart(2, '0')}` : 'sekarang'}</span>
        <button className="btn" onClick={onCheck}>Periksa ulang</button>
      </div>
    </div>
  );
}
R95_SRC_APP_TSX_EOF
cat > src/screens/AuthScreen.tsx <<'R95_SRC_SCREENS_AUTHSCREEN_TSX_EOF'
import { useState } from 'react';
import { api, ApiError } from '../lib/api';
import { useAppName } from '../lib/branding';
import { loadDevice } from '../lib/settings'; // R42: label perangkat
import { setGate } from '../lib/devicegate'; // R63: status gerbang dari login/aktivasi
import { getPwaState } from '../lib/pwa'; // R63: laporkan app terpasang (standalone)
import { isNativeApp } from '../lib/native'; // R74: APK selalu terhitung aplikasi terpasang
import { rememberWs } from '../lib/workspaces'; // R95: daftar workspace per HP (ganti workspace tanpa keluar)
import type { Account } from '../lib/types';

const fmtCode = (c: string) => (c.length === 8 ? `${c.slice(0, 4)}-${c.slice(4)}` : c);

// R42: label perangkat utk daftar perangkat admin — nama pilihan staf
// (Pengaturan -> nama perangkat) atau label otomatis dari peramban.
function deviceLabel(): string {
  try {
    const named = loadDevice().label.trim();
    if (named) return named.slice(0, 60);
    const ua = navigator.userAgent;
    const plat = /Android/.test(ua) ? 'Android' : /iPhone|iPad|iPod/.test(ua) ? 'iOS' : /Windows/.test(ua) ? 'Windows' : /Mac/.test(ua) ? 'macOS' : /Linux/.test(ua) ? 'Linux' : 'Perangkat';
    const m = ua.match(/(Edg|CriOS|Firefox|Chrome|Safari)\/(\d+)/);
    if (!m) return plat;
    const br = m[1] === 'Edg' ? 'Edge' : m[1] === 'CriOS' ? 'Chrome iOS' : m[1];
    return `${plat} ${br} ${m[2]}`;
  } catch { return ''; }
}

export function AuthScreen({ initialCode, expired, onAuthed }: { initialCode: string; expired: boolean; onAuthed: (a: Account) => void }) {
  const appName = useAppName();
  const [mode, setMode] = useState<'login' | 'activate'>('login');
  const [code, setCode] = useState(initialCode);
  const [pin, setPin] = useState('');
  const [name, setName] = useState('');
  const [boot, setBoot] = useState('');
  const [pin2, setPin2] = useState('');
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');
  const [created, setCreated] = useState<Account | null>(null);
  const digits = (v: string) => v.replace(/\D/g, '').slice(0, 6);

  async function submit() {
    setErr('');
    if (mode === 'activate') {
      if (pin.length !== 6 || boot.length !== 6) return setErr('PIN harus 6 digit.');
      if (pin !== pin2) return setErr('Pengulangan PIN baru tidak cocok.');
      if (pin === boot) return setErr('PIN baru tidak boleh sama dengan PIN aktivasi.');
    } else if (pin.length !== 6) return setErr('PIN harus 6 digit.');
    setBusy(true);
    try {
      if (mode === 'activate') {
        const r = await api.activate({ name, bootstrapPin: boot, newPin: pin, device: deviceLabel(), deviceId: loadDevice().id, deviceName: loadDevice().label.trim(), pwaInstalled: getPwaState().standalone || isNativeApp() }); // R42: + device; R44: + deviceId; R63: + deviceName (nama pilihan staf, bisa kosong) + pwaInstalled
        setGate(r.gate); // R63: mode terbatas bila perangkat belum selesai diatur
        rememberWs(r.account.code, r.account.name); // R95: catat workspace baru di daftar perangkat ini
        setCreated(r.account);
      } else {
        const r = await api.login({ code, pin, device: deviceLabel(), deviceId: loadDevice().id, deviceName: loadDevice().label.trim(), pwaInstalled: getPwaState().standalone || isNativeApp() }); // R63: + deviceName/pwaInstalled
        setGate(r.gate); // R63: status gerbang sesi baru
        rememberWs(r.account.code, r.account.name); // R95: catat/segarkan workspace di daftar perangkat ini
        onAuthed(r.account); // R42: + device; R44: + deviceId
      }
    } catch (e) {
      const a = e as ApiError;
      setErr(a.status === 429 ? `Terlalu banyak percobaan. Coba lagi dalam ${Math.ceil((a.data?.retryAfter ?? 60) / 60)} menit.` : a.message);
    } finally { setBusy(false); }
  }

  if (created) {
    return (
      <div className="scroll"><div className="auth">
        <div className="brand"><i />{appName.toUpperCase()}</div>
        <h2>Workspace dibuat</h2>
        <p className="muted">Catat kode workspace ini. Anda memerlukannya bersama PIN setiap kali masuk di perangkat lain.</p>
        <div className="panel" style={{ textAlign: 'center', fontSize: 28, fontWeight: 800, letterSpacing: '.1em' }}>{fmtCode(created.code)}</div>
        <button className="btn primary block" onClick={() => onAuthed(created)}>Mulai memotret</button>
      </div></div>
    );
  }

  return (
    <div className="scroll"><div className="auth">
      <div className="brand"><i />{appName.toUpperCase()}</div>
      <h2 style={{ marginTop: 24 }}>{mode === 'login' ? 'Masuk' : 'Aktivasi workspace'}</h2>
      {expired && <p className="err-text">Sesi berakhir. Foto Anda tetap aman di perangkat. Masuk kembali untuk melanjutkan unggahan.</p>}
      {mode === 'login' ? (
        <>
          <div className="field"><label htmlFor="code">Kode workspace</label>
            <input id="code" className="input" value={code} autoCapitalize="characters" autoComplete="username" onChange={(e) => setCode(e.target.value.toUpperCase())} placeholder="XXXX-XXXX" /></div>
          <div className="field"><label htmlFor="pin">PIN (6 digit)</label>
            <input id="pin" className="input pin" type="password" inputMode="numeric" autoComplete="current-password" value={pin} onChange={(e) => setPin(digits(e.target.value))} onKeyDown={(e) => e.key === 'Enter' && submit()} /></div>
        </>
      ) : (
        <>
          <div className="field"><label htmlFor="n">Nama sekolah / workspace</label>
            <input id="n" className="input" value={name} onChange={(e) => setName(e.target.value)} /></div>
          <div className="field"><label htmlFor="b">PIN aktivasi</label>
            <input id="b" className="input pin" type="password" inputMode="numeric" value={boot} onChange={(e) => setBoot(digits(e.target.value))} />
            <p className="hint">PIN sementara dari administrator server. Hanya dipakai sekali untuk membuat workspace.</p></div>
          <div className="field"><label htmlFor="p1">PIN baru (6 digit)</label>
            <input id="p1" className="input pin" type="password" inputMode="numeric" autoComplete="new-password" value={pin} onChange={(e) => setPin(digits(e.target.value))} /></div>
          <div className="field"><label htmlFor="p2">Ulangi PIN baru</label>
            <input id="p2" className="input pin" type="password" inputMode="numeric" autoComplete="new-password" value={pin2} onChange={(e) => setPin2(digits(e.target.value))} /></div>
        </>
      )}
      {err && <p className="err-text" role="alert">{err}</p>}
      <button className="btn primary block" disabled={busy} onClick={submit}>{busy ? 'Memproses…' : mode === 'login' ? 'Masuk' : 'Aktifkan'}</button>
      <p style={{ textAlign: 'center' }}>
        <button className="btn" style={{ border: 0, background: 'none', color: 'var(--text-2)' }} onClick={() => { setErr(''); setPin(''); setMode(mode === 'login' ? 'activate' : 'login'); }}>
          {mode === 'login' ? 'Belum punya workspace? Aktivasi' : 'Sudah punya workspace? Masuk'}
        </button>
      </p>
    </div></div>
  );
}
R95_SRC_SCREENS_AUTHSCREEN_TSX_EOF
cat > src/screens/SettingsScreen.tsx <<'R95_SRC_SCREENS_SETTINGSSCREEN_TSX_EOF'
import { useEffect, useRef, useState, useSyncExternalStore } from 'react';
import { Download, Share2, Smartphone } from 'lucide-react';
import { formatBytes } from '../../shared/quota';
import { collectSd, type SdReport } from '../lib/sstats';
import { Bar } from '../components/Bar';
import { api, ApiError, type GateInfo, type Storage } from '../lib/api';
import { listPhotos } from '../lib/db';
import { collectCaps, probeCamera, collectSysInfo, API_LEVEL_TEXT, type CapInfo, type SysInfo } from '../lib/deviceinfo';
import { useDb, useOnline } from '../lib/hooks';
import { downloadFull, exportAllZip } from '../lib/photos';
// R34: bersih salinan lokal — hanya media tersinkron; thumbnail tetap
import { cleanLocalBulk, localCleanBytes, localCleanCandidates } from '../lib/localclean';
import { AI_MODULE_META, APP_VERSION, loadDevice, saveDeviceLabel, UI_SCALES, UI_SCALE_META, type Settings, type Theme, type UiScale } from '../lib/settings';
// R43: kunci layar per perangkat — PIN 6 digit + sidik jari WebAuthn (fallback PIN)
import { AUTO_OPTS, clearCred, disableLock, loadLock, registerCred, registerFingerprint, setLockAuto, setLockOn, setLockPin, verifyPin, webauthnSupported } from '../lib/devicelock';
// R40: profil kompresi video per perangkat (dibatasi admin workspace)
import { VIDEO_PROFILES, VIDEO_PROFILE_RANK, effectiveVideoProfile, getWorkspaceCompression, getWorkspaceVideoProfile, videoMbPerMin, videoMaxRecMs, videoProfileLabel, videoSpec } from '../lib/compression';
import { getSyncStatus, kick, retryAll, subscribeSync } from '../lib/sync';
import { toast } from '../lib/toast';
import { appConfirm } from '../components/Dialog';
// R36: ikon info — penjelasan panjang (>=2 kalimat) dipindah ke dialog info
import { InfoDot } from '../components/InfoDot';
import { getPwaState, installApp, subscribePwa } from '../lib/pwa';
import { gateHints, getGateSnap, refreshGate, reportGate, subscribeGate, type GateSnap } from '../lib/devicegate'; // R63: status gerbang perangkat
import { addWsByCode, forgetWs, listSavedWs, normWsCode, rememberWs, type SavedWs } from '../lib/workspaces'; // R95: ganti workspace tanpa keluar
import { SPEED_INFO, getSyncSpeed, setSyncSpeed, subscribeSpeed, type SyncSpeed } from '../lib/syncspeed'; // R95: rem sinkronisasi
import { isNativeApp } from '../lib/native'; // R95: pwaInstalled saat pindah workspace
import type { Account } from '../lib/types';

interface P { account: Account; settings: Settings; setSettings: (p: Partial<Settings>) => void; back: () => void; logout: () => void; onSwitched?: (a: Account, g: GateInfo) => void }
type Tab = 'camera' | 'storage' | 'network' | 'device' | 'appearance' | 'account';
const TABS: [Tab, string][] = [['camera', 'Kamera'], ['storage', 'Penyimpanan'], ['network', 'Jaringan'], ['device', 'Perangkat'], ['appearance', 'Tampilan'], ['account', 'Akun']];

function Seg<T extends string>({ value, options, onChange }: { value: T; options: [T, string][]; onChange: (v: T) => void }) {
  return <div className="seg" role="radiogroup">{options.map(([v, l]) => <button key={v} role="radio" aria-checked={value === v} className={value === v ? 'sel' : ''} onClick={() => onChange(v)}>{l}</button>)}</div>;
}

function CapRow({ ok, label, okText, badText }: { ok: boolean; label: string; okText: string; badText: string }) {
  return (
    <div className="caprow">
      <span>{label}</span>
      <span className={`chip ${ok ? 'ok' : 'warn'}`}>{ok ? `✓ ${okText}` : `— ${badText}`}</span>
    </div>
  );
}

export function SettingsScreen({ account, settings, setSettings, back, logout, onSwitched }: P) {
  const [tab, setTab] = useState<Tab>('camera');
  const online = useOnline();
  const sync = useSyncExternalStore(subscribeSync, getSyncStatus);
  const photos = useDb(() => listPhotos(account.id), [account.id], []);
  const [cloud, setCloud] = useState<Storage | null>(null);
  const [cloudErr, setCloudErr] = useState('');
  const [local, setLocal] = useState<{ usage?: number; quota?: number; persisted?: boolean | null }>({});
  const [pins, setPins] = useState({ cur: '', next: '', msg: '' });
  const [exp, setExp] = useState<string | null>(null);
  const [dev, setDev] = useState(() => loadDevice());
  const [devName, setDevName] = useState(dev.label);
  const [devBusy, setDevBusy] = useState(false); // R63: sedang melaporkan nama ke server
  const gate = useSyncExternalStore(subscribeGate, getGateSnap); // R63: status gerbang (null = belum tahu/offline)
  const [caps, setCaps] = useState<CapInfo | null>(null);
  const [camTest, setCamTest] = useState<{ running: boolean; width?: number; height?: number; torch?: boolean; facing?: string | null; error?: string }>({ running: false });
  const [sys, setSys] = useState<SysInfo | null>(null);
  const [sysBusy, setSysBusy] = useState(false);
  const [dlAll, setDlAll] = useState<string | null>(null);
  const pwa = useSyncExternalStore(subscribePwa, getPwaState);
  // R95: rem sinkronisasi (reaktif) + daftar workspace tersimpan di HP ini
  const speed = useSyncExternalStore(subscribeSpeed, getSyncSpeed);
  const [wsList, setWsList] = useState<SavedWs[]>(listSavedWs);
  const [wsAdd, setWsAdd] = useState('');
  const [wsPick, setWsPick] = useState<SavedWs | null>(null);
  const [wsPin, setWsPin] = useState('');
  const [wsBusy, setWsBusy] = useState(false);
  const [wsErr, setWsErr] = useState('');
  // R29: unduh massal dikunci dua langkah — tak mungkin tersentuh tanpa sengaja.
  const [dlArmed, setDlArmed] = useState(false);
  // R33: dasbor penyimpanan — dihitung saat diminta saja, murni membaca.
  const [sd, setSd] = useState<SdReport | null>(null);
  const [sdBusy, setSdBusy] = useState(false);
  const [sdErr, setSdErr] = useState('');

  // R34: bersih salinan lokal — massal dgn progres + Hentikan (per foto: panel Detail di galeri)
  const [cl, setCl] = useState<{ done: number; total: number; freed: number } | null>(null);
  const clStop = useRef(false);
  const clCand = localCleanCandidates(photos);
  const clBytes = localCleanBytes(clCand);

  useEffect(() => {
    api.storage().then((s) => { setCloud(s); setCloudErr(''); }).catch((e: ApiError) => setCloudErr(e.status === 0 ? 'Offline — angka kuota cloud tidak tersedia.' : e.message));
    (async () => {
      const est = await navigator.storage?.estimate?.();
      const persisted = (await navigator.storage?.persisted?.()) ?? null;
      setLocal({ usage: est?.usage, quota: est?.quota, persisted });
    })();
  }, [sync.lastSyncAt, tab]);

  useEffect(() => { if (tab === 'device' && !caps) void collectCaps().then(setCaps).catch(() => setCaps(null)); }, [tab, caps]);

  const count = (...s: string[]) => photos.filter((p) => s.includes(p.state)).length;
  const queue = count('ready_to_upload', 'uploading', 'upload_failed', 'quota_blocked');
  const pct = cloud ? Math.min(100, ((cloud.usedBytes + cloud.reservedBytes) / cloud.quotaBytes) * 100) : 0;
  const digits = (v: string) => v.replace(/\D/g, '').slice(0, 6);
  const total = photos.filter((p) => p.state !== 'delete_pending').length;
  const syncedCount = photos.filter((p) => p.state === 'synced').length;
  const cloudPct = total ? Math.round((syncedCount / total) * 100) : 0;
  const upPct = sync.upload && sync.upload.total > 0 ? Math.min(100, Math.floor((sync.upload.loaded / sync.upload.total) * 100)) : 0;

  async function collectSys() {
    setSysBusy(true);
    try { setSys(await collectSysInfo()); }
    catch { toast('Tidak dapat mengumpulkan informasi perangkat', 'err'); }
    finally { setSysBusy(false); }
  }

  // R95: label perangkat utk login senyap saat pindah workspace (sama dengan
  // AuthScreen — nama pilihan staf bila ada, kalau tidak label otomatis UA).
  function wsDeviceLabel(): string {
    try {
      const named = loadDevice().label.trim();
      if (named) return named.slice(0, 60);
      const ua = navigator.userAgent;
      const plat = /Android/.test(ua) ? 'Android' : /iPhone|iPad|iPod/.test(ua) ? 'iOS' : /Windows/.test(ua) ? 'Windows' : /Mac/.test(ua) ? 'macOS' : /Linux/.test(ua) ? 'Linux' : 'Perangkat';
      const m = ua.match(/(Edg|CriOS|Firefox|Chrome|Safari)\/(\d+)/);
      if (!m) return plat;
      const br = m[1] === 'Edg' ? 'Edge' : m[1] === 'CriOS' ? 'Chrome iOS' : m[1];
      return `${plat} ${br} ${m[2]}`;
    } catch { return ''; }
  }

  // R95: pindah workspace — login senyap ke workspace tujuan (PIN tujuan
  // ditanya sekali), lalu status aplikasi menyusul via onSwitched (App.tsx).
  async function doSwitchWs() {
    if (!wsPick || wsBusy) return;
    if (wsPin.length !== 6) { setWsErr('PIN workspace tujuan harus 6 digit.'); return; }
    setWsBusy(true); setWsErr('');
    try {
      const r = await api.login({ code: wsPick.code, pin: wsPin, device: wsDeviceLabel(), deviceId: loadDevice().id, deviceName: loadDevice().label.trim(), pwaInstalled: getPwaState().standalone || isNativeApp() });
      rememberWs(r.account.code, r.account.name);
      setWsPick(null); setWsPin('');
      toast(`Sekarang bekerja di workspace ${r.account.name}.`, 'ok', 4000);
      onSwitched?.(r.account, r.gate);
    } catch (e: any) {
      const a = e as ApiError;
      setWsErr(a.status === 429 ? `Terlalu banyak percobaan. Coba lagi dalam ${Math.ceil((a.data?.retryAfter ?? 60) / 60)} menit.` : a.message);
    } finally { setWsBusy(false); }
  }
  async function testCamera() {
    setCamTest({ running: true });
    try { setCamTest({ running: false, ...(await probeCamera('environment')) }); }
    catch (e: any) { setCamTest({ running: false, error: e?.message || 'Kamera tidak dapat dibuka. Periksa izin kamera di browser.' }); }
  }

  async function downloadAllCloud() {
    if (dlAll !== null) return;
    const list = photos.filter((p) => p.state === 'synced' && p.loc === 'none' && !p.metaDirty);
    if (!list.length) { toast('Tidak ada foto cloud yang belum tersimpan di perangkat ini.', 'info'); return; }
    const totalBytes = list.reduce((s, p) => s + p.size, 0);
    // R29: konfirmasi serius — unduhan massal bisa SANGAT besar (kuota & ruang).
    if (!(await appConfirm(
      `Unduh ${list.length} foto (${formatBytes(totalBytes)}) ke penyimpanan perangkat ini?\n\n` +
      'Dilakukan SATU PER SATU dan butuh waktu lama — biarkan aplikasi tetap terbuka sampai selesai. ' +
      'Pastikan terhubung Wi-Fi dan ruang perangkat cukup.',
      { title: 'Unduh massal — perhatikan kuota', danger: true, okLabel: 'Ya, unduh semua' },
    ))) return;
    setDlAll('0/' + list.length);
    let ok = 0, fail = 0;
    for (let i = 0; i < list.length; i++) {
      try { await downloadFull(list[i]); ok++; } catch { fail++; }
      setDlAll(`${ok + fail}/${list.length}`);
      if ((i + 1) % 10 === 0) await new Promise((r) => setTimeout(r, 300));
    }
    toast(`${ok} foto tersimpan di perangkat${fail ? `, ${fail} gagal (cek koneksi lalu ulangi)` : ''}`, fail ? 'err' : 'ok', 5000);
    setDlAll(null);
  }

  // R33: hitung rincian penyimpanan (murni baca — tak mengubah apa pun).
  async function runSd() {
    if (sdBusy) return;
    setSdBusy(true);
    setSdErr('');
    try { setSd(await collectSd(photos)); }
    catch { setSdErr('Tidak dapat menghitung rincian. Coba lagi.'); }
    finally { setSdBusy(false); }
  }

  return (
    <div className="screen">
      <Bar title="Pengaturan" onBack={back} />
      <div className="tabs">{TABS.map(([k, l]) => <button key={k} className={tab === k ? 'sel' : ''} onClick={() => setTab(k)}>{l}</button>)}</div>
      <div className="scroll">
        {tab === 'camera' && (<>
          <div className="panel"><b>Identitas perangkat ini</b>
            <p className="hint">Tercatat pada metadata setiap foto (siapa/HP mana yang memotret) untuk keperluan administratif dan penyaringan.</p>
            <div className="row" style={{ marginTop: 8 }}>
              <input className="input" style={{ flex: 1 }} value={devName} onChange={(e) => setDevName(e.target.value)} placeholder="cth: HP Ustaz Ahmad — SMP" />
              <button className="btn primary" disabled={devBusy} onClick={async () => {
                // R63: simpan lokal + LAPORKAN ke server (nama ikut status gerbang);
                // pesan sukses mengikuti hasil gerbang, tetap tanpa membocorkan aturan.
                setDevBusy(true);
                try {
                  setDev(saveDeviceLabel(devName));
                  const g = await reportGate();
                  if (g) toast(g.pass ? 'Nama perangkat disimpan — perangkat siap dipakai penuh.' : 'Nama perangkat disimpan.', 'ok');
                  else toast('Nama perangkat disimpan (offline — status diperbarui saat online).', 'ok');
                } finally { setDevBusy(false); }
              }}>{devBusy ? 'Menyimpan…' : 'Simpan'}</button>
            </div>
            {/* R63: status gerbang — mode terbatas utk perangkat baru yang belum selesai diatur */}
            {gate && !gate.pass && (
              <div className="panel gpanel">
                <b>Status perangkat: mode terbatas</b>
                <p className="hint">{gateHints(gate).name}</p>
                <p className="hint">{gateHints(gate).install}</p>
                <p className="hint">Sampai selesai: galeri hanya tampilan kabur dan unggah/ubah/hapus dimatikan.</p>
                <button className="btn" onClick={() => { void refreshGate(); toast('Status perangkat diperiksa ulang.', 'info', 3000); }}>Periksa ulang status</button>
              </div>
            )}
            {gate?.state === 'legacy' && <p className="hint">Perangkat ini terdaftar sebelum aturan baru — akses penuh tanpa pemeriksaan tambahan.</p>}
            <p className="hint">ID perangkat: {dev.id.slice(0, 13)}… — beri nama sekarang agar foto lama tidak ikut berubah nama perangkatnya.</p>
          </div>
          <div className="field"><label>Kamera default<InfoDot title="Perilaku kamera" text={'Zoom (cubit layar) dan fokus (ketuk layar) muncul otomatis hanya bila perangkat mendukung. Gaya grid, timer, dan rasio foto kini diatur dari panel PRO di layar kamera. Video direkam sebagai MP4 bila didukung (diputar di iPhone) — WebM untuk perangkat lama. Aplikasi web tidak dapat mengatur ISO, rana, atau diafragma.'} /></label>
            <Seg value={settings.facing} options={[['environment', 'Belakang'], ['user', 'Depan']]} onChange={(facing) => setSettings({ facing })} /></div>
          <div className="panel">
            <b>Kompresi video (per perangkat ini)<InfoDot title="Kompresi video per perangkat" text={'Profil kompresi video untuk perangkat ini: A seimbang (rekomendasi — kualitas naik 2× pada ukuran berkas sama), B kualitas (berkas lebih besar), C hemat kuota (berkas lebih kecil). Berlaku untuk rekaman kamera, kompresi video impor, dan potong video. Admin workspace menetapkan BATAS ATAS — pilihan di sini tidak boleh melebihi batas itu. Batas durasi rekam menyesuaikan otomatis agar hasil selalu lolos batas unggah 80 MB.'} /></b>
            <div className="seg" role="radiogroup" aria-label="Profil kompresi video perangkat ini" style={{ marginTop: 8 }}>
              {VIDEO_PROFILES.map((p) => {
                const eff = effectiveVideoProfile();
                const blocked = VIDEO_PROFILE_RANK[p] > VIDEO_PROFILE_RANK[getWorkspaceVideoProfile()];
                return (
                  <button key={p} role="radio" aria-checked={eff === p} disabled={blocked}
                    className={eff === p ? 'sel' : ''}
                    onClick={() => { if (!blocked) setSettings({ videoProfile: p }); }}>
                    {p.toUpperCase()}{blocked ? ' (kunci admin)' : ''}
                  </button>
                );
              })}
            </div>
            <p className="hint" style={{ marginTop: 8 }}>
              Profil aktif: <b>{videoProfileLabel(effectiveVideoProfile())}</b> · batas admin workspace: <b>{videoProfileLabel(getWorkspaceVideoProfile())}</b> · tingkat workspace: <b>{getWorkspaceCompression()}</b>.<br />
              Estimasi hasil video di perangkat ini: ±{videoMbPerMin(videoSpec()).toFixed(1)} MB/menit; rekaman berhenti otomatis maks {Math.floor(videoMaxRecMs() / 60000)} menit {Math.round((videoMaxRecMs() % 60000) / 1000)} detik.
            </p>
            <p className="hint">Saklar berlaku HANYA untuk perangkat ini. Pilihan di atas batas admin dikunci otomatis. Perkiraan berkas mengikuti tingkat kompresi workspace yang diatur admin (Asli/Rendah/Sedang/Tinggi/Ekstrem).</p>
          </div>
          {/* R52: format foto hemat WebP — pilihan per perangkat, default mati */}
          <div className="panel">
            <b>Format foto hemat — WebP (per perangkat ini)<InfoDot title="Format foto hemat (WebP)" text={'Bila aktif, foto baru yang dikompres di perangkat ini disimpan sebagai WebP: ±12-30% lebih kecil dari JPEG pada kualitas setara (di tingkat Ekstrem bisa jauh lebih kecil lagi). Server dan galeri kami mendukung WebP penuh, WhatsApp juga bisa membukanya. Foto LAMA tidak diubah — hanya foto baru setelah saklar ini aktif. Bila hasil kurang cocok untuk percetakan/toko foto, matikan saja: foto berikutnya kembali JPEG.'} /></b>
            <label className="row" style={{ marginTop: 8, gap: 8, alignItems: 'center', cursor: 'pointer' }}>
              <input type="checkbox" checked={settings.photoWebp} onChange={(e) => setSettings({ photoWebp: e.target.checked })} aria-label="Aktifkan format foto hemat WebP" />
              <span>Simpan foto baru sebagai WebP (±12-30% lebih kecil)</span>
            </label>
            <p className="hint" style={{ marginTop: 8 }}>
              Berlaku hanya untuk perangkat ini, mengikuti tingkat kompresi workspace: <b>{getWorkspaceCompression()}</b>.
              Transparan PNG tetap terjaga pada WebP; kualitas foto tetap diatur tingkat kompresi admin.
            </p>
          </div>
        </>)}

        {tab === 'storage' && (<>
          <div className="panel">
            <b>Cloud (kuota workspace)</b>
            {cloud ? (<>
              <div className="meter"><div style={{ width: `${pct}%` }} /></div>
              <div className="kv"><span>Terpakai</span><b>{formatBytes(cloud.usedBytes)}</b></div>
              <div className="kv"><span>Direservasi (upload berjalan)</span><b>{formatBytes(cloud.reservedBytes)}</b></div>
              <div className="kv"><span>Tersedia</span><b>{formatBytes(cloud.availableBytes)}</b></div>
              <div className="kv"><span>Total kuota</span><b>{formatBytes(cloud.quotaBytes)}</b></div>
              {pct >= 90 && <p className="err-text">Kuota hampir/sudah penuh. Hapus foto cloud yang tidak diperlukan.</p>}
            </>) : <p className="muted">{cloudErr || 'Memuat…'}</p>}
          </div>
          <div className="panel">
            <b>Perangkat ini<InfoDot title="Penyimpanan perangkat ini" text={'Ini penyimpanan browser, bukan galeri Android, dan dapat dihapus browser/OS. Gunakan Ekspor untuk salinan permanen.'} /></b>
            <div className="kv"><span>Foto tersimpan di perangkat ini</span><b>{photos.filter((p) => p.state !== 'delete_pending' && p.loc !== 'none').length}</b></div>
            <div className="kv"><span>Foto hanya di cloud (belum diunduh)</span><b>{photos.filter((p) => p.state !== 'delete_pending' && p.loc === 'none').length}</b></div>
            <div className="kv"><span>Antrean unggah</span><b>{queue}</b></div>
            <div className="kv"><span>Ruang browser terpakai</span><b>{local.usage != null ? formatBytes(local.usage) : 'tidak diketahui'}</b></div>
            <div className="kv"><span>Perkiraan batas browser</span><b>{local.quota != null ? formatBytes(local.quota) : 'tidak diketahui'}</b></div>
            <div className="kv"><span>Penyimpanan persisten</span><b>{local.persisted == null ? 'tidak didukung' : local.persisted ? 'Ya' : 'Belum'}</b></div>
            {local.persisted === false && <button className="btn block" style={{ marginTop: 8 }} onClick={async () => { const ok = await navigator.storage.persist(); setLocal({ ...local, persisted: ok }); toast(ok ? 'Penyimpanan persisten aktif' : 'Browser belum memberi izin persisten', ok ? 'ok' : 'info'); }}>Minta penyimpanan persisten</button>}
          </div>
          <div className="panel">
          <b>Rincian penyimpanan (dasbor R33)<InfoDot title="Rincian penyimpanan" text={'Ke mana ruang perangkat ini dipakai: foto penuh, thumbnail, mesin AI, korpus teks, indeks. MURNI MENGHITUNG — tidak mengubah/menghapus apa pun. Angka perkiraan (±); cache HTTP (mis. mesin OCR) memang tak terpetakan browser mana pun.'} /></b>
          {!sd && !sdBusy && sdErr === '' && <button className="btn block" onClick={() => void runSd()}>Hitung rincian penyimpanan</button>}
          {sdBusy && <p className="muted">Menghitung… (menelusuri penyimpanan — bisa beberapa detik)</p>}
          {sdErr && !sdBusy && <p className="err-text">{sdErr}</p>}
          {sd && !sdBusy && (<>
            <div className="sd-list">
              {sd.buckets.map((b) => (
                <div key={b.key} className="sd-row">
                  <span className="sd-l">{b.label}</span>
                  <span className="sd-n">{b.n}×</span>
                  <b className="sd-b">{formatBytes(b.bytes)}</b>
                  <div className="sd-bar"><i style={{ width: `${sd.mapped ? Math.max(1, Math.round((b.bytes / sd.mapped) * 100)) : 0}%` }} /></div>
                </div>
              ))}
            </div>
            <div className="kv"><span>Terpetakan (jumlah rincian di atas)</span><b>{formatBytes(sd.mapped)}</b></div>
            <div className="kv"><span>Terpakai menurut browser</span><b>{sd.est.usage != null ? formatBytes(sd.est.usage) : 'tidak diketahui'}</b></div>
            <div className="kv"><span>Tak terpetakan (cache HTTP, indeks internal)</span><b>{formatBytes(sd.other)}</b></div>
            {sd.est.usage != null && sd.other > sd.est.usage * 0.5 && (
              <p className="err-text">Porsi tak terpetakan besar — biasanya cache HTTP (mesin OCR tesseract, unduhan sementara). Akan terpakai ulang sendiri; aman diabaikan.</p>
            )}
            <p className="fs-section">Cloud (komposisi data foto)</p>
            <div className="kv"><span>Tersinkron di cloud</span><b>{sd.cloud.synced.n} foto · {formatBytes(sd.cloud.synced.bytes)}</b></div>
            <div className="kv"><span>Menunggu/gagal unggah</span><b>{sd.cloud.pending.n} foto · {formatBytes(sd.cloud.pending.bytes)}</b></div>
            <div className="kv"><span>Menunggu penghapusan</span><b>{sd.cloud.deletePending}</b></div>
            <div className="kv"><span>Hanya di cloud (belum diunduh)</span><b>{sd.cloud.cloudOnly}</b></div>
            <div className="kv"><span>Salinan di perangkat ini</span><b>{sd.cloud.localCopy.n} foto · {formatBytes(sd.cloud.localCopy.bytes)}</b></div>
            <p className="hint">Menghapus salinan lokal (tombol di bawah) membebaskan ±{formatBytes(sd.cloud.localCopy.bytes)} — foto tetap aman di cloud dan bisa diunduh lagi. Mesin AI terunduh hanya saat fiturnya pertama dipakai.</p>
            <button className="btn block" onClick={() => void runSd()}>Hitung ulang</button>
          </>)}
        </div>
        <div className="panel">
          <b>Modul AI (per perangkat ini)</b>
          <p className="hint">Semua AI di aplikasi ini bekerja DI PERANGKAT — teks nama/kelas/catatan tidak diunggah. Matikan modul yang tidak dipakai: tombol &amp; panelnya hilang dari galeri dan mesinnya tidak diunduh ke perangkat ini. Mesin yang dulu sudah terunduh tetap tersimpan (lihat Rincian penyimpanan di atas) dan langsung terpakai lagi begitu modul dinyalakan.</p>
          <div className="ai-list">
            {AI_MODULE_META.map((m) => (
              <label key={m.key} className="ai-row">
                <span className="ai-txt"><b>{m.label}</b><span className="ai-desc">{m.desc}</span></span>
                <input type="checkbox" checked={settings.ai[m.key]} onChange={(e) => setSettings({ ai: { ...settings.ai, [m.key]: e.target.checked } })} aria-label={`Aktifkan ${m.label}`} />
              </label>
            ))}
          </div>
          <p className="hint">Saklar berlaku HANYA untuk perangkat ini (tidak ikut workspace). Mematikan modul TIDAK menghapus data yang sudah dibuat — label, indeks teks, tanda kembar, dan salinan hasil AI tetap tampil di galeri.</p>
        </div>
        <div className="row wrap">
            <button className="btn" onClick={retryAll}>Coba ulang upload</button>
            <button className="btn" disabled={exp !== null} onClick={async () => {
              setExp('0');
              try {
                const r = await exportAllZip(account.id, (d, t) => setExp(`${d}/${t}`));
                toast(r.failed ? `${r.ok} foto masuk ZIP, ${r.failed} gagal (cek koneksi lalu ulangi)` : `${r.ok} foto diekspor sebagai ZIP + daftar CSV`, r.failed ? 'err' : 'ok', 5000);
              } catch { toast('Ekspor gagal. Coba lagi.', 'err'); } finally { setExp(null); }
            }}>{exp !== null ? `Menyiapkan ZIP… ${exp}` : 'Ekspor semua (ZIP + CSV)'}</button>
            <button className="btn" disabled={exp !== null} onClick={async () => {
              setExp('0');
              try {
                const r = await exportAllZip(account.id, (d, t) => setExp(`${d}/${t}`), { deliver: 'share' });
                if (r.share === 'shared') toast(`${r.ok} foto dibagikan sebagai ZIP`, 'ok', 5000);
                else if (r.share === 'cancelled') toast('Berbagi dibatalkan.', 'info');
                else if (r.share === 'unsupported') toast('Perangkat ini tidak mendukung berbagi berkas — ZIP diunduh sebagai cadangan.', 'info', 5000);
                else toast('Berbagi gagal — ZIP diunduh sebagai cadangan.', 'info', 5000);
              } catch { toast('Gagal. Coba lagi.', 'err'); } finally { setExp(null); }
            }}><Share2 size={16} />{exp !== null ? `Menyiapkan… ${exp}` : 'Bagikan semua (ZIP → WhatsApp)'}</button>
            {cl ? (
              <button className="btn danger" onClick={() => { clStop.current = true; }}>Hentikan pembersihan</button>
            ) : (
              <button className="btn danger" disabled={clCand.length === 0} onClick={async () => {
                if (!(await appConfirm(`Hapus ${clCand.length} salinan media dari perangkat ini (±${formatBytes(clBytes)})? Semuanya tetap aman di cloud dan galeri tetap menampilkan semuanya — bisa disimpan lagi kapan saja. Thumbnail kecil tetap tersimpan supaya galeri tetap cepat.`, { title: 'Bersihkan salinan lokal', danger: true, okLabel: 'Hapus salinan' }))) return;
                clStop.current = false;
                setCl({ done: 0, total: clCand.length, freed: 0 });
                try {
                  const r = await cleanLocalBulk(account.id, (pr) => setCl({ ...pr }), () => clStop.current);
                  toast(r.stopped
                    ? `Dihentikan — ${r.cleaned} salinan dihapus (±${formatBytes(r.freed)} terbebaskan)`
                    : `${r.cleaned} salinan lokal dihapus (±${formatBytes(r.freed)} terbebaskan)`, 'ok', 5000);
                } catch { toast('Gagal membersihkan salinan lokal. Coba lagi.', 'err'); }
                finally { setCl(null); }
              }}>Bersihkan salinan tersinkron{clCand.length > 0 ? ` (${clCand.length} · ±${formatBytes(clBytes)})` : ' (tidak ada)'}</button>
            )}
            {cl && <p className="hint" style={{ flexBasis: '100%' }}>Membersihkan salinan lokal… {cl.done}/{cl.total} (±{formatBytes(cl.freed)} terbebaskan) — aman dihentikan kapan saja; yang sudah bersih tetap bersih.</p>}
          </div>
          <div className="panel">
            <b>Unduh massal ke perangkat — hati-hati</b>
            <p className="hint">Mengunduh SEMUA foto yang ada di cloud tetapi belum tersimpan di perangkat ini, satu per satu. Bisa mencapai puluhan GB dan menghabiskan kuota internet — hanya untuk perangkat penyimpanan cadangan.</p>
            {!dlArmed ? (
              <button className="btn block" disabled={dlAll !== null || !online} onClick={() => setDlArmed(true)}>Tampilkan opsi unduh massal</button>
            ) : dlAll !== null ? (
              <button className="btn danger block" disabled><Download size={16} />Mengunduh… {dlAll}</button>
            ) : (
              <button className="btn danger block" disabled={!online} onClick={downloadAllCloud}>
                <Download size={16} />Unduh semua foto cloud sekarang
              </button>
            )}
          </div>
        </>)}

        {tab === 'network' && (<div className="panel">
          <div className="kv"><span>Koneksi</span><b style={{ color: online ? 'var(--ok)' : 'var(--warn)' }}>{online ? 'Online' : 'Offline'}</b></div>
          <div className="kv"><span>Sesi cloud</span><b>{sync.sessionExpired ? 'Berakhir' : 'Aktif'}</b></div>
          <div className="kv"><span>Sinkronisasi</span><b>{sync.running ? 'Berjalan' : 'Idle'}</b></div>
          <div className="kv"><span>Sinkron terakhir</span><b>{sync.lastSyncAt ? new Date(sync.lastSyncAt).toLocaleTimeString('id-ID') : '—'}</b></div>
          <div className="kv"><span>Foto di cloud</span><b>{syncedCount} dari {total}{total ? ` (${cloudPct}%)` : ''}</b></div>
          {total > 0 && <div className="meter"><div style={{ width: `${cloudPct}%` }} /></div>}
          <div className="kv"><span>Upload tertunda</span><b>{queue}</b></div>
          {sync.upload && (
            <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
              <b>Mengunggah: {sync.upload.filename}</b>
              <div className="meter"><div style={{ width: `${upPct}%` }} /></div>
              <p className="hint">{formatBytes(sync.upload.loaded)} dari {formatBytes(sync.upload.total)}</p>
            </div>
          )}
          {sync.lastError && <p className="err-text">{sync.lastError}</p>}
          {photos.filter((p) => p.lastError && p.state !== 'synced').slice(0, 3).map((p) => <p key={p.id} className="hint">{p.filename || 'Draft'}: {p.lastError}</p>)}
          <button className="btn block" style={{ marginTop: 8 }} onClick={() => { retryAll(); kick(); }}>Sinkronkan sekarang</button>
          <p className="hint">Unggah berjalan saat aplikasi terbuka. Jika aplikasi ditutup, antrean tersimpan dan dilanjutkan saat dibuka lagi.</p>
          {/* R95: REM SINKRONISASI — permintaan staf: stop/perlambat sinkron meski
              online (kuota tipis). Berhenti = nol trafik; antrean aman & lanjut otomatis. */}
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b>Rem sinkronisasi (hemat kuota)<InfoDot title="Rem sinkronisasi" text={'Penuh: perilaku biasa. Sedang: unggahan dibatasi ±96 KB/s — HP tetap lancar dipakai sambil menunggu. Lambat: ±24 KB/s, paling hemat kuota untuk sinyal/kuota tipis. Berhenti: SEMUA unggahan dan tarik data ditahan sampai rem dilepas — foto dan antrean tetap aman di perangkat, tidak ada yang hilang. Pengaturan ini hanya untuk perangkat ini dan langsung berlaku.'} /></b>
            <div className="seg" role="radiogroup" aria-label="Rem sinkronisasi" style={{ marginTop: 8 }}>
              {(Object.keys(SPEED_INFO) as SyncSpeed[]).map((k) => (
                <button key={k} role="radio" aria-checked={speed === k} className={speed === k ? 'sel' : ''}
                  onClick={() => { setSyncSpeed(k); toast(`Rem sinkronisasi: ${SPEED_INFO[k].label}.`, 'info', 3000); }}>{SPEED_INFO[k].label}</button>
              ))}
            </div>
            <p className="hint" style={{ marginTop: 8 }}>{SPEED_INFO[speed].desc}</p>
            {speed === 'berhenti' && queue > 0 && <p className="hint" style={{ color: 'var(--warn)' }}>Antrean {queue} item ditahan — aman di perangkat, lanjut otomatis begitu rem dilepas.</p>}
          </div>
        </div>)}

        {tab === 'device' && (<>
          <div className="panel">
            <b>Kemampuan perangkat ini</b>
            {caps ? (<>
              <CapRow ok={caps.secure} label="HTTPS (diperlukan kamera)" okText="Aktif" badText="Tidak aktif — kamera tak bisa dipakai" />
              <CapRow ok={caps.swActive} label="Mode offline (service worker)" okText="Siap" badText="Belum — buka ulang aplikasi sekali" />
              <CapRow ok={caps.standalone} label="Terpasang di layar utama (PWA)" okText="Sudah" badText="Belum — menu ⋮ → Instal aplikasi" />
              <CapRow ok={caps.opfs} label="Penyimpanan cepat (OPFS)" okText="Didukung" badText="Tidak — memakai cadangan lebih lambat" />
              <CapRow ok={caps.persisted === true} label="Penyimpanan persisten" okText="Aktif" badText={caps.persisted === false ? 'Belum — bisa diminta di tab Penyimpanan' : 'Tidak diketahui'} />
              {caps.usage != null && caps.quota != null && (
                <div className="kv"><span>Ruang browser</span><b>{formatBytes(caps.usage)} / {formatBytes(caps.quota)}</b></div>
              )}
            </>) : <p className="muted">Memeriksa…</p>}
          </div>
          <div className="panel sysinfo">
            <b>Informasi sistem (untuk laporan kendala)<InfoDot title="Informasi sistem" text={'Tekan tombol, lalu tahan & salin hasilnya saat melapor kendala. Uji kamera meminta izin sebentar. Hanya data nyata — chipset & RAM pasti memang tidak dibocorkan browser mana pun (demi keamanan); aplikasi tidak mengarang data.'} /></b>
            <button className="btn block" disabled={sysBusy} onClick={collectSys}>{sysBusy ? 'Mengumpulkan…' : 'Kumpulkan informasi perangkat'}</button>
            {sys && (<>
              <div className="kv"><span>Platform</span><b>{sys.osVersion || sys.platform}</b></div>
              <div className="kv"><span>Peramban</span><b>{sys.browser}</b></div>
              <div className="kv"><span>Merek &amp; model</span><b>{sys.model}</b></div>
              <div className="kv"><span>Arsitektur CPU</span><b>{sys.architecture}</b></div>
              <div className="kv"><span>Chipset</span><b>tidak dapat dibaca dari browser</b></div>
              <div className="kv"><span>Inti CPU (logis)</span><b>{sys.cpuCores ?? 'tidak diketahui'}</b></div>
              <div className="kv"><span>RAM fisik</span><b>{sys.ramGB ? `±${sys.ramGB} GB (perkiraan, dibulatkan browser)` : 'tidak dibocorkan browser'}</b></div>
              <div className="kv"><span>Layar</span><b>{sys.screenLogical} logis · {sys.screenPhysical} fisik · {sys.dpr}×</b></div>
              <div className="kv"><span>Kedalaman kemampuan</span><b>{API_LEVEL_TEXT[sys.apiLevel]}</b></div>
              <p className="fs-section">Kamera</p>
              {sys.cameras.map((c, i) => (
                <div key={i} className="panel" style={{ marginBottom: 8 }}>
                  <b>{c.label}{c.error ? ` — ${c.error}` : ''}</b>
                  {!c.error && (<>
                    <div className="kv"><span>Resolusi dilaporkan</span><b>{c.resolution}</b></div>
                    <div className="kv"><span>Lampu (torch)</span><b>{c.torch ? 'didukung' : 'tidak didukung'}</b></div>
                    <div className="kv"><span>Zoom</span><b>{c.zoom}</b></div>
                    <div className="kv"><span>Fokus</span><b>{c.focus}</b></div>
                    <div className="kv"><span>Frame rate</span><b>{c.fps}</b></div>
                  </>)}
                </div>
              ))}
            </>)}
            <details className="cmp-details">
              <summary>Browser vs aplikasi kamera asli (mengapa fitur bergantung HP)</summary>
              <div style={{ overflowX: 'auto' }}>
                <table className="tbl">
                  <thead><tr><th>Kemampuan</th><th>Aplikasi ini (web)</th><th>Aplikasi asli Android</th></tr></thead>
                  <tbody>
                    <tr><td>Pratinjau kamera langsung</td><td>Bisa</td><td>Bisa</td></tr>
                    <tr><td>Ganti kamera depan/belakang</td><td>Bisa</td><td>Bisa</td></tr>
                    <tr><td>Minta resolusi tinggi</td><td>Bergantung perangkat &amp; browser</td><td>Kontrol lebih rinci</td></tr>
                    <tr><td>Foto resolusi tinggi</td><td>Bisa (ImageCapture)</td><td>Bisa</td></tr>
                    <tr><td>Lampu (torch)</td><td>Perangkat yang mendukung</td><td>Kontrol lebih lengkap</td></tr>
                    <tr><td>Zoom</td><td>Bila API mendukung</td><td>Langsung</td></tr>
                    <tr><td>Autofokus</td><td>Ditangani sistem</td><td>Bisa dikontrol mendalam</td></tr>
                    <tr><td>ISO &amp; kecepatan rana manual</td><td>Tidak tersedia</td><td>Kamera yang mendukung</td></tr>
                    <tr><td>White balance &amp; fokus manual</td><td>Sangat terbatas</td><td>Bila didukung</td></tr>
                    <tr><td>RAW/DNG</td><td>Tidak dapat diandalkan</td><td>Perangkat yang mendukung</td></tr>
                    <tr><td>HDR / mode khusus vendor</td><td>Tidak dijamin</td><td>Bergantung vendor</td></tr>
                  </tbody>
                </table>
              </div>
              <p className="hint">Karena itu tombol seperti lampu/zoom hanya muncul di sebagian HP — aplikasi tidak pernah memunculkan tombol palsu.</p>
            </details>
          </div>
          <div className="panel">
            <b>Uji kamera</b>
            <p className="hint">Menyalakan kamera sebentar untuk membaca kemampuan aslinya (resolusi &amp; lampu), lalu langsung dimatikan.</p>
            <button className="btn block" disabled={camTest.running} onClick={testCamera}>{camTest.running ? 'Menguji…' : 'Uji kamera sekarang'}</button>
            {camTest.error && <p className="err-text">{camTest.error}</p>}
            {!!camTest.width && (<>
              <div className="kv"><span>Resolusi dilaporkan kamera</span><b>{camTest.width}×{camTest.height}</b></div>
              <div className="kv"><span>Lampu (torch)</span><b>{camTest.torch ? 'Didukung' : 'Tidak didukung'}</b></div>
              <div className="kv"><span>Kamera</span><b>{camTest.facing === 'user' ? 'depan' : camTest.facing === 'environment' ? 'belakang' : 'tidak dilaporkan'}</b></div>
            </>)}
          </div>
          <LockPanel />
          <div className="panel">
            <b>Informasi aplikasi</b>
            <div className="kv"><span>Versi aplikasi</span><b>{APP_VERSION}</b></div>
            <div className="kv"><span>Nama perangkat</span><b>{dev.label || '(belum diberi nama)'}</b></div>
            <p className="hint">Saat melapor kendala ke pengelola, cukup kirim tangkapan layar halaman ini.</p>
          </div>
        </>)}

        {tab === 'appearance' && (<>
          <div className="field"><label>Tema</label>
            <Seg<Theme> value={settings.theme} options={[['dark', 'Gelap'], ['light', 'Terang'], ['auto', 'Otomatis']]} onChange={(theme) => setSettings({ theme })} />
            <p className="hint">Otomatis mengikuti pengaturan sistem perangkat. Perubahan tema tidak mengganggu foto, nama, atau antrean Anda.</p></div>
          {/* R48: skala tampilan — permintaan staf lapangan titik-2 (huruf & tombol diperbesar) */}
          <div className="panel"><b>Skala tampilan (besar teks &amp; tombol)<InfoDot title="Skala tampilan" text={'Memperbesar atau memperkecil huruf, tombol, dan jarak di seluruh aplikasi sekaligus. Normal = tampilan seperti biasa. Besar cocok untuk mata yang kurang nyaman atau layar kecil di luar ruangan; XL paling besar untuk penyajian/verifikasi di meja. Pilihan tersimpan hanya untuk perangkat ini dan langsung berlaku tanpa perlu memuat ulang.'} /></b>
            <div className="seg" role="radiogroup" aria-label="Skala tampilan" style={{ marginTop: 8 }}>
              {UI_SCALES.map((s) => (
                <button key={s} role="radio" aria-checked={settings.uiScale === s}
                  className={settings.uiScale === s ? 'sel' : ''}
                  onClick={() => setSettings({ uiScale: s })}>
                  {UI_SCALE_META[s].label}
                </button>
              ))}
            </div>
            <p className="hint" style={{ marginTop: 8 }}>
              Aktif: <b>{UI_SCALE_META[settings.uiScale].label}</b> ({Math.round(UI_SCALE_META[settings.uiScale].k * 100)}% dari ukuran normal).
              Berlaku hanya untuk perangkat ini dan langsung terasa di seluruh layar — kamera, galeri, daftar, dan pengaturan.
            </p>
          </div>
          {/* UI1: pintasan halaman admin — khusus perangkat admin (default nonaktif) */}
          <div className="panel"><b>Pintasan halaman Admin</b>
            <p className="hint">Menampilkan tombol "Halaman Admin" di menu Lainnya (HP/tablet) dan sidebar (PC) — membuka halaman kelola lembaga di tab terpisah. Perlu nama pengguna &amp; kata sandi admin; staf biasa tidak perlu menyalakan ini. Pilihan tersimpan hanya untuk perangkat ini.</p>
            <label className="list-item" style={{ cursor: 'pointer', marginTop: 6, paddingLeft: 0 }}>
              <input type="checkbox" checked={settings.adminShortcut} onChange={(e) => setSettings({ adminShortcut: e.target.checked })} />
              <span style={{ flex: 1 }}>Tampilkan pintasan Admin di menu</span>
            </label>
          </div>
          <div className="panel"><b><Smartphone size={15} /> Pasang sebagai aplikasi</b>
            {pwa.standalone ? (
              <p className="hint" style={{ color: 'var(--ok)' }}>Sudah terpasang di layar utama ✓ — aplikasi berjalan layar penuh tanpa bilah browser.</p>
            ) : pwa.ios ? (
              <p className="hint">Di iPhone/iPad: buka lewat Safari → tombol Bagikan → "Tambah ke Layar Utama". Aplikasi lalu terbuka layar penuh seperti aplikasi biasa.</p>
            ) : pwa.canInstall ? (
              <>
                <p className="hint">Pasang di layar utama: dibuka layar penuh, cepat diakses, dan galeri tetap bisa dilihat offline.</p>
                <button className="btn primary" onClick={() => { void installApp(); }}>Pasang sekarang</button>
              </>
            ) : (
              <p className="hint">Buka aplikasi di Chrome/Edge (Android) lalu pilih menu ⋮ → "Instal aplikasi". Di iPhone/iPad: Safari → Bagikan → "Tambah ke Layar Utama".</p>
            )}
          </div>
        </>)}

        {tab === 'account' && (<>
          <div className="panel">
            <div className="kv"><span>Workspace</span><b>{account.name}</b></div>
            <div className="kv"><span>Kode</span><b>{account.code.slice(0, 4)}-{account.code.slice(4)}</b></div>
            <div className="kv"><span>Sesi</span><b>{sync.sessionExpired ? 'Berakhir' : 'Aktif'}</b></div>
          </div>
          {/* R95: GANTI WORKSPACE CEPAT — permintaan staf: kerja di beberapa unit
              (TKIT/SDIT/Pondok) tanpa logout-login. PIN TIDAK PERNAH disimpan —
              hanya kode+nama; PIN workspace tujuan ditanya tiap kali pindah. */}
          <div className="panel"><b>Ganti workspace cepat</b>
            <p className="hint">Pindah ke workspace lain tanpa keluar — cukup masukkan PIN workspace tujuan sekali. Antrean unggahan workspace ini aman dan otomatis lanjut saat Anda kembali.</p>
            {(() => {
              const others = wsList.filter((w) => w.code !== account.code);
              if (!others.length) return <p className="hint">Belum ada workspace lain terdaftar di HP ini. Tambahkan kodenya di bawah — atau masuk sekali dari halaman login agar tercatat otomatis.</p>;
              return (<>
                {others.map((w) => (
                  <div className="kv" key={w.code} style={{ alignItems: 'center', padding: '6px 0' }}>
                    <span>{w.name || 'Workspace'} <span className="muted">· {w.code.slice(0, 4)}-{w.code.slice(4)}</span></span>
                    <span className="row" style={{ gap: 6, flex: 'none' }}>
                      <button className="btn" disabled={!!sync.upload} onClick={() => { setWsPick(w); setWsPin(''); setWsErr(''); }}>Pindah</button>
                      <button className="btn" aria-label={'Hapus ' + w.code + ' dari daftar'} onClick={() => { forgetWs(w.code); setWsList(listSavedWs()); }}>✕</button>
                    </span>
                  </div>
                ))}
              </>);
            })()}
            {sync.upload && <p className="hint" style={{ color: 'var(--warn)' }}>Sedang mengunggah {sync.upload.filename} — tunggu selesai (atau rem Berhenti dulu di tab Jaringan) sebelum pindah, supaya berkas workspace ini tidak tertahan.</p>}
            <div className="row" style={{ marginTop: 8 }}>
              <input className="input" style={{ flex: 1 }} value={wsAdd} autoCapitalize="characters" onChange={(e) => setWsAdd(e.target.value.toUpperCase())} placeholder="Kode workspace lain (cth: ABCD1234)" />
              <button className="btn" onClick={() => { if (!normWsCode(wsAdd)) { toast('Kode workspace tidak valid.', 'err'); return; } addWsByCode(wsAdd); setWsList(listSavedWs()); setWsAdd(''); toast('Workspace ditambahkan ke daftar.', 'ok', 3000); }}>Tambah</button>
            </div>
            {wsPick && (
              <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
                <b>Pindah ke {wsPick.name || wsPick.code}</b>
                <div className="field" style={{ marginTop: 8 }}><label>PIN workspace {wsPick.code.slice(0, 4)}-{wsPick.code.slice(4)}</label>
                  <input className="input pin" type="password" inputMode="numeric" value={wsPin} autoFocus onChange={(e) => setWsPin(digits(e.target.value))} onKeyDown={(e) => e.key === 'Enter' && void doSwitchWs()} /></div>
                {wsErr && <p className="err-text" role="alert">{wsErr}</p>}
                <div className="row">
                  <button className="btn primary" style={{ flex: 1 }} disabled={wsBusy || wsPin.length !== 6} onClick={() => { void doSwitchWs(); }}>{wsBusy ? 'Memproses…' : 'Pindah sekarang'}</button>
                  <button className="btn" style={{ flex: 1 }} disabled={wsBusy} onClick={() => { setWsPick(null); setWsPin(''); setWsErr(''); }}>Batal</button>
                </div>
                <p className="hint">Foto workspace lama tetap tersimpan di HP ini dan terlihat lagi saat Anda kembali.</p>
              </div>
            )}
          </div>
          <div className="panel"><b>Ubah PIN</b>
            <div className="field" style={{ marginTop: 8 }}><label>PIN saat ini</label><input className="input pin" type="password" inputMode="numeric" value={pins.cur} onChange={(e) => setPins({ ...pins, cur: digits(e.target.value) })} /></div>
            <div className="field"><label>PIN baru</label><input className="input pin" type="password" inputMode="numeric" value={pins.next} onChange={(e) => setPins({ ...pins, next: digits(e.target.value) })} /></div>
            {pins.msg && <p className="hint">{pins.msg}</p>}
            <button className="btn block" disabled={pins.cur.length !== 6 || pins.next.length !== 6} onClick={async () => {
              try { await api.changePin({ currentPin: pins.cur, newPin: pins.next }); setPins({ cur: '', next: '', msg: 'PIN diubah. Sesi di perangkat lain dikeluarkan.' }); }
              catch (e: any) { setPins({ ...pins, msg: e.message }); }
            }}>Simpan PIN baru</button>
          </div>
          <div className="panel"><b>Privasi &amp; penyimpanan<InfoDot title="Privasi & penyimpanan" text={'Foto disimpan di perangkat ini (penyimpanan browser) dan dicadangkan ke server lembaga melalui HTTPS. Foto tidak publik, tidak ada pengenalan wajah, tidak ada analitik pihak ketiga. Data tidak dienkripsi end-to-end: operator server dapat mengakses data. Lokasi (GPS/EXIF) tidak disertakan. Setiap foto mencatat identitas perangkat pengambil (untuk administrasi internal). Penghapusan foto dari aplikasi menghapus objek cloud dan mengembalikan kuota.'} /></b>
            <p className="hint">Foto tidak publik, tanpa pengenalan wajah, tanpa analitik pihak ketiga — rincian lengkap di balik ikon i.</p>
          </div>
          <button className="btn danger block" onClick={() => { void (async () => { if (await appConfirm('Keluar? Foto yang belum terunggah tetap tersimpan di perangkat dan akan terlihat lagi setelah Anda masuk ke workspace yang sama.', { title: 'Keluar', okLabel: 'Keluar' })) logout(); })(); }}>Keluar</button>
        </>)}
      </div>
    </div>
  );
}

// R43: panel kunci layar (tab Perangkat) — PIN 6 digit per perangkat + sidik
// jari WebAuthn (fallback PIN). Berbeda dari PIN workspace: kunci ini lokal,
// melindungi sesi terbuka saat HP hilang/dipinjam; server tetap dilindungi
// PIN workspace + keluarkan perangkat (R42).
function LockPanel() {
  const [cfg, setCfg] = useState(loadLock);
  const refresh = () => setCfg(loadLock());
  const [waOk, setWaOk] = useState<boolean | null>(null);
  useEffect(() => {
    let ok = true;
    webauthnSupported().then((v) => { if (ok) setWaOk(v); }).catch(() => { if (ok) setWaOk(false); });
    return () => { ok = false; };
  }, []);
  const [flow, setFlow] = useState<null | { kind: 'on' | 'change' | 'off'; cur: string; p1: string; p2: string }>(null);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');
  const digits = (v: string) => v.replace(/\D/g, '').slice(0, 6);
  const setF = (p: Partial<{ cur: string; p1: string; p2: string }>) => setFlow((f) => (f ? { ...f, ...p } : f));

  async function submitFlow() {
    if (!flow || busy) return;
    setErr('');
    const { kind, cur, p1, p2 } = flow;
    if (kind === 'on') {
      if (p1.length !== 6 || p2.length !== 6) return setErr('PIN harus 6 digit.');
      if (p1 !== p2) return setErr('Ulangi PIN tidak cocok.');
      setBusy(true);
      await setLockPin(p1);
      setLockOn(true);
      setBusy(false); setFlow(null); refresh();
      toast('Kunci layar aktif untuk perangkat ini.', 'ok');
    } else if (kind === 'change') {
      if (cur.length !== 6 || p1.length !== 6 || p2.length !== 6) return setErr('PIN harus 6 digit.');
      if (p1 !== p2) return setErr('PIN baru dan ulanginya tidak cocok.');
      if (p1 === cur) return setErr('PIN baru tidak boleh sama dengan PIN lama.');
      setBusy(true);
      if (!(await verifyPin(cfg, cur))) { setBusy(false); return setErr('PIN lama salah — kunci tetap PIN lama.'); }
      await setLockPin(p1);
      setBusy(false); setFlow(null); refresh();
      toast('PIN kunci layar diganti.', 'ok');
    } else {
      if (cur.length !== 6) return setErr('Masukkan PIN kunci layar saat ini.');
      setBusy(true);
      const off = await disableLock(cur);
      setBusy(false);
      if (!off) return setErr('PIN salah — kunci tetap aktif.');
      setFlow(null); refresh();
      toast('Kunci layar dimatikan.', 'info');
    }
  }

  async function regFp() {
    setErr('');
    try {
      const id = await registerFingerprint();
      registerCred(id); refresh();
      toast('Sidik jari terdaftar untuk kunci layar perangkat ini.', 'ok');
    } catch (e) {
      toast(e instanceof Error ? e.message : 'Pendaftaran sidik jari gagal.', 'err');
    }
  }

  return (
    <div className="panel">
      <b>Kunci layar (proteksi perangkat)<InfoDot title="Kunci layar" text={'PIN khusus perangkat ini di atas sesi yang sedang terbuka — berguna saat HP hilang atau dipinjam orang. Bisa juga dibuka dengan sidik jari (WebAuthn) bila didukung. Berbeda dari PIN workspace dan tidak diketahui server; kombinasi dengan tombol Perangkat milik admin (keluarkan sesi jarak jauh) membuat HP hilang tetap aman.'} /></b>
      <div className="kv"><span>Status</span><b>{cfg.on ? 'Aktif' : 'Tidak aktif'}</b></div>
      {!cfg.on && !flow && (<>
        <p className="hint">Lindungi sesi terbuka di HP ini: terkunci saat aplikasi dibuka kembali atau dibiarkan sesuai aturan, dibuka dengan PIN atau sidik jari.</p>
        <button className="btn block" onClick={() => { setErr(''); setFlow({ kind: 'on', cur: '', p1: '', p2: '' }); }}>Aktifkan kunci layar</button>
      </>)}
      {cfg.on && !flow && (<>
        <div className="kv"><span>PIN kunci layar</span><b>6 digit (hash di perangkat ini)</b></div>
        <div className="kv"><span>Sidik jari</span><b>{waOk === null ? 'Memeriksa…' : waOk ? (cfg.credId ? 'Terdaftar' : 'Didukung — belum terdaftar') : 'Tidak didukung perangkat ini'}</b></div>
        {waOk === true && !cfg.credId && <button className="btn block" onClick={() => { void regFp(); }}>Daftarkan sidik jari</button>}
        {waOk === true && !!cfg.credId && <button className="btn block" onClick={() => { clearCred(); refresh(); toast('Sidik jari dihapus dari kunci layar.', 'info'); }}>Hapus sidik jari</button>}
        {waOk === false && <p className="hint">Sidik jari tidak didukung peramban/perangkat ini — PIN tetap melindungi.</p>}
        <div className="row wrap" style={{ marginTop: 8 }}>
          <button className="btn" onClick={() => { setErr(''); setFlow({ kind: 'change', cur: '', p1: '', p2: '' }); }}>Ganti PIN</button>
          <button className="btn danger" onClick={() => { setErr(''); setFlow({ kind: 'off', cur: '', p1: '', p2: '' }); }}>Matikan kunci layar</button>
        </div>
        <div style={{ marginTop: 10 }}>
          <label className="hint" style={{ display: 'block', marginBottom: 6 }}>Otomatis terkunci setelah:</label>
          <div className="seg">
            {AUTO_OPTS.map(([ms, lab]) => (
              <button key={ms} className={cfg.autoMs === ms ? 'sel' : ''} onClick={() => { setLockAuto(ms); refresh(); }}>{lab}</button>
            ))}
          </div>
          <p className="hint">"Saat dibuka" = setiap aplikasi dibuka lagi langsung terkunci; tidak terkunci sendiri saat dipakai terus.</p>
        </div>
      </>)}
      {flow && (<>
        {flow.kind !== 'on' && (
          <div className="field" style={{ marginTop: 8 }}><label>{flow.kind === 'change' ? 'PIN lama' : 'PIN kunci layar saat ini'}</label>
            <input className="input pin" type="password" inputMode="numeric" value={flow.cur} onChange={(e) => setF({ cur: digits(e.target.value) })} /></div>
        )}
        {flow.kind !== 'off' && (<>
          <div className="field"><label>{flow.kind === 'on' ? 'PIN kunci layar (6 digit)' : 'PIN baru (6 digit)'}</label>
            <input className="input pin" type="password" inputMode="numeric" autoComplete="new-password" value={flow.p1} onChange={(e) => setF({ p1: digits(e.target.value) })} /></div>
          <div className="field"><label>Ulangi PIN</label>
            <input className="input pin" type="password" inputMode="numeric" autoComplete="new-password" value={flow.p2} onChange={(e) => setF({ p2: digits(e.target.value) })} /></div>
        </>)}
        {err && <p className="err-text" role="alert">{err}</p>}
        <div className="row">
          <button className="btn primary" style={{ flex: 1 }} disabled={busy} onClick={() => { void submitFlow(); }}>{busy ? 'Memproses…' : flow.kind === 'on' ? 'Aktifkan' : flow.kind === 'change' ? 'Simpan PIN baru' : 'Matikan'}</button>
          <button className="btn" style={{ flex: 1 }} disabled={busy} onClick={() => { setFlow(null); setErr(''); }}>Batal</button>
        </div>
        {flow.kind === 'on' && <p className="hint">Setelah aktif, atur "Otomatis terkunci" sesuai kebiasaan kerja (pilih 1 menit bila HP sering ditinggal sebentar).</p>}
      </>)}
    </div>
  );
}
R95_SRC_SCREENS_SETTINGSSCREEN_TSX_EOF
cat > worker/src/branding.ts <<'R95_WORKER_SRC_BRANDING_TS_EOF'
import { requireAdmin } from './admin';
import { HttpError, audit, json, now, readJson, route, type Ctx } from './util';
import { detectMime, isAllowedMime, validateAppName } from '../../shared/validation';
import { mediaConfigured, mediaBytes } from './mediastore';

const DEFAULT_NAME = 'Sekolah Lens';
const iconKey = (size: string) => `branding/icon-${size}`;

interface BrandRow { app_name: string; updated_at: number }
async function brandRow(c: Ctx): Promise<{ appName: string; version: number }> {
  const r = await c.env.DB.prepare('SELECT app_name, updated_at FROM branding WHERE id=1').first<BrandRow>();
  const appName = (r?.app_name && r.app_name.trim()) || DEFAULT_NAME;
  return { appName, version: Math.max(1, r?.updated_at ?? 1) };
}

export const brandingRoutes = [
  route('GET', '/api/branding', async (c) => {
    const b = await brandRow(c);
    const icon = await c.env.PHOTOS.head(iconKey('512')).catch(() => null);
    return json({ appName: b.appName, version: b.version, hasIcon: !!icon });
  }),

  // Manifest PWA dinamis — orientasi BEBAS (portrait/landscape mengikuti perangkat).
  route('GET', '/api/branding/manifest', async (c) => {
    const b = await brandRow(c);
    const v = b.version;
    const custom = !!(await c.env.PHOTOS.head(iconKey('512')).catch(() => null)); // R83: ikon kustom terpasang?
    return json({
      name: b.appName,
      short_name: b.appName.length <= 12 ? b.appName : b.appName.slice(0, 12),
      description: 'Kamera dokumentasi sekolah: foto → beri nama anak → cadangan otomatis ke server lembaga.',
      id: '/', start_url: '/', scope: '/', display: 'standalone', orientation: 'any',
      background_color: '#000000', theme_color: '#000000', lang: 'id',
      // R95: BAGIKAN KE OCAMI — foto/video dari galeri Android bisa dibagikan
      // langsung ke aplikasi (Web Share Target; butuh PWA terpasang — gerbang
      // perangkat R63 sudah mewajibkannya, jadi semua perangkat staf memenuhi
      // syarat). sw.js menyimpan berkasnya ke cache kotak-masuk lalu jendela
      // dialihkan ke aplikasi; galeri mengimpornya lewat jalur impor biasa.
      share_target: {
        action: '/share-inbox', method: 'POST', enctype: 'multipart/form-data',
        params: { files: [{ name: 'media', accept: ['image/*'] }, { name: 'media', accept: ['video/*'] }] },
      },
      icons: custom
        ? [
          { src: `/api/branding/icon?size=192&v=${v}`, sizes: '192x192', type: 'image/png' },
          { src: `/api/branding/icon?size=512&v=${v}`, sizes: '512x512', type: 'image/png' },
          { src: `/api/branding/icon?size=512&v=${v}`, sizes: '512x512', type: 'image/png', purpose: 'maskable' },
        ]
        : [ // R83: tanpa ikon kustom -> ikon statis; maskable-512 punya zona aman adaptif yang benar
          { src: '/icons/icon-192.png', sizes: '192x192', type: 'image/png' },
          { src: '/icons/icon-512.png', sizes: '512x512', type: 'image/png' },
          { src: '/icons/maskable-512.png', sizes: '512x512', type: 'image/png', purpose: 'maskable' },
        ],
    }, 200, { 'content-type': 'application/manifest+json; charset=utf-8' });
  }),

  // Ikon: R2 dulu → gudang media (migrasi malas, lalu di-cache ke R2) → ikon bawaan.
  route('GET', '/api/branding/icon', async (c) => {
    const size = c.url.searchParams.get('size') === '192' ? '192' : '512';
    const obj = await c.env.PHOTOS.get(iconKey(size)).catch(() => null);
    if (obj) {
      return new Response(obj.body, {
        headers: { 'content-type': obj.httpMetadata?.contentType ?? 'image/png', 'cache-control': 'public, max-age=300', 'x-content-type-options': 'nosniff' },
      });
    }
    if (mediaConfigured(c.env)) {
      const buf = await mediaBytes(c.env, iconKey(size));
      if (buf) {
        const mime = detectMime(new Uint8Array(buf, 0, Math.min(16, buf.byteLength))) ?? 'image/png';
        await c.env.PHOTOS.put(iconKey(size), buf, { httpMetadata: { contentType: mime } }).catch(() => {});
        return new Response(buf, { headers: { 'content-type': mime, 'cache-control': 'public, max-age=300' } });
      }
    }
    return c.env.ASSETS.fetch(new Request(new URL(`/icons/icon-${size}.png`, c.url.origin)));
  }),

  // ---- Pengaturan (khusus admin) ----
  route('PUT', '/api/admin/branding', async (c) => {
    const adm = await requireAdmin(c);
    const b = await readJson<{ appName?: string }>(c.req);
    const n = validateAppName(b.appName);
    if (!n.ok) throw new HttpError(400, 'invalid_name', n.error);
    await c.env.DB.prepare('UPDATE branding SET app_name=?1, updated_at=?2 WHERE id=1').bind(n.value, now()).run();
    await audit(c.env, null, 'admin_branding_name', `${adm.username}:${n.value}`);
    return json({ ok: true });
  }),

  route('PUT', '/api/admin/branding/icon', async (c) => {
    const adm = await requireAdmin(c);
    const size = c.url.searchParams.get('size');
    if (size !== '192' && size !== '512') throw new HttpError(400, 'invalid_size', 'Ukuran ikon tidak valid.');
    const buf = await c.req.arrayBuffer();
    if (buf.byteLength <= 0 || buf.byteLength > 400_000) throw new HttpError(413, 'file_too_large', 'Berkas ikon terlalu besar (maks 400 KB).');
    const mime = detectMime(new Uint8Array(buf, 0, Math.min(16, buf.byteLength)));
    if (!mime || !isAllowedMime(mime)) throw new HttpError(415, 'unsupported_media', 'Ikon harus berupa gambar PNG/JPEG.');
    await c.env.PHOTOS.put(iconKey(size), buf, { httpMetadata: { contentType: mime } });
    await c.env.DB.prepare('UPDATE branding SET updated_at=?1 WHERE id=1').bind(now()).run();
    await audit(c.env, null, 'admin_branding_icon', adm.username);
    return json({ ok: true });
  }),
];
R95_WORKER_SRC_BRANDING_TS_EOF
ok "[4] 5 berkas ditimpa utuh :: src/lib/sync.ts, src/App.tsx, src/screens/AuthScreen.tsx, src/screens/SettingsScreen.tsx, worker/src/branding.ts"

# ---------- [5] patcher anchor ----------
cat > "$LOGDIR/r95_patch.mjs" <<'R95_PATCHER_EOF'
// r95_patch.mjs — patch anchor: GalleryScreen (3 pasang), app.css (append),
// sw.js (versi+1 & handler POST /share-inbox), settings.ts (2.92), smart.ts
// (hotfix r94 bila string rusak masih ada). Semua pasangan digenerate dari
// hasil terverifikasi & di-assert PERSIS 1x — gagal = file dipulihkan.
import { readFileSync, writeFileSync, copyFileSync } from 'node:fs';

const PB = 'scripts/patch-backups';
let applied = 0, skipped = 0;
const backup = (f) => { try { copyFileSync(f, PB + '/' + f.split('/').join('__') + '.r95b'); } catch { /* sudah ada cadangan langkah [1] */ } };
function rep(file, pairs) {
  let s = readFileSync(file, 'utf8');
  for (const [oldS, newS, label, optional] of pairs) {
    const n = s.split(oldS).length - 1;
    if (n === 0) {
      if (optional) { console.log('[SKIP] ' + file + ' :: ' + label + ' (tidak ditemukan — opsional/sudah ada)'); skipped++; continue; }
      console.log('FATAL: ' + file + ' :: anchor tidak ditemukan :: ' + label);
      process.exit(1);
    }
    if (n > 1) { console.log('FATAL: ' + file + ' :: anchor muncul ' + n + 'x :: ' + label); process.exit(1); }
    s = s.replace(oldS, newS);
    console.log('[OK] ' + file + ' :: ' + label);
    applied++;
  }
  writeFileSync(file, s);
}

// ---- [5a] GalleryScreen: 3 pasangan (identik hasil r95dev) ----
{
  const F = 'src/screens/GalleryScreen.tsx';
  backup(F);
  rep(F, [
    ["import { blobForExport, bulkArchive, bulkEditMeta, bulkRemove, bulkStar, downloadFull, ensureThumb, exportAllZip, exportPhoto, exportVideoFrame, importMediaFile, prefetchExportBlob, removePhoto, resolveDup, setArchived, sharePhoto, shareSelected, toggleStar, unskipUpload } from '../lib/photos';", "import { blobForExport, bulkArchive, bulkEditMeta, bulkRemove, bulkStar, downloadFull, ensureThumb, exportAllZip, exportPhoto, exportVideoFrame, importMediaFile, prefetchExportBlob, removePhoto, resolveDup, setArchived, sharePhoto, shareSelected, toggleStar, unskipUpload } from '../lib/photos';\nimport { clearShareInbox, readShareInbox } from '../lib/shareinbox'; // R95: berkas dari Bagikan Android (share target)", 'impor shareinbox'],
    ["  async function onUpload(e: React.ChangeEvent<HTMLInputElement>) {\n    const files = Array.from(e.target.files ?? []);\n    e.target.value = '';\n    if (!files.length || upl !== null) return;\n", "  // R95: jalur impor dipisah agar bisa dipakai DUA pintu — tombol unggah di\n  // galeri DAN berkas dari \"Bagikan ke aplikasi\" (Android share target).\n  async function importFiles(files: File[]) {\n    if (!files.length || upl !== null) return;\n", 'onUpload -> importFiles (kepala)'],
    ["    if (errs.length) toast(errs[0], 'err', 5000);\n    if (first) go('review', first.id);\n  }\n", "    if (errs.length) toast(errs[0], 'err', 5000);\n    if (first) go('review', first.id);\n  }\n\n  async function onUpload(e: React.ChangeEvent<HTMLInputElement>) {\n    const files = Array.from(e.target.files ?? []);\n    e.target.value = '';\n    await importFiles(files);\n  }\n\n  // R95: BAGIKAN KE APLIKASI — Android share target menyimpan berkas di kotak\n  // masuk SW (lihat sw.js & src/lib/shareinbox.ts); begitu galeri terbuka,\n  // impor lewat jalur yang sama dengan tombol unggah — HEIC, kompresi video,\n  // dan review penamaan tetap berlaku, workspace = yang sedang aktif.\n  useEffect(() => {\n    void (async () => {\n      const files = await readShareInbox();\n      if (!files.length) return;\n      await clearShareInbox();\n      await importFiles(files);\n    })();\n  }, []);\n", 'ekor + onUpload + efek kotak masuk'],
  ]);
}

// ---- [5b] app.css: append blok R95 ----
{
  const F = 'src/styles/app.css';
  backup(F);
  let s = readFileSync(F, 'utf8');
  if (s.includes('.syncban')) { console.log('[SKIP] ' + F + ' :: blok R95 sudah ada'); skipped++; }
  else { s += "\n\n/* ============================================================\n   R95: rem sinkronisasi + ganti workspace + bagikan ke aplikasi\n   ============================================================ */\n/* banner rem Berhenti — senada offline (R70) tapi aksen netral-hijau\n   (menandakan pilihan sadar, bukan gangguan jaringan) */\n.syncban { border-left-color: var(--ok); }\n.syncban .offban-dot { background: var(--ok); animation: none; }\n/* baris workspace di Pengaturan → Akun: nama+kode kiri, aksi kanan */\n.kv.wsline { align-items: center; padding: 6px 0; border-bottom: 1px solid var(--line); }\n.kv.wsline:last-of-type { border-bottom: 0; }\n"; writeFileSync(F, s); console.log('[OK] ' + F + ' :: blok R95 ditambahkan (syncban/wsline)'); applied++; }
}

// ---- [5c] sw.js: versi+1 + handler POST /share-inbox ----
{
  const F = 'public/sw.js';
  backup(F);
  let s = readFileSync(F, 'utf8');
  const m = /const VERSION = 'v(\d+)';/.exec(s);
  if (!m) { console.log('FATAL: ' + F + ' :: VERSION tidak ketemu'); process.exit(1); }
  const baru = 'v' + (Number(m[1]) + 1);
  s = s.replace(m[0], "const VERSION = '" + baru + "';");
  console.log('[OK] ' + F + ' :: VERSION ' + m[1] + ' -> ' + baru);
  const anchor = "  if (req.method !== 'GET' || url.origin !== location.origin) return;";
  if (s.includes('share-inbox')) { console.log('[SKIP] ' + F + ' :: handler R95 sudah ada'); skipped++; }
  else {
    const n = s.split(anchor).length - 1;
    if (n !== 1) { console.log('FATAL: ' + F + ' :: anchor fetch muncul ' + n + 'x'); process.exit(1); }
    s = s.replace(anchor, "  // R95: BAGIKAN KE APLIKASI (Android share target) — POST /share-inbox dari\n  // galeri Android. Berkas disimpan ke cache kotak-masuk (maks 30), lalu\n  // jendela dialihkan ke aplikasi; App membuka galeri dan mengimpornya lewat\n  // jalur impor biasa (src/lib/shareinbox.ts). Cache ini BUKAN sl-static-\n  // sehingga tak pernah terpangkas oleh activate/GC.\n  if (req.method === 'POST' && url.pathname === '/share-inbox') {\n    e.respondWith((async () => {\n      try {\n        const fd = await req.formData();\n        const files = [...fd.getAll('media'), ...fd.getAll('file'), ...fd.getAll('files')]\n          .filter((f) => f && typeof f === 'object' && f.size > 0).slice(0, 30);\n        const c = await caches.open('sl-share-inbox');\n        for (const k of await c.keys()) await c.delete(k); // kotak masuk selalu diganti terbaru\n        let i = 0;\n        for (const f of files) {\n          try {\n            await c.put('share-' + String(i).padStart(3, '0'), new Response(f, { headers: {\n              'content-type': f.type || 'application/octet-stream',\n              'x-sl-name': encodeURIComponent(f.name || 'bagikan-' + (i + 1)),\n            } }));\n            i++;\n          } catch (e2) { /* satu berkas gagal (mis. terlalu besar utk cache) — lanjut sisanya */ }\n        }\n      } catch (e3) { /* tetap buka aplikasi */ }\n      return Response.redirect(new URL('/', location.origin).href, 303);\n    })());\n    return;\n  }\n\n" + anchor);
    console.log('[OK] ' + F + ' :: handler POST /share-inbox (share target) disisipkan');
    applied++;
  }
  writeFileSync(F, s);
}

// ---- [5d] settings.ts: versi -> 2.92 + catatan R95 ----
{
  const F = 'src/lib/settings.ts';
  backup(F);
  let s = readFileSync(F, 'utf8');
  if (/APP_VERSION = '2\.92';/.test(s)) { console.log('[SKIP] ' + F + ' :: sudah 2.92'); skipped++; }
  else {
    const re = /export const APP_VERSION = '2\.9[01]';[ \t]*(\/\/)/;
    if (!re.test(s)) { console.log('FATAL: ' + F + ' :: anchor versi 2.90/2.91 tidak ketemu'); process.exit(1); }
    s = s.replace(re, "export const APP_VERSION = '2.92'; // R95: \"GANTI WORKSPACE + REM SINKRON + BAGIKAN KE OCAMI\" (3 permintaan staf lapangan 2026-11-23, tanpa perubahan D1): (A) GANTI WORKSPACE TANPA KELUAR (Pengaturan->Akun): BARU src/lib/workspaces.ts — daftar workspace per HP (localStorage sl.wslist; kode+nama saja, PIN TIDAK PERNAH disimpan); pindah = login senyap workspace tujuan (PIN tujuan ditanya sekali) lalu sesi baru + gerbang perangkat TETAP lolos (registrasi R63 melekat device_id, bukan akun); pengaman anti-bocor: uploadOne menolak draf accountId<>sesi aktif + tombol Pindah menunggu unggahan berjalan selesai; draf lama aman (IndexedDB per-account). (B) REM SINKRONISASI (Pengaturan->Jaringan; localStorage sl.syncspeed): BARU src/lib/syncspeed.ts — Penuh/Sedang (plus-minus 96 KB/s, bongkah 384 KB + jeda antar-item 1,5 dtk)/Lambat (plus-minus 24 KB/s, bongkah 128 KB + jeda 8 dtk)/Berhenti (nol trafik — kick/run berhenti total, antrean aman, banner global ala offline R70); applySpeedCap murni memperketat uploadPlan R81/R86; putChunked stopCheck -> SyncPausedError -> item kembali ke antrean UTUH; setSpeedKick -> rem dilepas langsung lanjut. (C) BAGIKAN KE OCAMI (Android share target): manifest /api/branding/manifest + share_target (POST /share-inbox multipart, media image/*+video/*); sw.js v+1 menangkap POST -> simpan cache sl-share-inbox (maks 30, kunci share-000.., nama di header x-sl-name) -> redirect 303 ke '/'; BARU src/lib/shareinbox.ts; App.tsx deteksi kotak masuk -> buka Galeri; GalleryScreen onUpload direfaktor jadi importFiles (dipakai 2 pintu) -> jalur impor lama utuh (HEIC R52, kompresi video R40, review penamaan). Versi 2.91 -> 2.92. SW naik versi (share handler). BARU tests/r95-lapangan.test.ts. " + '$1');
    writeFileSync(F, s);
    console.log('[OK] ' + F + ' :: 2.90/2.91 -> 2.92 (catatan R95)');
    applied++;
  }
}

// ---- [5e] smart.ts: hotfix r94 (string confirm 2 baris) bila masih rusak ----
{
  const F = 'worker/src/smart.ts';
  backup(F);
  let s = readFileSync(F, 'utf8');
  if (s.includes('konfigurasi)? Daftar Anak TIDAK dihapus')) { console.log('[SKIP] ' + F + ' :: hotfix r94 sudah ada'); skipped++; }
  else {
    const RE_A = /\(siswa, rombel, konfigurasi\)\?[ \t]*\r?\n[ \t]*(Daftar Anak TIDAK dihapus[^\n]*)/;
    const RE_B = /\(siswa, rombel, konfigurasi\)\?\\n[ \t]*(Daftar Anak TIDAK dihapus[^\n]*)/;
    let m = RE_A.exec(s), via = 'newline mentah';
    if (!m) { m = RE_B.exec(s); via = 'escape \\n'; }
    if (m) {
      s = s.replace(m[0], () => '(siswa, rombel, konfigurasi)? ' + m[1]);
      writeFileSync(F, s);
      console.log('[OK] ' + F + ' :: hotfix r94 — string confirm digabung (' + via + ')');
      applied++;
    } else { console.log('[SKIP] ' + F + ' :: pola rusak r93 tidak ditemukan (mungkin sudah diperbaiki beda cara)'); skipped++; }
  }
}

console.log('== patcher r95: ' + applied + ' diterapkan · ' + skipped + ' dilewati · 0 fatal ==');

R95_PATCHER_EOF
node "$LOGDIR/r95_patch.mjs" || die "patcher r95 gagal (lihat pesan di atas — precheck md5 menjamin tak ada drift; kirim log)"

# ---------- [6] gerbang sintaks ----------
node --check public/sw.js || die "sw.js tidak valid setelah patch"
ok "[6] sw.js sintaks valid (node --check)"
if [ -f scripts/check-inline-js.mjs ]; then
  if node scripts/check-inline-js.mjs >"$LOGDIR/gate-inline.log" 2>&1; then
    ok "[6] gerbang inline-JS LOLOS (pra-deploy)"
  else
    sed 's/^/  /' "$LOGDIR/gate-inline.log"
    die "gerbang inline-JS menemukan string rusak — kirim /tmp/r95/gate-inline.log"
  fi
else
  echo "  -- scripts/check-inline-js.mjs tidak ada (r94 belum pernah) — gerbang ringan:"
  grep -n "window.confirm('Kosongkan data SMART" worker/src/smart.ts | head -2 | sed 's/^/     /'
  ok "[6] (ringan) smart.ts diperiksa manual di atas"
fi

# ---------- [7] versi ----------
grep -q "APP_VERSION = '2.92';" src/lib/settings.ts && ok "[7] versi :: -> 2.92" || bad "[7] versi belum 2.92 — periksa manual"

# ---------- [8] uji unit ----------
echo "-- uji unit (npm test)…"
if timeout 900 npm test >"$LOGDIR/tests.log" 2>&1; then
  ok "[8] uji unit LULUS :: $(grep -oE 'Tests[[:space:]]+[0-9]+ passed[[:space:]]*\([0-9]+\)' "$LOGDIR/tests.log" | tail -1)"
else
  tail -40 "$LOGDIR/tests.log"
  die "uji unit gagal — kirim /tmp/r95/tests.log (belum ada yang dideploy)"
fi

# ---------- [9] build ----------
echo "-- build (npm run build)…"
if npm run build >"$LOGDIR/build.log" 2>&1; then ok "[9] build"
else tail -30 "$LOGDIR/build.log"; die "build gagal — kirim /tmp/r95/build.log"; fi

# ---------- [10] bundel ----------
echo "-- uji bundel (wrangler deploy --dry-run)…"
if $W deploy --dry-run >"$LOGDIR/dryrun.log" 2>&1; then ok "[10] bundel valid (dry-run)"
else tail -20 "$LOGDIR/dryrun.log"; die "dry-run gagal; kirim /tmp/r95/dryrun.log"; fi

# ---------- [11] deploy ----------
echo "-- deploy…"
if $W deploy >"$LOGDIR/deploy.log" 2>&1; then
  ok "[11] deploy"
  grep -E "Uploaded|Current Version ID" "$LOGDIR/deploy.log" | head -2 | sed 's/^/     /'
else tail -20 "$LOGDIR/deploy.log"; die "deploy gagal; kirim /tmp/r95/deploy.log"; fi

# ---------- [12] verifikasi live ----------
echo "-- verifikasi live ($BASE)…"
code() { curl -s -m 20 -o /dev/null -w '%{http_code}' "$1"; }
[ "$(code "$BASE/")" = "200" ]      && ok "[12] beranda / :: HTTP 200"      || bad "[12] beranda / :: HTTP $(code "$BASE/")"
[ "$(code "$BASE/admin")" = "200" ] && ok "[12] /admin :: HTTP 200"         || bad "[12] /admin :: HTTP $(code "$BASE/admin")"
LOC=$(curl -s -m 20 -o /dev/null -w '%{redirect_url}' "$BASE/smart")
case "$LOC" in *admin*) ok "[12] /smart -> $LOC (satu pintu)" ;; *) bad "[12] /smart redirect tak terduga: $LOC" ;; esac

echo "-- (C) share target: manifest + sw.js live…"
MAN=$(curl -s -m 20 "$BASE/api/branding/manifest")
echo "$MAN" | grep -q 'share_target' && echo "$MAN" | grep -q '/share-inbox' && ok "[12] manifest membawa share_target /share-inbox" || bad "[12] manifest TANPA share_target"
SWL=$(curl -s -m 20 "$BASE/sw.js")
echo "$SWL" | grep -q 'share-inbox' && ok "[12] sw.js live membawa handler share-inbox" || bad "[12] sw.js live tanpa handler"
echo "$SWL" | grep -oE "const VERSION = 'v[0-9]+'" | head -1 | sed 's/^/     sw.js live: /'

echo "-- (A)+(B) bundel utama memuat versi baru…"
MAIN=$(curl -s -m 20 "$BASE/" | grep -oE '/assets/main-[^"?]+\.js' | head -1)
if [ -n "$MAIN" ]; then
  curl -s -m 30 "$BASE$MAIN" | grep -q '2\.92' && ok "[12] bundel utama ($MAIN) memuat 2.92" || bad "[12] bundel utama belum 2.92 (SW cache? buka ulang aplikasi)"
else bad "[12] bundel utama tidak terbaca dari beranda"; fi

echo "-- gerbang inline-JS live (UI SMART di admin)…"
if [ -f scripts/check-inline-js.mjs ]; then
  if node scripts/check-inline-js.mjs --url "$BASE/smart?embed=1" >"$LOGDIR/gate-live.log" 2>&1; then
    ok "[12] inline-JS UI SMART live VALID"
  else
    sed 's/^/  /' "$LOGDIR/gate-live.log"
    bad "[12] inline-JS live GAGAL — jalankan /root/r95-revert.sh & kirim /tmp/r95/gate-live.log"
  fi
fi
J=$(curl -s -m 15 "$BASE/api/admin/smart/session" || true)
echo "$J" | grep -q '"unauthorized"' && ok "[12] /api/admin/smart/session :: 401 JSON (auth aktif — normal)" || bad "[12] jawaban session: $J"

# ---------- [13] revert ----------
cat > /root/r95-revert.sh <<'R95_REV_EOF'
#!/usr/bin/env bash
set -u
cd /opt/fcam-rebuilt || { echo "repo tidak ada"; exit 1; }
B="__R95_BACKUP__"
restore() { [ -f "$B/$1" ] && cp -a "$B/$1" "$1" && echo "dipulihkan: $1"; }
restore 'src/lib/sync.ts'
restore 'src/App.tsx'
restore 'src/screens/AuthScreen.tsx'
restore 'src/screens/SettingsScreen.tsx'
restore 'worker/src/branding.ts'
restore 'src/lib/syncspeed.ts'
restore 'src/lib/workspaces.ts'
restore 'src/lib/shareinbox.ts'
restore 'tests/r95-lapangan.test.ts'
restore 'src/screens/GalleryScreen.tsx'
restore 'src/styles/app.css'
restore 'public/sw.js'
restore 'src/lib/settings.ts'
restore 'worker/src/smart.ts'
for f in 'src/lib/syncspeed.ts' 'src/lib/workspaces.ts' 'src/lib/shareinbox.ts' 'tests/r95-lapangan.test.ts'; do
  [ -f "$B/$f" ] || { rm -f "$f"; echo "dihapus (baru): $f"; }
done
npm run build && ./node_modules/.bin/wrangler deploy
echo "revert r95 selesai — versi kembali:"
grep -oE "APP_VERSION = '[0-9.]+'" src/lib/settings.ts | head -1
R95_REV_EOF
sed -i "s|__R95_BACKUP__|$BACKUP|g" /root/r95-revert.sh
chmod +x /root/r95-revert.sh
ok "[13] revert siap :: /root/r95-revert.sh (backup: $BACKUP)"

# ---------- laporan ----------
echo
echo "================= LAPORAN r95 ================="
echo "[FITUR A] GANTI WORKSPACE TANPA KELUAR"
echo "   pakai : Pengaturan -> Akun -> Ganti workspace cepat"
echo "           - tambah kode workspace lain (cth TKIT/SDIT/Pondok)"
echo "           - tombol Pindah -> PIN workspace tujuan -> selesai"
echo "           - PIN tidak pernah disimpan; draf tiap workspace aman"
echo "[FITUR B] REM SINKRONISASI"
echo "   pakai : Pengaturan -> Jaringan -> Rem sinkronisasi"
echo "           Penuh / Sedang (96 KB/s) / Lambat (24 KB/s) / Berhenti"
echo "           Berhenti = banner muncul, antrean aman, lanjut otomatis"
echo "[FITUR C] BAGIKAN KE OCAMI (Android)"
echo "   pakai : galeri HP -> pilih foto/video -> Bagikan -> Ocami"
echo "           -> aplikasi terbuka di Galeri -> impor (HEIC & kompresi"
echo "              video & penamaan review jalan seperti biasa)"
echo "   catat: muncul di daftar Bagikan setelah Android menyegarkan"
echo "           WebAPK (biasanya < 24 jam pasca-deploy; buka aplikasi"
echo "           sekali untuk mempercepat). iOS tidak mendukung."
echo "[IKUT]   hotfix r94 (bila belum) + gerbang inline-JS permanen"
echo "   D1    : TIDAK ADA migrasi (murni kode)"
echo "   revert: bash /root/r95-revert.sh"
echo "   backup: $BACKUP"
echo "   log   : $LOGDIR"
echo "================================================"
echo "r95-SELESAI"
