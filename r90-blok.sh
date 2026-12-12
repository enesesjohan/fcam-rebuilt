#!/usr/bin/env bash
# ============================================================================
# BLOK-R90 — "SAMPAH" (RECYCLE BIN) + EKSPOR XLSX ADMIN
# Pemilik & penerbit kode PWA: Z.ai · pola blok R84-R89 (copy-paste)
#
#   GAP AUDIT #3 (satu-satunya yang NYATA dari audit fitur): photos TIDAK
#   punya soft delete — DELETE /api/photos/:id langsung memusnahkan berkas
#   (gudang VPS + R2 darurat) + baris D1 + thumbnail + kuota. Salah hapus
#   = hilang PERMANEN, tidak bisa dipulihkan.
#
#   (1) MIGRASI 0020: kolom archived + archived_at + indeks sampah
#       (diterapkan SEBELUM deploy supaya worker baru tidak pernah sempat
#       menulis ke kolom yang belum ada).
#   (2) DELETE /api/photos/:id kini = MASUK SAMPAH (UPDATE archived=1;
#       berkas & kuota TIDAK disentuh). ?purge=1 = hapus permanen (logika
#       lama). BARU: POST /api/photos/:id/restore + POST /api/trash/purge
#       (kosongkan sampah, maks 500 item per permintaan).
#   (3) SEMUA daftar aktif difilter archived=0: galeri, hitungan sync,
#       jumlah foto folder, dasbor admin, salin foto, album publik R17 +
#       kandidat staf (peta kolom "deleted"->"archived" — mekanisme yang
#       sudah ada, tinggal diaktifkan).
#   (4) FEED SYNC: archived=1 dilaporkan sebagai deleted:true -> semua
#       perangkat menghapusnya dari galeri lokal; restore memicu trigger
#       trg_photos_upd -> foto muncul lagi. Perilaku klien LAMA tetap
#       benar (klien 2.86 ke bawah tidak perlu di-upgrade dulu).
#   (5) CRON harian (03:43 WIB): item sampah >30 hari dihapus permanen +
#       kuota dikembalikan (maks 200 item/malam — sisanya menyusul).
#   (6) UI GALERI: tombol Sampah di bilah alat -> modal daftar (thumbnail
#       dari server) + Pulihkan / Hapus permanen / Kosongkan sampah;
#       teks konfirmasi hapus kini menyebut Sampah 30 hari.
#   (7) PATCH /api/photos/:id menolak item sampah (409 photo_archived).
#   (8) ADMIN: dasbor + tabel workspace + kolom "Di Sampah" di CSV;
#       label audit baru (photo_trash/photo_restore/photo_purge/trash_purge).
#   (9) XLSX: src/lib/xlsx.ts — berkas .xlsx ASLI dirakit dari buildZip
#       yang sudah ada (ZIP store + inlineStr; TANPA dependensi baru;
#       sudah diverifikasi: ZIP CRC sah + semua bagian XML valid).
#       Tombol "Ekspor Excel" di tab Workspace admin.
#
# Versi 2.86 -> 2.87 · BARU tests/r90-sampah.test.ts (14 uji; total 526)
# TANPA perubahan manifest/ikon/SW/scope (pembaruan aset via app-shell
# refresh R70 — konvensi R89; SW tetap v18).
#
# URUTAN AMAN: patch -> MIGRASI D1 -> uji -> build -> deploy -> asap.
# (Migrasi duluan: worker lama 2.86 tak tersentuh kolom baru; bila migrasi
#  gagal, blok BERHENTI sebelum deploy — produksi tetap 2.86 yang sehat.)
# ============================================================================
set -u
BASIS="/opt/fcam-rebuilt"
echo "BLOK-R90 · basis: $BASIS · patcher: scripts/r90/r90_patch.mjs"
echo "== R90 PATCHER: sampah (soft delete 30 hari) + restore + ekspor XLSX == $(date -u +%Y-%m-%dT%H:%M:%S).000Z =="
echo "BASIS: $BASIS"
echo

echo "== [1] gerbang =="
if [ ! -d "$BASIS" ]; then echo "  gerbang GAGAL: basis tidak ada"; exit 1; fi
cd "$BASIS" || { echo "  gerbang GAGAL: tidak bisa cd"; exit 1; }
command -v node >/dev/null 2>&1 || { echo "  gerbang GAGAL: node tidak ada"; exit 1; }
command -v npx  >/dev/null 2>&1 || { echo "  gerbang GAGAL: npx tidak ada"; exit 1; }
[ -f vitest.config.ts ] || { echo "  gerbang GAGAL: vitest.config.ts (R84) tidak ada — dasar salah"; exit 1; }
[ -f wrangler.jsonc ]  || { echo "  gerbang GAGAL: wrangler.jsonc tidak ada — dasar salah"; exit 1; }
[ -f worker/migrations/0019_super_admin.sql ] || { echo "  gerbang GAGAL: migrasi 0019 tidak ada — dasar bukan R64+"; exit 1; }
echo "  gerbang OK · node $(node -v)"
echo

echo "== [2] GUARD (tri-state) =="
ST="src/lib/settings.ts"
if grep -q "APP_VERSION = '2.87'" "$ST" 2>/dev/null; then
  echo "  settings.ts: R90 dikenali -> SUDAH DIPASANG (blok tidak mengubah apa pun)"
  echo "  (bila maksudnya menjalankan ulang uji/deploy: npx vitest run && npx wrangler deploy)"
  exit 0
elif grep -q "APP_VERSION = '2.86'" "$ST" 2>/dev/null; then
  echo "  settings.ts: R89 (2.86) dikenali -> PASANG"
else
  echo "  settings.ts: versi tidak dikenal -> STOP (dasar bukan R89 bersih)"; exit 1
fi
if grep -q '"version": "2.86.0"' package.json; then echo "  package.json: 2.86.0 dikenali -> PASANG"
elif grep -q '"version": "2.87.0"' package.json; then echo "  package.json: sudah 2.87.0 -> STOP (setengah terpasang? pulihkan dari scripts/patch-backups/ *.r90)"; exit 1
else echo "  package.json: versi tidak dikenal -> STOP"; exit 1; fi
# penanda pra-R90 wajib ada (dasar R89 murni)
grep -q "route('DELETE', '/api/photos/:id'" worker/src/data.ts || { echo "  data.ts: penanda pra-R90 tidak ada -> STOP"; exit 1; }
grep -q "interface Row" worker/src/sync.ts               || { echo "  sync.ts: penanda pra-R90 tidak ada -> STOP"; exit 1; }
grep -q '"deleted": null' worker/src/share.ts            || { echo "  share.ts: penanda pra-R90 tidak ada -> STOP"; exit 1; }
grep -q "AS photoCount" worker/src/folders.ts            || { echo "  folders.ts: penanda pra-R90 tidak ada -> STOP"; exit 1; }
grep -q "AS starred_count" worker/src/admin.ts           || { echo "  admin.ts: penanda pra-R90 tidak ada -> STOP"; exit 1; }
grep -q "Foto sumber tidak ditemukan" worker/src/photocopy.ts || { echo "  photocopy.ts: penanda pra-R90 tidak ada -> STOP"; exit 1; }
grep -q "async scheduled" worker/src/index.ts            || { echo "  index.ts: penanda pra-R90 tidak ada -> STOP"; exit 1; }
grep -q "deletePhoto" src/lib/api.ts                     || { echo "  api.ts: penanda pra-R90 tidak ada -> STOP"; exit 1; }
grep -q "workspaceCsvRows" src/lib/csv.ts                || { echo "  csv.ts: penanda pra-R90 tidak ada -> STOP"; exit 1; }
grep -q "Ekspor CSV" src/admin/AdminApp.tsx              || { echo "  AdminApp.tsx: penanda pra-R90 tidak ada -> STOP"; exit 1; }
grep -q "appConfirm" src/screens/GalleryScreen.tsx       || { echo "  GalleryScreen.tsx: penanda pra-R90 tidak ada -> STOP"; exit 1; }
grep -q "buildZip" src/lib/zip.ts                        || { echo "  zip.ts: penanda pra-R90 tidak ada -> STOP"; exit 1; }
# penanda R90 tidak boleh ada (dasar bersih)
if grep -q "photo_trash" worker/src/data.ts 2>/dev/null; then echo "  data.ts: penanda R90 sudah ada -> STOP (setengah terpasang)"; exit 1; fi
if grep -q "AS archived" worker/src/sync.ts 2>/dev/null; then echo "  sync.ts: penanda R90 sudah ada -> STOP"; exit 1; fi
if grep -q "trashList" src/lib/api.ts 2>/dev/null; then echo "  api.ts: penanda R90 sudah ada -> STOP"; exit 1; fi
if grep -q "trashOpen" src/screens/GalleryScreen.tsx 2>/dev/null; then echo "  GalleryScreen.tsx: penanda R90 sudah ada -> STOP"; exit 1; fi
if grep -q "Ekspor Excel" src/admin/AdminApp.tsx 2>/dev/null; then echo "  AdminApp.tsx: penanda R90 sudah ada -> STOP"; exit 1; fi
for f in worker/migrations/0020_photo_trash.sql src/lib/trash.ts src/lib/xlsx.ts tests/r90-sampah.test.ts; do
  if [ -f "$f" ]; then echo "  $f SUDAH ADA -> STOP (bukan dasar R89 murni)"; exit 1; fi
done
echo "  GUARD OK: dasar R89 (2.86) bersih dikenali."
echo

