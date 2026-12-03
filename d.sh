#!/usr/bin/env bash
# ============================================================================
# R20 — SUARA & AUDIO — BLOK 5a KLIEN (2 berkas ganti: photos.ts + ReviewScreen)
# ============================================================================
# Pra-syarat (sudah terpenuhi di VPS):
#   - BLOK 4 (c.sh) SUKSES — 7 berkas R20 klien terpasang terverifikasi hash
#   - Migrasi D1 0008 + patcher worker v2 OK (sisi server R20 selesai)
# Isi     : photos.ts R20 (saveDraft/impor audio, ensureThumb hanya foto,
#           extFor audio) + ReviewScreen.tsx R20 (pemutar audio, judul
#           "Beri nama audio", buang -> kembali galeri).
# Cara pakai : cd /opt/fcam-rebuilt && bash d.sh
# Sifat      : gerbang jujur + idempoten (boleh diulang; berkas yang sudah
#              R20 dilewati; cadangan pertama .r20klien dipertahankan).
# Laporan    : scripts/r20/r20-blok5a-report.txt — kirim isinya ke saya.
# ============================================================================
set -uo pipefail

TS="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
REPORT="scripts/r20/r20-blok5a-report.txt"

mkdir -p scripts/r20 2>/dev/null
: > "$REPORT" 2>/dev/null || { echo "BERHENTI: tidak bisa menulis $REPORT"; exit 1; }

LOG() { printf '%s\n' "$*" | tee -a "$REPORT"; }
DIE() {
  LOG ""
  LOG "BERHENTI: $*"
  LOG ""
  LOG "VERDICT: GAGAL — blok ini tidak menerapkan perubahan apa pun."
  LOG "Kirim isi laporan ini ($REPORT) ke saya untuk penyesuaian."
  exit 1
}

LOG "========================================================================"
LOG "R20 - SUARA & AUDIO - BLOK 5a KLIEN ($TS)"
LOG "Akar proyek : $(pwd)"
LOG "========================================================================"

# ---- Hash R20 BLOK 4 (gerbang 1) -------------------------------------------
H20_FILENAME="70e2a41b1c4c3334a4d762c22b6f0371988646d1cd693a0959fea5358aec462e"
H20_TYPES="16c810eed0ab78384b0e6f34b2671ff5a08707bb2d4b416162081c3cff30f5f3"
H20_SETTINGS="956cf641b206c86ccc863ebb26b70fde3d1815ea77913b38c24a88b701542111"
H20_API="8bc69dad9955ac75a1d2e46c78bea3c15635313874815bbcdd9defe078f2040a"
H20_ALBUMS="7ed1dec7932a84de8d51ce5941fa94ac51302a25ab1f4aaf9643b0a6b34f81d8"
H20_AUDIOSTUDIO="3cb262dcdf7ccab5c6c22e39f6eecc20a48d4d62b8412a85013f68b0709985f4"
H20_RECORDER="32846a8cc2790a3eee0fb06b6c0b34a32f4ed6a40dd319fbf9266766e2323ea9"
# ---- Hash basis R19 (r19check) & R20 (rilis 20) — berkas BLOK 5a/5b --------
H19_PHOTOS="b944b351b9b11b28a6148fd531b41d00429624d7989c3d40b0d48ee5e92980bf"
H20_PHOTOS="68a7e3f3fed3a7a05f69c2683ea34c36418880c8119423a1681aad5b4ecd87e3"
H19_REVIEW="4702cc1734ab7f8afd7bca881fb150a9f5da8d5e67a9c4382f7f41bbac552dbf"
H20_REVIEW="052a61c14c4e8d3444add6e90d6ac42bc43285c2167c0f89cc716e8ef0bfae08"
H19_GALLERY="3498b091274401d204010b218751309f78c58ad1b62ad743cc26814af6ee5afe"
H20_GALLERY="e2d37e89af97eccdfaab510f6461962aa84982157bfac74a793c17e50d7e7ad0"

