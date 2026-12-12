#!/usr/bin/env bash
# =====================================================================
#  r96 v2 — KEYBOARD NYAMAN + MENU LINGKAR (usulan staf lapangan 2026-11-24)
#  ---------------------------------------------------------------------
#  3 permintaan staf, SEMUA murni sisi klien (tanpa D1/manifest/SW/APK):
#   (A) SETELAN PAPAN KETIK  : bilah pegangan di atas papan Ocami (papan
#       TEKS maupun ANGKA/PIN) — tombol ⚙ membuka panel pengaturan:
#       slider TINGGI (18-44% tinggi layar) + mode MELAYANG: Ya/Tidak.
#       Saat melayang, papan bisa DISERET pegangannya ke mana saja.
#       Tersimpan per perangkat (localStorage 'sl.kbd').
#   (B) SATU KEYBOARD SAJA    : kolom isian dinetralkan (inputmode=none)
#       sejak POINTERDOWN — sebelum fokus lahir — keyboard Android TIDAK
#       PERNAH terpanggil; papan Ocami tampil SEKETIKA di fase tekan;
#       kolom autoFocus yang keburu membuka keyboard Android di-blur
#       lalu difokuskan ulang (keyboard OS menutup sendiri).
#   (C) MENU LINGKAR          : tahan kartu foto/video ±2 detik — cincin
#       progres mengisi di titik tekan — lalu menu lingkar Buka / Ubah
#       nama / Bagikan / Salin ke papan muncul mengelilinginya. Jari
#       TIDAK perlu diangkat: geser ke tombol aksi lalu LEPAS di sana
#       untuk menjalankan. Lepas < 2 dtk = menu konteks biasa; lepas di
#       luar tombol = menu tertutup.
#
#  v2 (perbaikan atas r96 v1 yang GAGAL uji sintaks lalu auto-restore):
#  berkas uji TIDAK lagi disunting anchor-per-anchor — kbd.ts &
#  GalleryScreen.tsx ditimpa UTUH dari salinan yang SUDAH LULUS
#  573 uji + tsc + build di sandbox; md5 dasar diperiksa dulu supaya
#  yang ditimpa = persis yang diuji. app.css murni ditambah (append).
#  settings.ts dinaikkan versinya lewat regex (tahan drift komentar).
#
#  Aman: PRECHECK md5 SEBELUM menyentuh apa pun; gagal uji/build =
#  AUTO-RESTORE ke kondisi semula (belum ada yang dideploy).
#  Jalankan:  cd /opt/fcam-rebuilt && bash r96.sh
#  Uji saja (tanpa deploy):  R96_DRYRUN=1 bash r96.sh
# =====================================================================
set -u -o pipefail
cd /opt/fcam-rebuilt || { echo "FATAL: repo /opt/fcam-rebuilt tidak ada"; exit 1; }