echo "== [3] pasang =="
mkdir -p scripts/r90
cat > scripts/r90/r90_patch.mjs <<'R90_PATCH_EOF'
#!/usr/bin/env node
// R90 PATCHER — "SAMPAH" (recycle bin / soft delete) + EKSPOR XLSX ADMIN.
// Pemilik kode: Z.ai. Jalur: blok r90-blok.sh menulis berkas ini lalu
// menjalankannya. Idempoten-guard: berhenti rapi bila R90 sudah terpasang.
//
//  GAP AUDIT #3 (satu-satunya yang nyata): photos TIDAK punya soft delete —
//  DELETE /api/photos/:id langsung memusnahkan berkas (R2/VPS + R2 darurat)
//  + baris D1 + thumbnail. Salah hapus = hilang permanen.
//
//  (1) MIGRASI 0020: kolom archived + archived_at (+ indeks sampah).
//  (2) DELETE /api/photos/:id kini = MASUK SAMPAH (UPDATE archived=1;
//      berkas & kuota TIDAK disentuh); ?purge=1 = hapus permanen (logika
//      lama, hanya utk item sampah). BARU POST /api/photos/:id/restore +
//      POST /api/trash/purge (kosongkan sampah).
//  (3) SEMUA daftar aktif difilter archived=0 (galeri, hitungan sync,
//      jumlah folder, dasbor admin, salin foto, album publik + kandidat
//      staf via peta kolom R17 "deleted"->"archived").
//  (4) FEED SYNC: archived=1 dilaporkan sebagai deleted:true -> perangkat
//      lain menghapusnya dari galeri lokal; restore memicu trigger
//      trg_photos_upd -> foto muncul lagi. (Perilaku klien TIDAK berubah.)
//  (5) CRON harian: item sampah >30 hari dihapus permanen (maks 200/malam)
//      + kuota dikembalikan.
//  (6) UI: tombol Sampah di bilah alat galeri — modal daftar (thumbnail
//      dari server), Pulihkan / Hapus permanen / Kosongkan; teks konfirmasi
//      hapus kini menyebut Sampah 30 hari.
//  (7) PATCH /api/photos/:id menolak item sampah (409 photo_archived).
//  (8) ADMIN: dasbor + tabel workspace memuat "Di Sampah"; AUDIT_LABEL
//      + photo_trash/photo_restore/photo_purge/trash_purge.
//  (9) XLSX: src/lib/xlsx.ts — .xlsx asli dirakit dari buildZip yang sudah
//      ada (ZIP store + inlineStr; TANPA dependensi baru). Tombol "Ekspor
//      Excel" di tab Workspace (+ kolom "Di Sampah" di CSV & XLSX).
//
//  Versi 2.86 -> 2.87 · BARU tests/r90-sampah.test.ts.
//  TANPA perubahan manifest/ikon/SW/scope (pembaruan aset via app-shell
//  refresh R70 — konvensi R89).
import fs from 'node:fs';
import path from 'node:path';

const BASIS = process.argv[2] || '/opt/fcam-rebuilt';
const log = (m) => console.log(m);
const fail = (m) => { console.error('GAGAL: ' + m); process.exit(1); };

function read(rel) { return fs.readFileSync(path.join(BASIS, rel), 'utf8'); }
function write(rel, s) { fs.writeFileSync(path.join(BASIS, rel), s); }
function backup(rel) {
  const dst = path.join(BASIS, 'scripts/patch-backups', rel + '.r90');
  fs.mkdirSync(path.dirname(dst), { recursive: true });
  fs.copyFileSync(path.join(BASIS, rel), dst);
  return path.relative(BASIS, dst);
}
function once(src, oldStr, newStr, label) {
  const n = src.split(oldStr).length - 1;
  if (n !== 1) fail('penanda [' + label + '] ' + (n === 0 ? 'tidak ditemukan' : 'ambigu ' + n + 'x'));
  return src.replace(oldStr, newStr);
}
function writeNew(rel, content) {
  const p = path.join(BASIS, rel);
  if (fs.existsSync(p)) {
    const cur = fs.readFileSync(p, 'utf8');
    if (cur === content) { log('  ' + rel + ': sudah identik — lewati'); return; }
    fail(rel + ' sudah ada tapi BEDA isi — dasar tidak bersih (lihat scripts/patch-backups/ *.r90)');
  }
  fs.mkdirSync(path.dirname(p), { recursive: true });
  fs.writeFileSync(p, content);
  log('  ' + rel + ': BARU (' + content.length + ' bita)');
}

// ---- GUARD: tri-state ----
const st = read('src/lib/settings.ts');
const pj = read('package.json');
if (st.includes("APP_VERSION = '2.87'")) { log('  settings.ts: R90 SUDAH terpasang — tidak ada yang dilakukan.'); process.exit(0); }
if (!st.includes("APP_VERSION = '2.86'")) fail('settings.ts bukan 2.86 (pra-R90) — dasar tidak dikenal.');
if (!pj.includes('"version": "2.86.0"')) fail('package.json bukan 2.86.0 — dasar tidak dikenal.');
for (const [rel, marker] of [
  ['worker/src/data.ts', "route('DELETE', '/api/photos/:id'"],
  ['worker/src/sync.ts', 'interface Row'],
  ['worker/src/index.ts', 'async scheduled'],
  ['worker/src/folders.ts', 'AS photoCount'],
  ['worker/src/admin.ts', 'AS starred_count'],
  ['worker/src/share.ts', '"deleted": null'],
  ['worker/src/photocopy.ts', 'Foto sumber tidak ditemukan'],
  ['src/lib/api.ts', 'deletePhoto'],
  ['src/lib/csv.ts', 'workspaceCsvRows'],
  ['src/admin/AdminApp.tsx', 'Ekspor CSV'],
  ['src/screens/GalleryScreen.tsx', 'appConfirm'],
  ['src/lib/zip.ts', 'buildZip'],
  ['worker/migrations/0019_super_admin.sql', 'super'],
]) { if (!read(rel).includes(marker)) fail('penanda pra-R90 tidak ada di ' + rel + ' (' + marker + ')'); }
for (const [rel, marker] of [
  ['worker/src/data.ts', 'photo_trash'],
  ['worker/src/sync.ts', 'AS archived'],
  ['worker/src/share.ts', '"deleted": "archived"'],
  ['src/lib/api.ts', 'trashList'],
  ['src/screens/GalleryScreen.tsx', 'trashOpen'],
  ['src/admin/AdminApp.tsx', 'Ekspor Excel'],
]) { if (read(rel).includes(marker)) fail('penanda R90 sudah ada di ' + rel + ' — dasar tidak bersih'); }
for (const rel of ['worker/migrations/0020_photo_trash.sql', 'src/lib/trash.ts', 'src/lib/xlsx.ts', 'tests/r90-sampah.test.ts']) {
  if (fs.existsSync(path.join(BASIS, rel))) fail(rel + ' SUDAH ADA — dasar tidak bersih (bukan R89 murni)');
}
log('  GUARD OK: dasar R89 (2.86) dikenali.');

// ================ 1. worker/migrations/0020_photo_trash.sql ================
writeNew('worker/migrations/0020_photo_trash.sql',
`-- R90: SAMPAH (recycle bin) — hapus foto jadi arsip sementara, bukan hilang permanen.
-- archived=0 aktif · archived=1 di sampah (archived_at = waktu masuk sampah).
-- Item sampah dibersihkan otomatis 30 hari oleh cron harian (index.ts scheduled).
-- Terapkan dengan: npx wrangler d1 execute sekolah-lens-v2 --remote --file=worker/migrations/0020_photo_trash.sql
ALTER TABLE photos ADD COLUMN archived INTEGER NOT NULL DEFAULT 0;
ALTER TABLE photos ADD COLUMN archived_at INTEGER NOT NULL DEFAULT 0;
CREATE INDEX idx_photos_trash ON photos(account_id, archived, archived_at);
`);