# ---------------------------------------------------------------- [0] layout
LOG ""
LOG "[0] Tata letak proyek..."
{ [ -f wrangler.jsonc ] || [ -f wrangler.toml ]; } || DIE "wrangler.jsonc/toml tidak ada di $(pwd) — jalankan dari akar proyek (cd /opt/fcam-rebuilt)"
[ -d src ]    || DIE "direktori src/ tidak ditemukan di $(pwd)"
[ -d shared ] || DIE "direktori shared/ tidak ditemukan di $(pwd)"
[ -d worker ] || DIE "direktori worker/ tidak ditemukan di $(pwd)"
LOG "  tata letak OK (src/ shared/ worker/ ada)"

# ------------------------------------------------ [1] gerbang: BLOK 4 R20
LOG ""
LOG "[1] Gerbang 1 — BLOK 4 terpasang (7 berkas klien harus persis R20):"
G1=OK
cek_b4() {
  local h="-"; [ -f "$1" ] && h="$(sha256sum "$1" 2>/dev/null | cut -d' ' -f1)"
  if [ "$h" = "$2" ]; then
    LOG "  R20-OK   $1"
  else
    G1=GAGAL
    LOG "  BEDA     $1 ($h) — jalankan ulang BLOK 4 (c.sh) dulu"
  fi
}
cek_b4 shared/filename.ts               "$H20_FILENAME"
cek_b4 src/lib/types.ts                 "$H20_TYPES"
cek_b4 src/lib/settings.ts              "$H20_SETTINGS"
cek_b4 src/lib/api.ts                   "$H20_API"
cek_b4 src/lib/albums.ts                "$H20_ALBUMS"
cek_b4 src/lib/audiostudio.ts           "$H20_AUDIOSTUDIO"
cek_b4 src/components/AudioRecorder.tsx "$H20_RECORDER"

# -------------------------------------------------- [2] gerbang: dependensi
LOG ""
LOG "[2] Gerbang 2 — dependensi R17-R19 (15 berkas, dari impor nyata photos.ts + ReviewScreen R20):"
DEPS="shared/states.ts shared/validation.ts src/lib/blobstore.ts src/lib/bulk.ts src/lib/compression.ts src/lib/db.ts src/lib/frameName.ts src/lib/hooks.ts src/lib/seq.ts src/lib/share.ts src/lib/sync.ts src/lib/toast.ts src/lib/zip.ts src/components/Bar.tsx src/components/FrameStrip.tsx"
G2=OK
for d in $DEPS; do
  if [ -f "$d" ]; then LOG "  ok      $d"; else G2=GAGAL; LOG "  HILANG  $d"; fi
done

# --------------------------------------------------- [3] gerbang: hash file
LOG ""
LOG "[3] Gerbang 3 — hash per-berkas (basis-ATAU-sudah-R20, idempoten):"

declare -A ST AH WANT
ORDER=(src/lib/photos.ts src/screens/ReviewScreen.tsx)

kelas() {
  # $1=path  $2=jenis(ganti|baru)  $3=hash-R20  $4..=hash-basis
  local p="$1" j="$2" want="$3" h b
  shift 3
  if [ -f "$p" ]; then h="$(sha256sum "$p" | cut -d' ' -f1)"; else h="-"; fi
  AH["$p"]="$h"; WANT["$p"]="$want"
  if [ "$h" = "$want" ]; then ST["$p"]="SUDAH-R20"; return 0; fi
  for b in "$@"; do
    if [ "$h" = "$b" ]; then ST["$p"]="BASIS-OK"; return 0; fi
  done
  if [ "$h" = "-" ] && [ "$j" = "baru" ]; then ST["$p"]="BARU"; return 0; fi
  if [ "$h" = "-" ]; then ST["$p"]="HILANG"; return 1; fi
  ST["$p"]="TAK-DIKENAL"; return 1
}

statusOf() { printf '%s' "${ST[$1]}"; }

G3=OK
kelas src/lib/photos.ts        ganti "$H20_PHOTOS" "$H19_PHOTOS" || G3=GAGAL
kelas src/screens/ReviewScreen.tsx ganti "$H20_REVIEW" "$H19_REVIEW" || G3=GAGAL