TS=$(date +%Y%m%d-%H%M%S)
BASE=${BASE:-https://ocami.alfurqon.or.id}
BACKUP=/root/r96-backup-$TS
LOGDIR=/tmp/r96
W=./node_modules/.bin/wrangler
R96_DRYRUN=${R96_DRYRUN:-0}
mkdir -p "$BACKUP" "$LOGDIR" scripts/patch-backups

# md5 dasar (kondisi r95 di server — terverifikasi dari output r96 v1)
MD5_KBD_ASAL=2278d290329709139fb53a2e6b44bab0
MD5_GS_ASAL=01464c3b0097116719d91a5cbe56a5ac
MD5_CSS_ASAL=6d2c09f2420e5fd2deb2a47304bf01a8
# md5 hasil r96 (salinan sandbox yang lulus 573 uji + tsc + build)
MD5_KBD_BARU=7425f374494db56712e0d2ef427788cb
MD5_GS_BARU=42d279aeffd313eef32efaaa3cb5e5a0
MD5_CSS_BARU=c539e91f90cc8125fe6977608cdc381e
MD5_RADIAL_BARU=5ee4fc7b726d49696725fd324066d9ae
MD5_TEST_BARU=46222d202ccb3353433bafacef58ea70

echo "========== r96 v2 — KEYBOARD NYAMAN + MENU LINGKAR — $(date '+%F %T') =========="
echo "  repo   : /opt/fcam-rebuilt"
echo "  base   : $BASE"
echo "  backup : $BACKUP"
echo "  mode   : $([ "$R96_DRYRUN" = "1" ] && echo 'DRY-RUN (tanpa deploy + tanpa asap live)' || echo 'PENUH (patch + uji + build + deploy + asap)')"

ok()  { echo "[OK] $*"; }
bad() { echo "[GAGAL] $*"; }
die() { echo "[FATAL] $*"; echo "r96-DIBATALKAN — belum ada yang diubah (precheck berjalan sebelum patch)"; exit 1; }
md5of() { md5sum "$1" 2>/dev/null | awk '{print $1}'; }

# ---------- AUTO-RESTORE (dipanggil bila uji/build gagal SETELAH patch) ----------
RADIAL_DIBUAT=0; TEST_DIBUAT=0
pulihkan() {
  echo
  echo "===== AUTO-RESTORE ke kondisi sebelum r96 (r95 / 2.92) ====="
  for f in 'src/lib/kbd.ts' 'src/screens/GalleryScreen.tsx' 'src/styles/app.css' 'src/lib/settings.ts'; do
    if [ -f "$BACKUP/$f" ]; then cp -a "$BACKUP/$f" "$f" && echo "  dipulihkan: $f"; else echo "  [!] cadangan tidak ada: $BACKUP/$f — $f TIDAK dipulihkan!"; fi
  done
  [ "$RADIAL_DIBUAT" = "1" ] && { rm -f src/lib/radialmenu.ts && echo "  dihapus (baru): src/lib/radialmenu.ts"; }
  [ "$TEST_DIBUAT" = "1" ] && { rm -f tests/r96-lapangan.test.ts && echo "  dihapus (baru): tests/r96-lapangan.test.ts"; }
  echo "  -- build ulang (dist dikembalikan ke r95)…"
  npm run build >"$LOGDIR/restore-build.log" 2>&1 && echo "  build ulang OK" || echo "  [PERINGATAN] build ulang gagal — kirim /tmp/r96/restore-build.log"
  echo "  versi sekarang: $(grep -oE "APP_VERSION = '[0-9.]+'" src/lib/settings.ts | head -1)"
}

# ---------- [0] preflight ----------
[ -x "$W" ] || die "wrangler tidak ada ($W) — jalankan dari /opt/fcam-rebuilt"
node -v >/dev/null 2>&1 || die "node tidak ada"
grep -q '"test"' package.json || die "skrip npm test tidak ada di package.json"
for f in src/lib/kbd.ts src/screens/GalleryScreen.tsx src/styles/app.css src/lib/settings.ts; do
  [ -f "$f" ] || die "berkas target tidak ada: $f"
done
ok "[0] preflight · node $(node -v) · wrangler ok · npm test ok · 4 berkas target ada"

# ---------- [1] cadangan ----------
for f in 'src/lib/kbd.ts' 'src/screens/GalleryScreen.tsx' 'src/styles/app.css' 'src/lib/settings.ts'; do
  mkdir -p "$BACKUP/$(dirname "$f")"
  cp -a "$f" "$BACKUP/$f"
  cp -an "$f" "scripts/patch-backups/$(echo "$f" | tr '/' '_').r96" 2>/dev/null || cp -a "$f" "scripts/patch-backups/$(echo "$f" | tr '/' '_').r96"
done
ok "[1] cadangan siap :: $BACKUP + scripts/patch-backups/*.r96 (keep-first)"

# ---------- [2] PRECHECK (nol modifikasi — gagal = berhenti bersih) ----------
PRE_FAIL=0
KBD_TODO=0; GS_TODO=0; CSS_TODO=0; RADIAL_TODO=0; TEST_TODO=0; SET_TODO=0

G=$(md5of src/lib/kbd.ts)
if [ "$G" = "$MD5_KBD_BARU" ]; then echo "  -- [skip] kbd.ts sudah r96"; elif [ "$G" = "$MD5_KBD_ASAL" ]; then KBD_TODO=1; echo "  -- [ok] md5 kbd.ts = dasar r95"; else echo "  -- [GAGAL] md5 kbd.ts :: server=$G dasar=$MD5_KBD_ASAL — berkas berbeda, JANGAN ditimpa"; PRE_FAIL=1; fi

G=$(md5of src/screens/GalleryScreen.tsx)
if [ "$G" = "$MD5_GS_BARU" ]; then echo "  -- [skip] GalleryScreen.tsx sudah r96"; elif [ "$G" = "$MD5_GS_ASAL" ]; then GS_TODO=1; echo "  -- [ok] md5 GalleryScreen.tsx = dasar r95"; else echo "  -- [GAGAL] md5 GalleryScreen.tsx :: server=$G dasar=$MD5_GS_ASAL"; PRE_FAIL=1; fi

G=$(md5of src/styles/app.css)
if [ "$G" = "$MD5_CSS_BARU" ]; then echo "  -- [skip] app.css sudah r96"; elif [ "$G" = "$MD5_CSS_ASAL" ]; then CSS_TODO=1; echo "  -- [ok] md5 app.css = dasar r95"; else echo "  -- [GAGAL] md5 app.css :: server=$G dasar=$MD5_CSS_ASAL"; PRE_FAIL=1; fi

if [ -f src/lib/radialmenu.ts ]; then
  G=$(md5of src/lib/radialmenu.ts)
  if [ "$G" = "$MD5_RADIAL_BARU" ]; then echo "  -- [skip] radialmenu.ts sudah r96"; else echo "  -- [GAGAL] src/lib/radialmenu.ts sudah ada tapi BUKAN salinan r96 (md5=$G) — pindahkan/hapus dulu"; PRE_FAIL=1; fi
else RADIAL_TODO=1; fi

if [ -f tests/r96-lapangan.test.ts ]; then
  G=$(md5of tests/r96-lapangan.test.ts)
  if [ "$G" = "$MD5_TEST_BARU" ]; then echo "  -- [skip] tests/r96-lapangan.test.ts sudah r96"; else echo "  -- [GAGAL] tests/r96-lapangan.test.ts sudah ada tapi BUKAN salinan r96 (md5=$G)"; PRE_FAIL=1; fi
else TEST_TODO=1; fi

if grep -qE "APP_VERSION = '2\.93';" src/lib/settings.ts; then
  echo "  -- [skip] settings.ts sudah 2.93"
elif grep -qE "APP_VERSION = '2\.92';" src/lib/settings.ts; then SET_TODO=1; echo "  -- [ok] settings.ts versi 2.92 (regex — tahan drift komentar)"
else echo "  -- [GAGAL] settings.ts bukan 2.92/2.93"; PRE_FAIL=1; fi

if grep -q "R96: KEYBOARD NYAMAN" src/styles/app.css 2>/dev/null && [ "$CSS_TODO" = "1" ]; then
  echo "  -- [GAGAL] app.css memuat penanda R96 tapi md5 tak cocok — kondisi tak dikenal"; PRE_FAIL=1
fi

if [ "$PRE_FAIL" = "1" ]; then
  echo
  echo "PRECHECK GAGAL — tidak ada berkas yang diubah. Kirim blok ini ke asisten."
  exit 1
fi
ok "[2] precheck lolos — dasar r95 terverifikasi, siap dipatch"

# ---------- [3] patch ----------
echo "[3] patch …"
if [ "$RADIAL_TODO" = "1" ]; then
  cat > src/lib/radialmenu.ts <<'R96_RADIAL_EOF'
// R96: MENU LINGKAR (radial) — geometri murni untuk aksi yang mengelilingi
// titik tekan setelah kartu ditahan ±2 detik (permintaan staf lapangan
// 2026-11-24: tahan foto/video -> cincin progres mengisi 2 detik -> menu
// lingkar Buka / Ubah nama / Bagikan / Salin ke papan; jari TIDAK perlu
// diangkat — geser ke tombol aksi lalu lepas di sana untuk menjalankan.
// Lepas sebelum 2 detik = menu konteks biasa (klik-kanan); lepas saat menu
// lingkar tampil tanpa menyentuh tombol = menu tertutup.
//
// Sengaja dipisah dari komponen supaya bisa diuji unit
// (tests/r96-lapangan.test.ts); komponen tinggal memakai angka & fungsi ini.

/** Tahan kartu selama ini (dihitung sejak sentuhan) -> menu lingkar tampil.
 *  Staf: "hold dulu sekitar dua detik. kalau kurang dari itu ya cuman right
 *  click saja menunya yang muncul." */
export const HOLD_RING_MS = 2000;

/** Radius lingkar tempat pusat tombol aksi berada (px). */
export const RADIAL_R = 88;
/** Radius satu tombol aksi (px) — hit-test jari & ukuran visual. */
export const RADIAL_ITEM_R = 46;
/** Radius cincin progres kecil di titik tekan (px). */
export const RING_R = 22;
/** Radius tombol aksi saat disentuh jari (visual membesar). */
export const RADIAL_ITEM_R_ON = 52;
/** Margin aman dari tepi layar saat memasang pusat menu (px). */
export const RADIAL_MARGIN = RADIAL_R + RADIAL_ITEM_R_ON + 10;

/** Pusat tombol aksi ke-i dari n item mengelilingi (cx, cy).
 *  Item pertama di ATAS (sudut -90 derajat), sisanya searah jarum jam —
 *  pola menu lingkar klasik. Murni. */
export function itemCenter(i: number, n: number, cx: number, cy: number, r = RADIAL_R): { x: number; y: number } {
  const nn = Math.max(1, Math.round(n));
  const ii = ((Math.round(i) % nn) + nn) % nn;
  const a = -Math.PI / 2 + (2 * Math.PI * ii) / nn;
  return { x: cx + r * Math.cos(a), y: cy + r * Math.sin(a) };
}

/** Index tombol aksi yang memuat titik (x, y); -1 bila tidak ada (masih di
 *  dekat pusat / di celah antar tombol). Murni. */
export function hitItemIndex(x: number, y: number, cx: number, cy: number, n: number, r = RADIAL_R, itemR = RADIAL_ITEM_R): number {
  const nn = Math.max(0, Math.round(n));
  for (let i = 0; i < nn; i++) {
    const c = itemCenter(i, nn, cx, cy, r);
    const dx = x - c.x, dy = y - c.y;
    if (dx * dx + dy * dy <= itemR * itemR) return i;
  }
  return -1;
}

/** Ganjal pusat menu agar SEMUA tombol aksi tetap di dalam viewport
 *  (layar kecil / tekan di pojok). Murni. */
export function clampCenter(cx: number, cy: number, vw: number, vh: number, margin = RADIAL_MARGIN): { x: number; y: number } {
  const m = Math.max(0, Math.min(margin, vw / 2, vh / 2));
  const maxX = Math.max(m, vw - m), maxY = Math.max(m, vh - m);
  return { x: Math.min(Math.max(cx, m), maxX), y: Math.min(Math.max(cy, m), maxY) };
}

/** Progres cincin 0..1 selama menahan: 0 sebelum pratinjau muncul (startAt),
 *  penuh tepat di HOLD_RING_MS (fullAt). Murni. */
export function ringPct(elapsed: number, startAt: number, fullAt: number): number {
  if (fullAt <= startAt) return 1;
  const t = (elapsed - startAt) / (fullAt - startAt);
  return t <= 0 ? 0 : t >= 1 ? 1 : t;
}
R96_RADIAL_EOF
  RADIAL_DIBUAT=1; echo "  -- [ok] BARU src/lib/radialmenu.ts (geometri murni + HOLD_RING_MS)"
fi
if [ "$KBD_TODO" = "1" ]; then
  cat > src/lib/kbd.ts <<'R96_KBD_EOF'
// R62: KEYBOARD DALAM APLIKASI — QWERTY + angka + simbol dasar.
// Masalah (permintaan user, fitur 5/5): keyboard bawaan Android menyusutkan
// viewport saat muncul -> seluruh UI bergeser/loncat saat mengetik — terasa
// "web", bukan aplikasi terpasang.
// Solusi: inputmode="none" pada semua kolom isian (keyboard OS TIDAK muncul)
// + papan tombol sendiri yang MELAYANG DI ATAS layar (position:fixed, z 90)
// -> viewport NOL perubahan; UI diam sempurna selama mengetik.
//
// KEPUTUSAN DESAIN (analisa batch 6a/6b, disetujui):
//  - Hanya perangkat sentuh (pointer: coarse = HP/tablet). PC/laptop tetap
//    memakai keyboard fisik — nol perubahan di desktop; ketikan keyboard
//    fisik/bluetooth di HP tetap jalan (inputmode=none tak memblokirnya).
//  - Dua papan: TEKS (QWERTY huruf + 123 angka + #+= simbol dasar + shift
//    sekali/kunci-kaps) dan PIN (papan angka besar utk kolom PIN/kuota).
//  - Pemasangan TERPUSAT di main.tsx — TANPA menyentuh layar mana pun:
//    sapuan DOM + MutationObserver menandai semua input/textarea
//    inputmode="none" (aslinya disimpan di data-kbd-om). Fokus masuk kolom
//    -> papan muncul; fokus pindah/keluar -> papan sembunyi.
//  - Nilai TETAP di elemen asli (bukan state ganda): tiap ketukan menulis
//    lewat setter ASLI prototype .value lalu event 'input' menggelembung ->
//    React onChange tetap menyala (pola "native setter" utk controlled
//    input); caret diletakkan di posisi sisipan.
//  - ↵ = Enter (dialog OK / tambah anak / buat proyek tetap jalan lewat
//    keydown sintetis; textarea = baris baru). "Selesai" = tutup papan +
//    lepas fokus. ⌫ ditahan = hapus berulang.
//  - Batas maxLength & sifat numerik kolom PIN (saring [0-9.]) dipatuhi
//    seperti ketikan biasa; autoCapitalize="characters" (kode workspace)
//    -> papan mulai terkunci huruf besar.
//  - Admin (admin.html) TIDAK dipasangi sengaja (PC-first) — bisa ditambah
//    kemudian bila diminta.
// Arbitrase gesture R61: tombol papan memakai touch-action:manipulation +
// preventDefault pointerdown -> tidak bentrok dgn larangan pinch halaman.
//
// ============================ R96: KEYBOARD NYAMAN ============================
// Permintaan staf lapangan 2026-11-24:
//  (1) SETELAN TINGGI + MELAYANG: papan (TEKS maupun ANGKA/PIN) kini punya
//      bilah pegangan di atasnya — tombol ⚙ membuka panel kecil pengaturan
//      (slider tinggi 18..44% tinggi layar + tombol Melayang: Ya/Tidak);
//      saat melayang, bilah pegangan bisa DISERET untuk memindahkan papan.
//      Semua tersimpan per perangkat (localStorage 'sl.kbd').
//  (2) MUNCUL LEBIH CEPAT + KEYBOARD ANDROID DIMATIKAN TOTAL: netralkan kini
//      berjalan sejak POINTERDOWN (sebelum fokus dihasilkan — keyboard OS
//      tak sempat muncul), papan ditampilkan SEKARANG di pointerdown (tak
//      menunggu pointerup->fokus), dan kolom autoFocus yang terlanjur fokus
//      dgn inputmode asli di-blur lalu difokuskan ulang supaya keyboard
//      Android yang keburu muncul menutup. Hasil: satu keyboard saja —
//      papan Ocami.
//  (3) Slider tinggi di panel pengaturan TIDAK diblokir preventDefault
//      papan; fokus yang masuk ke elemen DI DALAM papan tidak menutup papan.

// ============================ BAGIAN MURNI (teruji) ============================

export type Shift = 'off' | 'once' | 'lock';
export type Layout = 'abc' | '123' | 'sym';
export type Kind = 'text' | 'pin';

/** Deskripsi kolom isian sebelum dinetralkan (dibaca dari atribut asli). */
export interface FieldDesc {
  tagName?: string;
  type?: string;
  inputMode?: string;
  autoCapitalize?: string;
}

export interface Sel { start: number; end: number }

/** <input> yang BUKAN isian teks (tak boleh diberi inputmode=none / papan). */
const INPUT_NON_TEKS = new Set([
  'checkbox', 'radio', 'file', 'range', 'hidden',
  'button', 'submit', 'reset', 'image', 'color',
]);

/** Apakah elemen ini kolom isian teks (input teks / textarea)? Murni. */
export function isTextEntryEl(el: FieldDesc | null | undefined): boolean {
  if (!el) return false;
  const tag = String(el.tagName ?? '').toUpperCase();
  if (tag === 'TEXTAREA') return true;
  if (tag !== 'INPUT') return false;
  const t = String(el.type ?? 'text').toLowerCase();
  return !INPUT_NON_TEKS.has(t);
}

/** Jenis papan utk kolom: numerik (inputmode numeric/tel/decimal) -> PIN;
 *  selain itu -> TEKS penuh. (Semua kolom PIN app ini numerik.) */
export function fieldKind(d: FieldDesc): Kind {
  const im = String(d.inputMode ?? '').toLowerCase();
  const ty = String(d.type ?? 'text').toLowerCase();
  const numerik = im === 'numeric' || im === 'tel' || im === 'decimal' || ty === 'tel';
  return numerik ? 'pin' : 'text';
}

/** Shift awal: autoCapitalize="characters" (kode workspace) -> kunci besar. */
export function initialShift(d: FieldDesc): Shift {
  return String(d.autoCapitalize ?? '').toLowerCase() === 'characters' ? 'lock' : 'off';
}

/** Apakah elemen adalah <textarea> (↵ = baris baru, bukan Enter)? */
export function isTextArea(el: { tagName?: string }): boolean {
  return String(el.tagName ?? '').toUpperCase() === 'TEXTAREA';
}

/** Sisipkan teks pada posisi caret (ganti seleksi bila ada), hormati
 *  maxLength (muat = max − kepala − ekor) & sisa charset. Murni. */
export function insertText(
  value: string, sel: Sel, text: string,
  opts?: { max?: number; charset?: RegExp },
): { value: string; caret: number } {
  const charset = opts?.charset;
  const t = charset ? Array.from(text).filter((ch) => charset.test(ch)).join('') : text;
  if (!t) return { value, caret: sel.start };
  const kepala = value.slice(0, sel.start);
  const ekor = value.slice(sel.end);
  const max = opts?.max && opts.max > 0 ? opts.max : Infinity;
  const muat = max - kepala.length - ekor.length;
  if (muat <= 0) return { value, caret: sel.start };
  const sisip = t.length > muat ? t.slice(0, muat) : t;
  return { value: kepala + sisip + ekor, caret: sel.start + sisip.length };
}

/** Hapus 1 karakter di kiri caret (atau seluruh seleksi). Murni. */
export function backspace(value: string, sel: Sel): { value: string; caret: number } {
  if (sel.end > sel.start) return { value: value.slice(0, sel.start) + value.slice(sel.end), caret: sel.start };
  if (sel.start <= 0) return { value, caret: 0 };
  return { value: value.slice(0, sel.start - 1) + value.slice(sel.start), caret: sel.start - 1 };
}

/** Siklus tombol geser: mati -> sekali -> kunci -> mati. */
export function cycleShift(s: Shift): Shift {
  return s === 'off' ? 'once' : s === 'once' ? 'lock' : 'off';
}

/** Terapkan shift ke satu karakter; 'sekali' kembali mati setelahnya. */
export function applyShift(ch: string, s: Shift): { ch: string; next: Shift } {
  return { ch: s === 'off' ? ch.toLowerCase() : ch.toUpperCase(), next: s === 'once' ? 'off' : s };
}

/** Layout berikutnya pada siklus abc -> 123 -> #+= -> abc. */
export function nextLayout(l: Layout): Layout {
  return l === 'abc' ? '123' : l === '123' ? 'sym' : 'abc';
}

/** Label tombol pengalih layout (menunjukkan TUJUAN berikutnya). */
export function layoutLabel(l: Layout): string {
  return l === 'abc' ? 'ABC' : l === '123' ? '123' : '#+=';
}

/** Label tombol geser: ⇧ biasa / ⇪ saat terkunci. */
export function shiftLabel(s: Shift): string {
  return s === 'lock' ? '⇪' : '⇧';
}

/** Karakter yang diizinkan di papan PIN. */
export const PIN_CHARSET = /^[0-9.]$/;

/** Definisi satu tombol: k = aksi/karakter; label tampil; cls kelas CSS. */
export interface KeyDef { k: string; label?: string; cls?: string; lab?: string }
export interface RowDef { cls?: string; keys: KeyDef[] }

const hapus: KeyDef = { k: 'back', label: '⌫', cls: 'mod', lab: 'Hapus' };

/** Baris tombol papan TEKS sesuai layout + keadaan shift. Murni. */
export function textRows(layout: Layout, shift: Shift): RowDef[] {
  const tampil = (c: string): KeyDef => ({ k: c, label: shift === 'off' ? c : c.toUpperCase() });
  const geser: KeyDef = {
    k: 'shift', label: shiftLabel(shift), cls: 'mod' + (shift !== 'off' ? ' on' : ''), lab: 'Huruf besar/kecil',
  };
  const bawah: KeyDef[] = [
    { k: 'layout', label: layoutLabel(nextLayout(layout)), cls: 'mod' },
    { k: 'space', label: 'spasi', cls: 'space', lab: 'Spasi' },
    { k: 'enter', label: '↵', cls: 'go', lab: 'Enter' },
    { k: 'done', label: 'Selesai', cls: 'done' },
  ];
  if (layout === 'abc') {
    return [
      { keys: 'qwertyuiop'.split('').map(tampil) },
      { keys: 'asdfghjkl'.split('').map(tampil) },
      { keys: [geser, ...'zxcvbnm'.split('').map(tampil), hapus] },
      { keys: bawah },
    ];
  }
  if (layout === '123') {
    return [
      { keys: '1234567890'.split('').map(tampil) },
      { keys: ['-','/',':',';','(',')','&','@','"',"'"].map(tampil) },
      { keys: ['.',',','?','!'].map(tampil).concat([hapus]) },
      { keys: bawah },
    ];
  }
  return [
    { keys: ['[',']','{','}','#','%','*','+','=','_'].map(tampil) },
    { keys: ['\\','|','~','<','>','£','€','¥','^'].map(tampil) },
    { keys: ['`','…','—','•'].map(tampil).concat([hapus]) },
    { keys: bawah },
  ];
}

/** Baris tombol papan PIN (angka besar; baris aksi normal). Murni. */
export function pinRows(): RowDef[] {
  const angka = (c: string): KeyDef => ({ k: c });
  return [
    { cls: 'pinr', keys: ['1', '2', '3'].map(angka) },
    { cls: 'pinr', keys: ['4', '5', '6'].map(angka) },
    { cls: 'pinr', keys: ['7', '8', '9'].map(angka) },
    { cls: 'pinr', keys: [angka('.'), angka('0'), { k: 'back', label: '⌫', cls: 'mod', lab: 'Hapus' }] },
    { keys: [
      { k: 'enter', label: '↵', cls: 'go', lab: 'Enter' },
      { k: 'done', label: 'Selesai', cls: 'done' },
    ] },
  ];
}

// ====================== R96: KONFIGURASI PAPAN (murni, teruji) ======================

/** Konfigurasi papan per perangkat (localStorage 'sl.kbd').
 *  hPct  = tinggi papan dalam persen tinggi viewport (18..44, default 30).
 *  float = melayang (bisa diseret) alih-alih menempel bawah layar.
 *  x/y   = posisi kiri-atas saat melayang (px, dipasang saat diseret). */
export interface KbdCfg { hPct: number; float: boolean; x?: number; y?: number }

export const KBD_H_MIN = 18;
export const KBD_H_MAX = 44;
export const KBD_H_DEF = 30;
export const KBD_CFG_KEY = 'sl.kbd';

/** Baca & sanitasi konfigurasi dari string mentah (JSON). Murni. */
export function parseKbdCfg(raw: string | null): KbdCfg {
  if (!raw) return { hPct: KBD_H_DEF, float: true };
  try {
    const o = JSON.parse(raw);
    const h = typeof o?.hPct === 'number' && isFinite(o.hPct) ? Math.round(o.hPct) : KBD_H_DEF;
    const cfg: KbdCfg = {
      hPct: Math.min(KBD_H_MAX, Math.max(KBD_H_MIN, h)),
      float: o?.float !== false, // default (permintaan staf): melayang
    };
    if (typeof o?.x === 'number' && isFinite(o.x)) cfg.x = o.x;
    if (typeof o?.y === 'number' && isFinite(o.y)) cfg.y = o.y;
    return cfg;
  } catch {
    return { hPct: KBD_H_DEF, float: true };
  }
}

/** Baca konfigurasi dari penyimpanan (aman dipanggil di lingkungan uji). */
export function loadKbdCfg(store?: { getItem(k: string): string | null } | null): KbdCfg {
  try {
    const s = store !== undefined ? store : (typeof localStorage !== 'undefined' ? localStorage : null);
    return parseKbdCfg(s ? s.getItem(KBD_CFG_KEY) : null);
  } catch {
    return parseKbdCfg(null);
  }
}

/** Simpan konfigurasi ke penyimpanan (aman dipanggil di lingkungan uji). */
export function saveKbdCfg(cfg: KbdCfg, store?: { setItem(k: string, v: string): void } | null): void {
  try {
    const s = store !== undefined ? store : (typeof localStorage !== 'undefined' ? localStorage : null);
    if (s) s.setItem(KBD_CFG_KEY, JSON.stringify({ hPct: cfg.hPct, float: cfg.float, x: cfg.x, y: cfg.y }));
  } catch { /* penyimpanan penuh/dilarang — pengaturan tak awet, tak fatal */ }
}

// ========================= PASANG (DOM; teruji dgn dokumen palsu) =========================

const dipasangPada = new WeakSet<object>();

/**
 * Pasang keyboard aplikasi sekali per dokumen (idempoten). Hanya aktif di
 * perangkat sentuh (pointer coarse). Mengembalikan fungsi bongkar (dipakai
 * uji unit; aplikasi nyata memasang sekali di main.tsx tanpa membongkar).
 */
export function installKbd(
  doc: any = (typeof document !== 'undefined' ? document : (undefined as unknown as Document)),
): () => void {
  if (!doc || typeof doc.addEventListener !== 'function') return () => { /* lingkungan tanpa DOM */ };
  if (dipasangPada.has(doc)) return () => { /* sudah terpasang — jangan dobel */ };
  const view: any = doc.defaultView;
  const mm = view && typeof view.matchMedia === 'function' ? view.matchMedia('(pointer: coarse)') : null;
  if (!mm || !mm.matches) return () => { /* PC: keyboard fisik, nol perubahan */ };
  dipasangPada.add(doc);

  interface Aktif { el: any; kind: Kind; layout: Layout; shift: Shift }
  let aktif: Aktif | null = null;
  let ui: { root: any; grid: any; set?: any; hSlider?: any; hLbl?: any; fBtn?: any } | null = null;
  let jedaUlang: any = null;
  let intervalUlang: any = null;
  let cfg = loadKbdCfg();
  let setOpen = false;
  let jadwalSimpan: any = null;

  // --- netralkan: inputmode="none" (asli disimpan di data-kbd-om) ---
  // R96: bila kolom ini SEDANG difokus (kasus autoFocus — dialog baru terbuka
  // dan React memfokuskan kolom sebelum sapuan/observer sempat netralkan,
  // keyboard Android keburu muncul): blur -> pasang inputmode=none -> fokus
  // ulang. Fokus ulang dgn inputmode=none TIDAK memanggil keyboard OS, dan
  // blur menutup keyboard Android yang keburu terbuka -> tinggal papan Ocami.
  const netralkan = (el: any): void => {
    if (!isTextEntryEl(el) || el.disabled || el.readOnly) return;
    if (typeof el.getAttribute === 'function' && el.getAttribute('inputmode') === 'none') return;
    const asli = typeof el.getAttribute === 'function' ? String(el.getAttribute('inputmode') ?? '') : String(el.inputMode ?? '');
    const sudahFokus = (() => { try { return doc.activeElement === el; } catch { return false; } })();
    if (typeof el.setAttribute === 'function') {
      el.setAttribute('data-kbd-om', asli || 'text');
      el.setAttribute('inputmode', 'none');
    }
    if (sudahFokus && typeof el.blur === 'function' && typeof el.focus === 'function') {
      try { el.blur(); } catch { /* */ }
      try { el.focus(); } catch { /* */ }
    }
  };

  const sapu = (ctx: any): void => {
    if (!ctx) return;
    if (ctx.nodeType === 1 || ctx.tagName) netralkan(ctx);
    if (typeof ctx.querySelectorAll === 'function') {
      for (const el of ctx.querySelectorAll('input,textarea')) netralkan(el);
    }
  };

  // --- baca/tulis nilai lewat setter ASLI prototype (pola React-safe) ---
  const bacaSel = (el: any): { value: string; sel: Sel } => {
    const v = String(el.value ?? '');
    const s = typeof el.selectionStart === 'number' ? el.selectionStart : v.length;
    const e = typeof el.selectionEnd === 'number' ? el.selectionEnd : s;
    return { value: v, sel: { start: s, end: e } };
  };

  const tulis = (el: any, v: string, caret: number): void => {
    try {
      const proto = isTextArea(el) && typeof HTMLTextAreaElement !== 'undefined'
        ? HTMLTextAreaElement.prototype
        : typeof HTMLInputElement !== 'undefined' ? HTMLInputElement.prototype : null;
      const d = proto ? Object.getOwnPropertyDescriptor(proto, 'value') : null;
      if (d && d.set) d.set.call(el, v);
      else el.value = v;
    } catch { el.value = v; }
    try { el.dispatchEvent(new Event('input', { bubbles: true })); } catch { /* dokumen palsu */ }
    try { el.setSelectionRange(caret, caret); } catch { /* type=number dsb. */ }
  };

  // --- aksi tombol ---
  const tekan = (k: string): void => {
    if (!aktif) return;
    const el = aktif.el;
    if (!el || el.isConnected === false) { sembunyi(); return; }
    const { value, sel } = bacaSel(el);
    const max = typeof el.maxLength === 'number' && el.maxLength > 0 ? el.maxLength : undefined;
    if (k === 'back') {
      const r = backspace(value, sel);
      tulis(el, r.value, r.caret);
    } else if (k === 'shift') {
      aktif.shift = cycleShift(aktif.shift);
      gambar();
    } else if (k === 'layout') {
      aktif.layout = nextLayout(aktif.layout);
      aktif.shift = 'off';
      gambar();
    } else if (k === 'space') {
      const r = insertText(value, sel, ' ', { max });
      tulis(el, r.value, r.caret);
    } else if (k === 'enter') {
      if (isTextArea(el)) {
        const r = insertText(value, sel, '\n', { max });
        tulis(el, r.value, r.caret);
      } else {
        try {
          el.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', code: 'Enter', bubbles: true, cancelable: true }));
        } catch { /* lingkungan uji */ }
      }
    } else if (k === 'done') {
      sembunyi();
      try { el.blur(); } catch { /* opsional */ }
    } else if (k) {
      const { ch, next } = applyShift(k, aktif.shift);
      const r = insertText(value, sel, ch, { max, charset: aktif.kind === 'pin' ? PIN_CHARSET : undefined });
      tulis(el, r.value, r.caret);
      if (aktif.shift !== next) { aktif.shift = next; gambar(); }
    }
    if (k && view && view.navigator && typeof view.navigator.vibrate === 'function') {
      try { view.navigator.vibrate(8); } catch { /* diabaikan */ }
    }
  };

  const stopUlang = (): void => {
    if (jedaUlang) { clearTimeout(jedaUlang); jedaUlang = null; }
    if (intervalUlang) { clearInterval(intervalUlang); intervalUlang = null; }
  };

  // --- R96: terapkan tinggi + mode melayang + posisi ---
  const terapkan = (): void => {
    if (!ui) return;
    const r: any = ui.root;
    try {
      r.className = 'kbd' + (cfg.float ? ' floating' : '');
    } catch { /* dokumen palsu */ }
    try {
      if (r.style && typeof r.style.setProperty === 'function') r.style.setProperty('--kbd-h', String(cfg.hPct));
    } catch { /* */ }
    try {
      if (r.style) {
        if (cfg.float) {
          const vw = typeof view?.innerWidth === 'number' ? view.innerWidth : 0;
          const vh = typeof view?.innerHeight === 'number' ? view.innerHeight : 0;
          const w = typeof r.offsetWidth === 'number' ? r.offsetWidth : 360;
          const h = typeof r.offsetHeight === 'number' ? r.offsetHeight : 220;
          let x = typeof cfg.x === 'number' && isFinite(cfg.x) ? cfg.x : NaN;
          let y = typeof cfg.y === 'number' && isFinite(cfg.y) ? cfg.y : NaN;
          if (!isFinite(x) || !isFinite(y)) { // posisi awal: tengah-bawah layar
            x = vw > 0 ? Math.max(8, Math.round((vw - w) / 2)) : 16;
            y = vh > 0 ? Math.round(vh - h - 20) : 300;
          }
          if (vw > 0 && w > 0) x = Math.min(Math.max(x, 4), Math.max(4, vw - w - 4));
          if (vh > 0 && h > 0) y = Math.min(Math.max(y, 4), Math.max(4, vh - h - 4));
          r.style.left = Math.round(x) + 'px';
          r.style.top = Math.round(y) + 'px';
          r.style.right = 'auto';
          r.style.bottom = 'auto';
        } else {
          r.style.left = ''; r.style.top = ''; r.style.right = ''; r.style.bottom = '';
        }
      }
    } catch { /* */ }
    perbaruiSet();
  };

  // --- R96: perbarui isi panel pengaturan sesuai cfg ---
  const perbaruiSet = (): void => {
    if (!ui || !ui.set) return;
    try {
      if (ui.hSlider && typeof ui.hSlider.value === 'string') ui.hSlider.value = String(cfg.hPct);
      if (ui.hLbl) ui.hLbl.textContent = 'Tinggi papan: ' + cfg.hPct + '%';
      if (ui.fBtn) ui.fBtn.textContent = 'Melayang: ' + (cfg.float ? 'Ya' : 'Tidak');
    } catch { /* dokumen palsu */ }
  };

  const simpanDebounce = (): void => {
    if (jadwalSimpan) clearTimeout(jadwalSimpan);
    jadwalSimpan = setTimeout(() => { jadwalSimpan = null; saveKbdCfg(cfg); }, 500);
  };

  // --- UI papan (dibuat malas; hanya dokumen dgn createElement) ---
  const buatUi = (): void => {
    if (ui || typeof doc.createElement !== 'function' || !doc.body) return;
    const root = doc.createElement('div');
    root.className = 'kbd';
    root.setAttribute('hidden', '');
    root.setAttribute('aria-label', 'Keyboard aplikasi');
    root.addEventListener('pointerdown', (ev: any) => {
      const inSet = !!(ev && ev.target && typeof ev.target.closest === 'function' && ev.target.closest('.kbdset'));
      if (inSet) return; // R96: slider/tombol panel pengaturan bekerja natif — JANGAN preventDefault
      if (ev && typeof ev.preventDefault === 'function') ev.preventDefault();
      const btn = ev && ev.target && typeof ev.target.closest === 'function' ? ev.target.closest('.kbdk') : null;
      if (btn && btn.dataset) {
        const k = String(btn.dataset.k ?? '');
        tekan(k);
        if (k === 'back') { // tahan = hapus berulang
          stopUlang();
          jedaUlang = setTimeout(() => { intervalUlang = setInterval(() => tekan('back'), 70); }, 420);
        }
      }
    });
    root.addEventListener('pointerup', stopUlang);
    root.addEventListener('pointercancel', stopUlang);
    root.addEventListener('contextmenu', (ev: any) => { if (ev && typeof ev.preventDefault === 'function') ev.preventDefault(); });
    const grid = doc.createElement('div');
    root.appendChild(grid); // kisi TETAP anak pertama (urutan visual diatur CSS)

    // R96: bilah pegangan — tombol ⚙ (pengaturan) + ✕ (tutup) + seret papan
    const top = doc.createElement('div');
    top.className = 'kbdtop';
    top.setAttribute('aria-label', 'Pegangan papan ketik');
    const bCfg = doc.createElement('button');
    bCfg.type = 'button';
    bCfg.className = 'kbdt';
    bCfg.textContent = '⚙';
    bCfg.setAttribute('aria-label', 'Pengaturan papan (tinggi & melayang)');
    bCfg.addEventListener('pointerdown', (ev: any) => {
      if (ev && typeof ev.preventDefault === 'function') ev.preventDefault();
      setOpen = !setOpen;
      if (ui && ui.set) { if (setOpen) ui.set.removeAttribute('hidden'); else ui.set.setAttribute('hidden', ''); }
      perbaruiSet();
    });
    const bX = doc.createElement('button');
    bX.type = 'button';
    bX.className = 'kbdt';
    bX.textContent = '✕';
    bX.setAttribute('aria-label', 'Tutup papan ketik');
    bX.addEventListener('pointerdown', (ev: any) => {
      if (ev && typeof ev.preventDefault === 'function') ev.preventDefault();
      const el = aktif ? aktif.el : null;
      sembunyi();
      try { if (el && typeof el.blur === 'function') el.blur(); } catch { /* */ }
    });
    top.appendChild(bCfg);
    top.appendChild(bX);
    // seret papan (hanya saat melayang) — bilah, bukan tombolnya
    top.addEventListener('pointerdown', (ev: any) => {
      if (!cfg.float) return;
      const t = ev && ev.target;
      if (t && typeof t.closest === 'function' && t.closest('.kbdt')) return;
      if (!ui) return;
      if (ev && typeof ev.preventDefault === 'function') ev.preventDefault();
      const r: any = ui.root;
      const sx = ev.clientX, sy = ev.clientY;
      const ox = parseFloat(r.style?.left) || 0, oy = parseFloat(r.style?.top) || 0;
      let nx = ox, ny = oy;
      const move = (e2: any): void => {
        if (!e2) return;
        const vw = typeof view?.innerWidth === 'number' ? view.innerWidth : 0;
        const vh = typeof view?.innerHeight === 'number' ? view.innerHeight : 0;
        const w = typeof r.offsetWidth === 'number' ? r.offsetWidth : 360;
        const h = typeof r.offsetHeight === 'number' ? r.offsetHeight : 220;
        nx = ox + (e2.clientX - sx); ny = oy + (e2.clientY - sy);
        if (vw > 0 && w > 0) nx = Math.min(Math.max(nx, 4), Math.max(4, vw - w - 4));
        if (vh > 0 && h > 0) ny = Math.min(Math.max(ny, 4), Math.max(4, vh - h - 4));
        try { r.style.left = Math.round(nx) + 'px'; r.style.top = Math.round(ny) + 'px'; } catch { /* */ }
      };
      const lepas = (): void => {
        if (view && typeof view.removeEventListener === 'function') {
          view.removeEventListener('pointermove', move);
          view.removeEventListener('pointerup', lepas);
          view.removeEventListener('pointercancel', lepas);
        }
        cfg = { ...cfg, x: Math.round(nx), y: Math.round(ny) };
        saveKbdCfg(cfg);
      };
      if (view && typeof view.addEventListener === 'function') {
        view.addEventListener('pointermove', move);
        view.addEventListener('pointerup', lepas);
        view.addEventListener('pointercancel', lepas);
      }
    });
    root.appendChild(top);

    // R96: panel pengaturan (tinggi + melayang) — melayang DI ATAS papan
    const set = doc.createElement('div');
    set.className = 'kbdset';
    set.setAttribute('hidden', '');
    set.setAttribute('role', 'group');
    set.setAttribute('aria-label', 'Pengaturan papan ketik');
    const lbl = doc.createElement('span');
    lbl.className = 'ksets-label';
    lbl.textContent = 'Tinggi papan: ' + cfg.hPct + '%';
    const hSlider = doc.createElement('input');
    hSlider.type = 'range';
    hSlider.min = String(KBD_H_MIN);
    hSlider.max = String(KBD_H_MAX);
    hSlider.step = '1';
    hSlider.value = String(cfg.hPct);
    hSlider.setAttribute('aria-label', 'Tinggi papan (persen tinggi layar)');
    hSlider.addEventListener('input', () => {
      const v = Number(hSlider.value);
      if (!isFinite(v)) return;
      cfg = { ...cfg, hPct: Math.min(KBD_H_MAX, Math.max(KBD_H_MIN, Math.round(v))) };
      terapkan();
      simpanDebounce();
    });
    const fBtn = doc.createElement('button');
    fBtn.type = 'button';
    fBtn.className = 'ksetbtn';
    fBtn.textContent = 'Melayang: ' + (cfg.float ? 'Ya' : 'Tidak');
    fBtn.setAttribute('aria-label', 'Ubah mode papan: melayang atau menempel bawah');
    fBtn.addEventListener('click', () => {
      cfg = { ...cfg, float: !cfg.float };
      terapkan();
      saveKbdCfg(cfg);
    });
    const hint = doc.createElement('span');
    hint.className = 'kset-hint';
    hint.textContent = 'Saat melayang: seret bilah atas papan untuk memindahkan.';
    set.appendChild(lbl);
    set.appendChild(hSlider);
    set.appendChild(fBtn);
    set.appendChild(hint);
    root.appendChild(set);

    doc.body.appendChild(root);
    ui = { root, grid, set, hSlider, hLbl: lbl, fBtn };
  };

  const gambar = (): void => {
    if (!ui || !aktif || typeof doc.createElement !== 'function') return;
    const g = ui.grid;
    while (g.firstChild) g.removeChild(g.firstChild);
    const baris = aktif.kind === 'pin' ? pinRows() : textRows(aktif.layout, aktif.shift);
    for (const b of baris) {
      const r = doc.createElement('div');
      r.className = 'kbdr' + (b.cls ? ' ' + b.cls : '');
      for (const key of b.keys) {
        const btn = doc.createElement('button');
        btn.type = 'button';
        btn.className = 'kbdk' + (key.cls ? ' ' + key.cls : '');
        btn.dataset.k = key.k;
        btn.textContent = key.label ?? key.k;
        if (key.lab) btn.setAttribute('aria-label', key.lab);
        r.appendChild(btn);
      }
      g.appendChild(r);
    }
  };

  // --- tampil / sembunyi ---
  const sembunyi = (): void => {
    stopUlang();
    if (ui) ui.root.setAttribute('hidden', '');
    aktif = null;
    setOpen = false;
    if (ui && ui.set) ui.set.setAttribute('hidden', '');
  };

  const pastiTerlihat = (el: any): void => {
    // papan menutupi bawah layar -> gulirkan kolom ke tengah agar tak tersembunyi
    if (!ui || !el || typeof el.getBoundingClientRect !== 'function' || typeof el.scrollIntoView !== 'function') return;
    try {
      const atasPapan = ui.root.getBoundingClientRect().top;
      const r = el.getBoundingClientRect();
      if (r.bottom > atasPapan - 12) el.scrollIntoView({ block: 'center' });
    } catch { /* usaha terbaik */ }
  };

  const descOf = (el: any): FieldDesc => ({
    tagName: el.tagName,
    type: el.type,
    inputMode: (typeof el.getAttribute === 'function' ? el.getAttribute('data-kbd-om') : null) || el.inputMode || '',
    autoCapitalize: el.autocapitalize
      || (typeof el.getAttribute === 'function' ? el.getAttribute('autocapitalize') : null)
      || '',
  });

  /** Apakah elemen berada DI DALAM papan (pegangan/panel)? R96: fokus ke
   *  slider pengaturan tidak boleh menutup papan. */
  const diDalamPapan = (el: any): boolean => {
    if (!ui) return false;
    let n: any = el;
    while (n) {
      if (n === ui.root) return true;
      n = n.parentNode;
    }
    return false;
  };

  const tampil = (el: any, lihat = true): void => {
    buatUi();
    if (!ui) return;
    const d = descOf(el);
    aktif = { el, kind: fieldKind(d), layout: 'abc', shift: initialShift(d) };
    ui.root.removeAttribute('hidden');
    gambar();
    terapkan();
    if (lihat) pastiTerlihat(el);
  };

  // --- fokus masuk/keluar (fokus tetap di kolom; tombol papan tak mencuri fokus) ---
  const onFocusIn = (ev: any): void => {
    const el = ev && ev.target;
    if (!el) return;
    if (diDalamPapan(el)) return; // R96: slider/tombol di panel papan — biarkan
    if (isTextEntryEl(el) && !el.disabled && !el.readOnly) {
      netralkan(el); // juga menutup celah autoFocus yang lolos sapuan
      if (!aktif || aktif.el !== el) tampil(el);
      else pastiTerlihat(el);
    } else if (aktif) {
      sembunyi(); // fokus pindah ke tombol/latar -> tutup papan
    }
  };

  const onFocusOut = (ev: any): void => {
    const ke = ev && ev.relatedTarget;
    if (ke && (diDalamPapan(ke) || isTextEntryEl(ke))) return; // dalam papan / kolom lain: focusin berikutnya yang mengurus
    if (aktif) sembunyi();
  };

  // --- R96: netralkan SEJAK POINTERDOWN (kalahkan keyboard Android) ---
  // Di Android, fokus kolom terjadi SETELAH pointerup — netralkan di fase
  // pointerdown berarti inputmode=none sudah terpasang sebelum fokus lahir,
  // sehingga keyboard OS tidak pernah dipanggil. Papan Ocami juga langsung
  // ditampilkan di fase ini (tidak menunggu fokus) supaya terasa seketika;
  // bila sentuhan ternyata seret-gulir (tidak jadi fokus), papan ditutup
  // otomatis saat jari diangkat.
  const onPointerDownEarly = (ev: any): void => {
    const t = ev && ev.target;
    if (!t || typeof t.closest !== 'function') return;
    const el = t.closest('input,textarea');
    if (!el || !isTextEntryEl(el) || el.disabled || el.readOnly) return;
    netralkan(el);
    if (typeof el.getAttribute !== 'function' || el.getAttribute('inputmode') !== 'none') return;
    if (!aktif || aktif.el !== el) tampil(el, false); // muncul SEKARANG — tanpa gulir (mungkin seret)
    const cekFokus = (): void => {
      let fokus = false;
      try { fokus = doc.activeElement === el; } catch { /* */ }
      if (!fokus && aktif && aktif.el === el) sembunyi(); // seret batal / kolom tak jadi fokus
    };
    const via = (): void => {
      // lepas kedua penjaga sekali jalan (pointerup DAN pointercancel) — tak menumpuk
      try {
        doc.removeEventListener('pointerup', via);
        doc.removeEventListener('pointercancel', via);
      } catch { /* */ }
      setTimeout(cekFokus, 0); // fokus (aksi default pointerup) menyusul seketika
    };
    if (doc && typeof doc.addEventListener === 'function') {
      doc.addEventListener('pointerup', via);
      doc.addEventListener('pointercancel', via);
    }
  };

  // --- pasang ---
  doc.addEventListener('focusin', onFocusIn, true);
  doc.addEventListener('focusout', onFocusOut, true);
  doc.addEventListener('pointerdown', onPointerDownEarly, true);
  sapu(doc.body || doc);

  // amati input baru yang dirender React (dialog/muncul belakangan)
  let pengamat: any = null;
  if (typeof MutationObserver !== 'undefined' && doc.body) {
    pengamat = new MutationObserver((daftar: any) => {
      for (const m of daftar ?? []) {
        if (!m || m.type !== 'childList') continue;
        for (const n of m.addedNodes ?? []) if (n && n.nodeType === 1) sapu(n);
        if (aktif) {
          for (const n of m.removedNodes ?? []) {
            if (n && n.nodeType === 1 && typeof n.contains === 'function' && n.contains(aktif.el)) { sembunyi(); break; }
          }
        }
      }
    });
    pengamat.observe(doc.body, { childList: true, subtree: true });
  }

  return () => {
    doc.removeEventListener('focusin', onFocusIn, true);
    doc.removeEventListener('focusout', onFocusOut, true);
    doc.removeEventListener('pointerdown', onPointerDownEarly, true);
    if (jadwalSimpan) { clearTimeout(jadwalSimpan); jadwalSimpan = null; }
    if (pengamat && typeof pengamat.disconnect === 'function') pengamat.disconnect();
    sembunyi();
    if (ui && ui.root && ui.root.parentNode && typeof ui.root.parentNode.removeChild === 'function') {
      ui.root.parentNode.removeChild(ui.root);
    }
    ui = null;
    dipasangPada.delete(doc);
  };
}
R96_KBD_EOF
  echo "  -- [ok] timpa utuh src/lib/kbd.ts (R96: setelan + pointerdown + pegangan)"
fi
if [ "$GS_TODO" = "1" ]; then
  cat > src/screens/GalleryScreen.tsx <<'R96_GS_EOF'
import { lazy, Suspense, useDeferredValue, useEffect, useMemo, useRef, useState, useSyncExternalStore, type ReactNode } from 'react';
import { AlertTriangle, Archive, ArrowDownUp, Camera, CheckCheck, CheckSquare, ChevronLeft, ChevronRight, Clapperboard, ClipboardPaste, CloudOff, Copy, Crop, Download, ExternalLink, Eye, FileText, FileVideo, Folder, FolderInput, FolderKanban, FolderPlus, Grip, HardDrive, Info, LayoutGrid, List, MapPin, Music, Pencil, Printer, RefreshCw, Rows3, ScanText, Scissors, Search, Share2, SlidersHorizontal, Sparkles, Star, StarOff, StickyNote, Tag, Tags, Trash2, Undo2, Upload, Users, X, ZoomIn, ZoomOut } from 'lucide-react';
import { Bar } from '../components/Bar';
import { ContextMenu, type CtxItem } from '../components/ContextMenu';
// R79: modal-editor berat di-lazy-kan — kode + lib eksklusifnya (photoeditor,
// kolase, a4export) hanya diunduh saat modal pertama dibuka, bukan saat galeri.
const PhotoEditor = lazy(() => import('../components/PhotoEditor').then((m) => ({ default: m.PhotoEditor })));
const VideoEditor = lazy(() => import('../components/VideoEditor').then((m) => ({ default: m.VideoEditor })));
const KolaseMaker = lazy(() => import('../components/KolaseMaker').then((m) => ({ default: m.KolaseMaker })));
const A4ExportDialog = lazy(() => import('../components/A4ExportDialog').then((m) => ({ default: m.A4ExportDialog })));
const FrameStrip = lazy(() => import('../components/FrameStrip').then((m) => ({ default: m.FrameStrip })));
/** R79: penampung Suspense — modal penuh tampil "Menyiapkan…" sesaat saat chunk diunduh. */
function EditorFallback() {
  return <div className="modal"><div className="sheet"><p className="muted">Menyiapkan…</p></div></div>;
}
function LazyModal({ children }: { children: ReactNode }) {
  return <Suspense fallback={<EditorFallback />}>{children}</Suspense>;
}
// R79: KolaseMaker & A4ExportDialog kini lazy (lihat const di atas)
import { VirtualGrid } from '../components/VirtualGrid';
import { validateClass } from '../../shared/validation';
import { getBlob } from '../lib/blobstore';
import { api } from '../lib/api';
import { listPhotos, listProjects, pruneThumbs } from '../lib/db';
import { useDb, useObjectUrl } from '../lib/hooks';
import { blobForExport, bulkArchive, bulkEditMeta, bulkRemove, bulkStar, downloadFull, ensureThumb, exportAllZip, exportPhoto, exportVideoFrame, importMediaFile, prefetchExportBlob, removePhoto, resolveDup, setArchived, sharePhoto, shareSelected, toggleStar, unskipUpload } from '../lib/photos';
import { clearShareInbox, readShareInbox } from '../lib/shareinbox'; // R95: berkas dari Bagikan Android (share target)
import { retryAll, getSyncStatus, subscribeSync } from '../lib/sync';
// R34: bersih salinan lokal — aksi per foto di Detail (hanya media tersinkron)
import { cleanLocalOne } from '../lib/localclean';
import { getWorkspaceCompression, effectiveVideoProfile, videoMbPerMin, videoSpec } from '../lib/compression';
import { NOPROJ, buildSearchIndex, photoMatches, sortPhotos, tokenize, type Filters, type SortDir, type SortKey } from '../lib/search';
import { toast } from '../lib/toast';
import { photoNames, type Account, type FolderRec, type PhotoRec } from '../lib/types';
import type { AiModules, Settings } from '../lib/settings';
// R22: folder galeri
import { childFolders, fetchFolders, folderLabel, folderPath, MAX_FOLDER_NOTE, moveSelectedToFolder, readFolderCache, sanitizeFolderNote, writeFolderCache } from '../lib/folders';
// R60: dual pane galeri — di layar lebar (≥960px) Detail jadi panel kanan, kisi kiri tetap hidup
import { useDualPane } from '../lib/dualpane';
// R61: zoom gestural media Detail (pinch 2 jari / geser saat zoom / ketuk-dua-kali / roda / tombol)
import { PinchZoom } from '../lib/pinchzoom';
// R63: gerbang perangkat — mode terbatas (thumbnail kabur, media asli terkunci)
import { getGateSnap, subscribeGate } from '../lib/devicegate';
// R23: salin/tempel fisik + tarik-lepas antar folder
import { copyPhotosToFolder } from '../lib/copyclip';
// R24: potong latar (cutout AI di perangkat)
import { CUTOUT_MODELS, cutoutOne, pickDefaultModel, saveCutoutPhoto, type CutoutModel } from '../lib/cutout';
// R25: bersihkan suara (peredam derau AI di perangkat)
import { DENOISE_LEVELS, DEFAULT_DENOISE_LEVEL, denoiseToWav, denoiseSupported, planDenoise, saveDenoisedAudio, type DenoiseLevel } from '../lib/denoise';
// R26: baca teks di foto (OCR AI di perangkat)
import { countWords, ocrPhoto, ocrSupported } from '../lib/ocr';
// R27: pencarian pintar (semantik e5-small, AI di perangkat)
import { applySimCut, embedForLabels, embedLabelQueries, rankByMeaning, SEM_MIN_SIM, smartSupported } from '../lib/semantic';
import { formatBytes } from '../../shared/quota';
// Rilis 18b: mesin album berbagi R17 — R45: dipakai ulang untuk "Bagikan folder";
// pintu album lama (tombol QR + Album...) dipensiunkan lembut, tautan lama tetap hidup di /s.
import {
  DURATIONS, MAX_ALBUM_TITLE, albumShareText, albumUrlAbsolute,
  createAlbum, pickAlbumReady, validateAlbumPin, validateAlbumTitle,
} from '../lib/albums';
import { addMoment, fmtTs, getMoments, pruneMoments, removeMoment, type MomentTag } from '../lib/moments';
// Rilis 19: studio video — strip film + potong salinan
import { fmtDur, MIN_TRIM_SEC, planTrim, saveTrimmedVideo, trimVideo } from '../lib/videostudio';
import { qrMatrix } from '../lib/qr';
// Rilis 20: suara & audio — rekam, ekstrak suara video, pemutar
import { extractAudioWav, MAX_EXTRACT_SEC, planExtract, saveAudioCopy, wavBytesFor } from '../lib/audiostudio';
import { saveDraft } from '../lib/photos';
// R29: dialog aplikasi (pengganti confirm/alert/prompt browser)
import { appConfirm } from '../components/Dialog';
// R36: ikon info — penjelasan panjang (>=2 kalimat) dipindah ke dialog info
import { InfoDot } from '../components/InfoDot';
// R39: editor foto lengkap (putar/balik/luruskan/pangkas/perbaikan/ukuran)
// R79: PhotoEditor & VideoEditor kini lazy (lihat const di atas)
// R41: editor video lengkap WebCodecs (putar/balik/luruskan/pangkas/perbaikan/ukuran)
import { convertVideoToMp4, h264EncodeSupported, planVideoEdit, realtimeEngineSupported, recorderMp4Supported, saveEditedVideo, videoEditorSupported, videoFormatOf, webmHint } from '../lib/videoeditor';
// R59: Quick Look — tahan kartu foto utk pratinjau cepat
// R93: video ikut; pratinjau kecil tampil selama jari menahan + asli tajam.
import { PEEK_DRIFT_PX, PEEK_MS, PEEK_MOVE_PX, peekAllowed } from '../lib/quicklook';
import { HOLD_RING_MS, RADIAL_ITEM_R, RING_R, clampCenter, hitItemIndex, itemCenter, ringPct } from '../lib/radialmenu'; // R96: menu lingkar
// R30: korpus teks OCR — hasil baca teks tersimpan lokal & ikut dicari
import { OCR_BULK_MAX, ocrAll, ocrDelete, ocrPrune, ocrSave, onOcrChange, pickOcrTargets, planOcrSave, type OcrEntry } from '../lib/ocrcorpus';
import { PH_BULK_MAX, computePhash, onPhChange, phAll, phPrune, phSave, pickPhTargets, planPhSave, twinGroups, type PhEntry } from '../lib/phash';
import { labelSuggestions, onSlChange, pickSlTargets, planSlSave, slAll, slDelete, slPrune, slSave, slText, SL_BULK_MAX, SL_MIN_SIM, SL_TOP, SL_VOCAB, type SlEntry, type SlSuggestion } from '../lib/slabels';

type F = 'all' | 'review' | 'pending' | 'synced' | 'failed';
const FILTERS: [F, string][] = [['all', 'Semua'], ['review', 'Perlu nama'], ['pending', 'Menunggu'], ['synced', 'Tersinkron'], ['failed', 'Gagal']];
const matchS = (f: F, p: PhotoRec) => p.state !== 'delete_pending' && (
  f === 'all' || (f === 'review' && p.state === 'needs_review') || (f === 'pending' && (p.state === 'ready_to_upload' || p.state === 'uploading')) ||
  (f === 'synced' && p.state === 'synced') || (f === 'failed' && (p.state === 'upload_failed' || p.state === 'quota_blocked')));
const label = (p: PhotoRec) => (p.state === 'synced' && p.loc === 'none' ? 'Di cloud' : ({ needs_review: 'Perlu nama', ready_to_upload: 'Antre', uploading: 'Mengunggah', synced: 'Cloud ✓', upload_failed: 'Gagal', quota_blocked: 'Kuota penuh', delete_pending: 'Menghapus' }[p.state]));
const cls = (s: PhotoRec['state']) => (s === 'synced' ? 'synced' : s === 'upload_failed' || s === 'quota_blocked' ? 'failed' : 'pend');
/** Rilis 20: deteksi media audio — cek kind DAN mime (tahan terhadap data lama/remote). */
const isAudio = (p: PhotoRec) => p.kind === 'audio' || p.mime.startsWith('audio/');

type Preset = '' | 'today' | '7d' | '30d' | 'month';
const PRESETS: [Preset, string][] = [['', 'Semua waktu'], ['today', 'Hari ini'], ['7d', '7 hari'], ['30d', '30 hari'], ['month', 'Bulan ini']];

/** R30: status dialog "Indeks teks" (bangun korpus OCR massal). */
type OcrBulkState = { open: boolean; busy: boolean; done: number; total: number; ok: number; fail: number; skip: number; words: number; label: string; pct: number | null; err: string };
const OCR_BULK_IDLE: OcrBulkState = { open: false, busy: false, done: 0, total: 0, ok: 0, fail: 0, skip: 0, words: 0, label: '', pct: null, err: '' };
/** R31: status dialog "Cari kembar" (bangun indeks pHash massal). */
type PhBulkState = { open: boolean; busy: boolean; done: number; total: number; ok: number; fail: number; skip: number; label: string; err: string };
const PH_BULK_IDLE: PhBulkState = { open: false, busy: false, done: 0, total: 0, ok: 0, fail: 0, skip: 0, label: '', err: '' };
/** R32: status dialog "Label pintar" (saran label AI massal). */
type SlBulkState = { open: boolean; busy: boolean; done: number; total: number; ok: number; fail: number; skip: number; label: string; pct: number | null; err: string };
const SL_BULK_IDLE: SlBulkState = { open: false, busy: false, done: 0, total: 0, ok: 0, fail: 0, skip: 0, label: '', pct: null, err: '' };
function presetRange(p: Preset): { from: number | null; to: number | null } {
  const n = new Date();
  const day = new Date(n.getFullYear(), n.getMonth(), n.getDate()).getTime();
  if (p === 'today') return { from: day, to: null };
  if (p === '7d') return { from: day - 6 * 86400000, to: null };
  if (p === '30d') return { from: day - 29 * 86400000, to: null };
  if (p === 'month') return { from: new Date(n.getFullYear(), n.getMonth(), 1).getTime(), to: null };
  return { from: null, to: null };
}
const SORTS: [SortKey, string][] = [
  ['captured', 'Waktu ambil'], ['name', 'Nama anak'], ['class', 'Kelas'],
  ['size', 'Ukuran berkas'], ['device', 'Perangkat'], ['status', 'Status'],
];

function shareToast(o: { result: string; error?: string }, okMsg?: string) {
  if (o.result === 'shared') { toast(okMsg || 'Dibagikan', 'ok'); return; }
  if (o.result === 'cancelled') { toast('Berbagi dibatalkan', 'info'); return; }
  if (o.result === 'unsupported') { toast('Perangkat ini tidak mendukung berbagi berkas', 'info', 4000); return; }
  if (o.error === 'no-blob') { toast('Berkas belum tersedia — periksa koneksi lalu coba lagi', 'err', 4500); return; }
  if (o.error === 'NotAllowedError' || o.error === 'InvalidStateError' || o.error === 'SecurityError') {
    toast('Berkas sudah disiapkan — tekan Bagikan sekali lagi', 'info', 4500); return;
  }
  toast(`Gagal berbagi (${o.error ?? 'tanpa keterangan'}) — coba lagi`, 'err', 4500);
}

async function copyText(s: string): Promise<boolean> {
  try { await navigator.clipboard.writeText(s); return true; } catch { /* coba cara lama */ }
  try {
    const ta = document.createElement('textarea');
    ta.value = s;
    ta.style.position = 'fixed';
    ta.style.opacity = '0';
    document.body.appendChild(ta);
    ta.select();
    const ok = document.execCommand('copy');
    ta.remove();
    return ok;
  } catch { return false; }
}

function Cell({ p, onOpen, syncTick, selMode, selected, active, onToggle, onCtx, ocr, twin, onPeek, onPeekMenu, onRingShow, onRingStart, onRingMove, onRingEnd, onRingCancel }: {
  p: PhotoRec; onOpen: () => void; syncTick: number | null;
  selMode: boolean; selected: boolean; active?: boolean; onToggle: () => void; onCtx: (p: PhotoRec, x: number, y: number) => void; ocr?: boolean; twin?: string[];
  onPeek?: (p: PhotoRec, x: number, y: number) => void; onPeekMenu?: (p: PhotoRec, x: number, y: number) => void; // R59: Quick Look (tak diteruskan saat mode seret aktif) — R93: +posisi tekan
  onRingShow?: (p: PhotoRec, x: number, y: number, t0: number) => void; // R96: cincin progres mulai (bersama pratinjau)
  onRingStart?: (p: PhotoRec, x: number, y: number) => void; // R96: 2 detik penuh -> menu lingkar tampil
  onRingMove?: (x: number, y: number) => void; // R96: jari bergeser saat menu lingkar aktif (pilih aksi TANPA mengangkat)
  onRingEnd?: (x: number, y: number) => void; // R96: jari diangkat — induk menentukan: kena tombol = jalankan aksi, tidak = tutup
  onRingCancel?: () => void; // R96: batal (geser jauh sebelum 2 dtk / dialog ditutup)
}) {
  const [t, setT] = useState<Blob | null>(null);
  useEffect(() => {
    if (t) return;
    let ok = true;
    ensureThumb(p.id, false).then((b) => ok && setT(b));
    return () => { ok = false; };
  }, [p.id, p.loc, syncTick, t]);
  const url = useObjectUrl(t);
  const aud = isAudio(p);
  // R59: Quick Look — TAHAN kartu foto ±0,4 dtk -> pratinjau. R93: pratinjau
  // TETAP TAMPIL selama jari menahan. R96 (permintaan staf 2026-11-24):
  // menahan lebih lama mengisi CINCIN PROGRES mengelilingi titik tekan
  // (PEEK_MS -> HOLD_RING_MS); penuh 2 dtk -> MENU LINGKAR (Buka / Ubah
  // nama / Bagikan / Salin ke papan) — jari TIDAK perlu diangkat: geser ke
  // tombol aksi lalu lepas di sana. Lepas SEBELUM 2 dtk = menu konteks
  // biasa (klik-kanan) di titik lepas; lepas saat menu lingkar tampil tanpa
  // mengenai tombol = menu tertutup. Mouse tak berubah: klik = buka Detail,
  // klik kanan = menu. Mode seret (dragOn) memakai tahan 320ms sendiri —
  // induk tak meneruskan onPeek saat itu.
  const tPeek = useRef<number | null>(null);
  const tRing = useRef<number | null>(null);
  const startPos = useRef<{ x: number; y: number } | null>(null);
  const pressT0 = useRef<number>(0);
  const longFired = useRef(false);
  const ringAktif = useRef(false);
  const batalRing = useRef<() => void>(() => { /* diganti tiap render */ });
  batalRing.current = () => {
    ringAktif.current = false;
    onRingCancel?.();
  };
  useEffect(() => () => {
    if (tPeek.current != null) clearTimeout(tPeek.current);
    if (tRing.current != null) clearTimeout(tRing.current);
    if (ringAktif.current) batalRing.current(); // kartu lepas (virtualisasi) saat lingkar hidup -> tutup
  }, []);
  const clearHold = () => {
    if (tPeek.current != null) { clearTimeout(tPeek.current); tPeek.current = null; }
    if (tRing.current != null) { clearTimeout(tRing.current); tRing.current = null; }
  };
  // R60: kartu yang sedang terbuka di panel kanan — sorot + pastikan terlihat
  const ref = useRef<HTMLButtonElement | null>(null);
  useEffect(() => { if (active) ref.current?.scrollIntoView({ block: 'nearest', inline: 'nearest' }); }, [active]);
  return (
    <button ref={ref} className={`cell${aud ? ' audcell' : ''}${active ? ' dp-on' : ''}`} style={url ? { width: '100%', height: '100%', backgroundImage: `url(${url})` } : { width: '100%', height: '100%' }}
      onPointerDown={(e) => {
        longFired.current = false;
        ringAktif.current = false;
        if (!onPeek || !onPeekMenu || !peekAllowed(p.kind, selMode, e.pointerType)) return;
        startPos.current = { x: e.clientX, y: e.clientY };
        pressT0.current = performance.now();
        clearHold();
        tPeek.current = window.setTimeout(() => {
          tPeek.current = null;
          longFired.current = true;
          const sp = startPos.current;
          onPeek(p, sp?.x ?? 0, sp?.y ?? 0);
          onRingShow?.(p, sp?.x ?? 0, sp?.y ?? 0, pressT0.current); // R96: cincin progres ikut tampil
          try { navigator.vibrate?.(12); } catch { /* iPhone tak punya getar — diam saja */ }
        }, PEEK_MS);
        tRing.current = window.setTimeout(() => {
          tRing.current = null;
          ringAktif.current = true;
          const sp = startPos.current;
          onRingStart?.(p, sp?.x ?? 0, sp?.y ?? 0); // R96: menu lingkar siap — gesar jari ke aksi
          try { navigator.vibrate?.(20); } catch { /* */ }
        }, HOLD_RING_MS);
      }}
      onPointerMove={(e) => {
        if (ringAktif.current) { onRingMove?.(e.clientX, e.clientY); return; } // R96: sedang memilih aksi — geser TIDAK membatalkan
        if (tPeek.current == null || !startPos.current) {
          // pratinjau sudah tampil (belum 2 dtk): geser jauh = tutup pratinjau + cincin
          if (longFired.current && startPos.current) {
            const dx = e.clientX - startPos.current.x, dy = e.clientY - startPos.current.y;
            if (dx * dx + dy * dy > PEEK_DRIFT_PX * PEEK_DRIFT_PX) { clearHold(); batalRing.current(); }
          }
          return;
        }
        const dx = e.clientX - startPos.current.x, dy = e.clientY - startPos.current.y;
        if (dx * dx + dy * dy > PEEK_MOVE_PX * PEEK_MOVE_PX) { clearHold(); batalRing.current(); } // bergeser = maksud menggulir
      }}
      onPointerUp={(e) => {
        if (ringAktif.current) { // R96: lepas saat menu lingkar — kena aksi? tak kena? tutup
          ringAktif.current = false;
          longFired.current = true; // klik sisa tahan-lama: telan
          clearHold();
          onRingEnd?.(e.clientX, e.clientY);
          return;
        }
        if (longFired.current) { // R96: lepas < 2 dtk setelah pratinjau -> menu konteks biasa (titik lepas); geser jauh (gulir) = batal
          const sp = startPos.current;
          const dx = e.clientX - (sp?.x ?? e.clientX), dy = e.clientY - (sp?.y ?? e.clientY);
          clearHold();
          if (sp && dx * dx + dy * dy <= PEEK_DRIFT_PX * PEEK_DRIFT_PX && onPeekMenu) onPeekMenu(p, e.clientX, e.clientY);
          return; // longFired tetap true -> onClick menelannya
        }
        clearHold();
      }}
      onPointerCancel={() => { if (ringAktif.current) batalRing.current(); clearHold(); }}
      onClick={(e) => {
        if (longFired.current) { longFired.current = false; e.preventDefault(); return; } // klik sisa tahan-lama: telan
        if (selMode) onToggle(); else onOpen();
      }}
      onContextMenu={(e) => { e.preventDefault(); if (longFired.current) return; onCtx(p, e.clientX, e.clientY); }}
      aria-label={photoNames(p).join(', ') || 'Media'} aria-pressed={selMode ? selected : undefined}>
      {selMode && <span className={`selcheck ${selected ? 'on' : ''}`}>{selected ? '✓' : ''}</span>}
      {p.kind === 'video' && <span className="vidmark">▶</span>}
      {p.kind === 'video' && videoFormatOf(p.mime, p.filename) === 'webm' && <span className="vfmt webm oncell" title="WebM — tidak dapat diputar di iPhone/iPad">WebM</span>}
      {aud && <span className="audmark" aria-hidden="true">♪</span>}
      {ocr && <span className="ocrmark" aria-hidden="true">Aa</span>}
      {!selMode && twin && twin.length >= 2 && <span className="twinmark" title={`Foto kembar — ${twin.length} foto mirip terdeteksi (indeks perangkat ini)`}>×{twin.length}</span>}
      {!selMode && !!p.starred && <span className="starmark" title="Favorit" aria-label="Favorit">★</span>}
      {!url && p.loc === 'none' && (
        <span className="cell-ph" aria-hidden="true"><CloudOff size={18} />Di cloud</span>
      )}
      <span className={`st ${cls(p.state)}`}>{label(p)}</span>
    </button>
  );
}

function Row({ p, onOpen, syncTick, selMode, selected, active, onToggle, onCtx, ocr, twin }: {
  p: PhotoRec; onOpen: () => void; syncTick: number | null;
  selMode: boolean; selected: boolean; active?: boolean; onToggle: () => void; onCtx: (p: PhotoRec, x: number, y: number) => void; ocr?: boolean; twin?: string[];
}) {
  const [t, setT] = useState<Blob | null>(null);
  useEffect(() => {
    if (t) return;
    let ok = true;
    ensureThumb(p.id, false).then((b) => ok && setT(b));
    return () => { ok = false; };
  }, [p.id, p.loc, syncTick, t]);
  const url = useObjectUrl(t);
  // R60: baris yang sedang terbuka di panel kanan — sorot + pastikan terlihat
  const ref = useRef<HTMLTableRowElement | null>(null);
  useEffect(() => { if (active) ref.current?.scrollIntoView({ block: 'nearest', inline: 'nearest' }); }, [active]);
  return (
    <tr ref={ref} className={`${selected ? 'trsel' : ''}${active ? ' dp-on' : ''}`} onClick={selMode ? onToggle : onOpen}
      onContextMenu={(e) => { e.preventDefault(); onCtx(p, e.clientX, e.clientY); }}>
      {selMode && <td className="tchk"><input type="checkbox" checked={selected} readOnly aria-label={`Pilih ${photoNames(p).join(', ') || 'media'}`} /></td>}
      <td className="tthumb">{url ? <img src={url} alt="" /> : <span className="tthumb-ph" />}</td>
      <td className="tfile">{!!p.starred && <span className="tstar" title="Favorit">★ </span>}{twin && twin.length >= 2 && <span className="twin-ic" title={`Foto kembar — ${twin.length} foto mirip terdeteksi (R31)`}><Copy size={11} aria-hidden="true" /></span>}{ocr && <span className="ocr-ic" title="Punya teks OCR tersimpan (R30)"><FileText size={11} aria-hidden="true" /></span>}{p.kind === 'video' && <span className="tvid">▶ </span>}{p.kind === 'video' && videoFormatOf(p.mime, p.filename) === 'webm' && <span className="vfmt webm" title="WebM — tidak dapat diputar di iPhone/iPad">WebM</span>}{isAudio(p) && <span className="tvid">♪ </span>}{p.filename || '—'}</td>
      <td title={photoNames(p).join(', ')}>{photoNames(p).join(', ') || '—'}</td>
      <td>{p.className || '—'}</td>
      <td className="tfile">{p.activityName || '—'}</td>
      <td className="tnote">{p.note || ''}</td>
      <td>{p.deviceLabel || p.deviceId.slice(0, 8)}</td>
      <td className="twhen">{new Date(p.capturedAt).toLocaleDateString('id-ID')}</td>
      <td><span className={`tchip ${cls(p.state)}`}>{label(p)}</span></td>
    </tr>
  );
}

/** R29: baris Rincian — thumbnail besar + info lengkap (mode tampilan Rincian). */
function DetailRow({ p, onOpen, syncTick, selMode, selected, active, onToggle, onCtx, ocrWords, twin, slLabels }: {
  p: PhotoRec; onOpen: () => void; syncTick: number | null;
  selMode: boolean; selected: boolean; active?: boolean; onToggle: () => void; onCtx: (p: PhotoRec, x: number, y: number) => void; ocrWords?: number | null; twin?: string[]; slLabels?: string[];
}) {
  const [t, setT] = useState<Blob | null>(null);
  useEffect(() => {
    if (t) return;
    let ok = true;
    ensureThumb(p.id, false).then((b) => ok && setT(b));
    return () => { ok = false; };
  }, [p.id, p.loc, syncTick, t]);
  const url = useObjectUrl(t);
  const aud = isAudio(p);
  // R60: baris yang sedang terbuka di panel kanan — sorot + pastikan terlihat
  const ref = useRef<HTMLButtonElement | null>(null);
  useEffect(() => { if (active) ref.current?.scrollIntoView({ block: 'nearest', inline: 'nearest' }); }, [active]);
  return (
    <button ref={ref} className={'drow' + (selected ? ' drow-sel' : '') + (active ? ' dp-on' : '')} onClick={selMode ? onToggle : onOpen}
      onContextMenu={(e) => { e.preventDefault(); onCtx(p, e.clientX, e.clientY); }}>
      {selMode && <span className={`selcheck ${selected ? 'on' : ''}`}>{selected ? '✓' : ''}</span>}
      {url
        ? <img src={url} alt="" className="drow-thumb" />
        : <span className="drow-thumb drow-ph" aria-hidden="true">{aud ? '♪' : p.kind === 'video' ? '▶' : '·'}</span>}
      <span className="drow-body">
        <b className="drow-name">{photoNames(p).join(', ') || p.filename || 'Draft belum diberi nama'}</b>
        <span className="drow-sub">{[p.className, p.activityName].filter(Boolean).join(' · ') || '—'}</span>
        <span className="drow-sub dim">{new Date(p.capturedAt).toLocaleString('id-ID')} · {formatBytes(p.size)}{p.deviceLabel ? ` · ${p.deviceLabel}` : ''}</span>
        {ocrWords != null && ocrWords > 0 && <span className="ocr-chip" title="Teks OCR tersimpan di perangkat ini — bisa dicari"><FileText size={11} aria-hidden="true" />{ocrWords} kata</span>}
        {twin && twin.length >= 2 && <span className="twin-chip" title="Ada foto kembar (nyaris sama) — indeks perangkat ini"><Copy size={11} aria-hidden="true" />kembar ×{twin.length}</span>}
        {!!p.starred && <span className="twin-chip" title="Favorit — terlihat di semua perangkat"><Star size={11} aria-hidden="true" />favorit</span>}
        {slLabels && slLabels.length > 0 && <span className="sl-chip" title="Label pintar (AI di perangkat ini) — bisa difilter"><Tags size={11} aria-hidden="true" />{slLabels.slice(0, 2).join(' · ')}{slLabels.length > 2 ? ` +${slLabels.length - 2}` : ''}</span>}
      </span>
      <span className={`tchip ${cls(p.state)}`}>{label(p)}</span>
    </button>
  );
}

/** R96: CINCIN PROGRES tahan — lingkaran kecil mengelilingi titik tekan yang
 *  terisi selama menahan kartu (mulai saat pratinjau R93 muncul di PEEK_MS,
 *  penuh tepat di HOLD_RING_MS = 2 dtk). Mengisi via requestAnimationFrame;
 *  saat penuh, timer Cell (onRingStart) yang mengganti cincin ini menjadi
 *  menu lingkar — cincin hanya visualisasi, sumber kebenaran waktunya timer. */
function HoldRing({ x, y, t0 }: { x: number; y: number; t0: number }) {
  const [pct, setPct] = useState(0);
  useEffect(() => {
    let raf = 0;
    let hidup = true;
    const tick = () => {
      if (!hidup) return;
      setPct(ringPct(performance.now() - t0, PEEK_MS, HOLD_RING_MS));
      if (performance.now() - t0 < HOLD_RING_MS) raf = requestAnimationFrame(tick);
    };
    raf = requestAnimationFrame(tick);
    return () => { hidup = false; cancelAnimationFrame(raf); };
  }, [t0]);
  const C = 2 * Math.PI * RING_R;
  return (
    <div className="holdring" style={{ left: x, top: y }} aria-hidden="true">
      <svg width="56" height="56" viewBox="0 0 56 56">
        <circle className="hr-bg" cx="28" cy="28" r={RING_R} />
        <circle className="hr-fg" cx="28" cy="28" r={RING_R}
          strokeDasharray={C} strokeDashoffset={C * (1 - pct)} />
      </svg>
    </div>
  );
}

/** Satu aksi menu lingkar R96 — murni data (label + ikon + aksi). */
interface RingAct { label: string; icon: React.ReactNode; run: () => void }

/** R96: MENU LINGKAR — tombol aksi mengelilingi titik tekan (digunakan
 *  BERSAMA cincin progres: 2 dtk penuh -> RadialMenu menggantikan HoldRing).
 *  Seluruh overlay pointer-events:none — jari TIDAK diangkat sejak menekan
 *  kartu; posisi jari dilacak Cell (onRingMove/onRingEnd) dan tombol yang
 *  tersentuh disorot (hit dari induk). Melepas jari di tombol = jalankan. */
function RadialMenu({ x, y, hit, items }: { x: number; y: number; hit: number; items: RingAct[] }) {
  const vw = typeof window !== 'undefined' ? window.innerWidth : 0;
  const vh = typeof window !== 'undefined' ? window.innerHeight : 0;
  const c = clampCenter(x, y, vw, vh);
  return (
    <div className="radial" role="presentation" aria-hidden="true">
      <span className="radialcore" style={{ left: c.x, top: c.y }} />
      {items.map((it, i) => {
        const p = itemCenter(i, items.length, c.x, c.y);
        return (
          <span key={it.label} className={`radialitem${i === hit ? ' on' : ''}`} style={{ left: p.x, top: p.y, width: RADIAL_ITEM_R * 2, height: RADIAL_ITEM_R * 2 }}>
            {it.icon}
            <b>{it.label}</b>
          </span>
        );
      })}
    </div>
  );
}

/** R93: Quick Look ala Finder — kartu KECIL (±⅓ layar) di sisi BERLAWANAN
 *  titik tekan, tampil SELAMA jari masih menahan kartu galeri: lepas jari /
 *  geser jauh (PEEK_DRIFT_PX) / Esc / ketuk kartu = tutup. Menu konteks
 *  (tahan 1 dtk) muncul bersamaan & bertahan setelah jari diangkat.
 *  Foto: mini dulu lalu ASLI otomatis dimuat (blobForExport — cache sesi)
 *  supaya tajam. Video: poster mini lalu diputar langsung (senyap, streaming
 *  bila hanya ada di cloud; berkas lokal bila ada). */
function QuickLook({ p, px, py, onClose }: { p: PhotoRec; px: number; py: number; onClose: () => void }) {
  const isVid = p.kind === 'video';
  const [t, setT] = useState<Blob | null>(null); // mini (foto) / poster (video)
  const [full, setFull] = useState<Blob | null>(null); // R93: asli foto (tajam)
  const [vb, setVb] = useState<Blob | null>(null); // R93: berkas video lokal bila ada
  useEffect(() => {
    let ok = true;
    ensureThumb(p.id, false).then((b) => { if (ok) setT(b); });
    if (!isVid) blobForExport(p).then((b) => { if (ok && b) setFull(b); }).catch(() => {});
    else if (p.loc !== 'none') getBlob(p.id, p.loc).then((b) => { if (ok && b) setVb(b); }).catch(() => {});
    return () => { ok = false; };
  }, [p.id, p.loc, isVid]);
  const thumbUrl = useObjectUrl(t);
  const fullUrl = useObjectUrl(full);
  const vUrl = useObjectUrl(vb);
  useEffect(() => {
    const up = () => onClose(); // jari yang menahan kartu dilepas -> tutup
    const key = (e: KeyboardEvent) => { if (e.key === 'Escape') onClose(); };
    let origin: { x: number; y: number } | null = null;
    const move = (e: PointerEvent) => { // R93: bergeser jauh = tutup (maksud menggulir)
      if (!e.isPrimary) return;
      if (!origin) origin = { x: e.clientX, y: e.clientY };
      const dx = e.clientX - origin.x, dy = e.clientY - origin.y;
      if (dx * dx + dy * dy > PEEK_DRIFT_PX * PEEK_DRIFT_PX) onClose();
    };
    window.addEventListener('pointerup', up, { once: true });
    window.addEventListener('pointercancel', up, { once: true });
    window.addEventListener('pointermove', move);
    window.addEventListener('keydown', key);
    return () => {
      window.removeEventListener('pointerup', up);
      window.removeEventListener('pointercancel', up);
      window.removeEventListener('pointermove', move);
      window.removeEventListener('keydown', key);
    };
  }, [onClose]);
  // tampil di sisi berlawanan titik tekan: tekan di paruh atas -> kartu di bawah
  const below = py > 0 && py < (typeof window !== 'undefined' ? window.innerHeight * 0.5 : 1e9);
  const nama = photoNames(p).join(', ') || p.filename || 'Draft belum diberi nama';
  return (
    <div className={`qlk${below ? ' bawah' : ''}`} role="dialog" aria-label="Pratinjau cepat media" onPointerDown={(e) => { e.stopPropagation(); onClose(); }}>
      {isVid
        ? <video className="qlk-img" src={vUrl || `/api/photos/${p.id}/content`} muted playsInline autoPlay loop preload="metadata" />
        : (fullUrl || thumbUrl)
          ? <img className="qlk-img" src={(fullUrl ?? thumbUrl) || ''} alt={nama} />
          : <div className="qlk-load"><Eye size={22} aria-hidden="true" />memuat…</div>}
      <div className="qlk-cap">
        <b className="qlk-name">{nama}</b>
        <span className="qlk-sub">{new Date(p.capturedAt).toLocaleString('id-ID')}</span>
        {!isVid && !fullUrl && thumbUrl && <span className="qlk-hint">memuat asli…</span>}
      </div>
    </div>
  );
}

/** R57: navigasi antar item di modal Detail — panah ‹ › + usap kiri/kanan.
 *  `prev`/`next` null = tidak ada tetangga di sisi itu (tombol disembunyikan). */
type DetailNav = { prev: (() => void) | null; next: (() => void) | null };

function Detail({ ai, p, nav, veEng, pane, onClose, onEdit, folderName, ocrEntry, onSaveOcr, onDeleteOcr, twinPeers, slEntry, onSuggestSl, onSaveSl, onDeleteSl }: { ai: AiModules; p: PhotoRec; nav?: DetailNav; veEng?: 'webcodecs' | 'realtime' | null; pane?: boolean; onClose: () => void; onEdit: () => void; folderName?: string; ocrEntry?: OcrEntry; onSaveOcr: (text: string) => Promise<void>; onDeleteOcr: () => Promise<void>; twinPeers?: { id: string; name: string; at: number }[]; slEntry?: SlEntry; onSuggestSl: (onProgress: (label: string, pct: number | null) => void) => Promise<SlSuggestion[]>; onSaveSl: (labels: string[]) => Promise<void>; onDeleteSl: () => Promise<void> }) {
  const [blob, setBlob] = useState<Blob | null>(null);
  const [thumb, setThumb] = useState<Blob | null>(null);
  const [dl, setDl] = useState(false);
  const [sh, setSh] = useState(false);
  const [loaded, setLoaded] = useState(false);
  const vidRef = useRef<HTMLVideoElement>(null);
  const [frameBusy, setFrameBusy] = useState(false);
  // R18b: tag momen video (lokal per perangkat)
  const [moments, setMoments] = useState<MomentTag[]>([]);
  const [momLabel, setMomLabel] = useState('');
  // R19: studio video — durasi dari FrameStrip + potong salinan
  const [vdur, setVdur] = useState<number | null>(null);
  const [trimOpen, setTrimOpen] = useState(false);
  const [tFrom, setTFrom] = useState(0);
  const [tTo, setTTo] = useState(0);
  const [trimPct, setTrimPct] = useState<number | null>(null);
  const [trimErr, setTrimErr] = useState('');
  const [trimBusy, setTrimBusy] = useState(false);
  // Rilis 20: ekstrak suara video → WAV
  const [extOpen, setExtOpen] = useState(false);
  const [extBusy, setExtBusy] = useState(false);
  const [extPct, setExtPct] = useState<number | null>(null);
  const [extLabel, setExtLabel] = useState('');
  const [extErr, setExtErr] = useState('');
  // R25: bersihkan suara (peredam derau) untuk audio & video
  const [dnOpen, setDnOpen] = useState(false);
  const [dnBusy, setDnBusy] = useState(false);
  const [dnPct, setDnPct] = useState<number | null>(null);
  const [dnLabel, setDnLabel] = useState('');
  const [dnErr, setDnErr] = useState('');
  const [dnLevel, setDnLevel] = useState<DenoiseLevel>(DEFAULT_DENOISE_LEVEL);
  const [adur, setAdur] = useState<number | null>(null);
  // R26: baca teks di foto (OCR) untuk foto
  const [ocrBusy, setOcrBusy] = useState(false);
  const [ocrPct, setOcrPct] = useState<number | null>(null);
  const [ocrLabel, setOcrLabel] = useState('');
  const [ocrErr, setOcrErr] = useState('');
  const [ocrText, setOcrText] = useState('');
  // R30: simpan teks OCR ke korpus pencarian (lokal per perangkat)
  const [ocrSaveBusy, setOcrSaveBusy] = useState(false);
  const [ocrSaveErr, setOcrSaveErr] = useState('');
  // R32: label pintar — saran label AI dari teks foto (lokal per perangkat)
  const [dslBusy, setDslBusy] = useState(false);
  const [dslPct, setDslPct] = useState<number | null>(null);
  const [dslLbl, setDslLbl] = useState('');
  const [dslErr, setDslErr] = useState('');
  const [dslSug, setDslSug] = useState<SlSuggestion[] | null>(null);
  const [dslPick, setDslPick] = useState<Set<string>>(new Set());
  // R34: bersih salinan lokal (per foto)
  const [lcl, setLcl] = useState(false);
  // R39: editor foto lengkap — modal sunting (hasil = salinan baru, asli tak berubah)
  const [peOpen, setPeOpen] = useState(false);
  // R41: editor video lengkap WebCodecs — modal sunting (hasil = salinan baru MP4)
  const [veOpen, setVeOpen] = useState(false);
  // R57: kepala modal ringkas — nama file paling atas; rincian di balik tombol (i);
  // alat video (tag/potong/sunting/suara/bersihkan) jadi strip ikon akordeon.
  const [infoOpen, setInfoOpen] = useState(false);
  const [vtool, setVtool] = useState<null | 'tag' | 'trim' | 'edit' | 'sound' | 'clean' | 'convert'>(null);
  // R58: konversi WebM -> MP4 (perbaikan video iPhone) — salinan baru, progres + jujur
  const [cvBusy, setCvBusy] = useState(false);
  const [cvPct, setCvPct] = useState<number | null>(null);
  const [cvLabel, setCvLabel] = useState('');
  const [cvErr, setCvErr] = useState('');
  const swipe = useRef<{ x: number; y: number } | null>(null);
  // R61: mesin zoom media Detail — pinch 2 jari, geser saat zoom, ketuk-dua-kali
  // (1x↔2,5x), roda mouse/trackpad, tombol +/−. ARBITRASI GESTURE: saat belum
  // zoom (1x) mesin TIDAK menyentuh gesture 1 jari → usap antar-item (R57) tetap
  // jalan; begitu zoom aktif, usap 1 jari = geser media (pindah item ditahan).
  const dzVpRef = useRef<HTMLDivElement>(null);
  const dzStRef = useRef<HTMLDivElement>(null);
  const pzRef = useRef<PinchZoom | null>(null);
  const [dzLabel, setDzLabel] = useState('1×');
  const isVideo = p.kind === 'video';
  // R58: lencana format video — WebM tak bisa diputar di iPhone/iPad (akar keluhan staf)
  const fmt = isVideo ? videoFormatOf(p.mime, p.filename) : null;
  const audio = isAudio(p);
  // R89: gerbang Sunting video = ADA MESIN — 'webcodecs' (cepat) ATAU
  // 'realtime' (MediaRecorder, ± selama durasi video). R57 dulu menyembunyikan
  // menu total di perangkat tanpa H.264 'avc' — akar "fiturnya tidak ada" di
  // lapangan; sekarang editor tampil bila salah satu mesin hidup.
  const engNow = veEng ?? (videoEditorSupported() ? 'webcodecs' : realtimeEngineSupported() ? 'realtime' : null);
  const veGate = engNow != null;
  const veConv = engNow === 'webcodecs' || recorderMp4Supported(); // R89: konversi WebM→MP4 butuh mesin yang pasti menghasilkan MP4
  const hasPrev = !!nav?.prev;
  const hasNext = !!nav?.next;
  // R57: panah kiri/kanan di papan tombol (desktop) — usap tetap utama di HP.
  useEffect(() => {
    if (!nav) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'ArrowLeft' && nav.prev) nav.prev();
      else if (e.key === 'ArrowRight' && nav.next) nav.next();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [nav?.prev, nav?.next]);
  useEffect(() => { setLoaded(false); setBlob(null); getBlob(p.id, p.loc).then((b) => { setBlob(b); setLoaded(true); }); }, [p.id, p.loc]);
  // R61: pasang mesin zoom pada viewport media (foto & video; audio tak perlu zoom).
  // Sekali per jenis media; ganti item = hardReset (lihat efek p.id di bawah).
  useEffect(() => {
    if (audio) return;
    const vp = dzVpRef.current, st = dzStRef.current;
    if (!vp || !st) return;
    const pz = new PinchZoom({
      onZoom: (z) => setDzLabel(z.s < 1.05 ? '1×' : `${z.s.toFixed(1).replace('.', ',')}×`),
    });
    pz.attach(vp, st);
    pzRef.current = pz;
    return () => { pz.detach(); pzRef.current = null; };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [audio]);
  // R61: pindah item (usap/panah/klik kartu lain) → kembali 1x tanpa sisa transform
  useEffect(() => { pzRef.current?.hardReset(); setDzLabel('1×'); }, [p.id]);
  useEffect(() => { if (!blob && !isVideo && !audio) ensureThumb(p.id, true).then(setThumb); }, [p.id, blob, isVideo, audio]);
  useEffect(() => { prefetchExportBlob(p); }, [p.id, p.loc, p.size]);
  useEffect(() => { setMoments(getMoments(p.id)); setMomLabel(''); }, [p.id]);
  useEffect(() => { setVdur(null); setTrimOpen(false); setTrimPct(null); setTrimErr(''); setTFrom(0); setTTo(0); setExtOpen(false); setExtErr(''); setExtBusy(false); setExtPct(null); setAdur(null); setDnOpen(false); setDnBusy(false); setDnPct(null); setDnErr(''); setDnLevel(DEFAULT_DENOISE_LEVEL); setOcrBusy(false); setOcrPct(null); setOcrErr(''); setOcrText(ocrEntry?.text ?? ''); setDslBusy(false); setDslPct(null); setDslLbl(''); setDslErr(''); setDslSug(null); setDslPick(new Set()); setCvBusy(false); setCvPct(null); setCvLabel(''); setCvErr(''); }, [p.id]);
  useEffect(() => { if (vdur != null && tTo === 0 && tFrom === 0) setTTo(vdur); }, [vdur, tFrom, tTo]);
  const url = useObjectUrl(isVideo ? blob : blob ?? thumb);
  const missingLocal = loaded && !blob && p.loc !== 'none';
  const remoteOnly = p.loc === 'none' || missingLocal;
  const when = new Date(p.capturedAt).toLocaleString('id-ID');

  async function grabFrame() {
    setFrameBusy(true);
    try {
      const r = await exportVideoFrame(p, vidRef.current?.currentTime ?? 0, vidRef.current);
      toast(`Frame tersimpan sebagai foto: ${r.filename}`, 'ok', 4500);
    } catch (e: any) { toast(e?.message ?? 'Gagal mengambil frame.', 'err', 4500); }
    finally { setFrameBusy(false); }
  }

  async function runTrim() {
    setTrimErr('');
    setTrimPct(0);
    setTrimBusy(true);
    try { vidRef.current?.pause(); } catch { /* */ }
    try {
      const plan = planTrim(vdur ?? 0, tFrom, tTo);
      if (!plan.ok) throw new Error(plan.error);
      const out = await trimVideo(blob!, plan.from, plan.to, (pct) => setTrimPct(pct));
      const saved = await saveTrimmedVideo(p, out.blob);
      toast(`Potongan tersimpan: ${saved.filename}${out.audioKept ? '' : ' (tanpa suara — kebijakan browser)'}`, 'ok', 5000);
      setTrimOpen(false);
    } catch (e: any) {
      setTrimErr(e?.message ?? 'Gagal memotong video.');
    } finally {
      setTrimPct(null);
      setTrimBusy(false);
    }
  }

  /** R58: konversi WebM → MP4 (salinan baru) — jalur perbaikan video iPhone.
   *  Pipeline = editor video tanpa edit (identitas): H.264 + AAC + muxer MP4;
   *  tombol hanya muncul di perangkat yang sanggup (gerbang veGate sama dgn editor). */
  async function runConvert() {
    setCvErr(''); setCvPct(0); setCvLabel('Menyiapkan…'); setCvBusy(true);
    try { vidRef.current?.pause(); } catch { /* */ }
    try {
      let src = blob;
      if (!src) {
        setCvLabel('Mengunduh video dari cloud…');
        src = await downloadFull(p);
      }
      if (!src) throw new Error('Video tidak tersedia. Periksa koneksi lalu coba lagi.');
      const r = await convertVideoToMp4(src, (pct, stage) => { setCvPct(pct); setCvLabel(stage); });
      setCvLabel('Menyimpan…');
      const saved = await saveEditedVideo(p, r.blob, '_mp4', r.mime);
      toast(`Konversi tersimpan: ${saved.filename}${r.audioKept ? '' : ' (tanpa suara — kebijakan browser)'}`, 'ok', 5000);
      setVtool(null);
    } catch (e: any) {
      setCvErr(e?.message ?? 'Gagal mengonversi video.');
    } finally {
      setCvBusy(false); setCvPct(null);
    }
  }
  // Rilis 20: ambil suara video → rekaman audio WAV baru (video asli utuh).
  async function runExtract() {
    setExtErr('');
    setExtBusy(true);
    setExtPct(null);
    setExtLabel('Menyiapkan…');
    try {
      vidRef.current?.pause();
    } catch { /* */ }
    try {
      let src = blob;
      if (!src) {
        setExtLabel('Mengunduh video dari cloud…');
        src = await downloadFull(p);
      }
      if (!src) throw new Error('Video tidak tersedia. Periksa koneksi lalu coba lagi.');
      const r = await extractAudioWav(src, (label, pct) => { setExtLabel(label); setExtPct(pct); });
      const saved = await saveAudioCopy(p, r.blob);
      toast(`Rekaman audio tersimpan: ${saved.filename}`, 'ok', 5000);
      setExtOpen(false);
    } catch (e: any) {
      setExtErr(e?.message ?? 'Gagal mengambil suara video.');
    } finally {
      setExtBusy(false);
      setExtPct(null);
    }
  }
  // R25: bersihkan suara (audio/video) → salinan WAV mono 32 kHz, derau diredam AI.
  async function runDenoise() {
    setDnErr('');
    setDnBusy(true);
    setDnPct(null);
    setDnLabel('Menyiapkan…');
    try {
      vidRef.current?.pause();
    } catch { /* */ }
    try {
      let src = blob;
      if (!src) {
        setDnLabel('Mengunduh media dari cloud…');
        src = await downloadFull(p);
      }
      if (!src) throw new Error('Media tidak tersedia. Periksa koneksi lalu coba lagi.');
      const r = await denoiseToWav(src, dnLevel, (label, pct) => { setDnLabel(label); setDnPct(typeof pct === 'number' ? pct : null); });
      setDnLabel('Menyimpan…');
      const saved = await saveDenoisedAudio(p, r.blob);
      toast(`Suara bersih tersimpan: ${saved.filename}`, 'ok', 5000);
      setDnOpen(false);
    } catch (e: any) {
      setDnErr(e?.message ?? 'Gagal membersihkan suara.');
    } finally {
      setDnBusy(false);
      setDnPct(null);
    }
  }
  // R26: baca teks di foto -> tampil + salin (foto asli tidak berubah).
  async function runOcr() {
    setOcrErr('');
    setOcrBusy(true);
    setOcrPct(null);
    setOcrText('');
    setOcrLabel('Menyiapkan…');
    try {
      let src = blob;
      if (!src) {
        setOcrLabel('Mengunduh foto dari cloud…');
        src = await downloadFull(p);
      }
      if (!src) throw new Error('Foto tidak tersedia. Periksa koneksi lalu coba lagi.');
      const text = await ocrPhoto(src, (label, pct) => { setOcrLabel(label); setOcrPct(typeof pct === 'number' ? pct : null); });
      setOcrText(text);
    } catch (e: any) {
      setOcrErr(e?.message ?? 'Gagal membaca teks.');
    } finally {
      setOcrBusy(false);
      setOcrPct(null);
    }
  }
  /** R30: simpan/perbarui teks foto ini ke korpus pencarian (lokal). */
  async function doSaveOcr() {
    setOcrSaveErr('');
    setOcrSaveBusy(true);
    try { await onSaveOcr(ocrText); }
    catch (e: any) { setOcrSaveErr(e?.message ?? 'Gagal menyimpan teks.'); }
    finally { setOcrSaveBusy(false); }
  }
  /** R32: minta saran label pintar untuk foto ini (mesin AI di perangkat). */
  async function runSlSuggest() {
    setDslErr(''); setDslBusy(true); setDslPct(null); setDslLbl('Menyiapkan mesin label…');
    try {
      const sug = await onSuggestSl((l, pct) => { setDslLbl(l); setDslPct(typeof pct === 'number' ? pct : null); });
      setDslSug(sug);
      setDslPick(new Set(sug.map((s) => s.label)));
    } catch (e: any) { setDslErr(e?.message ?? 'Gagal menghitung saran label.'); }
    finally { setDslBusy(false); setDslPct(null); }
  }
  /** R32: simpan label terpilih untuk foto ini. */
  async function doSaveSl() {
    setDslErr('');
    try {
      await onSaveSl([...dslPick]);
      setDslSug(null);
    } catch (e: any) { setDslErr(e?.message ?? 'Gagal menyimpan label.'); }
  }
  return (
    <div className={`modal${pane ? ' dp' : ''}`} onClick={onClose}>
      {/* R36: tombol tutup eksplisit — klik backdrop & Esc tetap bisa */}
      <button type="button" className="mx" onClick={onClose} aria-label="Tutup tampilan" title="Tutup (Esc)">×</button>
      <div className="sheet" onClick={(e) => e.stopPropagation()}>
        {/* R57: kepala modal ringkas — NAMA FILE paling atas (permintaan staf),
            rincian di balik tombol (i), panah ‹ › untuk pindah antar item. */}
        <div className="dhead">
          {(hasPrev || hasNext) && (
            <button className="dnav" onClick={() => nav?.prev?.()} disabled={!hasPrev} aria-label="Item sebelumnya" title="Sebelumnya (atau usap ke kanan)"><ChevronLeft size={20} /></button>
          )}
          <b className="dfname" title={p.filename || 'Draft belum diberi nama'}>{p.filename || 'Draft belum diberi nama'}</b>
          {fmt && <span className={`vfmt ${fmt}`} title={fmt === 'webm' ? 'Format WebM — tidak dapat diputar di iPhone/iPad' : 'Format MP4 — bisa diputar di semua perangkat'}>{fmt === 'webm' ? 'WebM' : 'MP4'}</span>}
          <button className={`icon-btn ${infoOpen ? 'on' : ''}`} onClick={() => setInfoOpen((v) => !v)} aria-pressed={infoOpen} aria-label="Info detail item" title="Info detail"><Info size={17} /></button>
          {(hasPrev || hasNext) && (
            <button className="dnav" onClick={() => nav?.next?.()} disabled={!hasNext} aria-label="Item berikutnya" title="Berikutnya (atau usap ke kiri)"><ChevronRight size={20} /></button>
          )}
        </div>
        {/* R57: media — usap kiri/kanan untuk pindah item (panah & papan tombol juga bisa).
            R61: saat media sedang di-zoom, usap 1 jari = GESER media (bukan pindah item). */}
        <div className="dmedia"
          onTouchStart={(e) => { const t = e.touches[0]; swipe.current = { x: t.clientX, y: t.clientY }; }}
          onTouchEnd={(e) => {
            const t0 = swipe.current; swipe.current = null;
            if (!t0 || !nav || pzRef.current?.isZoomed) return; // R61: zoom aktif → usap jangan pindah item
            const t = e.changedTouches[0];
            const dx = t.clientX - t0.x, dy = t.clientY - t0.y;
            if (Math.abs(dx) > 56 && Math.abs(dx) > Math.abs(dy) * 1.4) { if (dx < 0) nav.next?.(); else nav.prev?.(); }
          }}>
          {audio ? (
            <audio className="daud" controls preload="metadata" src={blob ? (url ?? undefined) : `/api/photos/${p.id}/content`} onLoadedMetadata={(e) => setAdur(e.currentTarget.duration)} />
          ) : (
            <div className="dzvp" ref={dzVpRef}>
              <div className="dzst" ref={dzStRef}>
                {isVideo ? (
                  <video ref={vidRef} src={blob ? (url ?? undefined) : `/api/photos/${p.id}/content`} controls playsInline preload="metadata" />
                ) : url ? <img src={url} alt={photoNames(p).join(', ')} /> : <p className="empty">{remoteOnly ? 'Foto ada di cloud. Unduh untuk melihatnya.' : 'Berkas lokal tidak ditemukan.'}</p>}
              </div>
              {(isVideo || url) && (
                <div className="dzctl" role="toolbar" aria-label="Zoom media">
                  <button className="dzb" type="button" onClick={() => pzRef.current?.zoomBy(1 / 1.3)} aria-label="Perkecil" title="Perkecil"><ZoomOut size={15} /></button>
                  <button className={`dzb dzlab${dzLabel !== '1×' ? ' on' : ''}`} type="button" onClick={() => pzRef.current?.reset()} aria-label="Kembalikan ke ukuran penuh" title="Kembali 1×">{dzLabel}</button>
                  <button className="dzb" type="button" onClick={() => pzRef.current?.zoomBy(1.3)} aria-label="Perbesar" title="Perbesar"><ZoomIn size={15} /></button>
                </div>
              )}
            </div>
          )}
        </div>
        {/* R58: video WebM — catatan jujur di bawah media (badge + arah solusi).
            Di perangkat yang tak bisa konversi (iPhone), petunjuk mengarah ke Android/PC. */}
        {isVideo && fmt === 'webm' && (
          <p className="webm-note"><AlertTriangle size={15} aria-hidden="true" />{webmHint(fmt, veConv)}</p>
        )}
        {/* R57: foto — editor + unduh berdampingan 2 KOLOM (permintaan staf:
            ringkas); penjelasan lengkap ada di kepala modal editor itu sendiri. */}
        {!isVideo && !audio && (blob || p.state === 'synced') && (
          <div className="dtwo">
            <button className="btn" onClick={() => setPeOpen(true)} title="Buka editor foto — putar/pangkas/perbaiki; hasil = salinan baru" aria-label="Buka editor foto"><Crop size={17} />Editor</button>
            <button className="btn" disabled={dl} onClick={async () => {
              setDl(true);
              try {
                if (remoteOnly) { setBlob(await downloadFull(p)); toast('Foto asli tersimpan di perangkat ini.', 'ok'); }
                else { const okE = await exportPhoto(p); toast(okE ? 'Foto asli diunduh' : 'Gagal mengekspor', okE ? 'ok' : 'err'); }
              } catch (e: any) { toast(e?.status === 0 ? 'Tidak ada koneksi.' : e?.message || 'Gagal mengunduh foto.', 'err'); }
              finally { setDl(false); }
            }} title={remoteOnly ? 'Unduh foto asli ke perangkat ini' : 'Unduh / ekspor foto asli'} aria-label="Unduh foto asli"><Download size={17} />{dl ? 'Memuat…' : 'Unduh'}</button>
          </div>
        )}
        {isVideo && (blob
          ? <Suspense fallback={<div className="hint" style={{ marginTop: 8 }}>Menyiapkan strip video…</div>}>
              <FrameStrip blob={blob} playerRef={vidRef} onGrab={grabFrame} grabBusy={frameBusy}
                grabLabel="Jadikan foto di posisi ini (strip film)" onReady={setVdur} />
            </Suspense>
          : <button className="btn block" style={{ marginTop: 8 }} disabled={frameBusy} onClick={grabFrame}>
              <Camera size={16} />{frameBusy ? 'Mengambil frame… (video besar bisa lama)' : 'Jadikan foto frame saat ini (posisi pemutar)'}
            </button>
        )}
        {/* R57: alat video jadi STRIP IKON ringkas (permintaan staf: dulu 4 panel
            menumpuk & berantakan) — ketuk ikon untuk membuka panelnya, satu
            panel terbuka pada satu waktu. */}
        {isVideo && (
          <div className="dtools" role="toolbar" aria-label="Alat video">
            <button className={`btn ico${vtool === 'tag' ? ' primary' : ''}`} onClick={() => setVtool((v) => (v === 'tag' ? null : 'tag'))} aria-pressed={vtool === 'tag'} title="Tag momen — tandai detik penting, ketuk chip utk lompat" aria-label="Tag momen video"><Tag size={17} /></button>
            {blob && (
              <button className={`btn ico${vtool === 'trim' ? ' primary' : ''}`} onClick={() => setVtool((v) => (v === 'trim' ? null : 'trim'))} aria-pressed={vtool === 'trim'} title="Potong video — salinan baru dari potongan terpilih" aria-label="Potong video"><Scissors size={17} /></button>
            )}
            {veGate && (
              <button className={`btn ico${vtool === 'edit' ? ' primary' : ''}`} onClick={() => setVtool((v) => (v === 'edit' ? null : 'edit'))} aria-pressed={vtool === 'edit'} title="Sunting video — putar/pangkas/perbaiki (WebCodecs); salinan baru" aria-label="Sunting video"><Clapperboard size={17} /></button>
            )}
            {veConv && fmt === 'webm' && (
              <button className={`btn ico${vtool === 'convert' ? ' primary' : ''}`} onClick={() => setVtool((v) => (v === 'convert' ? null : 'convert'))} aria-pressed={vtool === 'convert'} title="Konversi ke MP4 — salinan baru yang bisa diputar di iPhone/iPad" aria-label="Konversi ke MP4"><FileVideo size={17} /></button>
            )}
            <button className={`btn ico${vtool === 'sound' ? ' primary' : ''}`} onClick={() => setVtool((v) => (v === 'sound' ? null : 'sound'))} aria-pressed={vtool === 'sound'} title="Ambil suaranya — rekaman audio WAV baru dari video" aria-label="Ambil suaranya (WAV)"><Music size={17} /></button>
            {ai.denoise && denoiseSupported() && (
              <button className={`btn ico${vtool === 'clean' ? ' primary' : ''}`} onClick={() => setVtool((v) => (v === 'clean' ? null : 'clean'))} aria-pressed={vtool === 'clean'} title="Bersihkan suaranya — redam derau AI di perangkat" aria-label="Bersihkan suaranya"><Sparkles size={17} /></button>
            )}
          </div>
        )}
        {/* R57: audio — alat peredam derau juga jadi strip ikon. */}
        {audio && ai.denoise && denoiseSupported() && (blob || p.state === 'synced') && (
          <div className="dtools" role="toolbar" aria-label="Alat audio">
            <button className={`btn ico${vtool === 'clean' ? ' primary' : ''}`} onClick={() => setVtool((v) => (v === 'clean' ? null : 'clean'))} aria-pressed={vtool === 'clean'} title="Bersihkan suaranya — redam derau AI di perangkat" aria-label="Bersihkan suaranya"><Sparkles size={17} /></button>
          </div>
        )}
        {isVideo && vtool === 'tag' && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><Tag size={15} /> Tag momen video<InfoDot title="Tag momen video" text={'Tandai detik penting (cth: sambutan, penampilan) — ketuk chip untuk melompat ke posisi itu. Tersimpan di perangkat ini, tidak diunggah.'} /></b>
            <div className="row" style={{ marginTop: 8 }}>
              <input className="input" style={{ flex: 1, minWidth: 0 }} maxLength={24} value={momLabel}
                onChange={(e) => setMomLabel(e.target.value)} placeholder="nama momen (opsional)" aria-label="Nama momen" />
              <button className="btn" onClick={() => {
                const t = vidRef.current?.currentTime ?? 0;
                const r = addMoment(p.id, t, momLabel);
                if (!r.ok) { toast(r.error, 'err'); return; }
                setMoments(r.tags); setMomLabel('');
                toast(`Tag ${fmtTs(t)} ditambahkan`, 'ok', 1600);
              }}><Tag size={16} />Tandai posisi pemutar</button>
            </div>
            {moments.length > 0 && (
              <div className="momchips" style={{ marginTop: 8 }}>
                {moments.map((m) => (
                  <span key={m.t} className="momchip">
                    <button className="momjump" title="Lompat ke posisi ini"
                      onClick={() => { const v = vidRef.current; if (v) { v.currentTime = m.t; v.play().catch(() => { }); } }}>
                      [{fmtTs(m.t)}]{m.label ? ` ${m.label}` : ''}
                    </button>
                    <button className="momdel" aria-label={`Hapus tag ${fmtTs(m.t)}`}
                      onClick={() => setMoments(removeMoment(p.id, m.t))}>×</button>
                  </span>
                ))}
              </div>
            )}
          </div>
        )}
        {isVideo && blob && vtool === 'trim' && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><Scissors size={15} /> Potong video (salinan baru)</b>
            <p className="hint">Membuat SALINAN baru dari potongan yang dipilih — video asli tidak berubah dan tetap tersimpan.</p>
            {!trimOpen ? (
              <button className="btn" style={{ marginTop: 8 }} disabled={vdur == null} onClick={() => { setTFrom(0); setTTo(vdur ?? 0); setTrimErr(''); setTrimOpen(true); }}>
                {vdur == null ? 'Durasi belum terbaca…' : 'Pilih potongan…'}
              </button>
            ) : (
              <>
                <div className="trimrow">
                  <span className="trimlab">Mulai</span>
                  <button onClick={() => setTFrom((t) => Math.max(0, +(t - 0.1).toFixed(2)))} aria-label="Mulai mundur 0,1 detik">−0.1</button>
                  <span className="fscur2">{fmtDur(tFrom)}</span>
                  <button onClick={() => setTFrom((t) => Math.min(tTo - MIN_TRIM_SEC, +(t + 0.1).toFixed(2)))} aria-label="Mulai maju 0,1 detik">+0.1</button>
                  <button className="btn sm" onClick={() => setTFrom(Math.min(vidRef.current?.currentTime ?? 0, Math.max(0, (vdur ?? 0) - MIN_TRIM_SEC)))} title="Pakai posisi pemutar sekarang">Dari pemutar</button>
                </div>
                <div className="trimrow">
                  <span className="trimlab">Selesai</span>
                  <button onClick={() => setTTo((t) => Math.max(tFrom + MIN_TRIM_SEC, +(t - 0.1).toFixed(2)))} aria-label="Selesai mundur 0,1 detik">−0.1</button>
                  <span className="fscur2">{fmtDur(tTo)}</span>
                  <button onClick={() => setTTo((t) => Math.min(vdur ?? t, +(t + 0.1).toFixed(2)))} aria-label="Selesai maju 0,1 detik">+0.1</button>
                  <button className="btn sm" onClick={() => setTTo(Math.min(vidRef.current?.currentTime ?? tTo, (vdur ?? 0)))} title="Pakai posisi pemutar sekarang">Dari pemutar</button>
                </div>
                <p className="hint">Terpilih: <b>{fmtDur(Math.max(0, tTo - tFrom))}</b> dari total {vdur != null ? fmtDur(vdur) : '?'} — geser pemutar ke atas, lalu ketuk "Dari pemutar", atau atur dengan tombol 0,1 detik.</p>
                <p className="trimwarn">Jujur soal proses: video digambar ulang (re-encode) di perangkat — prosesnya ± selama potongan (biarkan layar menyala), kualitas mengikuti tingkat kompresi workspace, dan suara ikut bila browser mengizinkan.</p>
                {trimErr && <p className="err-text" role="alert">{trimErr}</p>}
                {trimPct != null ? (
                  <div style={{ marginTop: 10 }}>
                    <div className="meter" role="progressbar" aria-valuenow={trimPct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres pemotongan"><div style={{ width: `${trimPct}%` }} /></div>
                    <p className="hint">Memproses {trimPct}% — jangan tutup layar ini.</p>
                  </div>
                ) : (
                  <div className="row" style={{ marginTop: 10 }}>
                    <button className="btn primary" disabled={trimBusy} onClick={runTrim}><Scissors size={16} />Potong &amp; simpan salinan</button>
                    <button className="btn" disabled={trimBusy} onClick={() => setTrimOpen(false)}>Batal</button>
                  </div>
                )}
              </>
            )}
          </div>
        )}
        {isVideo && (blob || p.state === 'synced') && veGate && vtool === 'edit' && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><Clapperboard size={15} /> Sunting video (salinan baru)<InfoDot title="Sunting video (salinan baru)" text={'Putar, balik, luruskan, pangkas (bebas atau rasio 1:1/4:3/16:9), perbaiki cerah/kontras/warna, lalu ubah ukuran — semua diproses DI PERANGKAT ini; mesin otomatis: WebCodecs (cepat) bila sanggup, kalau tidak mesin realtime (proses ± selama durasi video). Video asli tidak berubah; hasilnya SALINAN BARU (MP4 bila perangkat sanggup, selain itu WebM — nama berakhiran _sunting) yang langsung ikut antre unggah seperti media baru.'} /></b>
            <button className="btn" style={{ marginTop: 8 }} onClick={() => setVeOpen(true)}><Clapperboard size={16} />Buka editor video</button>
          </div>
        )}
        {/* R58: konversi WebM -> MP4 — perbaikan video iPhone (salinan baru _mp4). */}
        {isVideo && fmt === 'webm' && veConv && (blob || p.state === 'synced') && vtool === 'convert' && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><FileVideo size={15} /> Konversi ke MP4 (salinan baru)<InfoDot title="Konversi ke MP4 (salinan baru)" text={'Video WebM tidak bisa diputar di iPhone/iPad. Konversi ini membuat SALINAN BARU berformat MP4 (nama berakhiran _mp4) yang bisa diputar di semua perangkat — video asli tidak berubah dan tetap tersimpan. Diproses di perangkat ini dengan WebCodecs: video digambar ulang mengikuti tingkat kompresi workspace, suara ikut bila browser mengizinkan, proses kira-kira selama durasi video (biarkan layar menyala).'} /></b>
            <p className="hint">Salinan MP4 langsung ikut antre unggah seperti media baru.</p>
            {(() => { const pl = vdur != null ? planVideoEdit(vdur, videoSpec()) : null; return pl
              ? (pl.ok
                ? <p className="hint">Video ini {fmtDur(vdur ?? 0)} — perkiraan hasil ±{(pl.estBytes / 1e6).toFixed(0)} MB. Layar harus tetap menyala selama proses.</p>
                : <p className="err-text" role="alert">{pl.error}</p>)
              : <p className="hint">Durasi belum terbaca — proses tetap bisa jalan; batas aman diperiksa ulang saat mulai.</p>; })()}
            {cvErr && <p className="err-text" role="alert">{cvErr}</p>}
            {cvBusy ? (
              <div style={{ marginTop: 10 }}>
                {cvPct != null ? (
                  <>
                    <div className="meter" role="progressbar" aria-valuenow={cvPct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres konversi"><div style={{ width: `${cvPct}%` }} /></div>
                    <p className="hint">{cvLabel} {cvPct}% — jangan tutup layar ini.</p>
                  </>
                ) : <p className="hint">{cvLabel} — jangan tutup layar ini.</p>}
              </div>
            ) : (
              <div className="row" style={{ marginTop: 10 }}>
                <button className="btn primary" disabled={vdur != null && !planVideoEdit(vdur, videoSpec()).ok} onClick={runConvert}><FileVideo size={16} />Konversi &amp; simpan</button>
              </div>
            )}
          </div>
        )}
        {isVideo && (blob || p.state === 'synced') && vtool === 'sound' && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><Music size={15} /> Ambil suaranya (WAV)<InfoDot title="Ambil suaranya (WAV)" text={'Membuat REKAMAN AUDIO BARU dari suara video — video asli tidak berubah. Hasil: WAV mono 32 kHz (±2 MB/menit), langsung ikut antre unggah seperti media lain.'} /></b>
            {!extOpen ? (
              <button className="btn" style={{ marginTop: 8 }} disabled={vdur == null || extBusy} onClick={() => { setExtErr(''); setExtOpen(true); }}>
                {vdur == null ? 'Durasi belum terbaca…' : `Ambil suara ${fmtDur(vdur)} → ±${(wavBytesFor(vdur) / 1e6).toFixed(1)} MB`}
              </button>
            ) : extBusy ? (
              <div style={{ marginTop: 10 }}>
                {extPct != null ? (
                  <>
                    <div className="meter" role="progressbar" aria-valuenow={extPct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres ekstrak audio"><div style={{ width: `${extPct}%` }} /></div>
                    <p className="hint">{extLabel} {extPct}% — jangan tutup layar ini.</p>
                  </>
                ) : <p className="hint">{extLabel}</p>}
              </div>
            ) : (
              <>
                {(() => { const pl = planExtract(vdur ?? 0); return pl.ok
                  ? <p className="hint">Video ini {fmtDur(vdur ?? 0)} — perkiraan hasil ±{(pl.bytes / 1e6).toFixed(1)} MB (mono 32 kHz).</p>
                  : <p className="err-text" role="alert">{pl.error}</p>; })()}
                {extErr && <p className="err-text" role="alert">{extErr}</p>}
                <div className="row" style={{ marginTop: 10 }}>
                  <button className="btn primary" disabled={vdur == null || !planExtract(vdur ?? 0).ok} onClick={runExtract}><Music size={16} />Ekstrak &amp; simpan</button>
                  <button className="btn" onClick={() => setExtOpen(false)}>Batal</button>
                </div>
              </>
            )}
          </div>
        )}
        {(audio || isVideo) && ai.denoise && denoiseSupported() && (blob || p.state === 'synced') && vtool === 'clean' && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><Sparkles size={15} /> Bersihkan suaranya (peredam derau)<InfoDot title="Bersihkan suaranya (peredam derau)" text={'Membuat SALINAN AUDIO BARU dengan derau latar diredam AI di perangkat ini — media asli tidak berubah. Dirancang untuk SUARA BICARA (pidato, sambutan, wawancara); musik atau bunyi non-bicara bisa ikut teredam. Hasil: WAV mono 32 kHz (±2 MB/menit), langsung ikut antre unggah. Pemakai pertama mengunduh ±24 MB (mesin + model) — selanjutnya tersimpan di perangkat.'} /></b>
            {!dnOpen ? (
              <button className="btn" style={{ marginTop: 8 }} disabled={dnBusy || (isVideo ? vdur : adur) == null} onClick={() => { setDnErr(''); setDnOpen(true); }}>
                {(isVideo ? vdur : adur) == null ? 'Durasi belum terbaca…' : `Bersihkan suara ${fmtDur((isVideo ? vdur : adur) ?? 0)}…`}
              </button>
            ) : dnBusy ? (
              <div style={{ marginTop: 10 }}>
                {dnPct != null ? (
                  <>
                    <div className="meter" role="progressbar" aria-valuenow={dnPct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres bersihkan suara"><div style={{ width: `${dnPct}%` }} /></div>
                    <p className="hint">{dnLabel} {dnPct}% — jangan tutup layar ini.</p>
                  </>
                ) : <p className="hint">{dnLabel} — jangan tutup layar ini.</p>}
              </div>
            ) : (
              <>
                <p className="fs-section">Tingkat peredaman</p>
                <div className="row wrap">
                  {DENOISE_LEVELS.map((lv) => (
                    <button key={lv.id} className={`chip ${dnLevel === lv.id ? 'sel' : ''}`} disabled={dnBusy} onClick={() => setDnLevel(lv.id)}>{lv.label}</button>
                  ))}
                </div>
                <p className="hint">{DENOISE_LEVELS.find((x) => x.id === dnLevel)?.note}</p>
                {(() => { const pl = planDenoise((isVideo ? vdur : adur) ?? 0); return pl.ok
                  ? <p className="hint">Media ini {fmtDur((isVideo ? vdur : adur) ?? 0)} — perkiraan hasil ±{(pl.bytes / 1e6).toFixed(1)} MB (mono 32 kHz). Layar harus tetap menyala selama proses.</p>
                  : <p className="err-text" role="alert">{pl.error}</p>; })()}
                {dnErr && <p className="err-text" role="alert">{dnErr}</p>}
                <div className="row" style={{ marginTop: 10 }}>
                  <button className="btn primary" disabled={!planDenoise((isVideo ? vdur : adur) ?? 0).ok} onClick={runDenoise}><Sparkles size={16} />Bersihkan &amp; simpan</button>
                  <button className="btn" onClick={() => setDnOpen(false)}>Batal</button>
                </div>
              </>
            )}
          </div>
        )}
        {!isVideo && !audio && twinPeers && twinPeers.length > 0 && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><Copy size={15} /> Foto kembar terdeteksi<InfoDot title="Foto kembar terdeteksi" text={`${twinPeers.length} foto lain di galeri ini terindikasi nyaris sama (retake, dobel unggah, salinan) — berdasarkan sidik jari visual yang dihitung di perangkat ini. Periksa dan hapus yang tidak diperlukan lewat menu tiap foto; penanda ini hanya tersimpan di perangkat ini, foto asli tidak berubah.`} /></b>
            <div>
              {twinPeers.slice(0, 10).map((t) => <span key={t.id} className="twin-peer">{t.name} · {new Date(t.at).toLocaleDateString('id-ID')}</span>)}
              {twinPeers.length > 10 && <span className="twin-peer">+{twinPeers.length - 10} lagi</span>}
            </div>
          </div>
        )}
        {!isVideo && !audio && ai.labels && smartSupported() && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><Tags size={15} /> Label pintar (AI)<InfoDot title="Label pintar (AI)" text={'Saran label otomatis (mis. upacara, menggambar, dokumen) dihitung dari teks foto — nama, kelas, catatan, dan hasil Baca teks bila ada — dengan mesin AI DI PERANGKAT ini. Label tersimpan hanya di perangkat ini (TIDAK diunggah) dan bisa difilter lewat baris chip di galeri. Pemakai pertama mengunduh ±163 MB (sekali saja — lewat wifi).'} /></b>
            {slEntry && slEntry.labels.length > 0 && (
              <div className="sl-row">{slEntry.labels.map((l) => <span key={l} className="sl-tag sel"><Tags size={11} aria-hidden="true" />{l}</span>)}</div>
            )}
            {slEntry && slEntry.labels.length === 0 && <p className="hint">Sudah dianalisis — belum ada label yang cocok (teks foto ini terlalu minim).</p>}
            {dslSug ? (
              <>
                <p className="fs-section">{dslSug.length ? `Saran (${dslSug.length}) — pilih yang cocok lalu simpan` : 'Tidak ada saran'}</p>
                {dslSug.length === 0 && <p className="hint">Tidak ada label yang cukup mirip — teks foto ini terlalu minim. Tambah catatan atau jalankan Indeks teks dulu.</p>}
                <div className="sl-row">
                  {dslSug.map((s) => (
                    <button key={s.label} className={`sl-tag${dslPick.has(s.label) ? ' sel' : ''}`} onClick={() => setDslPick((m) => { const n = new Set(m); if (n.has(s.label)) n.delete(s.label); else n.add(s.label); return n; })}
                      aria-pressed={dslPick.has(s.label)}>{s.label} <span className="sl-sim">{Math.round(s.sim * 100)}%</span></button>
                  ))}
                </div>
                <div className="row wrap" style={{ marginTop: 8 }}>
                  <button className="btn primary" disabled={!dslPick.size} onClick={() => void doSaveSl()}><Tags size={16} />Simpan {dslPick.size} label</button>
                  <button className="btn" disabled={dslBusy} onClick={() => { setDslSug(null); setDslErr(''); }}>Tutup saran</button>
                </div>
              </>
            ) : dslBusy ? (
              <div style={{ marginTop: 10 }}>
                {dslPct != null ? (
                  <>
                    <div className="meter" role="progressbar" aria-valuenow={dslPct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres label pintar"><div style={{ width: `${dslPct}%` }} /></div>
                    <p className="hint">{dslLbl} {dslPct}% — jangan tutup layar ini.</p>
                  </>
                ) : <p className="hint">{dslLbl} — jangan tutup layar ini.</p>}
              </div>
            ) : (
              <div className="row wrap" style={{ marginTop: 10 }}>
                <button className="btn primary" onClick={runSlSuggest}><Tags size={16} />{slEntry ? 'Sarankan ulang' : 'Sarankan label'}</button>
                {slEntry && slEntry.labels.length > 0 && (
                  <button className="btn danger" onClick={async () => {
                    if (await appConfirm('Label tersimpan pada foto ini akan dihapus dari perangkat ini. Foto aslinya tidak berubah.', { title: 'Hapus label pintar?', okLabel: 'Hapus label', danger: true })) {
                      try { await onDeleteSl(); setDslSug(null); } catch { toast('Gagal menghapus label.', 'err'); }
                    }
                  }}><Trash2 size={16} />Hapus label</button>
                )}
              </div>
            )}
            {dslErr && <p className="err-text" role="alert">{dslErr}</p>}
          </div>
        )}
        {!isVideo && !audio && ai.ocr && ocrSupported() && (blob || p.state === 'synced') && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><FileText size={15} /> Baca teks di foto (OCR)<InfoDot title="Baca teks di foto (OCR)" text={'Mengubah tulisan di foto (pengumuman, spanduk, dokumen, papan tulis) menjadi teks yang bisa disalin — foto asli tidak berubah dan hasilnya TIDAK diunggah: tersimpan hanya di perangkat ini supaya bisa dicari lewat kotak pencarian galeri. Pemakai pertama mengunduh ±5 MB (mesin + data bahasa Indonesia), selanjutnya tersimpan di perangkat. Paling akurat untuk teks cetak yang jelas dan terang; tulisan tangan hasilnya sering berantakan — sunting hasilnya sebelum disimpan bila perlu.'} /></b>
            {ocrEntry && (
              <p className="ocr-saved"><FileText size={13} /> Terindeks pencarian — {ocrEntry.words} kata · {new Date(ocrEntry.at).toLocaleDateString('id-ID')}</p>
            )}
            {ocrBusy ? (
              <div style={{ marginTop: 10 }}>
                {ocrPct != null ? (
                  <>
                    <div className="meter" role="progressbar" aria-valuenow={ocrPct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres baca teks"><div style={{ width: `${ocrPct}%` }} /></div>
                    <p className="hint">{ocrLabel} {ocrPct}% — jangan tutup layar ini.</p>
                  </>
                ) : <p className="hint">{ocrLabel} — jangan tutup layar ini.</p>}
              </div>
            ) : ocrText ? (
              <>
                <p className="fs-section">{ocrEntry ? 'Teks tersimpan — sunting bila perlu lalu perbarui' : 'Hasil'} ({countWords(ocrText)} kata) — periksa dulu sebelum dipakai</p>
                <textarea className="input" value={ocrText} spellCheck={false} onChange={(e) => setOcrText(e.target.value)}
                  style={{ height: 'auto', minHeight: 120, resize: 'vertical', fontSize: 13, lineHeight: 1.45 }}
                  aria-label="Hasil baca teks — bisa disunting sebelum disimpan" />
                <div className="row wrap" style={{ marginTop: 8 }}>
                  <button className="btn primary" disabled={ocrSaveBusy || !ocrText.trim()} onClick={() => void doSaveOcr()}>
                    {ocrSaveBusy ? 'Menyimpan…' : ocrEntry ? 'Perbarui teks tersimpan' : 'Simpan ke pencarian'}
                  </button>
                  <button className="btn" disabled={ocrSaveBusy} onClick={async () => { const ok = await copyText(ocrText); toast(ok ? 'Teks tersalin ke papan klip' : 'Gagal menyalin — salin manual dari kotak hasil', ok ? 'ok' : 'err'); }}><Copy size={16} />Salin teks</button>
                  {ocrEntry ? (
                    <button className="btn danger" disabled={ocrSaveBusy} onClick={async () => {
                      if (await appConfirm(`Teks ${ocrEntry.words} kata pada foto ini akan dihapus dari perangkat ini. Foto aslinya tidak berubah.`, { title: 'Hapus teks dari pencarian?', okLabel: 'Hapus teks', danger: true })) {
                        try { await onDeleteOcr(); } catch { toast('Gagal menghapus teks.', 'err'); }
                      }
                    }}><Trash2 size={16} />Hapus dari pencarian</button>
                  ) : (
                    <button className="btn" disabled={ocrSaveBusy} onClick={() => setOcrText('')}>Hapus hasil</button>
                  )}
                  <button className="btn" disabled={ocrSaveBusy} onClick={runOcr}><RefreshCw size={16} />Baca ulang</button>
                </div>
                {ocrSaveErr && <p className="err-text" role="alert">{ocrSaveErr}</p>}
              </>
            ) : (
              <>
                {ocrErr && <p className="err-text" role="alert">{ocrErr}</p>}
                <div className="row wrap" style={{ marginTop: 10 }}>
                  <button className="btn primary" onClick={runOcr}><FileText size={16} />Baca teks di foto ini</button>
                </div>
                {ocrEntry && <p className="hint">Sudah ada teks tersimpan — baca ulang hanya mengisi kotak hasil; teks tersimpan baru berubah setelah ditekan Perbarui.</p>}
              </>
            )}
          </div>
        )}
        {audio && remoteOnly && (
          <button className="btn block" style={{ marginTop: 8 }} disabled={dl} onClick={async () => {
            setDl(true);
            try { setBlob(await downloadFull(p)); }
            catch (e: any) { toast(e?.status === 0 ? 'Tidak ada koneksi.' : e?.message || 'Gagal mengunduh audio.', 'err'); }
            finally { setDl(false); }
          }}><Download size={18} />{dl ? 'Mengunduh…' : 'Simpan salinan audio di perangkat ini (untuk offline)'}</button>
        )}
        {isVideo && !blob && (
          <button className="btn block" style={{ marginTop: 8 }} disabled={dl} onClick={async () => {
            setDl(true);
            try { setBlob(await downloadFull(p)); }
            catch (e: any) { toast(e?.status === 0 ? 'Tidak ada koneksi.' : e?.message || 'Gagal mengunduh video.', 'err'); }
            finally { setDl(false); }
          }}><Download size={18} />{dl ? 'Menyimpan…' : 'Simpan salinan di perangkat ini (untuk offline)'}</button>
        )}
        {/* R57: rincian item di balik tombol (i) di kepala — modal tetap ringkas. */}
        {infoOpen && (
          <div className="dinfo">
            <div className="kv"><span>Jenis</span><b>{audio ? 'Audio' : isVideo ? 'Video' : 'Foto'}</b></div>
            <div className="kv"><span>Nama</span><b>{photoNames(p).join(', ') || '—'}</b></div>
            <div className="kv"><span>Kelas / Project</span><b>{[p.className, p.activityName].filter(Boolean).join(' · ') || '—'}</b></div>
            {p.note && <div className="kv"><span>Catatan</span><b>{p.note}</b></div>}
            {folderName && <div className="kv"><span>Folder</span><b>{folderName}</b></div>}
            <div className="kv"><span>Diambil</span><b>{when}</b></div>
            <div className="kv"><span>Ukuran</span><b>{formatBytes(p.size)}</b></div>
            <div className="kv"><span>Perangkat</span><b>{p.deviceLabel || p.deviceId.slice(0, 8)}</b></div>
            {p.gps && <div className="kv"><span>Tanda lokasi</span><b><MapPin size={13} style={{ verticalAlign: -2 }} /> ±{Math.round(p.gps.acc)} m — {new Date(p.gps.at).toLocaleDateString('id-ID')} (perangkat ini)</b></div>}
            <div className="kv"><span>Status</span><b>{label(p)}</b></div>
            {p.dupHold && <p className="err-text" role="status">Menunggu keputusan: mirip foto yang sudah ada di galeri ini (anti-dobel R50).</p>}
            {p.uploadSkip && <p className="hint">Sengaja tidak diunggah ke cloud (mirip foto lain) — tersimpan hanya di perangkat ini.</p>}
            {p.lastError && <p className="err-text">{p.lastError}</p>}
          </div>
        )}
        <div className="row wrap" style={{ marginTop: 12 }}>
          <button className="btn ico" onClick={onEdit} title={p.state === 'needs_review' ? 'Beri nama' : 'Ubah'} aria-label={p.state === 'needs_review' ? 'Beri nama' : 'Ubah'}><Pencil size={18} /></button>
          <button className="btn ico" onClick={async () => { const n = await toggleStar(p.id); if (n) toast(n.starred ? 'Ditandai favorit — ikut sinkron ke semua perangkat.' : 'Bintang favorit dilepas.', 'ok'); }} title={p.starred ? 'Batal favorit' : 'Favorit'} aria-label={p.starred ? 'Batal favorit' : 'Favorit'}><Star size={18} /></button>
          {p.state === 'synced' && ( // R90: sampah — tombol arsip/pulihkan di panel Detail
            <button className="btn ico" onClick={async () => { const n = await setArchived(p.id, !(p.archived ?? 0)); if (n) toast(n.archived ? 'Dipindahkan ke Sampah — bisa dipulihkan kapan saja lewat Saring → Sampah.' : 'Item dipulihkan ke galeri utama di semua perangkat.', 'ok'); }} title={p.archived ? 'Pulihkan dari sampah' : 'Masukkan ke Sampah'} aria-label={p.archived ? 'Pulihkan dari sampah' : 'Masukkan ke Sampah'}>{!!p.archived ? <Undo2 size={18} /> : <Archive size={18} />}</button>
          )}
          {(p.state === 'upload_failed' || p.state === 'quota_blocked') && <button className="btn" onClick={() => { retryAll(); onClose(); }}><RefreshCw size={18} />Coba lagi</button>}
          {p.dupHold && <button className="btn" onClick={async () => { await resolveDup(p.id, true); toast('Tetap dikirim — foto ikut antre unggah.', 'ok'); }}><Upload size={18} />Tetap kirim</button>}
          {p.dupHold && <button className="btn" onClick={async () => { await resolveDup(p.id, false); toast('Dilewati — foto tetap aman di perangkat ini dan tidak diunggah.', 'info', 5000); }}><X size={18} />Lewati</button>}
          {p.uploadSkip && <button className="btn" onClick={async () => { await unskipUpload(p.id); toast('Foto ikut antre dikirim ke cloud.', 'ok'); }}><Upload size={18} />Kirim juga ke cloud</button>}
          <button className="btn ico" disabled={sh} onClick={async () => {
            setSh(true);
            try { shareToast(await sharePhoto(p)); }
            finally { setSh(false); }
          }} title={sh ? 'Menyiapkan…' : 'Bagikan'} aria-label={sh ? 'Menyiapkan…' : 'Bagikan'}><Share2 size={18} /></button>
          <button className="btn ico" onClick={async () => { const ok = await exportPhoto(p); toast(ok ? 'Diunduh' : 'Gagal mengekspor', ok ? 'ok' : 'err'); }} title="Ekspor — unduh berkas asli ke perangkat ini" aria-label="Ekspor"><Download size={18} /></button>
          {p.state === 'synced' && p.loc !== 'none' && (
            <button className="btn ico" disabled={lcl} onClick={async () => {
              const jenis = audio ? 'audio ini' : isVideo ? 'video ini' : 'foto ini';
              if (!(await appConfirm(`Hapus salinan lokal ${jenis} dari perangkat (±${formatBytes(p.size)})? Aman: tetap ada di cloud dan galeri tetap menampilkannya — dibuka lagi lewat unduhan cloud (perlu internet). Thumbnail kecil tetap tersimpan.`, { title: 'Hapus salinan lokal', danger: true, okLabel: 'Hapus salinan' }))) return;
              setLcl(true);
              try {
                const freed = await cleanLocalOne(p);
                toast(freed > 0 ? `Salinan lokal dihapus — ±${formatBytes(freed)} terbebaskan` : 'Sudah tidak ada salinan lokal di perangkat ini.', freed > 0 ? 'ok' : 'info');
              } catch { toast('Gagal menghapus salinan lokal. Coba lagi.', 'err'); }
              finally { setLcl(false); }
            }} title={lcl ? 'Menghapus…' : 'Hapus salinan lokal — aman, tetap ada di cloud'} aria-label="Hapus salinan lokal"><HardDrive size={18} /></button>
          )}
          <button className="btn ico danger" onClick={async () => {
            const msg = p.state === 'synced' ? 'Hapus item ini dari perangkat DAN dari cloud? Tindakan ini tidak dapat dibatalkan.' : 'Hapus item ini dari perangkat? Tindakan ini tidak dapat dibatalkan.';
            if (!(await appConfirm(msg, { title: 'Hapus item', danger: true, okLabel: 'Hapus' }))) return;
            try { await removePhoto(p.id); onClose(); } catch (e: any) { toast(e.message, 'err'); }
          }} title="Hapus" aria-label="Hapus"><Trash2 size={18} /></button>
        </div>
      </div>
      {peOpen && <LazyModal><PhotoEditor p={p} onClose={() => setPeOpen(false)} onSaved={() => setPeOpen(false)} /></LazyModal>}
      {veOpen && <LazyModal><VideoEditor p={p} onClose={() => setVeOpen(false)} onSaved={() => setVeOpen(false)} /></LazyModal>}
    </div>
  );
}