// ================ 2. worker/src/data.ts ================
{
  const rel = 'worker/src/data.ts';
  let s = read(rel);
  const bak = backup(rel);

  // (2a) hitungan sync/status tidak menghitung item sampah
  s = once(s,
    "    const n = await c.env.DB.prepare('SELECT COUNT(*) n FROM photos WHERE account_id=?1').bind(a.id).first<{ n: number }>();",
    "    const n = await c.env.DB.prepare('SELECT COUNT(*) n FROM photos WHERE account_id=?1 AND archived=0').bind(a.id).first<{ n: number }>(); // R90: sampah tidak dihitung",
    'sync/status archived=0');

  // (2b) GET /api/photos — dukung ?archived=1 (daftar isi Sampah)
  s = once(s,
`  route('GET', '/api/photos', async (c) => {
    const a = await requireAuth(c);
    const limit = Math.min(200, Math.max(1, Number(c.url.searchParams.get('limit')) || 50));
    const offset = Math.max(0, Number(c.url.searchParams.get('offset')) || 0);
    const r = await c.env.DB.prepare(
      'SELECT id,kind,filename,child_name AS childName,class_name AS className,activity_name AS activityName,note,extra_names,captured_at AS capturedAt,mime,size_bytes AS size,version,folder_id AS folderId,device_id AS deviceId,device_label AS deviceLabel FROM photos WHERE account_id=?1 ORDER BY captured_at DESC LIMIT ?2 OFFSET ?3',
    ).bind(a.id, limit, offset).all();
    return json({ photos: r.results.map((row) => { const { extra_names, ...rest } = row as Record<string, unknown>; return { ...rest, extraNames: parseExtraNames(extra_names) }; }) }); // R47: foto bersama
  }),`,
`  route('GET', '/api/photos', async (c) => {
    const a = await requireAuth(c);
    const limit = Math.min(200, Math.max(1, Number(c.url.searchParams.get('limit')) || 50));
    const offset = Math.max(0, Number(c.url.searchParams.get('offset')) || 0);
    const archived = c.url.searchParams.get('archived') === '1' ? 1 : 0; // R90: 1 = isi Sampah (urut terbaru masuk)
    const r = await c.env.DB.prepare(
      archived
        ? 'SELECT id,kind,filename,child_name AS childName,class_name AS className,activity_name AS activityName,note,extra_names,captured_at AS capturedAt,archived_at AS archivedAt,mime,size_bytes AS size,version,folder_id AS folderId,device_id AS deviceId,device_label AS deviceLabel FROM photos WHERE account_id=?1 AND archived=1 ORDER BY archived_at DESC LIMIT ?2 OFFSET ?3'
        : 'SELECT id,kind,filename,child_name AS childName,class_name AS className,activity_name AS activityName,note,extra_names,captured_at AS capturedAt,mime,size_bytes AS size,version,folder_id AS folderId,device_id AS deviceId,device_label AS deviceLabel FROM photos WHERE account_id=?1 AND archived=0 ORDER BY captured_at DESC LIMIT ?2 OFFSET ?3',
    ).bind(a.id, limit, offset).all();
    return json({ photos: r.results.map((row) => { const { extra_names, ...rest } = row as Record<string, unknown>; return { ...rest, extraNames: parseExtraNames(extra_names) }; }) }); // R47: foto bersama; R90: archived=1 -> daftar sampah (+archivedAt)
  }),`,
    'GET /apiphotos archived param');

  // (2c) GET /api/photos/:id — bawa status sampah
  s = once(s,
    "      'SELECT id,kind,filename,child_name AS childName,class_name AS className,activity_name AS activityName,note,extra_names,captured_at AS capturedAt,mime,size_bytes AS size,version,folder_id AS folderId,device_id AS deviceId,device_label AS deviceLabel FROM photos WHERE account_id=?1 AND id=?2',",
    "      'SELECT id,kind,filename,child_name AS childName,class_name AS className,activity_name AS activityName,note,extra_names,captured_at AS capturedAt,archived,archived_at AS archivedAt,mime,size_bytes AS size,version,folder_id AS folderId,device_id AS deviceId,device_label AS deviceLabel FROM photos WHERE account_id=?1 AND id=?2', // R90: + status sampah",
    'GET photo by id + archived');

  // (2d) PATCH — item sampah ditolak (harus dipulihkan dulu)
  s = once(s,
    "    const n = validateNameOrEmpty(b.childName); const k = validateClass(b.className); const t = validateActivity(b.activityName);",
    "    // R90: foto di sampah tidak boleh disunting — pulihkan dulu dari Sampah.\n    const arcRow = await c.env.DB.prepare('SELECT archived AS arc FROM photos WHERE account_id=?1 AND id=?2').bind(a.id, c.params.id).first<{ arc: number }>();\n    if (!arcRow) throw new HttpError(404, 'not_found', 'Foto tidak ditemukan.');\n    if (arcRow.arc) throw new HttpError(409, 'photo_archived', 'Foto ada di Sampah — pulihkan dulu untuk menyunting.');\n    const n = validateNameOrEmpty(b.childName); const k = validateClass(b.className); const t = validateActivity(b.activityName);",
    'PATCH guard sampah');

  // (2e) DELETE -> soft delete / purge + rute restore + kosongkan sampah
  s = once(s,
`  route('DELETE', '/api/photos/:id', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const row = await c.env.DB.prepare('SELECT r2_key,size_bytes FROM photos WHERE account_id=?1 AND id=?2').bind(a.id, c.params.id)
      .first<{ r2_key: string; size_bytes: number }>();
    if (!row) return json({ ok: true, alreadyDeleted: true });
    let delOk = false;
    if (mediaConfigured(c.env)) delOk = await mediaDeleteSmart(c.env, row.r2_key); // gudang VPS + R2 darurat sekaligus
    else { try { await c.env.PHOTOS.delete(row.r2_key); delOk = true; } catch { delOk = false; } }
    if (!delOk) throw new HttpError(502, 'storage_error', 'Foto cloud belum bisa dihapus. Coba lagi.');
    await c.env.DB.batch([
      c.env.DB.prepare('UPDATE accounts SET used_bytes=MAX(0,used_bytes-?1) WHERE id=?2 AND EXISTS(SELECT 1 FROM photos WHERE account_id=?2 AND id=?3)').bind(row.size_bytes, a.id, c.params.id),
      c.env.DB.prepare('DELETE FROM photos WHERE account_id=?1 AND id=?2').bind(a.id, c.params.id),
    ]);
    try { await c.env.PHOTOS.delete(thumbKey(a.id, c.params.id)); } catch { /* thumbnail yatim tidak berbahaya */ }
    await audit(c.env, a.id, 'photo_delete');
    return json({ ok: true });
  }),
];`,
`  // R90: SAMPAH — DELETE kini berarti MASUK SAMPAH (arsip sementara 30 hari,
  // berkas & kuota tidak disentuh, bisa dipulihkan). ?purge=1 menghapus
  // PERMANEN (logika lama; dipakai tombol "Hapus permanen" di modal Sampah).
  route('DELETE', '/api/photos/:id', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const row = await c.env.DB.prepare('SELECT r2_key,size_bytes,archived FROM photos WHERE account_id=?1 AND id=?2').bind(a.id, c.params.id)
      .first<{ r2_key: string; size_bytes: number; archived: number }>();
    if (!row) return json({ ok: true, alreadyDeleted: true });
    const purge = c.url.searchParams.get('purge') === '1';
    if (!row.archived && !purge) {
      // Soft delete: trigger trg_photos_upd memberi tahu perangkat lain (feed
      // sync membaca archived=1 sebagai deleted) — galeri semua perangkat
      // kehilangan item ini, berkas tetap utuh utk pemulihan.
      const r = await c.env.DB.prepare('UPDATE photos SET archived=1, archived_at=?3, updated_at=?3, version=version+1 WHERE account_id=?1 AND id=?2 AND archived=0')
        .bind(a.id, c.params.id, now()).run();
      if (!r.meta.changes) return json({ ok: true, alreadyDeleted: true });
      await audit(c.env, a.id, 'photo_trash');
      return json({ ok: true, trashed: true });
    }
    if (row.archived && !purge) return json({ ok: true, trashed: true }); // idempoten: sudah di sampah
    // Hapus permanen (purge=1; utk item aktif berarti langsung permanen).
    let delOk = false;
    if (mediaConfigured(c.env)) delOk = await mediaDeleteSmart(c.env, row.r2_key); // gudang VPS + R2 darurat sekaligus
    else { try { await c.env.PHOTOS.delete(row.r2_key); delOk = true; } catch { delOk = false; } }
    if (!delOk) throw new HttpError(502, 'storage_error', 'Foto cloud belum bisa dihapus. Coba lagi.');
    await c.env.DB.batch([
      c.env.DB.prepare('UPDATE accounts SET used_bytes=MAX(0,used_bytes-?1) WHERE id=?2 AND EXISTS(SELECT 1 FROM photos WHERE account_id=?2 AND id=?3)').bind(row.size_bytes, a.id, c.params.id),
      c.env.DB.prepare('DELETE FROM photos WHERE account_id=?1 AND id=?2').bind(a.id, c.params.id),
    ]);
    try { await c.env.PHOTOS.delete(thumbKey(a.id, c.params.id)); } catch { /* thumbnail yatim tidak berbahaya */ }
    await audit(c.env, a.id, purge ? 'photo_purge' : 'photo_delete');
    return json({ ok: true, purged: true });
  }),

  // R90: pulihkan item dari sampah -> trigger memberi tahu perangkat lain,
  // foto muncul lagi di galeri semua perangkat.
  route('POST', '/api/photos/:id/restore', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const r = await c.env.DB.prepare('UPDATE photos SET archived=0, updated_at=?3, version=version+1 WHERE account_id=?1 AND id=?2 AND archived=1')
      .bind(a.id, c.params.id, now()).run();
    if (!r.meta.changes) {
      const ex = await c.env.DB.prepare('SELECT 1 AS x FROM photos WHERE account_id=?1 AND id=?2').bind(a.id, c.params.id).first();
      if (!ex) throw new HttpError(404, 'not_found', 'Foto tidak ditemukan.');
      return json({ ok: true, alreadyActive: true }); // memang tidak di sampah
    }
    await audit(c.env, a.id, 'photo_restore');
    return json({ ok: true });
  }),

  // R90: kosongkan sampah — hapus permanen semua isi sampah workspace ini
  // (maks 500 item per permintaan; sisa bisa diulang).
  route('POST', '/api/trash/purge', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const rows = await c.env.DB.prepare('SELECT id,r2_key,size_bytes FROM photos WHERE account_id=?1 AND archived=1 LIMIT 500').bind(a.id)
      .all<{ id: string; r2_key: string; size_bytes: number }>();
    let n = 0; let freed = 0;
    const stmts = [];
    for (const row of rows.results) {
      let delOk = false;
      if (mediaConfigured(c.env)) delOk = await mediaDeleteSmart(c.env, row.r2_key);
      else { try { await c.env.PHOTOS.delete(row.r2_key); delOk = true; } catch { delOk = false; } }
      if (!delOk) continue; // berkas gagal dihapus: baris dipertahankan, coba lagi nanti
      stmts.push(c.env.DB.prepare('DELETE FROM photos WHERE account_id=?1 AND id=?2').bind(a.id, row.id));
      try { await c.env.PHOTOS.delete(thumbKey(a.id, row.id)); } catch { /* thumbnail yatim tidak berbahaya */ }
      n++; freed += row.size_bytes;
    }
    if (stmts.length) {
      stmts.push(c.env.DB.prepare('UPDATE accounts SET used_bytes=MAX(0,used_bytes-?1) WHERE id=?2').bind(freed, a.id));
      await c.env.DB.batch(stmts);
    }
    await audit(c.env, a.id, 'trash_purge', 'n=' + n);
    return json({ ok: true, purged: n, freedBytes: freed });
  }),
];`,
    'DELETE soft + restore + trash purge');

  write(rel, s);
  log('  data.ts: terpatch (sampah ' + bak + ')');
}

// ================ 3. worker/src/sync.ts ================
{
  const rel = 'worker/src/sync.ts';
  let s = read(rel);
  const bak = backup(rel);

  // (3a) Row + kolom archived
  s = once(s,
    "interface Row { id: string; seq: number; filename: string | null; child_name: string; class_name: string; activity_name: string; note: string; extra_names: string; starred: number; captured_at: number; saved_at: number; mime: string; size_bytes: number; version: number; device_id: string; device_label: string; kind: string; folder_id: string | null } // R22; R47: extra_names; R50: starred",
    "interface Row { id: string; seq: number; filename: string | null; child_name: string; class_name: string; activity_name: string; note: string; extra_names: string; starred: number; captured_at: number; saved_at: number; mime: string; size_bytes: number; version: number; device_id: string; device_label: string; kind: string; folder_id: string | null; archived: number } // R22; R47: extra_names; R50: starred; R90: archived (item sampah dibaca perangkat lain sebagai terhapus)",
    'Row + archived');

  // (3b) SELECT feed + archived
  s = once(s,
    "              p.size_bytes AS size_bytes, p.version AS version, p.device_id AS device_id, p.device_label AS device_label, p.kind AS kind, p.folder_id AS folder_id",
    "              p.size_bytes AS size_bytes, p.version AS version, p.device_id AS device_id, p.device_label AS device_label, p.kind AS kind, p.folder_id AS folder_id, p.archived AS archived",
    'feed SELECT + archived');

  // (3c) mapping: sampah = deleted bagi perangkat lain
  s = once(s,
    "      changes: list.map((r) => r.filename === null",
    "      changes: list.map((r) => r.filename === null || r.archived === 1 // R90: di sampah = terhapus bagi perangkat lain (restore memicu trigger -> muncul lagi)",
    'mapping archived -> deleted');

  write(rel, s);
  log('  sync.ts: terpatch (feed sampah ' + bak + ')');
}

// ================ 4. worker/src/folders.ts ================
{
  const rel = 'worker/src/folders.ts';
  let s = read(rel);
  const bak = backup(rel);
  s = once(s,
    "      '(SELECT COUNT(*) FROM photos p WHERE p.account_id=f.account_id AND p.folder_id=f.id) AS photoCount ' +",
    "      '(SELECT COUNT(*) FROM photos p WHERE p.account_id=f.account_id AND p.folder_id=f.id AND p.archived=0) AS photoCount ' + // R90: item sampah tidak dihitung (tetap mempertahankan folder_id supaya pulih kembali ke foldernya)",
    'folder photoCount archived=0');
  write(rel, s);
  log('  folders.ts: terpatch (' + bak + ')');
}

