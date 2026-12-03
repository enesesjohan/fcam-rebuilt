#!/usr/bin/env bash
# =====================================================================
#  r98.sh — QUICK LOOK TAHAN 2,5 DTK + SIMPAN PARALEL + KEYBOARD KOKOH
#           + TINGGI & MODE APUNG KEYBOARD — target versi 2.94
#  Dasar   : pohon r95 murni (2.92, 546 tes hijau — pasca r97-repair).
#  Pipeline: [0] preflight + anchor-precheck (DRY) + vitest dasar
#            [1] cadangan (tar + keep-first .r98)
#            [2] patch (python, anchor presisi; gagal = batal sebelum menulis)
#            [3] vitest WAJIB hijau      [4] build (tsc×2 + vite)
#            [5] deploy (wrangler)       [6] verifikasi live 2.94
#  Setiap kegagalan = AUTO-RESTORE pohon (live tetap 2.92 bila belum deploy;
#  bila sudah: rebuild + redeploy rollback ke 2.92).
# =====================================================================
REPO="${REPO:-/opt/fcam-rebuilt}"
BASE_URL="${BASE_URL:-https://ocami.alfurqon.or.id}"
STAMP="$(date +%Y%m%d-%H%M%S)"
BAK="/root/r98-backup-$STAMP"
PBDIR="$REPO/scripts/patch-backups"
export PYTHONIOENCODING=utf-8

md5(){ md5sum "$1" 2>/dev/null | awk '{print $1}'; }
ok(){ echo "  [OK] $*"; }; bad(){ echo "  -- [GAGAL] $*"; }; inf(){ echo "  ..  $*"; }
hr(){ echo "  ----------------------------------------------------------------"; }

SENTUH=(src/lib/quicklook.ts src/lib/kbd.ts src/screens/GalleryScreen.tsx src/lib/photos.ts src/lib/settings.ts src/screens/SettingsScreen.tsx src/styles/app.css tests/quicklook.test.ts)
BARU=(src/lib/parallelsave.ts tests/r98-lapangan.test.ts)

cd "$REPO" || { bad "repo $REPO tak ditemukan"; exit 1; }

echo "========== r98 — QUICK LOOK 2,5 DTK + SIMPAN PARALEL + KBD KOKOH — $(date '+%F %T') =========="
echo "  repo : $REPO · base: $BASE_URL · backup: $BAK"
echo "  mode : PENUH (patch → uji → build → deploy → verifikasi) — dasar 2.92"
echo

pulihkan(){
  echo "  !! AUTO-RESTORE — pohon dikembalikan ke 2.92 (r95)…"
  rm -f "${BARU[@]}"
  tar xzf "$BAK/tree.tgz" -C "$REPO" 2>/dev/null && ok "pohon dipulihkan utuh dari $BAK/tree.tgz" || bad "tar restore gagal — pulihkan manual dari $BAK"
}

gulir_balik(){
  pulihkan
  inf "rebuild + redeploy rollback 2.92…"
  timeout 480 npm run build  > /tmp/r98-rb-build.log   2>&1 || { bad "rollback build gagal — PERIKSA MANUAL"; exit 1; }
  timeout 300 ./node_modules/.bin/wrangler deploy > /tmp/r98-rb-deploy.log 2>&1 || { bad "rollback deploy gagal — PERIKSA MANUAL"; exit 1; }
  ok "live dikembalikan ke 2.92"
}

# ---------------- [0] preflight ----------------
command -v node >/dev/null 2>&1 || { bad "node tak tersedia"; exit 1; }
[ -x node_modules/.bin/wrangler ] || inf "node_modules/.bin/wrangler tak terlihat — deploy nanti akan diperiksa"
for f in "${SENTUH[@]}" src/components/ContextMenu.tsx package.json vitest.config.ts tsconfig.json; do
  [ -f "$f" ] || { bad "berkas hilang: $f"; exit 1; }
done
if grep -q "APP_VERSION = '2.94'" src/lib/settings.ts; then
  echo "  r98 SUDAH terpasang (settings 2.94) — tidak ada yang dilakukan."; exit 0
fi
grep -q "APP_VERSION = '2.92'" src/lib/settings.ts || { bad "settings.ts bukan 2.92 — dasar berubah, kirim md5 ke asisten"; exit 1; }
ok "[0] preflight · node $(node -v) · berkas target ada · dasar 2.92"

# ---------------- [0b] anchor-precheck (DRY) ----------------
cat > /tmp/r98-patch.py <<'PYEOF'
#!/usr/bin/env python3
# r98-patch.py — patch presisi R98 (anchor terverifikasi; --cek = dry-run)
import re, sys, os, glob, shutil
DRY = '--cek' in sys.argv
GAGAL = [False]

def rd(p):
    with open(p, encoding='utf-8') as f: return f.read()
def wr(p, s):
    if DRY: return
    with open(p, 'w', encoding='utf-8') as f: f.write(s)

def ganti(path, lama, baru, label, kali=1):
    s = rd(path); c = s.count(lama)
    if c != kali:
        print(f"  -- [GAGAL] anchor {label}: {c}x (harus {kali}x) :: {path}"); GAGAL[0] = True; return
    wr(path, s.replace(lama, baru, kali)); print(f"  [OK] {label}")

def tulis_baru(path, isi):
    if DRY: print(f"  [OK] (baru·cek) {path}"); return
    with open(path, 'w', encoding='utf-8') as f: f.write(isi)
    print(f"  [OK] (baru) {path}")

print("  == MODE PRECHECK (kering — tidak ada yang ditulis) ==" if DRY else "  == MODE PATCH ==")

# ---------- 1. quicklook.ts: tulis ulang penuh ----------
if rd('src/lib/quicklook.ts').count('export const PEEK_MS = 400;') != 1:
    print('  -- [GAGAL] quicklook.ts bukan dasar R93 (PEEK_MS 400 tak unik)'); GAGAL[0] = True
