#!/usr/bin/env bash
# =====================================================================
#  r97 — TAHAN KARTU -> QUICK LOOK + AKSI CEPAT  ·  SIMPAN PARALEL  ·
#  ROBUST KEYBOARD  (klarifikasi staf 2026-11-24)
#  ---------------------------------------------------------------------
#  (A) PERILAKU TAHAN KARTU DIKOREKSI sesuai klarifikasi staf ("begini
#      behaviournya"): tahan kartu foto/video -> CINCIN PROGRES terlihat
#      & mengisi dari 1,0 dtk sampai 2,5 dtk di titik tekan; LEPAS
#      SEBELUM 2,5 dtk = menu konteks biasa (klik-kanan) di titik lepas;
#      TAHAN SAMPAI 2,5 dtk (cincin penuh) = QUICK LOOK TERBUKA —
#      pratinjau besar + tombol AKSI CEPAT yang sama dengan menu
#      klik-kanan (Buka / Ubah nama / Bagikan / Salin ke papan / Unduh)
#      — dan BERTAHAN walau jari diangkat (tutup: ketuk latar / ✕ / Esc),
#      ala menu tekan-lama iOS. Ketukan cepat tetap buka Detail. Ini
#      MENGGANTIKAN menu lingkar r96 (tidak pernah jalan).
#  (B) SIMPAN PARALEL: saklar per perangkat di Pengaturan (default MATI)
#      — bila aktif, setiap foto/video/suara BARU tetap tersimpan di
#      Ocami seperti biasa DAN berkas yang sama otomatis TERUNDUH ke
#      penyimpanan perangkat (folder Unduhan) seketika setelah disimpan —
#      untuk staf yang harus menyunting hasil di aplikasi pihak ketiga.
#  (C) ROBUST KEYBOARD: GBoard/keyboard Android yang masih lolos
#      ditutup paksa — pengamat atribut inputmode (React merender ulang
#      kolom -> dinetralkan ulang seketika) + PENJAGA visualViewport
#      (susut >120px saat kolom difokus = keyboard OS terbuka -> blur +
#      fokus ulang: keyboard OS tertutup, papan Ocami tetap). Setelan
#      tinggi + melayang papan (TEKS & PIN, r96) tetap terpasang.
#
#  STRATEGI (pelajaran kegagalan r96 v1): berkas TIDAK disunting
#  anchor-per-anchor — SEMUA berkas di bawah ditimpa UTUH dari salinan
#  sandbox yang SUDAH LULUS 570 uji vitest + tsc + build; md5 dasar
#  diperiksa dulu supaya yang ditimpa = persis kondisi server saat ini.
#  Orfan r96 (radialmenu.ts / r96-lapangan.test.ts) dibersihkan bila ada.
#
#  Aman: PRECHECK md5 SEBELUM menyentuh apa pun; gagal uji/build =
#  AUTO-RESTORE ke kondisi semula (belum ada yang dideploy).
#  Jalankan:  cd /opt/fcam-rebuilt && bash r97.sh
#  Uji saja (tanpa deploy):  R97_DRYRUN=1 bash r97.sh
# =====================================================================
set -u -o pipefail
cd /opt/fcam-rebuilt || { echo "FATAL: repo /opt/fcam-rebuilt tidak ada"; exit 1; }