/** R50: gambar mini untuk modal tinjau kembar (pola Cell: ensureThumb + objectURL). */
function DupThumb({ p, syncTick }: { p: PhotoRec; syncTick: number | null }) {
  const [t, setT] = useState<Blob | null>(null);
  useEffect(() => {
    let ok = true;
    ensureThumb(p.id, false).then((b) => ok && setT(b));
    return () => { ok = false; };
  }, [p.id, syncTick]);
  const url = useObjectUrl(t);
  return url ? <img src={url} alt="" /> : <span className="dup-ph" aria-hidden="true">…</span>;
}

/** R50: modal tinjau foto yang ditahan anti-dobel — satu per satu dengan
 *  pembanding foto mirip yang sudah ada. Keputusan staf: "Tetap kirim" /
 *  "Lewati (simpan di perangkat)". Foto TIDAK PERNAH dihapus otomatis. */
function DupReview({ held, photos, syncTick, onClose }: { held: PhotoRec[]; photos: PhotoRec[]; syncTick: number | null; onClose: () => void }) {
  const [i, setI] = useState(0);
  const [busy, setBusy] = useState(false);
  const cur = held[Math.min(i, held.length - 1)];
  if (!cur) return null;
  const peers = (cur.dupOf ?? []).map((id) => photos.find((p) => p.id === id)).filter((p): p is PhotoRec => !!p).slice(0, 4);
  async function decide(send: boolean) {
    setBusy(true);
    try { await resolveDup(cur.id, send); }
    finally {
      setBusy(false);
      if (i + 1 < held.length) setI(i + 1); else onClose();
    }
  }
  return (
    <div className="modal" onClick={busy ? undefined : onClose}>
      <div className="sheet dup-modal" role="dialog" aria-label="Tinjau foto mirip" onClick={(e) => e.stopPropagation()}>
        <div className="row" style={{ alignItems: 'center', gap: 8 }}>
          <b style={{ flex: 1 }}>Foto mirip — {i + 1} dari {held.length}</b>
          <button className="btn" onClick={onClose} disabled={busy}><X size={16} />Tutup</button>
        </div>
        <p className="hint" style={{ margin: '6px 0 0' }}>Foto berikut terdeteksi mirip dengan foto yang sudah ada di galeri ini (sidik jari visual dihitung di perangkat; hash tidak diunggah). Periksa — kirim bila memang beda, lewati bila dobel.</p>
        <div className="dup-compare">
          <div className="dup-side">
            <DupThumb p={cur} syncTick={syncTick} />
            <b>Foto baru</b>
            <span className="hint">{photoNames(cur).join(', ') || cur.filename || 'Draft'} · {new Date(cur.capturedAt).toLocaleString('id-ID')}</span>
          </div>
          <div className="dup-side">
            <b>Mirip dengan</b>
            {peers.map((q) => (
              <div key={q.id} className="dup-peer">
                <DupThumb p={q} syncTick={syncTick} />
                <span className="hint">{photoNames(q).join(', ') || q.filename} · {q.state === 'synced' ? 'sudah di cloud' : 'ada di galeri'} · {new Date(q.capturedAt).toLocaleDateString('id-ID')}</span>
              </div>
            ))}
            {peers.length === 0 && <p className="hint">Foto pembanding sudah tidak ada di galeri.</p>}
          </div>
        </div>
        <div className="row" style={{ marginTop: 12 }}>
          <button className="btn primary" style={{ flex: 1 }} disabled={busy} onClick={() => decide(true)}><Upload size={16} />Tetap kirim</button>
          <button className="btn" style={{ flex: 1 }} disabled={busy} onClick={() => decide(false)}><X size={16} />Lewati (simpan di perangkat)</button>
        </div>
        <p className="hint" style={{ margin: '6px 0 0' }}>Foto yang dilewati tetap aman di perangkat ini — bisa dikirim nanti lewat Detail → "Kirim juga ke cloud".</p>
      </div>
    </div>
  );
}