else:
    tulis_baru('src/lib/quicklook.ts', '''// R98: QUICK LOOK — KOREKSI SPESIFIKASI (staf, 2026-11-25): tahan foto/video
// → cincin progres muncul pada ±1 dtk dan BERJALAN mengisi sampai 2,5 dtk;
// LEPAS pada 1–2,5 dtk → menu klik-kanan biasa (menu yang sama dengan klik
// kanan); TAHAN sampai 2,5 dtk penuh → Quick Look terbuka: pratinjau besar
// + aksi cepat yang sama dengan menu klik-kanan (Buka, Ubah nama/project,
// Bagikan, Salin ke papan, Unduh, dsb. — pratinjau + menu muncul BERSAMA
// lewat onPeek + onPeekMenu).
// R93 sebelumnya: video ikut diintip, audio lewat Detail; mouse/PC tak
// berubah (klik = Detail, klik kanan = menu); mode pilih-banyak tak diintip.
// Ambang & keputusan dipisah dari komponen supaya teruji unit
// (tests/quicklook.test.ts ditulis ulang untuk R98).
export const PEEK_RING_MS = 1000; // cincin muncul & mulai berjalan
export const PEEK_LOOK_MS = 2500; // Quick Look penuh terbuka (cincin mengisi 1→2,5 dtk)
export const PEEK_MOVE_PX = 12; // geser >12px SEBELUM cincin = maksud menggulir → batal
export const PEEK_DRIFT_PX = 48; // cincin aktif lalu jari bergeser >48px = batal diam-diam

/** Boleh Quick Look? FOTO dan VIDEO (R93), bukan saat mode pilih-banyak,
 *  dan bukan mouse (PC sudah punya klik kanan + klik biasa membuka Detail).
 *  Audio tetap lewat Detail. */
export function peekAllowed(kind: 'photo' | 'video' | 'audio', selMode: boolean, pointerType: string): boolean {
  return (kind === 'photo' || kind === 'video') && !selMode && pointerType !== 'mouse';
}

// ---- kompat R93 (nilai baru; hanya untuk importor luar jika masih ada) ----
export const PEEK_MS = PEEK_LOOK_MS; // dahulu 400 (pratinjau sambil menahan)
export const PEEK_MENU_MS = PEEK_RING_MS; // dahulu 1000 (menu sambil menahan)
''')

# ---------- 2. tests/quicklook.test.ts: tulis ulang ----------
if 'PEEK_MS' in rd('tests/quicklook.test.ts'):
    tulis_baru('tests/quicklook.test.ts', '''import { describe, expect, it } from 'vitest';
import { PEEK_DRIFT_PX, PEEK_LOOK_MS, PEEK_MENU_MS, PEEK_MOVE_PX, PEEK_MS, PEEK_RING_MS, peekAllowed } from '../src/lib/quicklook';

describe('peekAllowed (gerbang Quick Look — foto ATAU video + sentuhan/pen, bukan mode pilih)', () => {
  it('foto + sentuhan = boleh', () => { expect(peekAllowed('photo', false, 'touch')).toBe(true); });
  it('foto + pena stylus = boleh', () => { expect(peekAllowed('photo', false, 'pen')).toBe(true); });
  it('video + sentuhan = boleh (R93)', () => { expect(peekAllowed('video', false, 'touch')).toBe(true); });
  it('video + pena = boleh (R93)', () => { expect(peekAllowed('video', false, 'pen')).toBe(true); });
  it('audio tidak diintip (tetap lewat Detail)', () => { expect(peekAllowed('audio', false, 'touch')).toBe(false); });
  it('mode pilih-banyak: tidak membuka Quick Look (ketuk = pilih)', () => {
    expect(peekAllowed('photo', true, 'touch')).toBe(false);
    expect(peekAllowed('video', true, 'touch')).toBe(false);
  });
  it('mouse tidak diintip (PC tak berubah)', () => {
    expect(peekAllowed('photo', false, 'mouse')).toBe(false);
    expect(peekAllowed('video', false, 'mouse')).toBe(false);
  });
});

describe('R98: ambang Quick Look — cincin 1→2,5 dtk (koreksi spesifikasi 2026-11-25)', () => {
  it('cincin muncul pada ±1 detik', () => { expect(PEEK_RING_MS).toBe(1000); });
  it('Quick Look penuh terbuka pada 2,5 detik — cincin mengisi 1→2,5 dtk', () => {
    expect(PEEK_LOOK_MS).toBe(2500);
    expect(PEEK_LOOK_MS - PEEK_RING_MS).toBe(1500);
  });
  it('alias R93 kini menunjuk ambang baru (PEEK_MS = Quick Look; PEEK_MENU_MS = titik lepas dini)', () => {
    expect(PEEK_MS).toBe(PEEK_LOOK_MS);
    expect(PEEK_MENU_MS).toBe(PEEK_RING_MS);
  });
  it('ambang gerak: >12px sebelum cincin = menggulir', () => {
    expect(PEEK_MOVE_PX).toBeGreaterThan(0);
    expect(PEEK_MOVE_PX).toBeLessThanOrEqual(20);
  });
  it('cincin aktif lalu bergeser >48px = batal', () => {
    expect(PEEK_DRIFT_PX).toBeGreaterThan(PEEK_MOVE_PX);
    expect(PEEK_DRIFT_PX).toBeLessThanOrEqual(64);
  });
});
''')

# ---------- 3. src/lib/parallelsave.ts (BARU) ----------
tulis_baru('src/lib/parallelsave.ts', '''// R98: SIMPAN PARALEL — permintaan staf (2026-11-25): hasil take foto/video/
// audio bisa tersimpan ke internal aplikasi Ocami DAN/ATAU ter-unduh otomatis
// ke perangkat, supaya langsung bisa diedit di aplikasi pihak ketiga tanpa
// membuka galeri lalu mengunduh manual. Mode disimpan di localStorage
// ('sl.psave'); dibaca dari saveDraft (photos.ts). Unduhan yang gagal TIDAK
// boleh mengganggu penyimpanan internal.
// Mode 'device' (unduh saja, tanpa internal) menunggu penyambungan di sisi
// layar kamera (r99) karena harus melewati alur draf/penamaan.
export type ParallelSaveMode = 'internal' | 'both';

const KEY = 'sl.psave';

export function getParallelSaveMode(): ParallelSaveMode {
  try {
    const v = typeof localStorage !== 'undefined' ? localStorage.getItem(KEY) : null;
    return v === 'both' ? 'both' : 'internal';
  } catch { return 'internal'; }
}

export function setParallelSaveMode(m: ParallelSaveMode): void {
  try { if (typeof localStorage !== 'undefined') localStorage.setItem(KEY, m); } catch { /* penyimpanan tak tersedia */ }
}

export function parallelSaveLabel(m: ParallelSaveMode): string {
  return m === 'both' ? 'Internal + unduh otomatis' : 'Internal saja';
}

/** Ekstensi berkas unduhan menurut jenis/MIME. Murni — teruji unit. */
export function extFor(kind: 'photo' | 'video' | 'audio', mime?: string): string {
  const m = String(mime ?? '').split(';')[0].trim().toLowerCase();
  if (m === 'image/jpeg') return 'jpg';
  if (m === 'image/png') return 'png';
  if (m === 'image/webp') return 'webp';
  if (m === 'image/heic' || m === 'image/heif') return 'heic';
  if (m === 'video/mp4') return 'mp4';
  if (m === 'video/webm' || m === 'audio/webm') return 'webm';
  if (m === 'video/quicktime') return 'mov';
  if (m === 'audio/mp4' || m === 'audio/x-m4a' || m === 'audio/m4a') return 'm4a';
  if (m === 'audio/mpeg') return 'mp3';
  if (m === 'audio/wav' || m === 'audio/x-wav') return 'wav';
  if (m === 'audio/ogg') return 'ogg';
  return kind === 'photo' ? 'jpg' : kind === 'video' ? 'mp4' : 'm4a';
}

/** Nama berkas unduhan: ocami-<YYYYMMDD>-<HHmmss>-<jenis>.<ext>. Murni. */
export function parallelFileName(kind: 'photo' | 'video' | 'audio', date: Date = new Date(), mime?: string): string {
  const p = (n: number) => String(n).padStart(2, '0');
  const kata = kind === 'photo' ? 'foto' : kind === 'video' ? 'video' : 'suara';
  return `ocami-${date.getFullYear()}${p(date.getMonth() + 1)}${p(date.getDate())}-${p(date.getHours())}${p(date.getMinutes())}${p(date.getSeconds())}-${kata}.${extFor(kind, mime)}`;
}

/** Unduh blob ke perangkat lewat a[download] — gagal → false, tak pernah melempar. */
export async function autoDownloadBlob(blob: Blob, kind: 'photo' | 'video' | 'audio', mime?: string): Promise<boolean> {
  try {
    if (typeof document === 'undefined' || !document.createElement || !document.body) return false;
    const a = document.createElement('a');
    const url = URL.createObjectURL(blob);
    a.href = url;
    a.download = parallelFileName(kind, new Date(), mime ?? ((blob && blob.type) || undefined));
    a.rel = 'noopener';
    document.body.appendChild(a);
    a.click();
    setTimeout(() => { try { a.remove(); URL.revokeObjectURL(url); } catch { /* sudah bersih */ } }, 4000);
    return true;
  } catch { return false; }
}
''')