// ================ 5. worker/src/admin.ts ================
{
  const rel = 'worker/src/admin.ts';
  let s = read(rel);
  const bak = backup(rel);

  // (5a) daftar workspace: foto aktif / favorit / sampah
  s = once(s,
`              (SELECT COUNT(*) FROM photos p WHERE p.account_id = a.id) AS photo_count,
              (SELECT COUNT(*) FROM photos p2 WHERE p2.account_id = a.id AND p2.starred = 1) AS starred_count`,
`              (SELECT COUNT(*) FROM photos p WHERE p.account_id = a.id AND p.archived = 0) AS photo_count,
              (SELECT COUNT(*) FROM photos p2 WHERE p2.account_id = a.id AND p2.starred = 1 AND p2.archived = 0) AS starred_count,
              (SELECT COUNT(*) FROM photos p3 WHERE p3.account_id = a.id AND p3.archived = 1) AS trash_count`,
    'workspaces subquery sampah');
  s = once(s,
    "photo_count: number; starred_count: number }>();",
    "photo_count: number; starred_count: number; trash_count: number }>();",
    'workspaces tipe + trash_count');
  s = once(s,
    "        photoCount: w.photo_count, starredCount: w.starred_count, createdAt: w.created_at, // R51 #2: favorit utk dasbor + CSV",
    "        photoCount: w.photo_count, starredCount: w.starred_count, trashCount: w.trash_count ?? 0, createdAt: w.created_at, // R51 #2: favorit utk dasbor + CSV; R90: + isi sampah",
    'workspaces mapping + trashCount');

  // (5b) dasbor: foto aktif + statistik sampah
  s = once(s,
    "    const p = await c.env.DB.prepare('SELECT COUNT(*) AS n, COALESCE(SUM(starred), 0) AS starred FROM photos')\n      .first<{ n: number; starred: number }>();",
    "    const p = await c.env.DB.prepare('SELECT COUNT(*) AS n, COALESCE(SUM(starred), 0) AS starred FROM photos WHERE archived=0') // R90: sampah dipisah\n      .first<{ n: number; starred: number }>();\n    const tr = await c.env.DB.prepare('SELECT COUNT(*) AS n, COALESCE(SUM(size_bytes), 0) AS bytes FROM photos WHERE archived=1')\n      .first<{ n: number; bytes: number }>(); // R90: isi sampah",
    'dasbor photos + trash');
  s = once(s,
    "      photos: { total: p?.n ?? 0, starred: p?.starred ?? 0 },",
    "      photos: { total: p?.n ?? 0, starred: p?.starred ?? 0 },\n      trash: { total: tr?.n ?? 0, bytes: tr?.bytes ?? 0 }, // R90: isi sampah (dibersihkan otomatis 30 hari)",
    'dasbor response + trash');

  write(rel, s);
  log('  admin.ts: terpatch (' + bak + ')');
}

// ================ 6. worker/src/photocopy.ts ================
{
  const rel = 'worker/src/photocopy.ts';
  let s = read(rel);
  const bak = backup(rel);
  s = once(s,
    "        'SELECT id,kind,filename,child_name,class_name,activity_name,note,extra_names,captured_at,mime,size_bytes,sha256,device_id,device_label,r2_key FROM photos WHERE account_id=?1 AND id=?2',",
    "        'SELECT id,kind,filename,child_name,class_name,activity_name,note,extra_names,captured_at,mime,size_bytes,sha256,device_id,device_label,r2_key FROM photos WHERE account_id=?1 AND id=?2 AND archived=0', // R90: sumber di sampah tidak bisa disalin (dilaporkan sebagai tidak ditemukan)",
    'photocopy sumber archived=0');
  write(rel, s);
  log('  photocopy.ts: terpatch (' + bak + ')');
}

// ================ 7. worker/src/share.ts ================
{
  const rel = 'worker/src/share.ts';
  let s = read(rel);
  const bak = backup(rel);

  // (7a) peta kolom R17: aktifkan "deleted" -> archived (kandidat staf otomatis terfilter)
  s = once(s,
`      "status": null,
      "deleted": null`,
`      "status": null,
      "deleted": "archived"`,
    'R17CFG deleted -> archived');

  // (7b) album publik: item sampah disembunyikan
  s = once(s,
`    ' FROM share_items i JOIN ' + ident(t.photos) + ' p ON p.' + ident(pc.id) + ' = i.photo_id' +
    ' WHERE i.album_id = ? ORDER BY i.pos ASC, i.added_at ASC LIMIT 1000';`,
`    ' FROM share_items i JOIN ' + ident(t.photos) + ' p ON p.' + ident(pc.id) + ' = i.photo_id' +
    // R90: item di sampah disembunyikan dari album publik (pemilik menganggapnya terhapus).
    ' WHERE i.album_id = ?' + (pc.deleted ? ' AND (p.' + ident(pc.deleted) + ' IS NULL OR p.' + ident(pc.deleted) + " IN (0, '0', '', 'false'))" : '') + ' ORDER BY i.pos ASC, i.added_at ASC LIMIT 1000';`,
    'album publik sembunyikan sampah');

  // (7c) kandidat staf: gambar item sampah -> 404
  s = once(s,
`        ' FROM ' + ident(t.photos) + ' WHERE ' + ident(pc.id) + ' = ? AND ' + ident(pc.ws!) + ' = ? LIMIT 1'`,
`        ' FROM ' + ident(t.photos) + ' WHERE ' + ident(pc.id) + ' = ? AND ' + ident(pc.ws!) + ' = ?' + (pc.deleted ? ' AND (' + ident(pc.deleted) + ' IS NULL OR ' + ident(pc.deleted) + " IN (0, '0', '', 'false'))" : '') + ' LIMIT 1'`,
    'kandidat staf sembunyikan sampah');

  // (7d) foto album publik: konten item sampah -> 404 gone
  s = once(s,
`        ' FROM ' + ident(t.photos) + ' WHERE ' + ident(pc.id) + ' = ? LIMIT 1'`,
`        ' FROM ' + ident(t.photos) + ' WHERE ' + ident(pc.id) + ' = ?' + (pc.deleted ? ' AND (' + ident(pc.deleted) + ' IS NULL OR ' + ident(pc.deleted) + " IN (0, '0', '', 'false'))" : '') + ' LIMIT 1'`,
    'foto album publik sembunyikan sampah');

  write(rel, s);
  log('  share.ts: terpatch (' + bak + ')');
}

// ================ 8. worker/src/index.ts ================
{
  const rel = 'worker/src/index.ts';
  let s = read(rel);
  const bak = backup(rel);

  // (8a) import mediaDeleteSmart
  s = once(s,
    "import { mediaHealthy, mediaConfigured } from './mediastore';",
    "import { mediaHealthy, mediaConfigured, mediaDeleteSmart } from './mediastore'; // R90: + pembersih sampah harian",
    'import mediaDeleteSmart');

  // (8b) cron: bersihkan sampah >30 hari (maks 200 item/malam)
  s = once(s,
`    await env.DB.batch([
      env.DB.prepare('DELETE FROM live_signals WHERE created_at < ?1').bind(t - 3_600_000),
      env.DB.prepare("UPDATE live_state SET snapshot='' WHERE snapshot<>'' AND updated_at < ?1").bind(t - 3_600_000),
    ]).catch(() => {});
  },`,
`    await env.DB.batch([
      env.DB.prepare('DELETE FROM live_signals WHERE created_at < ?1').bind(t - 3_600_000),
      env.DB.prepare("UPDATE live_state SET snapshot='' WHERE snapshot<>'' AND updated_at < ?1").bind(t - 3_600_000),
    ]).catch(() => {});
    // 5) R90: sampah — item yang sudah 30 hari dihapus permanen (berkas +
    //    baris + kuota dikembalikan; dibatasi 200 item per malam supaya cron
    //    tetap ringan — sisanya menyusul besok).
    try {
      const cut = t - 30 * 86_400_000; // selaras TRASH_RETAIN_DAYS (src/lib/trash.ts)
      const old = await env.DB.prepare('SELECT account_id, id, r2_key, size_bytes FROM photos WHERE archived=1 AND archived_at < ?1 LIMIT 200').bind(cut)
        .all<{ account_id: string; id: string; r2_key: string; size_bytes: number }>();
      if (old.results.length) {
        const stmts: D1PreparedStatement[] = [];
        const freed = new Map<string, number>();
        for (const row of old.results) {
          let delOk = false;
          if (mediaConfigured(env)) delOk = await mediaDeleteSmart(env, row.r2_key).catch(() => false);
          else { try { await env.PHOTOS.delete(row.r2_key); delOk = true; } catch { delOk = false; } }
          if (!delOk) continue; // berkas bandel: coba lagi besok
          stmts.push(env.DB.prepare('DELETE FROM photos WHERE account_id=?1 AND id=?2').bind(row.account_id, row.id));
          try { await env.PHOTOS.delete('thumbs/' + row.account_id + '/' + row.id); } catch { /* thumbnail yatim tidak berbahaya */ }
          freed.set(row.account_id, (freed.get(row.account_id) ?? 0) + row.size_bytes);
        }
        for (const [acc, bytes] of freed) stmts.push(env.DB.prepare('UPDATE accounts SET used_bytes=MAX(0,used_bytes-?1) WHERE id=?2').bind(bytes, acc));
        if (stmts.length) await env.DB.batch(stmts);
      }
    } catch { /* sampah: kegagalan malam ini dicoba lagi besok */ }
  },`,
    'cron bersihkan sampah');

  write(rel, s);
  log('  index.ts: terpatch (' + bak + ')');
}

// ================ 9. src/lib/trash.ts (BARU) ================
writeNew('src/lib/trash.ts',
`/** R90: Sampah — konstanta & helper murni (diuji tests/r90-sampah.test.ts).
 *  Retensi 30 hari, selaras pembersih cron harian di worker/src/index.ts. */
export const TRASH_RETAIN_DAYS = 30;
export const TRASH_RETAIN_MS = TRASH_RETAIN_DAYS * 86_400_000;

/** Sisa hari item sampah sebelum dibersihkan otomatis (0 = malam ini juga). */
export function trashDaysLeft(archivedAt: number, nowMs: number = Date.now()): number {
  if (!Number.isFinite(archivedAt) || archivedAt <= 0) return TRASH_RETAIN_DAYS;
  return Math.max(0, Math.min(TRASH_RETAIN_DAYS, Math.ceil((archivedAt + TRASH_RETAIN_MS - nowMs) / 86_400_000)));
}

/** Label ringkas untuk daftar sampah. */
export function trashSisaLabel(archivedAt: number, nowMs: number = Date.now()): string {
  const d = trashDaysLeft(archivedAt, nowMs);
  if (d <= 0) return 'dibersihkan malam ini';
  if (d === 1) return 'sisa 1 hari';
  return 'sisa ' + d + ' hari';
}
`);