/** Kartu QR (kanvas putih berpad 4 modul sunyi) untuk sebuah teks/URL. */
function QrCard({ text, size = 208 }: { text: string; size?: number }) {
  const ref = useRef<HTMLCanvasElement>(null);
  const [err, setErr] = useState('');
  useEffect(() => {
    const c = ref.current;
    if (!c) return;
    let m: boolean[][];
    try { m = qrMatrix(text, { ec: 'M' }); }
    catch (e: any) { setErr(e?.message ?? 'Gagal membuat QR'); return; }
    setErr('');
    const n = m.length;
    const quiet = 4;
    const dpr = window.devicePixelRatio || 1;
    const scale = Math.max(2, Math.floor((size * dpr) / (n + quiet * 2)));
    const px = (n + quiet * 2) * scale;
    c.width = px;
    c.height = px;
    c.style.width = `${size}px`;
    c.style.height = `${size}px`;
    const ctx = c.getContext('2d');
    if (!ctx) { setErr('Kanvas tidak tersedia'); return; }
    ctx.fillStyle = '#fff';
    ctx.fillRect(0, 0, px, px);
    ctx.fillStyle = '#000';
    for (let r = 0; r < n; r++) for (let col = 0; col < n; col++) if (m[r][col]) ctx.fillRect((col + quiet) * scale, (r + quiet) * scale, scale, scale);
  }, [text, size]);
  if (err) return <p className="err-text" style={{ textAlign: 'center' }}>{err}</p>;
  return <div className="albqrwrap"><canvas ref={ref} className="albqr" aria-label="Kode QR tautan" /></div>;
}

/** R45: modal "Bagikan folder" — tautan view-only dari isi folder saat ini (mesin album R17). */
function ShareLinkModal({ ready, skipped, audio, defaultTitle, onClose, onDone }: { ready: PhotoRec[]; skipped: number; audio: number; defaultTitle: string; onClose: () => void; onDone: () => void }) {
  const [title, setTitle] = useState(defaultTitle);
  const [dur, setDur] = useState<number | 'none'>(1440);
  const [custom, setCustom] = useState('');
  const [pin, setPin] = useState('');
  const [pin2, setPin2] = useState('');
  const [busy, setBusy] = useState(false);
  const [done, setDone] = useState<{ url: string; pin: string | null; label: string } | null>(null);

  const digits = (v: string) => v.replace(/\D/g, '').slice(0, 6);
  const customActive = custom.trim() !== '';
  const customMin = parseInt(custom.trim(), 10);
  const customValid = !customActive || (Number.isFinite(customMin) && customMin >= 1 && customMin <= 43200);
  const durVal: number | null = customActive ? customMin : dur === 'none' ? null : dur;
  const noExpiry = durVal === null;
  const titleCheck = validateAlbumTitle(title);
  const pinCheck = validateAlbumPin(pin);
  const pinErr = noExpiry && !pin ? 'Tautan tanpa batas waktu wajib memakai PIN.' : pin && !pinCheck.ok ? pinCheck.error : pin !== pin2 ? 'Konfirmasi PIN tidak sama.' : '';
  const canCreate = titleCheck.ok && customValid && !pinErr && !busy;
  const durLabel = customActive ? `${customMin} menit` : dur === 'none' ? 'tanpa batas waktu' : (DURATIONS.find(([m]) => m === dur)?.[1] ?? '');

  async function create() {
    if (!canCreate) return;
    setBusy(true);
    try {
      const r = await createAlbum({
        title,
        photoIds: ready.map((p) => p.id),
        durationMinutes: durVal,
        pin: pin || undefined,
      });
      setDone({ url: albumUrlAbsolute(r.url), pin: pin || null, label: durLabel });
    } catch (e: any) { toast(e?.message ?? 'Gagal membuat tautan.', 'err', 5000); }
    finally { setBusy(false); }
  }

  if (done) {
    return (
      <div className="modal" onClick={onDone}>
        <div className="sheet alb-sheet" onClick={(e) => e.stopPropagation()}>
          <b>Tautan siap dibagikan<InfoDot title="Tautan siap dibagikan" text={'Tautan berisi potret isi folder saat dibuat — item yang ditambahkan ke folder setelahnya tidak otomatis masuk. Item asli tetap utuh di arsip; penerima hanya bisa melihat &amp; mendengar (view-only), tidak bisa mengubah atau menghapus. Masa berlaku dihitung sejak tautan dibuat.'} /></b>
          <p className="hint">{ready.length} item{audio > 0 ? ` (termasuk ${audio} audio)` : ''} · {done.label} · potret isi folder saat ini</p>
          <QrCard text={done.url} />
          <div className="albcode">{done.url}</div>
          <div className="row wrap" style={{ marginTop: 10 }}>
            <button className="btn" onClick={async () => { toast(await copyText(done.url) ? 'Tautan disalin' : 'Gagal menyalin', 'ok'); }}><Copy size={16} />Salin tautan</button>
            <button className="btn" onClick={async () => {
              const text = albumShareText(titleCheck.ok ? titleCheck.v : defaultTitle, done.url, done.pin);
              try {
                if (navigator.share) { await navigator.share({ title: 'Tautan folder', text }); return; }
              } catch { return; }
              toast(await copyText(text) ? 'Teks disalin — tempel di WhatsApp' : 'Gagal menyalin', 'ok');
            }}><Share2 size={16} />Bagikan</button>
            <button className="btn" onClick={() => window.open(done.url, '_blank', 'noopener')}><ExternalLink size={16} />Buka</button>
          </div>
          {done.pin && <p className="hint" style={{ color: 'var(--warn)' }}>PIN tautan: <b>{done.pin}</b> — sampaikan PIN ini kepada penerima; tanpa PIN tautan tidak bisa dibuka.</p>}
          <button className="btn primary block" style={{ marginTop: 10 }} onClick={onDone}>Selesai</button>
        </div>
      </div>
    );
  }

  return (
    <div className="modal dlg-modal" onClick={onClose}>
      <div className="sheet alb-sheet dlg" onClick={(e) => e.stopPropagation()}>
        <b>Bagikan folder<InfoDot title="Bagikan folder" text={'Penerima tidak perlu login — cukup buka tautan (atau pindai QR). Item TIDAK disalin: tautan hanya menautkan foto/video/audio yang sudah ada di cloud. Isi tautan adalah potret folder ini saat dibuat (tanpa subfolder) — item yang ditambahkan nanti tidak otomatis masuk. Menghapus tautan tidak menghapus item asli.'} /></b>
        <p className="hint"><b>{ready.length} item siap</b> (sudah Cloud ✓){skipped > 0 ? ` · ${skipped} dilewati karena belum tersinkron ke cloud — tunggu unggahan selesai` : ''}{audio > 0 ? ` · termasuk ${audio} audio — diputar langsung di halaman publik` : ''}.</p>
        <div className="field" style={{ marginTop: 10 }}>
          <label htmlFor="albtitle">Judul tautan</label>
          <input id="albtitle" className="input" value={title} maxLength={MAX_ALBUM_TITLE}
            onChange={(e) => setTitle(e.target.value)} placeholder="cth: Dokumentasi Kelas 6A — Pramuka" />
          {!titleCheck.ok && title !== '' && <p className="err-text">{titleCheck.ok ? '' : titleCheck.error}</p>}
        </div>
        <div className="field">
          <label>Masa berlaku tautan</label>
          <div className="row wrap">
            {DURATIONS.map(([m, l]) => (
              <button key={m} className={`chip ${!customActive && dur === m ? 'sel' : ''}`} onClick={() => { setDur(m); setCustom(''); }}>{l}</button>
            ))}
            <button className={`chip ${!customActive && dur === 'none' ? 'sel' : ''}`} onClick={() => { setDur('none'); setCustom(''); }}>Tanpa batas (PIN)</button>
          </div>
          <input className="input" style={{ marginTop: 8 }} inputMode="numeric" value={custom}
            onChange={(e) => setCustom(e.target.value.replace(/\D/g, '').slice(0, 5))} placeholder="atau durasi khusus dalam menit (1–43200)" aria-label="Durasi khusus dalam menit" />
          {!customValid && <p className="err-text">Durasi harus 1 menit s.d. 30 hari (43200 menit).</p>}
          {customActive && customValid && <p className="hint">Memakai durasi khusus: {customMin} menit.</p>}
        </div>
        <div className="field">
          <label htmlFor="albpin">PIN 6 digit (opsional; wajib bila tanpa batas)</label>
          <input id="albpin" className="input pin" type="password" inputMode="numeric" autoComplete="new-password"
            value={pin} onChange={(e) => setPin(digits(e.target.value))} placeholder="——————" />
          <input className="input pin" style={{ marginTop: 6 }} type="password" inputMode="numeric" autoComplete="new-password"
            value={pin2} onChange={(e) => setPin2(digits(e.target.value))} placeholder="ulangi PIN" aria-label="Ulangi PIN" />
          {pinErr && <p className="err-text">{pinErr}</p>}
          {noExpiry && <p className="hint">Tanpa batas waktu hanya aman dengan PIN — siapa pun yang punya tautan akan bisa membukanya selamanya.</p>}
        </div>
        <div className="row">
          <button className="btn primary" style={{ flex: 1 }} disabled={!canCreate} onClick={create}>{busy ? 'Membuat…' : 'Buat tautan'}</button>
          <button className="btn" onClick={onClose}>Batal</button>
        </div>
      </div>
    </div>
  );
}