# ---------- 4. tests/r98-lapangan.test.ts (BARU) ----------
tulis_baru('tests/r98-lapangan.test.ts', '''// R98: uji lapangan — Quick Look cincin 1→2,5 dtk, Simpan Paralel,
// preferensi keyboard (tinggi/apung), naik versi 2.94.
import { describe, expect, it } from 'vitest';
import { PEEK_DRIFT_PX, PEEK_LOOK_MS, PEEK_MOVE_PX, PEEK_RING_MS, peekAllowed } from '../src/lib/quicklook';
import { extFor, getParallelSaveMode, parallelFileName, setParallelSaveMode } from '../src/lib/parallelsave';
import { isTextEntryEl, readKbdPref, writeKbdPref } from '../src/lib/kbd';
import { APP_VERSION } from '../src/lib/settings';

describe('R98 — Quick Look: ambang baru', () => {
  it('cincin ±1 dtk; Quick Look 2,5 dtk; durasi isi 1,5 dtk', () => {
    expect(PEEK_RING_MS).toBe(1000);
    expect(PEEK_LOOK_MS).toBe(2500);
    expect(PEEK_LOOK_MS - PEEK_RING_MS).toBe(1500);
  });
  it('gerak dini >12px membatalkan; geser saat cincin >48px membatalkan', () => {
    expect(PEEK_MOVE_PX).toBe(12);
    expect(PEEK_DRIFT_PX).toBe(48);
  });
  it('gerbang tak berubah: foto/video boleh; audio/mode-pilih/mouse tidak', () => {
    expect(peekAllowed('photo', false, 'touch')).toBe(true);
    expect(peekAllowed('video', false, 'pen')).toBe(true);
    expect(peekAllowed('audio', false, 'touch')).toBe(false);
    expect(peekAllowed('photo', true, 'touch')).toBe(false);
    expect(peekAllowed('photo', false, 'mouse')).toBe(false);
  });
});

describe('R98 — Simpan Paralel', () => {
  it('mode bawaan = internal (perilaku lama)', () => { expect(getParallelSaveMode()).toBe('internal'); });
  const adaLS = typeof localStorage !== 'undefined';
  (adaLS ? it : it.skip)('putar-balik mode both lalu kembali internal', () => {
    setParallelSaveMode('both');
    expect(getParallelSaveMode()).toBe('both');
    setParallelSaveMode('internal');
    expect(getParallelSaveMode()).toBe('internal');
  });
  it('extFor menurut MIME (jpg/png/mp4/webm/m4a; fallback per jenis)', () => {
    expect(extFor('photo', 'image/jpeg')).toBe('jpg');
    expect(extFor('photo', 'image/png')).toBe('png');
    expect(extFor('video', 'video/mp4')).toBe('mp4');
    expect(extFor('video', 'video/webm')).toBe('webm');
    expect(extFor('audio', 'audio/mp4')).toBe('m4a');
    expect(extFor('photo')).toBe('jpg');
    expect(extFor('video')).toBe('mp4');
    expect(extFor('audio')).toBe('m4a');
  });
  it('parallelFileName: ocami-<tgl>-<jam>-<jenis>.<ext>', () => {
    const d = new Date(2026, 10, 25, 9, 5, 1);
    expect(parallelFileName('photo', d, 'image/jpeg')).toBe('ocami-20261125-090501-foto.jpg');
    expect(parallelFileName('video', d, 'video/webm')).toBe('ocami-20261125-090501-video.webm');
    expect(parallelFileName('audio', d)).toBe('ocami-20261125-090501-suara.m4a');
  });
});

describe('R98 — Keyboard: preferensi & daftar non-teks diperluas', () => {
  it('type date/month/week/time/datetime-local kini non-teks (papan tak muncul untuk pemilih native)', () => {
    for (const t of ['date', 'month', 'week', 'time', 'datetime-local']) {
      expect(isTextEntryEl({ tagName: 'input', type: t })).toBe(false);
    }
    expect(isTextEntryEl({ tagName: 'input', type: 'text' })).toBe(true);
  });
  it('readKbdPref bawaan: normal & tidak apung', () => {
    const p = readKbdPref();
    expect(p.tinggi).toBe('normal');
    expect(p.apung).toBe(false);
  });
  const adaLS = typeof localStorage !== 'undefined';
  (adaLS ? it : it.skip)('writeKbdPref → readKbdPref putar-balik', () => {
    writeKbdPref({ tinggi: 'tinggi', apung: true });
    const p = readKbdPref();
    expect(p.tinggi).toBe('tinggi');
    expect(p.apung).toBe(true);
    writeKbdPref({ tinggi: 'normal', apung: false });
  });
});

it('R98 — versi aplikasi naik ke 2.94', () => { expect(APP_VERSION).toBe('2.94'); });
''')