// ================ 10. src/lib/xlsx.ts (BARU) ================
writeNew('src/lib/xlsx.ts',
`/** R90: pembangun XLSX minimal (SpreadsheetML) untuk laporan admin —
 *  TANPA dependensi baru. Wadah .xlsx = paket ZIP + XML, dirakit memakai
 *  buildZip yang sudah ada (mode store — Excel/LibreOffice menerima).
 *  String memakai inlineStr (tanpa sharedStrings supaya paket sekecil
 *  mungkin). Semua sel di-escape; angka ditulis sebagai <v>. */
import { buildZip, type ZipEntry } from './zip';

/** Escape teks untuk XML + buang karakter kontrol yang tidak sah di XML 1.0. */
export function xmlEscape(s: string): string {
  return String(s ?? '')
    .replace(/[\\u0000-\\u0008\\u000B\\u000C\\u000E-\\u001F\\uFFFE\\uFFFF]/g, '')
    .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;').replace(/'/g, '&apos;');
}

/** Nomor kolom (0-base) -> referensi kolom Excel: 0=A, 25=Z, 26=AA, 52=BA. */
export function colRef(n: number): string {
  if (n < 0) return 'A';
  let s = ''; let x = n;
  for (;;) { s = String.fromCharCode(65 + (x % 26)) + s; x = Math.floor(x / 26) - 1; if (x < 0) return s; }
}

/** Nama sheet yang sah: tanpa []:*?/\\\\ , maks 31 karakter. */
export function safeSheetName(name: string): string {
  const s = String(name ?? '').replace(/[\\[\\]:*?/\\\\]/g, ' ').replace(/\\s+/g, ' ').trim().slice(0, 31);
  return s || 'Laporan';
}

/** XML sheet: baris pertama = kepala. Angka jadi <v>, teks jadi inlineStr. */
export function sheetXml(rows: Array<Array<string | number>>): string {
  const body = rows.map((row, ri) => {
    const cells = row.map((v, ci) => {
      const ref = colRef(ci) + (ri + 1);
      if (typeof v === 'number' && Number.isFinite(v)) return '<c r="' + ref + '"><v>' + v + '</v></c>';
      const s = String(v ?? '');
      if (s === '') return '';
      return '<c r="' + ref + '" t="inlineStr"><is><t xml:space="preserve">' + xmlEscape(s) + '</t></is></c>';
    }).join('');
    return '<row r="' + (ri + 1) + '">' + cells + '</row>';
  }).join('');
  return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\\n<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>' + body + '</sheetData></worksheet>';
}

/** Rakit berkas .xlsx dari baris tabel (baris pertama = kepala kolom). */
export async function buildXlsx(rows: Array<Array<string | number>>, sheetName = 'Laporan'): Promise<Blob> {
  const xml = (s: string) => new Blob([s], { type: 'application/xml' });
  const entries: ZipEntry[] = [
    { name: '[Content_Types].xml', data: xml('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\\n<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/></Types>') },
    { name: '_rels/.rels', data: xml('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\\n<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>') },
    { name: 'xl/workbook.xml', data: xml('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\\n<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="' + xmlEscape(safeSheetName(sheetName)) + '" sheetId="1" r:id="rId1"/></sheets></workbook>') },
    { name: 'xl/_rels/workbook.xml.rels', data: xml('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\\n<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/></Relationships>') },
    { name: 'xl/worksheets/sheet1.xml', data: xml(sheetXml(rows)) },
  ];
  return buildZip(entries);
}

const stamp = () => new Date().toISOString().slice(0, 16).replace(/[:T]/g, '-'); // 2026-11-21-14-05

/** Nama berkas unduhan, cth: fcam-workspace-2026-11-21-14-05.xlsx */
export const xlsxFilename = (prefix: string) => prefix + '-' + stamp() + '.xlsx';

/** Unduh berkas XLSX di browser (tombol Ekspor Excel di admin). */
export async function downloadXlsx(filename: string, rows: Array<Array<string | number>>, sheetName?: string): Promise<void> {
  const blob = await buildXlsx(rows, sheetName);
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url; a.download = filename; a.click();
  setTimeout(() => URL.revokeObjectURL(url), 5000);
}
`);

// ================ 11. src/lib/api.ts ================
{
  const rel = 'src/lib/api.ts';
  let s = read(rel);
  const bak = backup(rel);

  // (11a) tipe item sampah
  s = once(s,
`export class ApiError extends Error {
  constructor(public status: number, public code: string, message: string, public data?: any) { super(message); }
}`,
`export class ApiError extends Error {
  constructor(public status: number, public code: string, message: string, public data?: any) { super(message); }
}

/** R90: item sampah — hasil GET /api/photos?archived=1. */
export interface TrashPhoto { id: string; kind: string; filename: string; childName: string; className: string; activityName: string; capturedAt: number; archivedAt: number; mime: string; size: number }`,
    'TrashPhoto type');

  // (11b) metode sampah (deletePhoto kini soft delete di server)
  s = once(s,
    "  deletePhoto: (id: string) => call('DELETE', `/api/photos/${id}`),",
    "  deletePhoto: (id: string) => call('DELETE', `/api/photos/${id}`), // R90: server kini memasukkan ke Sampah (soft delete) — bukan hilang permanen\n" +
    "  trashList: () => call<{ photos: TrashPhoto[] }>('GET', '/api/photos?archived=1&limit=200'), // R90: isi Sampah\n" +
    "  restorePhoto: (id: string) => call('POST', `/api/photos/${id}/restore`, {}), // R90: pulihkan dari Sampah\n" +
    "  purgePhoto: (id: string) => call('DELETE', `/api/photos/${id}?purge=1`), // R90: hapus permanen dari Sampah\n" +
    "  emptyTrash: () => call<{ ok: true; purged: number; freedBytes: number }>('POST', '/api/trash/purge', {}), // R90: kosongkan Sampah",
    'api metode sampah');

  write(rel, s);
  log('  api.ts: terpatch (' + bak + ')');
}

// ================ 12. src/lib/csv.ts ================
{
  const rel = 'src/lib/csv.ts';
  let s = read(rel);
  const bak = backup(rel);

  // (12a) tipe + kolom "Di Sampah"
  s = once(s,
    "  photoCount: number; starredCount: number;",
    "  photoCount: number; starredCount: number; trashCount?: number; // R90: isi sampah (opsional — data lama)",
    'CsvWsRow + trashCount');
  s = once(s,
    "/** Laporan workspace: kode;nama;status;foto;favorit;terpakai MB;direservasi MB;kuota GB;persen;kompresi;profil;dibuat. */",
    "/** Laporan workspace: kode;nama;status;foto;favorit;di sampah;terpakai MB;direservasi MB;kuota GB;persen;kompresi;profil;dibuat. */",
    'csv doc komentar');
  s = once(s,
    "  const head = ['Kode', 'Nama', 'Status', 'Foto', 'Favorit', 'Terpakai (MB)', 'Direservasi (MB)', 'Kuota (GB)', 'Terpakai (%)', 'Kompresi media', 'Profil video', 'Dibuat'];",
    "  const head = ['Kode', 'Nama', 'Status', 'Foto', 'Favorit', 'Di Sampah', 'Terpakai (MB)', 'Direservasi (MB)', 'Kuota (GB)', 'Terpakai (%)', 'Kompresi media', 'Profil video', 'Dibuat']; // R90: + Di Sampah",
    'csv head');
  s = once(s,
    "      w.starredCount,\n      MB(w.usedBytes),",
    "      w.starredCount,\n      w.trashCount ?? 0, // R90: isi sampah\n      MB(w.usedBytes),",
    'csv row + sampah');

  write(rel, s);
  log('  csv.ts: terpatch (' + bak + ')');
}