/** R22: kartu folder di mode Folder.
 *  R57: tata letak MENDATAR (permintaan staf iPhone SE) — nama & jumlah item
 *  di SAMPING KANAN ikon folder, satu baris + elipsis (….) bila kepanjangan;
 *  tombol sunting/hapus tetap di kaki kartu. */
function FolderCard({ f, nFoto, nSub, busy, dropHint, dropOver, onOpen, onRename, onDelete }: {
  f: FolderRec; nFoto: number; nSub: number; busy: boolean;
  dropHint?: boolean; dropOver?: boolean; // R23: sorot titik jatuh tarik-lepas
  onOpen: () => void; onRename: () => void; onDelete: () => void;
}) {
  return (
    <div className={'fcard' + (dropHint ? ' drop-hint' : '') + (dropOver ? ' drop-over' : '')} data-droptarget={f.id}>
      <button className="fcard-main" onClick={onOpen} aria-label={`Buka folder ${f.name} — ${nFoto} item`} title={f.name}>
        <Folder size={24} aria-hidden="true" />
        <span className="ftxt">
          <span className="fname">{f.name}</span>
          <span className="fmeta">{nFoto} item{nSub ? ` · ${nSub} subfolder` : ''}{!!f.note && <> · <span className="fnote-ic" title="Punya catatan" aria-label="Punya catatan"><StickyNote size={11} aria-hidden="true" /></span></>}</span>
        </span>
      </button>
      <div className="fbtns">
        <button className="icon-btn" onClick={onRename} disabled={busy} aria-label={`Ubah nama folder ${f.name}`} title="Ubah nama"><Pencil size={15} /></button>
        <button className="icon-btn" onClick={onDelete} disabled={busy} aria-label={`Hapus folder ${f.name}`} title="Hapus folder — isi naik ke induk"><Trash2 size={15} /></button>
      </div>
    </div>
  );
}

/** R23: posisi hantu seret — sedikit di atas kiri titik jari/kursor. */
const ghostPos = (d: { x: number; y: number }) => `translate(${d.x}px, ${d.y}px) translate(-50%, -150%)`;

/** R24: modal potong latar — salinan PNG latar transparan dibuat AI di perangkat. */
function CutoutModal({ list, onClose, onFinished }: { list: PhotoRec[]; onClose: () => void; onFinished: () => void }) {
  const [model, setModel] = useState<CutoutModel>(pickDefaultModel());
  const [busy, setBusy] = useState(false);
  const [stage, setStage] = useState<{ i: number; label: string } | null>(null);
  const [done, setDone] = useState<{ ok: number; fail: number; skipped: number } | null>(null);
  const gpu = typeof navigator !== 'undefined' && 'gpu' in navigator;
  const items = list.filter((p) => p.kind === 'photo' && p.state !== 'delete_pending' && !p.archived); // R90: item sampah tidak ditawarkan
  const skipped = list.length - items.length;

  async function run() {
    if (busy || !items.length) return;
    setBusy(true);
    const st = { ok: 0, fail: 0, skipped };
    let firstErr = '';
    try {
      for (let i = 0; i < items.length; i++) {
        const p = items[i];
        const set = (label: string) => setStage({ i: i + 1, label });
        try {
          set('mengambil berkas');
          let src = await getBlob(p.id, p.loc);
          if (!src) src = await downloadFull(p);
          if (!src) throw new Error('Berkas tidak tersedia — periksa koneksi lalu coba lagi.');
          const png = await cutoutOne(src, model, set);
          set('menyimpan hasil');
          await saveCutoutPhoto(p, png);
          st.ok++;
        } catch (e: any) {
          st.fail++;
          if (!firstErr) firstErr = `${photoNames(p).join(', ') || p.filename || 'foto'}: ${e?.message ?? 'gagal'}`;
        }
      }
    } finally {
      setBusy(false);
      setStage(null);
      setDone(st);
      if (firstErr) toast(firstErr, 'err', 6000);
    }
  }

  if (done) {
    return (
      <div className="modal" onClick={onFinished}>
        <div className="sheet" onClick={(e) => e.stopPropagation()}>
          <b>Potong latar selesai</b>
          <p className="hint">{done.ok} foto tersimpan sebagai salinan PNG latar transparan — muncul di galeri akar lalu ikut antre unggah.{done.fail ? ` ${done.fail} gagal (lihat pesan kesalahan).` : ''}{done.skipped ? ` ${done.skipped} dilewati (bukan foto).` : ''}</p>
          <button className="btn primary block" style={{ marginTop: 10 }} onClick={onFinished}>Selesai</button>
        </div>
      </div>
    );
  }

  return (
    <div className="modal" onClick={busy ? undefined : onClose}>
      <div className="sheet" onClick={(e) => e.stopPropagation()}>
        <b><Scissors size={16} /> Potong latar {items.length} foto<InfoDot title="Potong latar" text={'AI bekerja DI PERANGKAT ini — foto asli tidak berubah; hasilnya SALINAN BARU PNG dengan latar transparan, siap untuk ijazah/sertifikat/banner. Layar harus tetap menyala selama proses.'} /></b>
        <p className="fs-section">Pilih model</p>
        <div className="row wrap">
          <button className={`chip ${model === 'modnet' ? 'sel' : ''}`} disabled={busy} onClick={() => setModel('modnet')}>MODNet — cepat (13 MB)</button>
          <button className={`chip ${model === 'birefnet' ? 'sel' : ''}`} disabled={busy || !gpu}
            title={gpu ? undefined : 'Butuh laptop dengan WebGPU (Chrome/Edge terbaru)'}
            onClick={() => setModel('birefnet')}>BiRefNet — kualitas (115 MB){gpu ? '' : ' — butuh WebGPU'}</button>
        </div>
        <p className="hint">{CUTOUT_MODELS[model].note}</p>
        {stage && (
          <div style={{ marginTop: 10 }}>
            <div className="meter" role="progressbar" aria-valuenow={stage.i} aria-valuemin={0} aria-valuemax={items.length} aria-label="Progres potong latar">
              <div style={{ width: `${Math.round((stage.i / Math.max(1, items.length)) * 100)}%` }} />
            </div>
            <p className="hint">Foto {stage.i}/{items.length} — {stage.label}… jangan tutup layar ini.</p>
          </div>
        )}
        <div className="row" style={{ marginTop: 10 }}>
          <button className="btn primary" style={{ flex: 1 }} disabled={busy || !items.length} onClick={run}>{busy ? 'Memproses…' : `Mulai (${items.length})`}</button>
          <button className="btn" disabled={busy} onClick={onClose}>Batal</button>
        </div>
      </div>
    </div>
  );
}

// ===== GALERI UTAMA =====