# ---------- 5. kbd.ts — KOKOH + PREFERENSI (tinggi/apung) ----------
ganti('src/lib/kbd.ts', '''const INPUT_NON_TEKS = new Set([
  'checkbox', 'radio', 'file', 'range', 'hidden',
  'button', 'submit', 'reset', 'image', 'color',
]);''', '''const INPUT_NON_TEKS = new Set([
  'checkbox', 'radio', 'file', 'range', 'hidden',
  'button', 'submit', 'reset', 'image', 'color',
  'date', 'month', 'week', 'time', 'datetime-local', // R98: pemilih native, bukan papan teks
]);''', 'kbd: INPUT_NON_TEKS diperluas (date/time)')

ganti('src/lib/kbd.ts', '''export const PIN_CHARSET = /^[0-9.]$/;''', '''export const PIN_CHARSET = /^[0-9.]$/;

// ---- R98: preferensi papan (tinggi + mode apung; localStorage 'sl.kbdpref') ----
export interface KbdPref { tinggi: 'rendah' | 'normal' | 'tinggi'; apung: boolean }
export function readKbdPref(): KbdPref {
  try {
    const s = typeof localStorage !== 'undefined' ? localStorage.getItem('sl.kbdpref') : null;
    if (s) {
      const j = JSON.parse(s) as Partial<KbdPref>;
      return { tinggi: j.tinggi === 'rendah' || j.tinggi === 'tinggi' ? j.tinggi : 'normal', apung: j.apung === true };
    }
  } catch { /* penyimpanan tak tersedia */ }
  return { tinggi: 'normal', apung: false };
}
export function writeKbdPref(p: KbdPref): void {
  try { if (typeof localStorage !== 'undefined') localStorage.setItem('sl.kbdpref', JSON.stringify(p)); } catch { /* opsional */ }
}''', 'kbd: readKbdPref/writeKbdPref')

ganti('src/lib/kbd.ts', '''  const netralkan = (el: any): void => {
    if (!isTextEntryEl(el) || el.disabled || el.readOnly) return;''', '''  const netralkan = (el: any): void => {
    // R98: contenteditable juga dinetralkan (keyboard Android tak boleh naik),
    // tapi TIDAK dibuka papan sendiri (nilainya tak bisa ditulis lewat setter).
    const ce = typeof el.getAttribute === 'function' && el.getAttribute('contenteditable') === 'true';
    if (!ce && (!isTextEntryEl(el) || el.disabled || el.readOnly)) return;''', 'kbd: netralkan ikut contenteditable')

ganti('src/lib/kbd.ts', '''  let jedaUlang: any = null;
  let intervalUlang: any = null;''', '''  let jedaUlang: any = null;
  let intervalUlang: any = null;

  // R98: terapkan preferensi papan (tinggi/apung) ke elemen root papan.
  const terapkanPrefer = (r: any): void => {
    try {
      const pr = readKbdPref();
      r.className = 'kbd' + (pr.apung ? ' apung' : '') + (pr.tinggi === 'rendah' ? ' t-rendah' : pr.tinggi === 'tinggi' ? ' t-tinggi' : '');
    } catch { /* biarkan bawaan */ }
  };''', 'kbd: terapkanPrefer')

ganti('src/lib/kbd.ts', '''    root.className = 'kbd';''', '''    root.className = 'kbd';
    terapkanPrefer(root); // R98: kelas tinggi/apung sejak penciptaan''', 'kbd: buatUi terapkan preferensi')

ganti('src/lib/kbd.ts', '''    const grid = doc.createElement('div');
    root.appendChild(grid);
    doc.body.appendChild(root);
    ui = { root, grid };''', '''    const grid = doc.createElement('div');
    root.appendChild(grid);
    // R98: gagang seret — hanya tampil pada mode apung; anak KEDUA agar
    // kisi tetap anak pertama (struktur lama tak berubah).
    const grip = doc.createElement('div');
    grip.className = 'kbdgrip';
    grip.setAttribute('aria-label', 'Seret keyboard');
    grip.addEventListener('pointerdown', (ev: any) => {
      try {
        if (ev && typeof ev.preventDefault === 'function') ev.preventDefault();
        const rr = typeof root.getBoundingClientRect === 'function' ? root.getBoundingClientRect() : null;
        if (!rr) return;
        const sx = ev.clientX || 0, sy = ev.clientY || 0;
        root.style.transform = 'none';
        root.style.left = rr.left + 'px';
        root.style.top = rr.top + 'px';
        root.style.bottom = 'auto';
        const move = (e2: any): void => {
          try {
            root.style.left = (rr.left + (e2.clientX || 0) - sx) + 'px';
            root.style.top = (rr.top + (e2.clientY || 0) - sy) + 'px';
          } catch { /* diabaikan */ }
        };
        const up = (): void => {
          doc.removeEventListener('pointermove', move, true);
          doc.removeEventListener('pointerup', up, true);
        };
        doc.addEventListener('pointermove', move, true);
        doc.addEventListener('pointerup', up, true);
      } catch { /* lingkungan uji */ }
    });
    root.appendChild(grip);
    doc.body.appendChild(root);
    ui = { root, grid };''', 'kbd: gagang seret (mode apung)')

ganti('src/lib/kbd.ts', '''    ui.root.removeAttribute('hidden');''', '''    terapkanPrefer(ui.root); // R98: baca ulang preferensi tiap kolom difokuskan
    ui.root.removeAttribute('hidden');''', 'kbd: tampil baca ulang preferensi')

ganti('src/lib/kbd.ts', '''  const onFocusOut = (ev: any): void => {
    const ke = ev && ev.relatedTarget;
    if (ke && isTextEntryEl(ke)) return; // focusin berikutnya yang mengurus
    if (aktif) sembunyi();
  };''', '''  const onFocusOut = (ev: any): void => {
    const ke = ev && ev.relatedTarget;
    if (ke && isTextEntryEl(ke)) return; // focusin berikutnya yang mengurus
    if (aktif) sembunyi();
  };

  // R98: pra-fokus (pointerdown fase tangkap) — pasang inputmode=none SEBELUM
  // fokus masuk; menutup celah kolom baru dirender lalu langsung disentuh.
  const onPraFokus = (ev: any): void => {
    const el = ev && ev.target;
    if (el && isTextEntryEl(el) && !el.disabled && !el.readOnly) netralkan(el);
  };''', 'kbd: onPraFokus')