for p in "${ORDER[@]}"; do
  case "$(statusOf "$p")" in
    SUDAH-R20)   LOG "  SUDAH-R20    $p  (dilewati)";;
    BASIS-OK)    LOG "  BASIS-OK     $p  ($(printf '%s' "${AH[$p]}"))";;
    BARU)        LOG "  BARU         $p  (akan dibuat)";;
    HILANG)      LOG "  HILANG       $p  — berkas ganti tidak boleh hilang";;
    TAK-DIKENAL) LOG "  TAK-DIKENAL  $p  ($(printf '%s' "${AH[$p]}")) — tidak akan ditimpa";;
  esac
done

LOG ""
if [ "$G1" != OK ] || [ "$G2" != OK ] || [ "$G3" != OK ]; then
  LOG "VONIS GERBANG: G1=$G1  G2=$G2  G3=$G3"
  DIE "gerbang belum lolos semua — lihat rincian di atas."
fi
LOG "Semua gerbang lolos (G1=$G1 G2=$G2 G3=$G3). Lanjut menulis berkas..."

# ------------------------------------------------------------ [4] penulisan
LOG ""
LOG "[4] Penulisan berkas (cadangan .r20klien dipertahankan yang pertama):"

cadangan() {
  [ -f "$1.r20klien" ] && return 0
  cp "$1" "$1.r20klien" || DIE "gagal membuat cadangan $1.r20klien"
  LOG "  cadangan : $1.r20klien"
}

verify_write() {
  local p="$1" want="$2" h
  h="$(sha256sum "$p" 2>/dev/null | cut -d' ' -f1)"
  if [ "$h" != "$want" ]; then
    LOG "  GAGAL: hash pasca-tulis $p = $h (harap $want)"
    if [ -f "$p.r20klien" ]; then cp "$p.r20klien" "$p"; LOG "  cadangan dipulihkan : $p"; else rm -f "$p"; LOG "  berkas setengah-jadi dihapus : $p"; fi
    DIE "verifikasi pasca-tulis gagal untuk $p (paste terpotong?)"
  fi
  LOG "  hash OK  : $p"
}

N_TULIS=0; N_LEWAT=0

if [ "$(statusOf src/lib/photos.ts)" = "SUDAH-R20" ]; then
  N_LEWAT=$((N_LEWAT+1)); LOG "- src/lib/photos.ts : SUDAH-R20 — dilewati"
else
  LOG "- src/lib/photos.ts : menulis..."
  cadangan src/lib/photos.ts
  cat > src/lib/photos.ts << 'R20B5_PHOTOS'
import { uniqueFilename, sanitizeSegment } from '../../shared/filename';
import { canTransition, type PhotoState } from '../../shared/states';
import { validateActivity, validateClass, validateName, validateNameOrEmpty, validateNote, nameKey, MAX_PHOTO_BYTES, MAX_VIDEO_BYTES } from '../../shared/validation';
import { deleteBlob, getBlob, putBlob } from './blobstore';
import { emitChange, getDb, getPhoto, listChildren, listPhotos, putChild, putPhoto, putThumb, getThumb, touchThumbUse } from './db';
import { planBulkEdit, type BulkEdit } from './bulk';
import { buildFrameFilename } from './frameName';
import { api } from './api';
import type { PhotoRec } from './types';
import { kick } from './sync';
import { buildZip, type ZipEntry } from './zip';
import { loadDevice } from './settings';
import { blobToFile, shareFiles, type ShareOutcome, type ShareResult } from './share';
import { compressImage, compressVideo, firstFrameBlob, tierSpec } from './compression';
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

export interface Meta { childName: string; className: string; activityName: string; note?: string }