export function GalleryScreen({ account, settings, back, go }: { account: Account; settings: Settings; back: () => void; go: (s: any, id?: string) => void }) {
  // R35: saklar modul AI (per perangkat — Pengaturan → Penyimpanan → Modul AI).
  // false menyembunyikan semua titik pancang fitur; data lama tetap tampil.
  const ai = settings.ai;
  const [f, setF] = useState<F>('all');
  const [q, setQ] = useState('');
  const dq = useDeferredValue(q);
  const [proj, setProj] = useState('');
  const [clsF, setClsF] = useState('');
  const [dev, setDev] = useState('');
  const [gpsF, setGpsF] = useState<'' | 'with' | 'without'>(''); // R18b: filter tanda lokasi
  const [starF, setStarF] = useState<'' | 'star'>(''); // R50: filter bintang favorit
  const [trashF, setTrashF] = useState<'' | 'trash'>(''); // R90: tampilan Sampah — '' = galeri utama (item sampah disembunyikan), 'trash' = hanya item sampah
  const [dupOpen, setDupOpen] = useState(false); // R50: modal tinjau foto yang ditahan anti-dobel
  const [preset, setPreset] = useState<Preset>('');
  const [sortKey, setSortKey] = useState<SortKey>('captured');
  const [sortDir, setSortDir] = useState<SortDir>('desc');
  const [showFilters, setShowFilters] = useState(false);
  const [showSort, setShowSort] = useState(false);
  const [open, setOpen] = useState<string | null>(null);
  // R60: dual pane — layar lebar (≥960px) membuka Detail sebagai panel kanan
  const dp = useDualPane();
  const [peek, setPeek] = useState<{ p: PhotoRec; x: number; y: number } | null>(null); // R59+R93: Quick Look — kartu foto/video ditahan (posisi tekan disimpan)
  const [ring, setRing] = useState<{ p: PhotoRec; x: number; y: number; t0: number; hit: number; radial: boolean } | null>(null); // R96: cincin tahan -> menu lingkar (radial=true setelah 2 dtk)
  const [exp, setExp] = useState<string | null>(null);

  const [selMode, setSelMode] = useState(false);
  const [selIds, setSelIds] = useState<Set<string>>(new Set());
  const [bulkProject, setBulkProject] = useState(false);
  const [bulkClass, setBulkClass] = useState(false);
  const [bulkClassName, setBulkClassName] = useState('');
  const [bulkBusy, setBulkBusy] = useState(false);

  // R29: mode tampilan kisi / tabel / rincian — tersimpan di perangkat ini.
  const [view, setView] = useState<'grid' | 'tabel' | 'detail'>(() => {
    try { const v = localStorage.getItem('r29.view'); return v === 'tabel' || v === 'detail' ? v : 'grid'; } catch { return 'grid'; }
  });
  useEffect(() => { try { localStorage.setItem('r29.view', view); } catch { /* */ } }, [view]);
  const [rows, setRows] = useState(200);

  // impor manual (keluhan lapangan: foto dari guru/staf lain)
  const fileRef = useRef<HTMLInputElement>(null);
  const [upl, setUpl] = useState<string | null>(null);

  // klik kanan (PC) & kotak pencarian (R56: tombol cari pindah ke samping judul "Galeri")
  const [ctx, setCtx] = useState<{ p: PhotoRec; x: number; y: number } | null>(null);
  const [searchOpen, setSearchOpen] = useState(false);

  // R45: bagikan folder (mesin R17) — album lama dipensiunkan lembut, tautan lama tetap hidup di /s
  const [albumSel, setAlbumSel] = useState<{ ready: PhotoRec[]; skipped: number; audio: number; folderName: string } | null>(null);

  // R22: folder galeri — mode Folder, breadcrumb, kepadatan kisi, CRUD folder
  const [gmode, setGmode] = useState<'galeri' | 'folder'>(() => { try { return localStorage.getItem('r22.gmode') === 'folder' ? 'folder' : 'galeri'; } catch { return 'galeri'; } });
  const [curFolder, setCurFolder] = useState('');
  const [folders, setFolders] = useState<FolderRec[] | null>(null);
  const [folderBusy, setFolderBusy] = useState(false);
  const [newFolderOpen, setNewFolderOpen] = useState(false);
  const [newFolderName, setNewFolderName] = useState('');
  const [renFolder, setRenFolder] = useState<FolderRec | null>(null);
  const [renName, setRenName] = useState('');
  const [noteFolder, setNoteFolder] = useState<FolderRec | null>(null); // R59: dialog catatan folder
  const [noteText, setNoteText] = useState('');
  const [moveOpen, setMoveOpen] = useState(false);
  const [moveBusy, setMoveBusy] = useState(false);
  const [showDensity, setShowDensity] = useState(false);
  // R29: folder tampil sebagai baris ringkas ala Explorer/Finder (HP) atau kartu (PC).
  const [folderView, setFolderView] = useState<'kartu' | 'baris'>(() => {
    try {
      const v = localStorage.getItem('r29.folderview');
      if (v === 'kartu' || v === 'baris') return v;
    } catch { /* */ }
    return typeof matchMedia !== 'undefined' && matchMedia('(min-width: 960px)').matches ? 'kartu' : 'baris';
  });
  useEffect(() => { try { localStorage.setItem('r29.folderview', folderView); } catch { /* */ } }, [folderView]);
  const [colsSetting, setColsSetting] = useState<number>(() => { try { const v = parseInt(localStorage.getItem('r22.cols') ?? '0', 10); return v >= 3 && v <= 16 ? v : 0; } catch { return 0; } });
  // R23: salin/tempel fisik (papan salin) + tarik-lepas antar folder
  const [clip, setClip] = useState<string[] | null>(null);
  const [pasteBusy, setPasteBusy] = useState(false);
  const [drag, setDrag] = useState<{ count: number; over: string | null } | null>(null);
  const dragOn = gmode === 'folder' && view === 'grid';
  // R24: potong latar — modal cutout
  const [cutSel, setCutSel] = useState<PhotoRec[] | null>(null);
  const [editSel, setEditSel] = useState<PhotoRec | null>(null); // R39: editor foto (menu konteks)
  const [vedSel, setVedSel] = useState<PhotoRec | null>(null); // R41: editor video WebCodecs (menu konteks)
  // R52: kolase 1:1 + ekspor A4 300 DPI — daftar foto terpilih (mode Pilih / menu konteks)
  const [kolaseSel, setKolaseSel] = useState<PhotoRec[] | null>(null);
  const [a4Sel, setA4Sel] = useState<PhotoRec[] | null>(null);

  // R27: pencarian pintar (semantik) — status, hasil, dan konfirmasi pertama
  const [smartOn, setSmartOn] = useState(() => { try { return localStorage.getItem('r27.smart') === '1'; } catch { return false; } });
  const [smartRank, setSmartRank] = useState<{ id: string; sim: number }[] | null>(null);
  const [smartNoText, setSmartNoText] = useState(0);
  const [smartStat, setSmartStat] = useState('');
  const [smartBusy, setSmartBusy] = useState(false);
  const [smartPct, setSmartPct] = useState<number | null>(null);
  const [smartLabel, setSmartLabel] = useState('');
  const [smartErr, setSmartErr] = useState('');
  const [smartAsk, setSmartAsk] = useState(false);
  const smartReady = useRef(false);


  const photos = useDb(() => listPhotos(account.id), [account.id], []);
  const projects = useDb(() => listProjects(account.id), [account.id], []);
  // R30: korpus teks OCR (lokal per perangkat — tidak diunggah). Peta id->teks
  // dipakai kotak pencarian; peta id->entri untuk penanda & panel Detail.
  const [ocrIdx, setOcrIdx] = useState<Map<string, OcrEntry>>(new Map());
  const ocrStop = useRef(false);
  const [ocrBulk, setOcrBulk] = useState<OcrBulkState>(OCR_BULK_IDLE);
  useEffect(() => {
    let alive = true;
    const load = () => { ocrAll().then((all) => { if (alive) setOcrIdx(new Map(all.map((e) => [e.id, e]))); }).catch(() => {}); };
    load();
    const off = onOcrChange(load);
    return () => { alive = false; off(); };
  }, []);
  const ocrTextMap = useMemo(() => { const m = new Map<string, string>(); ocrIdx.forEach((e, k) => m.set(k, e.text)); return m; }, [ocrIdx]);
  // R31: indeks pHash — "sidik jari visual" foto (lokal per perangkat, tidak
  // diunggah). twinCount: id -> array anggota grup kembar (>= 2 foto mirip).
  const [phIdx, setPhIdx] = useState<Map<string, PhEntry>>(new Map());
  const phStop = useRef(false);
  const [phBulk, setPhBulk] = useState<PhBulkState>(PH_BULK_IDLE);
  const [twinOnly, setTwinOnly] = useState(false);
  useEffect(() => {
    let alive = true;
    const load = () => { phAll().then((all) => { if (alive) setPhIdx(new Map(all.map((e) => [e.id, e]))); }).catch(() => {}); };
    load();
    const off = onPhChange(load);
    return () => { alive = false; off(); };
  }, []);
  const twinCount = useMemo(() => {
    const hm = new Map<string, string>();
    phIdx.forEach((e, k) => hm.set(k, e.hash));
    return twinGroups(hm);
  }, [phIdx]);
  // R32: label pintar — saran label AI per foto (lokal per perangkat, tidak
  // diunggah). slLabel = label filter aktif ('' = semua). slVecsRef = cache
  // vektor kosakata label per sesi (dihitung sekali lalu dipakai ulang).
  const [slIdx, setSlIdx] = useState<Map<string, SlEntry>>(new Map());
  const slStop = useRef(false);
  const [slBulk, setSlBulk] = useState<SlBulkState>(SL_BULK_IDLE);
  const [slLabel, setSlLabel] = useState('');
  const slVecsRef = useRef<Float32Array[] | null>(null);
  useEffect(() => {
    let alive = true;
    const load = () => { slAll().then((all) => { if (alive) setSlIdx(new Map(all.map((e) => [e.id, e]))); }).catch(() => {}); };
    load();
    const off = onSlChange(load);
    return () => { alive = false; off(); };
  }, []);
  const slLabelCounts = useMemo(() => {
    const m = new Map<string, number>();
    slIdx.forEach((e) => { for (const l of e.labels) m.set(l, (m.get(l) ?? 0) + 1); });
    return [...m.entries()].sort((a, b) => (b[1] - a[1]) || a[0].localeCompare(b[0]));
  }, [slIdx]);
  const slLabeled = useMemo(() => { let n = 0; slIdx.forEach((e) => { if (e.labels.length) n++; }); return n; }, [slIdx]);
  // R22: folder galeri — cache lokal dulu (supaya cepat/offline), lalu segarkan dari server
  useEffect(() => {
    const cached = readFolderCache(account.id);
    if (cached) setFolders(cached);
    let alive = true;
    fetchFolders().then((fs) => { if (!alive) return; setFolders(fs); writeFolderCache(account.id, fs); })
      .catch(() => { if (alive && !cached) setFolders([]); });
    return () => { alive = false; };
  }, [account.id]);

  const syncTick = useSyncExternalStore(subscribeSync, getSyncStatus).lastSyncAt;

  useEffect(() => { void pruneThumbs(3000); }, []);
  // R18b: buang tag momen untuk foto yang sudah tidak ada (murah — jalan saat jumlah berubah)
  useEffect(() => { if (photos.length) pruneMoments(photos.map((p) => p.id)); }, [photos.length]);
  // R30: buang entri korpus akun ini yang fotonya sudah tidak ada
  useEffect(() => { if (photos.length && ocrIdx.size) void ocrPrune(account.id, new Set(photos.map((p) => p.id))); }, [account.id, photos.length, ocrIdx.size]);
  const ocrPlan = useMemo(() => pickOcrTargets(photos, new Set(ocrIdx.keys())), [photos, ocrIdx]);
  // R31: buang hash akun ini yang fotonya sudah tidak ada + rencana putaran
  useEffect(() => { if (photos.length && phIdx.size) void phPrune(account.id, new Set(photos.map((p) => p.id))); }, [account.id, photos.length, phIdx.size]);
  const phPlan = useMemo(() => pickPhTargets(photos, new Set(phIdx.keys())), [photos, phIdx]);
  // R32: buang label akun ini yang fotonya sudah tidak ada + rencana putaran
  useEffect(() => { if (photos.length && slIdx.size) void slPrune(account.id, new Set(photos.map((p) => p.id))); }, [account.id, photos.length, slIdx.size]);
  const slPlan = useMemo(() => pickSlTargets(photos, new Set(slIdx.keys()), ocrTextMap), [photos, slIdx, ocrTextMap]);
  /** R31: bangun indeks kembar — hash foto satu per satu, tiap hasil langsung
   *  tersimpan (kemajuan tidak hangus bila dihentikan). 5 gagal beruntun =
   *  berhenti jujur. (Pola runOcrBulk R30.) */
  async function runPhBulk() {
    const targets = phPlan.targets;
    if (!targets.length || phBulk.busy) return;
    phStop.current = false;
    setPhBulk({ ...PH_BULK_IDLE, open: true, busy: true, total: targets.length, label: 'Menyiapkan…' });
    let ok = 0, fail = 0, skip = 0, consec = 0, stopped = false;
    for (let i = 0; i < targets.length; i++) {
      if (phStop.current) { stopped = true; break; }
      const t = targets[i];
      let bad = false;
      try {
        let src = await getBlob(t.id, t.loc);
        if (!src && t.state === 'synced') src = await downloadFull(t);
        if (!src) { skip++; bad = true; }
        else {
          const hash = await computePhash(src);
          const plan = planPhSave(t.id, account.id, hash);
          if (plan.ok && plan.entry) { await phSave(plan.entry); ok++; }
          else { skip++; bad = true; }
        }
      } catch { fail++; bad = true; }
      consec = bad ? consec + 1 : 0;
      setPhBulk((s) => ({ ...s, done: i + 1, ok, fail, skip, label: `${i + 1}/${targets.length}` }));
      if (consec >= 5) {
        setPhBulk((s) => ({ ...s, busy: false, err: 'Berhenti — 5 foto beruntun gagal (kemungkinan memori bermasalah). Muat ulang halaman lalu jalankan lagi; yang sudah tersimpan tidak diulang.' }));
        return;
      }
    }
    setPhBulk((s) => ({ ...s, busy: false, err: stopped ? 'Dihentikan — kemajuan yang sudah tersimpan tidak hilang. Jalankan lagi untuk melanjutkan sisa foto.' : s.err }));
    toast(`Indeks kembar${stopped ? ' dihentikan' : ' selesai'}: ${ok} dihitung, ${fail} gagal${skip ? `, ${skip} dilewati` : ''}.`, ok || stopped ? 'ok' : 'err');
  }
  /** R32: vektor kosakata label — dihitung sekali per sesi lalu di-cache. */
  async function ensureSlVecs(onProgress?: (label: string, pct: number | null) => void): Promise<Float32Array[]> {
    if (slVecsRef.current) return slVecsRef.current;
    const lv = await embedLabelQueries(SL_VOCAB, onProgress);
    slVecsRef.current = lv;
    return lv;
  }
  /** R32: saran label untuk satu foto (dipakai panel Detail). */
  async function slSuggest(ph: PhotoRec, onProgress?: (label: string, pct: number | null) => void): Promise<SlSuggestion[]> {
    const text = slText(ph, ocrTextMap.get(ph.id) ?? '');
    if (!text) throw new Error('Foto ini belum punya teks yang bisa dianalisis (nama, catatan, atau hasil Indeks teks).');
    const lv = await ensureSlVecs(onProgress);
    const v = await embedForLabels(text, onProgress);
    return labelSuggestions(v, lv, SL_VOCAB, SL_MIN_SIM, SL_TOP);
  }
  async function saveSlLabels(ph: PhotoRec, labels: string[]) {
    const text = slText(ph, ocrTextMap.get(ph.id) ?? '');
    const plan = planSlSave(ph.id, account.id, labels, text);
    if (!plan.ok || !plan.entry) throw new Error(plan.reason ?? 'Label tidak valid.');
    try { await slSave(plan.entry); } catch { throw new Error('Gagal menyimpan ke penyimpanan perangkat — coba lagi.'); }
    toast(`Label tersimpan (${plan.entry.labels.length}) — foto ini bisa difilter lewat baris chip label di galeri.`, 'ok');
  }
  async function deleteSlLabels(ph: PhotoRec) {
    await slDelete(ph.id);
    toast('Label dihapus dari perangkat ini (foto asli tidak berubah).', 'ok');
  }
  /** R32: labeli foto satu per satu — teks sudah ada di perangkat (metadata +
   *  korpus OCR), TANPA unduhan blob; tiap hasil langsung tersimpan. 5 gagal
   *  beruntun = berhenti jujur. (Pola runPhBulk R31.) */
  async function runSlBulk() {
    const targets = slPlan.targets;
    if (!targets.length || slBulk.busy) return;
    slStop.current = false;
    setSlBulk({ ...SL_BULK_IDLE, open: true, busy: true, total: targets.length, label: 'Menyiapkan mesin label…' });
    let lv: Float32Array[];
    try { lv = await ensureSlVecs((l, pct) => setSlBulk((s) => ({ ...s, label: l, pct: typeof pct === 'number' ? pct : null }))); }
    catch (e: any) {
      setSlBulk((s) => ({ ...s, busy: false, err: e?.message ?? 'Mesin label pintar gagal dimuat — periksa koneksi lalu coba lagi.' }));
      return;
    }
    let ok = 0, fail = 0, skip = 0, consec = 0, stopped = false;
    for (let i = 0; i < targets.length; i++) {
      if (slStop.current) { stopped = true; break; }
      const t = targets[i];
      let bad = false;
      try {
        const text = slText(t, ocrTextMap.get(t.id) ?? '');
        if (!text) { skip++; bad = true; }
        else {
          const v = await embedForLabels(text);
          const sug = labelSuggestions(v, lv, SL_VOCAB, SL_MIN_SIM, SL_TOP);
          const plan = planSlSave(t.id, account.id, sug.map((s) => s.label), text);
          if (plan.ok && plan.entry) { await slSave(plan.entry); ok++; }
          else { skip++; bad = true; }
        }
      } catch { fail++; bad = true; }
      consec = bad ? consec + 1 : 0;
      setSlBulk((s) => ({ ...s, done: i + 1, ok, fail, skip, label: `${i + 1}/${targets.length}`, pct: null }));
      if (consec >= 5) {
        setSlBulk((s) => ({ ...s, busy: false, err: 'Berhenti — 5 foto beruntun gagal (kemungkinan mesin/memori bermasalah). Muat ulang halaman lalu jalankan lagi; yang sudah tersimpan tidak diulang.' }));
        return;
      }
    }
    setSlBulk((s) => ({ ...s, busy: false, err: stopped ? 'Dihentikan — kemajuan yang sudah tersimpan tidak hilang. Jalankan lagi untuk melanjutkan sisa foto.' : s.err }));
    toast(`Label pintar${stopped ? ' dihentikan' : ' selesai'}: ${ok} foto dianalisis, ${fail} gagal${skip ? `, ${skip} dilewati` : ''}.`, ok || stopped ? 'ok' : 'err');
  }
  async function saveOcrText(ph: PhotoRec, text: string) {
    const plan = planOcrSave(ph.id, account.id, text);
    if (!plan.ok || !plan.entry) throw new Error(plan.reason ?? 'Teks tidak valid.');
    try { await ocrSave(plan.entry); } catch { throw new Error('Gagal menyimpan ke penyimpanan perangkat — coba lagi.'); }
    toast(`Teks ${plan.entry.words} kata tersimpan — foto ini kini bisa dicari lewat kotak pencarian.`, 'ok');
  }
  async function deleteOcrText(ph: PhotoRec) {
    await ocrDelete(ph.id);
    toast('Teks dihapus dari pencarian (foto asli tidak berubah).', 'ok');
  }
  /** R30: bangun korpus — baca teks foto satu per satu, tiap hasil langsung
   *  tersimpan (kemajuan tidak hangus bila dihentikan). 5 gagal beruntun =
   *  berhenti jujur (kemungkinan mesin/memori bermasalah). */
  async function runOcrBulk() {
    const targets = ocrPlan.targets;
    if (!targets.length || ocrBulk.busy) return;
    ocrStop.current = false;
    setOcrBulk({ ...OCR_BULK_IDLE, open: true, busy: true, total: targets.length, label: 'Menyiapkan…' });
    let ok = 0, fail = 0, skip = 0, words = 0, consec = 0, stopped = false;
    for (let i = 0; i < targets.length; i++) {
      if (ocrStop.current) { stopped = true; break; }
      const t = targets[i];
      let bad = false;
      try {
        let src = await getBlob(t.id, t.loc);
        if (!src && t.state === 'synced') src = await downloadFull(t);
        if (!src) { skip++; bad = true; }
        else {
          const text = await ocrPhoto(src, (label, pct) => { setOcrBulk((s) => ({ ...s, label: `${i + 1}/${targets.length} ${label}`, pct: typeof pct === 'number' ? pct : null })); });
          const plan = planOcrSave(t.id, account.id, text);
          if (plan.ok && plan.entry) { await ocrSave(plan.entry); ok++; words += plan.entry.words; }
          else { skip++; bad = true; }
        }
      } catch { fail++; bad = true; }
      consec = bad ? consec + 1 : 0;
      setOcrBulk((s) => ({ ...s, done: i + 1, ok, fail, skip, words, label: `${i + 1}/${targets.length}`, pct: null }));
      if (consec >= 5) {
        setOcrBulk((s) => ({ ...s, busy: false, err: 'Berhenti — 5 foto beruntun gagal (kemungkinan mesin/memori bermasalah). Muat ulang halaman lalu jalankan lagi; yang sudah tersimpan tidak diulang.' }));
        return;
      }
    }
    setOcrBulk((s) => ({ ...s, busy: false, pct: null, err: stopped ? 'Dihentikan — kemajuan yang sudah tersimpan tidak hilang. Jalankan lagi untuk melanjutkan sisa foto.' : s.err }));
    toast(`Indeks teks${stopped ? ' dihentikan' : ' selesai'}: ${ok} tersimpan (${words} kata), ${fail} gagal${skip ? `, ${skip} dilewati` : ''}.`, ok || stopped ? 'ok' : 'err');
  }
  useEffect(() => { setRows(200); }, [dq, f, proj, clsF, dev, gpsF, starF, trashF, preset, sortKey, sortDir, gmode, curFolder, twinOnly, slLabel]); // R22: reset juga saat pindah folder; R31: + filter kembar; R32: + filter label; R50: + favorit; R90: + sampah
  // R22: preferensi tampilan + himpunan folder (disimpan di perangkat ini)
  useEffect(() => { try { localStorage.setItem('r22.gmode', gmode); } catch { /* */ } }, [gmode]);
  useEffect(() => { try { localStorage.setItem('r22.cols', String(colsSetting)); } catch { /* */ } }, [colsSetting]);
  // R29: tombol +/− kepadatan kisi — dari "oto" mulai 4 (HP) / 8 (PC), jangkauan 3-16.
  function stepCols(d: number) {
    const base = colsSetting || (typeof matchMedia !== 'undefined' && matchMedia('(min-width: 960px)').matches ? 8 : 4);
    setColsSetting(Math.min(16, Math.max(3, base + d)));
  }
  // R27: preferensi Pintar tersimpan di perangkat ini; hasil pintar hangus
  // saat kata kunci / sumber foto berubah — ketik ulang lalu tekan Enter.
  useEffect(() => { try { localStorage.setItem('r27.smart', smartOn ? '1' : '0'); } catch { /* */ } }, [smartOn]);
  // R35: modul Pintar dimatikan di Pengaturan → pastikan Pintar ikut mati (preferensi lama diabaikan).
  useEffect(() => { if (!ai.smart && smartOn) setSmartOn(false); }, [ai.smart, smartOn]);
  useEffect(() => { setSmartRank(null); setSmartErr(''); setSmartStat(''); setSmartNoText(0); }, [dq, smartOn, gmode, curFolder]);
  const subs = useMemo(() => childFolders(folders, curFolder), [folders, curFolder]);
  const crumbs = useMemo(() => folderPath(folders ?? [], curFolder), [folders, curFolder]);
  const curFolderRec = useMemo(() => (curFolder === '' ? null : folders?.find((x) => x.id === curFolder) ?? null), [folders, curFolder]);
  const directCounts = useMemo(() => {
    const m = new Map<string, number>();
    for (const p of photos) { if (p.state === 'delete_pending' || p.archived || !p.folderId) continue; m.set(p.folderId, (m.get(p.folderId) ?? 0) + 1); } // R90: item sampah tidak dihitung
    return m;
  }, [photos]);
  const subCounts = useMemo(() => {
    const m = new Map<string, number>();
    for (const f of folders ?? []) m.set(f.id, 0);
    for (const f of folders ?? []) if (f.parentId) m.set(f.parentId, (m.get(f.parentId) ?? 0) + 1);
    return m;
  }, [folders]);


  const tokens = useMemo(() => tokenize(dq), [dq]);
  // R27: saat Pintar aktif + ada kata kunci, pencocokan kata persis dimatikan —
  // teks diarahkan lewat peringkat kemiripan makna (simMap) di hilir; saringan
  // lain (kelas/project/perangkat/waktu) tetap bekerja seperti biasa.
  const smartLive = smartOn && dq.trim().length > 0;
  const effTokens = smartLive ? [] : tokens;
  const range = useMemo(() => presetRange(preset), [preset]);
  const filters = useMemo<Filters>(() => ({ tokens: effTokens, className: clsF, project: proj, device: dev, from: range.from, to: range.to }), [effTokens, clsF, proj, dev, range.from, range.to]);

  // R22: di mode Folder, himpunan foto mengikuti lokasi (akar = foto lepas).
  // R90: item di sampah tidak ikut pool mode Folder (folder & tautan folder
  // hanya menampilkan item aktif; tampilan Sampah tidak tersedia di mode Folder).
  const pool = useMemo(
    () => (gmode === 'folder' ? photos.filter((p) => ((curFolder === '' ? !p.folderId : p.folderId === curFolder) && !(p.archived ?? 0))) : photos),
    [photos, gmode, curFolder],
  );
  // R78: indeks pencarian dibangun SEKALI per pool (bukan per ketukan) —
  // blob teks + himpunan kata; fuzzy dihitung sekali per token (cache).
  const index = useMemo(() => buildSearchIndex(pool, ocrTextMap), [pool, ocrTextMap]);
  const matched = useMemo(() => {
    const base = pool.filter((p) => photoMatches(p, filters, ocrTextMap, index));
    // R31: filter "Kembar" — hanya foto yang punya grup kembar (indeks pHash)
    const tw = twinOnly ? base.filter((p) => (twinCount.get(p.id)?.length ?? 0) >= 2) : base;
    // R32: filter label pintar — hanya foto berlabel terpilih
    return slLabel ? tw.filter((p) => (slIdx.get(p.id)?.labels ?? []).includes(slLabel)) : tw;
  }, [pool, filters, ocrTextMap, index, twinOnly, twinCount, slLabel, slIdx]);
  // R27: hasil pintar (id -> kemiripan) dari runSmart; null = carian biasa.
  const simMap = useMemo(() => (smartRank ? new Map(smartRank.map((r) => [r.id, r.sim])) : null), [smartRank]);

  const counts = useMemo(() => {
    const c = { all: 0, review: 0, pending: 0, synced: 0, failed: 0 } as Record<F, number>;
    for (const p of matched) {
      if (p.state === 'delete_pending') continue;
      c.all++;
      if (p.state === 'needs_review') c.review++;
      else if (p.state === 'ready_to_upload' || p.state === 'uploading') c.pending++;
      else if (p.state === 'synced') c.synced++;
      else c.failed++;
    }
    return c;
  }, [matched]);
  const filtered = useMemo(() => matched
    .filter((p) => matchS(f, p))
    .filter((p) => (trashF === 'trash' ? !!(p.archived ?? 0) : !(p.archived ?? 0))) // R90: galeri utama menyembunyikan item sampah; tampilan Sampah hanya menampilkannya
    .filter((p) => (gpsF === '' ? true : gpsF === 'with' ? !!p.gps : !p.gps))
    .filter((p) => (starF === '' ? true : !!p.starred)) // R50: bintang favorit
    .filter((p) => (simMap ? simMap.has(p.id) : true)), [matched, f, trashF, gpsF, starF, simMap]);
  // R50: foto yang ditahan anti-dobel (kembar terdeteksi saat mau diunggah;
  // menunggu keputusan staf "Tetap kirim" / "Lewati" lewat banner Tinjau).
  const dupHeld = useMemo(() => photos.filter((p) => p.dupHold), [photos]);
  // R90: jumlah item di sampah (untuk chip Saring → Sampah + banner Sampah).
  const trashCount = useMemo(() => photos.filter((p) => (p.archived ?? 0) === 1 && p.state !== 'delete_pending').length, [photos]);
  const sorted = useMemo(() => {
    if (simMap && smartLive) {
      // R27: urutan = kemiripan turun (terkemirip paling atas), seri fallback id.
      return [...filtered].sort((a, b) => (simMap.get(b.id) ?? 0) - (simMap.get(a.id) ?? 0) || a.id.localeCompare(b.id));
    }
    return sortPhotos(filtered, sortKey, sortDir);
  }, [filtered, sortKey, sortDir, simMap, smartLive]);

  const classes = useMemo(() => Array.from(new Set(photos.map((p) => p.className).filter(Boolean))).sort((a, b) => a.localeCompare(b)), [photos]);
  const devices = useMemo(() => {
    const m = new Map<string, string>();
    for (const p of photos) if (!m.has(p.deviceId)) m.set(p.deviceId, p.deviceLabel || p.deviceId.slice(0, 8));
    return [...m.entries()].map(([id, l]) => ({ id, label: l })).sort((a, b) => a.label.localeCompare(b.label));
  }, [photos]);
  const hasNoProject = photos.some((p) => !p.activityName && p.state !== 'delete_pending');
  const gpsCount = useMemo(() => photos.filter((p) => p.gps && p.state !== 'delete_pending').length, [photos]);

  const activeFilters = (clsF ? 1 : 0) + (proj ? 1 : 0) + (dev ? 1 : 0) + (gpsF ? 1 : 0) + (starF ? 1 : 0) + (trashF ? 1 : 0) + (preset ? 1 : 0) + (tokens.length ? 1 : 0); // R50: + favorit; R90: + sampah
  const sortLabel = SORTS.find(([k]) => k === sortKey)?.[1] ?? 'Waktu ambil';
  const sel = photos.find((p) => p.id === open);

  // R89: gerbang jadi PILIHAN MESIN — 'webcodecs' (cepat, probe H.264 async
  // di-cache per sesi, format 'avc'/'annexb' R89) → 'realtime' (MediaRecorder,
  // proses ± selama durasi video) → null. Editor & menu tampil bila ADA
  // salah satu mesin (penyembunyian total R57 dicabut); konversi MP4
  // digerbangkan terpisah (recorderMp4Supported / mesin webcodecs).
  const [veEng, setVeEng] = useState<'webcodecs' | 'realtime' | null>(() => (videoEditorSupported() ? 'webcodecs' : realtimeEngineSupported() ? 'realtime' : null));
  useEffect(() => {
    if (veEng !== 'webcodecs') return;
    let ok = true;
    h264EncodeSupported().then((v) => { if (ok && !v) setVeEng(realtimeEngineSupported() ? 'realtime' : null); });
    return () => { ok = false; };
  }, []);

  // R57: navigasi antar item di modal Detail (panah ‹ › + usap) — mengikuti
  // urutan daftar yang sedang tampil (saringan/urutan tetap dihormati).
  const openIdx = sel ? sorted.findIndex((q) => q.id === sel.id) : -1;
  const detailNav: DetailNav | undefined = sel && sorted.length > 1 && openIdx >= 0
    ? { prev: openIdx > 0 ? () => openDetail(sorted[openIdx - 1].id) : null, next: openIdx < sorted.length - 1 ? () => openDetail(sorted[openIdx + 1].id) : null }
    : undefined;

  function toggleSel(id: string) {
    setSelIds((prev) => { const n = new Set(prev); if (n.has(id)) n.delete(id); else n.add(id); return n; });
  }
  function exitSel() { setSelMode(false); setSelIds(new Set()); }

  // R63: gerbang perangkat — mode terbatas: media asli TIDAK bisa dibuka
  // (server juga menolak /content; ini antarmuka awalnya). Grid tetap hidup
  // sebagai thumbnail kabur (kelas .gated di akar layar).
  const gate = useSyncExternalStore(subscribeGate, getGateSnap);
  const gateBlocked = !!gate && !gate.pass;
  function openDetail(id: string) {
    if (gateBlocked) { toast('Mode terbatas: media hanya tampilan kabur sampai perangkat selesai diatur (nama perangkat + pasang aplikasi).', 'info', 6000); return; }
    setOpen(id);
  }

  const onCtx = (p: PhotoRec, x: number, y: number) => setCtx({ p, x, y });

  // ---- R96: MENU LINGKAR (tahan 2 dtk, gesar jari ke aksi tanpa diangkat) ----
  // Empat aksi yang diminta staf: Buka, Ubah nama/project, Bagikan, Salin ke
  // papan — perilaku persis menu konteks, cukup dipoles utk tombol lingkar.
  const ringActs = (p: PhotoRec): RingAct[] => [
    { label: 'Buka', icon: <Eye size={22} aria-hidden="true" />, run: () => openDetail(p.id) },
    { label: p.state === 'needs_review' ? 'Beri nama…' : 'Ubah nama', icon: <Pencil size={22} aria-hidden="true" />, run: () => go('review', p.id) },
    { label: 'Bagikan', icon: <Share2 size={22} aria-hidden="true" />, run: () => { void sharePhoto(p).then(shareToast); } },
    { label: 'Salin ke papan', icon: <Copy size={22} aria-hidden="true" />, run: () => { if (p.state !== 'synced') { toast('Item belum tersinkron (Cloud) — tidak bisa disalin.', 'info', 4000); return; } setClip([p.id]); toast('1 item tersalin ke papan — buka folder tujuan lalu tekan Tempel', 'ok', 4500); } },
  ];
  const ringHitOf = (r: { p: PhotoRec; x: number; y: number }, x: number, y: number): number => {
    if (typeof window === 'undefined') return -1;
    const c = clampCenter(r.x, r.y, window.innerWidth, window.innerHeight);
    return hitItemIndex(x, y, c.x, c.y, 4);
  };
  const moveRing = (x: number, y: number): void => {
    setRing((r) => {
      if (!r || !r.radial) return r;
      const i = ringHitOf(r, x, y);
      if (i === r.hit) return r; // tetap sama — React tanpa re-render (bail-out)
      return { ...r, hit: i };
    });
  };
  const endRing = (x: number, y: number): void => {
    const r = ring; // penutup render terkini (Cell memakai prop terbaru)
    setRing(null);
    if (!r || !r.radial) return; // fase cincin belum penuh — tak ada aksi
    const acts = ringActs(r.p);
    const i = ringHitOf(r, x, y);
    if (i >= 0 && i < acts.length) acts[i].run(); // lepas di tombol aksi = jalankan
    // lepas di luar tombol: menu tertutup saja (permintaan staf: "kalau diangkat ya menunya hilang")
  };

  const ctxItems = (p: PhotoRec): CtxItem[] => [
    { label: 'Buka', icon: <Eye size={16} />, onClick: () => openDetail(p.id) },
    { label: p.state === 'needs_review' ? 'Beri nama…' : 'Ubah nama / project…', icon: <Pencil size={16} />, onClick: () => go('review', p.id) },
    { label: 'Bagikan', icon: <Share2 size={16} />, onClick: () => { void sharePhoto(p).then(shareToast); } },
    { label: 'Salin ke papan…', icon: <Copy size={16} />, onClick: () => { if (p.state !== 'synced') { toast('Item belum tersinkron (Cloud) — tidak bisa disalin.', 'info', 4000); return; } setClip([p.id]); toast('1 item tersalin ke papan — buka folder tujuan lalu tekan Tempel', 'ok', 4500); } },
    ...(p.kind === 'photo' ? [{ label: 'Sunting foto…', icon: <Crop size={16} />, onClick: () => setEditSel(p) }] : []),
    ...(p.kind === 'photo' ? [{ label: 'Ekspor A4 300 DPI…', icon: <Printer size={16} />, onClick: () => setA4Sel([p]) }] : []), // R52
    ...(p.kind === 'video' && !!veEng ? [{ label: 'Sunting video…', icon: <Clapperboard size={16} />, onClick: () => setVedSel(p) }] : []),
    ...(ai.cutout && p.kind === 'photo' ? [{ label: 'Potong latar…', icon: <Scissors size={16} />, onClick: () => setCutSel([p]) }] : []),
    { label: 'Ekspor (unduh)', icon: <Download size={16} />, onClick: () => { void exportPhoto(p).then((ok) => toast(ok ? 'Diunduh' : 'Gagal mengekspor', ok ? 'ok' : 'err')); } },
    // R90: sampah — tampilan Sampah: Pulihkan + Hapus permanen; galeri utama
    // (item tersinkron): Masukkan ke Sampah (soft delete, bisa dipulihkan).
    ...(trashF === 'trash' ? [
      {
        label: 'Pulihkan', icon: <Undo2 size={16} />, onClick: () => {
          void setArchived(p.id, false).then((n) => { if (n) toast('Item dipulihkan — muncul lagi di galeri utama di semua perangkat.', 'ok'); });
        },
      },
      {
        label: 'Hapus permanen', icon: <Trash2 size={16} />, danger: true,
        onClick: () => {
          void (async () => {
            if (!(await appConfirm('Hapus PERMANEN item ini dari cloud dan semua perangkat? Tindakan ini tidak dapat dibatalkan.', { title: 'Hapus permanen', danger: true, okLabel: 'Hapus permanen' }))) return;
            removePhoto(p.id).catch((e: any) => toast(e?.message ?? 'Gagal menghapus', 'err'));
          })();
        },
      },
    ] : [
      ...(p.state === 'synced' ? [{
        label: 'Masukkan ke Sampah', icon: <Archive size={16} />, onClick: () => {
          void setArchived(p.id, true).then((n) => { if (n) toast('Dipindahkan ke Sampah — bisa dipulihkan kapan saja lewat Saring → Sampah.', 'ok', 5000); });
        },
      }] : []),
      {
        label: 'Hapus', icon: <Trash2 size={16} />, danger: true,
        onClick: () => {
          void (async () => {
            const msg = p.state === 'synced' ? 'Hapus item ini dari perangkat DAN dari cloud? Tindakan ini tidak dapat dibatalkan.\n\nKiat: pilih "Masukkan ke Sampah" bila masih ragu — bisa dipulihkan kapan saja.' : 'Hapus item ini dari perangkat? Tindakan ini tidak dapat dibatalkan.';
            if (!(await appConfirm(msg, { title: 'Hapus item', danger: true, okLabel: 'Hapus' }))) return;
            removePhoto(p.id).catch((e: any) => toast(e?.message ?? 'Gagal menghapus', 'err'));
          })();
        },
      },
    ]),
  ];

  // R27: jalankan pencarian pintar untuk kata kunci saat ini (dipanggil oleh
  // Enter / tombol Pintar). Hasil: id -> kemiripan; saringan lain tetap di hilir.
  async function runSmart() {
    const query = dq.trim();
    if (!query || smartBusy || !ai.smart) return; // R35: pengaman — modul Pintar dimatikan
    setSmartErr(''); setSmartRank(null); setSmartNoText(0); setSmartStat('');
    setSmartBusy(true); setSmartLabel('Menyiapkan…'); setSmartPct(null);
    try {
      const res = await rankByMeaning(pool, query, (label, pct) => { setSmartLabel(label); setSmartPct(typeof pct === 'number' ? pct : null); });
      const cut = applySimCut(res.ranked, SEM_MIN_SIM);
      setSmartRank(cut.kept.map((r) => ({ id: r.p.id, sim: r.sim })));
      setSmartNoText(res.noText);
      const bits: string[] = [];
      if (res.embedded) bits.push(`indeks baru ${res.embedded} item (lainnya dari cache perangkat)`);
      if (res.cacheHit) bits.push(`${res.cacheHit} dari cache`);
      if (res.noText) bits.push(`${res.noText} item tanpa teks dilewati`);
      setSmartStat(bits.join(' · '));
      smartReady.current = true;
    } catch (e: any) {
      setSmartErr(e?.message ?? 'Pencarian pintar gagal.');
    } finally {
      setSmartBusy(false); setSmartPct(null);
    }
  }

  function toggleSmart() {
    if (smartOn) { setSmartOn(false); return; }
    if (!ai.smart) return; // R35: pengaman — modul dimatikan (tombol memang disembunyikan)
    if (!smartSupported()) { toast('Perangkat/browser ini tidak mendukung pencarian pintar (butuh WebAssembly + IndexedDB).', 'err', 5000); return; }
    let asked = false;
    try { asked = localStorage.getItem('r27.smart') !== null; } catch { /* */ }
    if (asked || smartReady.current) { setSmartOn(true); if (dq.trim()) void runSmart(); return; }
    setSmartAsk(true); // pertama kali: jelaskan biaya sebelum mengaktifkan
  }

  // R95: jalur impor dipisah agar bisa dipakai DUA pintu — tombol unggah di
  // galeri DAN berkas dari "Bagikan ke aplikasi" (Android share target).
  async function importFiles(files: File[]) {
    if (!files.length || upl !== null) return;
    const tier = getWorkspaceCompression();
    const videos = files.filter((x) => x.type.startsWith('video/'));
    let compressVideos = false;
    if (videos.length && tier !== 'original') {
      // R40: estimasi jujur di dialog impor — profil perangkat + tier workspace
      const est = videoMbPerMin(videoSpec(tier));
      compressVideos = await appConfirm(
        `Kompres ${videos.length} video sesuai pengaturan workspace?\n\n` +
        `Perkiraan hasil: ±${est.toFixed(1)} MB/menit video (profil ${effectiveVideoProfile().toUpperCase()} · tingkat ${tier}).\n` +
        'Video besar (cth: 4K) otomatis dikecilkan ke batas resolusi tingkat ini.\n\n' +
        'Proses berjalan SEBANDING DURASI VIDEO (video 2 menit ± perlu 2 menit) dan layar harus tetap menyala.\n\n' +
        'OK = kompres (hemat kuota) · Batal = simpan apa adanya.',
        { title: 'Kompres video?', okLabel: 'Kompres', cancelLabel: 'Tanpa kompresi' },
      );
    }
    let ok = 0;
    const errs: string[] = [];
    const notes: string[] = [];
    let first: PhotoRec | null = null;
    for (let i = 0; i < files.length; i++) {
      const file = files[i];
      const label = file.name || `berkas ${i + 1}`;
      try {
        setUpl(`${i + 1}/${files.length}`);
        const r = await importMediaFile(account.id, file, settings.activityName, {
          compressVideo: compressVideos,
          onProgress: (pct, msg) => setUpl(`${i + 1}/${files.length} · ${msg} ${pct}%`),
        });
        if (!first) first = r.rec;
        ok++;
        for (const n of r.notes) if (!notes.includes(n)) notes.push(n);
      } catch (err: any) {
        errs.push(`${label}: ${err?.message ?? 'gagal'}`);
      }
    }
    setUpl(null);
    if (ok) toast(`${ok} berkas diimpor — menunggu diberi nama${errs.length ? `, ${errs.length} gagal` : ''}`, errs.length ? 'info' : 'ok', 4500);
    if (notes.length) toast(notes[0], 'info', 5000);
    if (errs.length) toast(errs[0], 'err', 5000);
    if (first) go('review', first.id);
  }

  async function onUpload(e: React.ChangeEvent<HTMLInputElement>) {
    const files = Array.from(e.target.files ?? []);
    e.target.value = '';
    await importFiles(files);
  }

  // R95: BAGIKAN KE APLIKASI — Android share target menyimpan berkas di kotak
  // masuk SW (lihat sw.js & src/lib/shareinbox.ts); begitu galeri terbuka,
  // impor lewat jalur yang sama dengan tombol unggah — HEIC, kompresi video,
  // dan review penamaan tetap berlaku, workspace = yang sedang aktif.
  useEffect(() => {
    void (async () => {
      const files = await readShareInbox();
      if (!files.length) return;
      await clearShareInbox();
      await importFiles(files);
    })();
  }, []);

  // R56: ekspor "yang tampil" kini lewat mode Pilih (pilih semua → Ekspor) —
  // tombol unduh di bar galeri dipensiunkan (bar dirapikan: tinggal Cari).

  async function doExportSel() {
    if (exp !== null || selIds.size === 0) return;
    setExp('0');
    try {
      const ids = new Set(selIds);
      const r = await exportAllZip(account.id, (d, t) => setExp(`${d}/${t}`), { where: (p) => ids.has(p.id), folders: true });
      toast(r.failed ? `${r.ok} item masuk ZIP, ${r.failed} gagal` : `${r.ok} item terpilih diekspor (folder per kelas + CSV)`, r.failed ? 'err' : 'ok', 5000);
      exitSel();
    } catch { toast('Ekspor gagal. Coba lagi.', 'err'); }
    finally { setExp(null); }
  }

  async function doShareSel() {
    if (!selIds.size || bulkBusy) return;
    if (selIds.size > 10) { toast('Maksimal 10 berkas sekali berbagi — pilih lebih sedikit, atau pakai Ekspor ZIP.', 'info', 4500); return; }
    setBulkBusy(true);
    try {
      const list = [...selIds].map((id) => photos.find((p) => p.id === id)).filter((p): p is PhotoRec => !!p);
      const r = await shareSelected(list);
      shareToast(r.outcome, `${r.ok} berkas dibagikan`);
      if (r.outcome.result === 'shared') exitSel();
    } finally { setBulkBusy(false); }
  }

  async function applyBulkProject(project: string) {
    setBulkProject(false);
    setBulkBusy(true);
    try {
      const r = await bulkEditMeta(account.id, [...selIds], { project });
      toast(r.skipped ? `${r.changed} item dipindahkan, ${r.skipped} dilewati (sedang mengunggah)` : `${r.changed} item dipindahkan ke ${project || 'tanpa project'}`, 'ok', 4000);
      exitSel();
    } catch (e: any) { toast(e?.message ?? 'Gagal memindahkan.', 'err'); }
    finally { setBulkBusy(false); }
  }

  async function applyBulkClass() {
    const v = validateClass(bulkClassName);
    if (!v.ok) { toast(v.error, 'err'); return; }
    setBulkClass(false);
    setBulkBusy(true);
    try {
      const r = await bulkEditMeta(account.id, [...selIds], { className: v.value });
      toast(r.skipped ? `${r.changed} item diperbarui, ${r.skipped} dilewati (sedang mengunggah)` : `${r.changed} item diperbarui`, 'ok', 4000);
      exitSel();
    } catch (e: any) { toast(e?.message ?? 'Gagal memperbarui.', 'err'); }
    finally { setBulkBusy(false); }
  }

  async function doBulkRemove() {
    const list = [...selIds].map((id) => photos.find((p) => p.id === id)).filter((p): p is PhotoRec => !!p);
    if (!list.length) return;
    const nCloud = list.filter((p) => p.state === 'synced').length;
    const nLocal = list.length - nCloud;
    const msg = `Hapus ${trashF === 'trash' ? 'PERMANEN ' : ''}${list.length} item terpilih?\n` + // R90: di tampilan Sampah tombol ini berarti permanen
      (nCloud ? `${nCloud} di antaranya juga dihapus dari CLOUD (seluruh perangkat).\n` : '') +
      (nLocal ? `${nLocal} hanya ada di perangkat ini dan TIDAK bisa dikembalikan.` : 'Tindakan ini tidak dapat dibatalkan.');
    if (!(await appConfirm(msg, { title: trashF === 'trash' ? 'Hapus permanen terpilih' : 'Hapus terpilih', danger: true, okLabel: 'Hapus' }))) return;
    setBulkBusy(true);
    try {
      const r = await bulkRemove(account.id, [...selIds]);
      toast(`${r.removed} item dihapus${r.skipped ? `, ${r.skipped} dilewati (sedang mengunggah)` : ''}`, 'ok', 4000);
      exitSel();
    } finally { setBulkBusy(false); }
  }

  // R90: sampah — masukkan terpilih ke sampah (galeri utama) / pulihkan (tampilan Sampah).
  async function doBulkArchive() {
    if (!selIds.size) return;
    setBulkBusy(true);
    try {
      const n = await bulkArchive(account.id, [...selIds], true);
      toast(n > 0 ? `${n} item dipindahkan ke Sampah — bisa dipulihkan kapan saja (Saring → Sampah).` : 'Semua pilihan sudah di sampah.', n > 0 ? 'ok' : 'info', 5000);
      exitSel();
    } finally { setBulkBusy(false); }
  }
  async function doBulkRestore() {
    if (!selIds.size) return;
    setBulkBusy(true);
    try {
      const n = await bulkArchive(account.id, [...selIds], false);
      toast(n > 0 ? `${n} item dipulihkan ke galeri utama di semua perangkat.` : 'Tidak ada yang perlu dipulihkan.', n > 0 ? 'ok' : 'info');
      exitSel();
    } finally { setBulkBusy(false); }
  }

  // R45: bagikan folder — isi folder SAAT INI (langsung, tanpa subfolder) jadi tautan view-only.
  function openShareFolder() {
    if (!curFolderRec) return;
    const { ready, skipped, audio } = pickAlbumReady(pool);
    if (!ready.length) {
      toast('Folder ini belum punya item tersinkron (Cloud ✓) — tunggu unggahan selesai dulu, lalu coba lagi.', 'info', 5000);
      return;
    }
    setAlbumSel({ ready, skipped: skipped.length, audio: audio.length, folderName: curFolderRec.name });
  }
  // R22: folder — segarkan daftar, buat/ubah nama/hapus, pindah foto terpilih
  async function refreshFolders(silent = false) {
    try { const fs = await fetchFolders(); setFolders(fs); writeFolderCache(account.id, fs); }
    catch (e: any) { if (!silent) toast(e?.message ?? 'Gagal memuat folder.', 'err'); }
  }
  async function createFolderNow() {
    const name = newFolderName.trim();
    if (!name || folderBusy) return;
    setFolderBusy(true);
    try {
      const r = await api.createFolder({ name, parentId: curFolder });
      toast(`Folder "${r.folder.name}" dibuat`, 'ok');
      setNewFolderOpen(false); setNewFolderName('');
      await refreshFolders();
    } catch (e: any) { toast(e?.message ?? 'Gagal membuat folder.', 'err'); }
    finally { setFolderBusy(false); }
  }
  async function renameFolderNow() {
    const name = renName.trim();
    if (!name || !renFolder || folderBusy) return;
    setFolderBusy(true);
    try {
      await api.renameFolder(renFolder.id, name);
      toast('Nama folder diubah', 'ok');
      setRenFolder(null);
      await refreshFolders();
    } catch (e: any) { toast(e?.message ?? 'Gagal mengubah nama.', 'err'); }
    finally { setFolderBusy(false); }
  }
  /** R59: simpan / hapus catatan folder — tersimpan di server (D1), tampil
   *  di galeri semua perangkat staf. Teks dirapihkan klien dulu (cermin
   *  validasi server); string kosong = hapus catatan. */
  async function saveFolderNote(hapus = false) {
    const v = hapus ? '' : sanitizeFolderNote(noteText);
    if (!noteFolder || folderBusy) return;
    if (v === (noteFolder.note ?? '')) { setNoteFolder(null); return; } // tak ada perubahan
    setFolderBusy(true);
    try {
      await api.setFolderNote(noteFolder.id, v);
      toast(v ? 'Catatan folder tersimpan — tampil di semua perangkat.' : 'Catatan folder dihapus.', 'ok', v ? 4000 : 3000);
      setNoteFolder(null);
      await refreshFolders();
    } catch (e: any) { toast(e?.message ?? 'Gagal menyimpan catatan.', 'err'); }
    finally { setFolderBusy(false); }
  }
  async function deleteFolderAsk(f: FolderRec) {
    const n = directCounts.get(f.id) ?? 0;
    if (!(await appConfirm(`Hapus folder "${f.name}"?${n ? `\n${n} foto di dalamnya NAIK ke folder induk (foto tidak terhapus).` : ''} Subfolder juga ikut naik.`, { title: 'Hapus folder', danger: true, okLabel: 'Hapus' }))) return;
    setFolderBusy(true);
    try {
      const r = await api.deleteFolder(f.id);
      toast(`Folder dihapus${r.movedPhotos ? ` — ${r.movedPhotos} foto naik ke induk` : ''}`, 'ok', 4500);
      if (curFolder === f.id) setCurFolder(f.parentId);
      await refreshFolders();
    } catch (e: any) { toast(e?.message ?? 'Gagal menghapus folder.', 'err'); }
    finally { setFolderBusy(false); }
  }
  async function moveSel(target: string | null) {
    if (moveBusy) return;
    setMoveBusy(true);
    try {
      const r = await moveSelectedToFolder(photos, selIds, target);
      if (!r.moved) toast(r.skipped ? `Tidak ada yang dipindah — ${r.skipped} item belum tersinkron (Cloud).` : 'Tidak ada yang berubah.', 'info', 4500);
      else toast(r.skipped ? `${r.moved} item dipindahkan, ${r.skipped} dilewati (belum tersinkron)` : `${r.moved} item dipindahkan`, 'ok', 4000);
      setMoveOpen(false);
      exitSel();
    } catch (e: any) { toast(e?.message ?? 'Gagal memindahkan.', 'err'); }
    finally { setMoveBusy(false); }
  }
  // R23: salin/tempel fisik — papan salin (pilih -> Salin; folder tujuan -> Tempel)
  function salinSel() {
    if (!selIds.size) return;
    const ok = photos.filter((p) => selIds.has(p.id) && p.state === 'synced' && !p.metaDirty);
    if (!ok.length) { toast('Pilihan belum ada yang tersinkron (Cloud) — tunggu unggahan selesai.', 'info', 4500); return; }
    setClip(ok.map((p) => p.id));
    toast(`${ok.length} item tersalin ke papan — buka folder tujuan lalu tekan Tempel`, 'ok', 4500);
  }
  async function pasteClip() {
    if (!clip || !clip.length || pasteBusy) return;
    const target = gmode === 'folder' ? curFolder || null : null;
    setPasteBusy(true);
    try {
      const r = await copyPhotosToFolder(photos, clip, target);
      const tujuan = target === null ? 'galeri akar' : folderLabel(folders ?? [], target) || 'folder';
      if (r.copied) {
        toast(`${r.copied} item disalin ke ${tujuan} — salinan muncul setelah sinkron`, 'ok', 5000);
        setClip(r.remaining.length ? r.remaining : null);
      } else if (r.error) {
        toast(r.error, 'err', 5000);
        if (r.remaining.length) setClip(r.remaining);
      } else {
        toast(r.skipped ? `Tidak ada yang disalin — ${r.skipped} item belum tersinkron.` : 'Tidak ada yang disalin.', 'info', 4500);
        setClip(null);
      }
      if (r.failed) toast(`${r.failed} item ditolak server saat disalin.`, 'info', 5000);
    } finally { setPasteBusy(false); }
  }

  // R23: tarik-lepas antar folder — sentuh: tahan +-1/3 detik lalu geser; PC: tahan klik kiri.
  const dragRef = useRef<{ ids: string[]; x: number; y: number; over: string | null } | null>(null);
  const ghostRef = useRef<HTMLDivElement | null>(null);
  const dragCleanRef = useRef<(() => void) | null>(null);
  useEffect(() => () => { dragCleanRef.current?.(); }, []); // lepas semua pendengar bila layar ditutup
  function dragStart(e: React.PointerEvent, p: PhotoRec) {
    if (dragRef.current || dragCleanRef.current) return; // seretan lain sedang berjalan
    if (e.pointerType === 'mouse' && e.button !== 0) return;
    const wrapEl = e.currentTarget as HTMLDivElement;
    const pid = e.pointerId;
    const startX = e.clientX; const startY = e.clientY;
    const picked = selMode && selIds.has(p.id) ? [...selIds] : [p.id];
    let timer = 0;
    let done = false;
    const detachAll = () => {
      window.removeEventListener('pointermove', onMove);
      window.removeEventListener('pointerup', onUp);
      window.removeEventListener('pointercancel', onCancel);
      window.removeEventListener('touchmove', blockTouch);
      document.removeEventListener('contextmenu', blockCtx);
    };
    const finish = () => {
      if (done) return;
      done = true;
      if (timer) clearTimeout(timer);
      timer = 0;
      detachAll();
      dragRef.current = null;
      setDrag(null);
      document.body.classList.remove('r23-dragging');
      setTimeout(() => document.removeEventListener('click', blockClick, true), 0);
      dragCleanRef.current = null;
    };
    const blockClick = (ev: Event) => { ev.stopPropagation(); ev.preventDefault(); }; // seretan tidak boleh menjadi klik
    const blockTouch = (ev: TouchEvent) => { if (dragRef.current) ev.preventDefault(); }; // cegah gulir layar saat menyeret
    const blockCtx = (ev: Event) => { if (dragRef.current) ev.preventDefault(); };
    const onMove = (ev: PointerEvent) => {
      const d = dragRef.current;
      if (!d) { // belum aktif: bergeser jauh = sedang menggulir, bukan menyeret
        if (Math.hypot(ev.clientX - startX, ev.clientY - startY) > 10) finish();
        return;
      }
      d.x = ev.clientX; d.y = ev.clientY;
      if (ghostRef.current) ghostRef.current.style.transform = ghostPos(d);
      const el = document.elementFromPoint(d.x, d.y)?.closest('[data-droptarget]');
      const over = el ? el.getAttribute('data-droptarget') : null;
      if (over !== d.over) { d.over = over; setDrag({ count: d.ids.length, over }); }
    };
    const onUp = (ev: PointerEvent) => {
      const d = dragRef.current;
      if (!d) { finish(); return; } // ketukan biasa — klik dibiarkan lewat ke sel
      const x = ev.clientX; const y = ev.clientY;
      const ids = d.ids;
      finish();
      const el = document.elementFromPoint(x, y)?.closest('[data-droptarget]');
      if (!el) return; // dilepas bukan di atas folder — batal tanpa pesan
      const attr = el.getAttribute('data-droptarget');
      const target = attr === 'root' ? null : attr;
      const eff = ids.filter((id) => { const q = photos.find((z) => z.id === id); return !!q && (q.folderId ?? null) !== target; });
      if (!eff.length) { toast('Sudah berada di folder itu — tidak ada yang berubah.', 'info', 3500); return; }
      void (async () => {
        try {
          const r = await moveSelectedToFolder(photos, new Set(eff), target);
          if (!r.moved) toast(r.skipped ? `Tidak ada yang dipindah — ${r.skipped} item belum tersinkron (Cloud).` : 'Tidak ada yang berubah.', 'info', 4500);
          else toast(r.skipped ? `${r.moved} item dipindahkan, ${r.skipped} dilewati (belum tersinkron)` : `${r.moved} item dipindahkan`, 'ok', 4000);
        } catch (err: any) { toast(err?.message ?? 'Gagal memindahkan.', 'err'); }
      })();
    };
    const onCancel = () => finish();
    const activate = () => {
      timer = 0;
      const okIds = photos.filter((q) => picked.includes(q.id) && q.state === 'synced' && !q.metaDirty).map((q) => q.id);
      if (!okIds.length) { toast('Item belum tersinkron (Cloud) — tidak bisa dipindah.', 'info', 4000); finish(); return; }
      dragRef.current = { ids: okIds, x: startX, y: startY, over: null };
      setDrag({ count: okIds.length, over: null });
      document.body.classList.add('r23-dragging');
      try { wrapEl.setPointerCapture(pid); } catch { /* tak didukung — pendengar window sudah cukup */ }
      window.addEventListener('touchmove', blockTouch, { passive: false });
      document.addEventListener('contextmenu', blockCtx);
      document.addEventListener('click', blockClick, true);
    };
    window.addEventListener('pointermove', onMove);
    window.addEventListener('pointerup', onUp);
    window.addEventListener('pointercancel', onCancel);
    dragCleanRef.current = finish;
    timer = window.setTimeout(activate, 320);
  }


  return (
    <div className={`screen${dp && sel ? ' dp-open' : ''}${gateBlocked ? ' gated' : ''}`}>
      <Bar title="Galeri" onBack={back}
        right={!selMode ? (
          <button className={`icon-btn ${searchOpen || q ? 'on' : ''}`} onClick={() => { if (searchOpen) { setSearchOpen(false); setQ(''); } else setSearchOpen(true); }}
            aria-label="Cari di galeri" aria-expanded={searchOpen || !!q} title="Cari: nama, kelas, project, catatan, teks foto…"><Search size={20} /></button>
        ) : undefined} />

      {(searchOpen || q) && (
        <div className="gsearch">
          <input className="input" autoFocus style={{ flex: 1, minWidth: 0 }} value={q} onChange={(e) => setQ(e.target.value)}
            placeholder="Cari: nama, kelas, project, catatan, teks foto…" enterKeyHint="search" aria-label="Pencarian"
            onKeyDown={(e) => { if (e.key === 'Enter' && smartOn && ai.smart && dq.trim()) void runSmart(); } } />
          {q && <button className="icon-btn" onClick={() => setQ('')} aria-label="Hapus pencarian">✕</button>}
          {ai.smart && (
            <button className={`chip ${smartOn ? 'sel' : ''}`} onClick={toggleSmart} aria-pressed={smartOn}
              title="Pintar — cari berdasar makna (bukan kata persis). Aktifkan lalu tekan Enter."><Sparkles size={14} />Pintar</button>
          )}
        </div>
      )}

      <div className="tabs">{FILTERS.map(([k, l]) => <button key={k} className={f === k ? 'sel' : ''} onClick={() => setF(k)}>{l} ({counts[k]})</button>)}</div>

      {(dupHeld.length > 0 || trashF === 'trash') && (
        <div className="dup-banner" role="status">
          {dupHeld.length > 0 && (<>
            <b>{dupHeld.length} foto mirip menunggu keputusan</b>
            <button className="btn" onClick={() => setDupOpen(true)}><Eye size={16} />Tinjau</button>
            <span className="hint">Pemeriksaan dobel sebelum kirim ke cloud — sidik jari visual di perangkat ini (hash tidak diunggah).</span>
          </>)}
          {trashF === 'trash' && (<>
            <b><Archive size={15} /> Sampah ({trashCount})</b>
            <span className="hint">Item di sampah disembunyikan dari galeri utama di semua perangkat, tapi tidak dihapus — berkas & kuota cloud tetap utuh. Pulihkan lewat menu tiap item / mode Pilih; tombol Hapus di tampilan ini berarti permanen.</span>
          </>)}
        </div>
      )}

      {projects.length > 0 && (
        <div className="chips-row">
          <button className={`chip ${proj === '' ? 'sel' : ''}`} onClick={() => setProj('')}>Semua project</button>
          {projects.map((p) => <button key={p.id} className={`chip ${proj === p.name ? 'sel' : ''}`} onClick={() => setProj(p.name)}>{p.name}</button>)}
          {hasNoProject && <button className={`chip ${proj === NOPROJ ? 'sel' : ''}`} onClick={() => setProj(NOPROJ)}>— tanpa project</button>}
        </div>
      )}

      {(twinCount.size > 0 || twinOnly) && (
        <div className="chips-row">
          <button className={`chip ${twinOnly ? 'sel' : ''}`} onClick={() => setTwinOnly((v) => !v)} aria-pressed={twinOnly}
            title="Tampilkan hanya foto yang punya kembar (nyaris sama) — perlu indeks kembar dulu"><Copy size={13} />Kembar ({twinCount.size})</button>
        </div>
      )}

      {slLabelCounts.length > 0 && (
        <div className="chips-row">
          {slLabelCounts.slice(0, 10).map(([lb, n]) => (
            <button key={lb} className={`chip ${slLabel === lb ? 'sel' : ''}`} onClick={() => setSlLabel((v) => (v === lb ? '' : lb))} aria-pressed={slLabel === lb}
              title={`Tampilkan hanya foto berlabel &quot;${lb}&quot; — saran AI di perangkat ini`}>{lb} ({n})</button>
          ))}
        </div>
      )}

      {/* UI1: baris aksi utama jadi TOMBOL IKON-SAJA (permintaan admin: ringkas).
          Keterangan lengkap tetap ada di tooltip (title) + label aksesibilitas;
          jumlah saringan aktif = titik kecil di tombol Saring; arah urut = tanda
          kecil di tombol Urutkan. Alat AI massal ada di baris tersendiri. */}
      <div className="fbar fbar-ic">
        <button className="btn" onClick={() => setShowFilters(true)} title={`Saring${activeFilters ? ` — ${activeFilters} aktif` : ''}`} aria-label={activeFilters ? `Saring (${activeFilters} saringan aktif)` : 'Saring'}>
          <SlidersHorizontal size={16} />{activeFilters ? <i className="fbdot" aria-hidden="true">{activeFilters}</i> : null}
        </button>
        <button className="btn" data-dir={sortDir} onClick={() => setShowSort(true)} title={`Urutkan: ${sortLabel} (${sortDir === 'asc' ? 'menaik' : 'menurun'})`} aria-label="Urutkan">
          <ArrowDownUp size={16} />
        </button>
        <span className="spacer" />
        <button className="btn" onClick={() => setSelMode(true)} disabled={sorted.length === 0} title="Pilih beberapa foto/video" aria-label="Pilih"><CheckSquare size={16} /></button>
        <button className="btn" onClick={() => fileRef.current?.click()} disabled={upl !== null} title="Impor foto/video dari perangkat" aria-label="Impor"><Upload size={16} /></button>
      </div>
      {((ai.ocr && ocrSupported()) || ai.twins || (ai.labels && smartSupported())) && (
        <div className="fbar fbar-ic">
          <span className="hint">Alat AI:</span>
          {ai.ocr && ocrSupported() && (
            <button className="btn" onClick={() => setOcrBulk((s) => ({ ...OCR_BULK_IDLE, open: true }))} disabled={ocrBulk.busy}
              title="Indeks teks foto (OCR) — simpan teks di perangkat supaya bisa dicari" aria-label="Indeks teks (OCR)"><ScanText size={16} /></button>
          )}
          {ai.twins && (
            <button className="btn" onClick={() => setPhBulk((s) => ({ ...PH_BULK_IDLE, open: true }))} disabled={phBulk.busy}
              title="Cari foto kembar (nyaris sama) — sidik jari visual" aria-label="Cari kembar"><Copy size={16} /></button>
          )}
          {ai.labels && smartSupported() && (
            <button className="btn" onClick={() => setSlBulk((s) => ({ ...SL_BULK_IDLE, open: true }))} disabled={slBulk.busy}
              title="Saran label otomatis dari teks foto (AI di perangkat)" aria-label="Label pintar"><Tags size={16} /></button>
          )}
        </div>
      )}
      <div className="fbar">
        <span className="hint">{sorted.length} item{smartLive && smartRank ? ' (diurutkan kemiripan makna)' : ''}</span>
        <span className="spacer" />
        <button className={`btn ${gmode === 'folder' ? 'primary' : ''}`} onClick={() => { setGmode(gmode === 'folder' ? 'galeri' : 'folder'); setCurFolder(''); }} aria-pressed={gmode === 'folder'} title="Mode folder — telusuri & tata folder" aria-label="Folder"><Folder size={16} /></button>
        {view === 'grid' && (
          <span className="colstep" role="group" aria-label="Kepadatan kisi">
            <button onClick={() => stepCols(-1)} aria-label="Kolom lebih sedikit" disabled={colsSetting === 0}>−</button>
            <button className="colstep-n" onClick={() => setShowDensity(true)} aria-label="Atur kepadatan kisi" title="Kepadatan kisi (jumlah kolom)">{colsSetting === 0 ? 'oto' : colsSetting}</button>
            <button onClick={() => stepCols(1)} aria-label="Kolom lebih banyak">+</button>
          </span>
        )}
        <button className={`btn ${view === 'grid' ? 'primary' : ''}`} onClick={() => setView('grid')} aria-label="Tampilan kisi" aria-pressed={view === 'grid'} title="Tampilan kisi"><LayoutGrid size={16} /></button>
        <button className={`btn ${view === 'tabel' ? 'primary' : ''}`} onClick={() => setView('tabel')} aria-label="Tampilan tabel" aria-pressed={view === 'tabel'} title="Tampilan tabel (ringkas)"><List size={16} /></button>
        <button className={`btn ${view === 'detail' ? 'primary' : ''}`} onClick={() => setView('detail')} aria-label="Tampilan rincian" aria-pressed={view === 'detail'} title="Tampilan rincian (thumbnail + info)"><Rows3 size={16} /></button>
      </div>
      {smartBusy && (
        <div style={{ padding: '6px 12px' }}>
          {smartPct != null ? (
            <>
              <div className="meter" role="progressbar" aria-valuenow={smartPct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres pencarian pintar"><div style={{ width: `${smartPct}%` }} /></div>
              <p className="hint">{smartLabel} {smartPct}% — jangan tutup layar ini.</p>
            </>
          ) : <p className="hint">{smartLabel} — jangan tutup layar ini.</p>}
        </div>
      )}
      {smartLive && !smartBusy && smartErr && (
        <p className="err-text" style={{ margin: '0 12px' }} role="alert">{smartErr} <button className="btn sm" style={{ marginLeft: 8 }} onClick={() => setSmartOn(false)}>Matikan Pintar</button></p>
      )}
      {smartLive && !smartBusy && !smartErr && smartRank && smartRank.length === 0 && (
        <p className="hint" style={{ margin: '0 12px' }}>Tidak ada yang cukup mirip dengan “{dq}” — coba frasa lain, atau matikan Pintar untuk pencarian kata persis.</p>
      )}
      {smartLive && !smartBusy && !smartErr && smartRank && smartRank.length > 0 && smartStat && (
        <p className="hint" style={{ margin: '0 12px' }}>Pintar: {smartStat}. Cth: frasa beda tetap ketemu asal maknanya mirip — kata persis tidak diwajibkan.</p>
      )}
      {smartAsk && (
        <div className="modal" onClick={() => setSmartAsk(false)}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b><Sparkles size={16} /> Pencarian pintar</b>
            <p className="hint">Mencari berdasar MAKNA — “upacara bendera” juga menemukan item bertulis “hari kemerdekaan”, tanpa perlu kata yang sama. Saringan lain (kelas/project/perangkat/waktu) tetap bekerja.</p>
            <p className="fs-section">Jujur soal biaya</p>
            <p className="hint">• Sekali pakai pertama mengunduh ±136 MB (model 118 MB + kamus 17 MB + mesin 0,6 MB) — selanjutnya tersimpan di perangkat. Sebaiknya lewat wifi.<br />• Mesin wasm ±14 MB sudah ada bila pernah memakai Potong latar.<br />• AI bekerja DI PERANGKAT: teks nama/kelas/project/catatan TIDAK diunggah.<br />• Pencarian pertama membuat indeks per item — bisa 1–3 menit untuk ratusan foto (tergantung perangkat); layar tetap menyala.<br />• HP dengan RAM kecil bisa gagal memuat model — kalau gagal, matikan Pintar dan pakai pencarian biasa.</p>
            <div className="row" style={{ marginTop: 10 }}>
              <button className="btn primary" onClick={() => { setSmartAsk(false); setSmartOn(true); if (dq.trim()) void runSmart(); }}>Aktifkan</button>
              <button className="btn" onClick={() => setSmartAsk(false)}>Jangan dulu</button>
            </div>
          </div>
        </div>
      )}
      {ocrBulk.open && (
        <div className="modal" onClick={() => { if (!ocrBulk.busy) setOcrBulk((s) => ({ ...s, open: false })); }}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b><ScanText size={16} /> Indeks teks foto (OCR)<InfoDot title="Indeks teks foto (OCR)" text={'Mesin membaca tulisan di foto (pengumuman, spanduk, dokumen) lalu menyimpan teksnya di perangkat ini supaya kotak pencarian galeri bisa menemukannya. Foto asli tidak berubah; teks TIDAK diunggah. Kesalahan baca bisa diperbaiki lewat Detail foto → Baca teks → sunting → Perbarui.'} /></b>
            <div className="kv"><span>Sudah terindeks</span><b>{ocrIdx.size} foto</b></div>
            <div className="kv"><span>Menunggu indeks</span><b>{ocrPlan.targets.length} foto{ocrPlan.capped ? ` — ditutup ${OCR_BULK_MAX} per putaran, jalankan ulang untuk lanjut` : ''}</b></div>
            {ocrPlan.cloud > 0 && <div className="kv"><span>Perlu unduhan cloud</span><b>{ocrPlan.cloud} foto (memakai kuota internet)</b></div>}
            {ocrPlan.targets.length > 0 && (
              <p className="hint">Jujur soal biaya: pemakai pertama mengunduh ±5,3 MB (sekali saja); ±2–6 detik per foto di laptop, lebih lama di HP; layar ini jangan ditutup selama proses. Foto tanpa tulisan terbaca dihitung gagal — itu normal. Pencarian Pintar (R27) belum membaca teks OCR — kotak pencarian biasa yang membacanya.</p>
            )}
            {ocrBulk.busy ? (
              <>
                {ocrBulk.pct != null && (
                  <div className="meter" role="progressbar" aria-valuenow={ocrBulk.pct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres indeks teks"><div style={{ width: `${ocrBulk.pct}%` }} /></div>
                )}
                <p className="hint">{ocrBulk.label}{ocrBulk.pct != null ? ` — ${ocrBulk.pct}%` : ''} — jangan tutup layar ini.</p>
                <p className="hint">Tersimpan {ocrBulk.ok} · gagal {ocrBulk.fail}{ocrBulk.skip ? ` · dilewati ${ocrBulk.skip}` : ''} dari {ocrBulk.total}</p>
                <button className="btn block" style={{ marginTop: 8 }} onClick={() => { ocrStop.current = true; }}>Hentikan (kemajuan tersimpan)</button>
              </>
            ) : (
              <>
                {ocrBulk.err && <p className="err-text" role="alert">{ocrBulk.err}</p>}
                {ocrBulk.done > 0 && <p className="hint">Putaran terakhir: {ocrBulk.ok} tersimpan ({ocrBulk.words} kata){ocrBulk.fail ? `, ${ocrBulk.fail} gagal` : ''}{ocrBulk.skip ? `, ${ocrBulk.skip} dilewati` : ''}.</p>}
                <div className="row" style={{ marginTop: 10 }}>
                  <button className="btn primary" disabled={!ocrPlan.targets.length} onClick={() => void runOcrBulk()}>
                    <ScanText size={16} />{ocrPlan.targets.length ? `Mulai baca ${ocrPlan.targets.length} foto` : 'Semua sudah terindeks'}
                  </button>
                  <button className="btn" onClick={() => setOcrBulk((s) => ({ ...s, open: false }))}>Tutup</button>
                </div>
              </>
            )}
          </div>
        </div>
      )}
      {phBulk.open && (
        <div className="modal" onClick={() => { if (!phBulk.busy) setPhBulk((s) => ({ ...s, open: false })); }}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b><Copy size={16} /> Cari foto kembar (pHash)<InfoDot title="Cari foto kembar (pHash)" text={'Sidik jari visual tiap foto dihitung di perangkat ini (foto dikecilkan ke 32×32 lalu DCT — cepat, tanpa unduhan mesin apa pun). Foto dengan kemiripan nyaris sama (retake, dobel unggah, salinan) ditandai badge ×N, bisa difilter lewat chip “Kembar”, dan daftarnya terlihat di Detail foto. Hash TIDAK diunggah; foto asli tidak berubah.'} /></b>
            <div className="kv"><span>Sudah terindeks</span><b>{phIdx.size} foto</b></div>
            <div className="kv"><span>Kembar terdeteksi</span><b>{twinCount.size} foto</b></div>
            <div className="kv"><span>Menunggu indeks</span><b>{phPlan.targets.length} foto{phPlan.capped ? ` — ditutup ${PH_BULK_MAX} per putaran, jalankan ulang untuk lanjut` : ''}</b></div>
            {phPlan.cloud > 0 && <div className="kv"><span>Perlu unduhan cloud</span><b>{phPlan.cloud} foto (memakai kuota internet)</b></div>}
            {phPlan.targets.length > 0 && (
              <p className="hint">Jujur soal biaya: cepat — ±0,1–0,5 detik per foto di laptop, sedikit lebih lama di HP; foto yang tinggal di cloud diunduh sementara untuk dihitung. Layar ini jangan ditutup selama proses. Tanda kembar muncul setelah proses selesai.</p>
            )}
            {phBulk.busy ? (
              <>
                {phBulk.total > 0 && (
                  <div className="meter" role="progressbar" aria-valuenow={Math.round((phBulk.done / phBulk.total) * 100)} aria-valuemin={0} aria-valuemax={100} aria-label="Progres indeks kembar"><div style={{ width: `${Math.round((phBulk.done / phBulk.total) * 100)}%` }} /></div>
                )}
                <p className="hint">{phBulk.label} — jangan tutup layar ini.</p>
                <p className="hint">Tersimpan {phBulk.ok} · gagal {phBulk.fail}{phBulk.skip ? ` · dilewati ${phBulk.skip}` : ''} dari {phBulk.total}</p>
                <button className="btn block" style={{ marginTop: 8 }} onClick={() => { phStop.current = true; }}>Hentikan (kemajuan tersimpan)</button>
              </>
            ) : (
              <>
                {phBulk.err && <p className="err-text" role="alert">{phBulk.err}</p>}
                {phBulk.done > 0 && <p className="hint">Putaran terakhir: {phBulk.ok} dihitung{phBulk.fail ? `, ${phBulk.fail} gagal` : ''}{phBulk.skip ? `, ${phBulk.skip} dilewati` : ''}.</p>}
                <div className="row" style={{ marginTop: 10 }}>
                  <button className="btn primary" disabled={!phPlan.targets.length} onClick={() => void runPhBulk()}>
                    <Copy size={16} />{phPlan.targets.length ? `Hitung ${phPlan.targets.length} foto` : 'Semua sudah terindeks'}
                  </button>
                  <button className="btn" onClick={() => setPhBulk((s) => ({ ...s, open: false }))}>Tutup</button>
                </div>
              </>
            )}
          </div>
        </div>
      )}
      {slBulk.open && (
        <div className="modal" onClick={() => { if (!slBulk.busy) setSlBulk((s) => ({ ...s, open: false })); }}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b><Tags size={16} /> Label pintar (saran AI)<InfoDot title="Label pintar (saran AI)" text={'Mesin AI pencari pintar membaca teks tiap foto — nama, kelas, project, catatan, dan hasil Indeks teks bila ada — lalu menyarankan label (mis. upacara, menggambar, dokumen) yang bisa difilter lewat baris chip di galeri. Semuanya dihitung DI PERANGKAT ini; label TIDAK diunggah, foto asli tidak berubah, dan tidak ada unduhan foto — foto yang ada di cloud pun tak perlu diunduh.'} /></b>
            <div className="kv"><span>Sudah dianalisis</span><b>{slIdx.size} foto</b></div>
            <div className="kv"><span>Berlabel</span><b>{slLabeled} foto</b></div>
            <div className="kv"><span>Menunggu</span><b>{slPlan.targets.length} foto{slPlan.capped ? ` — ditutup ${SL_BULK_MAX} per putaran, jalankan ulang untuk lanjut` : ''}{slPlan.noText ? ` · ${slPlan.noText} tanpa teks (dilewati)` : ''}</b></div>
            {slPlan.targets.length > 0 && (
              <p className="hint">Jujur soal biaya: pemakai pertama mesin mengunduh ±163 MB (sekali saja — lewat wifi); setelah itu ±0,3–1 detik per foto. Layar ini jangan ditutup selama proses. Label tiap foto bisa diperiksa & disunting lewat Detail foto → Label pintar.</p>
            )}
            {slBulk.busy ? (
              <>
                {slBulk.total > 0 && (
                  <div className="meter" role="progressbar" aria-valuenow={Math.round((slBulk.done / slBulk.total) * 100)} aria-valuemin={0} aria-valuemax={100} aria-label="Progres label pintar"><div style={{ width: `${Math.round((slBulk.done / slBulk.total) * 100)}%` }} /></div>
                )}
                <p className="hint">{slBulk.label} — jangan tutup layar ini.</p>
                <p className="hint">Tersimpan {slBulk.ok} · gagal {slBulk.fail}{slBulk.skip ? ` · dilewati ${slBulk.skip}` : ''} dari {slBulk.total}</p>
                <button className="btn block" style={{ marginTop: 8 }} onClick={() => { slStop.current = true; }}>Hentikan (kemajuan tersimpan)</button>
              </>
            ) : (
              <>
                {slBulk.err && <p className="err-text" role="alert">{slBulk.err}</p>}
                {slBulk.done > 0 && <p className="hint">Putaran terakhir: {slBulk.ok} dianalisis{slBulk.fail ? `, ${slBulk.fail} gagal` : ''}{slBulk.skip ? `, ${slBulk.skip} dilewati` : ''}.</p>}
                <div className="row" style={{ marginTop: 10 }}>
                  <button className="btn primary" disabled={!slPlan.targets.length} onClick={() => void runSlBulk()}>
                    <Tags size={16} />{slPlan.targets.length ? `Labeli ${slPlan.targets.length} foto` : 'Semua sudah dianalisis'}
                  </button>
                  <button className="btn" onClick={() => setSlBulk((s) => ({ ...s, open: false }))}>Tutup</button>
                </div>
              </>
            )}
          </div>
        </div>
      )}

      {gmode === 'folder' && (
        <div className="fbrowse">
          <div className="fcrumbs" aria-label="Lokasi folder saat ini">
            <button className={`fcrumb${curFolder === '' ? ' cur' : ''}${drag ? ' drop-hint' : ''}${drag?.over === 'root' ? ' drop-over' : ''}`} data-droptarget="root" onClick={() => setCurFolder('')}>Akar</button>
            {crumbs.map((c) => (
              <span key={c.id} className="fcrumbseg">
                <span className="fsep" aria-hidden="true"><ChevronRight size={13} /></span>
                <button className={`fcrumb${c.id === curFolder ? ' cur' : ''}${drag ? ' drop-hint' : ''}${drag?.over === c.id ? ' drop-over' : ''}`} data-droptarget={c.id} onClick={() => setCurFolder(c.id)}>{c.name}</button>
              </span>
            ))}
          </div>
          {/* R57: tombol folder IKON-SAJA (permintaan staf: ringkas di layar
              kecil) — keterangan penuh di tooltip (title) + label aksesibilitas. */}
          <div className="fbar" style={{ padding: '6px 0', border: 0, background: 'none' }}>
            <button className="btn ico" onClick={() => { setNewFolderName(''); setNewFolderOpen(true); }} disabled={folderBusy || folders === null} title="Folder baru — buat subfolder di sini" aria-label="Folder baru"><FolderPlus size={17} /></button>
            {clip && (
              <button className="btn primary" onClick={() => void pasteClip()} disabled={folderBusy || pasteBusy} title="Tempel salinan ke sini (berkas baru)">
                <ClipboardPaste size={16} />Tempel{clip.length ? ` (${clip.length})` : ''}
              </button>
            )}
            {curFolderRec && (
              <>
                <button className="btn ico primary" onClick={openShareFolder} disabled={folderBusy} title="Bagikan folder — tautan view-only untuk wali murid (isi folder saat ini, tanpa subfolder); pilih masa berlaku / PIN" aria-label="Bagikan folder"><Share2 size={17} /></button>
                <button className="btn ico" onClick={() => { setNoteText(curFolderRec.note ?? ''); setNoteFolder(curFolderRec); }} disabled={folderBusy} title="Catatan folder — pengingat (mis. seragam / urutan foto) yang tampil di galeri semua perangkat" aria-label="Catatan folder"><StickyNote size={17} /></button>
                <button className="btn ico" onClick={() => { setRenName(curFolderRec.name); setRenFolder(curFolderRec); }} disabled={folderBusy} title="Ubah nama folder ini" aria-label="Ubah nama"><Pencil size={17} /></button>
                <button className="btn ico danger" onClick={() => void deleteFolderAsk(curFolderRec)} disabled={folderBusy} title="Hapus folder — isi naik ke folder induk (tidak terhapus)" aria-label="Hapus folder"><Trash2 size={17} /></button>
              </>
            )}
            <span className="spacer" />
            {/* R29: status ringkas inline — dulu blok besar "Tidak ada subfolder" menutupi foto */}
            <span className="hint">{folders === null ? 'Memuat folder…' : subs.length === 0 ? (curFolder === '' ? 'belum ada folder' : 'belum ada subfolder') : `${subs.length} folder`}</span>
            <button className={`btn sm ${folderView === 'baris' ? 'primary' : ''}`} onClick={() => setFolderView('baris')} aria-pressed={folderView === 'baris'} title="Folder: baris ringkas" aria-label="Folder: baris"><List size={15} /></button>
            <button className={`btn sm ${folderView === 'kartu' ? 'primary' : ''}`} onClick={() => setFolderView('kartu')} aria-pressed={folderView === 'kartu'} title="Folder: kartu" aria-label="Folder: kartu"><LayoutGrid size={15} /></button>
          </div>
          {curFolderRec?.note && (
            <button className="fnote" onClick={() => { setNoteText(curFolderRec.note ?? ''); setNoteFolder(curFolderRec); }} title="Sunting catatan folder ini" aria-label="Sunting catatan folder">
              <StickyNote size={14} aria-hidden="true" />
              <span className="fnote-txt">{curFolderRec.note}</span>
            </button>
          )}
          {folders !== null && subs.length > 0 && (folderView === 'baris' ? (
            <div className="frows">
              {subs.map((f) => (
                <div key={f.id} className={'frow' + (drag ? ' drop-hint' : '') + (drag?.over === f.id ? ' drop-over' : '')} data-droptarget={f.id}>
                  <button className="frow-main" onClick={() => setCurFolder(f.id)} aria-label={`Buka folder ${f.name}`}>
                    <Folder size={16} aria-hidden="true" />
                    <span className="frow-name">{f.name}</span>{!!f.note && <span className="fnote-ic" title="Punya catatan" aria-label="Punya catatan"><StickyNote size={12} aria-hidden="true" /></span>}
                    <span className="frow-meta">{directCounts.get(f.id) ?? 0} item{subCounts.get(f.id) ? ` · ${subCounts.get(f.id)} sub` : ''}</span>
                    <ChevronRight size={14} className="frow-chev" aria-hidden="true" />
                  </button>
                  <button className="icon-btn frow-act" onClick={() => { setRenName(f.name); setRenFolder(f); }} disabled={folderBusy} aria-label={`Ubah nama folder ${f.name}`} title="Ubah nama"><Pencil size={14} /></button>
                  <button className="icon-btn frow-act" onClick={() => void deleteFolderAsk(f)} disabled={folderBusy} aria-label={`Hapus folder ${f.name}`} title="Hapus folder — isi naik ke induk"><Trash2 size={14} /></button>
                </div>
              ))}
            </div>
          ) : (
            <div className="fgrid">
              {subs.map((f) => (
                <FolderCard key={f.id} f={f} nFoto={directCounts.get(f.id) ?? 0} nSub={subCounts.get(f.id) ?? 0} busy={folderBusy}
                  onOpen={() => setCurFolder(f.id)}
                  onRename={() => { setRenName(f.name); setRenFolder(f); }}
                  onDelete={() => void deleteFolderAsk(f)} />
              ))}
            </div>
          ))}
          {curFolder === '' && photos.some((p) => !p.folderId) && (
            <p className="hint" style={{ padding: '0 0 4px' }}>Foto di bawah ini belum masuk folder mana pun (galeri akar). Pilih foto lalu tekan Folder… untuk memindahkan.</p>
          )}
        </div>
      )}
      <input ref={fileRef} type="file" accept="image/*,video/*,audio/*" multiple style={{ display: 'none' }} onChange={onUpload} />
      {(exp !== null || upl !== null) && <p className="hint" style={{ padding: '6px 12px', margin: 0 }}>{upl !== null ? `Mengimpor… ${upl}` : `Menyiapkan ZIP… ${exp}`}</p>}

      {photos.length === 0 ? (
        <div style={{ padding: 16 }}>
          <p className="empty">Belum ada foto. Motret dari kamera, rekam audio lewat ikon mic, atau impor foto/video/audio dari perangkat.</p>
          <button className="btn block" onClick={() => fileRef.current?.click()} disabled={upl !== null}><Upload size={18} />Impor foto / video dari perangkat</button>
        </div>
      ) : sorted.length === 0 ? (
        <p className="hint" style={{ padding: '10px 14px', textAlign: 'center' }}>{gmode === 'folder' && curFolder === '' && photos.length > 0 ? 'Semua foto sudah berada di folder — tidak ada foto lepas di galeri akar.' : 'Tidak ada yang cocok. Coba ubah pencarian atau saringan.'}</p>
      ) : view === 'tabel' ? (
        <div className="tscroll">
          <table className="tbl">
            <thead>
              <tr>
                {selMode && <th />}
                <th />
                <th>Nama file</th><th>Anak</th><th>Kelas</th><th>Project</th><th>Catatan</th><th>Perangkat</th><th>Tanggal</th><th>Status</th>
              </tr>
            </thead>
            <tbody>
              {sorted.slice(0, rows).map((p) => (
                <Row key={p.id} p={p} syncTick={syncTick} selMode={selMode} selected={selIds.has(p.id)} active={dp && open === p.id} ocr={ocrIdx.has(p.id)} twin={twinCount.get(p.id)}
                  onToggle={() => toggleSel(p.id)} onOpen={() => openDetail(p.id)} onCtx={onCtx} />
              ))}
            </tbody>
          </table>
          {sorted.length > rows && (
            <button className="btn tmore" onClick={() => setRows((r) => r + 200)}>
              Tampilkan {Math.min(200, sorted.length - rows)} baris lagi ({rows} dari {sorted.length})
            </button>
          )}
        </div>
      ) : view === 'detail' ? (
        <div className="dscroll">
          {sorted.slice(0, rows).map((p) => (
            <DetailRow key={p.id} p={p} syncTick={syncTick} selMode={selMode} selected={selIds.has(p.id)} active={dp && open === p.id} ocrWords={ocrIdx.get(p.id)?.words ?? null} twin={twinCount.get(p.id)} slLabels={slIdx.get(p.id)?.labels}
              onToggle={() => toggleSel(p.id)} onOpen={() => openDetail(p.id)} onCtx={onCtx} />
          ))}
          {sorted.length > rows && (
            <button className="btn tmore" onClick={() => setRows((r) => r + 200)}>
              Tampilkan {Math.min(200, sorted.length - rows)} lagi ({rows} dari {sorted.length})
            </button>
          )}
        </div>
      ) : (
        <VirtualGrid items={sorted} keyOf={(p) => p.id} ariaLabel="Galeri" cols={colsSetting || undefined}
          render={(p) => (
            <div className="celldragwrap" onPointerDown={dragOn ? (e) => dragStart(e, p) : undefined}>
              <Cell p={p} syncTick={syncTick} selMode={selMode} selected={selIds.has(p.id)} active={dp && open === p.id} ocr={ocrIdx.has(p.id)} twin={twinCount.get(p.id)}
                onToggle={() => toggleSel(p.id)} onOpen={() => openDetail(p.id)} onCtx={onCtx}
                onPeek={dragOn ? undefined : (q, x, y) => setPeek({ p: q, x, y })} onPeekMenu={dragOn ? undefined : (q, x, y) => onCtx(q, x, y)}
                onRingShow={dragOn ? undefined : (q, x, y, t0) => setRing({ p: q, x, y, t0, hit: -1, radial: false })}
                onRingStart={dragOn ? undefined : () => { setPeek(null); setRing((r) => (r ? { ...r, radial: true } : r)); }}
                onRingMove={dragOn ? undefined : moveRing}
                onRingEnd={dragOn ? undefined : endRing}
                onRingCancel={dragOn ? undefined : () => setRing(null)} /> {/* R96: lepas <2 dtk = menu konteks biasa di titik lepas; 2 dtk = menu lingkar (geser jari tanpa diangkat) */}
            </div>
          )} />
      )}
      {selMode && (
        <div className="selbar">
          <div className="row" style={{ marginBottom: 6 }}>
            <button className="btn ico" onClick={exitSel} title="Batal" aria-label="Batal"><X size={16} /></button>
            <span className="hint" style={{ flex: 1, textAlign: 'center' }}><b>{selIds.size}</b> dipilih</span>
            <button className="btn ico" onClick={() => setSelIds(new Set(sorted.map((p) => p.id)))} title={`Pilih semua (${sorted.length})`} aria-label={`Pilih semua (${sorted.length})`}><CheckCheck size={16} /></button>
          </div>
          <div className="row wrap">
            <button className="btn ico" disabled={!selIds.size || bulkBusy} onClick={doShareSel} title="Bagikan" aria-label="Bagikan"><Share2 size={16} /></button>
            <button className="btn ico" disabled={!selIds.size || bulkBusy} onClick={doExportSel} title="Ekspor — unduh berkas terpilih" aria-label="Ekspor"><Download size={16} /></button>
            <button className="btn ico" disabled={!selIds.size || bulkBusy} onClick={() => setBulkProject(true)} title="Pindah ke project…" aria-label="Project"><FolderKanban size={16} /></button>
            <button className="btn ico" disabled={!selIds.size || bulkBusy} onClick={() => { setBulkClassName(''); setBulkClass(true); }} title="Ubah kelas…" aria-label="Kelas"><Users size={16} /></button>
            <button className="btn ico" disabled={!selIds.size || bulkBusy} onClick={async () => { const n = await bulkStar(account.id, [...selIds], true); toast(n > 0 ? `${n} item ditandai favorit.` : 'Semua pilihan sudah favorit.', 'ok'); }} title="Favorit" aria-label="Favorit"><Star size={16} /></button>
            <button className="btn ico" disabled={!selIds.size || bulkBusy} title="Batal favorit — lepas bintang dari pilihan" aria-label="Batal favorit" onClick={async () => { const n = await bulkStar(account.id, [...selIds], false); toast(n > 0 ? `${n} item dilepas dari favorit.` : 'Tidak ada yang perlu dilepas.', 'info'); }}><StarOff size={16} /></button>
            <button className="btn ico" disabled={!selIds.size || bulkBusy} onClick={salinSel} title="Salin ke papan — tempel di folder lain sebagai berkas baru" aria-label="Salin"><Copy size={16} /></button>
            <button className="btn ico" disabled={!selIds.size || bulkBusy} onClick={() => setKolaseSel(photos.filter((p) => selIds.has(p.id) && p.kind === 'photo' && p.state !== 'delete_pending'))} title="Kolase — gabungkan foto terpilih jadi SATU foto kolase persegi (1:1) — karya baru, foto asli tidak berubah" aria-label="Kolase"><LayoutGrid size={16} /></button>
            <button className="btn ico" disabled={!selIds.size || bulkBusy} onClick={() => setA4Sel(photos.filter((p) => selIds.has(p.id) && p.kind === 'photo' && p.state !== 'delete_pending'))} title="A4 — susun foto terpilih jadi lembar cetak A4 300 DPI (unduhan JPEG siap cetak)" aria-label="A4"><Printer size={16} /></button>
            {ai.cutout && (
              <button className="btn ico" disabled={!selIds.size || bulkBusy} onClick={() => setCutSel(photos.filter((p) => selIds.has(p.id) && p.kind === 'photo' && p.state !== 'delete_pending'))} title="Potong latar — salinan baru dengan latar transparan (AI di perangkat)" aria-label="Potong latar"><Scissors size={16} /></button>
            )}
            <button className="btn ico" disabled={!selIds.size || bulkBusy} onClick={() => setMoveOpen(true)} title="Pindah ke folder…" aria-label="Folder"><FolderInput size={16} /></button>
            {trashF === 'trash' ? ( // R90: tampilan Sampah — pulihkan terpilih
              <button className="btn ico" disabled={!selIds.size || bulkBusy} onClick={doBulkRestore} title="Pulihkan terpilih ke galeri utama" aria-label="Pulihkan"><Undo2 size={16} /></button>
            ) : ( // R90: galeri utama — masukkan terpilih ke sampah (bisa dipulihkan)
              <button className="btn ico" disabled={!selIds.size || bulkBusy} onClick={doBulkArchive} title="Masukkan terpilih ke Sampah — bisa dipulihkan kapan saja" aria-label="Masukkan ke Sampah"><Archive size={16} /></button>
            )}
            <button className="btn ico danger" disabled={!selIds.size || bulkBusy} onClick={doBulkRemove} title={trashF === 'trash' ? 'Hapus permanen' : 'Hapus'} aria-label={trashF === 'trash' ? 'Hapus permanen' : 'Hapus'}><Trash2 size={16} /></button>
          </div>
        </div>
      )}

      {showFilters && (
        <div className="modal" onClick={() => setShowFilters(false)}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b>Saring galeri</b>
            <p className="fs-section">Kelas</p>
            <div className="row wrap">
              <button className={`chip ${!clsF ? 'sel' : ''}`} onClick={() => setClsF('')}>Semua</button>
              {classes.map((c) => <button key={c} className={`chip ${clsF === c ? 'sel' : ''}`} onClick={() => setClsF(c)}>{c}</button>)}
            </div>
            <p className="fs-section">Perangkat pengambil</p>
            <div className="row wrap">
              <button className={`chip ${!dev ? 'sel' : ''}`} onClick={() => setDev('')}>Semua</button>
              {devices.map((d) => <button key={d.id} className={`chip ${dev === d.id ? 'sel' : ''}`} onClick={() => setDev(d.id)}>{d.label}</button>)}
            </div>
            <p className="fs-section">Tanda lokasi GPS</p>
            <div className="row wrap">
              <button className={`chip ${gpsF === '' ? 'sel' : ''}`} onClick={() => setGpsF('')}>Semua</button>
              <button className={`chip ${gpsF === 'with' ? 'sel' : ''}`} onClick={() => setGpsF('with')}>Dengan lokasi ({gpsCount})</button>
              <button className={`chip ${gpsF === 'without' ? 'sel' : ''}`} onClick={() => setGpsF('without')}>Tanpa lokasi</button>
            </div>
            <p className="hint">Tanda lokasi hanya tercatat pada foto yang diambil lewat kamera aplikasi (Rilis 18+) dengan izin lokasi aktif — tersimpan di perangkat ini, tidak diunggah.</p>
            <p className="fs-section">Favorit</p>
            <div className="row wrap" style={{ gap: 6 }}>
              <button className={`chip ${starF === '' ? 'sel' : ''}`} onClick={() => setStarF('')}>Semua</button>
              <button className={`chip ${starF === 'star' ? 'sel' : ''}`} onClick={() => setStarF('star')}><Star size={13} aria-hidden="true" /> Bintang favorit ({photos.filter((p) => p.starred && p.state !== 'delete_pending' && !p.archived).length})</button>
            </div>
            <p className="hint">Bintang favorit ditandai staf di galeri — tersimpan di cloud dan terlihat di semua perangkat.</p>
            <p className="fs-section">Sampah (R90)</p>
            <div className="row wrap" style={{ gap: 6 }}>
              <button className={`chip ${trashF === '' ? 'sel' : ''}`} onClick={() => setTrashF('')}>Galeri utama (tanpa item sampah)</button>
              <button className={`chip ${trashF === 'trash' ? 'sel' : ''}`} onClick={() => setTrashF('trash')}><Archive size={13} aria-hidden="true" /> Lihat Sampah ({trashCount})</button>
            </div>
            <p className="hint">Item yang dimasukkan ke sampah disembunyikan dari galeri utama di semua perangkat, tapi TIDAK dihapus — berkas dan kuota cloud tetap utuh sampai dihapus permanen dari dalam tampilan Sampah.</p>
            <p className="fs-section">Periode</p>
            <div className="row wrap">
              {PRESETS.map(([p, l]) => <button key={p} className={`chip ${preset === p ? 'sel' : ''}`} onClick={() => setPreset(p)}>{l}</button>)}
            </div>
            <p className="hint">Nama anak spesifik tinggal diketik di kotak pencarian.</p>
            <button className="btn block" style={{ marginTop: 10 }} onClick={() => { setClsF(''); setDev(''); setGpsF(''); setPreset(''); setStarF(''); setTrashF(''); }}>Reset saringan</button>
            <button className="btn primary block" style={{ marginTop: 8 }} onClick={() => setShowFilters(false)}>Selesai ({sorted.length} item)</button>
          </div>
        </div>
      )}

      {showSort && (
        <div className="modal" onClick={() => setShowSort(false)}>
          <button type="button" className="mx" onClick={() => setShowSort(false)} aria-label="Tutup" title="Tutup (Esc)">×</button>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b>Urutkan</b>
            {SORTS.map(([k, l]) => (
              <button key={k} className="list-item" onClick={() => setSortKey(k)}>
                <span style={{ flex: 1 }}>{l}</span>
                {sortKey === k && <span className="chip sel">{sortDir === 'asc' ? '↑ naik' : '↓ turun'}</span>}
              </button>
            ))}
            <button className="btn block" style={{ marginTop: 8 }} onClick={() => setSortDir((d) => (d === 'asc' ? 'desc' : 'asc'))}>
              Balik arah: {sortDir === 'asc' ? 'naik → turun' : 'turun → naik'}
            </button>
          </div>
        </div>
      )}

      {bulkProject && (
        <div className="modal" onClick={() => setBulkProject(false)}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b>Pindahkan {selIds.size} item ke project:</b>
            <button className="list-item" onClick={() => applyBulkProject('')}><span style={{ flex: 1 }}>Tanpa project</span></button>
            {projects.map((p) => (
              <button key={p.id} className="list-item" onClick={() => applyBulkProject(p.name)}>
                <span style={{ flex: 1 }}>{p.name}</span>
              </button>
            ))}
            <button className="btn block" style={{ marginTop: 10 }} onClick={() => setBulkProject(false)}>Batal</button>
          </div>
        </div>
      )}

      {bulkClass && (
        <div className="modal dlg-modal" onClick={() => setBulkClass(false)}>
          <div className="sheet dlg" onClick={(e) => e.stopPropagation()}>
            <b>Ubah kelas {selIds.size} item</b>
            <div className="field" style={{ marginTop: 10 }}>
              <label htmlFor="bcls">Kelas baru (kosongkan untuk menghapus kelas)</label>
              <input id="bcls" className="input" value={bulkClassName} onChange={(e) => setBulkClassName(e.target.value)} placeholder="cth: 6B" />
              <div className="row wrap" style={{ marginTop: 6 }}>
                {classes.map((c) => <button key={c} className={`chip ${bulkClassName === c ? 'sel' : ''}`} onClick={() => setBulkClassName(c)}>{c}</button>)}
              </div>
            </div>
            <div className="row">
              <button className="btn primary" style={{ flex: 1 }} disabled={bulkBusy} onClick={applyBulkClass}>Terapkan</button>
              <button className="btn" onClick={() => setBulkClass(false)}>Batal</button>
            </div>
          </div>
        </div>
      )}

      {newFolderOpen && (
        <div className="modal dlg-modal" onClick={() => setNewFolderOpen(false)}>
          <div className="sheet dlg" onClick={(e) => e.stopPropagation()}>
            <b>Folder baru{curFolderRec ? ` di "${curFolderRec.name}"` : ' di akar'}</b>
            <p className="hint">Folder membantu menata foto per kegiatan/kelas. Foto TIDAK disalin — hanya ditandai letaknya, dan bisa dipindah kapan saja.</p>
            <div className="field" style={{ marginTop: 10 }}>
              <label htmlFor="r22nfd">Nama folder (1–60 karakter)</label>
              <input id="r22nfd" className="input" value={newFolderName} maxLength={60} autoFocus
                onChange={(e) => setNewFolderName(e.target.value)}
                onKeyDown={(e) => { if (e.key === 'Enter') void createFolderNow(); }}
                placeholder="cth: Dokumentasi Kelas 6A" />
            </div>
            <div className="row">
              <button className="btn primary" style={{ flex: 1 }} disabled={folderBusy || newFolderName.trim() === ''} onClick={() => void createFolderNow()}>{folderBusy ? 'Menyimpan…' : 'Buat folder'}</button>
              <button className="btn" onClick={() => setNewFolderOpen(false)}>Batal</button>
            </div>
          </div>
        </div>
      )}

      {renFolder && (
        <div className="modal dlg-modal" onClick={() => setRenFolder(null)}>
          <div className="sheet dlg" onClick={(e) => e.stopPropagation()}>
            <b>Ubah nama folder</b>
            <div className="field" style={{ marginTop: 10 }}>
              <label htmlFor="r22rfd">Nama baru (1–60 karakter)</label>
              <input id="r22rfd" className="input" value={renName} maxLength={60} autoFocus
                onChange={(e) => setRenName(e.target.value)}
                onKeyDown={(e) => { if (e.key === 'Enter') void renameFolderNow(); }}
                placeholder="nama folder" />
            </div>
            <div className="row">
              <button className="btn primary" style={{ flex: 1 }} disabled={folderBusy || renName.trim() === ''} onClick={() => void renameFolderNow()}>{folderBusy ? 'Menyimpan…' : 'Simpan'}</button>
              <button className="btn" onClick={() => setRenFolder(null)}>Batal</button>
            </div>
          </div>
        </div>
      )}

      {noteFolder && (
        <div className="modal dlg-modal" onClick={() => setNoteFolder(null)}>
          <div className="sheet dlg" onClick={(e) => e.stopPropagation()}>
            <b>Catatan folder &quot;{noteFolder.name}&quot;</b>
            <div className="field" style={{ marginTop: 10 }}>
              <label htmlFor="r59fnote">Catatan (maks {MAX_FOLDER_NOTE} karakter — tampil di galeri semua perangkat staf)</label>
              <textarea id="r59fnote" className="input" rows={4} maxLength={MAX_FOLDER_NOTE} autoFocus value={noteText}
                onChange={(e) => setNoteText(e.target.value)}
                placeholder={'mis. kelas 6A pakai seragam pramuka:\nfoto formal dulu, lalu candid kegiatan'} />
            </div>
            <div className="row">
              <button className="btn primary" style={{ flex: 1 }} disabled={folderBusy || sanitizeFolderNote(noteText) === (noteFolder.note ?? '')} onClick={() => void saveFolderNote()}>{folderBusy ? 'Menyimpan…' : 'Simpan'}</button>
              {!!noteFolder.note && <button className="btn danger" disabled={folderBusy} onClick={() => void saveFolderNote(true)}>Hapus</button>}
              <button className="btn" onClick={() => setNoteFolder(null)}>Tutup</button>
            </div>
          </div>
        </div>
      )}

      {moveOpen && (
        <div className="modal" onClick={() => setMoveOpen(false)}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b>Pindah {selIds.size} item ke folder</b>
            <p className="hint">Hanya item berstatus Cloud yang bisa dipindah. Letak folder tersimpan di server dan tersinkron ke semua perangkat.</p>
            <button className="list-item" disabled={moveBusy} onClick={() => void moveSel(null)}><span style={{ flex: 1 }}>— Keluar dari folder (galeri akar)</span></button>
            {(folders ?? []).map((f) => (
              <button key={f.id} className="list-item" disabled={moveBusy} onClick={() => void moveSel(f.id)}>
                <Folder size={16} />
                <span style={{ flex: 1 }}>{folderLabel(folders ?? [], f.id)}</span>
              </button>
            ))}
            <button className="btn block" style={{ marginTop: 10 }} onClick={() => setMoveOpen(false)}>Batal</button>
          </div>
        </div>
      )}

      {showDensity && (
        <div className="modal dlg-modal" onClick={() => setShowDensity(false)}>
          <div className="sheet dlg" onClick={(e) => e.stopPropagation()}>
            <b>Kepadatan kisi foto</b>
            <p className="hint">Jumlah kolom pada tampilan kisi — berlaku di galeri maupun folder. Tersimpan di perangkat ini.</p>
            <div className="row wrap" style={{ marginTop: 8 }}>
              <button className={`chip ${colsSetting === 0 ? 'sel' : ''}`} onClick={() => setColsSetting(0)}>Otomatis</button>
            </div>
            <div className="fslider" style={{ marginTop: 10 }}>
              <input type="range" min={3} max={16} step={1} disabled={colsSetting === 0}
                value={colsSetting === 0 ? 6 : colsSetting}
                onChange={(e) => setColsSetting(parseInt(e.target.value, 10) || 3)}
                aria-label="Jumlah kolom kisi" />
              <b className="fcolnum">{colsSetting === 0 ? 'oto' : colsSetting}</b>
            </div>
            <p className="hint">{colsSetting === 0 ? 'Otomatis: kolom mengikuti lebar layar (HP sekitar 3–4, PC sekitar 6–10).' : `${colsSetting} kolom — makin banyak kolom, makin kecil fotonya.`}</p>
            <button className="btn primary block" style={{ marginTop: 10 }} onClick={() => setShowDensity(false)}>Selesai</button>
          </div>
        </div>
      )}

      {clip && !selMode && (
        <div className="r23-clipchip" role="status" aria-label="Papan salin">
          <ClipboardPaste size={17} aria-hidden="true" />
          <span className="r23-clipinfo">
            <b>{clip.length} item di papan salin</b>
            <span className="r23-clipdest">{pasteBusy ? 'Menyalin…' : 'Tempel ke: ' + (gmode === 'folder' && curFolderRec ? curFolderRec.name : 'galeri akar')}</span>
          </span>
          <button className="btn primary" onClick={() => void pasteClip()} disabled={pasteBusy}>Tempel</button>
          <button className="icon-btn" onClick={() => setClip(null)} disabled={pasteBusy} aria-label="Kosongkan papan salin" title="Kosongkan papan salin"><X size={15} /></button>
        </div>
      )}
      {drag && (
        <div className="r23-dragghost" aria-hidden="true"
          ref={(el) => {
            ghostRef.current = el;
            const d = dragRef.current;
            if (el && d) el.style.transform = ghostPos(d);
          }}>
          <Grip size={15} />
          <span>{drag.count} item</span>
        </div>
      )}
      {ctx && <ContextMenu x={ctx.x} y={ctx.y} items={ctxItems(ctx.p)} onClose={() => setCtx(null)} />}
      {albumSel && <ShareLinkModal ready={albumSel.ready} skipped={albumSel.skipped} audio={albumSel.audio} defaultTitle={albumSel.folderName}
        onClose={() => setAlbumSel(null)}
        onDone={() => setAlbumSel(null)} />}
      {cutSel && <CutoutModal list={cutSel} onClose={() => setCutSel(null)} onFinished={() => { setCutSel(null); exitSel(); }} />}
      {editSel && <LazyModal><PhotoEditor p={editSel} onClose={() => setEditSel(null)} onSaved={() => setEditSel(null)} /></LazyModal>}
      {vedSel && <LazyModal><VideoEditor p={vedSel} onClose={() => setVedSel(null)} onSaved={() => setVedSel(null)} /></LazyModal>}
      {/* R52: kolase 1:1 + ekspor A4 300 DPI */}
      {kolaseSel && <LazyModal><KolaseMaker accountId={account.id} list={kolaseSel} onClose={() => setKolaseSel(null)} onFinished={() => { setKolaseSel(null); exitSel(); }} /></LazyModal>}
      {a4Sel && <LazyModal><A4ExportDialog list={a4Sel} onClose={() => setA4Sel(null)} onFinished={() => setA4Sel(null)} /></LazyModal>}
      {/* R57: key = id — saat pindah item (panah/usap) modal dibangun ulang
          supaya state internal (blob, panel alat, posisi pemutar) ikut reset. */}
      {sel && <Detail key={sel.id} ai={ai} p={sel} nav={detailNav} veEng={veEng} pane={dp} folderName={sel.folderId ? folders?.find((x) => x.id === sel.folderId)?.name : undefined} onClose={() => setOpen(null)} onEdit={() => { setOpen(null); go('review', sel.id); }}
        ocrEntry={ocrIdx.get(sel.id)} onSaveOcr={(t) => saveOcrText(sel, t)} onDeleteOcr={() => deleteOcrText(sel)}
        slEntry={slIdx.get(sel.id)} onSuggestSl={(onProgress) => slSuggest(sel, onProgress)} onSaveSl={(labels) => saveSlLabels(sel, labels)} onDeleteSl={() => deleteSlLabels(sel)}
        twinPeers={(() => { const g = twinCount.get(sel.id); if (!g || g.length < 2) return undefined; return photos.filter((q) => q.id !== sel.id && g.includes(q.id)).map((q) => ({ id: q.id, name: q.childName || q.filename || '—', at: q.capturedAt })); })()} />}
      {/* R59+R93: Quick Look ala Finder — kartu kecil selama jari menahan */}
      {peek && <QuickLook p={peek.p} px={peek.x} py={peek.y} onClose={() => setPeek(null)} />}
      {/* R96: cincin progres tahan (0,4–2 dtk) lalu menu lingkar — geser jari
          ke aksi tanpa diangkat, lepas di tombol = jalankan; lepas di luar = tutup */}
      {ring && !ring.radial && <HoldRing x={ring.x} y={ring.y} t0={ring.t0} />}
      {ring && ring.radial && <RadialMenu x={ring.x} y={ring.y} hit={ring.hit} items={ringActs(ring.p)} />}
      {dupOpen && dupHeld.length > 0 && <DupReview held={dupHeld} photos={photos} syncTick={syncTick} onClose={() => setDupOpen(false)} />}
    </div>
  );
}
R96_GS_EOF
  echo "  -- [ok] timpa utuh src/screens/GalleryScreen.tsx (R96: cincin + menu lingkar)"
fi
if [ "$CSS_TODO" = "1" ]; then
  cat >> src/styles/app.css <<'R96_CSS_EOF'


/* ============================================================
   R96: KEYBOARD NYAMAN (tinggi + melayang) + MENU LINGKAR
   ============================================================ */
/* --- (A) papan ketik: tinggi diatur slider (persen tinggi layar) ---
   .kbd diberi tinggi tetap; kisi & baris tombol mengisi sisa ruang
   (tombol memanjang/memendek). Mengganti tinggi tetap .kbdk R62 via
   spesifisitas lebih tinggi + urutan belakangan. */
.kbd { height: calc(var(--kbd-h, 30) * 1vh); }
@supports (height: 1dvh) { .kbd { height: calc(var(--kbd-h, 30) * 1dvh); } }
.kbd > div:not(.kbdtop):not(.kbdset) { flex: 1 1 0; display: flex; flex-direction: column; gap: calc(5px * var(--ui-k)); min-height: 0; }
.kbd .kbdr { flex: 1 1 0; }
.kbd .kbdk { height: auto; min-height: 0; }

/* --- bilah pegangan: roda gigi (pengaturan) + grip + tutup ---
   Urutan visual di atas kisi (order -1); grip = seret papan saat melayang. */
.kbdtop { order: -1; display: flex; align-items: center; gap: 8px; padding: 0 2px calc(4px * var(--ui-k)); touch-action: none; }
.kbdtop::before { content: ''; order: 1; flex: 1; height: 4px; border-radius: 999px; background: var(--line); }
.kbdt { width: 32px; height: 26px; display: inline-flex; align-items: center; justify-content: center; padding: 0; border-radius: 7px; background: var(--surface-2); color: var(--text-2); border: 1px solid var(--line); font-size: 14px; line-height: 1; touch-action: manipulation; }
.kbdt:active { background: var(--accent-fill); color: var(--on-accent); border-color: var(--accent-fill); }
.kbdt:last-child { order: 2; }

/* --- mode MELAYANG: kartu bisa diseret (posisi via inline style) --- */
.kbd.floating { left: auto; right: auto; bottom: auto; width: min(560px, 94vw); border: 1px solid var(--line); border-radius: calc(14px * var(--ui-k)); box-shadow: 0 14px 44px rgba(0, 0, 0, .42); animation: none; }

/* --- panel pengaturan (muncul DI ATAS papan, tak memakan tinggi kisi) --- */
.kbdset { position: absolute; bottom: calc(100% + 10px); left: 8px; right: 8px; display: flex; flex-direction: column; gap: 10px; padding: 12px; background: var(--surface); border: 1px solid var(--line); border-radius: 12px; box-shadow: 0 10px 30px rgba(0, 0, 0, .35); z-index: 91; }
.kbdset[hidden] { display: none; }
.ksets-label { font-size: var(--fs-s); color: var(--text-2); font-weight: 700; }
.kbdset input[type='range'] { width: 100%; height: 30px; accent-color: var(--accent); touch-action: pan-y; }
.ksetbtn { align-self: flex-start; min-height: 34px; padding: 0 14px; border-radius: 9px; background: var(--surface-2); color: var(--text); border: 1px solid var(--line); font-size: var(--fs-s); font-weight: 700; touch-action: manipulation; }
.ksetbtn:active { background: var(--accent-fill); color: var(--on-accent); border-color: var(--accent-fill); }
.kset-hint { font-size: var(--fs-s); color: var(--text-2); }

/* --- (C) cincin progres tahan (mengisi 2 dtk di titik tekan) --- */
.holdring { position: fixed; z-index: 80; transform: translate(-50%, -50%); pointer-events: none; }
.holdring svg { display: block; transform: rotate(-90deg); }
.hr-bg { fill: rgba(0, 0, 0, .30); stroke: rgba(255, 255, 255, .35); stroke-width: 4; }
.hr-fg { fill: none; stroke: var(--accent); stroke-width: 4; stroke-linecap: round; }

/* --- (C) menu lingkar: aksi mengelilingi titik tekan; overlay tak
   menerima sentuhan (jari masih menahan kartu — posisi jari dilacak Cell) --- */
.radial { position: fixed; inset: 0; z-index: 9998; pointer-events: none; }
.radialcore { position: absolute; width: 10px; height: 10px; border-radius: 50%; background: rgba(0, 0, 0, .45); border: 2px solid rgba(255, 255, 255, .5); transform: translate(-50%, -50%); }
.radialitem { position: absolute; transform: translate(-50%, -50%); border-radius: 50%; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 2px; background: var(--surface); color: var(--text); border: 1.5px solid var(--line); box-shadow: 0 8px 24px rgba(0, 0, 0, .35); text-align: center; animation: radialIn .13s ease-out both; }
.radialitem b { font-size: 10.5px; line-height: 1.2; padding: 0 7px; font-weight: 700; }
.radialitem.on { border-color: var(--accent); background: var(--accent-fill); color: var(--on-accent); transform: translate(-50%, -50%) scale(1.1); }
@keyframes radialIn { from { opacity: 0; transform: translate(-50%, -50%) scale(.6); } to { opacity: 1; transform: translate(-50%, -50%) scale(1); } }
R96_CSS_EOF
  echo "  -- [ok] tambah blok R96 ke src/styles/app.css (append murni)"
fi
if [ "$TEST_TODO" = "1" ]; then
  cat > tests/r96-lapangan.test.ts <<'R96_TEST_EOF'
// R96: uji lapangan — KEYBOARD NYAMAN (setelan tinggi + melayang, muncul
// seketika, keyboard Android mati total) + MENU LINGKAR (tahan 2 dtk ->
// cincin progres -> aksi mengelilingi titik tekan, pilih TANPA mengangkat).
import { describe, expect, it } from 'vitest';
import {
  HOLD_RING_MS, RADIAL_ITEM_R, RADIAL_ITEM_R_ON, RADIAL_MARGIN, RADIAL_R,
  clampCenter, hitItemIndex, itemCenter, ringPct,
} from '../src/lib/radialmenu';
import { PEEK_MS } from '../src/lib/quicklook';
import {
  KBD_CFG_KEY, KBD_H_DEF, KBD_H_MAX, KBD_H_MIN, installKbd, loadKbdCfg, parseKbdCfg, saveKbdCfg,
} from '../src/lib/kbd';

// ============================ MENU LINGKAR — geometri ============================

describe('R96 radialmenu — konstanta sesuai permintaan staf', () => {
  it('tahan ±2 detik -> menu lingkar (kurang dari itu = menu konteks biasa)', () => {
    expect(HOLD_RING_MS).toBe(2000);
  });
  it('cincin mulai terisi saat pratinjau muncul (0,4 dtk) dan penuh di 2 dtk', () => {
    expect(PEEK_MS).toBeLessThan(HOLD_RING_MS);
  });
  it('tombol aksi cukup besar utk jari (radius >= 40px) dan tak bertumpuk', () => {
    expect(RADIAL_ITEM_R).toBeGreaterThanOrEqual(40);
    expect(RADIAL_R).toBeGreaterThan(RADIAL_ITEM_R); // ada jarak dari pusat
    expect(RADIAL_ITEM_R_ON).toBeGreaterThanOrEqual(RADIAL_ITEM_R); // sorot membesar
  });
});

describe('R96 radialmenu — itemCenter (posisi tombol aksi mengelilingi titik tekan)', () => {
  it('4 aksi: Buka di ATAS, lalu searah jarum jam (kanan, bawah, kiri)', () => {
    const c = itemCenter(0, 4, 200, 300);
    expect(c.x).toBeCloseTo(200, 5);
    expect(c.y).toBeCloseTo(300 - RADIAL_R, 5);
    const r = itemCenter(1, 4, 200, 300);
    expect(r.x).toBeCloseTo(200 + RADIAL_R, 5);
    expect(r.y).toBeCloseTo(300, 5);
    const b = itemCenter(2, 4, 200, 300);
    expect(b.x).toBeCloseTo(200, 5);
    expect(b.y).toBeCloseTo(300 + RADIAL_R, 5);
    const l = itemCenter(3, 4, 200, 300);
    expect(l.x).toBeCloseTo(200 - RADIAL_R, 5);
    expect(l.y).toBeCloseTo(300, 5);
  });
  it('3 aksi pun tetap menyebar merata (item pertama selalu di atas)', () => {
    const a = itemCenter(0, 3, 0, 0);
    expect(a.x).toBeCloseTo(0, 10);
    expect(a.y).toBeCloseTo(-RADIAL_R, 10);
    const sudut = Math.PI * 2 / 3;
    const b = itemCenter(1, 3, 0, 0);
    expect(b.x).toBeCloseTo(RADIAL_R * Math.cos(-Math.PI / 2 + sudut), 5);
    expect(b.y).toBeCloseTo(RADIAL_R * Math.sin(-Math.PI / 2 + sudut), 5);
  });
  it('index melingkar (i = n sama dengan i = 0) dan n <= 0 tak meledak', () => {
    expect(itemCenter(4, 4, 10, 10).x).toBeCloseTo(itemCenter(0, 4, 10, 10).x, 10);
    expect(itemCenter(4, 4, 10, 10).y).toBeCloseTo(itemCenter(0, 4, 10, 10).y, 10);
    expect(itemCenter(-1, 4, 10, 10).x).toBeCloseTo(itemCenter(3, 4, 10, 10).x, 10);
    expect(itemCenter(-1, 4, 10, 10).y).toBeCloseTo(itemCenter(3, 4, 10, 10).y, 10);
    // n=0 dianggap 1 item: ditaruh di atas pusat (tak meledak, tak NaN)
    const satu = itemCenter(0, 0, 10, 10);
    expect(isFinite(satu.x)).toBe(true);
    expect(isFinite(satu.y)).toBe(true);
    expect(satu.x).toBeCloseTo(10, 10);
    expect(satu.y).toBeCloseTo(10 - RADIAL_R, 10);
  });
});

describe('R96 radialmenu — hitItemIndex (jari menyentuh tombol aksi?)', () => {
  it('tepat di pusat tombol aksi atas = index 0', () => {
    const c = itemCenter(0, 4, 200, 300);
    expect(hitItemIndex(c.x, c.y, 200, 300, 4)).toBe(0);
  });
  it('tepi tombol (kurang dari radius) tetap kena; sedikit di luar tidak', () => {
    const c = itemCenter(0, 4, 200, 300);
    expect(hitItemIndex(c.x + RADIAL_ITEM_R - 2, c.y, 200, 300, 4)).toBe(0);
    expect(hitItemIndex(c.x + RADIAL_ITEM_R + 4, c.y, 200, 300, 4)).toBe(-1);
  });
  it('di PUSAT lingkar (titik tekan) = -1 — bukan aksi apa pun', () => {
    expect(hitItemIndex(200, 300, 200, 300, 4)).toBe(-1);
  });
  it('di celah antar tombol = -1', () => {
    // antara atas dan kanan (sudut -45 derajat): jarak dari kedua pusat > radius
    const d = RADIAL_R * Math.SQRT1_2; // ~62px dari pusat ke arah diagonal
    expect(hitItemIndex(200 + d, 300 - d, 200, 300, 4)).toBe(-1);
  });
  it('semua 4 tombol bisa dikenai berdasar posisi jari', () => {
    for (let i = 0; i < 4; i++) {
      const c = itemCenter(i, 4, 500, 500);
      expect(hitItemIndex(c.x, c.y, 500, 500, 4)).toBe(i);
    }
  });
});

describe('R96 radialmenu — clampCenter (menu tak pernah keluar layar)', () => {
  it('tekan di tengah layar: pusat tak bergeser', () => {
    expect(clampCenter(200, 400, 400, 800)).toEqual({ x: 200, y: 400 });
  });
  it('tekan di pojok kiri-atas: digeser ke dalam agar semua tombol terlihat', () => {
    const c = clampCenter(0, 0, 400, 800);
    expect(c.x).toBeGreaterThan(0);
    expect(c.y).toBeGreaterThan(0);
    expect(c.x).toBeLessThanOrEqual(RADIAL_MARGIN + 1);
    expect(c.y).toBeLessThanOrEqual(RADIAL_MARGIN + 1);
  });
  it('tekan di pojok kanan-bawah layar kecil pun tetap masuk', () => {
    const c = clampCenter(390, 790, 400, 800);
    expect(c.x).toBeLessThanOrEqual(400);
    expect(c.y).toBeLessThanOrEqual(800);
    expect(c.x).toBeGreaterThan(0);
    expect(c.y).toBeGreaterThan(0);
    // semua tombol aksi berada di dalam viewport
    for (let i = 0; i < 4; i++) {
      const p = itemCenter(i, 4, c.x, c.y);
      expect(p.x).toBeGreaterThanOrEqual(0);
      expect(p.x).toBeLessThanOrEqual(400);
      expect(p.y).toBeGreaterThanOrEqual(0);
      expect(p.y).toBeLessThanOrEqual(800);
    }
  });
  it('layar sangat kecil: margin mengecil (menu tetap terpasang, tak negatif)', () => {
    const c = clampCenter(50, 50, 120, 120);
    expect(c.x).toBeGreaterThanOrEqual(0);
    expect(c.y).toBeGreaterThanOrEqual(0);
    expect(c.x).toBeLessThanOrEqual(120);
    expect(c.y).toBeLessThanOrEqual(120);
  });
});

describe('R96 radialmenu — ringPct (progres cincin 0..1)', () => {
  it('0 sebelum pratinjau muncul; mengisi proporsional; 1 tepat di 2 dtk', () => {
    expect(ringPct(0, PEEK_MS, HOLD_RING_MS)).toBe(0);
    expect(ringPct(PEEK_MS, PEEK_MS, HOLD_RING_MS)).toBe(0);
    const mid = (PEEK_MS + HOLD_RING_MS) / 2;
    expect(ringPct(mid, PEEK_MS, HOLD_RING_MS)).toBeCloseTo(0.5, 5);
    expect(ringPct(HOLD_RING_MS, PEEK_MS, HOLD_RING_MS)).toBe(1);
    expect(ringPct(HOLD_RING_MS + 999, PEEK_MS, HOLD_RING_MS)).toBe(1);
  });
  it('rentang degenerate (fullAt <= startAt) = langsung penuh, tak membagi nol', () => {
    expect(ringPct(50, 100, 100)).toBe(1);
    expect(ringPct(0, 0, 0)).toBe(1);
  });
});

// ======================= KEYBOARD — setelan tinggi & melayang =======================

describe('R96 kbd — parseKbdCfg (sanitasi konfigurasi papan)', () => {
  it('null/kosong: default MELAYANG (permintaan staf) + tinggi 30 persen', () => {
    const d = parseKbdCfg(null);
    expect(d.hPct).toBe(KBD_H_DEF);
    expect(d.float).toBe(true);
    expect(parseKbdCfg('')).toEqual(d);
  });
  it('JSON valid: nilai terbaca apa adanya', () => {
    const c = parseKbdCfg('{"hPct":24,"float":false,"x":40,"y":600}');
    expect(c).toEqual({ hPct: 24, float: false, x: 40, y: 600 });
  });
  it('tinggi diganjal ke rentang slider (18..44) — nilai liar tak lolos', () => {
    expect(parseKbdCfg('{"hPct":5,"float":true}').hPct).toBe(KBD_H_MIN);
    expect(parseKbdCfg('{"hPct":99,"float":true}').hPct).toBe(KBD_H_MAX);
    expect(parseKbdCfg('{"hPct":"tinggi","float":true}').hPct).toBe(KBD_H_DEF);
    expect(parseKbdCfg('{"hPct":31.6,"float":true}').hPct).toBe(32);
  });
  it('JSON rusak: kembali ke default, TIDAK melempar', () => {
    expect(parseKbdCfg('bukan json')).toEqual({ hPct: KBD_H_DEF, float: true });
    expect(parseKbdCfg('{"hPct":22,"float":')).toEqual({ hPct: KBD_H_DEF, float: true });
  });
  it('x/y non-angkatis dibuang; float hanya boolean', () => {
    const c = parseKbdCfg('{"hPct":22,"float":"ya","x":"kiri","y":null}');
    expect(c.float).toBe(true); // string bukan false -> dianggap true (default staf)
    expect(c.x).toBeUndefined();
    expect(c.y).toBeUndefined();
  });
});

describe('R96 kbd — loadKbdCfg / saveKbdCfg (penyimpanan per perangkat)', () => {
  it('roundtrip: simpan lalu baca kembali = sama (kunci sl.kbd)', () => {
    const mem = new Map<string, string>();
    const store = {
      getItem: (k: string) => (mem.has(k) ? mem.get(k)! : null),
      setItem: (k: string, v: string) => { mem.set(k, v); },
    };
    saveKbdCfg({ hPct: 38, float: false, x: 12, y: 340 }, store);
    expect(mem.get(KBD_CFG_KEY)).toBeTruthy();
    expect(JSON.parse(mem.get(KBD_CFG_KEY)!)).toEqual({ hPct: 38, float: false, x: 12, y: 340 });
    expect(loadKbdCfg(store)).toEqual({ hPct: 38, float: false, x: 12, y: 340 });
  });
  it('penyimpanan tanpa nilai / null -> default melayang 30 persen', () => {
    expect(loadKbdCfg({ getItem: () => null })).toEqual({ hPct: KBD_H_DEF, float: true });
    expect(loadKbdCfg({ getItem: () => 'zzz' })).toEqual({ hPct: KBD_H_DEF, float: true });
  });
  it('penyimpanan rusak (setItem melempar) tak fatal', () => {
    expect(() => saveKbdCfg({ hPct: 20, float: true }, { setItem: () => { throw new Error('penuh'); } })).not.toThrow();
  });
});

// ==================== KEYBOARD — netralkan sejak pointerdown (DOM palsu) ====================

describe('R96 kbd — netralkan di fase POINTERDOWN (kalahkan keyboard Android)', () => {
  it('listener pointerdown terpasang (capture) & ikut dilepas saat bongkar', () => {
    // dokumen palsu ringan — cukup pencatat listener
    const listener: Record<string, Array<{ fn: any; opt: any }>> = {};
    const body: any = { children: [], appendChild() { return null; }, removeChild() { return null; } };
    const doc: any = {
      body,
      defaultView: { matchMedia: () => ({ matches: true }), navigator: {} },
      addEventListener(t: string, fn: any, opt?: any) { (listener[t] ??= []).push({ fn, opt }); },
      removeEventListener(t: string, fn: any) { listener[t] = (listener[t] ?? []).filter((x) => x.fn !== fn); },
      createElement: () => ({ style: {}, dataset: {}, setAttribute() { return null; }, getAttribute: () => null, appendChild() { return null; }, addEventListener() { return null; } }),
      activeElement: null,
    };
    const lepas = installKbd(doc);
    expect(listener.pointerdown?.length).toBe(1);
    expect(listener.pointerdown[0].opt).toBe(true); // capture — lebih dulu dari focus
    lepas();
    expect(listener.pointerdown?.length ?? 0).toBe(0);
  });

  it('pointerdown pada kolom: inputmode=none terpasang SEBELUM fokus lahir + papan langsung tampil', () => {
    const buatEl = (tag: string, attrs: Record<string, any> = {}) => ({
      tagName: tag, nodeType: 1, attrs: { ...attrs }, dataset: {}, children: [],
      type: attrs.type, inputMode: attrs.inputmode ?? attrs.inputMode, autocapitalize: attrs.autocapitalize,
      value: '', selectionStart: null, selectionEnd: null, maxLength: -1,
      readOnly: !!attrs.readOnly, disabled: !!attrs.disabled, style: {},
      setAttribute(k: string, v: any) { this.attrs[k] = String(v); },
      getAttribute(k: string) { return k in this.attrs ? this.attrs[k] : null; },
      removeAttribute(k: string) { delete this.attrs[k]; },
      addEventListener() { return null; }, removeEventListener() { return null; },
      dispatchEvent() { return true; },
      appendChild(c: any) { this.children.push(c); return c; },
      removeChild(c: any) { this.children = this.children.filter((x: any) => x !== c); return c; },
      get firstChild() { return this.children[0] ?? null; },
      get parentNode() { return null; },
      closest() { return this; }, // pointerdown target = kolom itu sendiri
    });
    const inp: any = buatEl('input', { type: 'text', inputmode: 'text' });
    const boards: any[] = [];
    const body: any = {
      children: boards,
      appendChild(c: any) { boards.push(c); return c; },
      removeChild(c: any) { const i = boards.indexOf(c); if (i >= 0) boards.splice(i, 1); return c; },
    };
    const listener: Record<string, Array<{ fn: any; opt: any }>> = {};
    const doc: any = {
      body,
      defaultView: { matchMedia: () => ({ matches: true }), navigator: {} },
      addEventListener(t: string, fn: any, opt?: any) { (listener[t] ??= []).push({ fn, opt }); },
      removeEventListener(t: string, fn: any) { listener[t] = (listener[t] ?? []).filter((x) => x.fn !== fn); },
      createElement: (tag: string) => buatEl(tag),
      activeElement: null,
      setTimeout: (fn: any) => 0, clearTimeout: () => { return null; },
    };
    installKbd(doc);
    // sentuh kolom (pointerdown) — belum ada fokus sama sekali
    doc.panggil = (t: string, ev: any) => { for (const { fn } of [...(listener[t] ?? [])]) fn(ev); };
    doc.panggil('pointerdown', { target: inp, clientX: 10, clientY: 10 });
    // inputmode=none TERPASANG di fase tekan — keyboard Android tak pernah dipanggil
    expect(inp.attrs.inputmode).toBe('none');
    expect(inp.attrs['data-kbd-om']).toBe('text');
    // papan langsung dibuat & ditampilkan (tak menunggu fokus pointerup)
    expect(boards).toHaveLength(1);
    expect(boards[0].attrs.hidden).toBeUndefined();
  });
});
R96_TEST_EOF
  TEST_DIBUAT=1; echo "  -- [ok] BARU tests/r96-lapangan.test.ts"
fi
if [ "$SET_TODO" = "1" ]; then
  cat > "$LOGDIR/r96-bump.mjs" <<'R96_BUMP_EOF'
// Terapkan bump versi R96 pada settings.ts — REGEX (bukan byte-replacement),
// persis transformasi yang akan dipakai patcher di server, supaya hasil
// sandbox dan server setara secara semantik.
import { readFileSync, writeFileSync } from 'node:fs';

const F = process.argv[2] ?? 'src/lib/settings.ts';
let s = readFileSync(F, 'utf8');
if (/APP_VERSION = '2\.93';/.test(s)) {
  console.log('SKIP: sudah 2.93');
  process.exit(0);
}
const re = /APP_VERSION = '2\.92';/;
if (!re.test(s)) { console.error('FATAL: anchor versi 2.92 tidak ketemu'); process.exit(1); }
const NOTE = "APP_VERSION = '2.93'; // R96: \"KEYBOARD NYAMAN + MENU LINGKAR\" (usulan staf lapangan 2026-11-24): (A) SETELAN PAPAN KETIK — bilah pegangan di atas papan (TEKS & ANGKA/PIN sama): tombol roda gigi membuka panel pengaturan (slider tinggi 18-44 persen tinggi layar + mode Melayang: Ya/Tidak); saat melayang, papan bisa DISERET pegangannya ke mana saja; tersimpan per perangkat (localStorage sl.kbd). (B) MUNCUL SEKETIKA + KEYBOARD ANDROID DIMATIKAN TOTAL — kolom isian dinetralkan (inputmode=none) sejak POINTERDOWN, sebelum fokus lahir, sehingga keyboard OS tak pernah terpanggil; papan Ocami ditampilkan langsung di fase tekan (tak menunggu fokus pointerup); kolom autoFocus yang terlanjur membuka keyboard Android di-blur lalu difokuskan ulang (keyboard OS menutup) — tinggal SATU keyboard di aplikasi ini: papan Ocami. (C) MENU LINGKAR — tahan kartu foto/video: cincin progres mengisi ±2 detik di titik tekan, lalu menu lingkar Buka / Ubah nama / Bagikan / Salin ke papan muncul mengelilinginya; jari TIDAK perlu diangkat: geser ke tombol aksi lalu LEPAS di sana untuk menjalankan; lepas sebelum 2 detik = menu konteks biasa (klik-kanan); lepas di luar tombol = menu tertutup. BARU src/lib/radialmenu.ts (geometri murni) + tests/r96-lapangan.test.ts. Versi 2.92 -> 2.93. Tanpa perubahan D1/manifest/ikon/SW/scope — APK tak perlu dibangun ulang. //";
s = s.replace(re, NOTE);
writeFileSync(F, s);
console.log('OK: versi -> 2.93 (catatan R96)');
R96_BUMP_EOF
  if node "$LOGDIR/r96-bump.mjs" src/lib/settings.ts; then
    echo "  -- [ok] settings.ts :: 2.92 -> 2.93 (catatan R96)"
  else
    bad "settings.ts gagal dinaikkan versinya"; pulihkan; exit 1
  fi
fi
ok "[3] patch terpasang"

# ---------- [4] verifikasi pasca-tulis (md5 hasil == salinan teruji) ----------
VR=0
[ "$(md5of src/lib/kbd.ts)" = "$MD5_KBD_BARU" ]              || { bad "[4] md5 kbd.ts != salinan teruji"; VR=1; }
[ "$(md5of src/screens/GalleryScreen.tsx)" = "$MD5_GS_BARU" ] || { bad "[4] md5 GalleryScreen.tsx != salinan teruji"; VR=1; }
[ "$(md5of src/styles/app.css)" = "$MD5_CSS_BARU" ]          || { bad "[4] md5 app.css != salinan teruji"; VR=1; }
[ "$(md5of src/lib/radialmenu.ts)" = "$MD5_RADIAL_BARU" ]    || { bad "[4] md5 radialmenu.ts != salinan teruji"; VR=1; }
[ "$(md5of tests/r96-lapangan.test.ts)" = "$MD5_TEST_BARU" ] || { bad "[4] md5 tests/r96-lapangan.test.ts != salinan teruji"; VR=1; }
grep -qE "APP_VERSION = '2\.93';" src/lib/settings.ts        || { bad "[4] settings.ts belum 2.93"; VR=1; }
if [ "$VR" = "1" ]; then echo "[FATAL] verifikasi pasca-tulis gagal — heredoc tak identik (jangan terjadi)"; pulihkan; exit 1; fi
ok "[4] verifikasi md5 — semua berkas identik dgn salinan yang lulus 573 uji + tsc + build"

# ---------- [5] uji unit (SEMUA — gerbang yang menangkap r96 v1) ----------
echo "[5] uji vitest (semua) …"
if timeout 900 npm test >"$LOGDIR/tests.log" 2>&1; then
  ok "[5] vitest LULUS :: $(grep -oE 'Tests[[:space:]]+[0-9]+ passed[[:space:]]*\([0-9]+\)' "$LOGDIR/tests.log" | tail -1) — target: 573 passed (573)"
else
  tail -40 "$LOGDIR/tests.log"
  bad "[5] vitest gagal"
  pulihkan
  exit 1
fi

# ---------- [6] build ----------
echo "[6] build (npm run build = icons + tsc src + tsc worker + vite) …"
if npm run build >"$LOGDIR/build.log" 2>&1; then
  ok "[6] build OK :: $(ls dist/assets/main-*.js 2>/dev/null | head -1 | xargs -r basename)"
else
  tail -30 "$LOGDIR/build.log"
  bad "[6] build gagal"
  pulihkan
  exit 1
fi

# ---------- [7] deploy ----------
if [ "$R96_DRYRUN" = "1" ]; then
  echo "[7] DRY-RUN — deploy DILEWATI (R96_DRYRUN=1)"
else
  echo "[7] uji bundel (wrangler deploy --dry-run) lalu deploy …"
  if ! $W deploy --dry-run >"$LOGDIR/dryrun.log" 2>&1; then
    tail -20 "$LOGDIR/dryrun.log"; bad "[7] dry-run gagal"; pulihkan; exit 1
  fi
  if $W deploy >"$LOGDIR/deploy.log" 2>&1; then
    ok "[7] deploy OK"
    grep -E "Uploaded|Current Version ID" "$LOGDIR/deploy.log" | head -2 | sed 's/^/     /'
  else
    tail -20 "$LOGDIR/deploy.log"; bad "[7] deploy gagal — sumber sudah r96 di repo; kirim /tmp/r96/deploy.log (bisa diulang: npx wrangler deploy)"; exit 1
  fi
fi

# ---------- [8] asap live (verifikasi pasca-deploy; sadar chunk lazy) ----------
if [ "$R96_DRYRUN" = "1" ]; then
  echo "[8] DRY-RUN — asap live DILEWATI"
else
  echo "[8] asap live ($BASE) …"
  code() { curl -s -m 20 -o /dev/null -w '%{http_code}' "$1"; }
  cek_aset() { # <label> <url> <penanda...>
    local nm=$1 url=$2; shift 2
    local hdr=/tmp/r96-h.txt jis=/tmp/r96-b.js
    local st; st=$(curl -s -m 30 -D "$hdr" -o "$jis" -w '%{http_code}' "$url")
    if [ "$st" != "200" ]; then bad "asap $nm :: HTTP $st ($url)"; return 1; fi
    grep -qi 'immutable' "$hdr" || { bad "asap $nm :: tanpa cache-immutable"; return 1; }
    for pen in "$@"; do
      grep -qF -- "$pen" "$jis" || { bad "asap $nm :: penanda '$pen' tidak ada di bundel"; return 1; }
    done
    ok "asap $nm :: 200 + immutable + penanda ok"
  }
  ASR=0
  [ "$(code "$BASE/")" = "200" ] && ok "asap 1 beranda :: 200" || { bad "asap 1 beranda :: $(code "$BASE/")"; ASR=1; }
  MAINF=$(ls dist/assets/main-*.js 2>/dev/null | head -1 | xargs -r basename)
  [ -n "$MAINF" ] || MAINF=$(curl -s -m 20 "$BASE/" | grep -oE 'main-[^"?]+\.js' | head -1)
  if [ -n "$MAINF" ]; then
    cek_aset "2 main ($MAINF)" "$BASE/assets/$MAINF" "2.93" "sl.kbd" "kbdset" || ASR=1
  else bad "asap 2 main :: nama bundel utama tak terbaca"; ASR=1; fi
  GSF=$(ls dist/assets/GalleryScreen-*.js 2>/dev/null | head -1 | xargs -r basename)
  [ -n "$GSF" ] || GSF=$(curl -s -m 30 "$BASE/assets/$MAINF" | grep -oE 'GalleryScreen-[^"?]+\.js' | head -1)
  if [ -n "$GSF" ]; then
    cek_aset "3 GalleryScreen ($GSF)" "$BASE/assets/$GSF" "radialitem" "holdring" "Salin ke papan" || ASR=1
  else bad "asap 3 GalleryScreen :: nama chunk tak terbaca (pelajaran R89b: cek chunk lazy, bukan bundel utama)"; ASR=1; fi
  SWC=$(code "$BASE/sw.js")
  [ "$SWC" = "200" ] && ok "asap 4 sw.js :: 200 (R96 tak menyentuh SW — versi tetap)" || { bad "asap 4 sw.js :: $SWC"; ASR=1; }
  [ "$(code "$BASE/admin")" = "200" ] && ok "asap 5 /admin :: 200" || { bad "asap 5 /admin :: $(code "$BASE/admin")"; ASR=1; }
  S1=$(code "$BASE/api/live/signal")
  case "$S1" in 401|403) ok "asap 6 live/signal :: $S1 (auth aktif — normal)";; *) bad "asap 6 live/signal :: $S1"; ASR=1;; esac
  S2=$(curl -s -m 20 -o /dev/null -w '%{http_code}' -X POST "$BASE/api/uploads/reserve")
  case "$S2" in 401|403) ok "asap 7 uploads/reserve :: $S2 (auth aktif — normal)";; *) bad "asap 7 uploads/reserve :: $S2"; ASR=1;; esac
  MAN=$(curl -s -m 20 "$BASE/api/branding/manifest")
  echo "$MAN" | grep -q 'share_target' && ok "asap 8 manifest :: share_target R95 tetap ada" || { bad "asap 8 manifest :: tanpa share_target"; ASR=1; }
  if [ "$ASR" = "1" ]; then
    echo "  -- sebagian asap gagal. Bila aplikasi tetap terbuka normal, kemungkinan cuma"
    echo "     verifikasi; bila perlu kembali ke r95: bash /root/r96-revert.sh"
  else
    ok "[8] asap live 8/8 HIJAU"
  fi