ganti('src/lib/kbd.ts', '''  doc.addEventListener('focusin', onFocusIn, true);
  doc.addEventListener('focusout', onFocusOut, true);''', '''  doc.addEventListener('focusin', onFocusIn, true);
  doc.addEventListener('focusout', onFocusOut, true);
  doc.addEventListener('pointerdown', onPraFokus, true); // R98: GBoard tak sempat naik''', 'kbd: pasang pra-fokus')

ganti('src/lib/kbd.ts', '''    doc.removeEventListener('focusin', onFocusIn, true);
    doc.removeEventListener('focusout', onFocusOut, true);''', '''    doc.removeEventListener('focusin', onFocusIn, true);
    doc.removeEventListener('focusout', onFocusOut, true);
    doc.removeEventListener('pointerdown', onPraFokus, true);''', 'kbd: bongkar pra-fokus')

ganti('src/lib/kbd.ts', '''      for (const m of daftar ?? []) {
        if (!m || m.type !== 'childList') continue;''', '''      for (const m of daftar ?? []) {
        if (!m) continue;
        if (m.type === 'attributes') { // R98: atribut dikembalikan pihak lain (remount dsb.) → paksa ulang inputmode=none
          const n: any = m.target;
          if (n && n.nodeType === 1) netralkan(n);
          continue;
        }
        if (m.type !== 'childList') continue;''', 'kbd: observer tangani atribut')

ganti('src/lib/kbd.ts', '''    pengamat.observe(doc.body, { childList: true, subtree: true });''', '''    pengamat.observe(doc.body, { childList: true, subtree: true, attributes: true, attributeFilter: ['inputmode', 'contenteditable'] }); // R98: atribut ikut diawasi''', 'kbd: observe atribut')

# ---------- 6. GalleryScreen.tsx — CELL: cincin + rute lepas ----------
s = rd('src/screens/GalleryScreen.tsx')
n_imp = s.count('lib/quicklook')
if n_imp != 1:
    print(f"  -- [GAGAL] GalleryScreen: import quicklook {n_imp}x (harus 1)"); GAGAL[0] = True
else:
    m = re.search(r"import\s*\{[^}]*\}\s*from\s*['\"]\.\./lib/quicklook['\"];?", s)
    if not m:
        print('  -- [GAGAL] GalleryScreen: baris import quicklook tak dikenali'); GAGAL[0] = True
    else:
        s = s[:m.start()] + "import { PEEK_DRIFT_PX, PEEK_LOOK_MS, PEEK_MOVE_PX, PEEK_RING_MS, peekAllowed } from '../lib/quicklook'; // R98: ambang baru — cincin 1→2,5 dtk" + s[m.end():]
        wr('src/screens/GalleryScreen.tsx', s)
        print('  [OK] GalleryScreen: import quicklook diperbarui')

ganti('src/screens/GalleryScreen.tsx', '''  const longFired = useRef(false);''', '''  const longFired = useRef(false);
  // R98: cincin progres (muncul ±1 dtk, penuh 2,5 dtk) — lihat .peckring di app.css
  const ringHidup = useRef(false);
  const [ringTampil, setRingTampil] = useState(false);''', 'Gallery: state cincin')

ganti('src/screens/GalleryScreen.tsx', '''        longFired.current = false;
        if (!onPeek || !onPeekMenu || !peekAllowed(p.kind, selMode, e.pointerType)) return;''', '''        longFired.current = false;
        ringHidup.current = false;
        if (!onPeek || !onPeekMenu || !peekAllowed(p.kind, selMode, e.pointerType)) return;''', 'Gallery: reset cincin di pointerdown')

ganti('src/screens/GalleryScreen.tsx', '''        tPeek.current = window.setTimeout(() => {
          tPeek.current = null;
          longFired.current = true;
          const sp = startPos.current;
          onPeek(p, sp?.x ?? 0, sp?.y ?? 0);
          try { navigator.vibrate?.(12); } catch { /* iPhone tak punya getar — diam saja */ }
        }, PEEK_MS);''', '''        tPeek.current = window.setTimeout(() => { // R98: ±1 dtk — cincin muncul & mulai mengisi
          tPeek.current = null;
          if (longFired.current) return;
          ringHidup.current = true;
          setRingTampil(true);
          try { navigator.vibrate?.(10); } catch { /* iPhone tak punya getar */ }
        }, PEEK_RING_MS);''', 'Gallery: timer cincin 1 dtk')

ganti('src/screens/GalleryScreen.tsx', '''        tMenu.current = window.setTimeout(() => {
          tMenu.current = null;
          const s = startPos.current;
          onPeekMenu(p, s?.x ?? 0, s?.y ?? 0);
        }, PEEK_MENU_MS);''', '''        tMenu.current = window.setTimeout(() => { // R98: 2,5 dtk — Quick Look penuh: pratinjau + aksi cepat
          tMenu.current = null;
          longFired.current = true;
          ringHidup.current = false;
          setRingTampil(false);
          const sp = startPos.current;
          onPeek(p, sp?.x ?? 0, sp?.y ?? 0);
          onPeekMenu(p, sp?.x ?? 0, sp?.y ?? 0);
        }, PEEK_LOOK_MS);''', 'Gallery: Quick Look 2,5 dtk')

ganti('src/screens/GalleryScreen.tsx', '''      onPointerMove={(e) => {
        if (tPeek.current == null || !startPos.current) return;
        const dx = e.clientX - startPos.current.x, dy = e.clientY - startPos.current.y;
        if (dx * dx + dy * dy > PEEK_MOVE_PX * PEEK_MOVE_PX) clearHold(); // bergeser = maksud menggulir
      }}''', '''      onPointerMove={(e) => {
        if ((tPeek.current == null && tMenu.current == null) || !startPos.current) return;
        const dx = e.clientX - startPos.current.x, dy = e.clientY - startPos.current.y;
        const jauh = dx * dx + dy * dy;
        if (!ringHidup.current && jauh > PEEK_MOVE_PX * PEEK_MOVE_PX) clearHold(); // bergeser = maksud menggulir
        else if (ringHidup.current && jauh > PEEK_DRIFT_PX * PEEK_DRIFT_PX) { clearHold(); setRingTampil(false); ringHidup.current = false; } // R98: geser jauh saat cincin = batal
      }}''', 'Gallery: gerak batal')

ganti('src/screens/GalleryScreen.tsx', '''      onPointerUp={clearHold}
      onPointerCancel={clearHold}''', '''      onPointerUp={(e) => { // R98: lepas pada 1–2,5 dtk → menu klik-kanan biasa
        const sudahCincin = ringHidup.current;
        clearHold();
        setRingTampil(false);
        ringHidup.current = false;
        if (sudahCincin && !longFired.current) {
          longFired.current = true;
          onPeekMenu(p, e.clientX, e.clientY);
        }
      }}
      onPointerCancel={() => { clearHold(); setRingTampil(false); ringHidup.current = false; }}''', 'Gallery: rute lepas → menu')