// ================ 13. src/admin/AdminApp.tsx ================
{
  const rel = 'src/admin/AdminApp.tsx';
  let s = read(rel);
  const bak = backup(rel);

  // (13a) label audit peristiwa sampah
  s = once(s,
    "photo_delete: 'Hapus foto',",
    "photo_delete: 'Hapus foto', photo_trash: 'Masukkan ke sampah', photo_restore: 'Pulihkan dari sampah', photo_purge: 'Hapus permanen', trash_purge: 'Kosongkan sampah', // R90",
    'AUDIT_LABEL sampah');

  // (13b) tipe Ws + Dash
  s = once(s,
    "  quotaBytes: number; usedBytes: number; reservedBytes: number; photoCount: number; starredCount: number; createdAt: number; // R51: + starredCount utk dasbor/CSV",
    "  quotaBytes: number; usedBytes: number; reservedBytes: number; photoCount: number; starredCount: number; trashCount?: number; createdAt: number; // R51: + starredCount utk dasbor/CSV; R90: + trashCount (isi sampah)",
    'Ws + trashCount');
  s = once(s,
    "interface Dash { workspaces: { total: number; active: number; locked: number }; storage: { quotaBytes: number; usedBytes: number; reservedBytes: number }; photos: { total: number; starred: number }; devices24h: number; logins24h: { total: number; failed: number } } // R51 #2: dasbor lembaga",
    "interface Dash { workspaces: { total: number; active: number; locked: number }; storage: { quotaBytes: number; usedBytes: number; reservedBytes: number }; photos: { total: number; starred: number }; trash?: { total: number; bytes: number }; devices24h: number; logins24h: { total: number; failed: number } } // R51 #2: dasbor lembaga; R90: + trash",
    'Dash + trash');

  // (13c) import xlsx
  s = once(s,
    "import { workspaceCsvRows, loginCsvRows, downloadCsv, csvFilename, type CsvLoginRow } from '../lib/csv';",
    "import { workspaceCsvRows, loginCsvRows, downloadCsv, csvFilename, type CsvLoginRow } from '../lib/csv';\nimport { downloadXlsx, xlsxFilename } from '../lib/xlsx'; // R90: ekspor laporan XLSX asli",
    'import xlsx');

  // (13d) state xlsxBusy
  s = once(s,
    "  const [dash, setDash] = useState<Dash | null>(null);",
    "  const [dash, setDash] = useState<Dash | null>(null);\n  const [xlsxBusy, setXlsxBusy] = useState(false); // R90: tombol Ekspor Excel sedang berjalan",
    'state xlsxBusy');

  // (13e) header: total sampah
  s = once(s,
    "          <b style={{ flex: 1 }}>Workspace ({wss.length}) — {totalPhotos} foto — {formatBytes(totalUsed)} terpakai</b>",
    "          <b style={{ flex: 1 }}>Workspace ({wss.length}) — {totalPhotos} foto — {formatBytes(totalUsed)} terpakai{wss.some((w) => (w.trashCount ?? 0) > 0) ? ' — ' + wss.reduce((s, w) => s + (w.trashCount ?? 0), 0) + ' di sampah' : ''}</b>",
    'header total sampah');

  // (13f) tombol Ekspor Excel di samping CSV
  s = once(s,
    "          <button className=\"btn\" disabled={wss.length === 0} onClick={() => downloadCsv(csvFilename('fcam-workspace'), workspaceCsvRows(wss))}>Ekspor CSV</button>",
    "          <button className=\"btn\" disabled={wss.length === 0} onClick={() => downloadCsv(csvFilename('fcam-workspace'), workspaceCsvRows(wss))}>Ekspor CSV</button>\n          {/* R90: ekspor XLSX asli — dirakit di browser via buildZip (tanpa dependensi baru). */}\n          <button className=\"btn\" disabled={wss.length === 0 || xlsxBusy} onClick={() => { setXlsxBusy(true); downloadXlsx(xlsxFilename('fcam-workspace'), workspaceCsvRows(wss), 'Laporan Workspace').finally(() => setXlsxBusy(false)); }}>{xlsxBusy ? 'Menyiapkan Excel…' : 'Ekspor Excel'}</button>",
    'tombol Ekspor Excel');

  // (13g) sel tabel: jumlah sampah
  s = once(s,
    "                      <td className=\"num\">{w.photoCount}<br /><span className=\"dim\" title=\"Foto favorit (bintang)\">★ {w.starredCount}</span></td>",
    "                      <td className=\"num\">{w.photoCount}<br /><span className=\"dim\" title=\"Foto favorit (bintang)\">★ {w.starredCount}</span>{(w.trashCount ?? 0) > 0 && <><br /><span className=\"dim\" title=\"Item di Sampah — dibersihkan otomatis setelah 30 hari\">Sampah {w.trashCount}</span></>}</td>",
    'sel tabel sampah');

  // (13h) kartu dasbor: sampah
  s = once(s,
    "              <span className=\"stat-l\">Foto tersimpan · {dash.photos.starred.toLocaleString('id-ID')} favorit</span>",
    "              <span className=\"stat-l\">Foto tersimpan · {dash.photos.starred.toLocaleString('id-ID')} favorit{dash.trash && dash.trash.total > 0 ? ' · ' + dash.trash.total.toLocaleString('id-ID') + ' di sampah' : ''}</span>",
    'kartu dasbor sampah');

  write(rel, s);
  log('  AdminApp.tsx: terpatch (' + bak + ')');
}

// ================ 14. src/screens/GalleryScreen.tsx ================
{
  const rel = 'src/screens/GalleryScreen.tsx';
  let s = read(rel);
  const bak = backup(rel);

  // (14a) ikon RotateCcw + fetchThumb + TrashPhoto + trash helper + kick
  s = once(s,
    "RefreshCw, Rows3,",
    "RefreshCw, RotateCcw, Rows3,",
    'ikon RotateCcw');
  s = once(s,
    "import { api } from '../lib/api';",
    "import { api, fetchThumb, type TrashPhoto } from '../lib/api'; // R90: + fetchThumb (thumbnail item sampah dari server) + tipe item sampah\nimport { trashSisaLabel } from '../lib/trash'; // R90: label sisa hari item sampah\nimport { kick } from '../lib/sync'; // R90: tarik feed segera setelah pulihkan",
    'import sampah');

  // (14b) komponen TrashThumb (thumbnail dari SERVER — item sampah tidak ada di IDB lokal)
  s = once(s,
    "/** R50: gambar mini untuk modal tinjau kembar (pola Cell: ensureThumb + objectURL). */",
    "/** R90: gambar mini item sampah — dari SERVER (foto sudah tidak ada di IDB lokal). */\n" +
    "function TrashThumb({ id, kind }: { id: string; kind: string }) {\n" +
    "  const [t, setT] = useState<Blob | null>(null);\n" +
    "  useEffect(() => { let ok = true; fetchThumb(id).then((b) => { if (ok) setT(b); }); return () => { ok = false; }; }, [id]);\n" +
    "  const url = useObjectUrl(t);\n" +
    "  return url\n" +
    "    ? <img src={url} alt=\"\" style={{ width: 44, height: 44, objectFit: 'cover', borderRadius: 8, flex: 'none' }} />\n" +
    "    : <span aria-hidden=\"true\" style={{ width: 44, height: 44, display: 'inline-flex', alignItems: 'center', justifyContent: 'center', flex: 'none', background: 'rgba(128,128,128,.18)', borderRadius: 8 }}>{kind === 'video' ? '▶' : '·'}</span>;\n" +
    "}\n\n" +
    "/** R50: gambar mini untuk modal tinjau kembar (pola Cell: ensureThumb + objectURL). */",
    'komponen TrashThumb');

  // (14c) state + aksi sampah
  s = once(s,
    "  const [showDensity, setShowDensity] = useState(false);",
`  const [showDensity, setShowDensity] = useState(false);
  // R90: Sampah — daftar item terhapus di server; pulihkan / hapus permanen / kosongkan.
  const [trashOpen, setTrashOpen] = useState(false);
  const [trash, setTrash] = useState<TrashPhoto[] | null>(null);
  const [trashBusy, setTrashBusy] = useState(false);
  const [trashErr, setTrashErr] = useState('');
  useEffect(() => {
    if (!trashOpen) return;
    let alive = true;
    setTrash(null); setTrashErr('');
    api.trashList().then((r) => { if (alive) setTrash(r.photos); })
      .catch((e: any) => { if (alive) setTrashErr(e?.message ?? 'Tidak bisa memuat sampah.'); });
    return () => { alive = false; };
  }, [trashOpen]);
  const doRestore = async (id: string) => {
    setTrashBusy(true); setTrashErr('');
    try {
      await api.restorePhoto(id);
      setTrash((t) => (t ? t.filter((x) => x.id !== id) : t));
      kick(); // tarik feed segera — foto muncul lagi di galeri perangkat ini
      toast('Item dipulihkan ke galeri.', 'ok');
    } catch (e: any) { setTrashErr(e?.message ?? 'Gagal memulihkan item.'); } finally { setTrashBusy(false); }
  };
  const doPurge = async (it: TrashPhoto) => {
    if (!(await appConfirm('Hapus permanen "' + it.filename + '"? Tindakan ini tidak dapat dibatalkan.', { title: 'Hapus permanen', danger: true, okLabel: 'Hapus permanen' }))) return;
    setTrashBusy(true); setTrashErr('');
    try { await api.purgePhoto(it.id); setTrash((t) => (t ? t.filter((x) => x.id !== it.id) : t)); toast('Item dihapus permanen.', 'ok'); }
    catch (e: any) { setTrashErr(e?.message ?? 'Gagal menghapus permanen.'); } finally { setTrashBusy(false); }
  };
  const doEmpty = async () => {
    if (!(await appConfirm('Kosongkan seluruh sampah? Semua item dihapus permanen dan tidak dapat dibatalkan.', { title: 'Kosongkan sampah', danger: true, okLabel: 'Kosongkan' }))) return;
    setTrashBusy(true); setTrashErr('');
    try { const r = await api.emptyTrash(); setTrash([]); toast('Sampah dikosongkan — ' + (r.purged ?? 0) + ' item dihapus permanen.', 'ok'); }
    catch (e: any) { setTrashErr(e?.message ?? 'Gagal mengosongkan sampah.'); } finally { setTrashBusy(false); }
  };`,
    'state + aksi sampah');

  // (14d) tombol Sampah di bilah alat (di samping Folder)
  s = once(s,
    "        <button className={`btn ${gmode === 'folder' ? 'primary' : ''}`} onClick={() => { setGmode(gmode === 'folder' ? 'galeri' : 'folder'); setCurFolder(''); }} aria-pressed={gmode === 'folder'} title=\"Mode folder — telusuri & tata folder\" aria-label=\"Folder\"><Folder size={16} /></button>",
    "        <button className={`btn ${gmode === 'folder' ? 'primary' : ''}`} onClick={() => { setGmode(gmode === 'folder' ? 'galeri' : 'folder'); setCurFolder(''); }} aria-pressed={gmode === 'folder'} title=\"Mode folder — telusuri & tata folder\" aria-label=\"Folder\"><Folder size={16} /></button>\n        {/* R90: Sampah — item terhapus tersimpan 30 hari sebelum dibersihkan otomatis. */}\n        <button className=\"btn\" onClick={() => setTrashOpen(true)} title=\"Sampah — item terhapus tersimpan 30 hari, bisa dipulihkan\" aria-label=\"Sampah\"><Trash2 size={16} /></button>",
    'tombol Sampah');

  // (14e) modal Sampah (sebelum blok mode folder)
  s = once(s,
    "      {gmode === 'folder' && (\n        <div className=\"fbrowse\">",
`      {trashOpen && (
        <div className="modal" onClick={() => { if (!trashBusy) setTrashOpen(false); }}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b><Trash2 size={16} /> Sampah<InfoDot title="Sampah" text={'Item yang dihapus dari galeri disimpan di sini selama 30 hari, lalu dibersihkan otomatis setiap malam. Pulihkan = kembali ke galeri di semua perangkat. Hapus permanen dan Kosongkan sampah tidak dapat dibatalkan.'} /></b>
            {trashErr && <p className="err-text" role="alert">{trashErr}</p>}
            {trash === null ? <p className="hint">Memuat sampah…</p> : trash.length === 0 ? (
              <p className="empty">Sampah kosong — item yang dihapus akan muncul di sini selama 30 hari.</p>
            ) : (
              <>
                <p className="hint">{trash.length} item di sampah · dibersihkan otomatis setelah 30 hari</p>
                <div style={{ maxHeight: '46vh', overflowY: 'auto', margin: '6px 0' }}>
                  {trash.map((it) => (
                    <div key={it.id} className="frow" style={{ alignItems: 'center', gap: 8 }}>
                      <TrashThumb id={it.id} kind={it.kind} />
                      <span style={{ flex: 1, minWidth: 0, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }} title={it.filename + ' — ' + (it.childName || '—') + (it.className ? ' · ' + it.className : '')}>
                        <b>{it.filename}</b><br />
                        <span className="dim">{it.childName || '—'}{it.className ? ' · ' + it.className : ''} · {formatBytes(it.size)} · {trashSisaLabel(it.archivedAt)}</span>
                      </span>
                      <button className="icon-btn frow-act" disabled={trashBusy} onClick={() => void doRestore(it.id)} aria-label={'Pulihkan ' + it.filename} title="Pulihkan ke galeri (semua perangkat)"><RotateCcw size={15} /></button>
                      <button className="icon-btn frow-act" disabled={trashBusy} onClick={() => void doPurge(it)} aria-label={'Hapus permanen ' + it.filename} title="Hapus permanen — tidak dapat dibatalkan"><Trash2 size={15} /></button>
                    </div>
                  ))}
                </div>
                <div className="row" style={{ marginTop: 8 }}>
                  <button className="btn danger" disabled={trashBusy} onClick={() => void doEmpty()}><Trash2 size={16} />Kosongkan sampah ({trash.length})</button>
                  <button className="btn" disabled={trashBusy} onClick={() => setTrashOpen(false)}>Tutup</button>
                </div>
              </>
            )}
          </div>
        </div>
      )}
      {gmode === 'folder' && (
        <div className="fbrowse">`,
    'modal Sampah');

  // (14f) teks konfirmasi hapus: sebutkan Sampah
  s = once(s,
    "            const msg = p.state === 'synced' ? 'Hapus item ini dari perangkat DAN dari cloud? Tindakan ini tidak dapat dibatalkan.' : 'Hapus item ini dari perangkat? Tindakan ini tidak dapat dibatalkan.';",
    "            // R90: hapus kini = masuk Sampah (bisa dipulihkan 30 hari).\n            const msg = p.state === 'synced' ? 'Hapus item ini dari galeri & semua perangkat? Item masuk Sampah dan bisa dipulihkan selama 30 hari (tombol Sampah di bilah alat galeri).' : 'Hapus item ini dari perangkat? Tindakan ini tidak dapat dibatalkan.';",
    'teks konfirmasi hapus');

  write(rel, s);
  log('  GalleryScreen.tsx: terpatch (' + bak + ')');
}