TS=$(date +%Y%m%d-%H%M%S)
BASE=${BASE:-https://ocami.alfurqon.or.id}
BACKUP=/root/r97-backup-$TS
LOGDIR=/tmp/r97
W=./node_modules/.bin/wrangler
R97_DRYRUN=${R97_DRYRUN:-0}
mkdir -p "$BACKUP" "$LOGDIR" scripts/patch-backups

# md5 dasar (kondisi r95 live di server — kbd/GS/css terverifikasi dari
# output r96 v1; lainnya = salinan identik r93src/r95dev, r96 tak pernah
# menyentuhnya) + md5 hasil r97 (salinan sandbox yang lulus 570 uji).
MD5_SRC_LIB_KBD_ASAL=2278d290329709139fb53a2e6b44bab0
MD5_SRC_SCREENS_GALLERYSCREEN_ASAL=01464c3b0097116719d91a5cbe56a5ac
MD5_SRC_STYLES_APP_ASAL=6d2c09f2420e5fd2deb2a47304bf01a8
MD5_SRC_LIB_PHOTOS_ASAL=5079e63dca07d5441501c1dd5c38f0b7
MD5_SRC_SCREENS_SETTINGSSCREEN_ASAL=fd3addd010e372e2c6f975eeeca47c9a
MD5_SRC_LIB_QUICKLOOK_ASAL=e93f1d4177545e61bd188fb431856119
MD5_TESTS_QUICKLOOK_TEST_ASAL=61f18cc471f818191336d7063d691163

echo "========== r97 — QUICK LOOK TAHAN + SIMPAN PARALEL + ROBUST KEYBOARD — $(date '+%F %T') =========="
echo "  repo   : /opt/fcam-rebuilt"
echo "  base   : $BASE"
echo "  backup : $BACKUP"
echo "  mode   : $([ "$R97_DRYRUN" = "1" ] && echo 'DRY-RUN (tanpa deploy + tanpa asap live)' || echo 'PENUH (patch + uji + build + deploy + asap)')"

ok()  { echo "[OK] $*"; }
bad() { echo "[GAGAL] $*"; }
die() { echo "[FATAL] $*"; echo "r97-DIBATALKAN — belum ada yang diubah (precheck berjalan sebelum patch)"; exit 1; }
md5of() { md5sum "$1" 2>/dev/null | awk '{print $1}'; }

# ---------- AUTO-RESTORE (dipanggil bila uji/build gagal SETELAH patch) ----------
ADL_DIBUAT=0; TEST_DIBUAT=0
pulihkan() {
  echo
  echo "===== AUTO-RESTORE ke kondisi sebelum r97 (r95 / 2.92) ====="
  for f in 'src/lib/kbd.ts' 'src/screens/GalleryScreen.tsx' 'src/styles/app.css' 'src/lib/settings.ts' 'src/lib/photos.ts' 'src/screens/SettingsScreen.tsx' 'src/lib/quicklook.ts' 'tests/quicklook.test.ts'; do
    if [ -f "$BACKUP/$f" ]; then cp -a "$BACKUP/$f" "$f" && echo "  dipulihkan: $f"; else echo "  [!] cadangan tidak ada: $BACKUP/$f — $f TIDAK dipulihkan!"; fi
  done
  [ "$ADL_DIBUAT" = "1" ] && { rm -f src/lib/autodownload.ts && echo "  dihapus (baru): src/lib/autodownload.ts"; }
  [ "$TEST_DIBUAT" = "1" ] && { rm -f tests/r97-lapangan.test.ts && echo "  dihapus (baru): tests/r97-lapangan.test.ts"; }
  echo "  -- build ulang (dist dikembalikan ke r95)…"
  npm run build >"$LOGDIR/restore-build.log" 2>&1 && echo "  build ulang OK" || echo "  [PERINGATAN] build ulang gagal — kirim /tmp/r97/restore-build.log"
  echo "  versi sekarang: $(grep -oE "APP_VERSION = '[0-9.]+'" src/lib/settings.ts | head -1)"
}

# ---------- [0] preflight ----------
[ -x "$W" ] || die "wrangler tidak ada ($W) — jalankan dari /opt/fcam-rebuilt"
node -v >/dev/null 2>&1 || die "node tidak ada"
grep -q '"test"' package.json || die "skrip npm test tidak ada di package.json"
for f in src/lib/kbd.ts src/screens/GalleryScreen.tsx src/styles/app.css src/lib/settings.ts src/lib/photos.ts src/screens/SettingsScreen.tsx src/lib/quicklook.ts tests/quicklook.test.ts; do
  [ -f "$f" ] || die "berkas target tidak ada: $f"
done
ok "[0] preflight · node $(node -v) · wrangler ok · npm test ok · 8 berkas target ada"

# ---------- [1] cadangan (SEBELUM menyentuh apa pun; keep-first) ----------
for f in 'src/lib/kbd.ts' 'src/screens/GalleryScreen.tsx' 'src/styles/app.css' 'src/lib/settings.ts' 'src/lib/photos.ts' 'src/screens/SettingsScreen.tsx' 'src/lib/quicklook.ts' 'tests/quicklook.test.ts'; do
  mkdir -p "$BACKUP/$(dirname "$f")"
  cp -a "$f" "$BACKUP/$f"
  cp -an "$f" "scripts/patch-backups/$(echo "$f" | tr '/' '_').r97" 2>/dev/null || cp -a "$f" "scripts/patch-backups/$(echo "$f" | tr '/' '_').r97"
done
ok "[1] cadangan siap :: $BACKUP + scripts/patch-backups/*.r97 (keep-first)"

# ---------- [1b] bersihkan orfan kegagalan r96 v1 (tak pernah terdeploy) ----------
ORFAN=0
if [ -f src/lib/radialmenu.ts ]; then rm -f src/lib/radialmenu.ts; ORFAN=1; echo "  orfan r96 dihapus: src/lib/radialmenu.ts (tak pernah terdeploy — GalleryScreen r95 tak memakainya)"; fi
if [ -f tests/r96-lapangan.test.ts ]; then rm -f tests/r96-lapangan.test.ts; ORFAN=1; echo "  orfan r96 dihapus: tests/r96-lapangan.test.ts (mengimpor kbd r96 yang tak ada di r95 — membelokkan vitest)"; fi
[ "$ORFAN" = "1" ] && ok "[1b] orfan r96 dibersihkan" || echo "[1b] tidak ada orfan r96 — bersih"

# ---------- [2] PRECHECK (nol modifikasi — gagal = berhenti bersih) ----------
PRE_FAIL=0
TODO_SRC_LIB_KBD=0
TODO_SRC_SCREENS_GALLERYSCREEN=0
TODO_SRC_STYLES_APP=0
TODO_SRC_LIB_PHOTOS=0
TODO_SRC_SCREENS_SETTINGSSCREEN=0
TODO_SRC_LIB_QUICKLOOK=0
TODO_TESTS_QUICKLOOK_TEST=0
TODO_SET=0

G=$(md5of src/lib/kbd.ts)
if [ "$G" = "c41bff4dff3f8d182e84474cf764b5d8" ]; then echo "  -- [skip] src/lib/kbd.ts sudah r97"
elif [ "$G" = "2278d290329709139fb53a2e6b44bab0" ]; then TODO_SRC_LIB_KBD=1; echo "  -- [ok] md5 src/lib/kbd.ts = dasar r95"
else echo "  -- [GAGAL] md5 src/lib/kbd.ts :: server=$G dasar=2278d290329709139fb53a2e6b44bab0 — berkas berbeda, JANGAN ditimpa"; PRE_FAIL=1; fi

G=$(md5of src/screens/GalleryScreen.tsx)
if [ "$G" = "e2b0f228adbdb2b148fb5438771d7521" ]; then echo "  -- [skip] src/screens/GalleryScreen.tsx sudah r97"
elif [ "$G" = "01464c3b0097116719d91a5cbe56a5ac" ]; then TODO_SRC_SCREENS_GALLERYSCREEN=1; echo "  -- [ok] md5 src/screens/GalleryScreen.tsx = dasar r95"
else echo "  -- [GAGAL] md5 src/screens/GalleryScreen.tsx :: server=$G dasar=01464c3b0097116719d91a5cbe56a5ac — berkas berbeda, JANGAN ditimpa"; PRE_FAIL=1; fi

G=$(md5of src/styles/app.css)
if [ "$G" = "e0775b27f8ec323e3bd7390591fd9722" ]; then echo "  -- [skip] src/styles/app.css sudah r97"
elif [ "$G" = "6d2c09f2420e5fd2deb2a47304bf01a8" ]; then TODO_SRC_STYLES_APP=1; echo "  -- [ok] md5 src/styles/app.css = dasar r95"
else echo "  -- [GAGAL] md5 src/styles/app.css :: server=$G dasar=6d2c09f2420e5fd2deb2a47304bf01a8 — berkas berbeda, JANGAN ditimpa"; PRE_FAIL=1; fi

G=$(md5of src/lib/photos.ts)
if [ "$G" = "851cf8fc212887b0862095b7f1f3d4d8" ]; then echo "  -- [skip] src/lib/photos.ts sudah r97"
elif [ "$G" = "5079e63dca07d5441501c1dd5c38f0b7" ]; then TODO_SRC_LIB_PHOTOS=1; echo "  -- [ok] md5 src/lib/photos.ts = dasar r95"
else echo "  -- [GAGAL] md5 src/lib/photos.ts :: server=$G dasar=5079e63dca07d5441501c1dd5c38f0b7 — berkas berbeda, JANGAN ditimpa"; PRE_FAIL=1; fi

G=$(md5of src/screens/SettingsScreen.tsx)
if [ "$G" = "dbdd83d9a28c0db62d14e79d1929fd7a" ]; then echo "  -- [skip] src/screens/SettingsScreen.tsx sudah r97"
elif [ "$G" = "fd3addd010e372e2c6f975eeeca47c9a" ]; then TODO_SRC_SCREENS_SETTINGSSCREEN=1; echo "  -- [ok] md5 src/screens/SettingsScreen.tsx = dasar r95"
else echo "  -- [GAGAL] md5 src/screens/SettingsScreen.tsx :: server=$G dasar=fd3addd010e372e2c6f975eeeca47c9a — berkas berbeda, JANGAN ditimpa"; PRE_FAIL=1; fi

G=$(md5of src/lib/quicklook.ts)
if [ "$G" = "3acbe49b2f16123dca6849eefa632cac" ]; then echo "  -- [skip] src/lib/quicklook.ts sudah r97"
elif [ "$G" = "e93f1d4177545e61bd188fb431856119" ]; then TODO_SRC_LIB_QUICKLOOK=1; echo "  -- [ok] md5 src/lib/quicklook.ts = dasar r95"
else echo "  -- [GAGAL] md5 src/lib/quicklook.ts :: server=$G dasar=e93f1d4177545e61bd188fb431856119 — berkas berbeda, JANGAN ditimpa"; PRE_FAIL=1; fi

G=$(md5of tests/quicklook.test.ts)
if [ "$G" = "cd5b1ba0f175910160deb5127430208f" ]; then echo "  -- [skip] tests/quicklook.test.ts sudah r97"
elif [ "$G" = "61f18cc471f818191336d7063d691163" ]; then TODO_TESTS_QUICKLOOK_TEST=1; echo "  -- [ok] md5 tests/quicklook.test.ts = dasar r95"
else echo "  -- [GAGAL] md5 tests/quicklook.test.ts :: server=$G dasar=61f18cc471f818191336d7063d691163 — berkas berbeda, JANGAN ditimpa"; PRE_FAIL=1; fi

if grep -qE "APP_VERSION = '2\.94';" src/lib/settings.ts 2>/dev/null; then
  echo "  -- [skip] settings.ts sudah 2.94"
elif grep -qE "APP_VERSION = '2\.92';" src/lib/settings.ts; then TODO_SET=1; echo "  -- [ok] settings.ts versi 2.92 (regex — tahan drift komentar)"
else echo "  -- [GAGAL] settings.ts bukan 2.92/2.94"; PRE_FAIL=1; fi

if [ "$PRE_FAIL" = "1" ]; then
  echo
  echo "PRECHECK GAGAL — tidak ada berkas yang diubah. Kirim blok ini ke asisten."
  exit 1
fi
ok "[2] precheck lolos — dasar r95 terverifikasi, siap dipatch"

# ---------- [3] patch (timpa utuh — salinan yang lulus 570 uji + tsc + build) ----------
echo "[3] patch …"
cat > src/lib/kbd.ts <<'R97_KBD_EOF'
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

// ============================ R97: ROBUST KEYBOARD ============================
// Kelanjutan lapangan 2026-11-24 ("masih ada beberapa kasus GBOARD atau
// keyboard android justru yang muncul") — TIGA lapis tambahan di atas R96:
//  (1) PENGAMAT ATRIBUT inputmode: React kadang merender ulang kolom dan
//      MENGEMBALIKAN inputmode asli (mis. inputmode="text") pada elemen yang
//      sudah dinetralkan — tanpa penjaga, fokus berikutnya memunculkan GBoard
//      lagi. Observer kini juga mengamati atribut -> elemen langsung
//      dinetralkan ulang di detik yang sama, sebelum sempat difokus.
//  (2) PENJAGA visualViewport: papan Ocami TIDAK pernah mengubah ukuran
//      viewport (position:fixed) — jadi penyusutan visualViewport > 120px
//      hampir pasti berarti keyboard OS (GBoard) terbuka. Bila itu terjadi
//      saat kolom isian difokus: blur -> fokus ulang (inputmode=none membuat
//      Chrome menutup keyboard OS; papan Ocami tetap/terbuka lagi). Maks 3
//      ulang per kejadian + garis dasar mengikuti kenyataan (anti osilasi,
//      aman saat rotasi).
//  (3) Setelan tinggi+melayang + netralkan-sejak-pointerdown dari R96 tetap.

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

  // --- R97: PENJAGA visualViewport — keyboard OS yang lolos sekejap pun ----
  // ditutup paksa. Papan Ocami tidak mengubah ukuran viewport, jadi susut
  // > 120px = keyboard OS terbuka; blur+fokus ulang menutupnya (inputmode=none).
  let vvTinggi = 0;
  let vvUlang = 0;
  const vv: any = view ? view.visualViewport : null;
  const vvWaspada = (): void => {
    try {
      const cur = typeof vv?.height === 'number' ? vv.height : 0;
      if (!cur) return;
      if (!vvTinggi || cur >= vvTinggi) { vvTinggi = cur; vvUlang = 0; return; } // membesar/sama: keyboard tertutup atau rotasi — garis dasar baru
      const susut = vvTinggi - cur;
      const el = doc.activeElement;
      if (susut > 120 && isTextEntryEl(el) && !el.disabled && !el.readOnly && !diDalamPapan(el) && vvUlang < 3) {
        vvUlang++;
        netralkan(el); // pasang inputmode=none (bila sempat terlepas)
        if (typeof el.blur === 'function') { try { el.blur(); } catch { /* */ } }
        if (typeof el.focus === 'function') { try { el.focus(); } catch { /* */ } }
      }
      vvTinggi = cur; // garis dasar mengikuti kenyataan — keyboard tertutup berarti resize naik lagi nanti
    } catch { /* lingkungan tanpa visualViewport */ }
  };
  if (vv && typeof vv.addEventListener === 'function') { try { vv.addEventListener('resize', vvWaspada); } catch { /* */ } }

  // --- pasang ---
  doc.addEventListener('focusin', onFocusIn, true);
  doc.addEventListener('focusout', onFocusOut, true);
  doc.addEventListener('pointerdown', onPointerDownEarly, true);
  sapu(doc.body || doc);

  // amati input baru yang dirender React (dialog/muncul belakangan)
  // R97: juga amati ATRIBUT inputmode — React yang merender ulang kolom bisa
  // mengembalikan inputmode asli; dinetralkan ulang SEKETIKA di detik itu
  // supaya fokus berikutnya tidak sempat memunculkan keyboard OS lagi.
  let pengamat: any = null;
  if (typeof MutationObserver !== 'undefined' && doc.body) {
    pengamat = new MutationObserver((daftar: any) => {
      for (const m of daftar ?? []) {
        if (m && m.type === 'attributes' && m.attributeName === 'inputmode' && m.target) {
          netralkan(m.target); // React mengembalikan inputmode -> netralkan ulang
          continue;
        }
        if (!m || m.type !== 'childList') continue;
        for (const n of m.addedNodes ?? []) if (n && n.nodeType === 1) sapu(n);
        if (aktif) {
          for (const n of m.removedNodes ?? []) {
            if (n && n.nodeType === 1 && typeof n.contains === 'function' && n.contains(aktif.el)) { sembunyi(); break; }
          }
        }
      }
    });
    pengamat.observe(doc.body, { childList: true, subtree: true, attributes: true, attributeFilter: ['inputmode'] });
  }

  return () => {
    doc.removeEventListener('focusin', onFocusIn, true);
    doc.removeEventListener('focusout', onFocusOut, true);
    doc.removeEventListener('pointerdown', onPointerDownEarly, true);
    if (vv && typeof vv.removeEventListener === 'function') { try { vv.removeEventListener('resize', vvWaspada); } catch { /* */ } }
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
R97_KBD_EOF

cat > src/screens/GalleryScreen.tsx <<'R97_GS_EOF'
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
import { PEEK_DRIFT_PX, PEEK_MS, PEEK_MOVE_PX, PEEK_QUICK_MS, PEEK_RING_MS, peekAllowed, ringPct } from '../lib/quicklook'; // R59/R93/R97: fase menahan kartu (angka & keputusan di lib/quicklook.ts)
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

function Cell({ p, onOpen, syncTick, selMode, selected, active, onToggle, onCtx, ocr, twin, onQuick, onPeekMenu, onRingShow, onRingCancel }: {
  p: PhotoRec; onOpen: () => void; syncTick: number | null;
  selMode: boolean; selected: boolean; active?: boolean; onToggle: () => void; onCtx: (p: PhotoRec, x: number, y: number) => void; ocr?: boolean; twin?: string[];
  onQuick?: (p: PhotoRec, x: number, y: number) => void; onPeekMenu?: (p: PhotoRec, x: number, y: number) => void; // R97: Quick Look terbuka (tahan 2,5 dtk) / menu konteks di titik lepas (tak diteruskan saat mode seret aktif)
  onRingShow?: (p: PhotoRec, x: number, y: number, t0: number) => void; // R97: cincin progres mulai terlihat & mengisi (1 dtk)
  onRingCancel?: () => void; // R97: batal cincin (geser jauh / kartu lepas saat virtualisasi)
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
  // R59/R93/R97: menahan kartu — fase & angka ada di lib/quicklook.ts. Klarifikasi
  // staf 2026-11-24 ("begini behaviournya"): 0-0,4 dtk = ketukan biasa (buka
  // Detail); 0,4-1 dtk = menahan, belum ada visual; 1-2,5 dtk = CINCIN PROGRES
  // mengisi di titik tekan; LEPAS SEBELUM 2,5 dtk = menu konteks biasa
  // (klik-kanan) di titik lepas; TAHAN SAMPAI 2,5 dtk (cincin penuh) = QUICK
  // LOOK TERBUKA — pratinjau besar + aksi cepat yang sama dengan menu
  // klik-kanan — dan BERTAHAN walau jari diangkat (ditutup lewat ketuk latar /
  // tombol ✕ / Esc). Geser >12px sebelum 0,4 dtk = maksud menggulir (batal).
  // Mouse tak berubah: klik = buka Detail, klik kanan = menu. Mode seret
  // (dragOn) memakai tahan 320ms sendiri — induk tak meneruskan onQuick/onPeekMenu saat itu.
  const tHold = useRef<number | null>(null); // 0,4 dtk: bukan ketukan lagi (ketukan dibatalkan)
  const tRing = useRef<number | null>(null); // 1 dtk: cincin mulai tampil & mengisi
  const tQuick = useRef<number | null>(null); // 2,5 dtk: Quick Look terbuka
  const startPos = useRef<{ x: number; y: number } | null>(null);
  const pressT0 = useRef<number>(0);
  const longFired = useRef(false);
  const quickFired = useRef(false);
  const batalRing = useRef<() => void>(() => { /* diganti tiap render */ });
  batalRing.current = () => { onRingCancel?.(); };
  useEffect(() => () => {
    if (tHold.current != null) clearTimeout(tHold.current);
    if (tRing.current != null) clearTimeout(tRing.current);
    if (tQuick.current != null) clearTimeout(tQuick.current);
    onRingCancel?.(); // kartu lepas (virtualisasi) saat cincin hidup -> tutup
  }, []);
  const clearHold = () => {
    if (tHold.current != null) { clearTimeout(tHold.current); tHold.current = null; }
    if (tRing.current != null) { clearTimeout(tRing.current); tRing.current = null; }
    if (tQuick.current != null) { clearTimeout(tQuick.current); tQuick.current = null; }
  };
  // R60: kartu yang sedang terbuka di panel kanan — sorot + pastikan terlihat
  const ref = useRef<HTMLButtonElement | null>(null);
  useEffect(() => { if (active) ref.current?.scrollIntoView({ block: 'nearest', inline: 'nearest' }); }, [active]);
  return (
    <button ref={ref} className={`cell${aud ? ' audcell' : ''}${active ? ' dp-on' : ''}`} style={url ? { width: '100%', height: '100%', backgroundImage: `url(${url})` } : { width: '100%', height: '100%' }}
      onPointerDown={(e) => {
        longFired.current = false;
        quickFired.current = false;
        if (!onQuick || !onPeekMenu || !peekAllowed(p.kind, selMode, e.pointerType)) return;
        startPos.current = { x: e.clientX, y: e.clientY };
        pressT0.current = performance.now();
        clearHold();
        tHold.current = window.setTimeout(() => {
          tHold.current = null;
          longFired.current = true; // 0,4 dtk tercapai — ini TAHANAN, bukan ketukan
          try { navigator.vibrate?.(12); } catch { /* iPhone tak punya getar — diam saja */ }
        }, PEEK_MS);
        tRing.current = window.setTimeout(() => {
          tRing.current = null;
          const sp = startPos.current;
          onRingShow?.(p, sp?.x ?? 0, sp?.y ?? 0, pressT0.current); // R97: cincin mulai terlihat & mengisi (1 -> 2,5 dtk)
        }, PEEK_RING_MS);
        tQuick.current = window.setTimeout(() => {
          tQuick.current = null;
          quickFired.current = true;
          const sp = startPos.current;
          onRingCancel?.(); // cincin penuh — digantikan Quick Look
          onQuick?.(p, sp?.x ?? 0, sp?.y ?? 0); // R97: Quick Look + aksi cepat TERBUKA — BERTAHAN walau jari diangkat
          try { navigator.vibrate?.(20); } catch { /* */ }
        }, PEEK_QUICK_MS);
      }}
      onPointerMove={(e) => {
        if (quickFired.current) return; // R97: Quick Look sudah terbuka & bertahan — geser jari diabaikan
        if (tHold.current == null || !startPos.current) {
          // menahan (0,4-1 dtk belum ada visual / cincin tampil): geser jauh = batal tahanan + cincin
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
        if (quickFired.current) { // R97: ≥2,5 dtk — Quick Look sudah terbuka & BERTAHAN; lepas jari TIDAK menutupnya
          longFired.current = true; // klik sisa tahan-lama: telan
          clearHold();
          return;
        }
        if (longFired.current) { // R97: lepas 0,4-2,5 dtk -> menu konteks biasa (klik-kanan) di titik lepas; geser jauh (gulir) = batal
          const sp = startPos.current;
          const dx = e.clientX - (sp?.x ?? e.clientX), dy = e.clientY - (sp?.y ?? e.clientY);
          clearHold();
          batalRing.current();
          if (sp && dx * dx + dy * dy <= PEEK_DRIFT_PX * PEEK_DRIFT_PX && onPeekMenu) onPeekMenu(p, e.clientX, e.clientY);
          return; // longFired tetap true -> onClick menelannya
        }
        clearHold();
        batalRing.current(); // ketukan biasa — cincin tak boleh tertinggal
      }}
      onPointerCancel={() => { clearHold(); batalRing.current(); }}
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

/** R97: CINCIN PROGRES tahan — lingkaran kecil mengelilingi titik tekan,
 *  TERLIHAT sejak 1 dtk dan mengisi sampai penuh tepat di 2,5 dtk
 *  (PEEK_RING_MS -> PEEK_QUICK_MS). Mengisi via requestAnimationFrame; saat
 *  penuh, timer Cell (onQuick) membuka Quick Look — cincin hanya
 *  visualisasi, sumber kebenaran waktunya timer. */
function HoldRing({ x, y, t0 }: { x: number; y: number; t0: number }) {
  const [pct, setPct] = useState(0);
  useEffect(() => {
    let raf = 0;
    let hidup = true;
    const tick = () => {
      if (!hidup) return;
      setPct(ringPct(performance.now() - t0));
      if (performance.now() - t0 < PEEK_QUICK_MS) raf = requestAnimationFrame(tick);
    };
    raf = requestAnimationFrame(tick);
    return () => { hidup = false; cancelAnimationFrame(raf); };
  }, [t0]);
  const R = 22; // radius cincin (svg 56×56)
  const C = 2 * Math.PI * R;
  return (
    <div className="holdring" style={{ left: x, top: y }} aria-hidden="true">
      <svg width="56" height="56" viewBox="0 0 56 56">
        <circle className="hr-bg" cx="28" cy="28" r={R} />
        <circle className="hr-fg" cx="28" cy="28" r={R}
          strokeDasharray={C} strokeDashoffset={C * (1 - pct)} />
      </svg>
    </div>
  );
}

/** Satu aksi cepat di Quick Look R97 — murni data (label + ikon + aksi):
 *  aksi yang sama dengan menu klik-kanan (klarifikasi staf 2026-11-24:
 *  "included with fast action that regular right click pop up menu offers"). */
interface QlAct { label: string; icon: React.ReactNode; run: () => void }

/** R59/R93/R97: Quick Look ala iOS/Finder — TERBUKA lewat TAHANAN 2,5 dtk
 *  (cincin progres penuh) dan BERTAHAN walau jari sudah diangkat; ditutup
 *  lewat ketuk latar / tombol ✕ / Esc. Kartu di sisi BERLAWANAN titik tekan
 *  + deret AKSI CEPAT yang sama dengan menu klik-kanan (Buka / Ubah nama /
 *  Bagikan / Salin ke papan / Unduh). Foto: mini dulu lalu ASLI otomatis
 *  dimuat (blobForExport — cache sesi) supaya tajam. Video: poster mini
 *  lalu diputar langsung (senyap, streaming bila hanya ada di cloud;
 *  berkas lokal bila ada). */
function QuickLook({ p, px, py, acts, onClose }: { p: PhotoRec; px: number; py: number; acts: QlAct[]; onClose: () => void }) {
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
    const key = (e: KeyboardEvent) => { if (e.key === 'Escape') onClose(); }; // R97: Esc menutup
    window.addEventListener('keydown', key);
    return () => { window.removeEventListener('keydown', key); };
  }, [onClose]);
  // tampil di sisi berlawanan titik tekan: tekan di paruh atas -> kartu di bawah
  const below = py > 0 && py < (typeof window !== 'undefined' ? window.innerHeight * 0.5 : 1e9);
  const nama = photoNames(p).join(', ') || p.filename || 'Draft belum diberi nama';
  return (
    <>
      {/* R97: latar penutup — kartu BERTAHAN walau jari diangkat; ketuk latar = tutup */}
      <div className="qlkbg" onPointerDown={(e) => { e.stopPropagation(); onClose(); }} aria-hidden="true" />
      <div className={`qlk${below ? ' bawah' : ''}`} role="dialog" aria-label="Pratinjau cepat media">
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
        {/* R97: aksi cepat ala menu klik-kanan — ketuk = tutup pratinjau lalu jalankan */}
        <div className="qlk-acts" role="toolbar" aria-label="Aksi cepat">
          {acts.map((a) => (
            <button key={a.label} type="button" className="qlk-act" onClick={() => { onClose(); a.run(); }}>
              {a.icon}<b>{a.label}</b>
            </button>
          ))}
        </div>
        <button type="button" className="qlk-x" aria-label="Tutup pratinjau cepat" onClick={onClose}><X size={18} aria-hidden="true" /></button>
      </div>
    </>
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
  const [peek, setPeek] = useState<{ p: PhotoRec; x: number; y: number } | null>(null); // R97: Quick Look TERBUKA oleh tahanan 2,5 dtk — BERTAHAN sampai ditutup (posisi tekan disimpan)
  const [ring, setRing] = useState<{ p: PhotoRec; x: number; y: number; t0: number } | null>(null); // R97: cincin progres menahan (1-2,5 dtk, mengisi di titik tekan)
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

  // ---- R97: AKSI CEPAT di Quick Look (tahan 2,5 dtk) — aksi yang sama
  // dengan menu klik-kanan (klarifikasi staf 2026-11-24: "included with
  // fast action that regular right click pop up menu offers"): Buka, Ubah
  // nama/project, Bagikan, Salin ke papan, Unduh. Ketuk aksi = tutup
  // pratinjau lalu jalankan.
  const qlActs = (p: PhotoRec): QlAct[] => [
    { label: 'Buka', icon: <Eye size={20} aria-hidden="true" />, run: () => openDetail(p.id) },
    { label: p.state === 'needs_review' ? 'Beri nama…' : 'Ubah nama', icon: <Pencil size={20} aria-hidden="true" />, run: () => go('review', p.id) },
    { label: 'Bagikan', icon: <Share2 size={20} aria-hidden="true" />, run: () => { void sharePhoto(p).then(shareToast); } },
    { label: 'Salin ke papan', icon: <Copy size={20} aria-hidden="true" />, run: () => { if (p.state !== 'synced') { toast('Item belum tersinkron (Cloud) — tidak bisa disalin.', 'info', 4000); return; } setClip([p.id]); toast('1 item tersalin ke papan — buka folder tujuan lalu tekan Tempel', 'ok', 4500); } },
    { label: 'Unduh', icon: <Download size={20} aria-hidden="true" />, run: () => { void exportPhoto(p).then((ok) => toast(ok ? 'Diunduh' : 'Gagal mengekspor', ok ? 'ok' : 'err')); } },
  ];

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
                onQuick={dragOn ? undefined : (q, x, y) => setPeek({ p: q, x, y })} onPeekMenu={dragOn ? undefined : (q, x, y) => onCtx(q, x, y)}
                onRingShow={dragOn ? undefined : (q, x, y, t0) => setRing({ p: q, x, y, t0 })}
                onRingCancel={dragOn ? undefined : () => setRing(null)} /> {/* R97: lepas 0,4-2,5 dtk = menu konteks biasa di titik lepas; tahan 2,5 dtk = Quick Look + aksi cepat (bertahan) */}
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
      {/* R97: Quick Look terbuka oleh tahanan 2,5 dtk — BERTAHAN sampai ditutup
          (ketuk latar / ✕ / Esc); membawa aksi cepat ala menu klik-kanan */}
      {peek && <QuickLook p={peek.p} px={peek.x} py={peek.y} acts={qlActs(peek.p)} onClose={() => setPeek(null)} />}
      {/* R97: cincin progres menahan (1-2,5 dtk) di titik tekan */}
      {ring && <HoldRing x={ring.x} y={ring.y} t0={ring.t0} />}
      {dupOpen && dupHeld.length > 0 && <DupReview held={dupHeld} photos={photos} syncTick={syncTick} onClose={() => setDupOpen(false)} />}
    </div>
  );
}
R97_GS_EOF

cat > src/styles/app.css <<'R97_CSS_EOF'
* { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
html, body, #root { height: 100%; margin: 0; }
body { background: var(--bg); color: var(--text); font-family: var(--font); font-size: var(--fs-m); overscroll-behavior: none; font-variant-numeric: tabular-nums; }
button, input, select { font: inherit; color: inherit; }
button { cursor: pointer; border: 0; background: none; }
:focus-visible { outline: 2px solid var(--accent); outline-offset: 2px; }

.app { height: 100dvh; display: flex; flex-direction: column; padding-top: var(--safe-t); background: var(--bg); }
.screen { flex: 1; min-height: 0; display: flex; flex-direction: column; }
.scroll { flex: 1; min-height: 0; overflow-y: auto; padding: var(--sp-4); padding-bottom: calc(var(--sp-4) + var(--safe-b)); }

/* bar */
.bar { display: flex; align-items: center; gap: var(--sp-2); min-height: 52px; padding: 0 var(--sp-3); background: var(--surface); border-bottom: 1px solid var(--line); z-index: var(--z-bar); }
.bar h1 { flex: 1; margin: 0; font-size: var(--fs-m); font-weight: 700; letter-spacing: .02em; }
.brand { font-weight: 800; letter-spacing: .14em; font-size: var(--fs-s); display: flex; align-items: center; gap: 8px; }
.brand i { width: 10px; height: 10px; border-radius: 50%; background: var(--accent); display: inline-block; }
.icon-btn { width: calc(44px * var(--ui-k)); height: calc(44px * var(--ui-k)); display: grid; place-items: center; border-radius: var(--r-m); color: var(--text); position: relative; }
.icon-btn:active { background: var(--line); }
.icon-btn.on { color: var(--accent); }
.chip { display: inline-flex; align-items: center; gap: 6px; min-height: calc(32px * var(--ui-k)); padding: 0 calc(10px * var(--ui-k)); border-radius: var(--r-s); border: 1px solid var(--line); font-size: var(--fs-xs); color: var(--text-2); background: var(--surface-2); max-width: 46vw; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.chip.sel { background: var(--accent-fill); color: var(--on-accent); border-color: transparent; font-weight: 700; }
.chip.ok { color: var(--ok); } .chip.warn { color: var(--warn); } .chip.err { color: var(--err); }
.spacer { flex: 1; }

/* tombol & form */
.btn { min-height: calc(38px * var(--ui-k)); padding: 0 calc(11px * var(--ui-k)); border-radius: var(--r-m); border: 1px solid var(--line); background: var(--surface); font-weight: 600; font-size: var(--fs-s); display: inline-flex; align-items: center; justify-content: center; gap: 6px; }
.btn.primary { background: var(--accent-fill); color: var(--on-accent); border-color: transparent; font-weight: 700; }
.btn.danger { color: var(--err); }
.btn:disabled { opacity: .45; cursor: not-allowed; }
.btn.block { width: 100%; }
.field { display: flex; flex-direction: column; gap: 6px; margin-bottom: var(--sp-4); }
.field label { font-size: var(--fs-xs); color: var(--text-2); text-transform: uppercase; letter-spacing: .08em; }
.input { height: var(--ctl-h); padding: 0 var(--sp-3); border-radius: var(--r-m); border: 1px solid var(--line); background: var(--surface-2); width: 100%; }
.input:focus { border-color: var(--accent); outline: none; box-shadow: 0 0 0 1px var(--accent); }
.input.big { height: calc(56px * var(--ui-k)); font-size: var(--fs-l); font-weight: 700; }
.hint { font-size: var(--fs-xs); color: var(--text-2); margin: 4px 0 0; }
.err-text { color: var(--err); font-size: var(--fs-s); margin: 6px 0; }
.muted { color: var(--text-2); } .dim { color: var(--text-3); }
.row { display: flex; align-items: center; gap: var(--sp-2); }
.row.wrap { flex-wrap: wrap; }
.panel { background: var(--surface); border: 1px solid var(--line); border-radius: var(--r-m); padding: var(--sp-4); margin-bottom: var(--sp-4); }
.kv { display: flex; justify-content: space-between; gap: 12px; padding: 10px 0; border-bottom: 1px solid var(--line); font-size: var(--fs-s); }
.kv:last-child { border: 0; } .kv b { font-weight: 600; text-align: right; }
.seg { display: flex; border: 1px solid var(--line); border-radius: var(--r-m); overflow: hidden; }
.seg button { flex: 1; min-height: calc(36px * var(--ui-k)); background: var(--surface-2); color: var(--text-2); font-weight: 600; font-size: var(--fs-s); }
.seg button.sel { background: var(--accent-fill); color: var(--on-accent); font-weight: 700; }
.tabs { display: flex; gap: 2px; padding: 0 var(--sp-2); background: var(--surface); border-bottom: 1px solid var(--line); overflow-x: auto; }
.tabs button { min-height: calc(46px * var(--ui-k)); padding: 0 calc(14px * var(--ui-k)); color: var(--text-2); font-weight: 600; font-size: var(--fs-s); border-bottom: 3px solid transparent; white-space: nowrap; }
.tabs button.sel { color: var(--text); border-bottom-color: var(--accent); }
.list-item { display: flex; align-items: center; gap: 12px; min-height: calc(52px * var(--ui-k)); padding: 6px var(--sp-3); border-bottom: 1px solid var(--line); width: 100%; text-align: left; }
.list-item:active, .list-item.sel { background: var(--surface); }
.empty { text-align: center; color: var(--text-2); padding: 40px 16px; }

/* auth */
.auth { max-width: 420px; margin: 0 auto; width: 100%; padding: var(--sp-5) var(--sp-4); }
.auth .brand { font-size: var(--fs-l); margin-bottom: 4px; }
.pin { letter-spacing: .5em; text-align: center; font-size: var(--fs-l); }

/* kamera */
.cam { flex: 1; min-height: 0; display: flex; flex-direction: column; background: #000; }
.preview { position: relative; flex: 1; min-height: 0; overflow: hidden; background: #000; }
.preview video { width: 100%; height: 100%; object-fit: cover; display: block; }
.preview video.mirror { transform: scaleX(-1); }
.grid-ov { position: absolute; inset: 0; pointer-events: none; background:
  linear-gradient(to right, transparent calc(33.33% - .5px), rgba(255,255,255,.35) calc(33.33% - .5px) calc(33.33% + .5px), transparent calc(33.33% + .5px) calc(66.66% - .5px), rgba(255,255,255,.35) calc(66.66% - .5px) calc(66.66% + .5px), transparent calc(66.66% + .5px)),
  linear-gradient(to bottom, transparent calc(33.33% - .5px), rgba(255,255,255,.35) calc(33.33% - .5px) calc(33.33% + .5px), transparent calc(33.33% + .5px) calc(66.66% - .5px), rgba(255,255,255,.35) calc(66.66% - .5px) calc(66.66% + .5px), transparent calc(66.66% + .5px)); }
.flash { position: absolute; inset: 0; background: #fff; opacity: 0; pointer-events: none; }
.flash.go { animation: flash var(--t-med) ease-out; }
@keyframes flash { 0% { opacity: .7; } 100% { opacity: 0; } }
.cam-msg { position: absolute; inset: 0; display: grid; place-content: center; text-align: center; padding: 24px; gap: 12px; color: #fff; background: #0a0a0a; }
.cam-msg p { margin: 0; color: #A0A0A0; font-size: var(--fs-s); max-width: 320px; }
.controls { display: grid; grid-template-columns: 1fr auto 1fr; align-items: center; padding: calc(14px * var(--ui-k)) calc(20px * var(--ui-k)) calc(10px * var(--ui-k)); background: var(--surface-2); border-top: 1px solid var(--line); }
.controls .side { display: flex; align-items: center; gap: 4px; }
.controls .side.r { justify-content: flex-end; }
/* R48: rana & klaster kamera ikut skala tampilan — target sentuh lebih besar di skala Besar/XL */
.shutter { width: calc(80px * var(--ui-k)); height: calc(80px * var(--ui-k)); border-radius: 50%; border: calc(4px * var(--ui-k)) solid var(--accent); display: grid; place-items: center; background: transparent; transition: transform var(--t-fast); }
.shutter::after { content: ''; width: calc(58px * var(--ui-k)); height: calc(58px * var(--ui-k)); border-radius: 50%; background: var(--accent); transition: transform var(--t-fast); }
.shutter:active::after { transform: scale(.88); }
.shutter:disabled { opacity: .4; }
.thumb-btn { width: calc(48px * var(--ui-k)); height: calc(48px * var(--ui-k)); border-radius: var(--r-s); border: 1px solid var(--line); background: var(--surface) center/cover no-repeat; display: grid; place-items: center; color: var(--text-2); }
.infobar { display: flex; align-items: center; gap: 10px; min-height: calc(36px * var(--ui-k)); padding: 6px 14px calc(6px + var(--safe-b)); background: var(--surface-2); font-size: var(--fs-xs); color: var(--text-2); white-space: nowrap; overflow: hidden; }
.infobar b { color: var(--text); font-weight: 600; overflow: hidden; text-overflow: ellipsis; }
.draft-banner { position: absolute; left: 12px; right: 12px; top: 12px; }
.draft-banner button { width: 100%; min-height: calc(44px * var(--ui-k)); border-radius: var(--r-m); background: var(--accent-fill); color: var(--on-accent); font-weight: 700; padding: 0 12px; }

/* review */
.review-img { background: #000; height: 36dvh; min-height: 160px; display: grid; place-items: center; }
.review-img img { max-width: 100%; max-height: 100%; object-fit: contain; }
.suggest { margin-top: 6px; border: 1px solid var(--line); border-radius: var(--r-m); overflow: hidden; background: var(--surface-2); }
.suggest button { width: 100%; text-align: left; min-height: calc(46px * var(--ui-k)); padding: 0 12px; border-bottom: 1px solid var(--line); display: flex; justify-content: space-between; align-items: center; }
.suggest button:last-child { border: 0; }
.footer { display: flex; gap: var(--sp-2); padding: var(--sp-3); padding-bottom: calc(var(--sp-3) + var(--safe-b)); background: var(--surface); border-top: 1px solid var(--line); }
.footer .btn.primary { flex: 1; }

/* galeri */
.grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 2px; }
.cell { position: relative; aspect-ratio: 1; background: var(--surface) center/cover no-repeat; border: 0; padding: 0; }
.cell .st { position: absolute; right: 6px; bottom: 6px; font-size: calc(10px * var(--ui-k)); font-weight: 700; padding: 2px 5px; border-radius: 4px; background: rgba(0,0,0,.72); color: #fff; }
.cell .st.synced { color: var(--ok); } .cell .st.failed { color: var(--err); } .cell .st.pend { color: var(--warn); }
.modal { position: fixed; inset: 0; z-index: var(--z-modal); background: rgba(0,0,0,.6); display: flex; align-items: flex-end; }
.sheet { width: 100%; max-height: 92dvh; overflow-y: auto; background: var(--surface); border-radius: var(--r-m) var(--r-m) 0 0; padding: var(--sp-4); padding-bottom: calc(var(--sp-4) + var(--safe-b)); }
.sheet img { width: 100%; border-radius: var(--r-s); background: #000; }
.sheet h2 { font-size: var(--fs-m); word-break: break-all; }

/* meter & toast */
.meter { height: 8px; border-radius: 4px; background: var(--line); overflow: hidden; margin: 10px 0; }
.meter div { height: 100%; background: var(--accent); }
.toast-wrap { position: fixed; left: 0; right: 0; bottom: calc(16px + var(--safe-b)); display: flex; flex-direction: column; align-items: center; gap: 8px; z-index: 100; pointer-events: none; }
.toast { max-width: 90vw; padding: 10px 16px; border-radius: var(--r-m); background: var(--surface); color: var(--text); border: 1px solid var(--line); box-shadow: 0 4px 16px rgba(0,0,0,.4); font-size: var(--fs-s); }
.toast.ok { border-color: var(--ok); } .toast.err { border-color: var(--err); }

/* rilis 3: banner "foto berikutnya" (checklist) */
.next-banner { position: absolute; left: 12px; right: 12px; bottom: 12px; display: flex; align-items: center; gap: 8px; min-height: 46px; padding: 4px 6px 4px 14px; border-radius: var(--r-m); background: rgba(0,0,0,.78); color: #fff; font-size: var(--fs-s); border: 1px solid rgba(255,255,255,.18); }
.next-banner button { width: 38px; height: 38px; border-radius: var(--r-s); color: #fff; font-size: 18px; flex: none; }

/* rilis 4: progres unggah + baris kemampuan perangkat */
.upbar-wrap { position: absolute; top: 0; left: 0; right: 0; height: 3px; background: rgba(255,255,255,.16); z-index: 4; }
.upbar { height: 100%; background: var(--accent); transition: width .25s ease-out; }
.caprow { display: flex; justify-content: space-between; align-items: center; gap: 10px; padding: 9px 0; border-bottom: 1px solid var(--line); font-size: var(--fs-s); }
.caprow:last-child { border: 0; }
.caprow .chip { flex: none; }

/* rilis 5: project (pendahuluan) */
.ptype { border: 1px solid var(--line); border-radius: var(--r-m); overflow: hidden; }
.ptype button { display: block; width: 100%; text-align: left; padding: 12px 14px; min-height: 44px; border-bottom: 1px solid var(--line); background: var(--surface-2); }
.ptype button:last-child { border-bottom: 0; }
.ptype button.sel { background: var(--accent-fill); color: var(--on-accent); }
.ptype .d { display: block; font-size: var(--fs-xs); opacity: .75; margin-top: 2px; }

/* rilis 5b: baris chip project di galeri */
.chips-row { display: flex; gap: 6px; padding: 8px 12px; overflow-x: auto; border-bottom: 1px solid var(--line); background: var(--surface); }

/* rilis 5: project (pendahuluan) */
.ptype { border: 1px solid var(--line); border-radius: var(--r-m); overflow: hidden; }
.ptype button { display: block; width: 100%; text-align: left; padding: 12px 14px; min-height: calc(44px * var(--ui-k)); border-bottom: 1px solid var(--line); background: var(--surface-2); }
.ptype button:last-child { border-bottom: 0; }
.ptype button.sel { background: var(--accent-fill); color: var(--on-accent); }
.ptype .d { display: block; font-size: var(--fs-xs); opacity: .75; margin-top: 2px; }

/* rilis 6: galeri pro — pencarian, saringan, grid virtual */
.gsearch { display: flex; align-items: center; gap: 8px; padding: 8px 12px; background: var(--surface); border-bottom: 1px solid var(--line); color: var(--text-2); }
.gsearch .input { flex: 1; min-width: 0; }
.fbar { display: flex; align-items: center; gap: 8px; padding: 8px 12px; background: var(--surface); border-bottom: 1px solid var(--line); }
.fbar .btn { min-height: calc(40px * var(--ui-k)); padding: 0 calc(12px * var(--ui-k)); font-size: var(--fs-s); }
.fs-section { font-size: var(--fs-xs); color: var(--text-2); text-transform: uppercase; letter-spacing: .08em; margin: 14px 0 6px; }
.vgrid { flex: 1; min-height: 0; overflow-y: auto; -webkit-overflow-scrolling: touch; padding: 2px; }
.vgcell { position: absolute; }
.vgcell .cell { width: 100%; height: 100%; }

/* rilis 7: pilih banyak + aksi massal */
.selbar { border-top: 1px solid var(--line); background: var(--surface); padding: 8px 12px calc(8px + var(--safe-b)); }
.selbar .row { gap: 6px; }
.selcheck { position: absolute; top: 6px; left: 6px; width: 26px; height: 26px; border-radius: 50%; display: grid; place-items: center; font-size: 15px; font-weight: 700; border: 2px solid #fff; background: rgba(0,0,0,.55); color: #fff; }
.selcheck.on { background: var(--accent); border-color: var(--accent); }

/* ===== rilis 8: tampilan PC administratif (≥960px) + tabel galeri ===== */
.sidebar { display: none; }
@media (min-width: 960px) {
  .app { flex-direction: row; padding-top: 0; }
  .sidebar { display: flex; flex-direction: column; width: 224px; flex: none; background: var(--surface); border-right: 1px solid var(--line); padding: 14px 10px; }
  .sidebar .brand { padding: 0 12px; margin-bottom: 16px; }
  .sidebar nav { display: flex; flex-direction: column; gap: 4px; }
  .snav { display: flex; align-items: center; gap: 10px; min-height: 44px; padding: 0 12px; border-radius: var(--r-m); color: var(--text-2); font-weight: 600; }
  .snav:hover { background: var(--surface-2); }
  .snav.sel { background: var(--accent-fill); color: var(--on-accent); }
  .sfoot { margin-top: auto; padding: 12px 12px 4px; border-top: 1px solid var(--line); display: flex; flex-direction: column; gap: 2px; }
  .sfname { font-size: var(--fs-s); }
  .sfcode { letter-spacing: .08em; }
  .modal { align-items: center; justify-content: center; padding: 28px; }
  .sheet { width: auto; min-width: 320px; max-width: 780px; border-radius: var(--r-m); }
}

/* tabel galeri (mode Tabel) */
.tscroll { flex: 1; min-height: 0; overflow: auto; }
table.tbl { width: 100%; border-collapse: collapse; font-size: var(--fs-s); }
table.tbl th { position: sticky; top: 0; z-index: 2; background: var(--surface); color: var(--text-2); font-size: var(--fs-xs); text-transform: uppercase; letter-spacing: .05em; }
table.tbl th, table.tbl td { text-align: left; padding: 7px 10px; border-bottom: 1px solid var(--line); white-space: nowrap; }
table.tbl tbody tr { cursor: pointer; }
table.tbl tbody tr:hover { background: var(--surface-2); }
tr.trsel { background: var(--accent-fill); }
tr.trsel td { color: var(--on-accent); }
tr.trsel .tchip { color: var(--on-accent) !important; }
.tthumb img { width: 40px; height: 40px; object-fit: cover; border-radius: 6px; display: block; background: var(--surface-2); }
.tthumb-ph { display: block; width: 40px; height: 40px; border-radius: 6px; background: var(--surface-2); }
.tfile, .tnote { max-width: 200px; overflow: hidden; text-overflow: ellipsis; }
.twhen { color: var(--text-2); }
.tchip { font-size: var(--fs-xs); font-weight: 700; }
.tchip.synced { color: var(--ok); } .tchip.failed { color: var(--err); } .tchip.pend { color: var(--warn); }
input[type='checkbox'] { accent-color: var(--accent); width: 18px; height: 18px; }
.tmore { display: block; margin: 12px auto; }

/* ===== rilis 9: perekaman video ===== */
.modepill { position: absolute; top: 12px; left: 50%; transform: translateX(-50%); display: flex; background: rgba(0,0,0,.72); border: 1px solid rgba(255,255,255,.18); border-radius: 999px; overflow: hidden; z-index: 4; }
.modepill button { min-height: 34px; padding: 0 16px; color: #fff; font-size: var(--fs-xs); font-weight: 700; letter-spacing: .06em; }
.modepill button.sel { background: var(--accent); }
.preview .draft-banner { top: 62px; } /* turunkan agar tidak menabrak modepill */
.recpill { position: absolute; top: 12px; left: 50%; transform: translateX(-50%); display: flex; align-items: center; gap: 8px; min-height: 34px; padding: 0 14px; border-radius: 999px; background: rgba(0,0,0,.72); color: #fff; font-size: var(--fs-xs); font-weight: 700; z-index: 4; border: 1px solid rgba(255,255,255,.18); }
.recdot { width: 9px; height: 9px; border-radius: 50%; background: #e5484d; animation: recblink 1.1s infinite; }
@keyframes recblink { 50% { opacity: .25; } }
.shutter.vid::after { background: #e5484d; }
.shutter.rec { border-color: #e5484d; }
.shutter.rec::after { border-radius: 10px; background: #e5484d; transform: scale(.6); }
.vidmark { position: absolute; top: 6px; left: 6px; width: 22px; height: 22px; border-radius: 50%; background: rgba(0,0,0,.6); color: #fff; display: grid; place-items: center; font-size: 10px; }
.review-img video { max-width: 100%; max-height: 100%; }
.sheet video { width: 100%; max-height: 56dvh; background: #000; border-radius: var(--r-s); }
.tvid { color: var(--accent); }

/* ===== rilis 10: review kokoh + frame video ===== */
.rev-media { background: #000; overflow: hidden; border-radius: var(--r-m); }
.rev-media img, .rev-media video { display: block; width: 100%; height: auto; max-height: 38dvh; object-fit: contain; }
@media (max-height: 480px) { .rev-media img, .rev-media video { max-height: 96px; } } /* keyboard terbuka → pratinjau mengecil */
.field label { font-weight: 700; }
.suggest { max-height: 240px; overflow-y: auto; box-shadow: 0 10px 28px rgba(0,0,0,.5); }

/* ===== rilis 11: remote shutter + unduh semua ===== */
.remotepill { position: absolute; top: 12px; right: 12px; display: flex; align-items: center; gap: 7px; min-height: 32px; padding: 0 12px; border-radius: 999px; background: rgba(0,0,0,.72); color: #fff; font-size: var(--fs-xs); font-weight: 700; letter-spacing: .05em; z-index: 4; border: 1px solid rgba(255,255,255,.18); }
.livedot { width: 9px; height: 9px; border-radius: 50%; background: var(--ok); animation: recblink 1.4s infinite; }
.desktop-only { display: none !important; }
@media (min-width: 960px) {
  .desktop-only { display: inline-flex !important; }
  .remotebtn { position: absolute; right: 16px; bottom: 16px; z-index: 6; }
}

/* ===== rilis 13: animasi halus (murni GPU: transform & opacity) =====
   Semua durasi 120–300 ms agar alur kerja lapangan tetap cepat.
   Pengguna yang menyalakan "kurangi animasi" di HP otomatis tanpa animasi
   (aturan global prefers-reduced-motion di tokens.css). ===== */
@keyframes slScreenIn { from { opacity: 0; transform: translateY(8px); } }
@keyframes slFade { from { opacity: 0; } }
@keyframes slSheet { from { opacity: 0; transform: translateY(26px); } }
@keyframes slToast { from { opacity: 0; transform: translateY(10px) scale(.97); } }
@keyframes slCell { from { opacity: 0; transform: scale(.965); } }
@keyframes slDrop { from { opacity: 0; transform: translateY(-8px); } }
@keyframes slPop { 0% { opacity: 0; transform: scale(.8); } 70% { opacity: 1; transform: scale(1.05); } 100% { opacity: 1; transform: scale(1); } }

.scr-enter { animation: slScreenIn .22s cubic-bezier(.2, .8, .3, 1) both; }
.toast { animation: slToast .22s cubic-bezier(.2, .8, .3, 1); }
.modal { animation: slFade .15s ease-out; }
.sheet { animation: slSheet .28s cubic-bezier(.2, .9, .25, 1); }
@media (min-width: 960px) { .sheet { animation: slPop .24s cubic-bezier(.2, .8, .3, 1); } }
.suggest { animation: slSheet .18s ease-out; }
.vgcell { animation: slCell .16s ease-out; }
.draft-banner, .next-banner, .modepill, .recpill, .remotepill { animation: slDrop .24s ease-out; }
.chip.sel { animation: slPop .25s cubic-bezier(.2, .8, .3, 1); }
.cell { transition: transform .12s ease; }
.cell:active { transform: scale(.97); }
.btn, .chip, .icon-btn, .list-item, .seg button { transition: transform .12s ease, background-color .15s ease, color .15s ease, border-color .15s ease, filter .15s ease; }
.btn:active, .chip:active, .seg button:active { transform: scale(.96); }
.icon-btn:active { transform: scale(.92); }
.tabs button { transition: color .18s ease, border-color .18s ease; }
.meter div { transition: width .45s cubic-bezier(.2, .8, .3, 1); }
@media (hover: hover) {
  .btn:hover { filter: brightness(1.08); }
  .icon-btn:hover { background: var(--line); }
  .list-item:hover { background: var(--surface-2); }
}

/* Nama aplikasi panjang tetap rapi (tidak menabrak chip status) */
.bar .brand { max-width: 32vw; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.sidebar .brand { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.adm-head .brand { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }

/* ===== rilis 14: zoom & fokus sentuh ===== */
.preview { touch-action: none; } /* cubitan kita yang mengatur zoom, bukan browser */
.zoomchip { position: absolute; bottom: 12px; left: 50%; transform: translateX(-50%); min-height: 28px; padding: 0 12px; border-radius: 999px; background: rgba(0,0,0,.72); color: #fff; font-size: 12px; font-weight: 700; display: grid; place-items: center; z-index: 4; border: 1px solid rgba(255,255,255,.18); }
.focusring { position: absolute; width: 56px; height: 56px; border: 2px solid #fff; border-radius: 50%; pointer-events: none; animation: focuspop .8s ease-out forwards; z-index: 5; }
@keyframes focuspop { 0% { transform: scale(1.4); opacity: .95; } 70% { transform: scale(1); opacity: .9; } 100% { opacity: 0; } }

/* ===== rilis 15: keluhan lapangan ===== */
/* Tekan-lama: matikan seleksi teks & menu sentuh di seluruh aplikasi (kolom isian tetap normal) */
body { -webkit-user-select: none; user-select: none; -webkit-touch-callout: none; }
input, textarea, [contenteditable] { -webkit-user-select: text; user-select: text; }
button, .btn, .chip, .icon-btn, .tabs button, .seg button { touch-action: manipulation; }

/* Lanskap: kontrol menumpuk di dasar preview, bilah info disembunyikan */
@media (orientation: landscape) {
  .cam { position: relative; }
  .cam .controls {
    position: absolute; left: 0; right: 0; bottom: 0;
    background: linear-gradient(to top, rgba(0,0,0,.62), transparent);
    border-top: 0;
    padding: 10px 20px calc(10px + var(--safe-b));
  }
  .cam .infobar { display: none; }
}

/* Tombol "Frame" (muncul di atas rana saat merekam) */
.grabframe { min-height: 40px; padding: 0 16px; background: rgba(0,0,0,.6); color: #fff; border: 1px solid rgba(255,255,255,.28); font-size: 13px; font-weight: 700; border-radius: 999px; }

/* ===== rilis 16: impor manual + info sistem ===== */
.sysinfo { user-select: text; -webkit-user-select: text; } /* boleh disalin untuk laporan kendala */
.cmp-details { margin-top: 10px; }
.cmp-details summary { cursor: pointer; font-weight: 600; color: var(--text-2); min-height: calc(44px * var(--ui-k)); display: flex; align-items: center; }
.cmp-details .tbl { font-size: 12px; }

/* ===== Rilis 16b: kerapian mobile + menu klik kanan ===== */
.fbar { flex-wrap: wrap; row-gap: 8px; }
.fbar .btn { flex: 0 0 auto; white-space: nowrap; }
.sortbtn { max-width: 40vw; min-width: 0; overflow: hidden; }
.sortbtn .sortlbl { display: block; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.tabs { flex-wrap: nowrap; overflow-x: auto; scrollbar-width: none; }
.tabs::-webkit-scrollbar { display: none; }
.tabs button { flex: 0 0 auto; white-space: nowrap; }
.chips-row { flex-wrap: nowrap; overflow-x: auto; scrollbar-width: none; -webkit-overflow-scrolling: touch; }
.chips-row::-webkit-scrollbar { display: none; }
.chips-row .chip { flex: 0 0 auto; white-space: nowrap; }
.cell .st { max-width: calc(100% - 12px); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; text-shadow: 0 1px 2px rgba(0,0,0,.85); }
.selbar { padding-bottom: calc(10px + env(safe-area-inset-bottom, 0px)); }
.ctxmenu { position: fixed; z-index: 9999; min-width: 215px; padding: 6px; border-radius: 12px; background: var(--bg-2, #1d1e24); border: 1px solid rgba(255,255,255,.08); box-shadow: 0 10px 30px rgba(0,0,0,.5); }
.ctxitem { display: flex; align-items: center; gap: 10px; width: 100%; min-height: calc(42px * var(--ui-k)); padding: 8px 10px; border: 0; border-radius: 8px; background: transparent; color: var(--text-1, #ECEDEE); font: inherit; font-size: calc(14px * var(--ui-k)); text-align: left; cursor: pointer; }
.ctxitem:disabled { opacity: .45; cursor: default; }
.ctxitem:not(:disabled):hover { background: rgba(255,255,255,.08); }
.ctxitem.danger { color: #ff7a76; }
.ctxitem.danger:not(:disabled):hover { background: rgba(255,90,80,.12); }

/* ===== rilis 18: Mode PRO — panel, bingkai, pemantauan ===== */

/* Tombol PRO di pojok kiri atas pratinjau */
.prochip { position: absolute; top: 12px; left: 12px; display: inline-flex; align-items: center; gap: 6px; min-height: 32px; padding: 0 14px; border-radius: 999px; background: rgba(0,0,0,.72); color: #fff; font-size: 12px; font-weight: 800; letter-spacing: .08em; z-index: 4; border: 1px solid rgba(255,255,255,.18); animation: slDrop .24s ease-out; }

/* Histogram mini di bawah tombol PRO */
.histchip { position: absolute; top: 52px; left: 12px; width: 108px; height: 44px; border-radius: 8px; background: rgba(0,0,0,.6); border: 1px solid rgba(255,255,255,.18); z-index: 4; pointer-events: none; }
.preview.with-hist .draft-banner { top: 104px; } /* jangan menabrak histogram */

/* Gaya grid tambahan */
.grid-ov.golden { background:
  linear-gradient(to right, transparent calc(38.2% - .5px), rgba(255,215,120,.5) calc(38.2% - .5px) calc(38.2% + .5px), transparent calc(38.2% + .5px) calc(61.8% - .5px), rgba(255,215,120,.5) calc(61.8% - .5px) calc(61.8% + .5px), transparent calc(61.8% + .5px)),
  linear-gradient(to bottom, transparent calc(38.2% - .5px), rgba(255,215,120,.5) calc(38.2% - .5px) calc(38.2% + .5px), transparent calc(38.2% + .5px) calc(61.8% - .5px), rgba(255,215,120,.5) calc(61.8% - .5px) calc(61.8% + .5px), transparent calc(61.8% + .5px)); }
.grid-ov.center { background:
  linear-gradient(to right, transparent calc(50% - .5px), rgba(255,255,255,.45) calc(50% - .5px) calc(50% + .5px), transparent calc(50% + .5px)),
  linear-gradient(to bottom, transparent calc(50% - .5px), rgba(255,255,255,.45) calc(50% - .5px) calc(50% + .5px), transparent calc(50% + .5px)),
  radial-gradient(circle at 50% 50%, transparent 46px, rgba(255,255,255,.35) 46px 47.5px, transparent 48px); }

/* Waterpas */
.levelov { position: absolute; inset: 0; pointer-events: none; z-index: 3; }
.levelline { position: absolute; left: 0; right: 0; top: 50%; height: 0; border-top: 1.5px solid #4ade80; transition: border-color .2s ease, transform .12s ease-out; }
.lvlbadge { position: absolute; top: calc(50% + 14px); left: 50%; transform: translateX(-50%); font-size: 12px; font-weight: 800; color: #4ade80; text-shadow: 0 1px 3px rgba(0,0,0,.8); }
.lvlhint { position: absolute; top: calc(50% - 30px); left: 50%; transform: translateX(-50%); font-size: 11px; color: rgba(255,255,255,.85); background: rgba(0,0,0,.6); padding: 3px 10px; border-radius: 999px; white-space: nowrap; }

/* Bingkai rasio — pas-di-kontainer (portrait dibatasi lebar, landscape dibatasi tinggi) */
.aspectov { position: absolute; inset: 0; overflow: hidden; pointer-events: none; z-index: 3; display: grid; place-items: center; }
.aspectov .aframe { position: relative; max-width: 100%; max-height: 100%; border: 1.5px solid rgba(255,255,255,.92); box-shadow: 0 0 0 9999px rgba(0,0,0,.35); }
@media (orientation: portrait) {
  .aspectov .aframe { width: 100%; height: auto; }
}
@media (orientation: landscape) {
  .aspectov .aframe { height: 100%; width: auto; }
}
.aspectov .aframe.a43 { aspect-ratio: 4 / 3; }
.aspectov .aframe.a169 { aspect-ratio: 16 / 9; }
.aspectov .aframe.a11 { aspect-ratio: 1 / 1; }
.aspectov .aframe::before, .aspectov .aframe::after { content: ''; position: absolute; width: 14px; height: 14px; border: 2px solid rgba(255,255,255,.95); }
.aspectov .aframe::before { top: -2px; left: -2px; border-right: 0; border-bottom: 0; }
.aspectov .aframe::after { bottom: -2px; right: -2px; border-left: 0; border-top: 0; }

/* Focus peaking (kanvas resolusi rendah, tampil blok — ciri khas kamera pro) */
.peakov { position: absolute; inset: 0; width: 100%; height: 100%; pointer-events: none; z-index: 2; opacity: 0; image-rendering: pixelated; }
.peakov.on { opacity: 1; }

/* ===== R82-apk Tahap 9: gaya kamera One UI (bersih) ===== */
/* Mode FOTO/VIDEO jadi teks polos terang (terpilih) / redup — tanpa pil gelap */
.cam:not(.cam-land) .modepill { top: auto; bottom: 10px; background: transparent; border: none; }
.modepill { background: transparent; border: none; box-shadow: none; }
.modepill button { color: rgba(255,255,255,.55); background: none; text-shadow: 0 1px 6px rgba(0,0,0,.8); }
.modepill button.sel { color: #fff; background: none; text-shadow: 0 1px 6px rgba(0,0,0,.8); }
.preview .draft-banner { top: 12px; } /* modepill pindah bawah — banner kembali atas */
/* Rana putih ala kamera bawaan (ring + inti putih) */
.shutter { border-color: rgba(255,255,255,.92); }
.shutter::after { background: rgba(255,255,255,.95); }
.shutter.vid::after { background: #e5484d; }
.shutter.rec::after { border-radius: 10px; background: #e5484d; transform: scale(.6); }
/* Pil zoom cepat 1×/2× */
.zoompills { display: flex; gap: 10px; }
.zoompills button { min-width: 42px; min-height: 42px; padding: 0 10px; border-radius: 999px; background: rgba(0,0,0,.55); border: 1px solid rgba(255,255,255,.18); color: rgba(255,255,255,.85); font-size: 13px; font-weight: 800; }
.zoompills button.sel { background: rgba(255,255,255,.92); border-color: transparent; color: #111; }

/* Hitung mundur timer */
.cdov { position: absolute; inset: 0; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 10px; z-index: 6; pointer-events: none; background: rgba(0,0,0,.18); }
.cdnum { font-size: 96px; font-weight: 800; color: #fff; line-height: 1; text-shadow: 0 4px 24px rgba(0,0,0,.6); animation: slPop .5s cubic-bezier(.2,.8,.3,1); }
.cdhint { font-size: 13px; color: rgba(255,255,255,.9); background: rgba(0,0,0,.55); padding: 4px 12px; border-radius: 999px; }

/* Cip timer di atas rana */
.timerchip { display: inline-flex; align-items: center; gap: 5px; min-height: 26px; padding: 0 10px; border-radius: 999px; background: rgba(0,0,0,.6); color: #fff; font-size: 12px; font-weight: 700; border: 1px solid rgba(255,255,255,.25); cursor: pointer; }

/* Panel PRO */
.prosheet { max-width: 620px; }
.prohead { display: flex; align-items: center; justify-content: space-between; gap: 10px; margin-bottom: 6px; }
.prohead h2 { display: flex; align-items: center; gap: 8px; margin: 0; }
.prorow { padding: 7px 0; border-bottom: 1px solid var(--line); }
.prorow:last-of-type { border-bottom: 0; }
.prolabel { display: flex; align-items: center; gap: 8px; font-size: var(--fs-s); font-weight: 600; margin-bottom: 6px; }
.proctl { display: flex; align-items: center; gap: 10px; }
.proctl input[type='range'] { flex: 1; min-width: 0; accent-color: var(--accent); }
.prores { font-size: 11px; font-weight: 700; padding: 2px 8px; border-radius: 999px; border: 1px solid var(--line); color: var(--text-2); }
.prores.applied { color: var(--ok); border-color: var(--ok); }
.prores.rejected { color: var(--err); border-color: var(--err); }
.prores.unsupported { color: var(--warn); border-color: var(--warn); }

/* Slider di panel PRO */
input[type='range'] { accent-color: var(--accent); }
/* ===== R18b: Album berbagi + tag momen + filter lokasi ===== */
/* (Blok idempoten — hanya ditambahkan sekali oleh blok kirim-an R18b.) */

/* Baris album di modal kelola */
.albrow { padding: 12px 0; border-bottom: 1px solid var(--line); }
.albrow:last-of-type { border-bottom: 0; }
.albhead { display: flex; align-items: center; justify-content: space-between; gap: 8px; flex-wrap: wrap; }
.albhead b { word-break: break-word; }
.albmeta { font-size: var(--fs-s); color: var(--text-2); margin-top: 2px; }
.albbtns { margin-top: 8px; }
.albbtns .btn { min-height: 30px; padding: 4px 10px; font-size: var(--fs-s); }
.btn.sm { min-height: 30px; padding: 4px 10px; font-size: var(--fs-s); }

/* Kartu QR — wajib latar terang agar terbaca pemindai */
.albqrwrap { display: flex; justify-content: center; margin-top: 12px; }
.albqr { background: #fff; border-radius: 10px; box-shadow: 0 2px 12px rgba(0,0,0,.25); display: block; }
.albcode { margin-top: 8px; font-family: var(--mono, monospace); font-size: 12px; word-break: break-all; text-align: center; color: var(--text-2); user-select: all; padding: 8px; border: 1px dashed var(--line); border-radius: 8px; }
.alb-sheet { max-width: 560px; }

/* Chip tag momen video */
.momchips { display: flex; flex-wrap: wrap; gap: 6px; }
.momchip { display: inline-flex; align-items: center; border: 1px solid var(--line); border-radius: 999px; overflow: hidden; background: var(--bg-2, rgba(255,255,255,.06)); }
.momjump { border: 0; background: transparent; color: inherit; padding: 4px 10px; font-size: var(--fs-s); font-weight: 600; cursor: pointer; }
.momjump:active { opacity: .6; }
.momdel { border: 0; background: transparent; color: var(--text-2); padding: 4px 8px; font-size: 15px; line-height: 1; cursor: pointer; border-left: 1px solid var(--line); }
.momdel:hover { color: var(--err); }

/* ===== R19: Studio video + tema kamera ===== */
/* (Blok idempoten — hanya ditambahkan sekali oleh blok kirim-an R19.) */

/* --- Strip film (FrameStrip) --- */
.fstrip-head { display: flex; align-items: baseline; gap: 8px; margin-bottom: 6px; flex-wrap: wrap; }
.fstrip-head b { font-size: var(--fs-s); }
.fstrip-row { overflow-x: auto; padding-bottom: 6px; scrollbar-width: thin; }
.fstrip-inner { position: relative; display: flex; gap: 4px; width: max-content; }
.fsthumb { flex: none; width: 84px; border-radius: 8px; overflow: hidden; border: 2px solid var(--line); background: var(--surface-2); padding: 0; }
.fsthumb img { display: block; width: 100%; aspect-ratio: 16/10; object-fit: cover; background: #000; }
.fsthumb span { display: block; font-size: 10px; color: var(--text-2); padding: 2px 4px; text-align: center; font-variant-numeric: tabular-nums; }
.fsthumb.on { border-color: var(--accent); }
.fsthumb.on span { color: var(--accent); font-weight: 700; }
.fsph { position: absolute; top: 0; bottom: 18px; width: 2px; background: #e5484d; z-index: 2; pointer-events: none; box-shadow: 0 0 5px rgba(229,72,77,.9); }
.fsskel { flex: none; height: 74px; border-radius: 8px; background: linear-gradient(100deg, var(--surface-2) 40%, var(--surface) 50%, var(--surface-2) 60%); background-size: 200% 100%; animation: fssk 1.2s infinite; }
@keyframes fssk { to { background-position: -200% 0; } }
.fs-step { display: flex; align-items: center; gap: 6px; margin: 8px 0 10px; }
.fs-step .fscur { flex: 1; text-align: center; font-weight: 700; font-variant-numeric: tabular-nums; font-size: var(--fs-s); }
.fs-step button { min-height: 36px; min-width: 54px; padding: 0 10px; border: 1px solid var(--line); border-radius: var(--r-s); background: var(--surface-2); font-variant-numeric: tabular-nums; font-size: var(--fs-s); }
.fscur2 { min-width: 64px; text-align: center; font-weight: 700; font-variant-numeric: tabular-nums; border: 1px solid var(--line); border-radius: var(--r-s); padding: 7px 8px; background: var(--surface-2); font-size: var(--fs-s); }

/* --- Panel potong video --- */
.trimrow { display: flex; align-items: center; gap: 6px; margin-top: 8px; flex-wrap: wrap; }
.trimrow .trimlab { width: 52px; font-size: var(--fs-xs); color: var(--text-2); text-transform: uppercase; letter-spacing: .06em; }
.trimrow > button:not(.btn) { min-height: 36px; min-width: 48px; padding: 0 10px; border: 1px solid var(--line); border-radius: var(--r-s); background: var(--surface-2); font-variant-numeric: tabular-nums; font-size: var(--fs-s); }
.trimwarn { font-size: var(--fs-xs); color: var(--text-2); border-left: 3px solid var(--warn); padding: 4px 0 4px 10px; margin-top: 10px; }

/* --- Tema tampilan kamera (kosmetik; FOCAS = bawaan, tanpa override) --- */
/* Minimal: ala kamera iPhone — bilah mengapung gelap, rana putih. */
.cam[data-camtheme='minimal'] .controls { margin: 0 10px 10px; border-radius: 18px; background: rgba(12,12,12,.94); border: 1px solid rgba(255,255,255,.16); }
.cam[data-camtheme='minimal'] .infobar { background: rgba(12,12,12,.94); }
.cam[data-camtheme='minimal'] .shutter { border: 3px solid #fff; }
.cam[data-camtheme='minimal'] .shutter::after { background: #fff; }
.cam[data-camtheme='minimal'] .shutter.vid::after { background: #e5484d; }
.cam[data-camtheme='minimal'] .shutter.rec { border-color: #e5484d; }
.cam[data-camtheme='minimal'] .modepill { background: rgba(0,0,0,.5); border-color: rgba(255,255,255,.32); }
.cam[data-camtheme='minimal'] .modepill button { min-height: 30px; padding: 0 14px; font-weight: 600; }
/* DSLR: ala LCD kamera — huruf monospace amber di panel gelap. */
.cam[data-camtheme='dslr'] .modepill { border-radius: 6px; }
.cam[data-camtheme='dslr'] .modepill button { font-family: var(--mono, monospace); letter-spacing: .1em; }
.cam[data-camtheme='dslr'] .recpill { border-radius: 6px; font-family: var(--mono, monospace); }
.cam[data-camtheme='dslr'] .infobar { background: #101010; font-family: var(--mono, monospace); color: #ffb454; }
.cam[data-camtheme='dslr'] .infobar b { color: #ffd9a0; }
.cam[data-camtheme='dslr'] .controls { border-top: 2px solid #ffb454; }
.cam[data-camtheme='dslr'] .shutter { border: 5px solid #ffb454; }
/* Lumix: aksen biru camcorder klasik. */
.cam[data-camtheme='lumix'] { --accent: #4CC2FF; --accent-fill: #4CC2FF; --on-accent: #04263C; }
.cam[data-camtheme='lumix'] .controls { background: #10141A; border-top: 1px solid #24425C; }
.cam[data-camtheme='lumix'] .infobar { background: #10141A; }
.cam[data-camtheme='lumix'] .shutter::after { background: #4CC2FF; }
.cam[data-camtheme='lumix'] .brand i { background: #4CC2FF; }

/* ===== R20: Suara & audio ===== */
/* (Blok idempoten — hanya ditambahkan sekali oleh blok kirim-an R20.) */

/* Kartu audio di kisi galeri (tanpa thumbnail — permukaan kalem + tanda nada) */
.cell.audcell { background: linear-gradient(160deg, var(--surface-2), var(--surface)); }
.audmark { position: absolute; left: 50%; top: 50%; transform: translate(-50%, -50%); font-size: 26px; line-height: 1; color: var(--text-2); pointer-events: none; opacity: .92; }

/* Pemutar audio di modal Detail */
.daud { width: 100%; margin: 6px 0 2px; }

/* Pemutar audio di layar Beri nama */
.rev-media audio { width: 100%; }

/* Modal perekam audio */
.arec { display: flex; flex-direction: column; align-items: center; gap: 12px; margin-top: 12px; }
.arec-time { display: flex; align-items: center; gap: 10px; font-size: 34px; font-weight: 700; font-variant-numeric: tabular-nums; letter-spacing: .04em; }
.arec-dot { width: 12px; height: 12px; border-radius: 50%; background: #e5484d; animation: arecblink 1.1s infinite; }
@keyframes arecblink { 50% { opacity: .25; } }
.arec-btn { width: 78px; height: 78px; border-radius: 50%; border: 0; background: var(--accent); color: var(--on-accent); display: inline-flex; align-items: center; justify-content: center; cursor: pointer; transition: transform .08s; }
.arec-btn:active { transform: scale(.94); }
.arec-btn.stop { width: 64px; height: 64px; background: #e5484d; color: #fff; }
.arec-prev { width: 100%; }

/* ===== R22: folder galeri (mode Folder) ===== */
/* (Blok idempoten — hanya ditambahkan sekali oleh blok kirim-an R22.) */

/* Breadcrumb lokasi folder */
.fbrowse { padding: 8px 12px 0; }
.fcrumbs { display: flex; align-items: center; flex-wrap: wrap; gap: 2px; min-height: 34px; }
.fcrumbseg { display: inline-flex; align-items: center; gap: 2px; min-width: 0; }
.fcrumb { min-height: calc(30px * var(--ui-k)); padding: 0 8px; border-radius: var(--r-m); font-size: var(--fs-s); font-weight: 600; color: var(--text-2); max-width: 40vw; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.fcrumb:active { background: var(--line); }
.fcrumb.cur { color: var(--text); font-weight: 700; }
.fsep { color: var(--text-3); display: inline-flex; }

/* Kisi kartu folder — R57: kartu MENDATAR, minmax lebih lebar supaya nama
   + jumlah item muat satu baris di samping ikon. */
.fgrid { display: grid; grid-template-columns: repeat(auto-fill, minmax(196px, 1fr)); gap: 8px; margin-top: 8px; }
.fcard { border: 1px solid var(--line); border-radius: var(--r-m); background: var(--surface); display: flex; flex-direction: column; overflow: hidden; }
/* R57 (permintaan staf iPhone SE): nama & jumlah item di KANAN ikon folder,
   satu baris + elipsis (…) bila melebihi lebar kartu. */
.fcard-main { padding: 10px; display: flex; flex-direction: row; align-items: center; gap: 10px; min-height: 0; color: var(--text); text-align: left; }
.fcard-main:active { background: var(--surface-2); }
.ftxt { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px; }
.fname { font-weight: 700; font-size: var(--fs-s); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.fmeta { font-size: var(--fs-xs); color: var(--text-2); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.fbtns { display: flex; border-top: 1px solid var(--line); }
.fbtns .icon-btn { flex: 1; width: auto; height: 38px; border-radius: 0; }

/* Slider kepadatan kisi */
.fslider { display: flex; align-items: center; gap: 10px; }
.fslider input[type='range'] { flex: 1; accent-color: var(--accent); }
.fcolnum { min-width: 34px; text-align: center; font-variant-numeric: tabular-nums; }
/* ===== R23: salin/tempel fisik + tarik-lepas ===== */
/* (Blok idempoten — hanya ditambahkan sekali oleh blok kirim-an R23.) */

/* Pembungkus sel foto (titik tekan untuk menyeret — hanya aktif di mode Folder) */
.celldragwrap { width: 100%; height: 100%; }

/* Selama menyeret: foto di bawah jari tidak bisa diklik/di-hover */
body.r23-dragging { user-select: none; -webkit-user-select: none; }
body.r23-dragging .cell { pointer-events: none; }

/* Hantu seret yang mengikuti jari/kursor */
.r23-dragghost { position: fixed; left: 0; top: 0; z-index: 70; pointer-events: none; display: inline-flex; align-items: center; gap: 6px; padding: 7px 12px; border-radius: 999px; background: var(--accent); color: var(--on-accent); font-size: var(--fs-s); font-weight: 700; box-shadow: 0 8px 22px rgba(0,0,0,.35); opacity: .95; will-change: transform; }

/* Titik jatuh: kartu folder + remah jalur (breadcrumb) */
.drop-hint { outline: 2px dashed var(--accent); outline-offset: -2px; }
.drop-over { outline: 2px solid var(--accent); outline-offset: -2px; background: var(--surface-2); }
.fcrumb.drop-over { background: var(--accent); color: var(--on-accent); }

/* Chip papan salin melayang (kanan bawah) */
.r23-clipchip { position: fixed; right: 12px; bottom: calc(78px + var(--safe-b, 0px)); z-index: 40; display: flex; align-items: center; gap: 8px; padding: 8px 10px; border-radius: var(--r-m); background: var(--surface); border: 1px solid var(--line); box-shadow: 0 8px 24px rgba(0,0,0,.3); max-width: min(92vw, 340px); }
.r23-clipinfo { display: flex; flex-direction: column; min-width: 0; line-height: 1.25; }
.r23-clipinfo b { font-size: var(--fs-s); }
.r23-clipdest { font-size: var(--fs-xs); color: var(--text-2); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
/* ===== R24: potong latar (cutout AI di perangkat) ===== */
/* (Blok idempoten — hanya ditambahkan sekali oleh blok kirim-an R24 BLOK 2.) */

/* Chip pilihan model yang sedang tidak tersedia (cth. BiRefNet tanpa WebGPU) */
.chip:disabled { opacity: .45; cursor: not-allowed; }

/* ===== R29: overhau UI/UX seluler ===== */
/* (1) Baris atas galeri lebih ringkas di HP — foto tidak terdesak ke bawah.
      R48: tinggi tombol/chip sekarang mengikuti skala tampilan (var --ui-k). */
@media (max-width: 959.98px) {
  .chips-row { padding: 5px 10px; gap: 5px; }
  .chips-row .chip { min-height: calc(28px * var(--ui-k)); padding: 0 8px; font-size: 11.5px; gap: 4px; }
  .tabs button { min-height: calc(38px * var(--ui-k)); padding: 0 11px; font-size: var(--fs-xs); }
  .gsearch { padding: 6px 10px; }
  .fbar { padding: 5px 10px; }
  .fbar .btn { min-height: calc(38px * var(--ui-k)); padding: 0 10px; }
  .fgrid { grid-template-columns: repeat(auto-fill, minmax(168px, 1fr)); gap: 6px; }
  .fcard-main { padding: 8px; gap: 8px; }
  .empty { padding: 22px 12px; }
}

/* (2) Folder sebagai baris ringkas ala Explorer/Finder */
.frows { display: flex; flex-direction: column; margin-top: 6px; border-top: 1px solid var(--line); }
.frow { display: flex; align-items: center; border-bottom: 1px solid var(--line); }
.frow.drop-hint { outline: 2px dashed var(--accent); outline-offset: -2px; }
.frow.drop-over { outline: 2px solid var(--accent); outline-offset: -2px; background: var(--surface-2); }
.frow-main { flex: 1; min-width: 0; display: flex; align-items: center; gap: 8px; min-height: 44px; padding: 0 4px 0 2px; text-align: left; color: var(--text); }
.frow-main:active { background: var(--surface-2); }
.frow-name { font-weight: 600; font-size: var(--fs-s); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.frow-meta { font-size: var(--fs-xs); color: var(--text-2); white-space: nowrap; }
.frow-chev { color: var(--text-3); flex: none; }
.frow .icon-btn { width: 36px; height: 38px; flex: none; color: var(--text-2); }

/* (3) Dialog ringkas di tengah (pengganti alert/confirm browser + modal form kecil) */
.dlg-modal { align-items: center; justify-content: center; padding: 22px; }
.dlg-modal .sheet.dlg { width: auto; min-width: min(92vw, 330px); max-width: 430px; max-height: 84dvh; padding: 16px; border-radius: var(--r-m); }
@media (min-width: 960px) { .dlg-modal .sheet.dlg { animation: slPop .22s cubic-bezier(.2, .8, .3, 1); } }
.dlg .chip { min-height: 27px; padding: 0 8px; font-size: 11.5px; }
.dlg-card { width: min(92vw, 380px); background: var(--surface); border: 1px solid var(--line); border-radius: 16px; padding: 18px 16px 14px; box-shadow: 0 18px 50px rgba(0,0,0,.45); animation: slPop .2s cubic-bezier(.2, .8, .3, 1); }
.dlg-title { font-size: var(--fs-m); font-weight: 800; margin: 0 0 6px; }
.dlg-msg { font-size: var(--fs-s); color: var(--text-2); margin: 0 0 14px; white-space: pre-line; line-height: 1.5; }
.dlg-input { margin-bottom: 14px; }
.dlg-btns { display: flex; gap: 8px; }
.dlg-btns .btn { flex: 1; min-height: calc(42px * var(--ui-k)); }
.dlg-btns .btn.dlg-danger { background: #e5484d; color: #fff; border-color: transparent; font-weight: 700; }

/* (4) Navigasi bawah 4 tombol (HP/tablet) — PC tetap Sidebar. R48: Pengaturan
   pindah ke sheet Lainnya (menu jarang dipakai); tombol lebih tinggi & teks
   label lebih besar, semuanya ikut skala tampilan. */
.bnav { display: flex; align-items: stretch; min-height: calc(62px * var(--ui-k)); padding: 2px 4px calc(2px + var(--safe-b)); background: var(--surface); border-top: 1px solid var(--line); z-index: var(--z-bar); }
.bnav-item { flex: 1; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 2px; color: var(--text-2); font-size: calc(11.5px * var(--ui-k)); font-weight: 600; border-radius: var(--r-m); padding: 4px 0; }
.bnav-item .bnav-ic { display: grid; place-items: center; min-height: calc(26px * var(--ui-k)); }
.bnav-item.sel { color: var(--accent); }
.bnav-item:active { background: var(--line); }
@media (min-width: 960px) { .bnav { display: none; } }

/* Banner saran pasang-aplikasi (di atas navigasi bawah) */
.pwabanner { display: flex; align-items: center; gap: 10px; margin: 0 10px 6px; padding: 9px 12px; border-radius: var(--r-m); background: var(--surface-2); border: 1px solid var(--line); font-size: var(--fs-s); animation: slDrop .24s ease-out; }
.pwabanner .hint { margin: 0; }

/* (5) UI1: Lanskap HP — navigasi bawah TETAP tampil, tapi ramping & ikon-saja.
   Dulu: rail ikon 58px di sisi kiri (menu Lainnya jadi TAK TERJANGKAU —
   Pengaturan/Keluar/Periksa pembaruan hilang di lanskap — dan rail memakan
   lebar pratinjau). Kini: nav bawah setinggi ±46px penuh fungsi seperti di
   potret; label disembunyikan, item terpilih diberi garis aksen bawah ikon.
   Seluruh sisa tinggi layar tetap untuk konten. */
@media (orientation: landscape) and (max-width: 959.98px) {
  .app { flex-direction: column; padding-top: var(--safe-t); }
  .app .screen { min-width: 0; }
  .sidebar { display: none; }
  .bnav { display: flex; align-items: stretch; min-height: calc(46px * var(--ui-k)); padding: 2px 6px calc(2px + var(--safe-b)); }
  .bnav-item { flex-direction: row; align-items: center; justify-content: center; gap: 7px; padding: 0 16px; }
  .bnav-item .bnav-ic { min-height: 22px; }
  .bnav-item > span:not(.bnav-ic) { display: none; }
  .bnav-item.sel .bnav-ic { position: relative; }
  .bnav-item.sel .bnav-ic::after { content: ''; position: absolute; left: 50%; transform: translateX(-50%); bottom: -4px; width: 16px; height: 3px; border-radius: 2px; background: var(--accent); }
  /* toast & chip papan-salin tidak menutupi nav ramping */
  .toast-wrap { bottom: calc(52px * var(--ui-k) + var(--safe-b)); }
  .r23-clipchip { bottom: calc(118px * var(--ui-k) + var(--safe-b, 0px)); }
  /* sheet tak lagi menempel dasar layar pendek — jadi kartu tengah yang bisa digulir */
  .modal { align-items: center; padding: 14px; }
  .modal .sheet { width: min(600px, 100%); border-radius: var(--r-m); }
}

/* (6) Rana kamera TEPAT di tengah (absolut) + thumbnail galeri lebih kecil */
.controls { display: flex; justify-content: space-between; position: relative; }
.shutter-wrap { position: absolute; left: 50%; bottom: 14px; transform: translateX(-50%); display: flex; flex-direction: column; align-items: center; gap: 8px; z-index: 2; }
@media (orientation: landscape) { .shutter-wrap { bottom: calc(10px + var(--safe-b)); } }
@media (min-width: 960px) { .shutter-wrap { bottom: 18px; } }
.thumb-btn { width: calc(40px * var(--ui-k)); height: calc(40px * var(--ui-k)); }

/* (7) Stepper kepadatan kisi (+/-) */
.colstep { display: inline-flex; align-items: center; border: 1px solid var(--line); border-radius: var(--r-m); overflow: hidden; background: var(--surface-2); }
.colstep button { min-width: calc(34px * var(--ui-k)); min-height: calc(34px * var(--ui-k)); font-size: 17px; font-weight: 700; color: var(--text-2); }
.colstep button:disabled { opacity: .35; }
.colstep .colstep-n { min-width: calc(42px * var(--ui-k)); min-height: calc(34px * var(--ui-k)); font-weight: 700; font-variant-numeric: tabular-nums; color: var(--text); border-left: 1px solid var(--line); border-right: 1px solid var(--line); }

/* (8) Mode tampilan Rincian (thumbnail besar + info per baris) */
.dscroll { flex: 1; min-height: 0; overflow-y: auto; -webkit-overflow-scrolling: touch; }
.drow { display: flex; align-items: center; gap: 12px; width: 100%; min-height: calc(74px * var(--ui-k)); padding: 8px 12px; border-bottom: 1px solid var(--line); text-align: left; }
.drow:active, .drow.drow-sel { background: var(--surface-2); }
.drow-thumb { width: calc(56px * var(--ui-k)); height: calc(56px * var(--ui-k)); border-radius: 8px; object-fit: cover; background: var(--surface-2); flex: none; display: block; }
.drow-ph { display: grid; place-items: center; color: var(--text-2); font-size: 20px; }
.drow-body { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px; }
.drow-name { font-size: var(--fs-s); font-weight: 700; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.drow-sub { font-size: var(--fs-xs); color: var(--text-2); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.drow .selcheck { position: static; flex: none; }
.drow .tchip { flex: none; }

/* (9) Toast & chip papan salin tidak menabrak navigasi bawah (tinggi nav ikut skala) */
@media (max-width: 959.98px) and (orientation: portrait) {
  .toast-wrap { bottom: calc(66px * var(--ui-k) + var(--safe-b)); }
  .r23-clipchip { bottom: calc(132px * var(--ui-k) + var(--safe-b, 0px)); }
}


/* ---- R30: korpus teks OCR — tanda "terindeks" + panel/dialog terkait ---- */
.ocrmark { position: absolute; top: 6px; right: 6px; width: 22px; height: 22px; border-radius: 50%; background: rgba(0,0,0,.6); color: #fff; display: grid; place-items: center; font-size: 9px; font-weight: 700; letter-spacing: .2px; pointer-events: none; }
.ocr-ic { color: var(--text-2); vertical-align: -1px; margin-right: 3px; }
.ocr-chip { display: inline-flex; align-items: center; gap: 3px; font-size: var(--fs-xs); color: var(--text-2); border: 1px solid var(--line); border-radius: 999px; padding: 1px 7px; width: fit-content; margin-top: 3px; }
.ocr-saved { display: flex; align-items: center; gap: 6px; margin: 8px 0 0; font-size: var(--fs-xs); color: var(--ok); font-weight: 600; }
.ocr-saved svg { flex: none; }
/* ---- R31: indeks pHash — tanda foto kembar (badge xN, ikon, chip, panel) ---- */
.twinmark { position: absolute; top: 6px; left: 6px; min-width: 22px; height: 22px; padding: 0 5px; border-radius: 999px; background: var(--accent); color: #fff; display: grid; place-items: center; font-size: 9px; font-weight: 700; pointer-events: none; z-index: 2; }
.twin-ic { color: var(--text-2); vertical-align: -1px; margin-right: 3px; }
.twin-chip { display: inline-flex; align-items: center; gap: 3px; font-size: var(--fs-xs); color: var(--text-2); border: 1px solid var(--line); border-radius: 999px; padding: 1px 7px; width: fit-content; margin-top: 3px; }
.twin-peer { display: inline-block; font-size: var(--fs-xs); color: var(--text-2); border: 1px solid var(--line); border-radius: 999px; padding: 1px 7px; margin: 6px 4px 0 0; }


/* ---- R32: label pintar — chip & tag label (filter baris, detail, saran) ---- */
.sl-chip { display: inline-flex; align-items: center; gap: 3px; font-size: var(--fs-xs); color: var(--text-2); border: 1px solid var(--line); border-radius: 999px; padding: 1px 7px; width: fit-content; margin-top: 3px; }
.sl-row { display: flex; flex-wrap: wrap; gap: 6px; margin-top: 8px; }
.sl-tag { display: inline-flex; align-items: center; gap: 4px; font-size: var(--fs-xs); color: var(--text-2); background: var(--surface-2); border: 1px solid var(--line); border-radius: 999px; padding: 3px 9px; cursor: default; }
button.sl-tag { cursor: pointer; }
.sl-tag.sel, button.sl-tag.sel { border-color: var(--accent); color: var(--accent); font-weight: 600; }
.sl-sim { font-size: 10px; color: var(--text-2); font-variant-numeric: tabular-nums; }
.sl-tag.sel .sl-sim, button.sl-tag.sel .sl-sim { color: var(--accent); }
/* ================= R33: dasbor penyimpanan (rincian lokal) ================= */
.sd-list { margin-top: 10px; }
.sd-row { padding: 8px 0 12px; border-bottom: 1px solid var(--line); font-size: var(--fs-s); }
.sd-row:last-child { border: 0; }
.sd-l { display: inline-block; max-width: 58%; }
.sd-n { color: var(--text-2); margin-left: 8px; font-variant-numeric: tabular-nums; }
.sd-b { float: right; font-weight: 600; font-variant-numeric: tabular-nums; }
.sd-bar { height: 6px; border-radius: 3px; background: var(--line); overflow: hidden; margin-top: 6px; clear: both; }
.sd-bar i { display: block; height: 100%; background: var(--accent); transition: width .45s cubic-bezier(.2, .8, .3, 1); }

/* ================= R35: saklar modul AI (Pengaturan → Penyimpanan → Modul AI) ================= */
.ai-list { margin-top: 10px; }
.ai-row { display: flex; align-items: center; gap: 12px; padding: 10px 0; border-bottom: 1px solid var(--line); }
.ai-row:last-child { border: 0; }
.ai-txt { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px; }
.ai-txt b { font-size: var(--fs-s); }
.ai-desc { color: var(--text-2); font-size: var(--fs-xs); line-height: 1.45; }
.ai-row input[type='checkbox'] { flex: none; }


/* ===== R36: tombol tutup X + Esc global + ikon info ===== */
/* X bulat kanan-atas layar — untuk overlay TANPA tombol tutup sendiri
   (Detail foto/video/audio, Rekam audio, Urutkan). Selalu terlihat walau
   sheet digulir. Esc menutup overlay teratas (mesin di Dialog.tsx). */
.mx { position: fixed; top: calc(var(--safe-t) + 10px); right: 10px; z-index: 2; width: 40px; height: 40px; display: inline-flex; align-items: center; justify-content: center; border-radius: 50%; border: 1px solid rgba(255,255,255,.45); background: rgba(0,0,0,.62); color: #fff; font-size: 22px; line-height: 1; cursor: pointer; padding: 0; backdrop-filter: blur(3px); }
.mx:hover { background: rgba(0,0,0,.82); }
.mx:active { transform: scale(.94); }
/* X kecil di pojok kartu dialog (appAlert/appConfirm/appPrompt) */
.dlg-card { position: relative; }
.dlg-x { position: absolute; top: 8px; right: 8px; width: 30px; height: 30px; display: inline-flex; align-items: center; justify-content: center; border-radius: 50%; border: 0; background: transparent; color: var(--text-2); font-size: 18px; line-height: 1; cursor: pointer; padding: 0; }
.dlg-x:hover { background: var(--surface-2); color: var(--text); }
.dlg-title, .dlg-msg { padding-right: 26px; }
/* Ikon info — penjelasan panjang (>= 2 kalimat) ada di balik ikon ini */
.idot { display: inline-flex; align-items: center; justify-content: center; width: 20px; height: 20px; margin-left: 6px; border-radius: 50%; border: 1px solid var(--line); background: transparent; color: var(--text-2); cursor: pointer; padding: 0; vertical-align: -4px; }
.idot:hover { color: var(--accent); border-color: var(--accent); }


/* ---- R37: lanskap HP — rana & kontrol kamera pindah ke SISI KANAN ----
   Jempol kanan menggapai rana tanpa menutupi bidangan; tombol kamera jadi
   kolom pil di sisi dalam rana; tombol sekunder jadi pil kolom di kiri;
   bilah info langsing kembali tampil; banner menghindari kedua kolom.
   Hanya lanskap HP/tablet (lebar <960px) — potret & desktop tak berubah. */
@media (orientation: landscape) and (max-width: 959.98px) {
  .r37land { --r37-land: 1; } /* penanda build R37 (tak dipakai elemen mana pun) */
  /* wadah kontrol: selebar layar, anak diposisikan manual, ketukan tembus ke pratinjau */
  .cam .controls { left: 0; right: 0; top: 0; bottom: 0; display: block; padding: 0; background: none; border-top: 0; pointer-events: none; }
  .cam[data-camtheme='minimal'] .controls,
  .cam[data-camtheme='lumix'] .controls { margin: 0; border: 0; border-radius: 0; background: none; }
  .cam[data-camtheme='dslr'] .controls { border-top: 0; background: none; }
  /* tombol sekunder (galeri / daftar anak / remote) — pil kolom kiri-tengah */
  .cam .controls .side { position: absolute; left: calc(10px + env(safe-area-inset-left, 0px)); top: 50%; transform: translateY(-50%); flex-direction: column; justify-content: center; pointer-events: auto; background: rgba(0,0,0,.45); border-radius: 999px; padding: 7px 4px; }
  /* tombol kamera (lampu / grid / ganti kamera) — pil kolom di sisi dalam rana */
  .cam .controls .side.r { position: absolute; right: calc(112px + env(safe-area-inset-right, 0px)); top: 50%; transform: translateY(-50%); flex-direction: column; justify-content: center; pointer-events: auto; background: rgba(0,0,0,.45); border-radius: 999px; padding: 7px 4px; }
  /* rana: tepi kanan, tengah vertikal */
  .cam .shutter-wrap { position: absolute; left: auto; right: calc(12px + env(safe-area-inset-right, 0px)); top: 50%; bottom: auto; transform: translate(0, -50%); }
  /* bilah info kembali tampil (langsing) */
  .cam .infobar { display: flex; min-height: 24px; padding: 2px 12px calc(2px + var(--safe-b)); }
  /* banner menunggu-nama & anak-berikutnya menghindari kedua kolom */
  .cam .draft-banner, .cam .next-banner { left: 64px; right: 170px; }
}

/* ---- R39: editor foto lengkap (modal Sunting foto) ----
   Panggung pratinjau: kanvas + overlay pangkas interaktif (pointer = mouse &
   sentuh). Kotak pangkas = garis aksen + garis bantu sepertiga + 8 pegangan;
   luar kotak digelapkan lewat bayangan besar (satu div, tanpa 4 masker). */
.pe-stage { position: relative; width: 100%; margin-top: 10px; display: grid; place-items: center; background: #000; border-radius: var(--r-s); overflow: hidden; }
.pe-stage canvas { display: block; border-radius: var(--r-s); }
.pe-ov { position: absolute; touch-action: none; cursor: grab; }
.pe-ov:active { cursor: grabbing; }
.pe-mask { position: absolute; pointer-events: none; box-shadow: 0 0 0 9999px rgba(0,0,0,.55); }
.pe-rect { position: absolute; pointer-events: none; border: 1.5px solid var(--accent); }
.pe-gv, .pe-gh { position: absolute; background: rgba(255,255,255,.4); pointer-events: none; }
.pe-gv { top: 0; bottom: 0; width: 1px; } .pe-gh { left: 0; right: 0; height: 1px; }
.pe-h { position: absolute; width: 14px; height: 14px; background: #fff; border: 1.5px solid var(--accent); border-radius: 3px; box-sizing: border-box; pointer-events: none; }
.pe-h.nw, .pe-h.se { cursor: nwse-resize; } .pe-h.ne, .pe-h.sw { cursor: nesw-resize; }
.pe-h.n, .pe-h.s { cursor: ns-resize; } .pe-h.e, .pe-h.w { cursor: ew-resize; }
.pe-tag { position: absolute; left: 8px; top: 8px; background: rgba(0,0,0,.7); color: #fff; font-size: var(--fs-xs); font-weight: 700; letter-spacing: .08em; padding: 3px 9px; border-radius: 999px; }
.pe-lab { display: flex; justify-content: space-between; font-size: var(--fs-xs); color: var(--text-2); margin: 8px 0 2px; }
.pe-lab b { color: var(--text); }
.pe-rng { width: 100%; accent-color: var(--accent); margin: 0; }

/* ===================== R50: favorit + anti-dobel (idempoten) ===================== */
.starmark { position: absolute; top: 6px; right: 6px; width: 22px; height: 22px; border-radius: 999px; background: rgba(0,0,0,.55); color: #ffb400; display: grid; place-items: center; font-size: 12px; pointer-events: none; z-index: 2; }
.tstar { color: #ffb400; }
.dup-banner { display: flex; flex-wrap: wrap; align-items: center; gap: 8px; margin: 0 0 10px; padding: 8px 12px; border: 1px solid var(--accent); border-radius: var(--r-m); }
.dup-banner b { flex: 1 1 auto; }
.dup-banner .hint { flex-basis: 100%; margin: 0; }
.dup-modal { display: flex; flex-direction: column; gap: 8px; }
.dup-compare { display: flex; gap: 12px; }
.dup-side { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 6px; }
.dup-side img, .dup-peer img { width: 100%; border-radius: 8px; display: block; }
.dup-peer { margin-bottom: 8px; }
.dup-ph { display: grid; place-items: center; min-height: 90px; color: var(--text-2); }
@media (max-width: 640px) { .dup-compare { flex-direction: column; } }

/* ---- R51: peringatan kuota - meter kuning >= 80%, merah >= 95% (dasbor + tabel admin) ---- */
.meter.warn div { background: var(--warn); }
.meter.err div { background: var(--err); }

/* ===================== UI1 (v2.50): PC dirapikan + galeri ringkas =====================
   (A) PC (>=960px): konten tidak lagi melebar tak berbatas sampai tepi monitor —
       dibatasi 1120px & dipusatkan; isi gulir 1000px; pratinjau ulas lebih besar;
       saran pasang-PWA disembunyikan (itu untuk HP; di PC dia bisa muncul sebagai
       kartu nyempil di kanan). Sidebar dipoles: item terpilih diberi garis aksen. */
@media (min-width: 960px) {
  .screen { max-width: 1120px; margin-inline: auto; width: 100%; }
  .screen .scroll, .screen .tscroll, .screen .dscroll { width: 100%; max-width: 1000px; margin-inline: auto; }
  .screen .scroll { padding: 20px 24px 32px; }
  .rev-media img, .rev-media video { max-height: min(56dvh, 560px); }
  .pwabanner { display: none; }
  .sidebar { width: 232px; padding: 16px 12px; }
  .sidebar .brand { padding: 2px 12px 14px; }
  .snav { border-radius: 10px; position: relative; }
  .snav.sel::before { content: ''; position: absolute; left: -12px; top: 50%; transform: translateY(-50%); width: 3px; height: 55%; border-radius: 0 3px 3px 0; background: var(--accent); }
}
/* pintasan Admin di sidebar PC (UI1) — selalu hijau lembut agar mudah dikenali */
.snav-admin:hover { background: var(--surface-2); color: var(--ok); }

/* (B) Tombol IKON-SAJA di baris aksi galeri (UI1): lebih ringkas, keterangan
       pindah ke tooltip + label aksesibilitas. Titik aksen = jumlah saringan
       aktif; tanda kecil naik/turun = arah urutan. */
.fbar-ic .btn { position: relative; min-height: calc(42px * var(--ui-k)); padding: 0 11px; }
.fbar-ic .btn[data-dir]::after { content: '↓'; font-size: 9.5px; font-weight: 800; color: var(--text-2); margin-left: -4px; align-self: flex-start; margin-top: 4px; }
.fbar-ic .btn[data-dir='asc']::after { content: '↑'; }
.fbdot { position: absolute; top: -5px; right: -5px; min-width: 16px; height: 16px; padding: 0 4px; border-radius: 999px; background: var(--accent); color: #fff; font-size: 10px; font-weight: 700; font-style: normal; display: grid; place-items: center; line-height: 1; pointer-events: none; }

/* ===== R55: Ruang Kendali (laptop) — tile CCTV + form + tombol JEPRET + strip pratinjau ===== */
.rk { width: 100%; max-width: 1180px; margin: 0 auto; padding: 18px 20px 32px; }
.rk-top { display: flex; align-items: flex-start; justify-content: space-between; gap: 12px; margin-bottom: 14px; flex-wrap: wrap; }
.rk-title { display: flex; align-items: center; gap: 9px; font-size: var(--fs-l); font-weight: 800; margin: 0 0 3px; }
.rk-pill { position: static; animation: none; }
.rk-grid { display: grid; grid-template-columns: minmax(0, 1fr) 360px; gap: 16px; align-items: start; }
@media (max-width: 900px) { .rk-grid { grid-template-columns: 1fr; } }
.rk-view { position: relative; padding: 0; overflow: hidden; background: #000; min-height: 280px; display: grid; place-items: center; }
.rk-view video, .rk-view img { width: 100%; max-height: min(58vh, 540px); object-fit: contain; display: block; background: #000; }
.rk-badge { position: absolute; top: 10px; left: 10px; display: flex; align-items: center; gap: 7px; min-height: 28px; padding: 0 11px; border-radius: 999px; background: rgba(0,0,0,.72); color: #fff; font-size: var(--fs-xs); font-weight: 700; letter-spacing: .05em; border: 1px solid rgba(255,255,255,.18); z-index: 2; }
.rk-noview { display: grid; place-items: center; gap: 12px; padding: 48px 28px; text-align: center; color: var(--text-2); }
.rk-nv-t { font-weight: 700; color: var(--text); margin: 0; }
.rk-nv-hint { max-width: 420px; }
.rk-jepret { width: 100%; min-height: calc(64px * var(--ui-k)); font-size: var(--fs-l); font-weight: 800; letter-spacing: .14em; }
.rk-jepret-hint { margin-top: 10px; }
.rk-shots { margin-top: 16px; }
.rk-strip { display: grid; grid-template-columns: repeat(auto-fill, minmax(86px, 1fr)); gap: 8px; }
.rk-shot { aspect-ratio: 1; border-radius: var(--r-s); overflow: hidden; border: 1px solid var(--line); background: var(--surface-2); display: grid; place-items: center; }
.rk-shot img { width: 100%; height: 100%; object-fit: cover; }
.rk-shot.none { opacity: .55; }
.rk-shot-none { font-weight: 800; color: var(--text-3); font-size: var(--fs-l); }
.rk-spin { width: 22px; height: 22px; border-radius: 50%; border: 3px solid var(--line); border-top-color: var(--accent); animation: rkRot 1s linear infinite; }
@keyframes rkRot { to { transform: rotate(360deg); } }

/* Tombol ikon-saja (bar aksi seleksi & detail galeri) — teks pindah ke title/aria-label. */
.btn.ico { min-height: calc(38px * var(--ui-k)); min-width: calc(38px * var(--ui-k)); padding: 0; gap: 0; }
.btn.ico:disabled { opacity: .45; }
/* Sunting foto — slider luruskan + perbaikan warna jadi 2 kolom (lebih ringkas). */
.pe-grid2 { display: grid; grid-template-columns: 1fr 1fr; column-gap: 18px; }
.pe-grid2 > div:only-child { grid-column: 1 / -1; }

/* R56: wave form real-time — rekaman suara (modal mic).
   R57: gelombang kini bergaya TIMELINE (mengalir kanan→kiri); pil perekaman
   video diganti meter puncak (lihat .peakmet di bawah). */
.arec-wave { width: 100%; height: 64px; display: block; margin: 10px 0 4px; border-radius: var(--r-m); background: var(--surface-2); }

/* ===== R57: rapikan UI (masukan staf) ===== */
/* Meter puncak L/R saat merekam video — semi-transparan, pojok kiri bawah
   frame, hijau→kuning→merah + label MONO / L R (digambar di kanvas). */
.peakmet { position: absolute; left: 10px; bottom: 12px; width: 112px; height: 40px; pointer-events: none; z-index: 4; background: rgba(0,0,0,.6); border-radius: 999px; border: 1px solid rgba(255,255,255,.28); } /* R86: pil ramping senada tombol Frame (dulu kotak 138×40 radius 9) */

/* Kepala modal Detail: nama file paling atas + tombol info (i) + panah ‹ › */
.dhead { display: flex; align-items: center; gap: 8px; margin-bottom: 10px; }
.dhead .dfname { flex: 1; min-width: 0; font-size: var(--fs-m); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.dhead .icon-btn { flex: 0 0 auto; }
.dnav { flex: 0 0 auto; width: calc(36px * var(--ui-k)); height: calc(36px * var(--ui-k)); display: inline-flex; align-items: center; justify-content: center; border-radius: 999px; border: 1px solid var(--line); background: var(--surface); color: var(--text-2); }
.dnav:active { background: var(--surface-2); }
.dnav:disabled { opacity: .3; }

/* Media di modal Detail — usap horizontal utk pindah item (vertikal tetap scroll) */
/* R93: media Detail — GUTTER kiri/kanan + tinggi wajar: foto potret tidak
   lagi menutupi seluruh layar sehingga jempol punya celah untuk menggulir
   turun ke info (nama file, tombol sunting/unduh) — keluhan lapangan
   2026-11-23 "kalau gap/margin agak lebar, jempol mau scroll enak".
   .dzvp tetap touch-action:none (mesin zoom R61) tapi kini dibatasi
   tinggi; area gutter milik .dmedia (pan-y) = bisa menggulir halaman. */
.dmedia { touch-action: pan-y; padding: 0 24px; }
.dzvp { position: relative; touch-action: none; overflow: hidden; border-radius: var(--r-s); max-height: 66dvh; background: #000; display: flex; align-items: center; justify-content: center; }
.dzst { transform-origin: 0 0; will-change: transform; }
.dzst img, .dzst video { display: block; max-height: 66dvh; max-width: 100%; width: auto; height: auto; margin: 0 auto; }

/* Foto: editor + unduh 2 kolom (permintaan staf) */
.dtwo { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; margin-top: 10px; }

/* Video/audio: strip alat ikon ringkas (akordeon — satu panel terbuka) */
.dtools { display: flex; gap: 6px; flex-wrap: wrap; margin-top: 10px; }

/* Rincian item (di balik tombol i) */
.dinfo { margin-top: 12px; border-top: 1px dashed var(--line); padding-top: 10px; }

/* Folder di layar kecil: daftar folder bisa DIGULIR sendiri supaya tidak
   mendorong foto ke luar layar (permintaan staf iPhone SE). */
@media (max-width: 560px) {
  .fbrowse .fgrid, .fbrowse .frows { max-height: 46vh; overflow-y: auto; -webkit-overflow-scrolling: touch; }
}

/* R58: perbaikan video iPhone — lencana format video (WebM tak bisa diputar di
   iPhone/iPad; MP4 aman). WebM = amber (peringatan), MP4 = hijau lembut. */
.vfmt { display: inline-block; padding: 1px 7px; border-radius: 999px; font-size: 10px; font-weight: 700; letter-spacing: .04em; line-height: 1.6; white-space: nowrap; }
.vfmt.mp4 { background: rgba(52, 199, 89, .16); color: #1e8e3e; }
.vfmt.webm { background: rgba(255, 214, 10, .22); color: #8a5a00; }
.vfmt.oncell { position: absolute; top: 7px; left: 33px; z-index: 1; box-shadow: 0 0 0 2px rgba(0, 0, 0, .35); }
.td .vfmt, .tfile .vfmt { font-size: 9px; padding: 0 5px; margin-right: 4px; vertical-align: 1px; }
.dhead .vfmt { flex: 0 0 auto; }

/* R58: catatan WebM di bawah media Detail — jujur: tak bisa diputar di iPhone,
   arah solusi jelas (konversi di sini / di perangkat lain). */
.webm-note { display: flex; gap: 8px; align-items: flex-start; margin: 10px 0 0; padding: 8px 11px; border-radius: 10px; background: rgba(255, 214, 10, .12); color: #8a5a00; font-size: var(--fs-s); line-height: 1.5; }
.webm-note svg { flex: 0 0 auto; margin-top: 2px; }

/* R93: Quick Look ala Finder Mac — KARTU KECIL (±⅓ layar, permintaan
   lapangan 2026-11-23 "jangan sebesar itu, cukup seperempat-sepertiga")
   di sisi BERLAWANAN titik tekan (.bawah = jari menekan paruh atas).
   Tampil selama jari masih menahan kartu; lepas/ggeser jauh = tutup.
   Menu konteks (1 dtk) muncul bersamaan & bertahan setelah jari diangkat. */
.qlk { position: fixed; left: 50%; top: max(14px, 9dvh); transform: translateX(-50%); z-index: 80; width: min(72vw, 330px); background: var(--surface); border: 1px solid var(--line); border-radius: var(--r-m); box-shadow: 0 14px 44px rgba(0, 0, 0, .55); padding: 8px; animation: qlkIn .14s ease-out; }
.qlk.bawah { top: auto; bottom: max(14px, 9dvh); }
.qlk-img { display: block; width: 100%; max-height: 42dvh; object-fit: contain; border-radius: calc(var(--r-m) - 4px); background: #000; }
.qlk-load { display: flex; align-items: center; justify-content: center; gap: 8px; color: var(--text-2); opacity: .85; font-size: var(--fs-s); min-height: 110px; }
.qlk-cap { display: flex; flex-direction: column; align-items: center; gap: 2px; max-width: 100%; text-align: center; color: var(--text-1); padding: 8px 4px 2px; }
.qlk-name { font-size: var(--fs-s); max-width: 100%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.qlk-sub { font-size: var(--fs-xs); color: var(--text-2); }
.qlk-hint { font-size: var(--fs-xs); color: var(--text-3); }
@keyframes qlkIn { from { opacity: 0; transform: translateX(-50%) translateY(6px); } to { opacity: 1; transform: translateX(-50%); } }

/* R59: catatan folder — strip di bawah bar alat folder (ketuk utk sunting) +
   penanda kecil di kartu/baris folder yang punya catatan. */
.fnote { display: flex; align-items: flex-start; gap: 8px; width: 100%; margin: 0 0 8px; padding: 8px 11px; border-radius: 10px; background: rgba(127, 127, 127, .13); border: 1px dashed var(--line); color: var(--text-1); font-size: var(--fs-s); line-height: 1.45; text-align: left; }
.fnote-txt { flex: 1; min-width: 0; word-break: break-word; white-space: pre-line; }
.fnote svg { flex: 0 0 auto; margin-top: 2px; opacity: .75; }
.fnote-ic { vertical-align: -1.5px; opacity: .7; }
textarea.input { height: auto; min-height: 92px; padding: 8px var(--sp-3); resize: vertical; line-height: 1.45; }

/* ===== R60: dual pane galeri — R71 (OPSI B): zona dilebarkan ke ≥800px =====
   Detail foto jadi PANEL KANAN yang menempel (bukan kartu di tengah): kiri
   tetap kisi/daftar galeri yang hidup — klik kartu lain = item di panel
   kanan langsung berganti, panah ‹ › tetap jalan. Kartu yang sedang
   terbuka disorot; .sheet tetap overflow-y:auto = aman digulir di layar
   pendek (HP lanskap tinggi ~390px).
   R71: 800px = HP besar saat mendatar (812-844px) & tablet besar tegak
   (810-834px); HP kecil lanskap (667-768px) tetap modal penuh seperti biasa.
   Breakpoint PC lain (sidebar/bnav 960px) TIDAK ikut pindah — hanya zona
   dual pane. Selaras dengan src/lib/dualpane.ts (DUAL_PANE_MIN_PX) —
   satu angka, dua tempat, satu sumber. */
@media (min-width: 800px) {
  :root { --dp-w: clamp(340px, 36vw, 520px); }
  /* isi galeri digeser keluar dari balik panel kanan (bar alat ikut menyusut) */
  .screen.dp-open { padding-right: var(--dp-w); }
  /* chip papan-salin (fixed kanan-bawah) ikut digeser agar tombolnya tak tersembunyi panel */
  .screen.dp-open .r23-clipchip { right: calc(12px + var(--dp-w)); }
  /* panel kanan: modal jadi pane menempel + garis pemisah + bayangan kiri */
  .modal.dp { left: auto; right: 0; width: var(--dp-w); align-items: stretch; justify-content: flex-end; padding: 0; background: var(--surface); border-left: 1px solid var(--line); box-shadow: -14px 0 34px rgba(0, 0, 0, .3); animation: dpIn .18s ease-out; }
  .modal.dp .sheet { width: 100%; min-width: 0; max-width: none; height: 100%; max-height: none; border-radius: 0; animation: none; }
}
@keyframes dpIn { from { transform: translateX(26px); opacity: 0; } to { transform: none; opacity: 1; } }
/* penanda item yang sedang terbuka di panel kanan (kisi / baris tabel / baris rincian) */
.cell.dp-on { outline: 2px solid var(--accent); outline-offset: -2px; }
tr.dp-on { box-shadow: inset 3px 0 0 var(--accent); background: var(--surface-2); }
.drow.dp-on { outline: 2px solid var(--accent); outline-offset: -2px; }

/* ===== R61: rasa native + zoom gestural media Detail =====
   (1) Zoom halaman browser dimatikan global: meta viewport (index.html) +
       pan-x pan-y di bawah = GULIR tetap jalan, cubitan & ketuk-dua-kali
       browser MATI (iOS Safari 13+ juga patuh). Sabuk pengaman event
       gesturestart/ctrl+roda: src/lib/nativefeel.ts (main.tsx).
   (2) Area media Detail = domain mesin zoom (src/lib/pinchzoom.ts):
       panggung .dzst di-transform (origin 0 0 — matematika mesin), viewport
       .dzvp memotong & menerima gesture. */
html, body { touch-action: pan-x pan-y; overscroll-behavior-y: contain; }
/* R93 (sama dengan blok di atas — diulang di sini agar kaskade R61 tidak
   menimpa): .dzvp dibatasi tinggi + latar hitam; media max 66dvh. */
.dzvp { position: relative; touch-action: none; overflow: hidden; border-radius: var(--r-s); max-height: 66dvh; background: #000; display: flex; align-items: center; justify-content: center; }
.dzst { transform-origin: 0 0; will-change: transform; }
.dzst img, .dzst video { display: block; max-height: 66dvh; max-width: 100%; width: auto; height: auto; margin: 0 auto; }
/* tombol zoom mengambang — pojok kanan-atas area media */
.dzctl { position: absolute; right: 8px; top: 8px; display: flex; gap: 4px; z-index: 5; }
.dzb { min-width: calc(32px * var(--ui-k)); height: calc(32px * var(--ui-k)); padding: 0 calc(8px * var(--ui-k)); display: inline-flex; align-items: center; justify-content: center; border-radius: 999px; border: 1px solid var(--line); background: var(--surface); color: var(--text-2); font-size: var(--fs-s); font-weight: 700; box-shadow: 0 2px 8px rgba(0,0,0,.25); }
.dzb:active { background: var(--surface-2); }
.dzlab.on { color: var(--accent); border-color: var(--accent); }

/* ===== R62: keyboard dalam aplikasi (src/lib/kbd.ts) =====
   Keyboard bawaan Android menyusutkan viewport -> UI bergeser saat mengetik.
   Solusi: inputmode="none" (keyboard OS tak muncul) + papan tombol overlay
   fixed di bawah -> viewport DIAM. Hanya perangkat sentuh (pointer coarse);
   PC tetap keyboard fisik. Dua papan: TEKS (QWERTY/123/#+=) & PIN (angka).
   z 90 = di atas modal (50) & Quick Look (80), di bawah menu konteks (9999). */
.kbd { position: fixed; left: 0; right: 0; bottom: 0; z-index: 90; display: flex; flex-direction: column; gap: calc(6px * var(--ui-k)); padding: calc(8px * var(--ui-k)) calc(6px * var(--ui-k)) calc(8px * var(--ui-k) + var(--safe-b, 0px)); background: var(--surface); border-top: 1px solid var(--line); box-shadow: 0 -10px 30px rgba(0, 0, 0, .3); user-select: none; -webkit-user-select: none; -webkit-tap-highlight-color: transparent; animation: kbdIn .14s ease-out; }
.kbd[hidden] { display: none; }
@keyframes kbdIn { from { transform: translateY(101%); } to { transform: none; } }
.kbdr { display: flex; gap: calc(5px * var(--ui-k)); }
.kbdk { flex: 1 1 0; min-width: 0; height: calc(46px * var(--ui-k)); display: inline-flex; align-items: center; justify-content: center; padding: 0; border-radius: calc(9px * var(--ui-k)); background: var(--surface-2); color: var(--text); border: 1px solid var(--line); font-family: var(--font); font-size: calc(17px * var(--ui-k)); font-weight: 500; line-height: 1; touch-action: manipulation; }
.kbdk:active { background: var(--accent-fill); color: var(--on-accent); border-color: var(--accent-fill); }
.kbdk.mod { flex: 1.5 1 0; color: var(--text-2); font-size: var(--fs-s); font-weight: 700; }
.kbdk.mod.on { color: var(--accent); border-color: var(--accent); }
.kbdk.space { flex: 5 1 0; color: var(--text-2); font-size: var(--fs-s); font-weight: 700; letter-spacing: .08em; }
.kbdk.go { background: var(--accent-fill); color: var(--on-accent); border-color: transparent; font-weight: 700; }
.kbdk.done { flex: 2 1 0; color: var(--text-2); font-size: var(--fs-s); font-weight: 700; }
/* baris angka papan PIN: tombol lebih besar & tebal */
.pinr .kbdk { height: calc(50px * var(--ui-k)); font-size: var(--fs-l); font-weight: 600; }

/* ===== R63: gerbang perangkat — mode terbatas (src/lib/devicegate.ts) =====
   Perangkat baru yang belum selesai diatur (nama sah + PWA terpasang):
   galeri hanya THUMBNAIL KABUR (server menolak /content & semua rute tulis),
   banner di atas layar menampilkan langkah yang kurang + hitung mundur
   sesi tamu 3 menit. Kelas .gated dipasang di akar layar Galeri. */
.gated .cell, .gated img { filter: blur(14px) saturate(.72); }
.gated .cell { background-blend-mode: normal; }
/* banner mode terbatas — di dalam kolom layar (di atas Bar), mendorong
   konten turun; tidak menutupi apa pun, aman di HP & layar lebar (dual pane) */
.gban { display: flex; flex-direction: column; gap: calc(6px * var(--ui-k)); padding: calc(10px * var(--ui-k)) calc(14px * var(--ui-k)); background: #3a2c10; color: #ffe9c2; border-bottom: 1px solid rgba(255, 210, 130, .35); font-size: var(--fs-s); }
.gban b { color: #ffd286; }
.gban ul { margin: 0; padding: 0; list-style: none; display: flex; flex-direction: column; gap: calc(4px * var(--ui-k)); }
.gban li { display: flex; gap: calc(8px * var(--ui-k)); align-items: flex-start; line-height: 1.45; }
.gban li i { flex: none; font-style: normal; font-weight: 800; color: #ffb84d; }
.gban li.ok { color: #b6e2a1; }
.gban li.ok i { color: #7fd65a; }
.gban-foot { display: flex; align-items: center; justify-content: space-between; gap: calc(8px * var(--ui-k)); flex-wrap: wrap; }
.gban-time { font-weight: 800; font-variant-numeric: tabular-nums; color: #ffd286; }
.gban .btn { background: #ffd286; color: #3a2c10; border-color: transparent; font-weight: 700; }
.gban .btn:active { background: #ffdf9e; }
/* panel status gerbang di Pengaturan (Identitas perangkat) */
.gpanel { border-color: rgba(255, 184, 77, .5); background: rgba(255, 184, 77, .07); display: flex; flex-direction: column; gap: calc(6px * var(--ui-k)); margin-top: calc(10px * var(--ui-k)); }

/* ---- R67: MODE LANSKAP RINGKAS — lanskap sentuh hanya untuk memotret ----
   Keputusan pengguna: daripada merapikan tata letak lanskap penuh yang "tidak
   akan pernah habis", lanskap HP/tablet sentuh dibuat SEDERHANA dan PASTI:
   (1) layar Kamera menampilkan HANYA rana + pilihan Foto/Video (pil atas) +
   grid + lampu + tombol info — kelas .cam-land dipasang lewat JS
   (useTouchLandscape, src/lib/orient.ts), BUKAN media query, supaya keputusan
   punya satu sumber kebenaran dan bisa diuji unit; (2) SEMUA layar lain
   (galeri/daftar/pengaturan/ulas/kendali) diganti kartu .landlock "putar HP
   ke posisi tegak" (App.tsx) — navigasi bawah & sidebar ikut hilang.
   PC/laptop (pointer fine) & posisi tegak TIDAK tersentuh sama sekali.
   Blok R65 (.glock/.bnav-lock/.snav-lock) dan R67-lama (perapian lanskap
   kamera) telah dicabut bersama basisnya — ini pengganti keduanya. */

/* (1) R68 — alat pindah ke POJOK KIRI ATAS sebagai rel vertikal (permintaan
   pengguna: "biar enak lihatnya"), rana bulat tetap kanan-bawah, pil
   Foto/Video tetap atas-tengah; menu PRO lanskap = ikon-saja 3×3 tanpa teks.
   Menimpa semua rule lanskap lama (.cam .controls R29/R37, tema kamera)
   karena lebih spesifik (.cam.cam-land ...) dan berada paling akhir. */
.cam.cam-land { position: relative; }
/* wadah overlay lanskap: ketukan tembus ke pratinjau kecuali tombolnya */
.cam.cam-land .land-ui { position: absolute; inset: 0; z-index: 5; pointer-events: none; }
.cam.cam-land .land-ui > * { pointer-events: auto; }
/* rel alat vertikal — pojok kiri-atas (lampu/grid/info/PRO) */
.cam.cam-land .land-rail {
  position: absolute; top: calc(10px + var(--safe-t));
  left: calc(10px + env(safe-area-inset-left, 0px));
  display: flex; flex-direction: column; align-items: center; gap: 4px;
  background: rgba(0, 0, 0, .55); border: 1px solid rgba(255, 255, 255, .16);
  border-radius: 999px; padding: 6px 5px;
}
/* rana bulat besar — pojok kanan-bawah (kini tanpa bar gradasi dasar) */
.cam.cam-land .land-ui .shutter-wrap {
  position: absolute; left: auto; right: calc(18px + env(safe-area-inset-right, 0px));
  bottom: calc(16px + var(--safe-b)); top: auto; transform: none;
}
.cam.cam-land .shutter { width: calc(66px * var(--ui-k)); height: calc(66px * var(--ui-k)); }
.cam.cam-land .shutter::after { width: calc(46px * var(--ui-k)); height: calc(46px * var(--ui-k)); }
/* menu PRO ringkas — HANYA ikon 3×3 tanpa teks; sejenak menggantikan rel
   (rel disembunyikan selama terbuka — JSX R68) supaya pojok tidak sesak */
.cam.cam-land .landpro {
  position: absolute; top: calc(10px + var(--safe-t));
  left: calc(10px + env(safe-area-inset-left, 0px));
  display: grid; grid-template-columns: repeat(3, calc(48px * var(--ui-k)));
  gap: 6px; padding: 10px;
  background: rgba(10, 10, 10, .88); border: 1px solid rgba(255, 255, 255, .18);
  border-radius: 16px; box-shadow: 0 12px 32px rgba(0, 0, 0, .5);
  backdrop-filter: blur(6px);
}
.cam.cam-land .landpro .icon-btn {
  width: calc(48px * var(--ui-k)); height: calc(48px * var(--ui-k));
  position: relative;
}
.cam.cam-land .landpro .icon-btn.on { background: rgba(255, 77, 0, .16); }
/* lencana nilai kecil (angka timer, rasio) — data, bukan label teks */
.cam.cam-land .lpbadge {
  position: absolute; right: -4px; bottom: -4px;
  min-width: 17px; height: 17px; padding: 0 4px;
  display: inline-flex; align-items: center; justify-content: center;
  border-radius: 999px; background: var(--accent); color: #fff;
  border: 2px solid #0a0a0a; font-size: 10px; font-weight: 800; line-height: 1;
  letter-spacing: 0; pointer-events: none;
}
/* pil Foto/Video & pil rekaman turun sedikit agar tidak menempel tepi atas */
.cam.cam-land .modepill, .cam.cam-land .recpill { top: calc(10px + var(--safe-t)); }

/* (2) kartu kunci portrait — menggantikan layar non-kamera saat lanskap
   sentuh (App.tsx LandLockCard). Full-screen, di bawah toast (z-100). */
.landlock {
  position: fixed; inset: 0; z-index: 85;
  display: grid; place-content: center; text-align: center;
  padding: 24px; gap: 12px; background: #0a0a0a; color: #fff;
}
.landlock h2 { margin: 0; font-size: var(--fs-l); }
.landlock p { margin: 0; color: #A0A0A0; font-size: var(--fs-s); max-width: 320px; margin-inline: auto; }
.landlock .btn { margin-top: 4px; justify-self: center; }
.landlock-hint { font-size: var(--fs-xs); color: #6E6E6E; }
.landlock-ic {
  display: inline-flex; align-items: center; justify-content: center;
  width: 56px; height: 56px; margin-inline: auto; border-radius: 50%;
  background: rgba(255, 77, 0, .14); color: var(--accent);
  animation: landTilt 2.6s ease-in-out infinite;
}
@keyframes landTilt {
  0%, 15% { transform: rotate(0deg); }
  45%, 65% { transform: rotate(90deg); }
  95%, 100% { transform: rotate(0deg); }
}

/* ---- R70: offline rapi (banner offline global + placeholder sel cloud) ---- */
.offban { display: flex; align-items: center; gap: 8px; margin: 0 var(--sp-3) var(--sp-2); padding: 8px 12px; border: 1px solid var(--line); border-left: 3px solid var(--warn); border-radius: var(--r-s); background: var(--surface-2); color: var(--text-2); font-size: var(--fs-s); }
.offban-dot { width: 8px; height: 8px; border-radius: 50%; background: var(--warn); flex: none; animation: offban-pulse 2s ease-in-out infinite; }
@keyframes offban-pulse { 0%, 100% { opacity: 1; } 50% { opacity: .35; } }
/* sel galeri: foto yang hanya ada di cloud (diambil perangkat lain) dan
   pratinjaunya belum pernah diunduh — tampil kartu "Di cloud" yang rapi,
   bukan kotak gelap kosong yang terkesan rusak */
.cell-ph { position: absolute; inset: 0; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 4px; color: var(--text-3); font-size: calc(10px * var(--ui-k)); font-weight: 700; letter-spacing: .02em; background: var(--surface-2); }
.cell-ph svg { opacity: .85; }

/* ===== R77a: PRATINJAU NATIVE DI BELAKANG WEBVIEW (Bug 1: UI tertutup) =====
   PreviewView kini lapisan paling bawah jendela; plugin Java membikin WebView
   transparan saat pratinjau tampil. Saat kamera native HIDUP, CameraScreen
   memasang kelas natcam di <html> — rantai latar DOM (body → .app → .cam →
   .preview) ikut transparan sehingga pratinjau terlihat menembus "jendela"
   itu, dan SEMUA kontrol web (pil FOTO/VIDEO, PRO, grid, cincin fokus,
   banner, rana) melapis DI ATAS pratinjau: terlihat & tersentuh.
   Di luar momen itu (PWA, kamera jeda/mulai) kelas tidak terpasang —
   tampilan & perilaku web NOL berubah.
   R77i: elemen <html> itu sendiri kini ikut transparan — latar kanvas
   dulu mewaris dari body (canvas background propagation); eksplisit =
   tak ada latar tersisa yang menutup jendela pratinjau. */
html.natcam,
html.natcam body,
html.natcam .app,
html.natcam .cam,
html.natcam .cam .preview { background: transparent; }

/* ===== R82-apk Tahap 10: tab Kamera FULLSCREEN (immersif) ===== */
.cam { position: relative; } /* acuan elemen melayang di atas pratinjau */
.cam .cam-gear { display: none; } /* default tersembunyi — hanya di mode fullscreen HP */
@media (max-width: 959.98px) {
  /* Kamera aktif (nav.screen === 'camera') → buang SEMUA chrome non-kamera:
     padding atas app, sidebar (PC lebar tetap dikecualikan lewat ambang ini),
     nav bawah, banner pasang PWA, bar atas & infobar. Pratinjau mengisi
     seluruh layar sampai bawah — status bar tetap milik sistem. */
  .app.camfull { padding-top: 0; }
  .app.camfull .sidebar,
  .app.camfull .bnav,
  .app.camfull .pwabanner { display: none !important; }
  .app.camfull .cam .bar,
  .app.camfull .cam .infobar { display: none; }
  /* Satu-satunya jalan ke Pengaturan dari tab kamera: gear melayang
     kanan-atas, di bawah status bar/lubang kamera (safe-area). */
  .app.camfull .cam .cam-gear {
    display: grid;
    position: absolute;
    top: calc(8px + env(safe-area-inset-top, 0px));
    right: calc(10px + env(safe-area-inset-right, 0px));
    z-index: var(--z-bar);
    color: #fff;
    background: rgba(0, 0, 0, .45);
    border: 1px solid rgba(255, 255, 255, .18);
    border-radius: 999px;
  }
  .app.camfull .cam .cam-gear:active { background: rgba(0, 0, 0, .7); }
}

/* ===== R82-apk Tahap 11: keterangan project naik ke ATAS + tombol sembunyikan =====
   Keluhan: banner "Pilih data anak & judul kegiatan…" (next-banner, dulu di
   bawah pratinjau) menimpa FOTO/VIDEO (modepill) & pil zoom 1×/2×. */
/* Banner pindah ke ATAS pratinjau — bawah kini bersih utk modepill + zoom. */
.cam:not(.cam-land) .preview .next-banner { top: 56px; bottom: auto; }
.cam:not(.cam-land) .preview .draft-banner { top: 108px; } /* tumpuk di bawah banner project */
/* Histogram aktif: chip hist paling atas, banner & draf turun di bawahnya */
.cam:not(.cam-land) .preview.with-hist .histchip { top: 52px; } /* R85: di bawah prochip — dulu menimpa */
.cam:not(.cam-land) .preview.with-hist .next-banner { top: 110px; }
.cam:not(.cam-land) .preview.with-hist .draft-banner { top: 162px; }
/* Mode fullscreen (Tahap 10): banner berhenti sebelum gear ⚙ melayang */
.app.camfull .cam .next-banner { right: calc(62px + env(safe-area-inset-right, 0px)); }
/* Tombol info transparan pengganti banner saat disembunyikan (kiri-atas) */
/* R85: tombol ⓘ info project turun ke bawah prochip — dulu satu titik
   dgn prochip (tertutup, tak bisa dibuka). */
.cam:not(.cam-land) .preinfo {
  position: absolute; top: 52px; left: 12px; width: 36px; height: 36px;
  color: #fff; background: transparent; border: 1px solid rgba(255, 255, 255, .25);
  border-radius: 999px; text-shadow: 0 1px 6px rgba(0, 0, 0, .8);
}
.cam:not(.cam-land) .preview.with-hist .preinfo { top: 104px; }
/* Chevron sembunyikan di ujung banner — lebih kecil dari tombol ✕ lepas pilihan */
.next-banner button[aria-label='Sembunyikan keterangan project'] { width: 30px; height: 30px; opacity: .75; }


/* ===== R85: tata letak kamera — pil zoom di pratinjau + dock ikon PRO ===== */
/* Pil zoom cepat pindah KE DALAM pratinjau, tepat di atas modepill FOTO/VIDEO
   (dulu di kolom rana — menumpuk & menimpa toggle mode). Cip indikator zoom
   (cubit) ikut naik supaya tidak menimpa modepill. */
.cam:not(.cam-land) .preview .zoompills { position: absolute; bottom: 56px; left: 50%; transform: translateX(-50%); z-index: 4; }
.cam:not(.cam-land) .preview .zoomchip { bottom: 108px; }

/* Dock ikon PRO (R85) — pengganti sheet besar yang menutupi layar.
   Ketuk ikon = nilai langsung berganti; ikon ber-slider membuka modal kecil. */
.prodim { position: absolute; inset: 0; z-index: 40; background: rgba(0,0,0,.32); animation: slFade .12s ease-out; }
.prodock { position: absolute; top: 52px; left: 12px; right: 12px; max-width: 300px; padding: 10px 12px 12px; border-radius: var(--r-m); background: rgba(16,17,20,.97); border: 1px solid rgba(255,255,255,.16); box-shadow: 0 10px 34px rgba(0,0,0,.5); animation: slDrop .18s ease-out; }
.prodock-head { display: flex; align-items: center; justify-content: space-between; gap: 8px; margin-bottom: 8px; color: #fff; }
.prodock-head b { display: inline-flex; align-items: center; gap: 6px; font-size: 12px; font-weight: 800; letter-spacing: .08em; }
.prodock-grid { display: grid; grid-template-columns: repeat(4, 1fr); gap: 8px; }
.pdico { position: relative; display: grid; place-items: center; min-width: 0; min-height: 48px; border-radius: 12px; background: rgba(255,255,255,.07); border: 1px solid rgba(255,255,255,.12); color: #fff; }
.pdico:active { background: rgba(255,255,255,.18); }
.pdico.on { border-color: var(--accent); color: var(--accent); }
.pdbadge { position: absolute; bottom: 3px; left: 50%; transform: translateX(-50%); max-width: 90%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; font-size: 9px; font-weight: 800; color: rgba(255,255,255,.85); }
.pdico.on .pdbadge { color: var(--accent); }

/* Modal kecil fokus PRO (preset/EV/ISO/WB/fokus/watermark/kemampuan) */
.prosub { max-width: 380px; }

/* ===== R86: MASUKAN LAPANGAN — pil mode terpisah (FOTO kiri, VIDEO kanan) ===== */
/* (A) Dua pil TERPISAH di kiri & kanan baris bawah pratinjau (coretan merah
   pengguna: "rawan salah pencet. sangat rawan") — tidak pernah bersebelahan.
   Aktif = pil putih pekat, senada pil zoom. Kontainer tidak menangkap sentuhan
   (pointer-events:none) — hanya pil yang bisa diketuk. */
.moderow { position: absolute; left: 14px; right: 14px; bottom: 10px; display: flex; justify-content: space-between; align-items: center; z-index: 4; pointer-events: none; }
.modebtn { pointer-events: auto; min-height: 40px; padding: 0 22px; border-radius: 999px; background: rgba(0,0,0,.55); border: 1px solid rgba(255,255,255,.22); color: rgba(255,255,255,.62); font-size: var(--fs-xs); font-weight: 800; letter-spacing: .07em; text-shadow: 0 1px 6px rgba(0,0,0,.8); transition: transform .12s ease, background-color .15s ease, color .15s ease, border-color .15s ease; animation: slPop .25s cubic-bezier(.2, .8, .3, 1); }
.modebtn:active { transform: scale(.96); }
.modebtn.sel { background: rgba(255,255,255,.94); border-color: transparent; color: #101114; text-shadow: none; }
.modebtn:disabled { opacity: .45; }
/* Lanskap: tetap DUA PIL terpisah (renggang) di atas-tengah — tak menabrak
   rel alat kiri-atas (R68). */
.cam.cam-land .moderow { left: 50%; right: auto; bottom: auto; top: calc(10px + var(--safe-t)); transform: translateX(-50%); justify-content: center; gap: 16px; width: max-content; }
/* Tema kamera hanya mewarnai ulang pil yang sama ("berlaku di setiap tema"). */
.cam[data-camtheme='minimal'] .modebtn { background: rgba(0,0,0,.5); border-color: rgba(255,255,255,.32); min-height: 32px; padding: 0 16px; font-weight: 600; }
.cam[data-camtheme='dslr'] .modebtn { border-radius: 6px; font-family: var(--mono, monospace); letter-spacing: .1em; }
.cam[data-camtheme='dslr'] .modebtn.sel { background: #ffb454; color: #17130a; text-shadow: none; }

/* ===== R87: PANDUAN RASIO (WYSIWYG jujur) + chip rasio ===== */
/* Area di luar bingkai jepret digelapkan (z-3: di atas grid, di bawah pil/
   banner/cip kontrol z-4+) — bingkai putih tipis menandai area yang tersimpan. */
.aspect-guide { position: absolute; inset: 0; pointer-events: none; z-index: 3; }
.ag-dim { position: absolute; background: rgba(0,0,0,.55); }
.ag-keep { position: absolute; border: 1.5px solid rgba(255,255,255,.7); border-radius: 2px; box-shadow: 0 0 0 1px rgba(0,0,0,.3); }
/* Chip rasio di kolom rana — kembar .timerchip, ketuk = ganti rasio. */
.aspectchip { display: inline-flex; align-items: center; gap: 5px; min-height: 26px; padding: 0 10px; border-radius: 999px; background: rgba(0,0,0,.6); color: #fff; font-size: 12px; font-weight: 700; border: 1px solid rgba(255,255,255,.25); cursor: pointer; }


/* ============================================================
   R95: rem sinkronisasi + ganti workspace + bagikan ke aplikasi
   ============================================================ */
/* banner rem Berhenti — senada offline (R70) tapi aksen netral-hijau
   (menandakan pilihan sadar, bukan gangguan jaringan) */
.syncban { border-left-color: var(--ok); }
.syncban .offban-dot { background: var(--ok); animation: none; }
/* baris workspace di Pengaturan → Akun: nama+kode kiri, aksi kanan */
.kv.wsline { align-items: center; padding: 6px 0; border-bottom: 1px solid var(--line); }
.kv.wsline:last-of-type { border-bottom: 0; }


/* ============================================================
   R96+R97: KEYBOARD NYAMAN (tinggi + melayang) + TAHAN KARTU
   (CINCIN PROGRES 1-2,5 DTK → QUICK LOOK + AKSI CEPAT)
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

/* --- (C) cincin progres tahan — TERLIHAT & mengisi 1→2,5 dtk di titik tekan --- */
.holdring { position: fixed; z-index: 80; transform: translate(-50%, -50%); pointer-events: none; }
.holdring svg { display: block; transform: rotate(-90deg); }
.hr-bg { fill: rgba(0, 0, 0, .30); stroke: rgba(255, 255, 255, .35); stroke-width: 4; }
.hr-fg { fill: none; stroke: var(--accent); stroke-width: 4; stroke-linecap: round; }

/* --- R97: Quick Look yang BERTAHAN (tahan kartu 2,5 dtk) — latar penutup
   (ketuk = tutup), deret aksi cepat ala menu klik-kanan (iOS-style), tombol ✕ --- */
.qlkbg { position: fixed; inset: 0; z-index: 79; background: rgba(0, 0, 0, .28); animation: qlkIn .14s ease-out; }
.qlk { z-index: 80; }
.qlk-acts { display: flex; flex-direction: column; gap: 4px; padding: 6px 2px 2px; }
.qlk-act { display: flex; align-items: center; gap: 10px; min-height: 40px; padding: 0 12px; border-radius: calc(var(--r-m) - 4px); background: var(--surface-2); color: var(--text); border: 1px solid var(--line); font-size: var(--fs-s); font-weight: 700; text-align: left; touch-action: manipulation; }
.qlk-act:active { background: var(--accent-fill); color: var(--on-accent); border-color: var(--accent-fill); }
.qlk-act svg { flex: 0 0 auto; opacity: .9; }
.qlk-x { position: absolute; top: 6px; right: 6px; width: 34px; height: 34px; display: inline-flex; align-items: center; justify-content: center; padding: 0; border-radius: 999px; background: rgba(0, 0, 0, .45); color: #fff; border: 1px solid rgba(255, 255, 255, .28); touch-action: manipulation; }
.qlk-x:active { background: rgba(0, 0, 0, .7); }
R97_CSS_EOF

cat > src/lib/photos.ts <<'R97_PHOTOS_EOF'
import { uniqueFilename, sanitizeSegment } from '../../shared/filename';
import { canTransition, type PhotoState } from '../../shared/states';
import { validateActivity, validateClass, validateName, validateNameOrEmpty, validateNote, validateExtraNames, nameKey, MAX_PHOTO_BYTES, MAX_VIDEO_BYTES } from '../../shared/validation';
import { deleteBlob, getBlob, putBlob } from './blobstore';
import { emitChange, getDb, getPhoto, listChildren, listPhotos, putChild, putPhoto, putThumb, getThumb, touchThumbUse } from './db';
import { planBulkEdit, type BulkEdit } from './bulk';
import { buildFrameFilename } from './frameName';
import { api } from './api';
import type { PhotoRec } from './types';
import { kick, noteCapture } from './sync';
import { buildZip, type ZipEntry } from './zip';
import { loadDevice } from './settings';
import { maybeAutoDownload } from './autodownload'; // R97: simpan paralel — unduh otomatis ke perangkat (saklar per perangkat)
import { blobToFile, shareFiles, type ShareOutcome, type ShareResult } from './share';
import { compressImage, compressVideo, firstFrameBlob, tierSpec } from './compression';
import { heicToJpeg, isHeicFile } from './heic'; // R52: HEIC iPhone → JPEG otomatis (WASM self-hosted)
import { IMPORT_AUDIO_MIMES, normalizeAudioMime } from './audiostudio';

export async function setState(r: PhotoRec, to: PhotoState, patch: Partial<PhotoRec> = {}): Promise<PhotoRec> {
  if (!canTransition(r.state, to)) throw new Error(`Transisi tidak valid: ${r.state} -> ${to}`);
  const next = { ...r, ...patch, state: to };
  await putPhoto(next);
  return next;
}

export async function makeThumb(blob: Blob): Promise<Blob | null> {
  try {
    const bmp = await createImageBitmap(blob);
    const s = 240 / Math.max(bmp.width, bmp.height);
    const c = document.createElement('canvas');
    c.width = Math.max(1, Math.round(bmp.width * s)); c.height = Math.max(1, Math.round(bmp.height * s));
    c.getContext('2d')!.drawImage(bmp, 0, 0, c.width, c.height);
    bmp.close();
    return await new Promise((res) => c.toBlob((b) => res(b), 'image/jpeg', 0.7));
  } catch { return null; }
}

/** Batas ukuran berkas audio yang diimpor (harus sama dengan batas server R20). */
const MAX_AUDIO_IMPORT_BYTES = 50_000_000;

/** Menyimpan hasil jepretan/rekaman sebagai draft lokal. Melempar error bila GAGAL (UI harus jujur). */
export async function saveDraft(accountId: string, blob: Blob, activityName: string, kind: 'photo' | 'video' | 'audio' = 'photo', poster?: Blob): Promise<PhotoRec> {
  const id = crypto.randomUUID();
  const loc = await putBlob(id, blob);
  const t = Date.now();
  const dev = loadDevice();
  const rec: PhotoRec = {
    id, accountId, kind, childName: '', className: '', activityName, capturedAt: t, savedAt: t,
    mime: (blob.type || (kind === 'video' ? 'video/webm' : kind === 'audio' ? 'audio/webm' : 'image/jpeg')).split(';')[0],
    size: blob.size, filename: '',
    deviceId: dev.id, deviceLabel: dev.label,
    state: 'needs_review', loc, attempts: 0, nextRetryAt: 0,
  };
  try { await putPhoto(rec); } catch (e) { await deleteBlob(id, loc); throw e; }
  noteCapture(); // R86: tunda unggah otomatis 12 dtk — pratinjau kamera stabil dulu
  // R97: SIMPAN PARALEL — bila saklar aktif di perangkat ini (Pengaturan),
  // berkas yang sama ikut TERUNDUH ke penyimpanan perangkat (untuk disunting
  // di aplikasi lain). Kegagalan unduhan TIDAK pernah menggagalkan penyimpanan
  // internal — media tetap aman di dalam Ocami.
  try { maybeAutoDownload(blob, kind); } catch { /* unduhan paralel gagal — media tetap aman di aplikasi */ }
  if (kind === 'video') {
    if (poster) await putThumb(id, poster).catch(() => {});
  } else if (kind === 'audio') {
    // Rilis 20: audio tidak punya thumbnail — sengaja dilewati.
  } else {
    const th = await makeThumb(blob);
    if (th) await putThumb(id, th).catch(() => {});
  }
  return rec;
}

export interface Meta { childName: string; className: string; activityName: string; note?: string; extraNames?: string[] } // R47: foto bersama

export function checkMeta(m: Meta, nameRequired = true): { ok: true; v: Meta } | { ok: false; error: string } {
  const n = nameRequired ? validateName(m.childName) : validateNameOrEmpty(m.childName);
  if (!n.ok) return n;
  const k = validateClass(m.className); if (!k.ok) return k;
  const a = validateActivity(m.activityName); if (!a.ok) return a;
  const nt = validateNote(m.note); if (!nt.ok) return nt;
  const ex = validateExtraNames(m.extraNames, n.value); if (!ex.ok) return ex; // R47
  return { ok: true, v: { childName: n.value, className: k.value, activityName: a.value, note: nt.value, extraNames: ex.value } };
}

async function rememberChild(accountId: string, name: string, className: string) {
  if (!name) return;
  const key = nameKey(name);
  const existing = (await listChildren(accountId)).find((c) => nameKey(c.name) === key);
  const t = Date.now();
  await putChild(existing
    ? { ...existing, name, className: className || existing.className, lastUsedAt: t }
    : { id: crypto.randomUUID(), accountId, name, className, createdAt: t, lastUsedAt: t });
}

/** R47: semua anak dalam foto ikut tercatat di daftar (foto bersama). */
async function rememberChildren(accountId: string, v: Meta) {
  await rememberChild(accountId, v.childName, v.className);
  for (const extra of v.extraNames ?? []) await rememberChild(accountId, extra, '');
}

/** R47: nama file dari meta lengkap (nama utama + tambahan). */
function metaFilename(r: PhotoRec, v: Meta, taken: string[]): string {
  const fileChild = v.childName || r.activityName || 'Dokumentasi';
  return uniqueFilename({ capturedAt: r.capturedAt, offsetMin: new Date(r.capturedAt).getTimezoneOffset(), childName: fileChild, className: v.className, mime: r.mime, extraNames: v.extraNames }, taken);
}

export async function finalizeDraft(id: string, m: Meta, nameRequired = true): Promise<PhotoRec> {
  const r = await getPhoto(id);
  if (!r) throw new Error('Foto tidak ditemukan.');
  const c = checkMeta(m, nameRequired);
  if (!c.ok) throw new Error(c.error);
  const taken = (await listPhotos(r.accountId)).filter((p) => p.id !== id).map((p) => p.filename);
  const filename = metaFilename(r, c.v, taken);
  await rememberChildren(r.accountId, c.v);
  const next = await setState(r, 'ready_to_upload', { ...c.v, filename, savedAt: Date.now(), attempts: 0, nextRetryAt: 0 });
  kick();
  return next;
}

export async function updateMeta(id: string, m: Meta, nameRequired = true): Promise<PhotoRec> {
  const r = await getPhoto(id);
  if (!r) throw new Error('Foto tidak ditemukan.');
  const c = checkMeta(m, nameRequired);
  if (!c.ok) throw new Error(c.error);
  const taken = (await listPhotos(r.accountId)).filter((p) => p.id !== id).map((p) => p.filename);
  const filename = metaFilename(r, c.v, taken);
  await rememberChildren(r.accountId, c.v);
  const next = { ...r, ...c.v, filename, metaDirty: r.state === 'synced' ? true : r.metaDirty };
  await putPhoto(next);
  if (next.metaDirty) kick();
  return next;
}

// ---- R50: bintang favorit (sinkron cloud) + anti-dobel ----

/** R50: bintang favorit — balik nilai starred. Foto yang sudah tersinkron
 *  ditandai metaDirty sehingga mesin sinkron mengirim PATCH (kolom
 *  photos.starred) dan perangkat lain menerimanya lewat feed. Foto yang
 *  masih antre membawa nilainya saat selesai unggah (PATCH susulan). */
export async function toggleStar(id: string): Promise<PhotoRec | null> {
  const r = await getPhoto(id);
  if (!r) return null;
  const next: PhotoRec = { ...r, starred: (r.starred ?? 0) ? 0 : 1, metaDirty: r.state === 'synced' ? true : r.metaDirty };
  await putPhoto(next);
  if (next.metaDirty) kick();
  return next;
}

/** R50: bintang/batal bintang banyak (mode Pilih). Mengembalikan jumlah yang
 *  benar-benar berubah (yang sudah sesuai tidak dihitung, hemat tulis). */
export async function bulkStar(accountId: string, ids: string[], on: boolean): Promise<number> {
  let n = 0;
  for (const id of ids) {
    const r = await getPhoto(id);
    if (!r || r.accountId !== accountId) continue;
    if ((r.starred ?? 0) === (on ? 1 : 0)) continue;
    const next: PhotoRec = { ...r, starred: on ? 1 : 0, metaDirty: r.state === 'synced' ? true : r.metaDirty };
    await putPhoto(next);
    n++;
  }
  if (n) kick();
  return n;
}

// ---- R90: sampah foto (soft delete, sinkron cloud) ----

/** R90: masukkan/keluarkan foto dari sampah. Persis pola toggleStar R50:
 *  foto tersinkron ditandai metaDirty -> mesin sinkron mengirim PATCH
 *  (kolom photos.archived) dan perangkat lain menerima lewat feed
 *  (trigger photos_upd menulis photo_changes otomatis). Item di sampah
 *  TIDAK dihapus: berkas cloud, thumbnail, dan kuota tetap utuh; galeri
 *  utama menyembunyikannya, tampilan Sampah menampilkannya. Hapus
 *  permanen tetap lewat removePhoto (DELETE). Foto yang masih antre
 *  mengikuti nilai ini saat menjadi synced (PATCH susulan). */
export async function setArchived(id: string, on: boolean): Promise<PhotoRec | null> {
  const r = await getPhoto(id);
  if (!r) return null;
  const next: PhotoRec = { ...r, archived: on ? 1 : 0, metaDirty: r.state === 'synced' ? true : r.metaDirty };
  await putPhoto(next);
  if (next.metaDirty) kick();
  return next;
}

/** R90: sampah/pulihkan banyak (mode Pilih). Mengembalikan jumlah yang
 *  benar-benar berubah (pola bulkStar R50). */
export async function bulkArchive(accountId: string, ids: string[], on: boolean): Promise<number> {
  let n = 0;
  for (const id of ids) {
    const r = await getPhoto(id);
    if (!r || r.accountId !== accountId) continue;
    if ((r.archived ?? 0) === (on ? 1 : 0)) continue;
    const next: PhotoRec = { ...r, archived: on ? 1 : 0, metaDirty: r.state === 'synced' ? true : r.metaDirty };
    await putPhoto(next);
    n++;
  }
  if (n) kick();
  return n;
}

/** R50: keputusan anti-dobel untuk foto yang ditahan (dupHold).
 *  send=true  -> "Tetap kirim"  : dupOk=true, antre unggah lanjut.
 *  send=false -> "Lewati"        : uploadSkip=true — foto TETAP AMAN di
 *                perangkat, hanya tidak diunggah ke cloud (bisa dikirim
 *                nanti lewat tombol "Kirim juga ke cloud" di Detail). */
export async function resolveDup(id: string, send: boolean): Promise<PhotoRec | null> {
  const r = await getPhoto(id);
  if (!r || !r.dupHold) return null;
  const next: PhotoRec = send ? { ...r, dupHold: false, dupOk: true } : { ...r, dupHold: false, uploadSkip: true };
  await putPhoto(next);
  if (send) kick();
  return next;
}

/** R50: batalkan "Lewati" — kirim juga ke cloud (dupOk mencegah pemeriksaan
 *  ulang menahan foto yang sudah diputuskan staf). */
export async function unskipUpload(id: string): Promise<PhotoRec | null> {
  const r = await getPhoto(id);
  if (!r || !r.uploadSkip) return null;
  const next: PhotoRec = { ...r, uploadSkip: false, dupOk: true };
  await putPhoto(next);
  kick();
  return next;
}

// ---- Aksi massal ----

export async function bulkEditMeta(accountId: string, ids: string[], edit: BulkEdit): Promise<{ changed: number; skipped: number }> {
  const all = await listPhotos(accountId);
  const { changes, skipped } = planBulkEdit(all, new Set(ids), edit);
  for (const ch of changes) {
    const p = all.find((x) => x.id === ch.id);
    if (!p) continue;
    await putPhoto({ ...p, className: ch.className, activityName: ch.activityName, filename: ch.filename, metaDirty: ch.metaDirty });
  }
  if (changes.some((c) => c.metaDirty)) kick();
  return { changed: changes.length, skipped: skipped.length };
}

export async function bulkRemove(accountId: string, ids: string[]): Promise<{ removed: number; skipped: number }> {
  let removed = 0, skipped = 0;
  for (const id of ids) {
    try { await removePhoto(id); removed++; } catch { skipped++; }
  }
  kick();
  return { removed, skipped };
}

export async function discardDraft(id: string) {
  const r = await getPhoto(id);
  if (!r || r.state !== 'needs_review') return;
  await deleteBlob(id, r.loc);
  await (await getDb()).delete('photos', id);
  emitChange();
}

export async function removePhoto(id: string) {
  const r = await getPhoto(id);
  if (!r) return;
  if (r.state === 'synced') { await setState(r, 'delete_pending'); kick(); return; }
  if (r.state === 'uploading') throw new Error('Sedang diunggah. Coba lagi sebentar lagi.');
  await deleteBlob(id, r.loc);
  await (await getDb()).delete('photos', id);
  emitChange();
}

export async function downloadFull(r: PhotoRec): Promise<Blob | null> {
  const local = await getBlob(r.id, r.loc);
  if (local) return local;
  if (r.state !== 'synced') return null;
  const blob = await api.fetchContent(r.id);
  const loc = await putBlob(r.id, blob);
  const cur = await getPhoto(r.id);
  if (cur && cur.state === 'synced') await putPhoto({ ...cur, loc });
  return blob;
}

// ---- Ekspor frame video → foto ----

export async function exportVideoFrame(src: PhotoRec, atTime: number, videoEl?: HTMLVideoElement | null): Promise<PhotoRec> {
  let ownUrl: string | null = null;
  try {
    let v: HTMLVideoElement;
    if (videoEl && videoEl.readyState >= 2) {
      v = videoEl;
    } else {
      const local = await getBlob(src.id, src.loc).catch(() => null);
      const full = local ?? (src.state === 'synced' ? await api.fetchContent(src.id) : null);
      if (!full) throw new Error('Video tidak tersedia. Periksa koneksi lalu coba lagi.');
      const el = document.createElement('video');
      ownUrl = URL.createObjectURL(full);
      el.src = ownUrl; el.muted = true; el.playsInline = true; el.preload = 'auto';
      await new Promise<void>((res, rej) => {
        const to = setTimeout(() => rej(new Error('Video terlalu lama dibaca.')), 30_000);
        el.onloadeddata = () => { clearTimeout(to); res(); };
        el.onerror = () => { clearTimeout(to); rej(new Error('Video tidak dapat dibaca.')); };
      });
      v = el;
    }
    const dur = v.duration;
    const t = Number.isFinite(dur) ? Math.max(0, Math.min(atTime || 0, Math.max(0, dur - 0.05))) : Math.max(0, atTime || 0);
    if (t > 0 && Math.abs(v.currentTime - t) > 0.01) {
      await new Promise<void>((res) => {
        let done = false;
        const fin = () => { if (done) return; done = true; v.removeEventListener('seeked', fin); res(); };
        v.addEventListener('seeked', fin);
        v.currentTime = t;
        setTimeout(fin, 1500);
      });
    }
    if (!v.videoWidth || !v.videoHeight) throw new Error('Frame video tidak dapat dibaca.');
    const c = document.createElement('canvas');
    c.width = v.videoWidth; c.height = v.videoHeight;
    c.getContext('2d')!.drawImage(v, 0, 0);
    const jpeg = await new Promise<Blob | null>((res) => c.toBlob(res, 'image/jpeg', tierSpec().jpegQ));
    if (!jpeg) throw new Error('Gagal mengubah frame menjadi gambar.');

    const id = crypto.randomUUID();
    const loc = await putBlob(id, jpeg);
    const taken = (await listPhotos(src.accountId)).map((p) => p.filename);
    const filename = buildFrameFilename({
      capturedAt: src.capturedAt,
      offsetMin: new Date(src.capturedAt).getTimezoneOffset(),
      childName: src.childName || src.activityName || 'Dokumentasi',
      className: src.className,
    }, taken);
    const rec: PhotoRec = {
      id, accountId: src.accountId, kind: 'photo',
      childName: src.childName, className: src.className, activityName: src.activityName, note: src.note ?? '',
      capturedAt: src.capturedAt, savedAt: Date.now(),
      mime: 'image/jpeg', size: jpeg.size, filename,
      deviceId: src.deviceId, deviceLabel: src.deviceLabel,
      state: 'ready_to_upload', loc, attempts: 0, nextRetryAt: 0,
    };
    try { await putPhoto(rec); } catch (e) { await deleteBlob(id, loc); throw e; }
    const th = await makeThumb(jpeg);
    if (th) await putThumb(id, th).catch(() => {});
    kick();
    return rec;
  } finally {
    if (ownUrl) setTimeout(() => URL.revokeObjectURL(ownUrl!), 5000);
  }
}

// ---- Thumbnail ----
const inflight = new Map<string, Promise<Blob | null>>();
let active = 0;
const waiters: Array<() => void> = [];
async function slot() { if (active >= 4) await new Promise<void>((r) => waiters.push(r)); active++; }
function free() { active--; waiters.shift()?.(); }
export function ensureThumb(id: string, allowFull = false): Promise<Blob | null> {
  let p = inflight.get(id);
  if (!p) {
    p = (async () => {
      const have = await getThumb(id);
      if (have) { touchThumbUse(id).catch(() => {}); return have; }
      const rec = await getPhoto(id).catch(() => null);
      // Rilis 20: hanya FOTO yang digurat jadi thumbnail — video pakai poster, audio tidak punya.
      if (rec && rec.loc !== 'none' && rec.kind === 'photo') {
        const fb = await getBlob(rec.id, rec.loc).catch(() => null);
        const t2 = fb ? await makeThumb(fb) : null;
        if (t2) { await putThumb(id, t2).catch(() => {}); touchThumbUse(id).catch(() => {}); return t2; }
      }
      if (!navigator.onLine) return null;
      await slot();
      try {
        let b = await api.fetchThumb(id);
        if (!b && allowFull && rec && rec.kind === 'photo') {
          const full = await api.fetchContent(id).catch(() => null);
          b = full ? await makeThumb(full) : null;
          if (b) api.putThumb(id, b).catch(() => {});
        }
        if (b) { await putThumb(id, b).catch(() => {}); touchThumbUse(id).catch(() => {}); }
        return b;
      } finally { free(); }
    })().finally(() => inflight.delete(id));
    inflight.set(id, p);
  }
  return p;
}

// ---- Tembolok ekspor (RAM, 10 menit) ----
// Supaya tombol Bagikan yang ditekan ulang tidak menunggu unduhan lagi:
// browser hanya memberi ±5 detik sejak klik sampai panel berbagi terbuka.
const exportCache = new Map<string, { blob: Blob; at: number }>();
const EXPORT_TTL = 10 * 60_000;
const EXPORT_MAX_BYTES = 150_000_000;
function cacheGet(id: string): Blob | null {
  const e = exportCache.get(id);
  if (!e) return null;
  if (Date.now() - e.at > EXPORT_TTL) { exportCache.delete(id); return null; }
  return e.blob;
}
function cachePut(id: string, blob: Blob) {
  exportCache.set(id, { blob, at: Date.now() });
  let total = 0;
  for (const e of exportCache.values()) total += e.blob.size;
  while (total > EXPORT_MAX_BYTES && exportCache.size > 1) {
    const oldest = [...exportCache.entries()].sort((a, b) => a[1].at - b[1].at)[0];
    if (!oldest) break;
    total -= oldest[1].blob.size;
    exportCache.delete(oldest[0]);
  }
}

export async function blobForExport(r: PhotoRec): Promise<Blob | null> { // R93: diekspor — Quick Look galeri memuat ASLI agar pratinjau tajam
  const c = cacheGet(r.id);
  if (c) return c;
  const local = await getBlob(r.id, r.loc);
  if (local) { cachePut(r.id, local); return local; }
  if (r.state === 'synced') {
    const b = await api.fetchContent(r.id).catch(() => null);
    if (b) cachePut(r.id, b);
    return b;
  }
  return null;
}

/** Siapkan berkas di latar belakang (dipanggil saat detail dibuka) — agar menekan
 *  "Bagikan" terjadi seketika dan izin 5 detik browser tidak hangus.
 *  Berkas besar (>25 MB, video) sengaja tidak di-prefetch demi RAM HP. */
export function prefetchExportBlob(r: PhotoRec) {
  if (r.size > 25_000_000) return;
  void blobForExport(r).catch(() => {});
}

export async function exportPhoto(r: PhotoRec): Promise<boolean> {
  const blob = await blobForExport(r).catch(() => null);
  if (!blob) return false;
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url; a.download = r.filename || `draft_${r.id}.webm`;
  document.body.appendChild(a); a.click(); a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 10_000);
  return true;
}

// ---- Bagikan (Web Share → WhatsApp dsb.) ----

const extFor = (r: PhotoRec) => (r.mime === 'video/webm' ? 'webm' : r.mime === 'video/mp4' ? 'mp4' : r.mime === 'image/png' ? 'png'
  : r.mime === 'audio/wav' || r.mime === 'audio/x-wav' ? 'wav' : r.mime === 'audio/webm' ? 'webm' : r.mime === 'audio/mp4' ? 'm4a'
    : r.mime === 'audio/mpeg' || r.mime === 'audio/mp3' ? 'mp3' : r.mime === 'audio/ogg' || r.mime === 'audio/x-ogg' ? 'ogg' : 'jpg');

/** Bagikan SATU foto/video (berkas asli + label MIME dari catatan kita) ke aplikasi lain. */
export async function sharePhoto(r: PhotoRec): Promise<ShareOutcome> {
  const blob = await blobForExport(r).catch(() => null);
  if (!blob) return { result: 'failed', error: 'no-blob' };
  const file = blobToFile(blob, r.filename || `media_${r.id}.${extFor(r)}`, r.mime);
  return shareFiles([file]);
}

/** Bagikan banyak foto/video sekaligus (maks 10 berkas). */
export async function shareSelected(recs: PhotoRec[]): Promise<{ ok: number; failed: number; outcome: ShareOutcome }> {
  const list = recs.slice(0, 10);
  const files: File[] = [];
  let failed = 0;
  for (const r of list) {
    const blob = await blobForExport(r).catch(() => null);
    if (blob) files.push(blobToFile(blob, r.filename || `media_${r.id}.${extFor(r)}`, r.mime));
    else failed++;
  }
  if (!files.length) return { ok: 0, failed, outcome: { result: 'failed', error: 'no-blob' } };
  const outcome = await shareFiles(files);
  if (outcome.result !== 'shared') return { ok: 0, failed: failed + files.length, outcome };
  return { ok: files.length, failed, outcome };
}

export async function clearSyncedLocal(accountId: string): Promise<number> {
  let n = 0;
  for (const p of await listPhotos(accountId)) {
    if (p.state !== 'synced' || p.loc === 'none' || p.metaDirty) continue;
    await deleteBlob(p.id, p.loc, true);
    await putPhoto({ ...p, loc: 'none' });
    n++;
  }
  return n;
}

function saveBlob(blob: Blob, name: string) {
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url; a.download = name;
  document.body.appendChild(a); a.click(); a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 30_000);
}

// ---- CSV manifest ----
function csvField(v: string | number): string {
  const s = String(v ?? '');
  return /[",\n;]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s;
}
function manifestCsv(items: PhotoRec[]): Blob {
  const head = ['nama_file', 'jenis', 'nama_anak', 'kelas', 'project', 'catatan', 'waktu_ambil', 'perangkat', 'status', 'ukuran_bytes'];
  const lines = [head.join(',')];
  for (const p of items) {
    lines.push([p.filename, p.kind, p.childName, p.className, p.activityName, p.note ?? '', new Date(p.capturedAt).toLocaleString('id-ID'),
      p.deviceLabel || p.deviceId.slice(0, 8), p.state, p.size].map(csvField).join(','));
  }
  return new Blob(['\uFEFF' + lines.join('\r\n')], { type: 'text/csv;charset=utf-8' });
}

export interface ExportOpts {
  project?: string;
  folders?: boolean;
  where?: (p: PhotoRec) => boolean;
  /** 'share' = kirim ZIP lewat panel berbagi (WhatsApp dsb.); 'download' (bawaan) = unduh berkas. */
  deliver?: 'download' | 'share';
}

/** Ekspor sebagai ZIP + CSV manifest, 40 item per berkas. Termasuk yang hanya ada di cloud.
 *  deliver:'share' — ZIP yang terkumpul (maks 4 berkas / 200 MB) dibagikan sekali;
 *  sisanya otomatis diunduh sebagai cadangan. */
export async function exportAllZip(accountId: string, onProgress: (done: number, total: number) => void, opts: ExportOpts = {}): Promise<{ ok: number; failed: number; share?: ShareResult }> {
  let list = (await listPhotos(accountId)).filter((p) => p.state !== 'delete_pending' && p.filename);
  if (opts.project !== undefined) list = list.filter((p) => p.activityName === opts.project);
  if (opts.where) list = list.filter(opts.where);
  list = list.reverse();
  const stamp = new Date().toISOString().slice(0, 10).replace(/-/g, '');
  const base = opts.project === undefined
    ? `sekolah-lens_${stamp}`
    : `sekolah-lens_${sanitizeSegment(opts.project || 'tanpa-project', 40)}_${stamp}`;
  const BATCH = 40;
  const wantShare = opts.deliver === 'share';
  const zips: File[] = [];
  let zipBytes = 0;
  let ok = 0, failed = 0;
  for (let i = 0; i < list.length; i += BATCH) {
    const part = list.slice(i, i + BATCH);
    const entries: ZipEntry[] = [];
    for (const p of part) {
      const blob = await blobForExport(p).catch(() => null);
      if (blob) {
        const folder = opts.folders ? `${sanitizeSegment(p.className || 'Tanpa_Kelas', 12, 'Tanpa_Kelas')}/` : '';
        entries.push({ name: `${folder}${p.filename}`, data: blob, mtime: p.capturedAt });
        ok++;
      } else failed++;
      onProgress(ok + failed, list.length);
    }
    if (entries.length) {
      const zipBlob = await buildZip([...entries, { name: 'daftar-foto.csv', data: manifestCsv(part), mtime: Date.now() }]);
      const zipName = `${base}_bagian${Math.floor(i / BATCH) + 1}.zip`;
      if (wantShare && zips.length < 4 && zipBytes + zipBlob.size <= 200_000_000) {
        zips.push(blobToFile(zipBlob, zipName, 'application/zip'));
        zipBytes += zipBlob.size;
      } else {
        saveBlob(zipBlob, zipName);
      }
      await new Promise((r) => setTimeout(r, 800));
    }
  }
  if (zips.length) {
    const out = await shareFiles(zips);
    if (out.result !== 'shared' && out.result !== 'cancelled') {
      for (const f of zips) saveBlob(f, f.name); // gagal/tak didukung → unduh agar data tetap sampai
    }
    return { ok, failed, share: out.result };
  }
  return { ok, failed };
}

/** Impor berkas dari luar (WhatsApp/galeri) → diproses seperti hasil kamera:
 *  foto dikompres di perangkat sesuai tingkat workspace (EXIF hilang), video opsional dikompres ulang,
 *  audio disimpan apa adanya (Rilis 20 — tanpa kompresi, mime dinormalisasi). */
export async function importMediaFile(
  accountId: string, file: File, activityName: string,
  opts: { compressVideo: boolean; onProgress?: (pct: number, label: string) => void },
): Promise<{ rec: PhotoRec; notes: string[] }> {
  const notes: string[] = [];
  const isImage = file.type.startsWith('image/');
  const isVideo = file.type.startsWith('video/');
  const isAudio = file.type.startsWith('audio/');
  if (!isImage && !isVideo && !isAudio) throw new Error('Hanya foto, video, dan audio yang dapat diimpor.');
  if (isImage && file.size > 40_000_000) throw new Error('Foto terlalu besar (maks 40 MB sebelum diproses).');
  if (isVideo && file.size > MAX_VIDEO_BYTES) throw new Error(`Video terlalu besar (maks ${Math.floor(MAX_VIDEO_BYTES / 1e6)} MB).`);
  if (isAudio) {
    const mime = normalizeAudioMime(file.type);
    if (!IMPORT_AUDIO_MIMES.includes(mime)) {
      throw new Error(`Format audio "${mime || 'tidak dikenal'}" belum didukung — gunakan WAV, MP3, M4A/MP4, OGG, atau WebM.`);
    }
    if (file.size > MAX_AUDIO_IMPORT_BYTES) throw new Error(`Audio terlalu besar (maks ${Math.floor(MAX_AUDIO_IMPORT_BYTES / 1e6)} MB).`);
    opts.onProgress?.(60, 'menyimpan audio');
    const blob = new Blob([file], { type: mime }); // normalisasi mime agar cocok dengan server
    notes.push('Audio disimpan tanpa kompresi.');
    opts.onProgress?.(95, 'menyimpan');
    const rec = await saveDraft(accountId, blob, activityName, 'audio');
    return { rec, notes };
  }
  if (isImage) {
    let img: Blob = file;
    // R52: HEIC (iPhone) tidak terbaca createImageBitmap di Android/Chrome —
    // ubah dulu jadi JPEG di perangkat (dekode natif bila bisa, kalau tidak
    // pengubah WASM self-hosted /heic/libheif-bundle.mjs ±1,5 MB sekali muat).
    if (await isHeicFile(file)) {
      opts.onProgress?.(8, 'mengubah HEIC');
      try {
        img = await heicToJpeg(file, 0.95, (s) => opts.onProgress?.(8, s));
        notes.push('Foto HEIC iPhone diubah otomatis menjadi JPEG di perangkat ini (pengubah diunduh sekali, foto tidak dikirim ke mana pun).');
      } catch (e: any) {
        throw new Error(`Gagal membaca foto HEIC: ${e?.message ?? 'tidak diketahui'} — coba ubah ke JPG di aplikasi Kamera/iPhone, atau kirim lewat WhatsApp (otomatis jadi JPEG).`);
      }
    }
    opts.onProgress?.(20, 'memproses foto');
    const blob = await compressImage(img);
    if (blob.size > MAX_PHOTO_BYTES) throw new Error('Foto tetap lebih dari 25 MB setelah diproses — gunakan berkas lebih kecil.');
    opts.onProgress?.(80, 'menyimpan');
    const rec = await saveDraft(accountId, blob, activityName);
    return { rec, notes };
  }
  let blob: Blob = file;
  if (opts.compressVideo) {
    const r = await compressVideo(file, (p) => opts.onProgress?.(p, `mengompres video ${p}%`));
    blob = r.blob;
    if (!r.audioKept) notes.push('Audio tidak dapat ikut dikompres (kebijakan browser) — video tersimpan tanpa suara.');
  } else {
    notes.push('Video disimpan tanpa kompresi.');
  }
  if (blob.size > MAX_VIDEO_BYTES) throw new Error(`Video tetap lebih dari ${Math.floor(MAX_VIDEO_BYTES / 1e6)} MB setelah diproses.`);
  const poster = await firstFrameBlob(blob);
  opts.onProgress?.(95, 'menyimpan');
  const rec = await saveDraft(accountId, blob, activityName, 'video', poster ?? undefined);
  return { rec, notes };
}
R97_PHOTOS_EOF

cat > src/screens/SettingsScreen.tsx <<'R97_SETSCR_EOF'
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
          {/* R97: simpan paralel — unduh otomatis ke perangkat (saklar per perangkat, default mati) */}
          <div className="panel">
            <b>Simpan paralel — unduh otomatis ke perangkat (per perangkat ini)<InfoDot title="Simpan paralel (unduh otomatis)" text={'Bila aktif, setiap foto/video/suara BARU yang diambil dari perangkat ini tetap tersimpan di aplikasi Ocami seperti biasa, DAN berkas yang sama otomatis TERUNDUH ke penyimpanan perangkat (folder Unduhan) seketika setelah diambil — siap dibuka atau disunting di aplikasi lain. Untuk staf yang diperintahkan atasan memotret/merekam pakai Ocami lalu mengedit di aplikasi pihak ketiga: tidak perlu lagi buka galeri lalu unduh satu-satu secara manual. Ambilan LAMA tidak diunduh ulang. Matikan bila penyimpanan perangkat sempit.'} /></b>
            <label className="row" style={{ marginTop: 8, gap: 8, alignItems: 'center', cursor: 'pointer' }}>
              <input type="checkbox" checked={settings.parallelSave} onChange={(e) => setSettings({ parallelSave: e.target.checked })} aria-label="Aktifkan unduh otomatis hasil ambilan ke perangkat" />
              <span>Foto / video / suara baru ikut terunduh otomatis ke perangkat</span>
            </label>
            <p className="hint" style={{ marginTop: 8 }}>
              Unduhan masuk folder <b>Unduhan</b> perangkat dengan nama ringkas <b>ocami_foto_YYYYMMDD_jammenit.ext</b> —
              sengaja tidak memuat nama anak/kegiatan (draf baru belum dinamai saat diambil; penamaan lengkap tetap dikerjakan di Ocami).
              Penyimpanan di dalam aplikasi Ocami tidak pernah terganggu bila unduhan gagal.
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
R97_SETSCR_EOF

cat > src/lib/quicklook.ts <<'R97_QK_EOF'
// R59: Quick Look — tahan kartu foto di kisi galeri untuk pratinjau cepat.
// R93: ala Finder Mac — kartu KECIL yang tampil selama jari masih menahan
// kartu; video ikut diintip (diputar langsung, senyap).
// R97 (klarifikasi perilaku staf 2026-11-24 — "begini behaviournya"):
// menahan kartu foto/video kini BERFASE di titik tekan —
//   0    – 0,4 dtk : ketukan biasa (buka Detail) — ketukan cepat tak berubah.
//   0,4  – 1   dtk : menahan; belum ada visual apa pun.
//   1    – 2,5 dtk : CINCIN PROGRES terlihat & mengisi di titik tekan.
//   LEPAS < 2,5 dtk (setelah 0,4 dtk) : menu konteks biasa (klik-kanan)
//                    muncul di titik lepas.
//   2,5 dtk        : cincin PENUH -> QUICK LOOK TERBUKA — pratinjau besar +
//                    tombol aksi cepat yang sama dengan menu klik-kanan
//                    (Buka / Ubah nama / Bagikan / Salin ke papan / Unduh) —
//                    dan BERTAHAN walau jari diangkat (ditutup lewat ketuk
//                    latar / tombol ✕ / Esc), ala menu tekan-lama iOS.
// Geser > 12px sebelum 0,4 dtk = maksud menggulir (batal seluruhnya).
// Ambang waktu & keputusan dipisah dari komponen supaya bisa diuji unit
// (tests/quicklook.test.ts + tests/r97-lapangan.test.ts); komponen
// tinggal memakai angka & fungsi ini.
export const PEEK_MS = 400; // tahan 0,4 detik -> bukan ketukan lagi (ketukan dibatalkan; tahanan dimulai)
export const PEEK_RING_MS = 1000; // cincin progres MULAI terlihat & mengisi (staf: "form one second to two half second")
export const PEEK_QUICK_MS = 2500; // cincin penuh -> Quick Look + aksi cepat TERBUKA (bertahan walau jari diangkat)
export const PEEK_MOVE_PX = 12; // jari bergeser > 12px sebelum 0,4 dtk = maksud menggulir, batal
export const PEEK_DRIFT_PX = 26; // menahan lalu bergeser > 26px = batal (dianggap menggulir)

/** Fase hasil menahan (ms = lama jari menekan kartu). Murni.
 *  'tap'  : ketukan biasa — buka Detail (perilaku lama tetap jalan).
 *  'menu' : lepas di rentang ini -> menu konteks biasa (klik-kanan).
 *  'quick': sudah mencapai ambang Quick Look — pratinjau terbuka & bertahan. */
export type HoldPhase = 'tap' | 'menu' | 'quick';
export function holdPhase(ms: number): HoldPhase {
  const t = Number.isFinite(ms) ? ms : 0;
  if (t < PEEK_MS) return 'tap';
  if (t < PEEK_QUICK_MS) return 'menu';
  return 'quick';
}

/** Isi cincin progres 0..1 — 0 sebelum PEEK_RING_MS, mengisi proporsional,
 *  1 tepat di PEEK_QUICK_MS. Murni. */
export function ringPct(elapsedMs: number): number {
  const t = Number.isFinite(elapsedMs) ? elapsedMs : 0;
  if (t >= PEEK_QUICK_MS) return 1;
  if (t <= PEEK_RING_MS) return 0;
  return (t - PEEK_RING_MS) / (PEEK_QUICK_MS - PEEK_RING_MS);
}

/** Boleh menahan-untuk-Quick-Look? FOTO dan VIDEO (lapangan 2026-11-23:
 *  "quick look selama jari masih menahan gambar atau video"), bukan saat
 *  mode pilih-banyak, dan bukan mouse (PC sudah punya klik kanan + klik
 *  biasa membuka Detail). Audio tetap lewat Detail. */
export function peekAllowed(kind: 'photo' | 'video' | 'audio', selMode: boolean, pointerType: string): boolean {
  return (kind === 'photo' || kind === 'video') && !selMode && pointerType !== 'mouse';
}
R97_QK_EOF

cat > tests/quicklook.test.ts <<'R97_QKT_EOF'
import { describe, expect, it } from 'vitest';
import {
  PEEK_DRIFT_PX, PEEK_MOVE_PX, PEEK_MS, PEEK_QUICK_MS, PEEK_RING_MS,
  holdPhase, peekAllowed, ringPct,
} from '../src/lib/quicklook';

describe('peekAllowed (gerbang tahan kartu — foto ATAU video + sentuhan/pen, bukan mode pilih)', () => {
  it('foto + sentuhan = boleh', () => {
    expect(peekAllowed('photo', false, 'touch')).toBe(true);
  });
  it('foto + pena stylus = boleh', () => {
    expect(peekAllowed('photo', false, 'pen')).toBe(true);
  });
  it('R93: video + sentuhan = boleh (diputar langsung, senyap — lapangan 2026-11-23)', () => {
    expect(peekAllowed('video', false, 'touch')).toBe(true);
  });
  it('R93: video + pena = boleh', () => {
    expect(peekAllowed('video', false, 'pen')).toBe(true);
  });
  it('audio tidak diintip (tetap lewat Detail)', () => {
    expect(peekAllowed('audio', false, 'touch')).toBe(false);
  });
  it('mode pilih-banyak: tahan lama tidak memicu apa pun (ketuk = pilih)', () => {
    expect(peekAllowed('photo', true, 'touch')).toBe(false);
    expect(peekAllowed('video', true, 'touch')).toBe(false);
  });
  it('mouse tidak diintip (klik = buka Detail, klik kanan = menu — PC tak berubah)', () => {
    expect(peekAllowed('photo', false, 'mouse')).toBe(false);
    expect(peekAllowed('video', false, 'mouse')).toBe(false);
  });
});

describe('R97: ambang waktu tahan kartu (klarifikasi staf — "form one second to two half second")', () => {
  it('ketukan (<0,4 dtk) tetap ketukan; 0,4 dtk = tahanan dimulai', () => {
    expect(PEEK_MS).toBe(400);
    expect(holdPhase(399)).toBe('tap');
    expect(holdPhase(400)).toBe('menu'); // 0,4 dtk tercapai — bukan ketukan lagi
  });
  it('cincin mulai terlihat di 1 dtk dan penuh tepat di 2,5 dtk', () => {
    expect(PEEK_RING_MS).toBe(1000);
    expect(PEEK_QUICK_MS).toBe(2500);
    expect(PEEK_RING_MS).toBeGreaterThan(PEEK_MS);
    expect(PEEK_QUICK_MS).toBeGreaterThan(PEEK_RING_MS);
  });
  it('lepas sebelum 2,5 dtk = menu konteks biasa (klik-kanan)', () => {
    expect(holdPhase(700)).toBe('menu');
    expect(holdPhase(2499)).toBe('menu');
  });
  it('mencapai 2,5 dtk = Quick Look + aksi cepat TERBUKA', () => {
    expect(holdPhase(2500)).toBe('quick');
    expect(holdPhase(5000)).toBe('quick');
  });
  it('nilai liar/negatif tak meledak (dianggap ketukan/aman)', () => {
    expect(holdPhase(Number.NaN)).toBe('tap');
    expect(holdPhase(-5)).toBe('tap');
  });
  it('ambang gerak wajar: >12px sebelum 0,4 dtk dianggap menggulir, bukan menahan', () => {
    expect(PEEK_MOVE_PX).toBeGreaterThan(0);
    expect(PEEK_MOVE_PX).toBeLessThanOrEqual(20);
  });
  it('menahan lalu bergeser jauh (>26px) = batal (dianggap menggulir)', () => {
    expect(PEEK_DRIFT_PX).toBeGreaterThan(PEEK_MOVE_PX);
    expect(PEEK_DRIFT_PX).toBeLessThanOrEqual(48);
  });
});

describe('R97: ringPct (isi cincin progres 0..1 dari 1 dtk ke 2,5 dtk)', () => {
  it('0 sebelum 1 dtk; mengisi proporsional; 1 tepat di 2,5 dtk', () => {
    expect(ringPct(0)).toBe(0);
    expect(ringPct(500)).toBe(0);
    expect(ringPct(PEEK_RING_MS)).toBe(0);
    const mid = (PEEK_RING_MS + PEEK_QUICK_MS) / 2;
    expect(ringPct(mid)).toBeCloseTo(0.5, 5);
    expect(ringPct(PEEK_QUICK_MS)).toBe(1);
    expect(ringPct(PEEK_QUICK_MS + 999)).toBe(1);
  });
  it('nilai liar/negatif tak meledak (0 = aman)', () => {
    expect(ringPct(Number.NaN)).toBe(0);
    expect(ringPct(-5)).toBe(0);
  });
});
R97_QKT_EOF

cat > src/lib/settings.ts <<'R97_SET_EOF'
export const APP_VERSION = '2.94'; // R97: "TAHAN KARTU -> QUICK LOOK + AKSI CEPAT + SIMPAN PARALEL + ROBUST KEYBOARD" (klarifikasi staf 2026-11-24, murni sisi klien — tanpa D1/manifest/SW/APK): (A) PERILAKU TAHAN KARTU DIKOREKSI sesuai klarifikasi staf ("begini behaviournya"): tahan kartu foto/video -> CINCIN PROGRES terlihat & mengisi dari 1,0 dtk sampai 2,5 dtk di titik tekan; LEPAS SEBELUM 2,5 dtk = menu konteks biasa (klik-kanan) di titik lepas; TAHAN SAMPAI 2,5 dtk (cincin penuh) = QUICK LOOK TERBUKA — pratinjau besar + tombol AKSI CEPAT yang sama dengan menu klik-kanan (Buka / Ubah nama / Bagikan / Salin ke papan / Unduh) — dan BERTAHAN walau jari diangkat (tutup lewat ketuk latar / tombol ✕ / Esc), ala menu tekan-lama iOS; klarifikasi ini MENGGANTIKAN menu lingkar r96 yang tidak pernah jalan; ketukan cepat tetap membuka Detail; geser >12px sebelum 0,4 dtk tetap dianggap menggulir (batal). (B) SIMPAN PARALEL — unduh otomatis ke perangkat: saklar per perangkat di Pengaturan (Settings.parallelSave di 'sl.settings', default MATI) + BARU src/lib/autodownload.ts + pemasang di saveDraft (semua jalur ambilan: foto/video/suara, kamera web & native) — bila aktif, setiap ambilan BARU tetap tersimpan di Ocami seperti biasa DAN berkas yang sama otomatis terunduh ke penyimpanan perangkat (folder Unduhan, nama ocami_foto_YYYYMMDD_jammenit.ext) seketika setelah disimpan — untuk staf yang diperintahkan menyunting hasil di aplikasi pihak ketiga (dulu harus buka galeri lalu unduh manual); kegagalan unduhan TIDAK pernah menggagalkan penyimpanan internal. (C) ROBUST KEYBOARD — GBoard/keyboard Android yang masih lolos ditutup paksa: netralkan sejak POINTERDOWN (tetap dari r96) + PENGAMAT ATRIBUT inputmode (React merender ulang kolom & mengembalikan inputmode -> langsung dinetralkan kembali sebelum sempat difokus) + PENJAGA visualViewport (papan Ocami tidak pernah mengubah ukuran viewport, jadi penyusutan >120px = keyboard OS terbuka -> blur + fokus ulang: keyboard OS tertutup paksa, papan Ocami tetap; maks 3 ulang/kejadian, anti osilasi); setelan tinggi + melayang papan TEKS & PIN bawaan r96 tetap. BARU tests/r97-lapangan.test.ts. Versi 2.92 -> 2.94 (2.93 tidak pernah terdeploy — r96 gagal uji & auto-restore). // R96: "KEYBOARD NYAMAN + MENU LINGKAR" (usulan staf lapangan 2026-11-24): (A) SETELAN PAPAN KETIK — bilah pegangan di atas papan (TEKS & ANGKA/PIN sama): tombol roda gigi membuka panel pengaturan (slider tinggi 18-44 persen tinggi layar + mode Melayang: Ya/Tidak); saat melayang, papan bisa DISERET pegangannya ke mana saja; tersimpan per perangkat (localStorage sl.kbd). (B) MUNCUL SEKETIKA + KEYBOARD ANDROID DIMATIKAN TOTAL — kolom isian dinetralkan (inputmode=none) sejak POINTERDOWN, sebelum fokus lahir, sehingga keyboard OS tak pernah terpanggil; papan Ocami ditampilkan langsung di fase tekan (tak menunggu fokus pointerup); kolom autoFocus yang terlanjur membuka keyboard Android di-blur lalu difokuskan ulang (keyboard OS menutup) — tinggal SATU keyboard di aplikasi ini: papan Ocami. (C) MENU LINGKAR — tahan kartu foto/video: cincin progres mengisi ±2 detik di titik tekan, lalu menu lingkar Buka / Ubah nama / Bagikan / Salin ke papan muncul mengelilinginya; jari TIDAK perlu diangkat: geser ke tombol aksi lalu LEPAS di sana untuk menjalankan; lepas sebelum 2 detik = menu konteks biasa (klik-kanan); lepas di luar tombol = menu tertutup. BARU src/lib/radialmenu.ts (geometri murni) + tests/r96-lapangan.test.ts. Versi 2.92 -> 2.93. Tanpa perubahan D1/manifest/ikon/SW/scope — APK tak perlu dibangun ulang. // // R95: "GANTI WORKSPACE + REM SINKRON + BAGIKAN KE OCAMI" (3 permintaan staf lapangan 2026-11-23, tanpa perubahan D1): (A) GANTI WORKSPACE TANPA KELUAR (Pengaturan->Akun): BARU src/lib/workspaces.ts — daftar workspace per HP (localStorage sl.wslist; kode+nama saja, PIN TIDAK PERNAH disimpan); pindah = login senyap workspace tujuan (PIN tujuan ditanya sekali) lalu sesi baru + gerbang perangkat TETAP lolos (registrasi R63 melekat device_id, bukan akun); pengaman anti-bocor: uploadOne menolak draf accountId<>sesi aktif + tombol Pindah menunggu unggahan berjalan selesai; draf lama aman (IndexedDB per-account). (B) REM SINKRONISASI (Pengaturan->Jaringan; localStorage sl.syncspeed): BARU src/lib/syncspeed.ts — Penuh/Sedang (plus-minus 96 KB/s, bongkah 384 KB + jeda antar-item 1,5 dtk)/Lambat (plus-minus 24 KB/s, bongkah 128 KB + jeda 8 dtk)/Berhenti (nol trafik — kick/run berhenti total, antrean aman, banner global ala offline R70); applySpeedCap murni memperketat uploadPlan R81/R86; putChunked stopCheck -> SyncPausedError -> item kembali ke antrean UTUH; setSpeedKick -> rem dilepas langsung lanjut. (C) BAGIKAN KE OCAMI (Android share target): manifest /api/branding/manifest + share_target (POST /share-inbox multipart, media image/*+video/*); sw.js v+1 menangkap POST -> simpan cache sl-share-inbox (maks 30, kunci share-000.., nama di header x-sl-name) -> redirect 303 ke '/'; BARU src/lib/shareinbox.ts; App.tsx deteksi kotak masuk -> buka Galeri; GalleryScreen onUpload direfaktor jadi importFiles (dipakai 2 pintu) -> jalur impor lama utuh (HEIC R52, kompresi video R40, review penamaan). Versi 2.91 -> 2.92. SW naik versi (share handler). BARU tests/r95-lapangan.test.ts. // R90: "SAMPAH FOTO + EKSPOR XLSX" (paritas ocami — audit #3 2026-11-20: dua fitur kategori-B yang benar-benar hilang; verdict "login_events/audit log TIDAK" ternyata false negative — tabel login_log & audit_events sudah ada & terpakai). (A) SAMPAH (soft delete): D1 0020 photos.archived 0|1 (additif, DEFAULT 0 — tak ada foto lama yang berubah); PATCH /api/photos/:id menerima archived (pola starred R50); trigger photos_upd otomatis menulis photo_changes sehingga SEMUA perangkat menyembunyikan/memulihkan bersamaan (feed membawa archived); GET /api/photos ?archived=1 untuk tampilan Sampah; klien: PhotoRec.archived + mergeRemote hasArchived (pola hasStarred R50) + setArchived/bulkArchive (pola toggleStar/bulkStar R50) + galeri: chip Saring → Sampah, banner Sampah, menu konteks (Masukkan ke Sampah / Pulihkan / Hapus permanen), tombol arsip di Detail, tombol massal di mode Pilih; item sampah tetap tersimpan (berkas + kuota utuh), dikecualikan dari kolase/potong latar/hitungan folder/tautan folder. (B) EKSPOR XLSX: BARU src/lib/xlsx.ts — pembangun .xlsx SUNGGUHAN tanpa dependensi baru (wadah ZIP dipakai ulang dari zip.ts; inline string + angka + kepala tebal via styles.xml + lebar kolom) — dipasang di dasbor admin (laporan workspace + percobaan masuk) berdampingan dengan CSV R51. BARU tests/r90-sampah.test.ts + tests/r90-xlsx.test.ts. Versi 2.86 → 2.87. Tanpa perubahan manifest/ikon/SW/scope. R89: "SUNTING VIDEO DI SEMUA PERANGKAT" (permintaan 2026-11-18: "kasih fitur edit video seperti rotate/cropping seperti foto editor" — fitur R41 TERNYATA sudah ada lengkap: putar/balik/luruskan/pangkas rasio/warna/ukuran, tapi menu R57 disembunyikan TOTAL bila probe H.264 WebCodecs format 'avc' gagal; banyak enkoder hardware Android hanya menerima 'annexb' → pengguna tak pernah melihat fiturnya). FIX 3 LAPIS: (1) probe 'avc'→'annexb' + konversi murni Annex-B→AVCC (splitAnnexbNalus/annexbSampleToAvcc/buildAvcC/avccFromAnnexbSamples — avcC dirakit dari SPS/PPS in-band keyframe) sehingga jalur cepat WebCodecs terbuka di lebih banyak perangkat; (2) BARU encodeVideoEditRealtime — mesin MediaRecorder: canvas.captureStream(30) + suara via MediaElementSource→MediaStreamDestination (tak terdengar keras), mime dinegosiasi MP4→WebM, proses ± selama durasi video, DIBATALKAN lewat AbortSignal — editor jalan di perangkat TANPA WebCodecs sekalipun; (3) menu Sunting video (strip ikon + menu konteks + panel) tampil bila ada salah satu mesin — penyembunyian total R57 dicabut; konversi WebM→MP4 digerbangkan recorderMp4Supported; tombol BATAL tampil saat menyandi (kedua mesin); saveEditedVideo sadar-mime (ekstensi .webm + PhotoRec.mime untuk badge R58). BARU tests/r89-videoedit.test.ts (25 uji). Tanpa perubahan manifest/ikon/SW/scope. R88: "WYSIWYG TERJAMIN — hasil = pratinjau, PASTI" (lapangan 2026-11-18, keluhan KE-3: "pas moto tiba-tiba zoom sendiri, padahal preview wide/luas" — R86+R87 terpasang & tetap salah di perangkat itu). AKAR SEBENARNYA: still resolusi-tinggi (ImageCapture.takePhoto / bump R75) TIDAK selalu memuat bidangan pratinjau sebagai potongan-tengah — HAL sebagian perangkat memberi crop/FOV LEBIH SEMPIT ke jalur still; dimensi tak bisa membuktikan FOV, R86/R87 memotong still TANPA verifikasi isi. FIX: (1) BASE DULU — konten bidangan digrab dari frame pratinjau SEBELUM still (momen tombol rana; geometri terjamin by construction); (2) VERIFIKASI ISI — BARU src/camera/wysiwyg.ts (murni, 11 uji): pencocokan template NCC tahan rotasi 90/180/270 + skala + perubahan terang, 4 tahap (kasar per rotasi×skala → halus → presisi → verifikasi sel 3×3 + kekhasan puncak) mencari ISI bidangan di dalam still — TERBUKTI → still dipotong lewat rect terverifikasi (resolusi tinggi + geometri pratinjau PERSIS); TIDAK terbukti (FOV still lebih sempit dsb.) → BASE yang disimpan — hasil TIDAK PERNAH lebih sempit dari pratinjau lagi; (3) createImageBitmap eksplisit imageOrientation:'from-image' (EXIF); jalan dua-tahap R87 hanya bila still = frame stream itu sendiri (dimensi identik). ~360ms per jepretan di ukuran produksi. BARU tests/r88-wysiwyg-match.test.ts (11 uji). Tanpa perubahan manifest/ikon/SW/scope. R87: "HASIL MENYEMPIT PADAHAL PRATINJAU LUAS" (lapangan 2026-11-18: viewfinder 6 anak, hasil 4 = potongan tengah ~60%; AKAR = rasio PRO 4:3 tersimpan — satu cerita dgn keluhan "landscape" kemarin: pra-R86 still melintang + crop 4:3 = no-op → hasil landscape; R86 hasil tegak benar tapi crop 3:4 memotong 38% lebar; masalah sesungguhnya pratinjau tak pernah menunjukkan batas rasio). FIX: (1) PANDUAN RASIO aspectGuideRect — area luar bingkai digelapkan + bingkai putih, sadar-orientasi, tampil juga lanskap; (2) CHIP RASIO aspectchip di kolom rana — ketuk ganti Bebas/4:3/16:9/1:1 tanpa buka PRO; (3) WYSIWYG DUA-TAHAP wysiwygCropRect — still dipotong ke aspek STREAM dulu baru aspek bidangan (still 4:3 + stream 16:9 dsb. kini potongan pratinjau PERSIS, dulu lebih luas); (4) PENJAGA ORIENTASI bumpFlippedOrientation — perangkat yang membalik frame potret↔melintang saat resolusi tinggi: bump dibatalkan + tunggu pemulihan + frame pratinjau (still tak pernah terputar). BARU tests/r87-wysiwyg.test.ts (11 uji). Tanpa perubahan manifest/ikon/SW/scope. R86: 4 MASUKAN LAPANGAN: (A) pil FOTO & VIDEO DIPISAH jadi dua pil terpisah KIRI-KANAN baris bawah pratinjau (coretan merah pengguna: "rawan salah pencet"), lanskap tetap terpisah renggang di atas-tengah, semua tema; (B) BUG "foto posisi tegak hasilnya melintang": capture/grabFrame kini WYSIWYG — kanvas still dipotong ke bidangan pratinjau object-fit:cover (coverCrop+coverRect), cropRect SADAR-ORIENTASI (kanvas tegak + 4:3 = 3:4 tegak, bukan potongan melintang), jalur native tak disentuh; (C) meter puncak video jadi PIL RAMPING 112×40 senada tombol Frame (peakLayout 12 segmen, label kecil); (D) "sendat setelah memfoto": unggah otomatis DITUNDA 12 dtk pasca-jepret (noteCapture di saveDraft) lalu DIBATASI ±200 KB/s selama layar kamera terbuka (uploadPlan bongkah 512 KB + jeda; rute berkelah R81 dibuka utk semua jenis di worker; tarik metadata diberi jeda) — kamera tertutup/tersembunyi = kecepatan penuh. BARU tests/r86-lapangan.test.ts (20 uji). Tanpa perubahan manifest/ikon/SW/scope. R85: ROMBAK UI KAMERA (4 keluhan lapangan): (A) pil zoom 1×/2× pindah ke DALAM pratinjau di atas modepill — dulu menumpuk di kolom rana & menimpa toggle FOTO/VIDEO; (B) sudut kiri-atas jadi kolom tunggal: prochip 12px → histchip 52px → banner project 56/110px → draf 108/162px, tombol ⓘ .preinfo turun ke 52px (dulu SEJAJAR prochip → info project tertutup); (C) panel PRO portrait dirombak: sheet besar → DOCK IKON 4×4 kompak (.prodock/.pdico) — ketuk = langsung ganti nilai, EV/ISO/WB/fokus/preset/watermark/kemampuan buka modal kecil (.prosub), pola .landpro; pil zoom sadar-rentang persen (quickZoomSteps/zoomStepActive); (D) BUG "kamera zoom sendiri setelah foto di project autosave & tak bisa balik": photoBumpTarget kini MENJAGA RASIO pratinjau (curH) — crop pemulihan perangkat tak menggeser bidangan; restoreAfterBump verifikasi lebar trek (bumpRestoreStuck) + penyelamatan buka-ulang sesi rate-limit 10 dtk (setNonce — persis "buka Galeri lalu balik") + fallback ukuran dari elemen video bila getSettings kosong. BARU tests/r85-procam.test.ts (16 uji). Tanpa perubahan manifest/ikon/SW/scope. R84: higien PWA — lingkup uji permanen (vitest.config.ts, akar bug R83-B) + 369 berkas & 7 direktori cadangan .rNN/.bak/.ui1 dipindah ke scripts/patch-backups/ (pohon src/ bersih). R83 (PWA): album publik r2_key + _headers immutable /assets/* + maskable statis + SW v18. R82-apk Tahap 11: KETERANGAN PROJECT TIDAK MENIMPA LAGI — keluhan pengguna: next-banner "Pilih data anak & judul kegiatan…" (dulu bawah pratinjau) menimpa FOTO/VIDEO (modepill) & pil zoom 1×/2×. PERBAIKAN: next-banner pindah ke ATAS pratinjau (top 12px; hist aktif → top 66px di bawah chip hist), draft-banner ditumpuk di bawahnya (74px/128px), TOMBOL SEMBUNYIKAN (chevron) di ujung banner → banner hilang digantikan tombol INFO transparan (.preinfo, kiri-atas, ikon ⓘ) untuk memunculkan lagi; status hide persist localStorage 'ncam.preCapHide' per perangkat; mode camfull (Tahap 10) → banner berhenti sebelum gear ⚙ (right 62px+safe-area). APP_VERSION 2.78→2.79. R82-apk Tahap 10: TAB KAMERA FULLSCREEN (immersif) di PWA & APK — kelas .camfull di root .app saat nav.screen==='camera' (BUKAN position:fixed — rapuh thd transform animasi .scr-enter): sembunyikan sidebar, nav bawah (.bnav), banner pasang PWA, bar atas & infobar kamera; padding-top app = 0 sehingga pratinjau mengisi seluruh layar sampai bawah; satu-satunya jalan ke Pengaturan = gear melayang (.cam-gear, kanan-atas, safe-area-top, latar gelap transparan) di kedua render portrait (native-full sheet & kamera pratinjau; tidak di lanskap). CSS @media ≤959.98px (ambang .bnav). APP_VERSION 2.77→2.78. R82-apk Tahap 9: UI KAMERA ONE UI di web & native (screenshot Samsung dari pengguna): WEB — modepill jadi teks polos terang/redup (tanpa pil gelap) pindah ke bawah pratinjau ala "Photo | More", rana jadi ring putih ala kamera bawaan (video/rekam tetap merah), pil zoom cepat 1×/2× di atas rana (tampil bila zoomRange.max ≥ 2, sinkron dgn cubit, applyZoom) portrait & lanskap; banner draf kembali ke atas. NATIVE — layar kamera full native dirancang ulang: bar atas hanya ✕ (lampu & ganti kamera pindah bawah), baris pil zoom 1×/2× tengah (observer ZoomState menyorot pil & menyembunyikan 2× bila lensa tak sanggup; setZoomTo mengisi userZoom agar resetAfterCapture konsisten), mode teks FOTO|VIDEO dgn switchKind() — ganti mode langsung di layar native + rebind use-case (ditolak saat merekam; inti rana merah/mengecil saat video/rekam via updateShutterLook), thumbnail jepretan terakhir kiri-bawah (SharedPreferences 'ncam.lastPhoto', decode 128px, bulat), bukaFull ikut r.kind (mode pilihan di layar native menang atas kind tombol pembuka). APP_VERSION 2.76→2.77. R78: OPTIMASI PERFORMA PWA — code splitting per layar (Gallery/Lists/Review/Settings/ControlRoom/ControlRoom lazy, Camera+Auth tetap eager), vendor manualChunks (react dsb cacheable terpisah), fast path pencarian (indeks teks per pool + cache fuzzy per token + editDistance banded di shared/validation.ts) — startup JS 755→382 KB, ketikan pencarian 10.000 foto 290→27 ms. R77i: HOTFIX LAPANGAN APK#5 vc5 ("viewfinder abu-abu, hasil foto ada" + "rekaman kosong", kamera depan & belakang sama — GALAXY NOTE20 ULTRA): akar = BALAPAN open() vs ResizeObserver — rect pratinjau pertama tiba di setFrame() SEBELUM PreviewView dibuat Java (dibuang), open() selesai dgn frame=null → PreviewView GONE 0×0 selamanya → permukaan tak pernah terpasang → sesi CameraX tak mengalir penuh (lubang transparan DOM memperlihatkan latar WebView = abu-abu; event Start perekam tak pernah datang → stopRec dijawab none → "Rekaman kosong"; foto tetap jalan krn ImageCapture tak butuh permukaan preview). FIX JAVA NativeCamPlugin: (1) PreviewView VISIBLE berukuran batas-WebView SEJAK diciptakan — permukaan terpasang saat bind, tak bergantung setFrame (WebView tetap pekat sampai frame tiba, tanpa kilat); (2) hideOverlay cukup pulihkan WebView pekat (GONE+0×0 dulu membunuh permukaan + rekonfigurasi sesi); (3) fallback otomatis: streamState masih IDLE 3 dtk setelah frame dipasang → PreviewView dipindah KE DEPAN WebView (setFrame menjawab above=true, sekali per sesi hidup plugin — kamera tetap terlihat di perangkat yang tak merender TextureView di belakang WebView transparan); (4) stopRec: rekaman ADA (walau Start belum tiba) dihentikan & tunggu Finalize — dulu dijawab none mentah (akar langsung "Rekaman kosong"); (5) startRec gagal dgn audio → retry sekali TANPA audio (HAL pemilih kombow); (6) generation counter event rekaman (Finalize basi tak menabrak take baru) + penanda build utk verifikasi dex. FIX WEB: CameraScreen kirim ulang rect saat status 'live' (menutup race), tangani jawaban above (lepas kelas natcam), toast "Rekaman kosong" kini menyebut ALASAN (perekam tidak pernah aktif / galat / 0 byte — diagnosa lapangan berdata); useCamera simpan hasil stopRec utk toast itu; app.css: html.natcam ikut transparan (latar kanvas dulu mewarisi body). Browser/PWA: NOL perubahan perilaku (semua di balik gerbang nativeCamOk()). R77a: PERBAIKAN 3 BUG LAPANGAN APK#4 (v2.74-r76): (1) UI TERTUTUP PRAATINJAU — PreviewView kini DI BELAKANG WebView (addView indeks 0 + WebView transparan + jendela DOM html.natcam; bringToFront dicabut) — semua kontrol web terlihat & tersentuh DI ATAS pratinjau; (2) VIDEO LANGSUNG BERHENTI/BUSY — tiga akar: poller JS mematikan rekaman baru sebelum event Start CameraX tiba (kini recTickDecision dgn grace 4 dtk + seenStart), open beruntun ditolak busy (kini ANTREAN dua sisi: natSessionQ JS + openQueue Java — pindah kamera cepat / keluar-masuk layar / jeda rekam suara aman; close-dobel basi dihapus — dulu membunuh sesi pengganti), rekaman basi menggantung aktifRecording (kini dibersihkan di startRec & fallback 4 dtk stopRec) + videoSupported kini dibaca JUJUR (videoOk — pil VIDEO dilumpuhkan dgn pesan jelas; Java: tangga fallback FHD→HD sebelum nyerah); (3) MIKROFON — izin RECORD_AUDIO kini diminta saat open kamera + metode ensureMic sebelum rekam suara (dialog Android di momen tepat), pesan izin-ditolak ala APLIKASI (bukan pengaturan Chrome), rekam video tanpa-suara diberi tahu jujur saat merekam. R76: KAMERA FULL NATIVE (permintaan pengguna: "malah nggak bisa record video sama foto" di APK — jalur WebView tak andal): BARU plugin Android NativeCam (Java/CameraX, dipasang blok R76-APK) + BARU src/lib/nativecam.ts (jembatan tanpa dependensi @capacitor/*, pola global Capacitor R72) + MODIF useCamera (backend native dgn API publik sama: open/close per facing/nonce, jepret still sensor cap 4096x3072 via readChunk per-bongkah, rekam MP4 H.264+AAC bitrate ladder profil A/B/C + watchdog 78MB/3mnt DUA LAPIS native+JS + auto-SIMPAN take yang berhenti otomatis — jalur web lama membuangnya diam-diam, web tak diubah), CameraScreen (overlay pratinjau native mengikuti rect <video> via ResizeObserver + ketukan tembus ke WebView, await startRec, fokus titik ketuk, pesan izin-ditolak ala aplikasi, LiveCast native = snapshot CCTV dari PreviewView — P2P WebRTC memang mustahil tanpa MediaStream, laptop otomatis fallback), livecast (param grab utk snapshot jalur native). Browser/PWA: NOL perubahan perilaku (jalur getUserMedia R75 utuh; semua gerbang nativeCamOk()). R75: KUALITAS KAMERA (opsi A — analisis pengguna: "resolusi kamera/video tidak se asli native padahal sudah APK"): FOTO — capture() kini lewat stillCanvas() 3 jalur KUALITAS KAMERA (opsi A — analisis pengguna: "resolusi kamera/video tidak se asli native padahal sudah APK"): FOTO — capture() kini lewat stillCanvas() 3 jalur: (a) ImageCapture hanya bila kemampuan foto >=3200px (still sensor penuh — dulu diterima apa adanya walau hasil sekecil pratinjau), (b) BARU: bump momen-jepret — trek dinaikkan sesaat ke resolusi foto maksimum perangkat (photoBumpTarget, cap 4096x3072) -> tunggu frame berukuran baru (maks 900ms) -> ambil -> pulihkan pratinjau+torch+zoom (restoreAfterBump) — jalur utama di WebView Capacitor tempat ImageCapture sering tak tersedia (akar foto 1080p di APK), (c) fallback frame pratinjau (perilaku lama); VIDEO — mode video kini 1080p utk perangkat kuat + tier "Asli" (videoStartSize; dulu SELALU 720p — akar video tampak jauh di bawah native), bitrate tier Asli naik: profil A 4->6 Mbps, B 5->8 (C & tier kompresi tak disentuh — tuas penyimpanan admin); gubernur performa R69 dijeda saat bump (capBusyRef — CameraScreen tak mensampel frame beku). R74b: HOTFIX LOGIN APK — lapisan kedua origin: assertSameOrigin (cek CSRF worker) kini mengizinkan PERSIS origin shell native (https://localhost dkk) utk permintaan tulis — akar bug APK #2 "Permintaan ditolak." (403 bad_origin) saat login; lapisan CORS R74 sudah benar tapi lapisan ini terlupa disesuaikan; situs web lain tetap ditolak; web/PWA nol perubahan perilaku (hanya nomor versi). APK #2 (aset v2.71) TIDAK perlu dibangun ulang — perbaikan murni sisi server. BARU tests/native-origin.test.ts (9 uji: origin native lolos, asing/tanpa-origin/rusak ditolak, GET tetap bebas, ALLOWED_HOSTS dihormati). R74: KONEKTIVITAS NATIVE — APK kini bisa login (laporan lapangan APK #1: login gagal "Cannot read properties of null (reading 'gate')" karena path relatif di WebView Capacitor dijawab server lokal, bukan API; nama launcher juga masih 'Sekolah Lens' padahal branding admin sudah diganti): BARU worker/src/cors.ts (CORS minimal HANYA utk origin shell native https://localhost — ACAO eksplisit + allow-credentials + preflight OPTIONS 204; browser/PWA nol berubah), MODIF worker/src/index.ts (CORS dipasang di seluruh /api termasuk jalur error), MODIF worker/src/auth.ts (cookie sesi SameSite=None bila Origin native — Strict utk web), MODIF src/lib/native.ts (NATIVE_API_BASE + apiUrl() + apiCredentials()), MODIF src/lib/api.ts (semua panggilan via apiUrl; kredensial include di APK; FIX call(): jawaban 2xx non-JSON kini ApiError 'network' berpesan ramah — bukan TypeError null lagi; 204 = undefined sah), MODIF src/lib/branding.ts + albums.ts + cutout.ts + denoise.ts (apiUrl), MODIF src/main.tsx (service worker dilewati saat native), MODIF src/screens/AuthScreen.tsx + src/lib/devicegate.ts (pwaInstalled = standalone || isNativeApp — APK dihitung aplikasi terpasang oleh gerbang perangkat R63), BARU tests/native-api.test.ts (6 uji). Nama launcher APK diambil dari branding admin saat build (blok build aftek). R72: FONDASI HYBRID NATIVE (tahap H, jalur disetujui pengguna: R72 fondasi -> R73 toolchain Android di server-build 8GB -> R74 konektivitas native -> APK): BARU src/lib/native.ts (isNativeApp() — satu-satunya deteksi APK via globalThis.Capacitor suntikan runtime; browser/PWA selalu false; nol dependensi, BELUM dipanggil siapa pun = perilaku PWA nol berubah), BARU capacitor.config.ts (data polos utk npx cap mulai R73 di server-build: appId id.lazismu.sekolahlens, appName 'Sekolah Lens', webDir dist, androidScheme https; tak diimpor, tsc tak memeriksanya), BARU tests/native.test.ts (4 uji). R71: DUAL PANE LUAS (OPSI B, permintaan pengguna): ambang dual pane galeri diturunkan 960->800px (dualpane.ts + blok @media app.css — satu sumber) sehingga HP besar saat mendatar (812-844px) & tablet besar tegak (810-834px) kini dapat panel Detail menempel di Galeri; kunci lanskap R67 dilepas HANYA utk Galeri bila lebar layar >=800px (keputusan murni landBlockActive di orient.ts, dipakai App.tsx via useDualPane; HP kecil lanskap <800px tetap kartu "putar tegak"; layar daftar/pengaturan/ulas/kendali & PC tak tersentuh sama sekali); panel .sheet tetap bisa digulir di layar pendek. R70: OFFLINE RAPI — service worker v17: app shell ('/' & '/admin') disegarkan otomatis (install + tiap navigasi sukses di-throttle 30 menit + ketukan halaman), html baru hanya dipasang bila semua asetnya siap (membasmi layar kosong & rollback diam-diam ke build purba saat offline), fallback navigasi per-path (/admin -> admin; jalur lain -> halaman offline jujur), aset build lama dipangkas + URL berquery tak pernah disimpan (cache tak lagi menumpuk), ikon/manifest/nama aplikasi kini bisa offline; banner offline global satu baris (data aman di perangkat, sinkron otomatis); toast anti-banjir (pesan identik tak menumpuk, maks 4); pesan error jaringan jujur saat offline; sel galeri foto cloud tanpa pratinjau tampil kartu 'Di cloud' yang rapi. R69: GUBERNUR PERFORMA kamera (laporan tim lapangan: pratinjau patah-patah/ngelag di HP menengah-bawah saat acara outdoor) — badai re-render dibasmi: waterpass digerbang 100ms+geser 0,5 derajat (dulu setTilt di laju sensor 60Hz me-render ulang seluruh layar), jam perekam jadi RecClock baca-ref (dulu setState 250ms selama merekam); buffer analisis bingkai (kanvas statistik + Float32Array) dipakai ulang tanpa alokasi baru tiap 260ms; HP lemah memulai pratinjau 720p (foto tetap upaya resolusi penuh via ImageCapture); gubernur fps otomatis: analisis dilambatkan 520ms lalu pratinjau diturunkan 720p bila tetap berat — dijeda selama merekam, pemulihan tanpa flip-flop. R68: rel alat kamera lanskap (lampu/grid/info/PRO) pindah ke POJOK KIRI ATAS; rana tetap kanan-bawah; menu PRO lanskap = IKON-SAJA 3×3 tanpa teks (nilai = lencana kecil; teks penuh menunggu tegak) — permintaan pengguna: biar enak dilihat & tak mengganggu UI lanskap yang kecil. R67: mode lanskap ringkas — lanskap HP/tablet sentuh HANYA untuk memotret: layar Kamera tampil dengan tombol penting saja (rana, pilihan Foto/Video, grid, lampu, tombol info + dialog penjelas), SEMUA layar lain (galeri/daftar/pengaturan/ulas/kendali) diganti kartu "putar HP ke posisi tegak" + tombol Buka Kamera; nav bawah & sidebar disembunyikan saat mendatar; PC/laptop & posisi tegak tak tersentuh; menggantikan R65 (kunci galeri + lencana gembok) dan R66 (perapian tata letak lanskap kamera) yang dicabut kembali ke basis. R64: super admin lintas workspace (tab Media di /admin: satu akun super [admins.super, D1 0019, dibuat via make-super-admin.mjs] dapat melihat media semua workspace + menyalin lintas workspace scope EVERYTHING — berkas fisik baru di tujuan, kuota tujuan; admin biasa tetap tak bisa lihat media). R63: gerbang perangkat (perangkat BARU wajib: nama perangkat sah + PWA terpasang sebelum boleh menulis; selama belum: galeri thumbnail kabur + semua rute tulis 403 + sesi tamu 3 menit; perangkat lama dikecualikan; worker-side D1 0018 device_gate + sessions.gate_ok/gate_deadline). R62: keyboard dalam aplikasi (QWERTY+angka+simbol dasar via inputmode=none + papan overlay — viewport tak bergeser saat mengetik di Android; kolom numerik jadi papan PIN; PC tetap keyboard fisik; ↵=Enter, Selesai=tutup, ⌫ tahan=hapus berulang). R61: rasa native (zoom halaman browser dimatikan: pan-x/pan-y + meta + blok gesture Safari/ctrl-roda) + zoom gestural media Detail (pinch 2 jari, geser saat zoom, ketuk-dua-kali 1x↔2,5x, roda mouse, tombol +/−); usap antar-item tetap jalan saat belum zoom. R60: dual pane galeri (layar lebar ≥960px): Detail foto jadi panel kanan menempel — kisi galeri di kiri tetap hidup (klik kartu lain = item berganti, panah ‹› tetap jalan), kartu/baris aktif disorot; HP & tablet tegak tak berubah. 2.57 = R59: Quick Look (tahan kartu foto 0,4 dtk = pratinjau besar, 1 dtk = menu konteks — kini bisa juga di iPhone) + catatan folder (server D1 0017, strip + dialog sunting, tampil di semua perangkat); 2.56 = R58: lencana format MP4/WebM (grid/tabel/Detail), catatan jujur WebM + tombol Konversi ke MP4 (salinan baru _mp4, WebCodecs, hanya di perangkat sanggup); 2.55 = R57: UI ringkas masukan staf (kartu folder mendatar + elipsis, tombol folder/simpan ikon-saja, nama file di kepala Detail + info (i), editor+unduh 2 kolom, alat video jadi strip ikon, panah ‹› + usap antar item, meter puncak L/R saat rekam video, gelombang timeline saat rekam suara, menu sunting video disembunyikan di perangkat tanpa H.264); 2.54 = R56: PUTAR & BALIK ikon, cari di samping judul, mic di kamera + kamera mati saat rekam suara; 2.53 = R55: Ruang Kendali laptop; 2.52 = R54: mode siar HP; 2.51 = R52: HEIC + kolase + A4
export type Theme = 'dark' | 'light' | 'auto';
export interface PendingChild { name: string; className: string }
/** R47: persenjataan pra-jepret — pilihan anak & kegiatan SEBELUM memotret.
 * names kosong = sah (project umum); null = tidak dipersenjatai (hasil masuk draf ulas seperti dulu). */
export interface PreCap { names: string[]; className: string; note: string }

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

// ---- Rilis 48: skala tampilan (per perangkat) ----
/** Tingkat skala UI — memperbesar/memperkecil teks, tombol, dan jarak di SELURUH aplikasi.
 * Hanya preferensi perangkat ini (layar & mata tiap perangkat berbeda), tidak ikut workspace. */
export type UiScale = 'kecil' | 'normal' | 'besar' | 'xl';
export const UI_SCALES: UiScale[] = ['kecil', 'normal', 'besar', 'xl'];
/** Faktor skala + label utk layar Pengaturan. 1 = tampilan bawaan selama ini. */
export const UI_SCALE_META: Record<UiScale, { k: number; label: string }> = {
  kecil: { k: 0.9, label: 'Kecil' },
  normal: { k: 1, label: 'Normal' },
  besar: { k: 1.15, label: 'Besar' },
  xl: { k: 1.3, label: 'XL' },
};
export const uiScaleFactor = (s: UiScale): number => (UI_SCALE_META[s] ?? UI_SCALE_META.normal).k;

// ---- Rilis 35: saklar modul AI (per perangkat) ----
/** Kunci saklar modul AI — nama kunci stabil, tersimpan di localStorage per perangkat. */
export interface AiModules { cutout: boolean; denoise: boolean; ocr: boolean; smart: boolean; twins: boolean; labels: boolean }
export type AiKey = keyof AiModules;
const DEFAULT_AI: AiModules = { cutout: true, denoise: true, ocr: true, smart: true, twins: true, labels: true };
/** Daftar modul utk layar Pengaturan (urutan tampil); desc jujur soal titik pancang & biaya. */
export const AI_MODULE_META: { key: AiKey; label: string; desc: string }[] = [
  { key: 'cutout', label: 'Potong latar', desc: 'Salinan foto baru dengan latar transparan — menu tiap foto & pilihan massal di galeri.' },
  { key: 'denoise', label: 'Bersihkan suara', desc: 'Redam derau audio/video jadi salinan WAV bersih — panel Detail media.' },
  { key: 'ocr', label: 'Baca teks (OCR)', desc: 'Ubah tulisan di foto jadi teks yang bisa dicari — panel Detail & tombol Indeks teks.' },
  { key: 'smart', label: 'Pencarian Pintar', desc: 'Cari foto berdasar makna, bukan kata persis — unduhan pertama ±136 MB (sekali saja).' },
  { key: 'twins', label: 'Cari kembar', desc: 'Tandai foto nyaris sama (retake/dobel) lewat sidik jari visual — tombol di galeri.' },
  { key: 'labels', label: 'Label pintar', desc: 'Saran label otomatis dari teks foto — berbagi mesin ±163 MB dengan Pencarian Pintar.' },
];
/** Saklar lama/rusak dianggap AKTIF — hanya false eksplisit yang mematikan (perilaku lama terjaga). */
function sanitizeAi(v: unknown): AiModules {
  const a = (v && typeof v === 'object' ? v : {}) as Record<string, unknown>;
  return {
    cutout: a.cutout !== false, denoise: a.denoise !== false, ocr: a.ocr !== false,
    smart: a.smart !== false, twins: a.twins !== false, labels: a.labels !== false,
  };
}

export interface Settings {
  theme: Theme; facing: 'environment' | 'user'; grid: boolean;
  activityName: string; lastCode: string;
  pendingChild: PendingChild | null;
  preCap: PreCap | null; // R47: persenjataan pra-jepret (null = hasil masuk draf ulas)
  seq: boolean;
  pro: ProSettings;
  ai: AiModules; // R35: saklar modul AI (per perangkat)
  videoProfile: 'a' | 'b' | 'c'; // R40: profil kompresi video per perangkat (dibatasi admin workspace)
  photoWebp: boolean; // R52: format foto hemat WebP per perangkat (kompresi foto jadi .webp, ±12-30% lebih kecil; server menerima image/webp)
  uiScale: UiScale; // R48: skala tampilan teks/tombol (per perangkat)
  adminShortcut: boolean; // UI1: tampilkan pintasan "Halaman Admin" di menu Lainnya (HP) & sidebar (PC) — khusus perangkat admin, default nonaktif
  parallelSave: boolean; // R97: simpan paralel — hasil ambilan BARU (foto/video/suara) juga TERUNDUH otomatis ke penyimpanan perangkat (folder Unduhan) selain tersimpan di aplikasi; saklar per perangkat, default MATI
}
const KEY = 'sl.settings';

const GRID_OPTS: GridOpt[] = ['off', 'thirds', 'golden', 'center', 'level'];
const ASPECT_OPTS: AspectOpt[] = ['free', '4:3', '16:9', '1:1'];

export const DEFAULT_PRO: ProSettings = {
  grid: 'off', timer: 0, aspect: 'free', histogram: false, peaking: false, expo: true,
  ev: null, iso: null, wbK: null, preset: 'standar', custom: null,
  geo: false, wmOn: false, watermark: '', camTheme: 'focas',
};

const DEFAULTS: Settings = { theme: 'dark', facing: 'environment', grid: false, activityName: '', lastCode: '', pendingChild: null, preCap: null, seq: true, pro: DEFAULT_PRO, ai: { ...DEFAULT_AI }, videoProfile: 'a', photoWebp: false, uiScale: 'normal', adminShortcut: false, parallelSave: false };

/** R47: bersihkan persenjataan pra-jepret dari localStorage lama/rusak agar selalu valid. */
function sanitizePreCap(v: unknown): PreCap | null {
  if (!v || typeof v !== 'object') return null;
  const p = v as Record<string, unknown>;
  const names = Array.isArray(p.names) ? p.names.filter((x): x is string => typeof x === 'string' && x.trim().length >= 2).slice(0, 12) : [];
  const className = typeof p.className === 'string' ? p.className.slice(0, 12) : '';
  const note = typeof p.note === 'string' ? p.note.slice(0, 200) : '';
  if (!names.length && !note && !className) return null;
  return { names, className, note };
}

/** R40: bersihkan profil video dari luar (localStorage lama / rusak) — A bawaan. */
function sanitizeVideoProfile(v: unknown): 'a' | 'b' | 'c' {
  return v === 'b' || v === 'c' ? v : 'a';
}

/** UI1: bersihkan saklar pintasan admin dari luar (localStorage lama / rusak) — nonaktif bawaan. */
function sanitizeAdminShortcut(v: unknown): boolean {
  return v === true;
}

/** R52: bersihkan saklar WebP dari luar (localStorage lama / rusak) — nonaktif bawaan. */
function sanitizePhotoWebp(v: unknown): boolean {
  return v === true;
}

/** R48: bersihkan skala tampilan dari luar (localStorage lama / rusak) — Normal bawaan. */
function sanitizeUiScale(v: unknown): UiScale {
  return UI_SCALES.includes(v as UiScale) ? (v as UiScale) : 'normal';
}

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
    return { ...DEFAULTS, ...raw, pro: sanitizePro(raw.pro), ai: sanitizeAi(raw.ai), videoProfile: sanitizeVideoProfile(raw.videoProfile), photoWebp: sanitizePhotoWebp(raw.photoWebp), preCap: sanitizePreCap(raw.preCap), uiScale: sanitizeUiScale(raw.uiScale), adminShortcut: sanitizeAdminShortcut(raw.adminShortcut), parallelSave: raw.parallelSave === true };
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
export interface CachedAccount { id: string; code: string; name: string; compression?: string; videoProfile?: string }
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
R97_SET_EOF

cat > src/lib/autodownload.ts <<'R97_ADL_EOF'
// R97: SIMPAN PARALEL — unduh otomatis hasil ambilan ke perangkat.
// Permintaan staf 2026-11-24: mereka sering diperintahkan atasan untuk ambil
// foto/video/suara PAKAI OCAMI lalu MENYUNTING di aplikasi pihak ketiga —
// dulu harus buka galeri Ocami lalu unduh SATU-SATU secara manual (lambat).
// Saklar per perangkat di Pengaturan (Settings.parallelSave, default MATI):
// bila aktif, setiap ambilan BARU (foto / video / suara) tetap tersimpan di
// dalam aplikasi Ocami seperti biasa, DAN berkas yang sama otomatis TERUNDUH
// ke penyimpanan perangkat (folder Unduhan) seketika setelah disimpan —
// siap dibuka/diedit di aplikasi lain. Ambilan LAMA tidak diunduh ulang.
// Bagian murni (penamaan/ekstensi/keputusan) dipisah supaya bisa diuji unit
// (tests/r97-lapangan.test.ts); bagian DOM hanya triggerAutoDownload.
import { loadSettings } from './settings';

export type AutoKind = 'photo' | 'video' | 'audio';

/** Ekstensi unduhan mengikuti mime berkas yang BENAR-BENAR disimpan
 *  (video WebM tetap .webm, bukan .jpg — pelajaran nama file lama). Murni. */
export function extForMime(m: string): string {
  const t = String(m || '').split(';')[0].trim().toLowerCase();
  switch (t) {
    case 'image/jpeg': return 'jpg';
    case 'image/webp': return 'webp';
    case 'image/png': return 'png';
    case 'video/mp4': return 'mp4';
    case 'video/webm': return 'webm';
    case 'video/quicktime': return 'mov';
    case 'audio/webm': return 'webm';
    case 'audio/mp4': case 'audio/x-m4a': return 'm4a';
    case 'audio/mpeg': return 'mp3';
    case 'audio/wav': case 'audio/x-wav': return 'wav';
    default: return 'bin';
  }
}

const KATA: Record<AutoKind, string> = { photo: 'foto', video: 'video', audio: 'suara' };

/** Nama unduhan: ocami_foto_20261124_101530.jpg — deskriptif & stabil
 *  (jenis + tanggal-jam ambilan), TIDAK memuat nama anak/kegiatan: pada saat
 *  ambilan draf memang belum dinamai (penamaan lengkap tetap dikerjakan di
 *  aplikasi Ocami), dan nama netral lebih rapi saat dibuka aplikasi lain. */
export function autoDownloadName(kind: AutoKind, mime: string, at = Date.now()): string {
  const d = new Date(at);
  const p = (n: number, l = 2) => String(n).padStart(l, '0');
  return `ocami_${KATA[kind] ?? 'media'}_${d.getFullYear()}${p(d.getMonth() + 1)}${p(d.getDate())}_${p(d.getHours())}${p(d.getMinutes())}${p(d.getSeconds())}.${extForMime(mime)}`;
}

/** Murni: keputusan unduhan paralel (diuji tanpa DOM). */
export function pickAutoDownload(kind: AutoKind, mime: string, at: number, want: boolean): { name: string } | null {
  if (!want) return null;
  return { name: autoDownloadName(kind, mime, at) };
}

/** Saklar aktif? (per perangkat — Settings.parallelSave, default MATI). */
export function autoDownloadWanted(): boolean {
  try { return loadSettings().parallelSave === true; } catch { return false; }
}

/** Picu unduhan lewat elemen <a download> — berkas blob sendiri (origin
 *  sama) boleh diunduh Chrome/Android tanpa gestur. URL objek dibebaskan
 *  belakangan (60 dtk) supaya unduhan multi-bagai tidak diputus. */
export function triggerAutoDownload(blob: Blob, name: string): boolean {
  try {
    const doc = typeof document !== 'undefined' ? document : null;
    if (!doc || typeof URL === 'undefined' || typeof URL.createObjectURL !== 'function') return false;
    if (!blob || typeof blob.size !== 'number' || blob.size <= 0) return false;
    const url = URL.createObjectURL(blob);
    const a = doc.createElement('a');
    a.href = url;
    a.download = name;
    a.rel = 'noopener';
    const rumah = doc.body ?? doc.documentElement;
    if (!rumah) return false;
    rumah.appendChild(a);
    a.click();
    if (typeof a.remove === 'function') a.remove();
    else if (rumah.removeChild && a.parentNode) rumah.removeChild(a);
    setTimeout(() => { try { URL.revokeObjectURL(url); } catch { /* */ } }, 60_000);
    return true;
  } catch { return false; }
}

/** Dipanggil saveDraft SETELAH media aman di penyimpanan aplikasi — media
 *  internal TIDAK PERNAH dikorbankan oleh kegagalan unduhan paralel. */
export function maybeAutoDownload(blob: Blob, kind: AutoKind, want: boolean = autoDownloadWanted()): boolean {
  const pick = pickAutoDownload(kind, blob?.type, Date.now(), want);
  if (!pick) return false;
  return triggerAutoDownload(blob, pick.name);
}
R97_ADL_EOF

cat > tests/r97-lapangan.test.ts <<'R97_TEST_EOF'
// R97: uji lapangan — TAHAN KARTU → CINCIN → QUICK LOOK + AKSI CEPAT
// (klarifikasi perilaku staf 2026-11-24) + SIMPAN PARALEL (unduh otomatis ke
// perangkat) + ROBUST KEYBOARD (GBoard ditutup paksa: pengamat atribut
// inputmode + penjaga visualViewport; setelan tinggi/melayang tetap r96).
import { describe, expect, it } from 'vitest';
import { holdPhase, PEEK_MS, PEEK_QUICK_MS, PEEK_RING_MS, ringPct } from '../src/lib/quicklook';
import {
  autoDownloadName, autoDownloadWanted, extForMime, pickAutoDownload,
} from '../src/lib/autodownload';
import { APP_VERSION, loadSettings, saveSettings, type Settings } from '../src/lib/settings';
import {
  KBD_CFG_KEY, KBD_H_DEF, KBD_H_MAX, KBD_H_MIN, installKbd, loadKbdCfg, parseKbdCfg, saveKbdCfg,
} from '../src/lib/kbd';

// ==================== TAHAN KARTU — keputusan fase (murni) ====================

describe('R97 holdPhase — perilaku tepat seperti klarifikasi staf', () => {
  it('tahan 0,4-2,5 dtk lalu LEPAS = menu konteks biasa (right-click)', () => {
    expect(holdPhase(PEEK_MS)).toBe('menu');
    expect(holdPhase(1500)).toBe('menu');
    expect(holdPhase(PEEK_QUICK_MS - 1)).toBe('menu');
  });
  it('TAHAN sampai 2,5 dtk (cincin penuh) = Quick Look TERBUKA', () => {
    expect(holdPhase(PEEK_QUICK_MS)).toBe('quick');
  });
  it('cincin hanya terlihat/mengisi antara 1 dan 2,5 dtk (form one second to two half second)', () => {
    expect(ringPct(PEEK_RING_MS - 1)).toBe(0); // sebelum 1 dtk: belum tampil
    expect(ringPct(1750)).toBeCloseTo(0.5, 5); // tengah jendela: setengah
    expect(ringPct(PEEK_QUICK_MS)).toBe(1); // penuh tepat saat Quick Look terbuka
  });
});

// ==================== SIMPAN PARALEL — murni + saklar ====================

describe('R97 autodownload — extForMime (ekstensi mengikuti berkas yang benar-benar disimpan)', () => {
  it('mime umum dipetakan ke ekstensi yang benar', () => {
    expect(extForMime('image/jpeg')).toBe('jpg');
    expect(extForMime('image/webp')).toBe('webp');
    expect(extForMime('video/webm')).toBe('webm');
    expect(extForMime('video/mp4')).toBe('mp4');
    expect(extForMime('audio/webm')).toBe('webm');
    expect(extForMime('audio/mp4')).toBe('m4a');
  });
  it('mime aneh/rusak jatuh ke .bin, parameter ;charset= diabaikan', () => {
    expect(extForMime('image/jpeg; charset=binary')).toBe('jpg');
    expect(extForMime('')).toBe('bin');
    expect(extForMime('application/x-asal')).toBe('bin');
  });
});

describe('R97 autodownload — autoDownloadName (nama unduhan ringkas & deskriptif)', () => {
  it('ocami_<jenis>_<tanggal-jam>.<ext> — foto', () => {
    const at = new Date(2026, 10, 24, 10, 15, 30).getTime();
    expect(autoDownloadName('photo', 'image/jpeg', at)).toBe('ocami_foto_20261124_101530.jpg');
  });
  it('video & suara memakai kata jenisnya sendiri', () => {
    const at = new Date(2026, 0, 2, 9, 5, 0).getTime();
    expect(autoDownloadName('video', 'video/webm', at)).toBe('ocami_video_20260102_090500.webm');
    expect(autoDownloadName('audio', 'audio/webm', at)).toBe('ocami_suara_20260102_090500.webm');
  });
});

describe('R97 autodownload — pickAutoDownload (keputusan murni)', () => {
  it('saklar MATI = tidak ada unduhan', () => {
    expect(pickAutoDownload('photo', 'image/jpeg', 0, false)).toBeNull();
  });
  it('saklar AKTIF = nama unduhan siap (komponen waktu lokal apa adanya)', () => {
    const at = new Date(2026, 10, 24, 10, 15, 30).getTime(); // lokal: 24 Nov 2026 10:15:30
    expect(pickAutoDownload('photo', 'image/jpeg', at, true)).toEqual({ name: 'ocami_foto_20261124_101530.jpg' });
  });
});

describe('R97 autodownload — saklar per perangkat (Settings.parallelSave, default MATI)', () => {
  it('settings baru: parallelSave MATI (perilaku lama terjaga)', () => {
    const mem = new Map<string, string>();
    (globalThis as any).localStorage = {
      getItem: (k: string) => (mem.has(k) ? mem.get(k)! : null),
      setItem: (k: string, v: string) => { mem.set(k, v); },
      removeItem: (k: string) => { mem.delete(k); },
    };
    const s = loadSettings();
    expect(s.parallelSave).toBe(false);
    expect(autoDownloadWanted()).toBe(false);
    saveSettings({ ...s, parallelSave: true } as Settings);
    expect(loadSettings().parallelSave).toBe(true);
    expect(autoDownloadWanted()).toBe(true);
  });
});

// ==================== ROBUST KEYBOARD — setelan r96 tetap + penjaga baru ====================

describe('R97 kbd — parseKbdCfg (sanitasi konfigurasi papan, tetap dari r96)', () => {
  it('null/kosong: default MELAYANG (permintaan staf) + tinggi 30 persen', () => {
    const d = parseKbdCfg(null);
    expect(d.hPct).toBe(KBD_H_DEF);
    expect(d.float).toBe(true);
    expect(parseKbdCfg('')).toEqual(d);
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
});

describe('R97 kbd — loadKbdCfg / saveKbdCfg (penyimpanan per perangkat)', () => {
  it('roundtrip: simpan lalu baca kembali = sama (kunci sl.kbd)', () => {
    const mem = new Map<string, string>();
    const store = {
      getItem: (k: string) => (mem.has(k) ? mem.get(k)! : null),
      setItem: (k: string, v: string) => { mem.set(k, v); },
    };
    saveKbdCfg({ hPct: 38, float: false, x: 12, y: 340 }, store);
    expect(mem.get(KBD_CFG_KEY)).toBeTruthy();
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

describe('R97 kbd — netralkan di fase POINTERDOWN (kalahkan keyboard Android) + bongkar bersih', () => {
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

// ==================== versi ====================

describe('R97 versi aplikasi', () => {
  it('APP_VERSION 2.94 (r96 tidak pernah terdeploy — lompat dari 2.92)', () => {
    expect(APP_VERSION).toBe('2.94');
  });
});
R97_TEST_EOF

# berkas BARU r97 tertulis — bila uji/build gagal, auto-restore WAJIB menghapusnya
# (pelajaran gladi-resik: tanpa ini, dist r95 gagal dibangun ulang karena sisa berkas
# baru memakai field settings r97 yang tak ada di r95)
ADL_DIBUAT=1
TEST_DIBUAT=1
ok "[3] patch terpasang ($(grep -c '' src/lib/kbd.ts) baris kbd · $(grep -c '' src/screens/GalleryScreen.tsx) baris GalleryScreen)"

# ---------- [4] verifikasi pasca-tulis (md5 hasil == salinan teruji) ----------
VR=0
[ "$(md5of src/lib/kbd.ts)" = "c41bff4dff3f8d182e84474cf764b5d8" ] || { bad "[4] md5 src/lib/kbd.ts != salinan teruji"; VR=1; }
[ "$(md5of src/screens/GalleryScreen.tsx)" = "e2b0f228adbdb2b148fb5438771d7521" ] || { bad "[4] md5 src/screens/GalleryScreen.tsx != salinan teruji"; VR=1; }
[ "$(md5of src/styles/app.css)" = "e0775b27f8ec323e3bd7390591fd9722" ] || { bad "[4] md5 src/styles/app.css != salinan teruji"; VR=1; }
[ "$(md5of src/lib/photos.ts)" = "851cf8fc212887b0862095b7f1f3d4d8" ] || { bad "[4] md5 src/lib/photos.ts != salinan teruji"; VR=1; }
[ "$(md5of src/screens/SettingsScreen.tsx)" = "dbdd83d9a28c0db62d14e79d1929fd7a" ] || { bad "[4] md5 src/screens/SettingsScreen.tsx != salinan teruji"; VR=1; }
[ "$(md5of src/lib/quicklook.ts)" = "3acbe49b2f16123dca6849eefa632cac" ] || { bad "[4] md5 src/lib/quicklook.ts != salinan teruji"; VR=1; }
[ "$(md5of tests/quicklook.test.ts)" = "cd5b1ba0f175910160deb5127430208f" ] || { bad "[4] md5 tests/quicklook.test.ts != salinan teruji"; VR=1; }
grep -qE "APP_VERSION = '2\.94';" src/lib/settings.ts || { bad "[4] settings.ts belum 2.94"; VR=1; }
[ "$(md5of src/lib/settings.ts)" = "8db13df459a67d1300260fdbbb138f7e" ] || { bad "[4] md5 settings.ts != salinan teruji"; VR=1; }
[ "$(md5of src/lib/autodownload.ts)" = "1e5a2cb089072a6814f2850ead49afcb" ] || { bad "[4] md5 src/lib/autodownload.ts != salinan teruji"; VR=1; }
[ "$(md5of tests/r97-lapangan.test.ts)" = "60071343512a47aff43d1a089a53a982" ] || { bad "[4] md5 tests/r97-lapangan.test.ts != salinan teruji"; VR=1; }
if [ "$VR" = "1" ]; then echo "[FATAL] verifikasi pasca-tulis gagal — heredoc tak identik (jangan terjadi)"; pulihkan; exit 1; fi
ok "[4] verifikasi md5 — semua berkas identik dgn salinan yang lulus 570 uji + tsc + build"

# ---------- [5] uji unit (SEMUA — gerbang yang menangkap r96 v1) ----------
echo "[5] uji vitest (semua) …"
if timeout 900 npm test >"$LOGDIR/tests.log" 2>&1; then
  ok "[5] vitest LULUS :: $(grep -oE 'Tests[[:space:]]+[0-9]+ passed[[:space:]]*\([0-9]+\)' "$LOGDIR/tests.log" | tail -1) — target: 570 passed (570)"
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
if [ "$R97_DRYRUN" = "1" ]; then
  echo "[7] DRY-RUN — deploy DILEWATI (R97_DRYRUN=1)"
else
  echo "[7] uji bundel (wrangler deploy --dry-run) lalu deploy …"
  if ! $W deploy --dry-run >"$LOGDIR/dryrun.log" 2>&1; then
    tail -20 "$LOGDIR/dryrun.log"; bad "[7] dry-run gagal"; pulihkan; exit 1
  fi
  if $W deploy >"$LOGDIR/deploy.log" 2>&1; then
    ok "[7] deploy OK"
    grep -E "Uploaded|Current Version ID" "$LOGDIR/deploy.log" | head -2 | sed 's/^/     /'
  else
    tail -20 "$LOGDIR/deploy.log"; bad "[7] deploy gagal — sumber sudah r97 di repo; kirim /tmp/r97/deploy.log (bisa diulang: npx wrangler deploy)"; exit 1
  fi
fi

# ---------- [8] asap live (verifikasi pasca-deploy; sadar chunk lazy + css) ----------
if [ "$R97_DRYRUN" = "1" ]; then
  echo "[8] DRY-RUN — asap live DILEWATI"
else
  echo "[8] asap live ($BASE) …"
  code() { curl -s -m 20 -o /dev/null -w '%{http_code}' "$1"; }
  cek_aset() { # <label> <url> <penanda...>
    local nm=$1 url=$2; shift 2
    local hdr=/tmp/r97-h.txt jis=/tmp/r97-b.js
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
    cek_aset "2 main ($MAINF)" "$BASE/assets/$MAINF" "2.94" "sl.kbd" "parallelSave" "visualViewport" || ASR=1
  else bad "asap 2 main :: nama bundel utama tak terbaca"; ASR=1; fi
  GSF=$(ls dist/assets/GalleryScreen-*.js 2>/dev/null | head -1 | xargs -r basename)
  [ -n "$GSF" ] || GSF=$(curl -s -m 30 "$BASE/assets/$MAINF" | grep -oE 'GalleryScreen-[^"?]+\.js' | head -1)
  if [ -n "$GSF" ]; then
    cek_aset "3 GalleryScreen ($GSF)" "$BASE/assets/$GSF" "holdring" "qlk-act" "qlkbg" "Salin ke papan" "Aksi cepat" || ASR=1
  else bad "asap 3 GalleryScreen :: nama chunk tak terbaca (pelajaran R89b: cek chunk lazy, bukan bundel utama)"; ASR=1; fi
  CSSF=$(ls dist/assets/app-*.css 2>/dev/null | head -1 | xargs -r basename)
  [ -n "$CSSF" ] || CSSF=$(curl -s -m 20 "$BASE/" | grep -oE 'app-[^"?]+\.css' | head -1)
  if [ -n "$CSSF" ]; then
    cek_aset "4 css ($CSSF)" "$BASE/assets/$CSSF" "holdring" "qlkbg" "kbdtop" || ASR=1
  else bad "asap 4 css :: nama tak terbaca"; ASR=1; fi
  SWC=$(code "$BASE/sw.js")
  [ "$SWC" = "200" ] && ok "asap 5 sw.js :: 200 (R97 tak menyentuh SW — versi tetap)" || { bad "asap 5 sw.js :: $SWC"; ASR=1; }
  [ "$(code "$BASE/admin")" = "200" ] && ok "asap 6 /admin :: 200" || { bad "asap 6 /admin :: $(code "$BASE/admin")"; ASR=1; }
  S1=$(code "$BASE/api/live/signal")
  case "$S1" in 401|403) ok "asap 7 live/signal :: $S1 (auth aktif — normal)";; *) bad "asap 7 live/signal :: $S1"; ASR=1;; esac
  S2=$(curl -s -m 20 -o /dev/null -w '%{http_code}' -X POST "$BASE/api/uploads/reserve")
  case "$S2" in 401|403) ok "asap 8 uploads/reserve :: $S2 (auth aktif — normal)";; *) bad "asap 8 uploads/reserve :: $S2"; ASR=1;; esac
  MAN=$(curl -s -m 20 "$BASE/api/branding/manifest")
  echo "$MAN" | grep -q 'share_target' && ok "asap 9 manifest :: share_target R95 tetap ada" || { bad "asap 9 manifest :: tanpa share_target"; ASR=1; }
  if [ "$ASR" = "1" ]; then
    echo "  -- sebagian asap gagal. Bila aplikasi tetap terbuka normal, kemungkinan cuma"
    echo "     verifikasi; bila perlu kembali ke r95: bash /root/r97-revert.sh"
  else
    ok "[8] asap live 9/9 HIJAU"
  fi
fi

# ---------- [9] revert ----------
cat > /root/r97-revert.sh <<'R97_REV_EOF'
#!/usr/bin/env bash
set -u
cd /opt/fcam-rebuilt || { echo "repo tidak ada"; exit 1; }
B="__R97_BACKUP__"
restore() { if [ -f "$B/$1" ]; then cp -a "$B/$1" "$1" && echo "dipulihkan: $1"; else echo "[!] cadangan tidak ada: $B/$1 — $1 TIDAK dipulihkan!"; fi; }
restore 'src/lib/kbd.ts'
restore 'src/screens/GalleryScreen.tsx'
restore 'src/styles/app.css'
restore 'src/lib/settings.ts'
restore 'src/lib/photos.ts'
restore 'src/screens/SettingsScreen.tsx'
restore 'src/lib/quicklook.ts'
restore 'tests/quicklook.test.ts'
rm -f src/lib/autodownload.ts tests/r97-lapangan.test.ts src/lib/radialmenu.ts tests/r96-lapangan.test.ts
echo "dihapus (baru/orfan): src/lib/autodownload.ts tests/r97-lapangan.test.ts (+orfan r96 bila ada)"
npm run build && ./node_modules/.bin/wrangler deploy
echo "revert r97 selesai — versi kembali:"
grep -oE "APP_VERSION = '[0-9.]+'" src/lib/settings.ts | head -1
R97_REV_EOF
sed -i "s|__R97_BACKUP__|$BACKUP|g" /root/r97-revert.sh
chmod +x /root/r97-revert.sh
ok "[9] revert siap :: /root/r97-revert.sh (backup: $BACKUP)"

# ---------- [10] laporan ----------
echo
echo "================= LAPORAN r97 ================="
echo "[FITUR A] TAHAN KARTU -> CINCIN -> QUICK LOOK + AKSI CEPAT"
echo "   pakai : tahan kartu foto/video di galeri:"
echo "           0-0,4 dtk  : ketukan biasa (buka Detail — tidak berubah)"
echo "           0,4-1 dtk  : menahan (belum ada visual)"
echo "           1-2,5 dtk  : CINCIN PROGRES mengisi di titik tekan"
echo "           LEPAS < 2,5 dtk : menu konteks biasa (klik-kanan)"
echo "           TAHAN 2,5 dtk  : QUICK LOOK TERBUKA — pratinjau besar"
echo "             + tombol aksi cepat ala menu klik-kanan: Buka /"
echo "             Ubah nama / Bagikan / Salin ke papan / Unduh —"
echo "             BERTAHAN walau jari diangkat; tutup lewat ketuk"
echo "             latar / tombol ✕ / Esc (ala menu tekan-lama iOS)"
echo "           geser jauh sebelum 0,4 dtk = batal (menggulir)"
echo "   PC tetap: klik = buka, klik kanan = menu konteks."
echo "[FITUR B] SIMPAN PARALEL — unduh otomatis ke perangkat"
echo "   aktifkan: Pengaturan -> saklar 'Simpan paralel — unduh"
echo "             otomatis ke perangkat' (default MATI, per perangkat)"
echo "   efek  : setiap foto/video/suara BARU tetap tersimpan di Ocami"
echo "           seperti biasa DAN berkas yang sama otomatis terunduh ke"
echo "           folder Unduhan perangkat (ocami_foto_YYYYMMDD_jammenit.ext)"
echo "           — staf tinggal buka aplikasi pihak ketiga untuk menyunting."
echo "[FITUR C] ROBUST KEYBOARD — GBoard ditutup paksa"
echo "   - React merender ulang kolom & mengembalikan inputmode ->"
echo "     dinetralkan ulang SEKETIKA (pengamat atribut)"
echo "   - keyboard OS lolos sekejap pun (viewport susut >120px saat"
echo "     kolom difokus) -> blur+fokus ulang: GBoard tertutup paksa,"
echo "     papan Ocami tetap; maks 3 ulang/kejadian (anti osilasi)"
echo "   - setelan tinggi + melayang (r96) tetap: ⚙ di bilah atas papan"
echo "[CATATAN]"
echo "   - murni sisi klien: TANPA migrasi D1, TANPA ubah manifest/ikon/SW"
echo "     -> APK TIDAK perlu dibangun ulang"
echo "   - perangkat pengguna: tutup-buka aplikasi sekali (app shell"
echo "     menyegarkan otomatis, pola R70)"
echo "   - revert: bash /root/r97-revert.sh"
echo "   - backup: $BACKUP + scripts/patch-backups/*.r97"
echo "   - log   : $LOGDIR"
echo "=================================================="
echo "r97 selesai — versi aplikasi sekarang: $(grep -oE "APP_VERSION = '[0-9.]+'" src/lib/settings.ts | head -1)"