# SVG cincin — sisip sebelum kemunculan PERTAMA selcheck (Cell)
s = rd('src/screens/GalleryScreen.tsx')
anchor_sel = "      {selMode && <span className={`selcheck ${selected ? 'on' : ''}`}>{selected ? '✓' : ''}</span>}"
idx = s.find(anchor_sel)
if idx < 0:
    print('  -- [GAGAL] Gallery: baris selcheck tak ditemukan'); GAGAL[0] = True
else:
    ring_line = '      {ringTampil && <svg className="peckring" viewBox="0 0 44 44" aria-hidden="true"><circle className="pr-bg" cx="22" cy="22" r="18" /><circle className="pr-fg" cx="22" cy="22" r="18" /></svg>}'
    s = s[:idx] + ring_line + "\n" + s[idx:]
    wr('src/screens/GalleryScreen.tsx', s)
    print('  [OK] Gallery: SVG cincin disisipkan di Cell')

# ---------- 7. photos.ts — kaitan Simpan Paralel ----------
ganti('src/lib/photos.ts', '''import { IMPORT_AUDIO_MIMES, normalizeAudioMime } from './audiostudio';''', '''import { IMPORT_AUDIO_MIMES, normalizeAudioMime } from './audiostudio';
import { autoDownloadBlob, getParallelSaveMode } from './parallelsave'; // R98: simpan paralel (unduh otomatis ke perangkat)''', 'photos: import parallelsave')

ganti('src/lib/photos.ts', '''  const loc = await putBlob(id, blob);''', '''  const loc = await putBlob(id, blob);
  // R98: SIMPAN PARALEL — bila staf memilih "Internal + unduh otomatis" di
  // Pengaturan, berkas sekalian ter-unduh ke perangkat (a[download], nama
  // ocami-<tgl>-<jenis>.<ext>). Gagal unduh TIDAK boleh mengganggu simpan.
  try { if (getParallelSaveMode() === 'both') void autoDownloadBlob(blob, kind, blob.type).catch(() => { /* unduhan gagal — simpan tetap jalan */ }); } catch { /* diam */ }''', 'photos: kaitan unduh paralel')

# ---------- 8. settings.ts — versi 2.94 ----------
s = rd('src/lib/settings.ts')
if s.count("APP_VERSION = '2.92'") != 1:
    print('  -- [GAGAL] settings: APP_VERSION 2.92 tak unik'); GAGAL[0] = True
else:
    s = s.replace("APP_VERSION = '2.92'", "APP_VERSION = '2.94'", 1)
    s = '// R98: QUICK LOOK TAHAN 2,5 DTK (cincin progres 1→2,5 dtk; lepas dini = menu klik-kanan; tahan penuh = pratinjau + aksi cepat yang sama dengan menu) + SIMPAN PARALEL (internal Ocami + unduh otomatis ke perangkat — BARU src/lib/parallelsave.ts, kait di saveDraft, pilihan seksi baru Pengaturan) + KEYBOARD KOKOH (inputmode=none dipaksa ulang lewat MutationObserver-atribut + netralisasi pra-fokus pointerdown; type date/time kini non-teks; contenteditable ikut dinetralkan) + TINGGI KEYBOARD & MODE APUNG (localStorage sl.kbdpref; berlaku juga papan angka/PIN; seksi baru Pengaturan). tests/quicklook.test.ts ditulis ulang + BARU tests/r98-lapangan.test.ts. Versi 2.92 → 2.94.\n' + s
    wr('src/lib/settings.ts', s)
    print('  [OK] settings: versi 2.92 → 2.94 + catatan R98')