fi

# ---------- [9] revert ----------
cat > /root/r96-revert.sh <<'R96_REV_EOF'
#!/usr/bin/env bash
set -u
cd /opt/fcam-rebuilt || { echo "repo tidak ada"; exit 1; }
B="__R96_BACKUP__"
restore() { if [ -f "$B/$1" ]; then cp -a "$B/$1" "$1" && echo "dipulihkan: $1"; else echo "[!] cadangan tidak ada: $B/$1 — $1 TIDAK dipulihkan!"; fi; }
restore 'src/lib/kbd.ts'
restore 'src/screens/GalleryScreen.tsx'
restore 'src/styles/app.css'
restore 'src/lib/settings.ts'
rm -f src/lib/radialmenu.ts tests/r96-lapangan.test.ts
echo "dihapus (baru): src/lib/radialmenu.ts tests/r96-lapangan.test.ts"
npm run build && ./node_modules/.bin/wrangler deploy
echo "revert r96 selesai — versi kembali:"
grep -oE "APP_VERSION = '[0-9.]+'" src/lib/settings.ts | head -1
R96_REV_EOF
sed -i "s|__R96_BACKUP__|$BACKUP|g" /root/r96-revert.sh
chmod +x /root/r96-revert.sh
ok "[9] revert siap :: /root/r96-revert.sh (backup: $BACKUP)"