// ================ 15. src/lib/settings.ts ================
{
  const rel = 'src/lib/settings.ts';
  let s = read(rel);
  const bak = backup(rel);
  s = once(s,
    "export const APP_VERSION = '2.86'; // R89:",
    "export const APP_VERSION = '2.87'; // R90: SAMPAH — foto terhapus tidak langsung hilang: masuk Sampah 30 hari (dibersihkan otomatis cron harian, maks 200 item/malam), bisa dipulihkan; hapus permanen per-item + kosongkan sampah; perangkat lain diberi tahu lewat feed photo_changes (archived=1 dibaca sebagai deleted); PATCH ditolak 409 utk item sampah; album publik & kandidat staf menyembunyikan item sampah; dasbor admin + kolom \"Di Sampah\"; ekspor laporan admin kini juga XLSX asli (dirakit via buildZip — tanpa dependensi baru). // R89:",
    'versi 2.87');
  write(rel, s);
  log('  settings.ts: 2.86 -> 2.87 (' + bak + ')');
}

// ================ 16. package.json ================
{
  const rel = 'package.json';
  let s = read(rel);
  const bak = backup(rel);
  s = once(s,
    '"version": "2.86.0",',
    '"version": "2.87.0",',
    'package 2.87.0');
  write(rel, s);
  log('  package.json: 2.86.0 -> 2.87.0 (' + bak + ')');
}

// ================ 17. tests/r90-sampah.test.ts (BARU) ================
writeNew('tests/r90-sampah.test.ts',
`import { describe, expect, it } from 'vitest';
import { TRASH_RETAIN_DAYS, trashDaysLeft, trashSisaLabel } from '../src/lib/trash';
import { buildXlsx, colRef, safeSheetName, sheetXml, xmlEscape } from '../src/lib/xlsx';
import { workspaceCsvRows } from '../src/lib/csv';

const DAY = 86_400_000;

describe('R90 sampah — helper murni', () => {
  it('retensi 30 hari (selaras cron worker)', () => {
    expect(TRASH_RETAIN_DAYS).toBe(30);
  });
  it('baru masuk sampah → sisa 30 hari', () => {
    const now = Date.now();
    expect(trashDaysLeft(now, now)).toBe(30);
  });
  it('29 hari lalu → sisa 1 hari', () => {
    const now = Date.now();
    expect(trashDaysLeft(now - 29 * DAY, now)).toBe(1);
  });
  it('lewat 30 hari → 0 (dibatasi, tidak negatif)', () => {
    const now = Date.now();
    expect(trashDaysLeft(now - 40 * DAY, now)).toBe(0);
  });
  it('waktu tidak valid → dianggap baru (30 hari)', () => {
    expect(trashDaysLeft(0)).toBe(30);
  });
  it('label sisa hari', () => {
    const now = Date.now();
    expect(trashSisaLabel(now, now)).toBe('sisa 30 hari');
    expect(trashSisaLabel(now - 29 * DAY, now)).toBe('sisa 1 hari');
    expect(trashSisaLabel(now - 40 * DAY, now)).toBe('dibersihkan malam ini');
  });
});

describe('R90 xlsx — builder murni', () => {
  it('colRef: 0=A … 25=Z, 26=AA, 27=AB, 52=BA', () => {
    expect(colRef(0)).toBe('A');
    expect(colRef(1)).toBe('B');
    expect(colRef(25)).toBe('Z');
    expect(colRef(26)).toBe('AA');
    expect(colRef(27)).toBe('AB');
    expect(colRef(52)).toBe('BA');
  });
  it('xmlEscape karakter khusus + buang kontrol tak sah', () => {
    expect(xmlEscape('a<b>&"c"\\'')).toBe('a&lt;b&gt;&amp;&quot;c&quot;&apos;');
    expect(xmlEscape('x\\u0000y\\u0008z')).toBe('xyz');
  });
  it('safeSheetName: buang []:*?/\\\\ dan batas 31 karakter', () => {
    expect(safeSheetName('Laporan [2026]: *terbaru*?')).toBe('Laporan 2026 terbaru');
    expect(safeSheetName('')).toBe('Laporan');
    expect(safeSheetName('x'.repeat(40)).length).toBe(31);
  });
  it('sheetXml: teks inlineStr, angka <v>, referensi sel benar', () => {
    const x = sheetXml([['Nama', 'Jumlah'], ['Budi', 42], ['', 0]]);
    expect(x).toContain('<c r="A1" t="inlineStr"><is><t xml:space="preserve">Nama</t></is></c>');
    expect(x).toContain('<c r="B2"><v>42</v></c>');
    expect(x).toContain('<c r="B3"><v>0</v></c>');
    expect(x).toContain('<row r="3">');
    expect(x).not.toContain('undefined');
  });
  it('sheetXml: sel kosong dilewati', () => {
    expect(sheetXml([['', 'b']])).not.toContain('r="A1"');
  });
  it('buildXlsx: zip valid (magic PK + semua bagian paket + nama sheet)', async () => {
    const blob = await buildXlsx([['A', 'B'], ['x', 1]], 'Uji');
    const buf = new Uint8Array(await blob.arrayBuffer());
    expect(buf[0]).toBe(0x50); // P
    expect(buf[1]).toBe(0x4b); // K
    const text = new TextDecoder('latin1').decode(buf);
    for (const part of ['[Content_Types].xml', '_rels/.rels', 'xl/workbook.xml', 'xl/_rels/workbook.xml.rels', 'xl/worksheets/sheet1.xml']) {
      expect(text).toContain(part);
    }
    expect(text).toContain('sheet name="Uji"');
  });
});

describe('R90 csv — kolom Di Sampah', () => {
  it('kepala memuat kolom Di Sampah setelah Favorit', () => {
    const rows = workspaceCsvRows([{ code: '12345678', name: 'TK Amal', status: 'active', photoCount: 10, starredCount: 2, trashCount: 3, usedBytes: 5_000_000, reservedBytes: 0, quotaBytes: 1_000_000_000, compression: 'medium', videoProfile: 'a', createdAt: 0 }]);
    expect(rows[0][4]).toBe('Favorit');
    expect(rows[0][5]).toBe('Di Sampah');
    expect(rows[1][4]).toBe(2);
    expect(rows[1][5]).toBe(3);
  });
  it('trashCount kosong → 0 (data lama tetap aman)', () => {
    const rows = workspaceCsvRows([{ code: '12345678', name: 'TK Amal', status: 'active', photoCount: 10, starredCount: 2, usedBytes: 0, reservedBytes: 0, quotaBytes: 1_000_000_000, compression: 'medium', videoProfile: 'a', createdAt: 0 }]);
    expect(rows[1][5]).toBe(0);
  });
});
`);

log('R90 PATCHER SELESAI — semua berkas terpasang.');
R90_PATCH_EOF

node scripts/r90/r90_patch.mjs "$BASIS"
PRC=$?
if [ "$PRC" -ne 0 ]; then echo "  PATCHER GAGAL — tidak ada yang dideploy"; exit 1; fi
echo "  PATCHER OK"
echo

echo "== [4] migrasi D1 — kolom sampah (SEBELUM deploy; idempoten) =="
if npx wrangler d1 execute sekolah-lens-v2 --remote --command "SELECT archived, archived_at FROM photos LIMIT 1" >/tmp/r90-d1-pre.txt 2>&1; then
  echo "  kolom archived/archived_at SUDAH ada di produksi — migrasi dilewati"
else
  echo "  kolom belum ada -> terapkan 0020_photo_trash.sql"
  npx wrangler d1 execute sekolah-lens-v2 --remote --file=worker/migrations/0020_photo_trash.sql 2>&1 | tee /tmp/r90-d1-mig.log
  MRC=${PIPESTATUS[0]}
  if [ "$MRC" -ne 0 ]; then
    echo "  MIGRASI D1 GAGAL — blok BERHENTI (produksi tetap 2.86 yang sehat; periksa /tmp/r90-d1-mig.log)"
    exit 1
  fi
fi
if npx wrangler d1 execute sekolah-lens-v2 --remote --command "SELECT COUNT(*) AS n FROM photos WHERE archived=1" >/tmp/r90-d1-post.txt 2>&1; then
  SAMPAH=$(grep -oE '^\|[[:space:]]*[0-9]+[[:space:]]*\|' /tmp/r90-d1-post.txt | head -1 | tr -d '| ')
  echo "  kolom sampah LIVE di produksi · isi sampah saat ini: ${SAMPAH:-0} item"
else
  echo "  VERIFIKASI D1 GAGAL — kolom sampah belum terpasang; blok BERHENTI (produksi tetap 2.86)"
  cat /tmp/r90-d1-post.txt | tail -5
  exit 1