# ---------- 9. SettingsScreen.tsx — 2 kartu R98 ----------
def suntik():
    p = 'src/screens/SettingsScreen.tsx'
    s = rd(p)
    if 'ParallelSaveCard' in s:
        print('  ..  SettingsScreen sudah disuntik R98 — dilewati'); return
    d = 'export function SettingsScreen'
    if s.count(d) != 1:
        print(f'  -- [GAGAL] SettingsScreen: penanda fungsi {s.count(d)}x'); GAGAL[0] = True; return
    lines = s.split('\n')
    imp_idx = None
    for i in range(min(80, len(lines))):
        if lines[i].startswith('import '): imp_idx = i
    if imp_idx is None:
        print('  -- [GAGAL] SettingsScreen: baris import tak ditemukan'); GAGAL[0] = True; return
    idx_def = next(i for i, l in enumerate(lines) if l.startswith(d))
    idx_sec = None
    for i in range(idx_def, len(lines)):
        for marker in ('<section', '<h2', '<h3'):
            if marker in lines[i]: idx_sec = i; break
        if idx_sec is not None: break
    if idx_sec is None:
        for i in range(idx_def, len(lines)):
            if 'return (' in lines[i]:
                for j in range(i + 1, min(i + 6, len(lines))):
                    if re.match(r'\s*<(div|main|section)[\s>]', lines[j]): idx_sec = j + 1; break
                break
    if idx_sec is None:
        print('  -- [GAGAL] SettingsScreen: titik suntik tak ditemukan'); GAGAL[0] = True; return
    if DRY:
        print(f"  [OK] (cek) SettingsScreen: titik suntik = baris {idx_sec + 1} ('{lines[idx_sec].strip()[:44]}…')"); return
    lines.insert(imp_idx + 1, "import { getParallelSaveMode, setParallelSaveMode, type ParallelSaveMode } from '../lib/parallelsave'; // R98: simpan paralel")
    lines.insert(imp_idx + 2, "import { readKbdPref, writeKbdPref, type KbdPref } from '../lib/kbd'; // R98: preferensi keyboard")
    KARTU = '''// ===== R98: kartu Pengaturan swasembada (localStorage sendiri, tanpa state React) =====
function ParallelSaveCard() {
  const mode = getParallelSaveMode();
  const pilih = (v: ParallelSaveMode) => (ev: any) => {
    setParallelSaveMode(v);
    const wrap = ev && ev.currentTarget ? ev.currentTarget.parentElement : null;
    if (wrap && typeof wrap.querySelectorAll === 'function') {
      wrap.querySelectorAll('button').forEach((b: any) => {
        if (b && b.style) b.style.outline = b.dataset && b.dataset.psel === v ? '2px solid #4da3ff' : 'none';
      });
    }
  };
  return (
    <section style={{ marginTop: 14 }}>
      <h3 style={{ margin: '0 0 6px' }}>Simpan paralel</h3>
      <p className="hint" style={{ margin: '0 0 8px' }}>Hasil foto / video / suara tetap tersimpan ke internal Ocami dan bisa sekalian ter-unduh otomatis ke perangkat — siap langsung diedit di aplikasi lain, tanpa buka galeri lalu unduh manual.</p>
      <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
        {([['internal', 'Internal saja'], ['both', 'Internal + unduh otomatis']] as [ParallelSaveMode, string][]).map(([v, l]) => (
          <button key={v} type="button" className="btn" data-psel={v} style={{ outline: mode === v ? '2px solid #4da3ff' : 'none', outlineOffset: 2 }} onClick={pilih(v)}>{l}</button>
        ))}
      </div>
    </section>
  );
}
function KbdPrefCard() {
  const pref = readKbdPref();
  const ubah = (p: Partial<KbdPref>, kunci: string) => (ev: any) => {
    writeKbdPref({ ...readKbdPref(), ...p });
    const wrap = ev && ev.currentTarget ? ev.currentTarget.parentElement : null;
    if (wrap && typeof wrap.querySelectorAll === 'function') {
      wrap.querySelectorAll('button').forEach((b: any) => {
        if (b && b.style) b.style.outline = b.dataset && b.dataset.kpref === kunci ? '2px solid #4da3ff' : 'none';
      });
    }
  };
  return (
    <section style={{ marginTop: 14 }}>
      <h3 style={{ margin: '0 0 6px' }}>Keyboard aplikasi</h3>
      <p className="hint" style={{ margin: '0 0 4px' }}>Tinggi tombol dan mode apung (berlaku juga untuk papan angka/PIN). Perubahan aktif saat kolom difokuskan berikutnya.</p>
      <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
        {([['rendah', 'Rendah'], ['normal', 'Normal'], ['tinggi', 'Tinggi']] as [KbdPref['tinggi'], string][]).map(([v, l]) => (
          <button key={v} type="button" className="btn" data-kpref={`t:${v}`} style={{ outline: pref.tinggi === v ? '2px solid #4da3ff' : 'none', outlineOffset: 2 }} onClick={ubah({ tinggi: v }, `t:${v}`)}>{l}</button>
        ))}
        <button type="button" className="btn" data-kpref="a:ya" style={{ outline: pref.apung ? '2px solid #4da3ff' : 'none', outlineOffset: 2 }} onClick={ubah({ apung: true }, 'a:ya')}>Mode apung</button>
        <button type="button" className="btn" data-kpref="a:tidak" style={{ outline: !pref.apung ? '2px solid #4da3ff' : 'none', outlineOffset: 2 }} onClick={ubah({ apung: false }, 'a:tidak')}>Dock bawah</button>
      </div>
    </section>
  );
}
'''
    idx_def = next(i for i, l in enumerate(lines) if l.startswith(d))
    lines.insert(idx_def, KARTU)
    K = len(KARTU.split('\n'))
    idx_sec += 2 + K
    indent = re.match(r'[ \t]*', lines[idx_sec]).group(0)
    lines.insert(idx_sec, indent + '<ParallelSaveCard />')
    lines.insert(idx_sec + 1, indent + '<KbdPrefCard />')
    wr(p, '\n'.join(lines))
    print('  [OK] SettingsScreen: 2 kartu R98 + 2 import disuntik')
suntik()

# ---------- 10. app.css — blok R98 ----------
css = rd('src/styles/app.css')
if 'peckring' in css:
    print('  ..  app.css sudah punya blok R98 — dilewati')
else:
    wr('src/styles/app.css', css + '''

/* ===== R98: cincin Quick Look (tahan 1→2,5 dtk) + preferensi keyboard ===== */
.peckring { position: absolute; inset: 0; margin: auto; width: 44px; height: 44px; pointer-events: none; z-index: 6; transform: rotate(-90deg); }
.peckring .pr-bg { fill: none; stroke: rgba(0, 0, 0, 0.55); stroke-width: 5; }
.peckring .pr-fg { fill: none; stroke: #4da3ff; stroke-width: 5; stroke-linecap: round; stroke-dasharray: 113; stroke-dashoffset: 113; animation: peckfill 1.5s linear forwards; }
@keyframes peckfill { from { stroke-dashoffset: 113; } to { stroke-dashoffset: 0; } }
.kbd.apung { left: 50%; transform: translateX(-50%); bottom: 14px; width: min(94vw, 560px); border-radius: 16px; box-shadow: 0 12px 32px rgba(0, 0, 0, 0.4); padding-top: 18px; }
.kbdgrip { display: none; position: absolute; top: 4px; left: 50%; transform: translateX(-50%); width: 64px; height: 8px; border-radius: 6px; background: rgba(128, 128, 128, 0.6); cursor: grab; touch-action: none; }
.kbd.apung .kbdgrip { display: block; }
.kbd.t-rendah .kbdk { height: 34px; }
.kbd.t-tinggi .kbdk { height: 58px; }
''')
    print('  [OK] app.css + blok R98 (cincin + tinggi/apung)')

# ---------- 11. uji lama yang memegang versi → 2.94 ----------
for t in glob.glob('tests/*.test.ts') + glob.glob('tests/*.test.tsx'):
    if t == 'tests/quicklook.test.ts': continue
    ts = rd(t)
    if "'2.92'" in ts or '"2.92"' in ts:
        wr(t, ts.replace("'2.92'", "'2.94'").replace('"2.92"', '"2.94"'))
        print(f'  [OK] {t}: rujukan versi 2.92 → 2.94')

# ---------- 12. sw.js — naik versi (upaya terbaik) ----------
for sw in ['sw.js', 'public/sw.js']:
    if not os.path.isfile(sw): continue
    ss = rd(sw)
    mm = re.search(r"(const\s+(?:VERSION|CACHE_VERSION|SW_VERSION|CACHE_VER|CACHE)\s*=\s*['\\\"]?v?)(\d+)", ss)
    if not mm:
        print(f'  ..  {sw}: penanda versi tak dikenali — dilewati (shell R70 tetap auto-refresh)'); continue
    if DRY:
        print(f'  [OK] (cek) {sw}: versi {mm.group(2)} → {int(mm.group(2)) + 1}'); continue
    if not os.path.isfile('scripts/patch-backups/sw.js.r98'):
        shutil.copy(sw, 'scripts/patch-backups/sw.js.r98')
    wr(sw, ss[:mm.start(2)] + str(int(mm.group(2)) + 1) + ss[mm.end(2):])
    print(f'  [OK] {sw}: versi {mm.group(2)} → {int(mm.group(2)) + 1}')

if GAGAL[0]:
    print('  == PRECHECK/PATCH GAGAL — tidak ada berkas yang rusak (mode kering tidak menulis) ==')
    sys.exit(1)