# ---------- [10] laporan ----------
echo
echo "================= LAPORAN r96 v2 ================="
echo "[FITUR A] SETELAN PAPAN KETIK (tinggi + melayang)"
echo "   pakai : buka kolom isian apa pun (papan Ocami muncul) ->"
echo "           tekan ⚙ di bilah ATAS papan -> panel pengaturan:"
echo "           - slider TINGGI PAPAN 18-44% tinggi layar"
echo "           - tombol MELAYANG: Ya/Tidak (default: Ya — usulan staf)"
echo "           - saat melayang: SERET bilah atas papan untuk memindahkan"
echo "           berlaku utk papan TEKS dan papan ANGKA (PIN); tersimpan"
echo "           per perangkat; ✕ = tutup papan."
echo "[FITUR B] SATU KEYBOARD SAJA (keyboard Android mati total)"
echo "   - keyboard Android TIDAK PERNAH muncul lagi di aplikasi ini"
echo "     (kolom dinetralkan sejak jari menyentuh, sebelum fokus lahir)"
echo "   - papan Ocami tampil SEKETIKA saat jari menekan kolom (tak"
echo "     menunggu); bila ternyata seret-gulir, papan menutup sendiri"
echo "   - kolom autoFocus (dialog langsung fokus) tak lagi memunculkan"
echo "     2 keyboard — keyboard Android ditutup paksa lalu papan Ocami"
echo "[FITUR C] MENU LINGKAR (tahan 2 detik)"
echo "   pakai : tahan kartu foto/video di galeri:"
echo "           0,4 dtk  -> pratinjau cepat (seperti sebelumnya)"
echo "           0,4-2 dtk -> cincin progres mengisi di sekitar jari"
echo "           2 dtk    -> menu lingkar: Buka / Ubah nama / Bagikan /"
echo "                       Salin ke papan — TANPA MENGANGKAT JARI:"
echo "                       geser jari ke tombol lalu LEPAS di situ"
echo "           lepas < 2 dtk  -> menu konteks biasa (klik-kanan)"
echo "           lepas di luar tombol -> menu tertutup (tidak jadi apa-apa)"
echo "           geser jauh sebelum 2 dtk -> batal (dianggap menggulir)"
echo "   PC tetap: klik = buka, klik kanan = menu konteks."
echo "[CATATAN]"
echo "   - murni sisi klien: TANPA migrasi D1, TANPA ubah manifest/ikon/SW"
echo "     -> APK TIDAK perlu dibangun ulang"
echo "   - perangkat pengguna: tutup-buka aplikasi sekali (app shell"
echo "     menyegarkan otomatis, pola R70)"
echo "   - revert: bash /root/r96-revert.sh"
echo "   - backup: $BACKUP + scripts/patch-backups/*.r96"
echo "   - log   : $LOGDIR"
echo "=================================================="
echo "r96 v2 selesai — versi aplikasi sekarang: $(grep -oE "APP_VERSION = '[0-9.]+'" src/lib/settings.ts | head -1)"