export function checkMeta(m: Meta, nameRequired = true): { ok: true; v: Meta } | { ok: false; error: string } {
  const n = nameRequired ? validateName(m.childName) : validateNameOrEmpty(m.childName);
  if (!n.ok) return n;
  const k = validateClass(m.className); if (!k.ok) return k;
  const a = validateActivity(m.activityName); if (!a.ok) return a;
  const nt = validateNote(m.note); if (!nt.ok) return nt;
  return { ok: true, v: { childName: n.value, className: k.value, activityName: a.value, note: nt.value } };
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

export async function finalizeDraft(id: string, m: Meta, nameRequired = true): Promise<PhotoRec> {
  const r = await getPhoto(id);
  if (!r) throw new Error('Foto tidak ditemukan.');
  const c = checkMeta(m, nameRequired);
  if (!c.ok) throw new Error(c.error);
  const taken = (await listPhotos(r.accountId)).filter((p) => p.id !== id).map((p) => p.filename);
  const fileChild = c.v.childName || r.activityName || 'Dokumentasi';
  const filename = uniqueFilename({ capturedAt: r.capturedAt, offsetMin: new Date(r.capturedAt).getTimezoneOffset(), childName: fileChild, className: c.v.className, mime: r.mime }, taken);
  await rememberChild(r.accountId, c.v.childName, c.v.className);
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
  const fileChild = c.v.childName || r.activityName || 'Dokumentasi';
  const filename = uniqueFilename({ capturedAt: r.capturedAt, offsetMin: new Date(r.capturedAt).getTimezoneOffset(), childName: fileChild, className: c.v.className, mime: r.mime }, taken);
  await rememberChild(r.accountId, c.v.childName, c.v.className);
  const next = { ...r, ...c.v, filename, metaDirty: r.state === 'synced' ? true : r.metaDirty };
  await putPhoto(next);
  if (next.metaDirty) kick();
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

async function blobForExport(r: PhotoRec): Promise<Blob | null> {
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
    : r.mime === 'audio/mpeg' || r.mime === 'audio/mp3' ? 'mp3' : 'jpg');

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
      throw new Error(`Format audio "${mime || 'tidak dikenal'}" belum didukung — gunakan WAV, MP3, M4A/MP4, atau WebM.`);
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
    opts.onProgress?.(20, 'memproses foto');
    const blob = await compressImage(file);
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
  if (blob.size > MAX_VIDEO_BYTES) throw new Error('Video tetap lebih dari 80 MB setelah diproses.');
  const poster = await firstFrameBlob(blob);
  opts.onProgress?.(95, 'menyimpan');
  const rec = await saveDraft(accountId, blob, activityName, 'video', poster ?? undefined);
  return { rec, notes };
}
R20B5_PHOTOS
  verify_write src/lib/photos.ts "$H20_PHOTOS"
  N_TULIS=$((N_TULIS+1))
fi

if [ "$(statusOf src/screens/ReviewScreen.tsx)" = "SUDAH-R20" ]; then
  N_LEWAT=$((N_LEWAT+1)); LOG "- src/screens/ReviewScreen.tsx : SUDAH-R20 — dilewati"
else
  LOG "- src/screens/ReviewScreen.tsx : menulis..."
  cadangan src/screens/ReviewScreen.tsx
  cat > src/screens/ReviewScreen.tsx << 'R20B5_REVIEW'
import { useEffect, useMemo, useRef, useState } from 'react';
import { Trash2 } from 'lucide-react';
import { editDistance, nameKey, validateName, type ProjectType } from '../../shared/validation';
import { Bar } from '../components/Bar';
import { FrameStrip } from '../components/FrameStrip';
import { getBlob } from '../lib/blobstore';
import { getPhoto, listChildren, listPhotos, listProjects } from '../lib/db';
import { useDb, useObjectUrl } from '../lib/hooks';
import { discardDraft, ensureThumb, exportVideoFrame, finalizeDraft, updateMeta } from '../lib/photos';
import { nextChild } from '../lib/seq';
import { toast } from '../lib/toast';
import type { Account, PhotoRec } from '../lib/types';
import type { Settings } from '../lib/settings';

interface P { account: Account; id: string; back: () => void; toCamera: () => void; settings: Settings; setSettings: (p: Partial<Settings>) => void }

export function ReviewScreen({ account, id, back, toCamera, settings, setSettings }: P) {
  const rec = useDb(() => getPhoto(id), [id], undefined as PhotoRec | undefined);
  const children = useDb(() => listChildren(account.id), [account.id], []);
  const projects = useDb(() => listProjects(account.id), [account.id], []);
  const [blob, setBlob] = useState<Blob | null>(null);
  const url = useObjectUrl(blob);
  const [name, setName] = useState('');
  const [cls, setCls] = useState('');
  const [act, setAct] = useState('');
  const [note, setNote] = useState('');
  const [init, setInit] = useState(false);
  const [fromChecklist, setFromChecklist] = useState(false);
  const [focus, setFocus] = useState(false);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');
  const vidRef = useRef<HTMLVideoElement>(null);
  const [frameBusy, setFrameBusy] = useState(false);

  const isVideo = rec?.kind === 'video';
  const isAudio = !!rec && (rec.kind === 'audio' || rec.mime.startsWith('audio/')); // Rilis 20

  useEffect(() => { if (rec) getBlob(rec.id, rec.loc).then((b) => (b ? setBlob(b) : ensureThumb(rec.id).then(setBlob))); }, [rec?.id]); // eslint-disable-line
  useEffect(() => {
    if (rec && !init) {
      if (!rec.childName && rec.state === 'needs_review' && settings.pendingChild) {
        setName(settings.pendingChild.name);
        setCls(settings.pendingChild.className);
        setAct(rec.activityName);
        setFromChecklist(true);
        setSettings({ pendingChild: null });
      } else {
        setName(rec.childName); setCls(rec.className); setAct(rec.activityName);
      }
      setNote(rec.note ?? '');
      setInit(true);
    }
  }, [rec, init, settings.pendingChild, setSettings]);

  const editing = !!rec && rec.state !== 'needs_review';
  const ptype: ProjectType = (rec && projects.find((p) => p.name === rec.activityName)?.type) || 'per_anak';
  const isUmum = ptype === 'umum';
  const showNote = ptype === 'per_anak_catatan' || isUmum;

  const q = nameKey(name);
  const suggestions = useMemo(() => {
    const list = [...children].sort((a, b) => b.lastUsedAt - a.lastUsedAt);
    const f = q ? list.filter((c) => nameKey(c.name).includes(q)) : list;
    return f.slice(0, 6);
  }, [children, q]);
  const exact = children.find((c) => nameKey(c.name) === q);
  const similar = !exact && q.length >= 3 ? children.find((c) => editDistance(nameKey(c.name), q) <= 1) : undefined;
  const vname = validateName(name);
  const valid = isUmum ? true : vname.ok;

  async function save() {
    setBusy(true); setErr('');
    try {
      const meta = { childName: isUmum ? '' : name, className: isUmum ? '' : cls, activityName: act, note };
      if (editing) { await updateMeta(id, meta, !isUmum); toast('Perubahan disimpan', 'ok'); back(); return; }
      await finalizeDraft(id, meta, !isUmum);
      toast(isUmum ? 'Tersimpan' : `Tersimpan: ${name}`, 'ok', 1500);
      if (fromChecklist && settings.seq !== false && !isUmum && name) {
        const kids = await listChildren(account.id);
        const justKey = nameKey(name);
        const justRec = kids.find((k) => nameKey(k.name) === justKey);
        const all = await listPhotos(account.id);
        const shot = new Set(
          all.filter((p) => p.state !== 'delete_pending' && p.childName && (!act || p.activityName === act))
            .map((p) => nameKey(p.childName)),
        );
        const nxt = nextChild(kids, shot, justKey, justRec?.className);
        if (nxt) { setSettings({ pendingChild: { name: nxt.name, className: nxt.className } }); toast(`Berikutnya: ${nxt.name}`, 'info', 1800); }
        else { setSettings({ pendingChild: null }); toast('Semua anak dalam project ini sudah difoto 🎉', 'ok', 2600); }
      } else {
        setSettings({ pendingChild: null });
      }
      toCamera();
    } catch (e: any) { setErr(e?.message ?? 'Gagal menyimpan.'); } finally { setBusy(false); }
  }
  async function retake() { await discardDraft(id); if (isAudio) back(); else toCamera(); }
  async function discard() {
    if (confirm(`Buang ${isVideo ? 'video' : isAudio ? 'rekaman audio' : 'foto'} ini? Akan dihapus dari perangkat dan tidak bisa dikembalikan.`)) await retake();
  }
  async function grabFrame() {
    if (!rec) return;
    setFrameBusy(true);
    try {
      const r = await exportVideoFrame(rec, vidRef.current?.currentTime ?? 0, vidRef.current);
      toast(`Frame tersimpan sebagai foto: ${r.filename}`, 'ok', 4000);
    } catch (e: any) { toast(e?.message ?? 'Gagal mengambil frame.', 'err', 4000); }
    finally { setFrameBusy(false); }
  }

  if (!rec) return <div className="screen"><Bar title="Foto" onBack={back} /><p className="empty">Tidak ditemukan.</p></div>;

  return (
    <div className="screen">
      <Bar title={editing ? 'Ubah info' : isAudio ? 'Beri nama audio' : isVideo ? 'Beri nama video' : 'Beri nama foto'} onBack={back}
        right={!editing ? <button className="icon-btn" onClick={discard} aria-label="Buang"><Trash2 size={22} /></button> : undefined} />

      {/* Semua isi dalam SATU area gulir; tombol simpan menempel di dasar layar — tak mungkin tertutup. */}
      <div className="scroll">
        <div className="rev-media">
          {isAudio
            ? <audio controls preload="metadata" src={url ?? `/api/photos/${id}/content`} />
            : url && (isVideo
              ? <video ref={vidRef} src={url} controls playsInline preload="metadata" />
              : <img src={url} alt="Hasil foto" />)}
        </div>
        {isVideo && (blob
          ? <FrameStrip blob={blob} playerRef={vidRef} onGrab={grabFrame} grabBusy={frameBusy} />
          : <p className="hint" style={{ marginTop: 10, marginBottom: 0 }}>Memuat video untuk strip film…</p>
        )}

        <div className="panel" style={{ marginTop: 12 }}>
          {!isUmum && (
            <div className="field">
              <label htmlFor="name">Nama anak</label>
              <input id="name" className="input big" value={name} autoComplete="off" enterKeyHint="done"
                onChange={(e) => setName(e.target.value)} onFocus={() => setFocus(true)} onBlur={() => setTimeout(() => setFocus(false), 150)} placeholder="Ketik atau pilih nama" />
              {focus && suggestions.length > 0 && !exact && (
                <div className="suggest">
                  {suggestions.map((c) => (
                    <button key={c.id} onMouseDown={(e) => e.preventDefault()} onClick={() => { setName(c.name); if (c.className) setCls(c.className); }}>
                      <span>{c.name}</span><span className="dim">{c.className}</span>
                    </button>
                  ))}
                </div>
              )}
              {fromChecklist && !editing && <p className="hint" style={{ color: 'var(--ok)' }}>Nama terisi otomatis dari checklist.</p>}
              {similar && <p className="hint">Mirip dengan <button className="chip" onClick={() => { setName(similar.name); if (similar.className) setCls(similar.className); }}>{similar.name}</button> — pakai nama ini?</p>}
              {name && !valid && <p className="err-text">{vname.ok ? '' : vname.error}</p>}
              {valid && !exact && <p className="hint">Nama baru akan ditambahkan ke daftar.</p>}
            </div>
          )}
          {isUmum && <p className="hint" style={{ marginBottom: 12 }}>Project dokumentasi umum — tanpa nama anak.</p>}
          <div className="row">
            {!isUmum && (
              <div className="field" style={{ flex: 1 }}><label htmlFor="cls">Kelas (opsional)</label>
                <input id="cls" className="input" value={cls} onChange={(e) => setCls(e.target.value)} placeholder="6A" /></div>
            )}
            <div className="field" style={{ flex: 2 }}><label htmlFor="act">Project (opsional)</label>
              <input id="act" className="input" list="acts" value={act} onChange={(e) => setAct(e.target.value)} />
              <datalist id="acts">{projects.map((p) => <option key={p.id} value={p.name} />)}</datalist></div>
          </div>
          {showNote && (
            <div className="field"><label htmlFor="note">{isUmum ? 'Judul / keterangan (opsional)' : 'Catatan (mis. cita-cita)'}</label>
              <input id="note" className="input" value={note} maxLength={200} onChange={(e) => setNote(e.target.value)}
                placeholder={isUmum ? 'cth: Upacara 17 Agustus' : 'cth: Ingin jadi pilot'} /></div>
          )}
          {err && <p className="err-text" role="alert">{err}</p>}
          {rec.filename && <p className="hint">Nama file saat ini: {rec.filename}</p>}
          <p className="hint">Perangkat: {rec.deviceLabel || rec.deviceId.slice(0, 8)} (tercatat di metadata)</p>
        </div>
      </div>

      <div className="footer">
        {!editing && <button className="btn" onClick={retake}>{isAudio ? 'Buang & ulangi' : isVideo ? 'Rekam ulang' : 'Ambil ulang'}</button>}
        <button className="btn primary" disabled={!valid || busy} onClick={save}>{editing ? 'Simpan perubahan' : 'Simpan & berikutnya'}</button>
      </div>
    </div>
  );
}
R20B5_REVIEW
  verify_write src/screens/ReviewScreen.tsx "$H20_REVIEW"
  N_TULIS=$((N_TULIS+1))
fi

# ------------------------------------------------------ [5] verifikasi akhir
LOG ""
LOG "[5] Verifikasi akhir (2 berkas wajib = versi R20):"
V5=OK
for p in "${ORDER[@]}"; do
  h="$(sha256sum "$p" 2>/dev/null | cut -d' ' -f1)"
  if [ "$h" = "${WANT[$p]}" ]; then LOG "  OK  $p"; else V5=GAGAL; LOG "  BEDA  $p ($h)"; fi
done
[ "$V5" = OK ] || DIE "verifikasi akhir gagal — kirim laporan ini."

# ------------------------------------------- [6] pratinjau BLOK 5b/6 (info)
LOG ""
LOG "[6] Pratinjau BLOK 5b/6 — informatif saja, tidak memblokir:"
pre() {
  local h="-"; [ -f "$1" ] && h="$(sha256sum "$1" | cut -d' ' -f1)"
  if   [ "$h" = "$4" ]; then LOG "  $1 : SUDAH-R20"
  elif [ "$h" = "$3" ]; then LOG "  $1 : SESUAI BASIS $2"
  else LOG "  $1 : $h (bukan basis/R20 — kirim laporan ini ke saya)"; fi
}
pre src/screens/GalleryScreen.tsx "R19" "$H19_GALLERY" "$H20_GALLERY"
if [ -f src/styles/app.css ]; then
  if grep -q "R20: Suara & audio" src/styles/app.css 2>/dev/null; then
    LOG "  src/styles/app.css : ADA, sudah memuat blok R20 (BLOK 6 akan melewati)"
  else
    LOG "  src/styles/app.css : ADA, belum memuat blok R20 (BLOK 6 akan menambahkan)"
  fi
else
  LOG "  src/styles/app.css : TIDAK ADA (kirim laporan ini ke saya)"
fi

# ------------------------------------------------------------------- verdict
LOG ""
LOG "========================================================================"
LOG "VERDICT: SUKSES — $N_TULIS berkas ditulis, $N_LEWAT dilewati (sudah R20)."
LOG ""
LOG "LANGKAH BERIKUTNYA:"
LOG "  1) Kirim isi laporan ini : cat $REPORT"
LOG "  2) BLOK 5b (GalleryScreen) menyusul setelah saya cek laporan."
LOG "  3) JANGAN jalankan npm run build sekarang — build hanya di BLOK 6."
LOG "========================================================================"
exit 0