print('  == SELESAI ==')
PYEOF

inf "[0b] precheck anchor (dry-run — tidak menulis apa pun)…"
python3 /tmp/r98-patch.py --cek || { bad "PRECHECK GAGAL — pohon tidak cocok dengan anchor. Tidak ada yang diubah. Kirim blok ini ke asisten."; exit 1; }
ok "[0b] semua anchor precheck cocok"

echo; echo "  [0c] vitest dasar (pohon sebelum disentuh)…"
timeout 420 npm test > /tmp/r98-baseline.log 2>&1; RC=$?
sed 's/\x1b\[[0-9;]*m//g' /tmp/r98-baseline.log | tail -4 | sed 's/^/    /'
[ $RC -ne 0 ] && { bad "vitest dasar MERAH — jangan patch. Jalankan r97-repair dulu."; exit 1; }
ok "[0c] dasar hijau"

# ---------------- [1] cadangan ----------------
mkdir -p "$BAK" "$PBDIR"
TARF=(src tests package.json); [ -f sw.js ] && TARF+=(sw.js)
tar czf "$BAK/tree.tgz" "${TARF[@]}" || { bad "cadangan gagal — berhenti"; exit 1; }
for f in "${SENTUH[@]}"; do
  b="$PBDIR/$(basename "$f").r98"
  [ -f "$f" ] && [ ! -f "$b" ] && cp "$f" "$b"
done
ok "[1] cadangan siap :: $BAK/tree.tgz + scripts/patch-backups/*.r98 (keep-first)"

# ---------------- [2] patch ----------------
python3 /tmp/r98-patch.py || { bad "PATCH GAGAL — auto-restore…"; pulihkan; exit 1; }
ok "[2] semua patch R98 diterapkan"
node /root/r98-tscfix2.js || true

# ---------------- [3] vitest ----------------
echo "  [3] vitest (WAJIB hijau)…"
timeout 420 npm test > /tmp/r98-vitest.log 2>&1; RC=$?
sed 's/\x1b\[[0-9;]*m//g' /tmp/r98-vitest.log | tail -6 | sed 's/^/    /'
if [ $RC -ne 0 ]; then bad "vitest MERAH — AUTO-RESTORE"; sed 's/\x1b\[[0-9;]*m//g' /tmp/r98-vitest.log | grep -E 'FAIL|✕|×' | head -12 | sed 's/^/    /'; pulihkan; exit 1; fi
ok "[3] vitest HIJAU"

# ---------------- [4] build ----------------
echo "  [4] build (tsc×2 + vite)…"
timeout 480 npm run build > /tmp/r98-build.log 2>&1; RC=$?
sed 's/\x1b\[[0-9;]*m//g' /tmp/r98-build.log | tail -5 | sed 's/^/    /'
if [ $RC -ne 0 ]; then bad "BUILD MERAH — AUTO-RESTORE"; sed 's/\x1b\[[0-9;]*m//g' /tmp/r98-build.log | grep -E 'error|Error' | head -10 | sed 's/^/    /'; pulihkan; exit 1; fi
ok "[4] build HIJAU"

# ---------------- [5] deploy ----------------
echo "  [5] deploy wrangler…"
timeout 300 ./node_modules/.bin/wrangler deploy > /tmp/r98-deploy.log 2>&1; RC=$?
sed 's/\x1b\[[0-9;]*m//g' /tmp/r98-deploy.log | tail -6 | sed 's/^/    /'
if [ $RC -ne 0 ]; then bad "DEPLOY GAGAL — live masih 2.92; pohon di-auto-restore"; pulihkan; exit 1; fi
ok "[5] deploy terkirim"

# ---------------- [6] verifikasi live ----------------
echo "  [6] verifikasi live $BASE_URL…"
KODE=$(curl -s -o /dev/null -w '%{http_code}' --max-time 30 "$BASE_URL/")
HTML=$(curl -s --max-time 30 "$BASE_URL/")
V94=0; VEK=""
for a in $(printf '%s\n' "$HTML" | grep -oE 'assets/[A-Za-z0-9_.-]+\.js' | sort -u | head -16); do
  curl -s --max-time 25 "$BASE_URL/$a" | grep -q '2\.94' && { V94=1; VEK="$a"; break; }
done
RCSS=0
for a in $(printf '%s\n' "$HTML" | grep -oE 'assets/[A-Za-z0-9_.-]+\.css' | sort -u | head -6); do
  curl -s --max-time 25 "$BASE_URL/$a" | grep -q 'peckring' && { RCSS=1; break; }
done
if [ "$KODE" != "200" ] || [ "$V94" != "1" ]; then
  bad "verifikasi GAGAL (http=$KODE · 2.94=$V94) — ROLLBACK ke 2.92"
  gulir_balik; exit 1
fi
ok "[6] live 2.94 terverifikasi ($VEK$( [ $RCSS = 1 ] && echo ' · CSS cincring OK' || echo ' · CSS tak terbaca (non-fatal)'))"

# ---------------- [7] laporan ----------------
hr
ok "R98 SELESAI — live $BASE_URL = 2.94"
echo "  Yang baru:"
echo "   • Quick Look: tahan kartu → cincin ±1 dtk, mengisi sampai 2,5 dtk;"
echo "     LEPAS 1–2,5 dtk → menu klik-kanan biasa; TAHAN penuh 2,5 dtk →"
echo "     pratinjau besar + aksi cepat (menu yang sama: Buka/Ubah/Bagikan/…)"
echo "   • Simpan Paralel: Pengaturan → 'Simpan paralel' (Internal saja /"
echo "     Internal + unduh otomatis); take foto/video/suara langsung ter-unduh"
echo "     ke perangkat (ocami-<tgl>-<jenis>.<ext>)"
echo "   • Keyboard kokoh anti-GBoard: netralisasi pra-fokus + pengawasan"
echo "     atribut; papan angka ikut; tinggi Rendah/Normal/Tinggi + mode apung"
echo "     (bisa diseret) — Pengaturan → 'Keyboard aplikasi'"
echo
echo "  Uji di HP: (1) tahan kartu foto lihat cincin → lepas = menu; (2) tahan"
echo "  2,5 dtk penuh = Quick Look + aksi; (3) Pengaturan aktifkan 'Internal +"
echo "  unduh otomatis' lalu ambil foto → cek folder Unduhan; (4) ketik di kolom"
echo "  apa pun — GBoard tidak boleh muncul; (5) coba tinggi/mode apung keyboard."
echo "  PWA: tutup-buka aplikasi (shell R70 auto-refresh ±30 menit)."
echo
exit 0