fi
echo

echo "== [5] uji (npx vitest run) =="
npx vitest run 2>&1 | tee /tmp/r90-test.log
TRC=${PIPESTATUS[0]}
if [ "$TRC" -ne 0 ]; then
  echo "  UJI GAGAL — DEPLOY DITOLAK"
  echo "  (pulihkan dasar: salin balik scripts/patch-backups/*.r90 ke jalur aslinya)"
  exit 1
fi
SUM=$(grep -oE 'Tests[[:space:]]+[0-9]+ passed \([0-9]+\)' /tmp/r90-test.log | head -1)
FSUM=$(grep -oE 'Test Files[[:space:]]+[0-9]+ passed \([0-9]+\)' /tmp/r90-test.log | head -1)
echo "  UJI OK · $FSUM · $SUM"
echo

echo "== [6] build (npm run build) =="
npm run build 2>&1 | tee /tmp/r90-build.log
BRC=${PIPESTATUS[0]}
if [ "$BRC" -ne 0 ] || ! grep -q "built in" /tmp/r90-build.log; then
  echo "  BUILD GAGAL — DEPLOY DITOLAK"; exit 1
fi
echo "  BUILD OK"
echo

echo "== [7] deploy (wrangler deploy) =="
npx wrangler deploy 2>&1 | tee /tmp/r90-deploy.log
DRC=${PIPESTATUS[0]}
if [ "$DRC" -ne 0 ] || ! grep -q "Deployed sekolah-lens-v2" /tmp/r90-deploy.log; then
  echo "  DEPLOY GAGAL"; exit 1
fi
VID=$(grep -oE "Current Version ID: [0-9a-f-]+" /tmp/r90-deploy.log | grep -oE "[0-9a-f-]{36}")
echo "  DEPLOY OK: $VID"
echo

echo "== [8] asap produksi =="
BASE="https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev"
echo "  base: $BASE"
GAGAL=0; CATATAN=0
code=$(curl -s -o /tmp/r90-idx.html -w '%{http_code}' "$BASE/")
[ "$code" = "200" ] && echo "  [OK] GET / (halaman)" || { echo "  [GAGAL] GET / ($code)"; GAGAL=1; }
BUNDLE=$(grep -oE 'assets/main-[A-Za-z0-9_-]+\.js' /tmp/r90-idx.html | head -1)
if [ -n "$BUNDLE" ]; then
  code=$(curl -s -o /tmp/r90-main.js -w '%{http_code}' "$BASE/$BUNDLE")
  IM=$(curl -sI "$BASE/$BUNDLE" | grep -i 'cache-control' | grep -c 'immutable')
  V287=$(grep -c '2\.87' /tmp/r90-main.js)
  # R90: fitur sampah ada di chunk lazy GalleryScreen (kode layar terpisah oleh Vite)
  GAL=$(grep -oE 'GalleryScreen-[A-Za-z0-9_-]+\.js' /tmp/r90-main.js | head -1)
  GALKODE="-"; GALIM=0; SAMP=0
  if [ -n "$GAL" ]; then
    GALKODE=$(curl -s -o /tmp/r90-gal.js -w '%{http_code}' "$BASE/assets/$GAL")
    GALIM=$(curl -sI "$BASE/assets/$GAL" | grep -i 'cache-control' | grep -c 'immutable')
    SAMP=$(grep -c 'Kosongkan sampah' /tmp/r90-gal.js)
  fi
  if [ "$code" = "200" ] && [ "$IM" -ge 1 ] && [ "$V287" -ge 1 ] && [ "$GALKODE" = "200" ] && [ "$GALIM" -ge 1 ] && [ "$SAMP" -ge 1 ]; then
    echo "  [OK] GET /$BUNDLE + immutable + 2.87 · chunk $GAL 200 + immutable + UI Sampah (R90)"
  else
    echo "  [GAGAL] bundel (main=$code im=$IM 2.87=$V287 · GalleryScreen=${GAL:-tidak ketemu} $GALKODE im=$GALIM sampah=$SAMP)"; GAGAL=1
  fi
else
  echo "  [GAGAL] bundel entri tidak ditemukan di halaman"; GAGAL=1
fi
code=$(curl -s -o /tmp/r90-sw.js -w '%{http_code}' "$BASE/sw.js")
SWV=$(grep -oE "v1[0-9]+" /tmp/r90-sw.js | head -1)
{ [ "$code" = "200" ] && [ -n "$SWV" ]; } && echo "  [OK] GET /sw.js ($SWV — tak berubah, konvensi R89)" || { echo "  [GAGAL] /sw.js ($code)"; GAGAL=1; }
code=$(curl -s -o /tmp/r90-man.json -w '%{http_code}' "$BASE/api/branding/manifest")
MASK=$(grep -c 'maskable' /tmp/r90-man.json)
{ [ "$code" = "200" ] && [ "$MASK" -ge 1 ]; } && echo "  [OK] GET /api/branding/manifest (dinamis + maskable)" || { echo "  [GAGAL] manifest dinamis ($code)"; GAGAL=1; }
code=$(curl -s -o /tmp/r90-ico.png -w '%{http_code}' "$BASE/api/branding/icon")
{ [ "$code" = "200" ] && [ -s /tmp/r90-ico.png ]; } && echo "  [OK] GET /api/branding/icon (PNG)" || { echo "  [GAGAL] ikon branding ($code)"; GAGAL=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/admin")
[ "$code" = "200" ] && echo "  [OK] GET /admin" || { echo "  [GAGAL] /admin ($code)"; GAGAL=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/api/system/status")
[ "$code" = "200" ] && echo "  [OK] GET /api/system/status" || { echo "  [GAGAL] /api/system/status ($code)"; GAGAL=1; }
# R90: rute sampah hidup + tetap terkunci auth (tanpa sesi -> 401, bukan 404/500)
code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/api/photos?archived=1")
[ "$code" = "401" ] && echo "  [OK] GET /api/photos?archived=1 -> 401 (rute sampah hidup, terkunci auth)" || { echo "  [GAGAL] daftar sampah = $code (harapan 401)"; GAGAL=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' -X POST "$BASE/api/photos/00000000-0000-0000-0000-000000000000/restore")
[ "$code" = "401" ] && echo "  [OK] POST /api/photos/:id/restore -> 401" || { echo "  [GAGAL] restore = $code (harapan 401)"; GAGAL=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' -X POST "$BASE/api/trash/purge")
[ "$code" = "401" ] && echo "  [OK] POST /api/trash/purge -> 401" || { echo "  [GAGAL] kosongkan sampah = $code (harapan 401)"; GAGAL=1; }
# regresi lama (R53/R81/R86/R83)
code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/api/live/signal")
[ "$code" = "401" ] && echo "  [OK] GET /api/live/signal 401 (regresi R53)" || { echo "  [CATATAN] /api/live/signal = $code (harapan 401)"; CATATAN=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' -X POST "$BASE/api/uploads/reserve" -H 'Content-Type: application/json' -d '{}')
{ [ "$code" = "401" ] || [ "$code" = "403" ]; } && echo "  [OK] POST /api/uploads/reserve $code (regresi R81/R86)" || { echo "  [CATATAN] /api/uploads/reserve = $code (harapan 401/403)"; CATATAN=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/manifest.webmanifest")
[ "$code" = "404" ] && echo "  [OK] manifest statis tetap hilang (404)" || { echo "  [CATATAN] manifest statis = $code (harapan 404)"; CATATAN=1; }
if [ "$GAGAL" = "1" ]; then echo "  ASAP: ADA TITIK GAGAL — periksa manual!"; exit 1; fi
[ "$CATATAN" = "1" ] && echo "  ASAP: $CATATAN catatan (0 = semuanya lolos)"
echo

echo "================ RINGKASAN BLOK-R90 (salin semuanya ke chat) ================"
echo "BASIS      : $BASIS"
echo "PASANG     : D1 0020 (archived+archived_at+indeks) · data.ts (DELETE=sampah, ?purge=1 permanen, BARU restore + trash/purge, PATCH 409 photo_archived, daftar ?archived=1, hitungan sync tanpa sampah) · sync.ts (feed: archived=1 dibaca perangkat lain sebagai deleted) · folders.ts/admin.ts/photocopy.ts (filter archived=0 + trash_count utk admin) · share.ts (album publik & kandidat staf sembunyikan sampah via peta deleted->archived) · index.ts (cron: bersihkan sampah >30 hari, maks 200/malam + kuota kembali) · BARU src/lib/trash.ts + src/lib/xlsx.ts (XLSX via buildZip, tanpa dependensi) · api.ts (+trashList/restorePhoto/purgePhoto/emptyTrash) · csv.ts (+kolom Di Sampah) · AdminApp.tsx (dasbor + Ekspor Excel + label audit sampah) · GalleryScreen.tsx (tombol+modal Sampah: pulihkan/hapus permanen/kosongkan; teks konfirmasi hapus baru) · settings 2.86->2.87 · package 2.86.0->2.87.0 · tests/r90-sampah.test.ts BARU (14 uji)"
echo "PERBAIKAN  : Salah hapus foto/video tidak lagi hilang permanen — masuk Sampah 30 hari (berkas & kuota utuh), bisa dipulihkan dari galeri (muncul lagi di semua perangkat), dibersihkan otomatis cron harian; hapus permanen per-item + kosongkan sampah tersedia; item sampah disembunyikan dari galeri/daftar/album publik dan tidak bisa disalin/disunting; admin melihat jumlah sampah + laporan XLSX asli."
echo "UJI        : $FSUM | $SUM"
echo "BUILD      : OK"
echo "DEPLOY     : $VID"
echo "BUNDLE     : $BUNDLE (versi 2.87)"
echo "D1         : kolom sampah LIVE (0020) · isi sampah saat cutover: ${SAMPAH:-0} item"
echo "ASAP       : inti OK$( [ "$CATATAN" = "1" ] && echo " · $CATATAN catatan" )"
echo "CATATAN LLM-PCMED: R90 menyentuh WORKER (rute sampah + cron) + D1 (0020, diterapkan SEBELUM deploy) + web (galeri/admin). Klien 2.86 LAMA tetap kompatibel penuh (hapus = masuk sampah; feed sync dibaca benar). SW tetap v18 (aset baru diambil app-shell refresh R70). APK tidak perlu dibangun ulang (tidak ada perubahan jalur native)."
echo "  Cadangan rollback: scripts/patch-backups/*.r90 (ranta .r89/.r88 tetap)."
echo "LOG        : /tmp/r90-test.log · /tmp/r90-build.log · /tmp/r90-deploy.log · /tmp/r90-d1-*.log"
echo "============================================================================"
