#!/usr/bin/env bash
# =============================================================================
# R103 NAV PILL + IKON STATUS SIMPAN (WhatsApp) — permintaan pengguna 2026-12-01
#
# ENAM permintaan yang dibahas sekaligus:
#   (1) IKON STATUS SIMPAN ala WhatsApp pada item galeri (kisi/tabel/rincian):
#       ✓✓ dua centang = tersimpan di perangkat + cloud (gudang lembaga);
#       awan outline hijau = blob masih di R2 (cadangan darurat — gudang sedang
#       perawatan; cron pemulihan memindahkannya & ikon berganti otomatis via
#       feed); ikon server = hanya di gudang, salinan perangkat sudah
#       dibersihkan; panah naik berdenyut = sedang mengunggah.
#       Fondasi: D1 0025 photos.media_dest ('vps'|'emerg') — ditulis saat
#       FINALIZE (dari tujuan bongkah / pemeriksaan head), diubah otomatis
#       cron pemulihan R2->gudang, dibawa feed (worker sync.ts) & mergeRemote;
#       unggahan klien juga mencatat lokasi dari jawaban finalize.
#   (2) KARTU PENGATURAN DIRAPIKAN — akar kekacauan: <ParallelSaveCard/> dan
#       <KbdPrefCard/> terjebak DI DALAM div.seg profil A/B/C (section
#       berjudul ikut masuk baris segmen). Kini: seg ditutup benar, kedua
#       kartu jadi panel sendiri bertombol .seg baku (tanpa outline inline).
#   (3) STRIP AKSI MODE PILIH GALERI — tiap aksi = ikon dalam lingkaran plus
#       LABEL TEKS di bawahnya; sisanya DIGESER ke kanan/kiri (scroll-snap +
#       gradasi tepi sebagai isyarat). Semua aksi lama tetap.
#   (4) OFFLINE — banner global panjang DIHAPUS, diganti IKON kuning berdenyut
#       semi-transparan DI SAMPING tombol PRO (ketuk = keterangan lengkap);
#       varian ikon di rel lanskap. Banner rem sinkron "Berhenti" tetap.
#   (5) NAV PILL MENGAMBANG ala menu apung: 5 tombol GALERI · PROJECT (dulu
#       "Daftar") · KAMERA (lingkaran menonjol di tengah) · PENGATURAN ·
#       WORKSPACE (sheet pindah workspace cepat, pola WsQuick R100[2]).
#       .bnav-space menahan ruang supaya konten yang digulir sampai bawah
#       tidak pernah tertutup pil. Menu "Lainnya" dihapus — isinya pindah:
#       Periksa pembaruan + Buka Halaman Admin kini di layar Pengaturan.
#   (6) DEFAULT VIEW = GALERI (bukan Kamera) setelah masuk / buka aplikasi.
#
# REPARASI R103.1 (2026-12-01, setelah kegagalan migrasi pertama):
#   0021-0024 belum pernah tercatat di d1_migrations (r91/r92/r93 dulu
#   menerapkan skema smart lewat `d1 execute --remote` LANGSUNG, di luar
#   jalur migrasi), sehingga saat skrip ini pertama kali menjalankan
#   `wrangler d1 migrations apply`, 0021-0023 dijalankan dari nol: 0022
#   membuat ulang tabel SMART (konfigurasi dasbor terhapus — perlu diisi
#   ulang sekali) dan 0024 lama gagal "no such column: secret" karena
#   mengasumsikan kolom r92 yang ditambahkan di luar jalur migrasi.
#   0024 kini ditulis ulang tahan-bentuk-0022. SKRIP INI AMAN DIJALANKAN
#   ULANG: D1 melanjutkan dari 0024 (0021-0023 sudah tercatat).
#
# SYARAT: R102 (jepret instan) sudah terpasang — pagar langkah 0 memeriksa.
# Semua berkas ditulis ISI PENUH hasil r103 — idempoten (boleh diulang).
# GATE: tsc + vitest merah → deploy DIBATALKAN otomatis.
# =============================================================================
set -u
cd /opt/fcam-rebuilt 2>/dev/null || cd "$(dirname "$0")" 2>/dev/null || exit 1

DIE(){ echo "   [STOP] $1 — deploy DIBATALKAN"; exit 1; }

echo "== 0. pagar: R102 harus terpasang lebih dulu =="
[ -f src/lib/photoupgrade.ts ] || DIE "R102 (jepret instan) belum terpasang — jalankan dulu: bash r102-instanjepret.sh, tunggu selesai, lalu ulangi skrip ini."
echo "   [OK] R102 terpasang"

echo "== 1. tulis ulang berkas yang diubah (isi penuh — idempoten) =="
mkdir -p src/lib src/components src/screens src/styles worker/src worker/migrations tests
cat > worker/migrations/0024_smart_per_workspace.sql <<'R103EOF'
-- r93: tabel SMART jadi PER-WORKSPACE (account_id): smart_config ber-PK
-- account_id; smart_siswa/smart_rombel ber-PK (account_id,id); pemetaan hasil
-- tarik ke Daftar Anak ada di smart_ws_children; baris warisan (account_id='')
-- dipindahkan ke workspace pertama (UPDATE di bawah).
--
-- REPARASI R103.1 (2026-12-01): versi pertama berkas ini mengasumsikan kolom
-- r92 (secret, school_id, tahun_ajaran, semester, mode) sudah ditambahkan ke
-- smart_config oleh r92.sh DI LUAR jalur migrasi (berkas 0023 hanya komentar,
-- tanpa satu pun pernyataan). Ketika 0021-0023 pertama kali dijalankan lewat
-- `wrangler d1 migrations apply`, 0022 membuat ulang smart_config dalam
-- bentuk 0022 yang TIDAK punya kolom itu, sehingga INSERT..SELECT lama gagal
-- ("no such column: secret"). Perbaikan: kolom r92 diisi nilai baku ('' dan
-- mode='djn' — sama persis dengan default r92/r93). smart_ws_children dibuat
-- IF NOT EXISTS karena tabelnya dibuat r93.sh di luar jalur migrasi dan data
-- pemetaannya dipertahankan. Konfigurasi SMART yang terhapus oleh 0022 cukup
-- diisi ulang sekali dari dasbor admin, lalu "Tarik Data" — data foto, akun,
-- dan Daftar Anak (children) tidak tersentuh.
CREATE TABLE smart_config_r93 (account_id TEXT PRIMARY KEY, base_url TEXT NOT NULL DEFAULT '', token TEXT NOT NULL DEFAULT '', secret TEXT NOT NULL DEFAULT '', school_id TEXT NOT NULL DEFAULT '', tahun_ajaran TEXT NOT NULL DEFAULT '', semester TEXT NOT NULL DEFAULT '', mode TEXT NOT NULL DEFAULT 'djn', auth_style TEXT NOT NULL DEFAULT 'bearer', auth_header_name TEXT NOT NULL DEFAULT 'X-Auth-Token', auth_query_name TEXT NOT NULL DEFAULT 'token', rombel_path TEXT NOT NULL DEFAULT '/api/rombel', siswa_path TEXT NOT NULL DEFAULT '/api/siswa', rombel_envelope TEXT NOT NULL DEFAULT '', siswa_envelope TEXT NOT NULL DEFAULT '', page_param TEXT NOT NULL DEFAULT 'page', page_size INTEGER NOT NULL DEFAULT 200, page_size_param TEXT NOT NULL DEFAULT 'limit', map_rombel TEXT NOT NULL DEFAULT '{}', map_siswa TEXT NOT NULL DEFAULT '{}', updated_at INTEGER NOT NULL DEFAULT 0);
INSERT INTO smart_config_r93 (account_id, base_url, token, secret, school_id, tahun_ajaran, semester, mode, auth_style, auth_header_name, auth_query_name, rombel_path, siswa_path, rombel_envelope, siswa_envelope, page_param, page_size, page_size_param, map_rombel, map_siswa, updated_at) SELECT '', base_url, token, '', '', '', '', 'djn', auth_style, auth_header_name, auth_query_name, rombel_path, siswa_path, rombel_envelope, siswa_envelope, page_param, page_size, page_size_param, map_rombel, map_siswa, updated_at FROM smart_config;
DROP TABLE smart_config;
ALTER TABLE smart_config_r93 RENAME TO smart_config;
CREATE TABLE smart_rombel_r93 (account_id TEXT NOT NULL DEFAULT '', id TEXT NOT NULL, nama TEXT NOT NULL DEFAULT '', tingkat TEXT NOT NULL DEFAULT '', tahun TEXT NOT NULL DEFAULT '', wali TEXT NOT NULL DEFAULT '', raw TEXT NOT NULL DEFAULT '{}', synced_at INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (account_id, id));
INSERT INTO smart_rombel_r93 (account_id, id, nama, tingkat, tahun, wali, raw, synced_at) SELECT '', id, nama, tingkat, tahun, wali, raw, synced_at FROM smart_rombel;
DROP TABLE smart_rombel;
ALTER TABLE smart_rombel_r93 RENAME TO smart_rombel;
CREATE TABLE smart_siswa_r93 (account_id TEXT NOT NULL DEFAULT '', id TEXT NOT NULL, nama TEXT NOT NULL DEFAULT '', nis TEXT NOT NULL DEFAULT '', nisn TEXT NOT NULL DEFAULT '', rombel_id TEXT NOT NULL DEFAULT '', rombel_nama TEXT NOT NULL DEFAULT '', jenis_kelamin TEXT NOT NULL DEFAULT '', aktif INTEGER NOT NULL DEFAULT 1, raw TEXT NOT NULL DEFAULT '{}', synced_at INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (account_id, id));
INSERT INTO smart_siswa_r93 (account_id, id, nama, nis, nisn, rombel_id, rombel_nama, jenis_kelamin, aktif, raw, synced_at) SELECT '', id, nama, nis, nisn, rombel_id, rombel_nama, jenis_kelamin, aktif, raw, synced_at FROM smart_siswa;
DROP TABLE smart_siswa;
ALTER TABLE smart_siswa_r93 RENAME TO smart_siswa;
ALTER TABLE smart_sync_log ADD COLUMN account_id TEXT NOT NULL DEFAULT '';
CREATE TABLE IF NOT EXISTS smart_ws_children (account_id TEXT NOT NULL, child_id TEXT NOT NULL, siswa_id TEXT NOT NULL DEFAULT '', updated_at INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (account_id, child_id));
CREATE INDEX IF NOT EXISTS idx_smart_siswa_ws ON smart_siswa(account_id);
CREATE INDEX IF NOT EXISTS idx_smart_rombel_ws ON smart_rombel(account_id);
CREATE INDEX IF NOT EXISTS idx_smart_siswa_nama ON smart_siswa(nama);
CREATE INDEX IF NOT EXISTS idx_smart_rombel_nama ON smart_rombel(nama);
CREATE INDEX IF NOT EXISTS idx_smart_log_ws ON smart_sync_log(account_id);
UPDATE smart_config SET account_id = 'd34f6abe-03be-45c1-8362-b1ca2783d282' WHERE account_id = '' AND NOT EXISTS (SELECT 1 FROM smart_config c2 WHERE c2.account_id = 'd34f6abe-03be-45c1-8362-b1ca2783d282');
UPDATE smart_siswa SET account_id = 'd34f6abe-03be-45c1-8362-b1ca2783d282' WHERE account_id = '';
UPDATE smart_rombel SET account_id = 'd34f6abe-03be-45c1-8362-b1ca2783d282' WHERE account_id = '';
UPDATE smart_sync_log SET account_id = 'd34f6abe-03be-45c1-8362-b1ca2783d282' WHERE account_id = '';
R103EOF
echo "   [OK] worker/migrations/0024_smart_per_workspace.sql"
cat > worker/migrations/0025_photo_media_dest.sql <<'R103EOF'
-- R103: lokasi blob foto di cloud — 'vps' (gudang lembaga, tujuan akhir) atau
-- 'emerg' (R2 darurat — dipakai saat gudang sedang perawatan/tumbang; cron
-- pemulihan harian memindahkan berkasnya ke gudang lalu mengubah kolom ini
-- menjadi 'vps', picu feed lintas perangkat). Dipakai ikon status galeri:
-- ✓✓ perangkat+cloud / awan R2 / server gudang-saja (src/lib/syncbadge.ts).
-- Baris lama dianggap 'vps' (gudang); bila ada berkas darurat terdampar,
-- cron pemulihan memperbaikinya dalam 24 jam (atau segera dari halaman admin).
ALTER TABLE photos ADD COLUMN media_dest TEXT NOT NULL DEFAULT 'vps' CHECK (media_dest IN ('vps','emerg'));
R103EOF
echo "   [OK] worker/migrations/0025_photo_media_dest.sql"
cat > src/lib/syncbadge.ts <<'R103EOF'
// R103: IKON STATUS SIMPAN (permintaan pengguna 2026-12-01: "gaya WhatsApp") —
// murni, tanpa React/DOM, supaya bisa diuji (tests/r103-uinav.test.ts) dan
// dipakai semua tampilan galeri (kisi / tabel / rincian) dari satu sumber:
//   double  ✓✓ dua centang  — tersimpan di perangkat + cloud (gudang lembaga)
//   cloud   awan outline    — tersimpan di R2 (cadangan darurat; belum di gudang)
//   server  ikon server     — hanya di gudang lembaga (cloud), salinan perangkat sudah dibersihkan
//   up      panah naik      — sedang mengunggah
//   queue   antre           — menunggu giliran unggah (aman di perangkat)
//   warn    seru            — unggah gagal (dicoba ulang otomatis)
//   text    label teks      — status lain yang perlu kata-kata (Perlu nama / Kuota penuh / Menghapus)
import type { PhotoRec } from './types';

export type SyncBadgeKind = 'double' | 'cloud' | 'server' | 'up' | 'queue' | 'warn' | 'text';
export interface SyncBadgeInfo { kind: SyncBadgeKind; text?: string }

export function syncBadge(p: Pick<PhotoRec, 'state' | 'loc' | 'mediaDest'>): SyncBadgeInfo {
  if (p.state === 'synced') {
    if (p.mediaDest === 'emerg') return { kind: 'cloud' }; // R2 darurat menang atas segalanya — blob belum di gudang
    if (p.loc === 'none') return { kind: 'server' }; // hanya gudang, tidak di perangkat
    return { kind: 'double' }; // perangkat + cloud — lengkap
  }
  if (p.state === 'uploading') return { kind: 'up' };
  if (p.state === 'ready_to_upload') return { kind: 'queue' };
  if (p.state === 'upload_failed') return { kind: 'warn' };
  if (p.state === 'needs_review') return { kind: 'text', text: 'Perlu nama' };
  if (p.state === 'quota_blocked') return { kind: 'text', text: 'Kuota penuh' };
  return { kind: 'text', text: 'Menghapus' }; // delete_pending
}

/** Keterangan panjang (tooltip/aria) untuk ikon status — satu bahasa di semua tampilan. */
export function syncBadgeTitle(p: Pick<PhotoRec, 'state' | 'loc' | 'mediaDest'>): string {
  const b = syncBadge(p);
  switch (b.kind) {
    case 'double': return 'Tersimpan di perangkat + cloud (gudang lembaga)';
    case 'cloud': return 'Tersimpan di R2 (cadangan cloud) — otomatis pindah ke gudang lembaga saat gudang sehat';
    case 'server': return 'Hanya di gudang lembaga (cloud) — salinan perangkat ini sudah dibersihkan';
    case 'up': return 'Sedang mengunggah…';
    case 'queue': return 'Antre unggah — aman di perangkat';
    case 'warn': return 'Unggah gagal — dicoba ulang otomatis';
    default: return b.text ?? '';
  }
}
R103EOF
echo "   [OK] src/lib/syncbadge.ts"
cat > src/lib/types.ts <<'R103EOF'
import type { PhotoState } from '../../shared/states';
import type { ProjectType } from '../../shared/validation';

export interface Account { id: string; code: string; name: string; compression?: string; videoProfile?: string }

/** Tanda lokasi hasil jepretan (Rilis 18 — tersimpan di perangkat ini). */
export interface GpsFix { lat: number; lon: number; acc: number; at: number }

export interface PhotoRec {
  id: string; accountId: string;
  kind: 'photo' | 'video' | 'audio'; // Rilis 20: media audio (rekaman/ekstrak/impor)
  childName: string; className: string; activityName: string; note?: string;
  extraNames?: string[]; // R47: foto bersama — nama anak lain (status setara; childName = nama pertama)
  capturedAt: number; savedAt: number;
  mime: string; size: number; filename: string;
  deviceId: string; deviceLabel: string;
  state: PhotoState; loc: 'opfs' | 'idb' | 'none';
  attempts: number; nextRetryAt: number; lastError?: string;
  sha256?: string; metaDirty?: boolean; syncedAt?: number; version?: number; thumbSynced?: boolean;
  starred?: 0 | 1; // R50: bintang favorit — sinkron cloud (PATCH photos.starred + feed)
  archived?: 0 | 1; // R90: sampah — sinkron cloud (PATCH photos.archived + feed); 1 = disembunyikan dari galeri utama, masih tersimpan
  mediaDest?: 'vps' | 'emerg'; // R103: lokasi blob di cloud — 'vps' = gudang lembaga (tujuan akhir), 'emerg' = R2 darurat (menunggu pemulihan). Ikon status galeri (src/lib/syncbadge.ts)
  dupHold?: boolean; dupOf?: string[]; dupOk?: boolean; uploadSkip?: boolean; // R50: anti-dobel — ditahan menunggu keputusan / mirip dgn foto / sudah disetujui staf / sengaja dilewati (simpan lokal saja)
  gps?: GpsFix;
  folderId?: string | null; // R22: folder galeri (kosong = galeri akar)
}
export interface ChildRec { id: string; accountId: string; name: string; className: string; createdAt: number; lastUsedAt: number }

/** R47: semua nama anak dalam satu foto (nama utama + tambahan), urut & tanpa kosong. */
export const photoNames = (p: Pick<PhotoRec, 'childName' | 'extraNames'>): string[] =>
  [p.childName, ...(p.extraNames ?? [])].filter(Boolean);
export interface ActivityRec { id: string; accountId: string; name: string; createdAt: number }
export interface ProjectRec { id: string; accountId: string; name: string; type: ProjectType; createdAt: number }

/** R22: folder galeri (pohon folder per akun; induk '' = akar).
 *  R59: note = catatan folder (teks pengingat, sinkron via server; '' = tanpa catatan). */
export interface FolderRec { id: string; name: string; parentId: string; createdAt: number; photoCount?: number; note?: string }
R103EOF
echo "   [OK] src/lib/types.ts"
cat > src/lib/merge.ts <<'R103EOF'
import type { PhotoRec } from './types';

export interface RemotePhoto { filename: string; childName: string; className: string; activityName: string; note?: string; extraNames?: string[]; starred?: 0 | 1; archived?: 0 | 1; capturedAt: number; savedAt: number; mime: string; size: number; version: number; deviceId: string; deviceLabel: string; kind: 'photo' | 'video'; folderId?: string | null; mediaDest?: 'vps' | 'emerg' } // R22; R47: extraNames foto bersama; R50: starred favorit; R90: archived sampah; R103: mediaDest lokasi blob (ikon status galeri)
export interface RemoteChange { id: string; seq: number; deleted: boolean; photo?: RemotePhoto }
export type MergeAction = { type: 'put'; rec: PhotoRec } | { type: 'delete' } | { type: 'skip' };

/** R22: apakah perubahan server memuat folderId (feed R22+ selalu; data lama mungkin tidak). */
const hasFolderId = (p: RemotePhoto): boolean => Object.prototype.hasOwnProperty.call(p, 'folderId');
/** R50: apakah perubahan server memuat starred (feed R50+ selalu; data lama mungkin tidak). */
const hasStarred = (p: RemotePhoto): boolean => Object.prototype.hasOwnProperty.call(p, 'starred');
/** R90: apakah perubahan server memuat archived (feed R90+ selalu; data lama mungkin tidak). */
const hasArchived = (p: RemotePhoto): boolean => Object.prototype.hasOwnProperty.call(p, 'archived');
/** R103: apakah perubahan server memuat mediaDest (feed R103+ selalu; data lama mungkin tidak). */
const hasMediaDest = (p: RemotePhoto): boolean => Object.prototype.hasOwnProperty.call(p, 'mediaDest');

/**
 * Menggabungkan satu perubahan server ke data lokal. Aturan utama: foto lokal yang belum
 * selesai diunggah / sedang direview TIDAK PERNAH disentuh sinkronisasi masuk.
 */
export function mergeRemote(existing: PhotoRec | undefined, ch: RemoteChange, accountId: string, now: number): MergeAction {
  if (existing && existing.accountId !== accountId) return { type: 'skip' };

  if (ch.deleted) {
    return existing && (existing.state === 'synced' || existing.state === 'delete_pending') ? { type: 'delete' } : { type: 'skip' };
  }
  const p = ch.photo;
  if (!p) return { type: 'skip' };

  if (!existing) {
    return {
      type: 'put',
      rec: {
        id: ch.id, accountId, kind: p.kind === 'video' ? 'video' : 'photo',
        childName: p.childName, className: p.className, activityName: p.activityName, note: p.note ?? '',
        extraNames: p.extraNames ?? [], // R47: foto bersama
        capturedAt: p.capturedAt, savedAt: p.savedAt, mime: p.mime, size: p.size, filename: p.filename,
        deviceId: p.deviceId, deviceLabel: p.deviceLabel, folderId: p.folderId ?? null,
        starred: p.starred ?? 0, // R50: favorit
        archived: p.archived ?? 0, // R90: sampah
        state: 'synced', loc: 'none', attempts: 0, nextRetryAt: 0, version: p.version, syncedAt: now, thumbSynced: true,
        mediaDest: p.mediaDest, // R103: lokasi blob (vps/emerg) — ikon status galeri
      },
    };
  }
  if (existing.state !== 'synced') return { type: 'skip' };      // antrean/draft: jangan disentuh
  if (existing.metaDirty) return { type: 'skip' };               // perubahan lokal belum terkirim
  if ((existing.version ?? 0) >= p.version) return { type: 'skip' };
  return {
    type: 'put',
    rec: { ...existing, childName: p.childName, className: p.className, activityName: p.activityName, note: p.note ?? existing.note ?? '', extraNames: p.extraNames ?? existing.extraNames ?? [], filename: p.filename, version: p.version, folderId: hasFolderId(p) ? p.folderId ?? null : existing.folderId ?? null, starred: hasStarred(p) ? p.starred ?? 0 : existing.starred ?? 0, archived: hasArchived(p) ? p.archived ?? 0 : existing.archived ?? 0, mediaDest: hasMediaDest(p) ? p.mediaDest : existing.mediaDest }, // R22; R47: extraNames; R50: starred; R90: archived; R103: mediaDest (pemulihan darurat R2→gudang mengubahnya via feed)
  };
}
R103EOF
echo "   [OK] src/lib/merge.ts"
cat > src/lib/api.ts <<'R103EOF'
import type { Account, FolderRec } from './types';
import type { ProjectType } from '../../shared/validation';
import { apiUrl, apiCredentials } from './native'; // R74: konektivitas native (APK -> URL absolut worker)

export class ApiError extends Error {
  constructor(public status: number, public code: string, message: string, public data?: any) { super(message); }
}

// R70: pesan kegagalan jaringan yang jujur DAN menenangkan saat offline —
// arsitektur aplikasi ini lokal-dulu (antrean unggahan + IndexedDB/OPFS),
// jadi benar-benar tidak ada data yang hilang saat offline.
const offlineMsg = (fallback: string) => (typeof navigator !== 'undefined' && navigator.onLine === false
  ? 'Sedang offline — data tetap aman di perangkat dan otomatis tersinkron saat tersambung.'
  : fallback);

async function call<T>(method: string, path: string, body?: unknown, blob?: { data: Blob; mime: string }): Promise<T> {
  let res: Response;
  try {
    const headers: Record<string, string> = {};
    let payload: BodyInit | undefined;
    if (blob) { headers['content-type'] = blob.mime; payload = blob.data; }
    else if (body !== undefined) { headers['content-type'] = 'application/json'; payload = JSON.stringify(body); }
    res = await fetch(apiUrl(path), { method, headers, body: payload, credentials: apiCredentials(), signal: AbortSignal.timeout(blob ? 600_000 : 20_000) }); // R74: apiUrl + apiCredentials (APK)
  } catch {
    throw new ApiError(0, 'network', offlineMsg('Tidak dapat terhubung ke server.')); // R70: jujur saat offline
  }
  const data = await res.json().catch(() => null);
  if (!res.ok) throw new ApiError(res.status, data?.error?.code ?? 'error', data?.error?.message ?? 'Terjadi kesalahan.', data?.error);
  if (res.status === 204) return undefined as T; // R74: respons tanpa isi yang sah
  if (data === null || typeof data !== 'object') { // R74 FIX: jawaban 2xx non-JSON (mis. shell lokal Capacitor di APK #1) dulu bocor jadi TypeError "Cannot read properties of null (reading 'gate')" — kini pesan jujur yang ramah.
    throw new ApiError(0, 'network', offlineMsg('Server tidak menjawab seperti biasa — periksa sambungan lalu coba lagi.'));
  }
  return data as T;
}

export async function fetchContent(id: string): Promise<Blob> {
  let res: Response;
  try { res = await fetch(apiUrl(`/api/photos/${id}/content`), { credentials: apiCredentials(), signal: AbortSignal.timeout(600_000) }); } // R74
  catch {
    throw new ApiError(0, 'network', typeof navigator !== 'undefined' && navigator.onLine === false
      ? 'Sedang offline — berkas cloud tidak dapat diunduh. Buka lagi setelah tersambung.' // R70
      : 'Tidak dapat terhubung ke server.');
  }
  if (!res.ok) throw new ApiError(res.status, res.status === 401 ? 'unauthorized' : 'error', res.status === 401 ? 'Sesi berakhir.' : 'Berkas cloud tidak dapat diunduh.');
  return res.blob();
}
export async function fetchThumb(id: string): Promise<Blob | null> {
  try {
    const res = await fetch(apiUrl(`/api/photos/${id}/thumb`), { credentials: apiCredentials(), signal: AbortSignal.timeout(30_000) }); // R74
    return res.ok && res.status !== 204 ? await res.blob() : null;
  } catch { return null; }
}

/** Unggah isi foto/video dengan laporan progres (XHR — fetch tidak menyediakan progres unggah). */
export function putContent(id: string, data: Blob, mime: string, onProgress?: (loaded: number, total: number) => void): Promise<void> {
  return new Promise((resolve, reject) => {
    const xhr = new XMLHttpRequest();
    xhr.open('PUT', apiUrl(`/api/uploads/${id}/content`)); // R74: URL absolut di APK
    xhr.timeout = 600_000;
    xhr.withCredentials = true; // sertakan cookie sesi
    xhr.setRequestHeader('content-type', mime);
    xhr.upload.onprogress = (e) => { if (e.lengthComputable && onProgress) onProgress(e.loaded, e.total); };
    xhr.onload = () => {
      if (xhr.status >= 200 && xhr.status < 300) { resolve(); return; }
      let code = 'error';
      let message = 'Berkas gagal diunggah.';
      try {
        const j = JSON.parse(xhr.responseText);
        if (j?.error?.code) code = j.error.code;
        if (j?.error?.message) message = j.error.message;
      } catch { /* respons bukan JSON */ }
      reject(new ApiError(xhr.status, code, message));
    };
    xhr.onerror = () => reject(new ApiError(0, 'network', typeof navigator !== 'undefined' && navigator.onLine === false
      ? 'Sedang offline — berkas aman di perangkat dan akan diunggah otomatis saat tersambung.' // R70
      : 'Tidak dapat terhubung ke server.'));
    xhr.ontimeout = () => reject(new ApiError(0, 'network', 'Waktu habis saat mengunggah. Akan dicoba lagi.'));
    xhr.send(data);
  });
}

/** R81: unggah SATU BONGKAH (PUT /api/uploads/:id/chunk?part=&offset=) —
 *  memecah batas body request untuk video besar. Gagal berurutan menjawab
 *  409 chunk_out_of_order + data {expectPart, expectOff} agar pemanggil bisa
 *  lanjut dari posisi server tanpa mengulang dari nol. */
export function putChunk(id: string, part: number, offset: number, data: Blob, mime: string, onProgress?: (loaded: number, total: number) => void): Promise<void> {
  return new Promise((resolve, reject) => {
    const xhr = new XMLHttpRequest();
    xhr.open('PUT', apiUrl(`/api/uploads/${id}/chunk?part=${part}&offset=${offset}`)); // R74: URL absolut di APK
    xhr.timeout = 600_000;
    xhr.withCredentials = true; // sertakan cookie sesi
    xhr.setRequestHeader('content-type', mime);
    xhr.upload.onprogress = (e) => { if (e.lengthComputable && onProgress) onProgress(e.loaded, e.total); };
    xhr.onload = () => {
      if (xhr.status >= 200 && xhr.status < 300) { resolve(); return; }
      let code = 'error';
      let message = 'Bongkah gagal diunggah.';
      let expectPart: number | undefined;
      let expectOff: number | undefined;
      try {
        const j = JSON.parse(xhr.responseText) as { error?: { code?: string; message?: string; expectPart?: unknown; expectOff?: unknown } };
        if (j?.error?.code) code = j.error.code;
        if (j?.error?.message) message = j.error.message;
        if (typeof j?.error?.expectPart === 'number') expectPart = j.error.expectPart;
        if (typeof j?.error?.expectOff === 'number') expectOff = j.error.expectOff;
      } catch { /* respons bukan JSON */ }
      reject(new ApiError(xhr.status, code, message, { expectPart, expectOff }));
    };
    xhr.onerror = () => reject(new ApiError(0, 'network', typeof navigator !== 'undefined' && navigator.onLine === false
      ? 'Sedang offline — berkas aman di perangkat dan akan diunggah otomatis saat tersambung.' // R70
      : 'Tidak dapat terhubung ke server.'));
    xhr.ontimeout = () => reject(new ApiError(0, 'network', 'Waktu habis saat mengunggah bongkah. Akan dicoba lagi.'));
    xhr.send(data);
  });
}

export interface Storage { quotaBytes: number; usedBytes: number; reservedBytes: number; availableBytes: number }

/** R63: status gerbang perangkat (nama sah + PWA terpasang). pass=false => mode
 *  terbatas (galeri kabur, tulis dimatikan server, sesi berbatas `deadline`). */
export interface GateInfo { pass: boolean; state: 'legacy' | 'ok' | 'pending'; nameOk: boolean; pwaOk: boolean; deadline: number }

export interface ReserveBody {
  photoId: string; size: number; mime: string; filename: string; childName: string;
  className: string; activityName: string; note?: string;
  extraNames?: string[]; // R47: foto bersama
  capturedAt: number; savedAt: number;
  sha256?: string; deviceId: string; deviceLabel: string; kind: 'photo' | 'video' | 'audio'; // Rilis 20: + audio
  chunked?: boolean; // R81: video besar diunggah berkelah
}

export const api = {
  session: () => call<{ account: Account; gate?: GateInfo }>('GET', '/api/auth/session'),
  activate: (b: { name: string; bootstrapPin: string; newPin: string; device?: string; deviceId?: string; deviceName?: string; pwaInstalled?: boolean }) => call<{ account: Account; gate: GateInfo }>('POST', '/api/auth/activate', b), // R42: + device; R44: + deviceId; R63: + deviceName/pwaInstalled + gate
  login: (b: { code: string; pin: string; device?: string; deviceId?: string; deviceName?: string; pwaInstalled?: boolean }) => call<{ account: Account; gate: GateInfo }>('POST', '/api/auth/login', b), // R42: + device; R44: + deviceId; R63: + deviceName/pwaInstalled + gate
  logout: () => call<{ ok: true }>('POST', '/api/auth/logout', {}),
  // R63: gerbang perangkat — status & lapor kemajuan (nama / PWA terpasang)
  deviceGate: () => call<{ gate: GateInfo }>('GET', '/api/device/gate'),
  deviceGateReport: (b: { deviceName: string; pwaInstalled: boolean }) => call<{ gate: GateInfo }>('POST', '/api/device/gate', b),
  changePin: (b: { currentPin: string; newPin: string }) => call<{ ok: true }>('POST', '/api/auth/change-pin', b),
  storage: () => call<Storage>('GET', '/api/account/storage'),
  children: () => call<{ children: { id: string; name: string; className: string }[] }>('GET', '/api/children'),
  addChild: (b: { id: string; name: string; className: string }) => call('POST', '/api/children', b),
  delChild: (id: string) => call('DELETE', `/api/children/${id}`),
  activities: () => call<{ activities: { id: string; name: string }[] }>('GET', '/api/activities'),
  addActivity: (b: { id: string; name: string }) => call('POST', '/api/activities', b),
  delActivity: (id: string) => call('DELETE', `/api/activities/${id}`),
  projects: () => call<{ projects: { id: string; name: string; type: ProjectType; createdAt: number }[]; deviceRestricted?: boolean; capturePolicy?: string }>('GET', '/api/projects'), // R44: deviceRestricted; R49: capturePolicy ('' bebas | foto | video | blokir)
  addProject: (b: { id: string; name: string; type: ProjectType }) => call('POST', '/api/projects', b),
  delProject: (id: string) => call('DELETE', `/api/projects/${id}`),
  // R22: folder galeri
  listFolders: () => call<{ folders: FolderRec[] }>('GET', '/api/folders'),
  createFolder: (b: { name: string; parentId: string }) => call<{ folder: FolderRec }>('POST', '/api/folders', b),
  renameFolder: (id: string, name: string) => call<{ folder: FolderRec }>('PATCH', `/api/folders/${id}`, { name }),
  setFolderNote: (id: string, note: string) => call<{ folder: FolderRec }>('PATCH', `/api/folders/${id}`, { note }), // R59: catatan folder (sinkron semua perangkat)
  deleteFolder: (id: string) => call<{ ok: true; movedPhotos: number }>('DELETE', `/api/folders/${id}`),
  movePhotos: (b: { photoIds: string[]; folderId: string | null }) => call<{ ok: true; moved: number }>('POST', '/api/folders/move-photos', b),
  // R23: salin/tempel fisik (berkas BARU — bukan pindah)
  copyPhotos: (b: { photoIds: string[]; folderId: string | null }) => call<{ ok: true; created: string[]; failed: Array<{ id: string; code: string; message: string }> }>('POST', '/api/photos/copy', b),
  reserve: (b: ReserveBody) => call<{ status: 'reserved' | 'already_synced'; uploadId?: string }>('POST', '/api/uploads/reserve', b),
  putContent,
  putChunk, // R81: unggah berkelah — satu bongkah ≤ 10 MB
  finalize: (id: string) => call<{ status: string; dest?: 'vps' | 'emerg' }>('POST', `/api/uploads/${id}/finalize`, {}), // R103: dest = lokasi blob (ikon status galeri)
  cancel: (id: string) => call('POST', `/api/uploads/${id}/cancel`, {}),
  patchPhoto: (id: string, b: { childName: string; className: string; activityName: string; filename: string; note?: string; extraNames?: string[]; starred?: 0 | 1; archived?: 0 | 1 }) => call('PATCH', `/api/photos/${id}`, b), // R47: + extraNames; R50: + starred (favorit); R90: + archived (sampah)
  deletePhoto: (id: string) => call('DELETE', `/api/photos/${id}`),
  changes: (since: number, limit = 100) => call<{ changes: import('./merge').RemoteChange[]; cursor: number; more: boolean; head: number }>('GET', `/api/photos/changes?since=${since}&limit=${limit}`),
  putThumb: (id: string, data: Blob) => call('PUT', `/api/photos/${id}/thumb`, undefined, { data, mime: data.type || 'image/jpeg' }),
  // Remote shutter: kirim perintah jepret ke perangkat dalam mode Remote.
  // R55: Ruang Kendali (laptop) boleh membawa form anak/kelas/kegiatan;
  // balasan membawa id perintah untuk mem-poll pratinjau (precap).
  shutter: (b?: { childName?: string | null; childClass?: string | null; activity?: string | null }) => call<{ ok: true; id: string }>('POST', '/api/shutter', b ?? {}),
  // R53: pending membawa id perintah + form Ruang Kendali (null = jalur lama).
  shutterPending: () => call<{ pending: boolean; id?: string; childName?: string | null; childClass?: string | null; activity?: string | null }>('GET', '/api/shutter/pending'),
  shutterPrecap: (id: string, data: string) => call<{ ok: true; matched: boolean }>('POST', '/api/shutter/precap', { id, data }), // R53: pratinjau hasil jepret utk laptop
  shutterPrecapGet: (id: string) => call<{ precap: string }>('GET', `/api/shutter/precap?id=${encodeURIComponent(id)}`), // R55: laptop mem-poll pratinjau hasil jepretannya
  // R53/R54: live view (remote viewfinder) — bus sinyal + snapshot fallback.
  liveHello: (role: 'hp' | 'pc') => call<{ ok: true; hp_alive: boolean; pc_alive: boolean; snapshot_ts: number }>('POST', '/api/live/hello', { role }),
  liveSignal: (role: 'hp' | 'pc', kind: 'offer' | 'answer' | 'ice' | 'rate' | 'bye', payload: string) => call<{ ok: true }>('POST', '/api/live/signal', { role, kind, payload }),
  livePoll: (role: 'hp' | 'pc') => call<{ messages: { id: number; kind: string; payload: string }[]; hp_alive: boolean; pc_alive: boolean; snapshot_ts: number }>('GET', `/api/live/signal?role=${role}`),
  liveSnapshot: (data: string) => call<{ ok: true }>('POST', '/api/live/snapshot', { data }),
  liveSnapshotGet: () => call<{ ts: number; data: string; hp_alive: boolean; pc_alive: boolean }>('GET', '/api/live/snapshot'), // R55: laptop mem-poll frame CCTV terakhir (fallback)
  liveBye: () => call<{ ok: true }>('POST', '/api/live/bye', {}),
  fetchContent,
  fetchThumb,
};
R103EOF
echo "   [OK] src/lib/api.ts"
cat > src/lib/sync.ts <<'R103EOF'
import { backoffMs, MAX_ATTEMPTS } from '../../shared/backoff';
import { api, ApiError } from './api';
import { getBlob, deleteBlob } from './blobstore';
import { awaitUpgrade } from './photoupgrade'; // R102: draf instan → pastikan versi tajam sebelum kirim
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
    await awaitUpgrade(rec.id); // R102: tunggu versi tajam bila masih diproses — jangan kirim frame pratinjau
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
    let fin: { dest?: 'vps' | 'emerg' } | undefined; // R103: jawaban finalize — lokasi blob (gudang vs R2 darurat)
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
        fin = await api.finalize(uploadId); // R103: bawa lokasi blob (dest) utk ikon status galeri
      }
      // R103: catat lokasi blob (gudang lembaga vs R2 darurat) — dipakai ikon status galeri
      const extra: Partial<PhotoRec> = { syncedAt: Date.now(), lastError: undefined, sha256: sha };
      if (fin?.dest === 'vps' || fin?.dest === 'emerg') extra.mediaDest = fin.dest;
      await save(cur, 'synced', extra);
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
R103EOF
echo "   [OK] src/lib/sync.ts"
cat > src/lib/settings.ts <<'R103EOF'
// R98: QUICK LOOK TAHAN 2,5 DTK (cincin progres 1→2,5 dtk; lepas dini = menu klik-kanan; tahan penuh = pratinjau + aksi cepat yang sama dengan menu) + SIMPAN PARALEL (internal Ocami + unduh otomatis ke perangkat — BARU src/lib/parallelsave.ts, kait di saveDraft, pilihan seksi baru Pengaturan) + KEYBOARD KOKOH (inputmode=none dipaksa ulang lewat MutationObserver-atribut + netralisasi pra-fokus pointerdown; type date/time kini non-teks; contenteditable ikut dinetralkan) + TINGGI KEYBOARD & MODE APUNG (localStorage sl.kbdpref; berlaku juga papan angka/PIN; seksi baru Pengaturan). tests/quicklook.test.ts ditulis ulang + BARU tests/r98-lapangan.test.ts. Versi 2.92 → 2.94.
export const APP_VERSION = '2.97'; // R103: NAV PILL 5 TOMBOL (Galeri-Project-Kamera-Pengaturan-WorkSpace, default Galeri) + IKON STATUS SIMPAN ala WhatsApp (✓✓ perangkat+cloud / awan R2 / server gudang / panah unggah) + kartu Pengaturan dirapikan + strip aksi galeri bergeser + indikator offline pulsing di samping PRO. Sebelumnya R95: "GANTI WORKSPACE + REM SINKRON + BAGIKAN KE OCAMI" (3 permintaan staf lapangan 2026-11-23, tanpa perubahan D1): (A) GANTI WORKSPACE TANPA KELUAR (Pengaturan->Akun): BARU src/lib/workspaces.ts — daftar workspace per HP (localStorage sl.wslist; kode+nama saja, PIN TIDAK PERNAH disimpan); pindah = login senyap workspace tujuan (PIN tujuan ditanya sekali) lalu sesi baru + gerbang perangkat TETAP lolos (registrasi R63 melekat device_id, bukan akun); pengaman anti-bocor: uploadOne menolak draf accountId<>sesi aktif + tombol Pindah menunggu unggahan berjalan selesai; draf lama aman (IndexedDB per-account). (B) REM SINKRONISASI (Pengaturan->Jaringan; localStorage sl.syncspeed): BARU src/lib/syncspeed.ts — Penuh/Sedang (plus-minus 96 KB/s, bongkah 384 KB + jeda antar-item 1,5 dtk)/Lambat (plus-minus 24 KB/s, bongkah 128 KB + jeda 8 dtk)/Berhenti (nol trafik — kick/run berhenti total, antrean aman, banner global ala offline R70); applySpeedCap murni memperketat uploadPlan R81/R86; putChunked stopCheck -> SyncPausedError -> item kembali ke antrean UTUH; setSpeedKick -> rem dilepas langsung lanjut. (C) BAGIKAN KE OCAMI (Android share target): manifest /api/branding/manifest + share_target (POST /share-inbox multipart, media image/*+video/*); sw.js v+1 menangkap POST -> simpan cache sl-share-inbox (maks 30, kunci share-000.., nama di header x-sl-name) -> redirect 303 ke '/'; BARU src/lib/shareinbox.ts; App.tsx deteksi kotak masuk -> buka Galeri; GalleryScreen onUpload direfaktor jadi importFiles (dipakai 2 pintu) -> jalur impor lama utuh (HEIC R52, kompresi video R40, review penamaan). Versi 2.91 -> 2.92. SW naik versi (share handler). BARU tests/r95-lapangan.test.ts. // R94: HOTFIX admin SMART — string confirm terpotong baris di JS inline (SyntaxError) mematikan SEMUA tombol tab SMART; + gerbang scripts/check-inline-js.mjs (pra-deploy & live). R90: "SAMPAH FOTO + EKSPOR XLSX" (paritas ocami — audit #3 2026-11-20: dua fitur kategori-B yang benar-benar hilang; verdict "login_events/audit log TIDAK" ternyata false negative — tabel login_log & audit_events sudah ada & terpakai). (A) SAMPAH (soft delete): D1 0020 photos.archived 0|1 (additif, DEFAULT 0 — tak ada foto lama yang berubah); PATCH /api/photos/:id menerima archived (pola starred R50); trigger photos_upd otomatis menulis photo_changes sehingga SEMUA perangkat menyembunyikan/memulihkan bersamaan (feed membawa archived); GET /api/photos ?archived=1 untuk tampilan Sampah; klien: PhotoRec.archived + mergeRemote hasArchived (pola hasStarred R50) + setArchived/bulkArchive (pola toggleStar/bulkStar R50) + galeri: chip Saring → Sampah, banner Sampah, menu konteks (Masukkan ke Sampah / Pulihkan / Hapus permanen), tombol arsip di Detail, tombol massal di mode Pilih; item sampah tetap tersimpan (berkas + kuota utuh), dikecualikan dari kolase/potong latar/hitungan folder/tautan folder. (B) EKSPOR XLSX: BARU src/lib/xlsx.ts — pembangun .xlsx SUNGGUHAN tanpa dependensi baru (wadah ZIP dipakai ulang dari zip.ts; inline string + angka + kepala tebal via styles.xml + lebar kolom) — dipasang di dasbor admin (laporan workspace + percobaan masuk) berdampingan dengan CSV R51. BARU tests/r90-sampah.test.ts + tests/r90-xlsx.test.ts. Versi 2.86 → 2.87. Tanpa perubahan manifest/ikon/SW/scope. R89: "SUNTING VIDEO DI SEMUA PERANGKAT" (permintaan 2026-11-18: "kasih fitur edit video seperti rotate/cropping seperti foto editor" — fitur R41 TERNYATA sudah ada lengkap: putar/balik/luruskan/pangkas rasio/warna/ukuran, tapi menu R57 disembunyikan TOTAL bila probe H.264 WebCodecs format 'avc' gagal; banyak enkoder hardware Android hanya menerima 'annexb' → pengguna tak pernah melihat fiturnya). FIX 3 LAPIS: (1) probe 'avc'→'annexb' + konversi murni Annex-B→AVCC (splitAnnexbNalus/annexbSampleToAvcc/buildAvcC/avccFromAnnexbSamples — avcC dirakit dari SPS/PPS in-band keyframe) sehingga jalur cepat WebCodecs terbuka di lebih banyak perangkat; (2) BARU encodeVideoEditRealtime — mesin MediaRecorder: canvas.captureStream(30) + suara via MediaElementSource→MediaStreamDestination (tak terdengar keras), mime dinegosiasi MP4→WebM, proses ± selama durasi video, DIBATALKAN lewat AbortSignal — editor jalan di perangkat TANPA WebCodecs sekalipun; (3) menu Sunting video (strip ikon + menu konteks + panel) tampil bila ada salah satu mesin — penyembunyian total R57 dicabut; konversi WebM→MP4 digerbangkan recorderMp4Supported; tombol BATAL tampil saat menyandi (kedua mesin); saveEditedVideo sadar-mime (ekstensi .webm + PhotoRec.mime untuk badge R58). BARU tests/r89-videoedit.test.ts (25 uji). Tanpa perubahan manifest/ikon/SW/scope. R88: "WYSIWYG TERJAMIN — hasil = pratinjau, PASTI" (lapangan 2026-11-18, keluhan KE-3: "pas moto tiba-tiba zoom sendiri, padahal preview wide/luas" — R86+R87 terpasang & tetap salah di perangkat itu). AKAR SEBENARNYA: still resolusi-tinggi (ImageCapture.takePhoto / bump R75) TIDAK selalu memuat bidangan pratinjau sebagai potongan-tengah — HAL sebagian perangkat memberi crop/FOV LEBIH SEMPIT ke jalur still; dimensi tak bisa membuktikan FOV, R86/R87 memotong still TANPA verifikasi isi. FIX: (1) BASE DULU — konten bidangan digrab dari frame pratinjau SEBELUM still (momen tombol rana; geometri terjamin by construction); (2) VERIFIKASI ISI — BARU src/camera/wysiwyg.ts (murni, 11 uji): pencocokan template NCC tahan rotasi 90/180/270 + skala + perubahan terang, 4 tahap (kasar per rotasi×skala → halus → presisi → verifikasi sel 3×3 + kekhasan puncak) mencari ISI bidangan di dalam still — TERBUKTI → still dipotong lewat rect terverifikasi (resolusi tinggi + geometri pratinjau PERSIS); TIDAK terbukti (FOV still lebih sempit dsb.) → BASE yang disimpan — hasil TIDAK PERNAH lebih sempit dari pratinjau lagi; (3) createImageBitmap eksplisit imageOrientation:'from-image' (EXIF); jalan dua-tahap R87 hanya bila still = frame stream itu sendiri (dimensi identik). ~360ms per jepretan di ukuran produksi. BARU tests/r88-wysiwyg-match.test.ts (11 uji). Tanpa perubahan manifest/ikon/SW/scope. R87: "HASIL MENYEMPIT PADAHAL PRATINJAU LUAS" (lapangan 2026-11-18: viewfinder 6 anak, hasil 4 = potongan tengah ~60%; AKAR = rasio PRO 4:3 tersimpan — satu cerita dgn keluhan "landscape" kemarin: pra-R86 still melintang + crop 4:3 = no-op → hasil landscape; R86 hasil tegak benar tapi crop 3:4 memotong 38% lebar; masalah sesungguhnya pratinjau tak pernah menunjukkan batas rasio). FIX: (1) PANDUAN RASIO aspectGuideRect — area luar bingkai digelapkan + bingkai putih, sadar-orientasi, tampil juga lanskap; (2) CHIP RASIO aspectchip di kolom rana — ketuk ganti Bebas/4:3/16:9/1:1 tanpa buka PRO; (3) WYSIWYG DUA-TAHAP wysiwygCropRect — still dipotong ke aspek STREAM dulu baru aspek bidangan (still 4:3 + stream 16:9 dsb. kini potongan pratinjau PERSIS, dulu lebih luas); (4) PENJAGA ORIENTASI bumpFlippedOrientation — perangkat yang membalik frame potret↔melintang saat resolusi tinggi: bump dibatalkan + tunggu pemulihan + frame pratinjau (still tak pernah terputar). BARU tests/r87-wysiwyg.test.ts (11 uji). Tanpa perubahan manifest/ikon/SW/scope. R86: 4 MASUKAN LAPANGAN: (A) pil FOTO & VIDEO DIPISAH jadi dua pil terpisah KIRI-KANAN baris bawah pratinjau (coretan merah pengguna: "rawan salah pencet"), lanskap tetap terpisah renggang di atas-tengah, semua tema; (B) BUG "foto posisi tegak hasilnya melintang": capture/grabFrame kini WYSIWYG — kanvas still dipotong ke bidangan pratinjau object-fit:cover (coverCrop+coverRect), cropRect SADAR-ORIENTASI (kanvas tegak + 4:3 = 3:4 tegak, bukan potongan melintang), jalur native tak disentuh; (C) meter puncak video jadi PIL RAMPING 112×40 senada tombol Frame (peakLayout 12 segmen, label kecil); (D) "sendat setelah memfoto": unggah otomatis DITUNDA 12 dtk pasca-jepret (noteCapture di saveDraft) lalu DIBATASI ±200 KB/s selama layar kamera terbuka (uploadPlan bongkah 512 KB + jeda; rute berkelah R81 dibuka utk semua jenis di worker; tarik metadata diberi jeda) — kamera tertutup/tersembunyi = kecepatan penuh. BARU tests/r86-lapangan.test.ts (20 uji). Tanpa perubahan manifest/ikon/SW/scope. R85: ROMBAK UI KAMERA (4 keluhan lapangan): (A) pil zoom 1×/2× pindah ke DALAM pratinjau di atas modepill — dulu menumpuk di kolom rana & menimpa toggle FOTO/VIDEO; (B) sudut kiri-atas jadi kolom tunggal: prochip 12px → histchip 52px → banner project 56/110px → draf 108/162px, tombol ⓘ .preinfo turun ke 52px (dulu SEJAJAR prochip → info project tertutup); (C) panel PRO portrait dirombak: sheet besar → DOCK IKON 4×4 kompak (.prodock/.pdico) — ketuk = langsung ganti nilai, EV/ISO/WB/fokus/preset/watermark/kemampuan buka modal kecil (.prosub), pola .landpro; pil zoom sadar-rentang persen (quickZoomSteps/zoomStepActive); (D) BUG "kamera zoom sendiri setelah foto di project autosave & tak bisa balik": photoBumpTarget kini MENJAGA RASIO pratinjau (curH) — crop pemulihan perangkat tak menggeser bidangan; restoreAfterBump verifikasi lebar trek (bumpRestoreStuck) + penyelamatan buka-ulang sesi rate-limit 10 dtk (setNonce — persis "buka Galeri lalu balik") + fallback ukuran dari elemen video bila getSettings kosong. BARU tests/r85-procam.test.ts (16 uji). Tanpa perubahan manifest/ikon/SW/scope. R84: higien PWA — lingkup uji permanen (vitest.config.ts, akar bug R83-B) + 369 berkas & 7 direktori cadangan .rNN/.bak/.ui1 dipindah ke scripts/patch-backups/ (pohon src/ bersih). R83 (PWA): album publik r2_key + _headers immutable /assets/* + maskable statis + SW v18. R82-apk Tahap 11: KETERANGAN PROJECT TIDAK MENIMPA LAGI — keluhan pengguna: next-banner "Pilih data anak & judul kegiatan…" (dulu bawah pratinjau) menimpa FOTO/VIDEO (modepill) & pil zoom 1×/2×. PERBAIKAN: next-banner pindah ke ATAS pratinjau (top 12px; hist aktif → top 66px di bawah chip hist), draft-banner ditumpuk di bawahnya (74px/128px), TOMBOL SEMBUNYIKAN (chevron) di ujung banner → banner hilang digantikan tombol INFO transparan (.preinfo, kiri-atas, ikon ⓘ) untuk memunculkan lagi; status hide persist localStorage 'ncam.preCapHide' per perangkat; mode camfull (Tahap 10) → banner berhenti sebelum gear ⚙ (right 62px+safe-area). APP_VERSION 2.78→2.79. R82-apk Tahap 10: TAB KAMERA FULLSCREEN (immersif) di PWA & APK — kelas .camfull di root .app saat nav.screen==='camera' (BUKAN position:fixed — rapuh thd transform animasi .scr-enter): sembunyikan sidebar, nav bawah (.bnav), banner pasang PWA, bar atas & infobar kamera; padding-top app = 0 sehingga pratinjau mengisi seluruh layar sampai bawah; satu-satunya jalan ke Pengaturan = gear melayang (.cam-gear, kanan-atas, safe-area-top, latar gelap transparan) di kedua render portrait (native-full sheet & kamera pratinjau; tidak di lanskap). CSS @media ≤959.98px (ambang .bnav). APP_VERSION 2.77→2.78. R82-apk Tahap 9: UI KAMERA ONE UI di web & native (screenshot Samsung dari pengguna): WEB — modepill jadi teks polos terang/redup (tanpa pil gelap) pindah ke bawah pratinjau ala "Photo | More", rana jadi ring putih ala kamera bawaan (video/rekam tetap merah), pil zoom cepat 1×/2× di atas rana (tampil bila zoomRange.max ≥ 2, sinkron dgn cubit, applyZoom) portrait & lanskap; banner draf kembali ke atas. NATIVE — layar kamera full native dirancang ulang: bar atas hanya ✕ (lampu & ganti kamera pindah bawah), baris pil zoom 1×/2× tengah (observer ZoomState menyorot pil & menyembunyikan 2× bila lensa tak sanggup; setZoomTo mengisi userZoom agar resetAfterCapture konsisten), mode teks FOTO|VIDEO dgn switchKind() — ganti mode langsung di layar native + rebind use-case (ditolak saat merekam; inti rana merah/mengecil saat video/rekam via updateShutterLook), thumbnail jepretan terakhir kiri-bawah (SharedPreferences 'ncam.lastPhoto', decode 128px, bulat), bukaFull ikut r.kind (mode pilihan di layar native menang atas kind tombol pembuka). APP_VERSION 2.76→2.77. R78: OPTIMASI PERFORMA PWA — code splitting per layar (Gallery/Lists/Review/Settings/ControlRoom/ControlRoom lazy, Camera+Auth tetap eager), vendor manualChunks (react dsb cacheable terpisah), fast path pencarian (indeks teks per pool + cache fuzzy per token + editDistance banded di shared/validation.ts) — startup JS 755→382 KB, ketikan pencarian 10.000 foto 290→27 ms. R77i: HOTFIX LAPANGAN APK#5 vc5 ("viewfinder abu-abu, hasil foto ada" + "rekaman kosong", kamera depan & belakang sama — GALAXY NOTE20 ULTRA): akar = BALAPAN open() vs ResizeObserver — rect pratinjau pertama tiba di setFrame() SEBELUM PreviewView dibuat Java (dibuang), open() selesai dgn frame=null → PreviewView GONE 0×0 selamanya → permukaan tak pernah terpasang → sesi CameraX tak mengalir penuh (lubang transparan DOM memperlihatkan latar WebView = abu-abu; event Start perekam tak pernah datang → stopRec dijawab none → "Rekaman kosong"; foto tetap jalan krn ImageCapture tak butuh permukaan preview). FIX JAVA NativeCamPlugin: (1) PreviewView VISIBLE berukuran batas-WebView SEJAK diciptakan — permukaan terpasang saat bind, tak bergantung setFrame (WebView tetap pekat sampai frame tiba, tanpa kilat); (2) hideOverlay cukup pulihkan WebView pekat (GONE+0×0 dulu membunuh permukaan + rekonfigurasi sesi); (3) fallback otomatis: streamState masih IDLE 3 dtk setelah frame dipasang → PreviewView dipindah KE DEPAN WebView (setFrame menjawab above=true, sekali per sesi hidup plugin — kamera tetap terlihat di perangkat yang tak merender TextureView di belakang WebView transparan); (4) stopRec: rekaman ADA (walau Start belum tiba) dihentikan & tunggu Finalize — dulu dijawab none mentah (akar langsung "Rekaman kosong"); (5) startRec gagal dgn audio → retry sekali TANPA audio (HAL pemilih kombow); (6) generation counter event rekaman (Finalize basi tak menabrak take baru) + penanda build utk verifikasi dex. FIX WEB: CameraScreen kirim ulang rect saat status 'live' (menutup race), tangani jawaban above (lepas kelas natcam), toast "Rekaman kosong" kini menyebut ALASAN (perekam tidak pernah aktif / galat / 0 byte — diagnosa lapangan berdata); useCamera simpan hasil stopRec utk toast itu; app.css: html.natcam ikut transparan (latar kanvas dulu mewarisi body). Browser/PWA: NOL perubahan perilaku (semua di balik gerbang nativeCamOk()). R77a: PERBAIKAN 3 BUG LAPANGAN APK#4 (v2.74-r76): (1) UI TERTUTUP PRAATINJAU — PreviewView kini DI BELAKANG WebView (addView indeks 0 + WebView transparan + jendela DOM html.natcam; bringToFront dicabut) — semua kontrol web terlihat & tersentuh DI ATAS pratinjau; (2) VIDEO LANGSUNG BERHENTI/BUSY — tiga akar: poller JS mematikan rekaman baru sebelum event Start CameraX tiba (kini recTickDecision dgn grace 4 dtk + seenStart), open beruntun ditolak busy (kini ANTREAN dua sisi: natSessionQ JS + openQueue Java — pindah kamera cepat / keluar-masuk layar / jeda rekam suara aman; close-dobel basi dihapus — dulu membunuh sesi pengganti), rekaman basi menggantung aktifRecording (kini dibersihkan di startRec & fallback 4 dtk stopRec) + videoSupported kini dibaca JUJUR (videoOk — pil VIDEO dilumpuhkan dgn pesan jelas; Java: tangga fallback FHD→HD sebelum nyerah); (3) MIKROFON — izin RECORD_AUDIO kini diminta saat open kamera + metode ensureMic sebelum rekam suara (dialog Android di momen tepat), pesan izin-ditolak ala APLIKASI (bukan pengaturan Chrome), rekam video tanpa-suara diberi tahu jujur saat merekam. R76: KAMERA FULL NATIVE (permintaan pengguna: "malah nggak bisa record video sama foto" di APK — jalur WebView tak andal): BARU plugin Android NativeCam (Java/CameraX, dipasang blok R76-APK) + BARU src/lib/nativecam.ts (jembatan tanpa dependensi @capacitor/*, pola global Capacitor R72) + MODIF useCamera (backend native dgn API publik sama: open/close per facing/nonce, jepret still sensor cap 4096x3072 via readChunk per-bongkah, rekam MP4 H.264+AAC bitrate ladder profil A/B/C + watchdog 78MB/3mnt DUA LAPIS native+JS + auto-SIMPAN take yang berhenti otomatis — jalur web lama membuangnya diam-diam, web tak diubah), CameraScreen (overlay pratinjau native mengikuti rect <video> via ResizeObserver + ketukan tembus ke WebView, await startRec, fokus titik ketuk, pesan izin-ditolak ala aplikasi, LiveCast native = snapshot CCTV dari PreviewView — P2P WebRTC memang mustahil tanpa MediaStream, laptop otomatis fallback), livecast (param grab utk snapshot jalur native). Browser/PWA: NOL perubahan perilaku (jalur getUserMedia R75 utuh; semua gerbang nativeCamOk()). R75: KUALITAS KAMERA (opsi A — analisis pengguna: "resolusi kamera/video tidak se asli native padahal sudah APK"): FOTO — capture() kini lewat stillCanvas() 3 jalur KUALITAS KAMERA (opsi A — analisis pengguna: "resolusi kamera/video tidak se asli native padahal sudah APK"): FOTO — capture() kini lewat stillCanvas() 3 jalur: (a) ImageCapture hanya bila kemampuan foto >=3200px (still sensor penuh — dulu diterima apa adanya walau hasil sekecil pratinjau), (b) BARU: bump momen-jepret — trek dinaikkan sesaat ke resolusi foto maksimum perangkat (photoBumpTarget, cap 4096x3072) -> tunggu frame berukuran baru (maks 900ms) -> ambil -> pulihkan pratinjau+torch+zoom (restoreAfterBump) — jalur utama di WebView Capacitor tempat ImageCapture sering tak tersedia (akar foto 1080p di APK), (c) fallback frame pratinjau (perilaku lama); VIDEO — mode video kini 1080p utk perangkat kuat + tier "Asli" (videoStartSize; dulu SELALU 720p — akar video tampak jauh di bawah native), bitrate tier Asli naik: profil A 4->6 Mbps, B 5->8 (C & tier kompresi tak disentuh — tuas penyimpanan admin); gubernur performa R69 dijeda saat bump (capBusyRef — CameraScreen tak mensampel frame beku). R74b: HOTFIX LOGIN APK — lapisan kedua origin: assertSameOrigin (cek CSRF worker) kini mengizinkan PERSIS origin shell native (https://localhost dkk) utk permintaan tulis — akar bug APK #2 "Permintaan ditolak." (403 bad_origin) saat login; lapisan CORS R74 sudah benar tapi lapisan ini terlupa disesuaikan; situs web lain tetap ditolak; web/PWA nol perubahan perilaku (hanya nomor versi). APK #2 (aset v2.71) TIDAK perlu dibangun ulang — perbaikan murni sisi server. BARU tests/native-origin.test.ts (9 uji: origin native lolos, asing/tanpa-origin/rusak ditolak, GET tetap bebas, ALLOWED_HOSTS dihormati). R74: KONEKTIVITAS NATIVE — APK kini bisa login (laporan lapangan APK #1: login gagal "Cannot read properties of null (reading 'gate')" karena path relatif di WebView Capacitor dijawab server lokal, bukan API; nama launcher juga masih 'Sekolah Lens' padahal branding admin sudah diganti): BARU worker/src/cors.ts (CORS minimal HANYA utk origin shell native https://localhost — ACAO eksplisit + allow-credentials + preflight OPTIONS 204; browser/PWA nol berubah), MODIF worker/src/index.ts (CORS dipasang di seluruh /api termasuk jalur error), MODIF worker/src/auth.ts (cookie sesi SameSite=None bila Origin native — Strict utk web), MODIF src/lib/native.ts (NATIVE_API_BASE + apiUrl() + apiCredentials()), MODIF src/lib/api.ts (semua panggilan via apiUrl; kredensial include di APK; FIX call(): jawaban 2xx non-JSON kini ApiError 'network' berpesan ramah — bukan TypeError null lagi; 204 = undefined sah), MODIF src/lib/branding.ts + albums.ts + cutout.ts + denoise.ts (apiUrl), MODIF src/main.tsx (service worker dilewati saat native), MODIF src/screens/AuthScreen.tsx + src/lib/devicegate.ts (pwaInstalled = standalone || isNativeApp — APK dihitung aplikasi terpasang oleh gerbang perangkat R63), BARU tests/native-api.test.ts (6 uji). Nama launcher APK diambil dari branding admin saat build (blok build aftek). R72: FONDASI HYBRID NATIVE (tahap H, jalur disetujui pengguna: R72 fondasi -> R73 toolchain Android di server-build 8GB -> R74 konektivitas native -> APK): BARU src/lib/native.ts (isNativeApp() — satu-satunya deteksi APK via globalThis.Capacitor suntikan runtime; browser/PWA selalu false; nol dependensi, BELUM dipanggil siapa pun = perilaku PWA nol berubah), BARU capacitor.config.ts (data polos utk npx cap mulai R73 di server-build: appId id.lazismu.sekolahlens, appName 'Sekolah Lens', webDir dist, androidScheme https; tak diimpor, tsc tak memeriksanya), BARU tests/native.test.ts (4 uji). R71: DUAL PANE LUAS (OPSI B, permintaan pengguna): ambang dual pane galeri diturunkan 960->800px (dualpane.ts + blok @media app.css — satu sumber) sehingga HP besar saat mendatar (812-844px) & tablet besar tegak (810-834px) kini dapat panel Detail menempel di Galeri; kunci lanskap R67 dilepas HANYA utk Galeri bila lebar layar >=800px (keputusan murni landBlockActive di orient.ts, dipakai App.tsx via useDualPane; HP kecil lanskap <800px tetap kartu "putar tegak"; layar daftar/pengaturan/ulas/kendali & PC tak tersentuh sama sekali); panel .sheet tetap bisa digulir di layar pendek. R70: OFFLINE RAPI — service worker v17: app shell ('/' & '/admin') disegarkan otomatis (install + tiap navigasi sukses di-throttle 30 menit + ketukan halaman), html baru hanya dipasang bila semua asetnya siap (membasmi layar kosong & rollback diam-diam ke build purba saat offline), fallback navigasi per-path (/admin -> admin; jalur lain -> halaman offline jujur), aset build lama dipangkas + URL berquery tak pernah disimpan (cache tak lagi menumpuk), ikon/manifest/nama aplikasi kini bisa offline; banner offline global satu baris (data aman di perangkat, sinkron otomatis); toast anti-banjir (pesan identik tak menumpuk, maks 4); pesan error jaringan jujur saat offline; sel galeri foto cloud tanpa pratinjau tampil kartu 'Di cloud' yang rapi. R69: GUBERNUR PERFORMA kamera (laporan tim lapangan: pratinjau patah-patah/ngelag di HP menengah-bawah saat acara outdoor) — badai re-render dibasmi: waterpass digerbang 100ms+geser 0,5 derajat (dulu setTilt di laju sensor 60Hz me-render ulang seluruh layar), jam perekam jadi RecClock baca-ref (dulu setState 250ms selama merekam); buffer analisis bingkai (kanvas statistik + Float32Array) dipakai ulang tanpa alokasi baru tiap 260ms; HP lemah memulai pratinjau 720p (foto tetap upaya resolusi penuh via ImageCapture); gubernur fps otomatis: analisis dilambatkan 520ms lalu pratinjau diturunkan 720p bila tetap berat — dijeda selama merekam, pemulihan tanpa flip-flop. R68: rel alat kamera lanskap (lampu/grid/info/PRO) pindah ke POJOK KIRI ATAS; rana tetap kanan-bawah; menu PRO lanskap = IKON-SAJA 3×3 tanpa teks (nilai = lencana kecil; teks penuh menunggu tegak) — permintaan pengguna: biar enak dilihat & tak mengganggu UI lanskap yang kecil. R67: mode lanskap ringkas — lanskap HP/tablet sentuh HANYA untuk memotret: layar Kamera tampil dengan tombol penting saja (rana, pilihan Foto/Video, grid, lampu, tombol info + dialog penjelas), SEMUA layar lain (galeri/daftar/pengaturan/ulas/kendali) diganti kartu "putar HP ke posisi tegak" + tombol Buka Kamera; nav bawah & sidebar disembunyikan saat mendatar; PC/laptop & posisi tegak tak tersentuh; menggantikan R65 (kunci galeri + lencana gembok) dan R66 (perapian tata letak lanskap kamera) yang dicabut kembali ke basis. R64: super admin lintas workspace (tab Media di /admin: satu akun super [admins.super, D1 0019, dibuat via make-super-admin.mjs] dapat melihat media semua workspace + menyalin lintas workspace scope EVERYTHING — berkas fisik baru di tujuan, kuota tujuan; admin biasa tetap tak bisa lihat media). R63: gerbang perangkat (perangkat BARU wajib: nama perangkat sah + PWA terpasang sebelum boleh menulis; selama belum: galeri thumbnail kabur + semua rute tulis 403 + sesi tamu 3 menit; perangkat lama dikecualikan; worker-side D1 0018 device_gate + sessions.gate_ok/gate_deadline). R62: keyboard dalam aplikasi (QWERTY+angka+simbol dasar via inputmode=none + papan overlay — viewport tak bergeser saat mengetik di Android; kolom numerik jadi papan PIN; PC tetap keyboard fisik; ↵=Enter, Selesai=tutup, ⌫ tahan=hapus berulang). R61: rasa native (zoom halaman browser dimatikan: pan-x/pan-y + meta + blok gesture Safari/ctrl-roda) + zoom gestural media Detail (pinch 2 jari, geser saat zoom, ketuk-dua-kali 1x↔2,5x, roda mouse, tombol +/−); usap antar-item tetap jalan saat belum zoom. R60: dual pane galeri (layar lebar ≥960px): Detail foto jadi panel kanan menempel — kisi galeri di kiri tetap hidup (klik kartu lain = item berganti, panah ‹› tetap jalan), kartu/baris aktif disorot; HP & tablet tegak tak berubah. 2.57 = R59: Quick Look (tahan kartu foto 0,4 dtk = pratinjau besar, 1 dtk = menu konteks — kini bisa juga di iPhone) + catatan folder (server D1 0017, strip + dialog sunting, tampil di semua perangkat); 2.56 = R58: lencana format MP4/WebM (grid/tabel/Detail), catatan jujur WebM + tombol Konversi ke MP4 (salinan baru _mp4, WebCodecs, hanya di perangkat sanggup); 2.55 = R57: UI ringkas masukan staf (kartu folder mendatar + elipsis, tombol folder/simpan ikon-saja, nama file di kepala Detail + info (i), editor+unduh 2 kolom, alat video jadi strip ikon, panah ‹› + usap antar item, meter puncak L/R saat rekam video, gelombang timeline saat rekam suara, menu sunting video disembunyikan di perangkat tanpa H.264); 2.54 = R56: PUTAR & BALIK ikon, cari di samping judul, mic di kamera + kamera mati saat rekam suara; 2.53 = R55: Ruang Kendali laptop; 2.52 = R54: mode siar HP; 2.51 = R52: HEIC + kolase + A4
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
const DEFAULT_AI: AiModules = { cutout: true, denoise: true, ocr: false, smart: false, twins: false, labels: false };
/** Daftar modul utk layar Pengaturan (urutan tampil); desc jujur soal titik pancang & biaya. */
export const AI_MODULE_META: { key: AiKey; label: string; desc: string }[] = [
  { key: 'cutout', label: 'Potong latar', desc: 'Salinan foto baru dengan latar transparan — menu tiap foto & pilihan massal di galeri.' },
  { key: 'denoise', label: 'Bersihkan suara', desc: 'Redam derau audio/video jadi salinan WAV bersih — panel Detail media.' },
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
}
const KEY = 'sl.settings';

const GRID_OPTS: GridOpt[] = ['off', 'thirds', 'golden', 'center', 'level'];
const ASPECT_OPTS: AspectOpt[] = ['free', '4:3', '16:9', '1:1'];

export const DEFAULT_PRO: ProSettings = {
  grid: 'off', timer: 0, aspect: 'free', histogram: false, peaking: false, expo: true,
  ev: null, iso: null, wbK: null, preset: 'standar', custom: null,
  geo: false, wmOn: false, watermark: '', camTheme: 'focas',
};

const DEFAULTS: Settings = { theme: 'dark', facing: 'environment', grid: false, activityName: '', lastCode: '', pendingChild: null, preCap: null, seq: true, pro: DEFAULT_PRO, ai: { ...DEFAULT_AI }, videoProfile: 'a', photoWebp: false, uiScale: 'normal', adminShortcut: false };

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
    const raw = __r99ai(JSON.parse(localStorage.getItem(KEY) || '{}'));
    return { ...DEFAULTS, ...raw, pro: sanitizePro(raw.pro), ai: sanitizeAi(raw.ai), videoProfile: sanitizeVideoProfile(raw.videoProfile), photoWebp: sanitizePhotoWebp(raw.photoWebp), preCap: sanitizePreCap(raw.preCap), uiScale: sanitizeUiScale(raw.uiScale), adminShortcut: sanitizeAdminShortcut(raw.adminShortcut) };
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
  try { return __r99ai(JSON.parse(localStorage.getItem(ACC) || 'null')); } catch { return null; }
};

// ---- Identitas perangkat ----
export interface DeviceIdentity { id: string; label: string }
const DKEY = 'sl.device';
export function loadDevice(): DeviceIdentity {
  try {
    const d = __r99ai(JSON.parse(localStorage.getItem(DKEY) || 'null'));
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

// R99: modul AI dipensiunkan (Baca teks/OCR, pencarian pintar, foto kembar,
// label pintar) — paksa mati saat setelan lama perangkat masih menyimpan true.
function __r99ai<T>(v: T): T {
  try {
    const o: any = v;
    const a: any = o ? (o.aiModules ?? o.ai) : null;
    if (a && typeof a === 'object') {
      for (const k of Object.keys(a)) {
        if (!/cutout|potong|denoise|bersih|suara/i.test(k)) a[k] = false;
      }
    }
  } catch { /* setelan tidak biasa — biarkan */ }
  return v;
}
R103EOF
echo "   [OK] src/lib/settings.ts"
cat > src/components/BottomNav.tsx <<'R103EOF'
// R103: NAV PILL 5 TOMBOL (permintaan pengguna 2026-12-01): Galeri · Project
// (dulu "Daftar") · KAMERA (tengah, menonjol ke atas) · Pengaturan · WorkSpace.
// Menu "Lainnya" DIHAPUS — isinya pindah: Pengaturan & WorkSpace jadi tombol
// sendiri; "Periksa pembaruan" + "Buka Halaman Admin" pindah ke layar
// Pengaturan. Nav kini PILL MENGAMBANG (app.css .bnav) + .bnav-space sebagai
// penahan ruang supaya konten yang digulir sampai bawah TIDAK PERNAH tertutup
// pil. Default aplikasi = Galeri (bukan Kamera) — diatur di App.tsx.
// Tombol WorkSpace membuka sheet pindah-workspace cepat (pola R100[2] WsQuick:
// PIN ditanya, login senyap via event 'sl-ws-switch' — PIN tidak pernah
// disimpan).
import { useState, useSyncExternalStore } from 'react';
import { Building2, Camera, FolderKanban, Images, Settings, Smartphone, X } from 'lucide-react';
import type { Account } from '../lib/types';
import { listSavedWs, type SavedWs } from '../lib/workspaces';
import { useAppName } from '../lib/branding';
import { dismissPwa, getPwaState, installApp, isPwaDismissed, subscribePwa } from '../lib/pwa';
import { WsQuick } from './WsQuick';

type NScreen = 'camera' | 'gallery' | 'lists' | 'settings';

export function BottomNav({ active, go, account }: {
  active: string; go: (s: NScreen) => void; account: Account;
}) {
  const pwa = useSyncExternalStore(subscribePwa, getPwaState);
  const [wsOpen, setWsOpen] = useState(false);
  const [bannerOff, setBannerOff] = useState(() => isPwaDismissed());
  const appName = useAppName();
  const showBanner = !bannerOff && !wsOpen && !pwa.standalone && pwa.canInstall;
  const lain = listSavedWs().filter((w) => w.code !== account.code);
  return (
    <>
      {showBanner && (
        <div className="pwabanner" role="status">
          <Smartphone size={20} aria-hidden="true" />
          <span style={{ flex: 1, minWidth: 0 }}>
            <b>Pasang {appName} di layar utama</b>
            <span className="hint">Layar penuh, dibuka cepat, tetap bisa offline.</span>
          </span>
          <button className="btn primary" onClick={() => { void installApp(); }}>Pasang</button>
          <button className="icon-btn" aria-label="Tutup saran pasang" onClick={() => { dismissPwa(); setBannerOff(true); }}><X size={16} /></button>
        </div>
      )}
      {/* R103: penahan ruang pil mengambang — konten bergulir berhenti SEBELUM pil, tidak tertutup */}
      <div className="bnav-space" aria-hidden="true" />
      <nav className="bnav" aria-label="Navigasi utama">
        <button className={'bnav-item' + (active === 'gallery' ? ' sel' : '')} onClick={() => go('gallery')}
          aria-current={active === 'gallery' ? 'page' : undefined}>
          <span className="bnav-ic"><Images size={21} /></span>
          <span>Galeri</span>
        </button>
        <button className={'bnav-item' + (active === 'lists' ? ' sel' : '')} onClick={() => go('lists')}
          aria-current={active === 'lists' ? 'page' : undefined}>
          <span className="bnav-ic"><FolderKanban size={21} /></span>
          <span>Project</span>
        </button>
        <button className={'bnav-item cam' + (active === 'camera' ? ' sel' : '')} onClick={() => go('camera')}
          aria-current={active === 'camera' ? 'page' : undefined} aria-label="Kamera — ambil foto & rekam video">
          <span className="bnav-ic"><Camera size={24} /></span>
          <span>Kamera</span>
        </button>
        <button className={'bnav-item' + (active === 'settings' ? ' sel' : '')} onClick={() => go('settings')}
          aria-current={active === 'settings' ? 'page' : undefined}>
          <span className="bnav-ic"><Settings size={21} /></span>
          <span>Pengaturan</span>
        </button>
        <button className={'bnav-item' + (wsOpen ? ' sel' : '')} onClick={() => setWsOpen(true)} aria-haspopup="dialog"
          aria-expanded={wsOpen} title={'Workspace: ' + account.name}>
          <span className="bnav-ic"><Building2 size={21} /></span>
          <span>WorkSpace</span>
        </button>
      </nav>
      {wsOpen && <WsSheet account={account} lain={lain} onClose={() => setWsOpen(false)} onSettings={() => { setWsOpen(false); go('settings'); }} />}
    </>
  );
}

/** R103: sheet pindah workspace — pintasan cepat dari pil navigasi.
 *  Daftar + PIN dari WsQuick (R100[2]); tombol "Kelola" membuka Pengaturan → Akun. */
function WsSheet({ account, lain, onClose, onSettings }: {
  account: Account; lain: SavedWs[]; onClose: () => void; onSettings: () => void;
}) {
  return (
    <div className="modal" onClick={onClose}>
      <div className="sheet" onClick={(e) => e.stopPropagation()}>
        <b>Pindah workspace</b>
        <div className="kv"><span>Sekarang</span><b>{account.name}</b></div>
        <div className="kv"><span>Kode</span><b>{account.code.slice(0, 4)}-{account.code.slice(4)}</b></div>
        <p className="fs-section">Workspace lain di perangkat ini</p>
        {lain.length > 0 ? (
          <WsQuick current={account.code} />
        ) : (
          <p className="hint">Belum ada workspace lain yang pernah dipakai di perangkat ini. Tambahkan lewat Pengaturan → Akun → Workspace lain.</p>
        )}
        <p className="hint">PIN workspace tujuan ditanya saat pindah dan tidak pernah disimpan. Foto workspace lama tetap aman di perangkat dan terunggah lagi setelah kembali.</p>
        <button className="btn block" style={{ marginTop: 8 }} onClick={onSettings}><Settings size={16} />Kelola daftar workspace</button>
        <button className="btn primary block" style={{ marginTop: 8 }} onClick={onClose}>Tutup</button>
      </div>
    </div>
  );
}
R103EOF
echo "   [OK] src/components/BottomNav.tsx"
cat > src/components/Sidebar.tsx <<'R103EOF'
// R48: sidebar laptop dikelompokkan ulang sesuai navigasi HP — item kerja
// harian (Kamera/Galeri/Daftar) di atas, PENGATURAN turun ke kelompok
// "Lainnya" di bawah dekat info akun (konsisten: satu bahasa di HP & laptop).
// UI1: pintasan "Admin" muncul di kelompok Lainnya bila saklar dinyalakan
// (Pengaturan → Tampilan) — khusus perangkat admin, staf tidak melihatnya.
import { Camera, Cctv, Images, ListTree, Settings, ShieldCheck } from 'lucide-react';
import type { Account } from '../lib/types';
import { loadDevice } from '../lib/settings';
import { useAppName } from '../lib/branding';

type Screen = 'camera' | 'gallery' | 'lists' | 'settings' | 'kendali';
const WORK: Array<[Screen, string, typeof Camera]> = [
  ['camera', 'Kamera', Camera],
  ['gallery', 'Galeri', Images],
  ['lists', 'Project', ListTree], // R103: "Daftar" berganti nama "Project" (sama dgn pil navigasi HP)
  ['kendali', 'Ruang Kendali', Cctv], // R55: live view + jepret remote dari laptop
];

/** Navigasi sisi kiri — hanya tampil di layar lebar (PC/laptop). HP memakai navigasi seperti sediakala. */
export function Sidebar({ active, go, account, adminShortcut }: { active: string; go: (s: Screen) => void; account: Account; adminShortcut?: boolean }) {
  const dev = loadDevice();
  const appName = useAppName();
  return (
    <aside className="sidebar">
      <span className="brand" title={appName}><i /><span className="brand-t">{appName.toUpperCase()}</span></span>
      <nav>
        {WORK.map(([k, label, Icon]) => (
          <button key={k} className={`snav ${active === k ? 'sel' : ''}`} onClick={() => go(k)} title={label}>
            <Icon size={20} /><span className="snav-l">{label}</span>
          </button>
        ))}
      </nav>
      <div style={{ marginTop: 'auto', display: 'flex', flexDirection: 'column', gap: 4 }}>
        <div className="fs-section" style={{ margin: '0 12px 2px' }}>Lainnya</div>
        <button className={`snav ${active === 'settings' ? 'sel' : ''}`} onClick={() => go('settings')} title="Pengaturan">
          <Settings size={20} /><span className="snav-l">Pengaturan</span>
        </button>
        {adminShortcut && (
          <button className="snav snav-admin" onClick={() => window.open('/admin', '_blank', 'noopener')} title="Halaman admin lembaga (tab baru)">
            <ShieldCheck size={20} /><span className="snav-l">Admin</span>
          </button>
        )}
        <div className="sfoot">
          <b className="sfname">{account.name}</b>
          <span className="hint sfcode">{account.code.slice(0, 4)}-{account.code.slice(4)}</span>
          {dev.label && <span className="hint">{dev.label}</span>}
        </div>
      </div>
    </aside>
  );
}
R103EOF
echo "   [OK] src/components/Sidebar.tsx"
cat > src/App.tsx <<'R103EOF'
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
import { getSyncSpeed, subscribeSpeed } from './lib/syncspeed'; // R95: rem sinkronisasi — banner Berhenti + reaktivitas
import { shareInboxCount } from './lib/shareinbox'; // R95: berkas dari Bagikan Android (share target)
import { initBackstack } from './lib/backstack'; // R100[3]: back bertahap — overlay dulu, baru layar
import { rememberWs } from './lib/workspaces'; // R100[2]: catat workspace terpakai saat pindah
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
  const [nav, setNav] = useState<Nav>(() => (history.state?.screen ? { screen: history.state.screen, id: history.state.id } : { screen: 'gallery' })); // R103: default view = Galeri (permintaan pengguna — bukan Kamera)
  const sync = useSyncExternalStore(subscribeSync, getSyncStatus);
  const syncSpeed = useSyncExternalStore(subscribeSpeed, getSyncSpeed); // R95: kedudukan rem sinkron (reaktif)
  // R43: kunci layar per perangkat — overlay di atas aplikasi; isi di baliknya tetap hidup
  const lock = useSyncExternalStore(subscribeLock, getLockSnap);
  // R63: gerbang perangkat — null = belum tahu (offline) => diperlakukan lolos
  const gate = useSyncExternalStore(subscribeGate, getGateSnap);
  useEffect(() => { initLockApp(); }, []);
  useEffect(() => initBackstack(), []); // R100[3]: pasang backstack (overlay .modal terdaftar ke history)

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
      toast('Pembaruan aplikasi tersedia — buka Pengaturan → Tampilan → Periksa pembaruan (HP) atau muat ulang halaman.', 'info', 7000); // R103: menu Lainnya sudah tidak ada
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
  const back = useCallback(() => { if (depth.current > 0) history.back(); else setNav({ screen: 'gallery' }); }, []); // R103: default Galeri
  const toCamera = useCallback(() => { go('camera'); }, [go]); // R103: sederhana — cukup navigasi (default Galeri; tidak lagi melipat riwayat ke akar)
  useEffect(() => {
    const on = (e: PopStateEvent) => {
      const s = e.state;
      if (s?.screen) { depth.current = s.d; setNav({ screen: s.screen, id: s.id }); }
      else { depth.current = 0; setNav({ screen: 'gallery' }); } // R103: default Galeri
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
    history.replaceState(null, ''); depth.current = 0; setNav({ screen: 'gallery' }); // R103: setelah masuk langsung Galeri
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
  // R100[2]: SWITCHER CEPAT — chip "Lainnya" (WsQuick) meminta pindah lewat event
  // 'sl-ws-switch'; alur sama dengan R95: login senyap ke workspace tujuan ->
  // rememberWs -> onSwitched (sesi baru; gerbang R63 melekat di device_id; draf
  // workspace lama aman di IndexedDB per akun per perangkat; pengaman
  // unggahan-berjalan tetap di uploadOne).
  useEffect(() => {
    const on = (e: Event): void => {
      const d = (e as CustomEvent<{ code?: string; pin?: string }>).detail ?? {};
      const code = typeof d.code === 'string' ? d.code.toUpperCase().replace(/[^A-Z0-9]/g, '') : '';
      const pin = typeof d.pin === 'string' ? d.pin : '';
      if (!code || !pin) return;
      void (async () => {
        try {
          const r: any = await api.login({ code, pin });
          const a = r?.account ?? r;
          const g = r?.gate ?? null;
          rememberWs(a?.code, a?.name);
          onSwitched(a, g);
          void refreshGate(); // R63: segarkan status gerbang perangkat
          toast('Berhasil pindah ke workspace ' + (a?.name || code) + '.', 'ok', 4000);
        } catch (err: any) {
          toast(err?.message ?? 'Gagal pindah workspace.', 'err', 5000);
        }
      })();
    };
    addEventListener('sl-ws-switch', on);
    return () => removeEventListener('sl-ws-switch', on);
  }, [onSwitched]);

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
        {/* R103: banner offline global DIGANTI ikon offline kuning berdenyut semi-transparan di
            samping tombol PRO layar Kamera (lihat .offchip di CameraScreen) — biar bersih.
            Pil "Offline"/status sinkron di Kamera tetap; banner rem sinkron Berhenti tetap. */}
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
      {/* R103: navigasi bawah PILL MENGAMBANG 5 tombol (HP/tablet): Galeri · Project ·
          Kamera · Pengaturan · WorkSpace — default view Galeri; menu "Lainnya" dihapus
          (isinya pindah ke Pengaturan). R67: disembunyikan saat lanskap sentuh — mode itu
          hanya untuk kamera. */}
      {account && boot === 'ready' && !lockGate && !land && <BottomNav active={nav.screen} go={go} account={account} />}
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
R103EOF
echo "   [OK] src/App.tsx"
cat > src/screens/CameraScreen.tsx <<'R103EOF'
import { useEffect, useLayoutEffect, useRef, useState, useSyncExternalStore, type MouseEvent as ReactMouseEvent, type TouchEvent as ReactTouchEvent } from 'react';
import { Aperture, BarChart3, Camera, ChevronUp, Cloud, CloudOff, Crosshair, Crop, Focus, Grid3x3, Image as ImageIcon, Info, MapPin, Mic, Palette, Radio, RefreshCw, RotateCcw, Ruler, Settings as Cog, SlidersHorizontal, Sparkles, Stamp, Sun, SwitchCamera, Thermometer, Timer, WifiOff, X, Zap, ZapOff } from 'lucide-react';
import { useCamera, nativeVideoQuality, quickZoomSteps, shotPipelineBusy, zoomStepActive, type ApplyResult, type ProKey } from '../camera/useCamera';
// R76: kamera full native di APK — overlay pratinjau + grab snapshot LiveCast.
import { nativeCamOk, nativeCamPlugin, nativeFullCapture, nativeReadFile, nativeSetFrame, nativeGrabDataUrl } from '../lib/nativecam';
import { aspectGuideRect, ASPECT_LABEL, expoVerdict, GRID_LABEL, levelColor, processFrame, PRO_PRESETS, TIMER_OPTS, verdictToast, type FrameStats } from '../camera/promode'; // R87: +aspectGuideRect
import { getThumb, listChildren, listPhotos, listProjects, putPhoto } from '../lib/db';
import { useDb, useObjectUrl, useOnline } from '../lib/hooks';
import { finalizeDraft, saveDraft, upgradeDraft } from '../lib/photos';
import { awaitUpgrade, planUpgrade } from '../lib/photoupgrade'; // R102: draf instan → versi tajam menyusul
import { getSyncStatus, getCapPolicy, isProjectLimited, subscribeSync, setCameraSyncBusy } from '../lib/sync';
import { toast } from '../lib/toast';
import { api, ApiError } from '../lib/api';
import { loadDevice } from '../lib/settings';
import { useAppName } from '../lib/branding';
import { useTouchLandscape } from '../lib/orient'; // R67: mode lanskap ringkas (hanya memotret)
import { nextChild } from '../lib/seq';
import { nameKey } from '../../shared/validation';
import { PreCapForm } from '../components/PreCapForm';
import { InfoDot } from '../components/InfoDot';
import { AudioRecorder } from '../components/AudioRecorder';
import { LiveCast, castLabel, type LiveCastStatus } from '../lib/livecast';
import { PeakMeter } from '../lib/waveform';
import { analysisIntervalMs, isLowEndDevice, nextPerfLevel, tiltShouldUpdate } from '../lib/perf'; // R69: gubernur performa + R80-apk: lowEnd utk kualitas native
import type { Account, GpsFix, PhotoRec } from '../lib/types';
import type { AspectOpt, CamTheme, GridOpt, ProPresetValues, Settings } from '../lib/settings';
import { CAM_THEMES, CAM_THEME_LABEL } from '../lib/settings';
import { getWorkspaceCompression, videoSpec } from '../lib/compression'; // R80-apk: kualitas video native full-mode

interface P { account: Account; settings: Settings; setSettings: (p: Partial<Settings>) => void; go: (s: any, id?: string) => void }

const MSG: Record<string, [string, string]> = {
  paused: ['Kamera dijeda — mode rekam suara', 'Kamera dimatikan sementara selama merekam suara demi hemat baterai; hidup otomatis setelah selesai.'],
  denied: ['Izin kamera ditolak', 'Buka pengaturan situs di Chrome (ikon gembok di address bar) → Izin → Kamera → Izinkan, lalu coba lagi.'],
  unavailable: ['Kamera tidak ditemukan', 'Perangkat ini tidak memiliki kamera yang dapat diakses oleh browser.'],
  busy: ['Kamera sedang dipakai', 'Tutup aplikasi lain yang memakai kamera, lalu coba lagi.'],
  unsupported: ['Browser tidak mendukung kamera', 'Kamera memerlukan koneksi HTTPS dan browser modern seperti Chrome terbaru.'],
  error: ['Kamera gagal dimulai', 'Coba muat ulang aplikasi atau mulai ulang browser.'],
};

const fmtMs = (ms: number) => {
  const s = Math.floor(ms / 1000);
  return `${String(Math.floor(s / 60)).padStart(2, '0')}:${String(s % 60).padStart(2, '0')}`;
};

/**
 * R69: jam perekaman TANPA re-render — menulis textContent langsung dari ref
 * (sebelumnya setState 250ms me-render ulang seluruh layar kamera 4x/dtk
 * tepat saat perekaman paling berat: encode + preview + meter bersamaan).
 */
function RecClock({ msRef }: { msRef: { current: number } }) {
  const spanRef = useRef<HTMLSpanElement | null>(null);
  useEffect(() => {
    const t = window.setInterval(() => {
      if (spanRef.current) spanRef.current.textContent = fmtMs(msRef.current);
    }, 250);
    return () => window.clearInterval(t);
  }, [msRef]);
  return <span ref={spanRef}>{fmtMs(0)}</span>;
}

const GRID_CYCLE: GridOpt[] = ['off', 'thirds', 'golden', 'center', 'level'];
// R85: lencana pendek utk ikon grid di dock PRO (label penuh ada di aria-label).
const GRID_SHORT: Record<GridOpt, string> = { off: '', thirds: '3×3', golden: 'φ', center: '+', level: 'L' };
const RESULT_LABEL: Record<ApplyResult, string> = {
  applied: 'diterapkan',
  rejected: 'DITOLAK perangkat',
  unsupported: 'tidak didukung',
};

export function CameraScreen({ account, settings, setSettings, go }: P) {
  const appName = useAppName();
  // R67: mode lanskap ringkas — perangkat sentuh yang mendatar memotret dengan
  // tombol penting saja: rana + pilihan Foto/Video (modepill) + grid + lampu +
  // tombol info. Semua layar lain dikunci portrait oleh App.tsx; kamera satu-
  // satunya yang tetap hidup mendatar. Tata letak lanskap lengkap ditunda
  // "kapan-kapan" — permintaan pengguna (biar tidak ada habisnya).
  const land = useTouchLandscape();
  const [landInfo, setLandInfo] = useState(false); // dialog penjelas mode lanskap
  const videoRef = useRef<HTMLVideoElement>(null);
  // R87: ukuran kotak pratinjau — untuk PANDUAN RASIO (WYSIWYG jujur).
  const prevRef = useRef<HTMLDivElement>(null);
  const [prect, setPrect] = useState<{ w: number; h: number } | null>(null);
  // R76: di dalam APK, seluruh jalur kamera (pratinjau/jepret/rekam/lampu/zoom/
  // fokus/EV) berpindah ke plugin native CameraX — UI ini tetap mengendalikan.
  // Rekaman yang berhenti OTOMATIS (batas 3 menit / 78 MB) kini DISIMPAN
  // (di jalur web lama hasilnya hilang diam-diam — prilaku web tak diubah
  // sesi ini, hanya jalur native yang jujur menyimpan).
  const nat = nativeCamOk();
  // R80-apk TAHAP 2: default = layar kamera full native (Activity Android —
  // pratinjau SurfaceView langsung, tombol di Java, tanpa sesi WebView).
  // "Mode pratinjau lama" bisa dipilih dari sheet bila diperlukan.
  const [fullMode, setFullMode] = useState(true);
  const [fullFacing, setFullFacing] = useState<'environment' | 'user'>(settings.facing);
  const cam = useCamera(videoRef, settings.facing, nat ? {
    fullMode,
    onRecordingAutoFinished: (blob) => {
      void (async () => {
        try { await simpanVideo(blob, true); }
        catch (e: any) { toast(`Video otomatis TIDAK tersimpan. ${e?.message ?? ''}`, 'err', 6000); }
      })();
    },
    // R77a (Bug 3): rekaman native jalan TANPA suara → beri tahu jujur saat
    // merekam juga, bukan setelah lihat hasil bisu.
    onRecordingNoAudio: () => {
      toast('Merekam TANPA suara — izin mikrofon belum diberikan. Buka Pengaturan HP → Aplikasi → izin Mikrofon untuk rekaman bersuara.', 'info', 6500);
    },
  } : undefined);
  const [flash, setFlash] = useState(0);
  // R101→R102: pemanasan worker + chunk layar ulas tetap (biaya muat pertama
  // jangan kena di momen rana). Frame beku & chip proses kini datang dari
  // useCamera (shotOverlay/shotBusy) — bertahan sampai pipeline tajam
  // BENAR-BENAR selesai + ekor pemulihan HAL, bukan sekadar 420 ms.
  useEffect(() => {
    void import('../camera/stillpipe').then((m) => m.prewarmWorker()).catch(() => { /* abaikan */ });
    void import('./ReviewScreen').catch(() => { /* abaikan */ });
  }, []);
  const [busy, setBusy] = useState(false);
  const posterRef = useRef<Blob | null>(null);
  const [remoteOn, setRemoteOn] = useState(false);
  // R54: siar live view — status siaran + form perintah remote (satu jepretan).
  const [cast, setCast] = useState<LiveCastStatus>({ pcAlive: false, p2p: 'idle', fallback: false });
  const castRef = useRef<LiveCast | null>(null);
  const remoteFormRef = useRef<{ id: string; childName: string | null; childClass: string | null; activity: string | null } | null>(null);
  const online = useOnline();
  const sync = useSyncExternalStore(subscribeSync, getSyncStatus);
  const dev = loadDevice();
  const pro = settings.pro;

  // R49: delegasi capture per perangkat (diatur admin, ikut sinkronisasi).
  // '' = bebas; 'foto' = hanya foto; 'video' = hanya video; 'blokir' = kamera mati.
  const policy = getCapPolicy();
  const vidBlocked = policy === 'foto' || policy === 'blokir'; // masuk mode video / merekam
  const fotoBlocked = policy === 'video' || policy === 'blokir'; // jepret foto / ambil frame
  const BLOKIR_MSG = 'Perangkat ini tidak didelegasikan untuk capture — hubungi admin.';

  const proRef = useRef(pro); proRef.current = pro;

  const pinchRef = useRef<{ baseDist: number; baseZoom: number } | null>(null);
  const lastZoomApply = useRef(0);
  const [focusRing, setFocusRing] = useState<{ x: number; y: number; id: number } | null>(null);
  const lastTap = useRef(0);

  // ---- Rilis 18: Mode PRO ----
  const [proOpen, setProOpen] = useState(false);
  // R85: sub-menu PRO yang terbuka dari dock ikon (null = tertutup).
  // Mengganti sheet besar: dock = kumpulan ikon; ikon ber-slider/preset/
  // watermark/kemampuan membuka modal kecil ini — tinggal klik-klik.
  const [proSub, setProSub] = useState<null | 'preset' | 'ev' | 'iso' | 'wb' | 'focus' | 'wm' | 'caps'>(null);
  const [countdown, setCountdown] = useState<number | null>(null);
  const cdRef = useRef(0);
  const cdTimer = useRef(0);
  const [proResult, setProResult] = useState<Partial<Record<ProKey, ApplyResult>>>({});
  const [proSlide, setProSlide] = useState<{ ev: number | null; iso: number | null; wbK: number | null; focusDist: number | null }>({ ev: null, iso: null, wbK: null, focusDist: null });
  const slideTimers = useRef<Record<string, number>>({});
  const [tilt, setTilt] = useState<number | null>(null);
  const [tiltKnown, setTiltKnown] = useState(false);
  const [geoState, setGeoState] = useState<'off' | 'seek' | 'ok' | 'denied' | 'error'>('off');
  const geoRef = useRef<GpsFix | null>(null);
  const histRef = useRef<HTMLCanvasElement | null>(null);
  const peakRef = useRef<HTMLCanvasElement | null>(null);
  const statsRef = useRef<FrameStats | null>(null);
  const appliedRef = useRef(false);

  const photos = useDb(() => listPhotos(account.id), [account.id], []);
  const last = photos.find((p) => p.state !== 'delete_pending');
  const drafts = photos.filter((p) => p.state === 'needs_review');
  const pending = photos.filter((p) => ['ready_to_upload', 'uploading', 'upload_failed', 'quota_blocked'].includes(p.state)).length;
  const failed = photos.some((p) => p.state === 'upload_failed' || p.state === 'quota_blocked');
  const thumb = useDb(async () => (last ? (await getThumb(last.id)) ?? null : null), [last?.id], null as Blob | null);
  const thumbUrl = useObjectUrl(thumb);
  const lastNamed = photos.find((p) => p.childName);
  // R47: pra-jepret — daftar anak & project utk form, panel persenjataan di pratinjau.
  const children = useDb(() => listChildren(account.id), [account.id], []);
  const projects = useDb(() => listProjects(account.id), [account.id], []);
  const [preCapOpen, setPreCapOpen] = useState(false);
  // R82-apk Tahap 11: keterangan project (next-banner) bisa disembunyikan —
  // digantikan tombol info transparan; status disimpan per perangkat.
  const [preHide, setPreHide] = useState(() => {
    try { return localStorage.getItem('ncam.preCapHide') === '1'; } catch { return false; }
  });
  const togglePreHide = (hide: boolean) => {
    setPreHide(hide);
    try { localStorage.setItem('ncam.preCapHide', hide ? '1' : '0'); } catch { /* sesaat gagal */ }
  };
  // R56: mode rekam suara — mic di samping thumbnail; kamera mati selama modal mic terbuka.
  const [recOpen, setRecOpen] = useState(false);
  const waveRef = useRef<HTMLCanvasElement | null>(null);

  const upPct = sync.upload && sync.upload.total > 0 ? Math.min(100, Math.floor((sync.upload.loaded / sync.upload.total) * 100)) : 0;

  const setPro = (p: Partial<typeof pro>) => setSettings({ pro: { ...proRef.current, ...p } });

  // ---- R47: persenjataan pra-jepret ----
  const pre = settings.preCap;
  const activeType = projects.find((p) => p.name === settings.activityName)?.type || 'per_anak';
  const isUmumActive = activeType === 'umum';
  const armedNames = isUmumActive ? [] : (pre?.names ?? []);
  const armed = isUmumActive || armedNames.length > 0;

  // Sesi lama (pra-R47) masih punya pendingChild tanpa preCap -> konversi sekali.
  useEffect(() => {
    if (!settings.preCap && settings.pendingChild) {
      setSettings({ preCap: { names: [settings.pendingChild.name], className: settings.pendingChild.className, note: '' } });
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  /** Boleh finalisasi otomatis? (umum: tanpa nama; lain: wajib ada nama + project diizinkan R44) */
  function armedFinalizable(): boolean {
    if (isProjectLimited() && settings.activityName && !projects.some((p) => nameKey(p.name) === nameKey(settings.activityName))) return false;
    if (isUmumActive) return true;
    return armedNames.length > 0;
  }

  async function finalizeArmed(rec: PhotoRec): Promise<boolean> {
    if (!armedFinalizable()) return false;
    try {
      await finalizeDraft(rec.id, {
        childName: armedNames[0] ?? '', className: isUmumActive ? '' : (pre?.className ?? ''),
        activityName: settings.activityName, note: pre?.note ?? '', extraNames: armedNames.slice(1),
      }, !isUmumActive);
      return true;
    } catch (e: any) {
      toast(`Gagal memberi nama otomatis — masuk draf ulas. ${e?.message ?? ''}`, 'err', 5000);
      return false;
    }
  }

  /** R47: anak berikutnya (checklist berurutan). Foto bersama hanya menandai anak PERTAMA. */
  async function advanceChecklist(name: string) {
    if (settings.seq === false || !name) return;
    const kids = await listChildren(account.id);
    const key = nameKey(name);
    const justRec = kids.find((k) => nameKey(k.name) === key);
    const all = await listPhotos(account.id);
    const act = settings.activityName;
    const shot = new Set(
      all.filter((p) => p.state !== 'delete_pending' && p.childName && (!act || p.activityName === act))
        .map((p) => nameKey(p.childName)),
    );
    const nxt = nextChild(kids, shot, key, justRec?.className);
    if (nxt) {
      setSettings({ pendingChild: { name: nxt.name, className: nxt.className }, preCap: { names: [nxt.name], className: nxt.className, note: pre?.note ?? '' } });
      toast(`Berikutnya: ${nxt.name}`, 'info', 1800);
    } else {
      setSettings({ pendingChild: null, preCap: null });
      toast('Semua anak dalam project ini sudah difoto 🎉', 'ok', 2600);
    }
  }

  async function warnStorage() {
    try {
      const est = await navigator.storage?.estimate?.();
      if (est?.usage != null && est.quota != null && est.quota > 0 && est.usage / est.quota > 0.9) {
        toast('Penyimpanan perangkat hampir penuh — hasil berikutnya berisiko gagal tersimpan.', 'err', 5000);
      }
    } catch { /* abaikan */ }
  }

  /** R80-apk: inti penyimpanan foto — dipakai doShoot (jalur biasa) DAN layar
   *  kamera full native. Melempar galat; pemanggil yang menata toast + busy. */
  async function simpanShot(blob: Blob, sharp?: Promise<Blob | null>): Promise<void> {
    const rf = remoteFormRef.current; // R54: form perintah remote (bila ada)
    const rec = await saveDraft(account.id, blob, rf?.activity || settings.activityName);
    // Tanda lokasi (khusus perangkat ini, tidak diunggah ke cloud).
    const fix = geoRef.current;
    if (proRef.current.geo && fix && Date.now() - fix.at < 120_000) {
      await putPhoto({ ...rec, gps: { lat: fix.lat, lon: fix.lon, acc: fix.acc, at: fix.at } }).catch(() => {});
    }
    setFlash((n) => n + 1);
    navigator.vibrate?.(15);
    // R102: daftarkan upgrade diam-diam — versi tajam menyusul menggantikan
    // isi draf (blob, ukuran, thumbnail) saat siap; layar ulas menyegarkan
    // sendiri lewat emitChange. Jalur REMOTE & pra-jepret MENUNGGU versi
    // tajam (hasil yang terkirim/terunggah harus final); jalur biasa
    // langsung ke form — itulah "instan".
    if (sharp) planUpgrade(rec.id, sharp, upgradeDraft);
    if (sharp && (rf || armed)) await awaitUpgrade(rec.id);
    // R54: jepretan remote — form Ruang Kendali menang utk jepretan ini,
    // pratinjau SELALU dikirim (jalur lama tanpa form pun), checklist lokal tak digeser.
    if (rf) {
      if (rf.childName || rf.childClass || rf.activity) {
        try {
          await finalizeDraft(rec.id, {
            childName: rf.childName ?? '', className: rf.childClass ?? '',
            activityName: rf.activity || settings.activityName, note: '', extraNames: [],
          }, !!rf.childName);
          toast(`Tersimpan (remote): ${rf.childName || 'dokumentasi umum'}`, 'ok', 1800);
          void sendPrecap(rf.id, rec.id);
          return;
        } catch (e: any) {
          toast(`Form remote gagal diterapkan — masuk draf ulas. ${e?.message ?? ''}`, 'err', 5000);
        }
      }
      void sendPrecap(rf.id, rec.id);
      // tanpa form / form gagal → lanjut alur lokal (persenjataan HP / draf ulas).
    }
    // R47: pra-jepret — bila dipersenjatai, langsung bernama & masuk antrean unggah.
    if (await finalizeArmed(rec)) {
      const warn = proRef.current.expo ? verdictToast(expoVerdict(statsRef.current)) : undefined;
      toast(warn ?? (armedNames.length ? `Tersimpan: ${armedNames.join(', ')}` : 'Tersimpan (dokumentasi umum)'), warn ? 'info' : 'ok', warn ? 4600 : 1500);
      await advanceChecklist(armedNames[0] ?? '');
      return;
    }
    if (proRef.current.expo) {
      const warn = verdictToast(expoVerdict(statsRef.current));
      toast(warn ?? 'Foto diamankan di perangkat', warn ? 'info' : 'ok', warn ? 4600 : 1200);
    } else {
      toast('Foto diamankan di perangkat', 'ok', 1200);
    }
    go('review', rec.id);
  }

  async function doShoot() {
    if (busy || cam.status !== 'live') return;
    // R102: pipeline tajam jepretan sebelumnya masih berjalan di belakang
    // (mis. pengguna kembali ke kamera <2–4 dtk)? Larang menabrak — sensor
    // tak boleh di-bump dua kali sekaligus.
    if (cam.shotBusy || shotPipelineBusy()) {
      toast('Foto sebelumnya masih difinalisasi — sesaat lagi…', 'info', 1600);
      return;
    }
    await warnStorage();
    setBusy(true);
    try {
      // R102 INSTAN-JEPRET: quick = frame pratinjau → JPEG (±100–300 ms) →
      // draf + form ulas TERBUKA SEKETIKA. sharp = still sensor penuh +
      // pencocokan ISI + encode, dikerjakan di belakang; hasilnya menyusul
      // menggantikan isi draf (planUpgrade di simpanShot). Lompatan sensor
      // ("zoom sendiri") tak terlihat: layar kamera sudah pindah ke form —
      // dan frame beku menutupinya bila pengguna balik lebih cepat.
      const two = cam.captureTwo({
        aspect: proRef.current.aspect,
        watermark: proRef.current.wmOn ? proRef.current.watermark : '',
      });
      const blob = await two.quick;
      await simpanShot(blob, two.sharp);
    } catch (e: any) {
      remoteFormRef.current = null;
      toast(`Foto TIDAK tersimpan. ${e?.message ?? ''}`, 'err', 6000);
    } finally { setBusy(false); }
  }

  function cancelCountdown() {
    window.clearInterval(cdTimer.current);
    cdRef.current = 0;
    setCountdown(null);
  }

  function beginCountdown(n: number) {
    cancelCountdown();
    cdRef.current = n;
    setCountdown(n);
    navigator.vibrate?.(25);
    cdTimer.current = window.setInterval(() => {
      cdRef.current -= 1;
      if (cdRef.current <= 0) {
        window.clearInterval(cdTimer.current);
        setCountdown(null);
        void doShoot();
      } else {
        setCountdown(cdRef.current);
        navigator.vibrate?.(15);
      }
    }, 1000);
  }

  function fireShutter() {
    if (fotoBlocked) { toast(policy === 'blokir' ? BLOKIR_MSG : 'Perangkat Anda didelegasikan Untuk Video', 'info', 4200); return; } // R49
    if (cam.mode === 'video') return; // diatur tombol rana video
    if (proRef.current.timer > 0 && countdown == null) { beginCountdown(proRef.current.timer); return; }
    void doShoot();
  }

  /** R76: inti penyimpanan video — dipakai tombol berhenti DAN berhenti-otomatis
   *  (batas 3 menit / 78 MB di jalur native; hasil take tidak hilang diam-diam). */
  /** R82-apk: + posterOverride — poster video dari layar kamera full native
   *  (undefined = pakai posterRef seperti jalur lama; null = tanpa poster). */
  async function simpanVideo(blob: Blob, auto: boolean, posterOverride?: Blob | null) {
    if (!blob.size) {
      // R77i: sebut ALASANNYA — diagnosa lapangan jadi punya data nyata,
      // bukan sekadar "kosong" (none = perekam tak pernah aktif; error = galat
      // Finalize; 0 byte = take benar-benar tanpa data).
      const si = cam.lastRecStop();
      const kenapa = si?.none ? 'perekam tidak pernah aktif' : si?.error ? si.error : '0 byte';
      const dur = typeof si?.ms === 'number' && si.ms > 0 ? ` · ${Math.round(si.ms / 1000)} dtk` : '';
      toast(`Rekaman kosong — tidak disimpan (${kenapa}${dur}).`, 'err', 6500);
      return;
    }
    const poster = posterOverride !== undefined ? posterOverride : posterRef.current;
    const rec = await saveDraft(account.id, blob, settings.activityName, 'video', poster ?? undefined);
    setFlash((n) => n + 1);
    if (await finalizeArmed(rec)) {
      toast(armedNames.length ? `Video tersimpan: ${armedNames.join(', ')}` : 'Video tersimpan (dokumentasi umum)', 'ok', auto ? 3200 : 1500);
      await advanceChecklist(armedNames[0] ?? '');
      return;
    }
    toast(auto ? 'Rekaman berhenti otomatis (batas durasi/ukuran) & tersimpan.' : 'Video diamankan di perangkat', 'ok', auto ? 3200 : 1200);
    if (!auto) go('review', rec.id);
  }

  async function startVideo() {
    if (busy || cam.status !== 'live' || cam.recording) return;
    if (vidBlocked) { toast(policy === 'blokir' ? BLOKIR_MSG : 'Perangkat Anda didelegasikan Untuk Foto', 'info', 4200); return; } // R49
    // R77a: perangkat ini menolak kombinasi use-case rekam (dilaporkan jujur
    // oleh open sejak R77a — dulu hanya ditolak samar saat menekan rekam).
    if (nat && cam.videoOk === false) {
      toast('Perekaman video tidak didukung perangkat ini — mode FOTO tetap berfungsi normal.', 'err', 5200);
      return;
    }
    await warnStorage();
    setBusy(true);
    try {
      const poster = await cam.capturePoster();
      if (!(await cam.startRec())) throw new Error('Perekaman tidak dapat dimulai di perangkat ini.'); // R76: kini async (native)
      posterRef.current = poster;
      navigator.vibrate?.(10);
    } catch (e: any) {
      toast(`Video TIDAK merekam. ${e?.message ?? ''}`, 'err', 6000);
    } finally { setBusy(false); }
  }

  async function stopVideo() {
    if (busy || !cam.recording) return;
    setBusy(true);
    try {
      const blob = await cam.stopRec();
      await simpanVideo(blob, false);
    } catch (e: any) {
      toast(`Video TIDAK tersimpan. ${e?.message ?? ''}`, 'err', 6000);
    } finally { setBusy(false); }
  }

  // ---- R80-apk TAHAP 2: layar kamera full native (Activity Android) ----
  // Jalur jepret/rekam paling cepat: pratinjau SurfaceView langsung + tombol
  // di Java. Hasil berkas dibaca per-bongkah (nativeReadFile) lalu masuk alur
  // simpan yang SAMA (simpanShot/simpanVideo) — nama, checklist, unggahan.
  async function bukaFull(kind: 'photo' | 'video') {
    if (busy) return;
    if (kind === 'photo' && fotoBlocked) { toast(policy === 'blokir' ? BLOKIR_MSG : 'Perangkat Anda didelegasikan Untuk Video', 'info', 4200); return; } // R49
    if (kind === 'video' && vidBlocked) { toast(policy === 'blokir' ? BLOKIR_MSG : 'Perangkat Anda didelegasikan Untuk Foto', 'info', 4200); return; } // R49
    setBusy(true);
    try {
      await warnStorage();
      const tier = getWorkspaceCompression();
      const lowEnd = isLowEndDevice((navigator as any).deviceMemory, navigator.hardwareConcurrency);
      const pro = proRef.current;
      const r = await nativeFullCapture({
        kind,
        facing: fullFacing === 'user' ? 'front' : 'back',
        quality: nativeVideoQuality(lowEnd, tier),
        bps: tier === 'original' ? 12_000_000 : tier === 'low' ? 8_000_000 : videoSpec(tier).bps,
        // R82-apk Tahap 4: pengaturan Pro kini dihormati di layar native
        aspect: pro.aspect,
        wm: pro.wmOn ? pro.watermark : '',
        timer: pro.timer,
        grid: pro.grid,
        // R82-apk Tahap 5: alat bantu lanjutan + EV tersimpan (stop)
        histogram: pro.histogram,
        peaking: pro.peaking,
        expo: pro.expo,
        ev: pro.ev ?? null,
      });
      if (r?.denied) { toast('Izin kamera belum diberikan — buka Pengaturan HP → Aplikasi → aplikasi ini → Izin → Kamera.', 'err', 5200); return; }
      if (!r || r.none) { toast(`${kind === 'video' ? 'Rekaman' : 'Jepretan'} gagal — kamera native tidak menghasilkan berkas.`, 'err', 5200); return; }
      if (!r.path) return; // layar ditutup tanpa mengambil — biasa
      // R82-apk Tahap 9: pengguna boleh ganti FOTO/VIDEO di layar native —
      // ikuti kind HASIL, bukan kind tombol yang dipakai membuka.
      const k: 'photo' | 'video' = r.kind === 'video' ? 'video' : 'photo';
      const blob = await nativeReadFile(r.path, k === 'video' ? 'video/mp4' : 'image/jpeg', r.bytes || undefined);
      const pl = nativeCamPlugin();
      if (pl) void pl.release({ path: r.path }).catch(() => {});
      if (k === 'photo') {
        // R82-apk Tahap 5: stats bingkai native → vonis eksposur yang sama dgn
        // web (simpanShot membaca statsRef). Usia ≤4 dtk = segar (expoVerdict).
        if (r.stMean != null && (r.stAgeMs ?? 1e9) < 4000) {
          statsRef.current = {
            mean: r.stMean, clipLow: 0, clipHigh: 0, sharp: r.stSharp ?? 0,
            bins: new Uint32Array(64), at: Date.now() - (r.stAgeMs ?? 0),
          };
        }
        await simpanShot(blob);
      } else {
        // R82-apk: poster video dari Java (bingkai @0,1 dtk) — bila ada;
        // null = tanpa poster (agar poster lama sisa sesi sebelumnya tak nyangkut).
        let poster: Blob | null | undefined = undefined;
        if (r.posterPath) {
          try {
            poster = await nativeReadFile(r.posterPath, 'image/jpeg', r.posterBytes || undefined);
          } catch { poster = null; } // poster gagal — video tetap disimpan
          if (pl) void pl.release({ path: r.posterPath }).catch(() => {});
        } else {
          poster = null;
        }
        await simpanVideo(blob, false, poster);
      }
    } catch (e: any) {
      remoteFormRef.current = null;
      toast(`${kind === 'video' ? 'Video' : 'Foto'} TIDAK tersimpan. ${e?.message ?? ''}`, 'err', 6000);
    } finally { setBusy(false); }
  }

  /** AMBIL FRAME SAAT MEREKAM: momen tertangkap sebagai foto, diberi nama setelahnya. */
  async function grabNow() {
    if (busy || !cam.recording) return;
    if (fotoBlocked) { toast(policy === 'blokir' ? BLOKIR_MSG : 'Perangkat Anda didelegasikan Untuk Video', 'info', 4200); return; } // R49: frame = foto
    try {
      const blob = await cam.grabFrame({ aspect: proRef.current.aspect, watermark: proRef.current.wmOn ? proRef.current.watermark : '' });
      const rec = await saveDraft(account.id, blob, settings.activityName, 'photo');
      navigator.vibrate?.(15);
      // R47: frame ikut persenjataan pra-jepret (tanpa menggeser checklist —
      // beberapa frame per anak wajar saat merekam).
      if (await finalizeArmed(rec)) toast(`Frame momen tersimpan: ${armedNames.join(', ') || 'dokumentasi umum'}`, 'ok', 2600);
      else toast('Frame momen tersimpan sebagai foto — beri nama setelah selesai merekam', 'ok', 2600);
    } catch (e: any) {
      toast(`Frame gagal diambil. ${e?.message ?? ''}`, 'err', 4000);
    }
  }

  // ---- Mode Remote ----
  const busyRef = useRef(false); busyRef.current = busy;
  const recRef = useRef(false); recRef.current = cam.recording;
  const liveRef = useRef(false); liveRef.current = cam.status === 'live';
  const shootRef = useRef(fireShutter); shootRef.current = fireShutter;

  useEffect(() => {
    if (!remoteOn || !online) return;
    let alive = true;
    const tick = async () => {
      if (!alive || busyRef.current || recRef.current || document.hidden || !liveRef.current) return;
      try {
        const r = await api.shutterPending();
        if (alive && r.pending && !busyRef.current && !recRef.current) {
          // R54: simpan id + form Ruang Kendali utk jepretan ini (null = jalur lama).
          remoteFormRef.current = { id: r.id ?? '', childName: r.childName ?? null, childClass: r.childClass ?? null, activity: r.activity ?? null };
          navigator.vibrate?.(30);
          void shootRef.current();
        }
      } catch (e: any) {
        if (e instanceof ApiError && e.status === 401) {
          setRemoteOn(false);
          toast('Sesi berakhir — mode Remote dimatikan.', 'err');
        }
      }
    };
    void tick();
    const t = setInterval(tick, 1200);
    return () => { alive = false; clearInterval(t); };
  }, [remoteOn, online]);

  // R54: mode siar — berjalan bersama Mode Remote (poll perintah tetap di effect atas).
  // WebRTC answerer + fallback snapshot + wake lock; matikan otomatis saat bye/401.
  // R76: di jalur native TIDAK ada MediaStream utk diklon ke WebRTC — getVideo
  // balik null sehingga P2P tidak pernah dijawab & laptop otomatis beralih ke
  // mode snapshot (CCTV); snapshot native disuplai lewat grab (PreviewView).
  useEffect(() => {
    if (!remoteOn || !online) return;
    const lc = new LiveCast(() => (nat ? null : videoRef.current), {
      onStatus: setCast,
      onPcSeen: () => toast('Laptop masuk sesi — siaran bidangan aktif.', 'ok', 2400),
      onP2pConnected: () => toast('Siaran P2P tersambung — video mengalir langsung.', 'ok', 2400),
      onFallback: () => toast('P2P tidak lancar — mode snapshot (CCTV) aktif.', 'info', 3200),
      onBye: () => { toast('Laptop menutup sesi live.', 'info', 2600); setRemoteOn(false); },
      onAuthError: () => { toast('Sesi berakhir — mode Remote dimatikan.', 'err'); setRemoteOn(false); },
    }, nat ? () => nativeGrabDataUrl(480, 0.55) : undefined);
    castRef.current = lc;
    void lc.start();
    return () => { lc.stop(true); castRef.current = null; };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [remoteOn, online]);

  // R56: mode rekam suara — kamera dimatikan selama modal mic terbuka (hemat baterai,
  // sumber daya dialihkan ke perekaman suara); hidup lagi otomatis saat ditutup.
  useEffect(() => {
    if (recOpen) cam.suspend();
    else cam.unsuspend();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [recOpen]);

  // R86: beri tahu mesin sinkronisasi bahwa kamera sedang dipakai — unggah
  // otomatis menurunkan diri (jeda 12 dtk pasca-jepret + kecepatan terbatas
  // ±200 KB/s) supaya memotret tetap mulus di jalur data lambat; kamera
  // ditutup → kecepatan penuh kembali segera.
  useEffect(() => {
    setCameraSyncBusy(true);
    return () => setCameraSyncBusy(false);
  }, []);

  // R87: pantau ukuran kotak pratinjau (panduan rasio mengikuti saat layar
  // berubah — camfull, rotasi, dual pane).
  useEffect(() => {
    const el = prevRef.current;
    if (!el || typeof ResizeObserver === 'undefined') return;
    const ro = new ResizeObserver(() => setPrect({ w: el.clientWidth, h: el.clientHeight }));
    ro.observe(el);
    setPrect({ w: el.clientWidth, h: el.clientHeight });
    return () => ro.disconnect();
  }, []);

  // R57: meter puncak L/R (hijau→kuning→merah, peak-hold) saat merekam video —
  // menggantikan gelombang R56 yang menutupi tombol Frame. Ringan (analyser
  // 1024 tanpa destination, ±30fps), semi-transparan di pojok kiri bawah;
  // hanya bila video punya trek audio (tanpa mikrofon: rekaman tetap jalan).
  useEffect(() => {
    const cv = waveRef.current;
    const st = cam.streamRef.current;
    if (!cam.recording || !cv || !st || !st.getAudioTracks().length) return;
    const pm = new PeakMeter();
    const ok = pm.attach(st, cv);
    return () => { if (ok) pm.detach(); };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [cam.recording]);

  /** R54: kirim pratinjau kecil hasil jepretan remote ke Ruang Kendali (laptop). */
  async function sendPrecap(id: string, recId: string) {
    try {
      if (!id) return;
      const t = await getThumb(recId);
      if (!t) return;
      const data = await new Promise<string>((res, rej) => {
        const fr = new FileReader();
        fr.onload = () => res(String(fr.result));
        fr.onerror = () => rej(fr.error);
        fr.readAsDataURL(t);
      });
      if (!data.startsWith('data:image/') || data.length > 180_000) return;
      await api.shutterPrecap(id, data);
    } catch { /* pratinjau opsional — jangan ganggu alur utama */ }
  }

  async function fireRemote() {
    try { await api.shutter(); toast('Perintah jepret terkirim — HP dalam mode Remote akan memotret.', 'ok', 2500); }
    catch (e: any) { toast(e?.message ?? 'Gagal mengirim perintah.', 'err'); }
  }

  // ---- R76: LAPORKAN POSISI AREA PRATINJAU ke overlay native (PreviewView) ----
  // Overlay mengikuti elemen <video>: ResizeObserver menangkap perubahan tata
  // letak (mode lanskap R67, banner draf, dsb) tanpa re-render. Ketukan tetap
  // tembus ke WebView (overlay tidak clickable) — semua kontrol web hidup.
  // R77i: jawaban {above} ditangani — fallback Java memindahkan pratinjau KE
  // DEPAN WebView (di belakang tak pernah mengalir di perangkat itu) → kelas
  // html.natcam dilepas agar DOM kembali normal (tak perlu jendela transparan).
  useEffect(() => {
    if (!nat) return;
    const v = videoRef.current;
    if (!v) return;
    const kirim = () => {
      const r = v.getBoundingClientRect();
      if (r.width > 0 && r.height > 0) {
        void nativeSetFrame({ x: r.left, y: r.top, w: r.width, h: r.height }).then((above) => {
          if (above) document.documentElement.classList.remove('natcam'); // R77i fallback
        });
      }
    };
    kirim();
    const ro = new ResizeObserver(kirim);
    ro.observe(v);
    window.addEventListener('resize', kirim);
    return () => {
      ro.disconnect();
      window.removeEventListener('resize', kirim);
      void nativeSetFrame(null); // sembunyikan overlay saat layar kamera ditutup
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [nat]);

  // ---- R77i (akar "viewfinder abu-abu" vc5): kirim ulang rect SETELAH open
  // selesai. Dulu rect pertama tiba SEBELUM PreviewView dibuat Java (dibuang)
  // dan ResizeObserver tak pernah memicu lagi (ukuran <video> tak berubah) —
  // overlay menggantung 0×0 selamanya. Kirim ulang saat status menjadi 'live'
  // menjamin applyFrameInternal berjalan pada tampilan yang sudah ada.
  // Kirim ulang kedua (+4,2 dtk) mengambil sinyal {above} bila fallback Java
  // (cek stream 3 dtk) baru saja memindahkan pratinjau ke depan WebView. ----
  useEffect(() => {
    if (!nat || cam.status !== 'live') return;
    const v = videoRef.current;
    if (!v) return;
    const kirim = () => {
      const r = v.getBoundingClientRect();
      if (r.width > 0 && r.height > 0) {
        void nativeSetFrame({ x: r.left, y: r.top, w: r.width, h: r.height }).then((above) => {
          if (above) document.documentElement.classList.remove('natcam'); // R77i fallback
        });
      }
    };
    kirim();
    const t = window.setTimeout(kirim, 4200); // R77i: ambil sinyal above pasca-cek-3-dtk Java
    return () => { window.clearTimeout(t); };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [nat, cam.status]);

  // ---- R77a (Bug 1 "UI tertutup pratinjau"): pratinjau native kini DI BELAKANG
  // WebView. Saat kamera native HIDUP, rantai latar DOM (body → .app → .cam →
  // .preview) dibikin transparan lewat kelas html.natcam — PreviewView
  // terlihat menembus "jendela" itu dan SEMUA kontrol web melapis di atasnya.
  // Di luar momen itu (PWA, kamera jeda/awal) tampilan biasa — nol perubahan. ----
  useEffect(() => {
    document.documentElement.classList.toggle('natcam', nat && cam.status === 'live');
    return () => { document.documentElement.classList.remove('natcam'); };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [nat, cam.status]);

  // ---- Loop histogram + focus peaking (menggambar langsung ke kanvas, tanpa re-render) ----
  // R69: jarak antar putaran kini ADAPTIF dari gubernur performa (260ms normal,
  // 520ms saat HP kewalahan) — dibaca ulang tiap putaran, bukan dikunci saat mount.
  // R76: jalur native tak punya <video> berframe — analisis dilewati (jujur).
  const anaMsRef = useRef(260);
  useEffect(() => {
    if (nat) return;
    let id = 0;
    const step = () => {
      id = window.setTimeout(step, anaMsRef.current);
      const v = videoRef.current;
      if (!v || document.hidden) return;
      const p = proRef.current;
      const wantHist = p.histogram;
      const wantPeak = p.peaking && !recRef.current; // berhenti saat merekam demi kelancaran video
      if (!wantHist && !wantPeak && !p.expo) return;
      const stats = processFrame(v, wantHist ? histRef.current : null, wantPeak ? peakRef.current : null);
      if (stats) statsRef.current = stats;
    };
    id = window.setTimeout(step, anaMsRef.current);
    return () => window.clearTimeout(id);
  }, []);

  // ---- R69: GUBERNUR PERFORMA pratinjau ----
  // Ukur fps pratinjau tiap detik (getVideoPlaybackQuality; perangkat tanpa
  // API ini → gubernur nonaktif, jujur, tanpa data palsu). Eskalasi bertingkat:
  //   level 1 -> analisis bingkai dilambatkan (260->520ms);
  //   level 2 -> pratinjau diturunkan ke 720p lewat applyConstraints.
  // DIJEDA selama merekam (mengubah resolusi di tengah rekam berisiko merusak
  // perekaman) dan saat tab tersembunyi. Pemulihan hanya melonggarkan kadens
  // analisis; resolusi kembali penuh saat stream hidup ulang (ganti kamera/
  // mode) — tanpa flip-flop. Logika keputusan ada di lib/perf.ts (teruji).
  const perfLvRef = useRef(0);
  const perfDownedRef = useRef(false);
  useEffect(() => {
    if (nat) return; // R76: gubernur fps web tak relevan di jalur native
    if (cam.status !== 'live') return;
    const v = videoRef.current;
    if (!v || typeof (v as any).getVideoPlaybackQuality !== 'function') return;
    perfLvRef.current = 0;      // stream baru = kesempatan baru (resolusi awal segar)
    anaMsRef.current = 260;
    perfDownedRef.current = false;
    let frames0 = -1;
    let t0 = 0;
    const samples: number[] = [];
    let hidup = true;
    const turunkan = async () => {
      if (perfDownedRef.current) return;
      const trk = cam.streamRef.current?.getVideoTracks()[0];
      if (!trk) return;
      try {
        await trk.applyConstraints({ width: { ideal: 1280 }, height: { ideal: 720 } });
        const st = trk.getSettings();
        if ((st.width ?? 1e9) <= 1300) {
          perfDownedRef.current = true;
          toast('Mode hemat performa aktif — pratinjau diturunkan ke 720p supaya mulus. Foto tetap disimpan dari kualitas terbaik yang didukung browser ini.', 'info', 5200);
        }
      } catch { /* perangkat menolak — gubernur diam saja */ }
    };
    const ukur = () => {
      if (!hidup) return;
      // R75: bump momen-jepret sedang aktif — frame bisa sesaat beku/berubah
      // ukuran; jangan sampel & reset jangkar supaya gubernur tidak salah baca
      // (penurunan 720p permanen karena satu jepretan = bug, bukan hemat).
      if (cam.capBusyRef.current) { frames0 = -1; t0 = 0; return; }
      const nowP = performance.now();
      let q: { totalVideoFrames?: number } | null = null;
      try { q = (v as any).getVideoPlaybackQuality() as { totalVideoFrames?: number }; } catch { q = null; }
      if (q && typeof q.totalVideoFrames === 'number') {
        if (frames0 >= 0 && t0 > 0 && nowP > t0) {
          const fps = ((q.totalVideoFrames - frames0) * 1000) / (nowP - t0);
          if (fps > 0 && fps < 120) samples.push(fps);
        }
        frames0 = q.totalVideoFrames;
        t0 = nowP;
      }
      if (samples.length > 16) samples.shift();
      if (recRef.current || document.hidden || samples.length < 3) return;
      const putusan = nextPerfLevel(perfLvRef.current, samples);
      if (putusan.action === 'tetap') return;
      perfLvRef.current = putusan.level;
      anaMsRef.current = analysisIntervalMs(putusan.level);
      if (putusan.action === 'perketat') toast('Pratinjau terasa berat — analisis bingkai dilambatkan otomatis biar tetap mulus.', 'info', 3000);
      else if (putusan.action === 'turunkan-resolusi') void turunkan();
      // 'longgarkan': pemulihan senyap, tanpa gebyur
    };
    const t = window.setInterval(ukur, 1000);
    return () => { hidup = false; window.clearInterval(t); };
  }, [cam.status]);

  // R69: gerbang pembaruan waterpass (tiltShouldUpdate — lihat lib/perf.ts).
  const tiltGateRef = useRef<{ v: number | null; at: number }>({ v: null, at: 0 });
  // ---- Waterpas: sensor kemiringan (best-effort; iPhone butuh izin) ----
  useEffect(() => {
    if (pro.grid !== 'level') return;
    let got = false;
    const h = (e: DeviceOrientationEvent) => {
      if (e.beta == null && e.gamma == null) return;
      got = true;
      setTiltKnown(true);
      const landscape = !matchMedia('(orientation: portrait)').matches;
      let t = landscape ? (e.beta ?? 0) : (e.gamma ?? 0);
      if (t > 90) t = 180 - t;
      if (t < -90) t = -180 - t;
      // R69: sensor datang +-60Hz — tanpa gerbang ini setTilt me-render ulang
      // SELURUH layar kamera 60x/dtk saat waterpass aktif. Kini: >=100ms DAN
      // geser >=0,5 derajat (atau barusan lewat titik datar). Lihat lib/perf.ts.
      const nowP = performance.now();
      if (!tiltShouldUpdate(tiltGateRef.current.v, t, tiltGateRef.current.at, nowP)) return;
      tiltGateRef.current = { v: t, at: nowP };
      setTilt(t);
    };
    addEventListener('deviceorientation', h);
    const to = window.setTimeout(() => { if (!got) setTiltKnown(false); }, 1600);
    return () => { removeEventListener('deviceorientation', h); window.clearTimeout(to); };
  }, [pro.grid]);

  // ---- Tanda lokasi (GPS) ----
  useEffect(() => {
    if (!pro.geo) { geoRef.current = null; setGeoState('off'); return; }
    if (!('geolocation' in navigator)) {
      setGeoState('error');
      toast('Perangkat ini tidak mendukung pembacaan lokasi.', 'err', 4000);
      setSettings({ pro: { ...proRef.current, geo: false } });
      return;
    }
    setGeoState('seek');
    const w = navigator.geolocation.watchPosition(
      (p) => {
        geoRef.current = { lat: p.coords.latitude, lon: p.coords.longitude, acc: p.coords.accuracy, at: p.timestamp };
        setGeoState('ok');
      },
      (e) => {
        if (e.code === e.PERMISSION_DENIED) {
          setGeoState('denied');
          toast('Izin lokasi ditolak — tanda lokasi dimatikan. Aktifkan izin lokasi untuk situs ini bila ingin memakainya.', 'err', 5200);
          setSettings({ pro: { ...proRef.current, geo: false } });
        } else {
          setGeoState('error');
          toast('Lokasi belum terbaca (dalam ruangan sering begini) — foto tetap bisa diambil tanpa tanda lokasi.', 'info', 4600);
        }
      },
      { enableHighAccuracy: true, maximumAge: 5000, timeout: 20000 },
    );
    return () => navigator.geolocation.clearWatch(w);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [pro.geo]);

  // ---- Terapkan ulang EV/ISO/WB tersimpan setiap kali kamera (re)dimulai ----
  useEffect(() => {
    if (cam.status !== 'live' || !cam.caps) { appliedRef.current = false; return; }
    if (appliedRef.current) return;
    appliedRef.current = true;
    const p = proRef.current;
    if (p.ev != null) void cam.applyPro('ev', p.ev);
    if (p.iso != null) void cam.applyPro('iso', p.iso);
    if (p.wbK != null) void cam.applyPro('wb', p.wbK);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [cam.status, cam.caps]);

  useEffect(() => () => { window.clearInterval(cdTimer.current); }, []);

  // ---- Kendali PRO ----
  async function applyProCtl(key: ProKey, value: number | null) {
    const r = await cam.applyPro(key, value);
    setProResult((s) => ({ ...s, [key]: r }));
    if (r === 'unsupported' && value != null) {
      toast('Perangkat ini tidak mendukung kendali tersebut (umum di iPhone/iOS) — dipulihkan ke otomatis.', 'info', 3600);
    }
    // Bila perangkat MENOLAK nilai manual, pulihkan ke otomatis agar label tidak berbohong.
    if (r === 'rejected' && value != null) void cam.applyPro(key, null);
    if (key === 'ev') setPro({ ev: r === 'applied' ? value : null });
    if (key === 'iso') setPro({ iso: r === 'applied' ? value : null });
    if (key === 'wb') setPro({ wbK: r === 'applied' ? value : null });
  }

  function slidePro(key: 'ev' | 'iso' | 'wbK' | 'focusDist', v: number) {
    setProSlide((s) => ({ ...s, [key]: v }));
    window.clearTimeout(slideTimers.current[key]);
    slideTimers.current[key] = window.setTimeout(() => {
      if (key === 'focusDist') void applyProCtl('focus', v);
      else void applyProCtl(key === 'wbK' ? 'wb' : key, v);
    }, 420);
  }

  async function resetProAll() {
    await cam.resetPro();
    setPro({ ev: null, iso: null, wbK: null });
    setProResult({});
    setProSlide((s) => ({ ...s, focusDist: null }));
    toast('EV/ISO/WB/Fokus dikembalikan ke otomatis (best-effort perangkat).', 'ok', 2600);
  }

  async function selectGrid(g: GridOpt) {
    if (g === 'level' && !tiltKnown) {
      try {
        const DOE = DeviceOrientationEvent as unknown as { requestPermission?: () => Promise<string> };
        if (typeof DOE?.requestPermission === 'function') {
          const r = await DOE.requestPermission();
          if (r !== 'granted') toast('Izin sensor kemiringan tidak diberikan — waterpas tampil tanpa data kemiringan.', 'info', 3200);
        }
      } catch { /* abaikan */ }
    }
    setPro({ grid: g });
  }

  function applyPresetValues(id: string, v: ProPresetValues) {
    const cur = proRef.current;
    setPro({ ...v, preset: id });
    // Kendali yang tidak dipakai preset → kembalikan ke otomatis (jujur, terverifikasi).
    if (v.ev == null && cur.ev != null) void applyProCtl('ev', null);
    if (v.iso == null && cur.iso != null) void applyProCtl('iso', null);
    if (v.wbK == null && cur.wbK != null) void applyProCtl('wb', null);
  }

  function saveCustomPreset() {
    const { grid, timer, aspect, histogram, peaking, expo, ev, iso, wbK } = proRef.current;
    setPro({ custom: { grid, timer, aspect, histogram, peaking, expo, ev, iso, wbK }, preset: 'kustom' });
    toast('Pengaturan saat ini disimpan sebagai preset Kustom.', 'ok', 2200);
  }

  // ---- Zoom (cubit) & fokus (ketuk) ----
  const pinchDist = (e: ReactTouchEvent<HTMLDivElement>): number => {
    if (e.touches.length < 2) return 0;
    const a = e.touches[0], b = e.touches[1];
    return Math.hypot(a.clientX - b.clientX, a.clientY - b.clientY);
  };

  function onPinchStart(e: ReactTouchEvent<HTMLDivElement>) {
    if (e.touches.length === 2 && cam.zoomRange) {
      pinchRef.current = { baseDist: pinchDist(e) || 1, baseZoom: cam.zoom };
    }
  }
  function onPinchMove(e: ReactTouchEvent<HTMLDivElement>) {
    const p = pinchRef.current;
    if (!p || !cam.zoomRange || e.touches.length < 2) return;
    const d = pinchDist(e);
    if (!d) return;
    const target = Math.min(cam.zoomRange.max, Math.max(cam.zoomRange.min, p.baseZoom * (d / p.baseDist)));
    const now = performance.now();
    if (now - lastZoomApply.current > 90) {
      lastZoomApply.current = now;
      void cam.applyZoom(target);
    }
  }
  function onPinchEnd(e: ReactTouchEvent<HTMLDivElement>) {
    if (e.touches.length < 2) pinchRef.current = null;
  }

  function onPreviewTap(e: ReactMouseEvent<HTMLDivElement>) {
    if (countdown != null) { cancelCountdown(); return; }
    if (e.target !== videoRef.current) return;
    const nowT = Date.now();
    const dbl = nowT - lastTap.current < 300;
    lastTap.current = nowT;
    if (dbl && cam.zoomRange) { void cam.applyZoom(cam.zoomRange.min); return; }
    if (!cam.focusOk) return;
    const rect = e.currentTarget.getBoundingClientRect();
    const px = e.clientX - rect.left;
    const py = e.clientY - rect.top;
    setFocusRing({ x: px, y: py, id: nowT });
    void cam.focusNow({ x: px, y: py }); // R76: titik ketuk diteruskan ke fokus native
  }

  const SyncIcon = !online ? CloudOff : Cloud;
  // R76: pesan izin kamera ditolak di APK mengarah ke pengaturan APLIKASI
  // (bukan pengaturan situs Chrome yang tak ada di WebView).
  const MSG_DENIED_NATIVE: [string, string] = ['Izin kamera ditolak', 'Buka Pengaturan HP → Aplikasi → aplikasi ini → Izin → Kamera → Izinkan, lalu buka lagi layar kamera.'];
  const m = cam.status === 'denied' && nat ? MSG_DENIED_NATIVE : MSG[cam.status];
  const chipText = !online ? 'Offline' : sync.upload ? `Mengunggah ${upPct}%` : sync.running ? 'Sinkron…' : pending ? `${pending} antre` : 'Aman';
  const chipCls = !online ? 'warn' : sync.upload || sync.running ? 'sel' : failed ? 'err' : 'ok';
  const zoomLabel = cam.zoomRange && cam.zoom > cam.zoomRange.min + cam.zoomRange.step / 2
    ? `${(cam.zoom / cam.zoomRange.min).toFixed(1)}×` : null;
  const caps = cam.caps;
  const activePreset = PRO_PRESETS.find((p) => p.id === pro.preset);
  const geoLabel = !pro.geo ? '' : geoState === 'ok' ? 'GPS ok' : geoState === 'seek' ? 'GPS mencari…' : geoState === 'denied' ? 'GPS ditolak' : 'GPS gagal';

  const capRow = (ok: boolean | undefined, label: string) => (
    <span className={`chip ${ok ? 'ok' : ''}`} title={ok ? 'Didukung perangkat ini' : 'Tidak didukung / tidak dilaporkan perangkat'}>{label} {ok ? '✓' : '✗'}</span>
  );

  function openProPanel() {
    cancelCountdown();
    setProSlide({
      ev: pro.ev ?? (caps?.ev ? (cam.proActual?.ev ?? caps.ev.min) : null),
      iso: pro.iso ?? (caps?.iso ? (cam.proActual?.iso ?? caps.iso.min) : null),
      wbK: pro.wbK ?? (caps?.wbK ? (cam.proActual?.wbK ?? caps.wbK.min) : null),
      focusDist: cam.proActual?.focusDist ?? (caps?.focusDistance ? caps.focusDistance.min : null),
    });
    setProResult({});
    setProOpen(true);
  }

  const shutterPress = () => {
    if (cam.mode === 'video') {
      if (vidBlocked) { toast(policy === 'blokir' ? BLOKIR_MSG : 'Perangkat Anda didelegasikan Untuk Foto', 'info', 4200); return; } // R49
      (cam.recording ? stopVideo : startVideo)();
      return;
    }
    fireShutter();
  };

  // ---- R80-apk TAHAP 2: RENDER layar kamera full native ----
  // Bypass total sesi kamera WebView: tidak ada pratinjau TextureView di balik
  // WebView transparan, tidak ada bridge per frame — semuanya di Activity.
  if (nat && fullMode) {
    return (
      <div className="cam" data-camtheme={pro.camTheme}>
        <div className="bar">
          <span className="brand"><i />{appName.toUpperCase()}</span>
          <span className="spacer" />
          <span className={`chip ${chipCls}`} aria-label="Status sinkronisasi">
            <SyncIcon size={14} />{chipText}
          </span>
          {policy !== '' && (
            <span className={`chip ${policy === 'blokir' ? 'err' : 'warn'}`} title="Delegasi capture perangkat ini — diatur admin">
              Delegasi: {policy === 'foto' ? 'Foto' : policy === 'video' ? 'Video' : 'Blokir'}
            </span>
          )}
          <button className="icon-btn" onClick={() => go('settings')} aria-label="Pengaturan"><Cog size={22} /></button>
        </div>
        {/* R82-apk Tahap 10: gear melayang — saat bar disembunyikan (fullscreen
            HP), ini satu-satunya jalan ke Pengaturan dari tab kamera */}
        <button className="icon-btn cam-gear" onClick={() => go('settings')} aria-label="Pengaturan"><Cog size={20} /></button>
        <div style={{ flex: 1, display: 'flex', flexDirection: 'column', gap: 12, alignItems: 'center', justifyContent: 'center', padding: 24, textAlign: 'center' }}>
          <Camera size={44} aria-hidden="true" />
          <p className="muted" style={{ maxWidth: 360 }}>
            Layar kamera <b>full native</b> — pratinjau langsung dari sensor,
            jepret &amp; rekam tanpa jeda. Hasil masuk alur simpan/nama yang sama
            seperti biasa.
          </p>
          {/* R82-apk: ringkasan pengaturan Pro yang dihormati layar native */}
          <p className="hint" style={{ margin: 0 }}>
            Pro: rasio {ASPECT_LABEL[pro.aspect]} · grid {GRID_LABEL[pro.grid]}
            {pro.timer > 0 ? ` · timer ${pro.timer} dtk` : ''}{pro.wmOn ? ' · watermark' : ''}
            {pro.ev != null ? ` · EV ${pro.ev}` : ''}
            {pro.histogram ? ' · histogram' : ''}{pro.peaking ? ' · peaking' : ''}{pro.expo ? ' · verif. eksposur' : ''}
          </p>
          <button className="btn block sel" style={{ maxWidth: 320 }} disabled={busy} onClick={() => void bukaFull('photo')}>
            <Camera size={18} /> JEPRET FOTO (native)
          </button>
          <button className="btn block" style={{ maxWidth: 320 }} disabled={busy || vidBlocked}
            title={vidBlocked ? 'Perangkat ini didelegasikan Untuk Foto' : undefined}
            onClick={() => void bukaFull('video')}>
            <Radio size={18} /> REKAM VIDEO (native)
          </button>
          <button className="btn" disabled={busy} onClick={() => setFullFacing((f) => (f === 'environment' ? 'user' : 'environment'))}>
            <SwitchCamera size={18} /> Kamera: {fullFacing === 'user' ? 'depan' : 'belakang'}
          </button>
          <button className="btn" disabled={busy} onClick={() => setFullMode(false)} title="Kembali ke kamera pratinjau di layar ini (jalur lama R76)">
            Mode pratinjau lama (di layar ini)
          </button>
          {busy && <p className="hint">Kamera native terbuka… hasil akan masuk otomatis.</p>}
        </div>
      </div>
    );
  }

  return (
    <div className={land ? 'cam cam-land' : 'cam'} data-camtheme={pro.camTheme}>
      {/* R67: bilah atas disembunyikan saat lanskap ringkas */}
      {!land && <div className="bar">
        <span className="brand"><i />{appName.toUpperCase()}</span>
        <span className="spacer" />
        {settings.activityName && <button className="chip sel" onClick={() => go('lists')} title="Project aktif">{settings.activityName}</button>}
        <span className={`chip ${chipCls}`} aria-label="Status sinkronisasi">
          <SyncIcon size={14} />{chipText}
        </span>
        {policy !== '' && (
          <span className={`chip ${policy === 'blokir' ? 'err' : 'warn'}`} title="Delegasi capture perangkat ini — diatur admin">
            Delegasi: {policy === 'foto' ? 'Foto' : policy === 'video' ? 'Video' : 'Blokir'}
          </span>
        )}
        <button className="icon-btn" onClick={() => go('settings')} aria-label="Pengaturan"><Cog size={22} /></button>
      </div>}
      {/* R82-apk Tahap 10: gear melayang fullscreen — bar atas disembunyikan di
          mode fullscreen HP, gear ini menggantikan pintu ke Pengaturan.
          Hanya portrait; lanskap ringkas memang tanpa chrome. */}
      {!land && (
        <button className="icon-btn cam-gear" onClick={() => go('settings')} aria-label="Pengaturan"><Cog size={20} /></button>
      )}

      <div ref={prevRef} className={`preview ${pro.histogram ? 'with-hist' : ''}`} onClick={onPreviewTap} onTouchStart={onPinchStart} onTouchMove={onPinchMove} onTouchEnd={onPinchEnd} onTouchCancel={onPinchEnd}>
        <video ref={videoRef} playsInline muted autoPlay className={cam.facing === 'user' ? 'mirror' : ''} />
        {/* R101 FREEZE-SHOT: foto beku menutupi pratinjau hidup selama memproses
            — sensor boleh lompat/bump di baliknya tanpa terlihat; chip proses
            menandakan aplikasi sedang bekerja, bukan lag. */}
        {cam.shotOverlay && <FreezeShot canvas={cam.shotOverlay} mirror={cam.facing === 'user'} />}
        {cam.shotBusy && cam.shotOverlay && <div className="procchip" role="status">Memproses…</div>}
        {sync.upload && (
          <div className="upbar-wrap" role="progressbar" aria-valuenow={upPct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres unggah">
            <div className="upbar" style={{ width: `${upPct}%` }} />
          </div>
        )}

        {cam.status === 'live' && pro.grid !== 'off' && (pro.grid === 'level' ? (
          <div className="levelov" aria-hidden="true">
            <div className="levelline" style={{ transform: `rotate(${(tilt ?? 0) * -1}deg)`, borderColor: levelColor(tilt ?? 90) }} />
            <span className="lvlbadge" style={{ color: levelColor(tilt ?? 90) }}>{tiltKnown && tilt != null ? `${Math.round(Math.abs(tilt))}°` : '--'}</span>
            {!tiltKnown && <span className="lvlhint">data kemiringan tidak tersedia di perangkat ini</span>}
          </div>
        ) : (
          <div className={`grid-ov ${pro.grid === 'golden' ? 'golden' : pro.grid === 'center' ? 'center' : ''}`} aria-hidden="true" />
        ))}

        {cam.status === 'live' && pro.aspect !== 'free' && !cam.recording && (
          <div className="aspectov" aria-hidden="true"><div className={`aframe a${pro.aspect.replace(':', '')}`} /></div>
        )}

        <canvas ref={peakRef} className={`peakov ${pro.peaking && !cam.recording && cam.status === 'live' ? 'on' : ''}`} aria-hidden="true" />
        {!land && pro.histogram && cam.status === 'live' && (
          <canvas ref={histRef} className="histchip" width={216} height={88} aria-label="Histogram luminansi langsung" />
        )}

        <div key={flash} className={`flash ${flash ? 'go' : ''}`} />

        {countdown != null && (
          <div className="cdov" role="status">
            <span key={countdown} className="cdnum">{countdown}</span>
            <span className="cdhint">ketuk layar untuk membatalkan</span>
          </div>
        )}

        {zoomLabel && <div className="zoomchip" role="status">{zoomLabel}</div>}
        {focusRing && <div key={focusRing.id} className="focusring" style={{ left: focusRing.x - 28, top: focusRing.y - 28 }} onAnimationEnd={() => setFocusRing(null)} />}

        {!land && cam.status === 'live' && (
          <div className="chips-topleft">
            <button className="prochip" onClick={(e) => { e.stopPropagation(); openProPanel(); }} aria-label="Buka panel Mode PRO" aria-expanded={proOpen}>
              <SlidersHorizontal size={14} />PRO
            </button>
            {/* R103: OFFLINE — ikon kuning berdenyut semi-transparan DI SAMPING tombol PRO
                (pengganti banner global yang panjang — biar bersih). Ketuk = keterangan. */}
            {!online && (
              <button className="offchip" onClick={(e) => { e.stopPropagation(); toast('Offline — foto & data aman di perangkat. Unggahan & sinkron lanjut otomatis saat tersambung.', 'info', 5200); }} aria-label="Offline — foto & data aman di perangkat. Ketuk untuk keterangan." title="Offline — foto & data aman di perangkat">
                <WifiOff size={13} />
              </button>
            )}
          </div>
        )}

        {/* R87: PANDUAN RASIO — area di luar bingkai jepret digelapkan supaya
            apa yang terlihat di DALAM bingkai = persis yang tersimpan. Akar
            keluhan "hasil menyempit padahal pratinjau luas": rasio PRO aktif
            (mis. 4:3) tapi pratinjau tak pernah menunjukkan batasnya. */}
        {cam.status === 'live' && !cam.recording && prect && (() => {
          const g = aspectGuideRect(prect.w, prect.h, pro.aspect);
          if (!g) return null;
          return (
            <div className="aspect-guide" aria-hidden="true">
              {g.y > 0 && <div className="ag-dim" style={{ left: 0, top: 0, width: '100%', height: g.y }} />}
              {g.y + g.h < prect.h && <div className="ag-dim" style={{ left: 0, top: g.y + g.h, width: '100%', height: prect.h - g.y - g.h }} />}
              {g.x > 0 && <div className="ag-dim" style={{ left: 0, top: g.y, width: g.x, height: g.h }} />}
              {g.x + g.w < prect.w && <div className="ag-dim" style={{ left: g.x + g.w, top: g.y, width: prect.w - g.x - g.w, height: g.h }} />}
              <div className="ag-keep" style={{ left: g.x, top: g.y, width: g.w, height: g.h }} />
            </div>
          );
        })()}
        {/* R85: pil zoom cepat pindah KE DALAM pratinjau, tepat di atas
            modepill — dulu menumpuk di kolom rana & menimpa FOTO/VIDEO. */}
        {!land && cam.zoomRange && cam.status === 'live' && !cam.recording && quickZoomSteps(cam.zoomRange).length > 1 && (
          <div className="zoompills" role="group" aria-label="Zoom cepat">
            {quickZoomSteps(cam.zoomRange).map((s) => (
              <button key={s.label} className={zoomStepActive(cam.zoom, cam.zoomRange, s.value) ? 'sel' : ''} onClick={() => void cam.applyZoom(s.value)} aria-pressed={zoomStepActive(cam.zoom, cam.zoomRange, s.value)}>{s.label}</button>
            ))}
          </div>
        )}
        {/* R86: FOTO & VIDEO DIPISAH (coretan merah pengguna — "rawan salah
            pencet"): dua pil TERPISAH kiri & kanan, tidak pernah bersebelahan.
            Posisi & gaya diatur .moderow/.modebtn (app.css), berlaku semua tema. */}
        {cam.status === 'live' && !cam.recording && (
          <div className="moderow" role="radiogroup" aria-label="Mode kamera">
            <button className={'modebtn mb-foto' + (cam.mode === 'photo' ? ' sel' : '')} role="radio" aria-checked={cam.mode === 'photo'} onClick={() => { cancelCountdown(); if (fotoBlocked) { toast(policy === 'blokir' ? BLOKIR_MSG : 'Perangkat Anda didelegasikan Untuk Video', 'info', 4200); return; } cam.setMode('photo'); }}>FOTO</button>
            <button className={'modebtn mb-vid' + (cam.mode === 'video' ? ' sel' : '')} role="radio" aria-checked={cam.mode === 'video'} disabled={nat && cam.videoOk === false} title={nat && cam.videoOk === false ? 'Perekaman video tidak didukung perangkat ini' : undefined} onClick={() => { cancelCountdown(); if (vidBlocked) { toast(policy === 'blokir' ? BLOKIR_MSG : 'Perangkat Anda didelegasikan Untuk Foto', 'info', 4200); return; } cam.setMode('video'); }}>VIDEO</button>
          </div>
        )}
        {cam.recording && (
          <div className="recpill" role="status">
            <span className="recdot" /><RecClock msRef={cam.recMsRef} /> / {fmtMs(cam.maxRecMs)}
          </div>
        )}
        {remoteOn && (
          <div className="remotepill" role="status"><span className="livedot" />{castLabel(cast)}</div>
        )}
        {cam.recording && (
          <canvas ref={waveRef} className="peakmet" aria-hidden="true" />
        )}

        <button className="btn primary remotebtn desktop-only" onClick={fireRemote}>
          <Radio size={18} />Jepret Remote
        </button>

        {!land && drafts.length > 0 && cam.status === 'live' && (
          <div className="draft-banner"><button onClick={() => go('review', drafts[drafts.length - 1].id)}>{drafts.length} hasil menunggu diberi nama — lanjutkan</button></div>
        )}
        {/* R47: panel pra-jepret — persenjataan anak & kegiatan SEBELUM memotret.
            R67: disembunyikan saat lanskap ringkas (persenjataan dari posisi tegak
            tetap berlaku untuk jepretan lanskap — hasil tetap bernama). */}
        {/* R82-apk Tahap 11: keterangan project PINDAH KE ATAS pratinjau —
            tidak lagi menimpa FOTO/VIDEO & pil zoom di bawah. Bisa
            disembunyikan (chevron) → tombol info transparan mengembalikannya. */}
        {!land && cam.status === 'live' && !cam.recording && preHide && (
          <button className="icon-btn preinfo" onClick={() => togglePreHide(false)}
            aria-label="Tampilkan keterangan project"><Info size={18} /></button>
        )}
        {!land && cam.status === 'live' && !cam.recording && !preHide && (
          <div className="next-banner" style={{ cursor: 'pointer' }} onClick={() => setPreCapOpen(true)} role="button" tabIndex={0}
            onKeyDown={(e) => { if (e.key === 'Enter' || e.key === ' ') setPreCapOpen(true); }}
            aria-label={armed ? 'Ubah pilihan data anak dan judul kegiatan' : 'Pilih data anak dan judul kegiatan sebelum memotret'}>
            <span style={{ flex: 1, opacity: armed ? 1 : 0.85 }}>
              {isUmumActive ? (
                <>Dokumentasi umum{settings.activityName ? <> · <b>{settings.activityName}</b></> : ''} — hasil langsung tersimpan</>
              ) : armed ? (
                <>Jepretan berikutnya: <b>{armedNames.join(', ')}</b>{pre?.className ? ` · ${pre.className}` : ''}{settings.activityName ? ` · ${settings.activityName}` : ''}</>
              ) : (
                <>Pilih <b>data anak & judul kegiatan</b> sebelum memotret — hasil langsung bernama, tanpa form ulas</>
              )}
            </span>
            {armed && (
              <button onClick={(e) => { e.stopPropagation(); setSettings({ preCap: null, pendingChild: null }); }}
                aria-label="Lepas pilihan (hasil berikutnya masuk draf ulas)">✕</button>
            )}
            <button onClick={(e) => { e.stopPropagation(); togglePreHide(true); }}
              aria-label="Sembunyikan keterangan project"><ChevronUp size={16} /></button>
          </div>
        )}
        {m && (
          <div className="cam-msg"><h3 style={{ margin: 0 }}>{m[0]}</h3><p>{m[1]}</p>
            <button className="btn primary" style={{ justifySelf: 'center' }} onClick={cam.retry}><RefreshCw size={18} />Coba lagi</button></div>
        )}
      </div>

      {/* R68: kontrol lanskap ringkas, tata letak ala kamera bawaan — alat
          (lampu/grid/info + ikon PRO) jadi REL VERTIKAL di POJOK KIRI ATAS
          (permintaan pengguna: "geser ke pojok kiri atas biar enak lihatnya"),
          rana bulat besar tetap di kanan-bawah, pil Foto/Video tetap atas-tengah.
          Ikon PRO membuka menu ringkas HANYA IKON 3×3 TANPA TEKS (nilai = lencana
          kecil; teks penuh menunggu posisi tegak) supaya tak mengganggu UI
          lanskap yang kecil. Tata letak lanskap lengkap tetap ditunda. */}
      {land ? (
        <div className="land-ui">
          {!proOpen && (
            <div className="land-rail">
              {cam.torchOk && <button className={`icon-btn ${cam.torchOn ? 'on' : ''}`} onClick={cam.toggleTorch} aria-label={`Lampu ${cam.torchOn ? 'menyala — ketuk untuk mematikan' : 'mati — ketuk untuk menyalakan'}`} title="Lampu">{cam.torchOn ? <Zap size={22} /> : <ZapOff size={22} />}</button>}
              <button className={`icon-btn ${pro.grid !== 'off' ? 'on' : ''}`} onClick={() => { const i = GRID_CYCLE.indexOf(pro.grid); void selectGrid(GRID_CYCLE[(i + 1) % GRID_CYCLE.length]); }} aria-label={`Gaya grid: ${GRID_LABEL[pro.grid]} (ketuk untuk ganti)`} title={`Grid: ${GRID_LABEL[pro.grid]}`}><Grid3x3 size={22} /></button>
              <button className="icon-btn" onClick={() => setLandInfo(true)} aria-label="Info mode lanskap" title="Mode lanskap ringkas"><Info size={22} /></button>
              {!online && <button className="icon-btn offrail" onClick={() => toast('Offline — foto & data aman di perangkat. Unggahan & sinkron lanjut otomatis saat tersambung.', 'info', 5200)} aria-label="Offline — ketuk untuk keterangan" title="Offline — foto & data aman di perangkat"><WifiOff size={22} /></button>}
              <button className="icon-btn" onClick={() => openProPanel()} aria-label="Buka menu Mode PRO ringkas (ikon saja)" title="Mode PRO ringkas (ikon saja — pengaturan ber-teks penuh ada di posisi tegak)"><SlidersHorizontal size={22} /></button>
            </div>
          )}
          {proOpen && (
            <div className="landpro" role="dialog" aria-label="Menu Mode PRO ringkas — ikon saja">
              <button className="icon-btn" onClick={() => setProOpen(false)} aria-label="Tutup menu PRO" title="Tutup"><X size={22} /></button>
              <button className={`icon-btn ${pro.timer > 0 ? 'on' : ''}`} onClick={() => { const i = TIMER_OPTS.indexOf(pro.timer); setPro({ timer: TIMER_OPTS[(i + 1) % TIMER_OPTS.length] }); }} aria-label={`Timer: ${pro.timer > 0 ? pro.timer + ' detik' : 'mati'} (ketuk untuk ganti)`} title={`Timer: ${pro.timer > 0 ? pro.timer + ' dtk' : 'mati'}`}><Timer size={22} />{pro.timer > 0 && <span className="lpbadge">{pro.timer}</span>}</button>
              <button className={`icon-btn ${pro.aspect !== 'free' ? 'on' : ''}`} onClick={() => { const list: AspectOpt[] = ['free', '4:3', '16:9', '1:1']; const i = list.indexOf(pro.aspect); setPro({ aspect: list[(i + 1) % list.length] }); }} aria-label={`Rasio foto: ${ASPECT_LABEL[pro.aspect]} (ketuk untuk ganti)`} title={`Rasio foto: ${ASPECT_LABEL[pro.aspect]}`}><Crop size={22} />{pro.aspect !== 'free' && <span className="lpbadge">{pro.aspect}</span>}</button>
              <button className={`icon-btn ${pro.histogram ? 'on' : ''}`} onClick={() => setPro({ histogram: !pro.histogram })} aria-pressed={pro.histogram} aria-label={`Histogram langsung: ${pro.histogram ? 'nyala' : 'mati'} (grafiknya tampil di posisi tegak)`} title="Histogram langsung — grafiknya tampil di posisi tegak"><BarChart3 size={22} /></button>
              <button className={`icon-btn ${pro.peaking ? 'on' : ''}`} onClick={() => setPro({ peaking: !pro.peaking })} aria-pressed={pro.peaking} aria-label={`Focus peaking: ${pro.peaking ? 'nyala' : 'mati'}`} title="Focus peaking — sorot area tajam"><Focus size={22} /></button>
              <button className={`icon-btn ${pro.expo ? 'on' : ''}`} onClick={() => setPro({ expo: !pro.expo })} aria-pressed={pro.expo} aria-label={`Verifikasi eksposur: ${pro.expo ? 'nyala' : 'mati'}`} title="Verifikasi eksposur setelah jepret"><Ruler size={22} /></button>
              <button className={`icon-btn ${pro.geo ? 'on' : ''}`} onClick={() => setPro({ geo: !pro.geo })} aria-pressed={pro.geo} aria-label={`Tanda lokasi GPS: ${pro.geo ? 'nyala' : 'mati'}`} title="Tanda lokasi (GPS) pada foto"><MapPin size={22} /></button>
              <button className={`icon-btn ${pro.wmOn ? 'on' : ''}`} onClick={() => setPro({ wmOn: !pro.wmOn })} aria-pressed={pro.wmOn} aria-label={`Watermark: ${pro.wmOn ? 'nyala' : 'mati'} (teks watermark diatur di posisi tegak)`} title="Watermark pada foto — teksnya diatur di posisi tegak"><Stamp size={22} /></button>
              <button className="icon-btn on" onClick={() => { const i = CAM_THEMES.indexOf(pro.camTheme); setPro({ camTheme: CAM_THEMES[(i + 1) % CAM_THEMES.length] }); }} aria-label={`Tema tampilan kamera: ${CAM_THEME_LABEL[pro.camTheme]} (ketuk untuk ganti)`} title={`Tema tampilan: ${CAM_THEME_LABEL[pro.camTheme]} — ketuk untuk ganti (efeknya langsung terlihat)`}><Palette size={22} /></button>
            </div>
          )}
          <div className="shutter-wrap">
            {/* R82-apk Tahap 9: pil zoom cepat ala One UI — R85: sadar rentang */}
            {cam.zoomRange && quickZoomSteps(cam.zoomRange).length > 1 && cam.status === 'live' && !cam.recording && (
              <div className="zoompills" role="group" aria-label="Zoom cepat">
                {quickZoomSteps(cam.zoomRange).map((s) => (
                  <button key={s.label} className={zoomStepActive(cam.zoom, cam.zoomRange, s.value) ? 'sel' : ''} onClick={() => void cam.applyZoom(s.value)} aria-pressed={zoomStepActive(cam.zoom, cam.zoomRange, s.value)}>{s.label}</button>
                ))}
              </div>
            )}
            <button
              className={`shutter ${cam.mode === 'video' ? 'vid' : ''} ${cam.recording ? 'rec' : ''}`}
              onClick={shutterPress}
              disabled={cam.status !== 'live' || busy || countdown != null}
              aria-label={cam.recording ? 'Hentikan perekaman' : cam.mode === 'video' ? `Mulai merekam video (maks ${fmtMs(cam.maxRecMs)})` : 'Ambil foto'}
            />
          </div>
        </div>
      ) : (
      <div className="controls">
        {/* R29: rana diposisikan TEPAT di tengah layar (absolut) — tidak tergesar
            lebar tombol samping; thumbnail galeri dibuat lebih kecil (40px). */}
        <div className="side">
          <button className="thumb-btn" style={thumbUrl ? { backgroundImage: `url(${thumbUrl})` } : undefined} onClick={() => go('gallery')} aria-label="Hasil terakhir dan galeri">
            {!thumbUrl && <ImageIcon size={18} />}
          </button>
          {/* R56: mic — rekam suara; kamera dimatikan sementara demi baterai. */}
          <button className={`icon-btn ${recOpen ? 'on' : ''}`} onClick={() => setRecOpen(true)} aria-label="Rekam audio — kamera berhenti sementara" aria-pressed={recOpen} title="Rekam audio — kamera berhenti sementara demi baterai"><Mic size={22} /></button>
          <button className={`icon-btn ${remoteOn ? 'on' : ''}`} onClick={() => { const v = !remoteOn; setRemoteOn(v); toast(v ? 'Mode Remote AKTIF — laptop dapat melihat bidangan & memicu jepretan.' : 'Mode Remote dimatikan.', v ? 'ok' : 'info', 2600); }} aria-label="Mode remote (izinkan jepret dari perangkat lain)" aria-pressed={remoteOn}><Radio size={22} /></button>
        </div>
        <div className="shutter-wrap">
          {/* R85: pil zoom cepat pindah ke pratinjau (di atas modepill) —
              kolom rana kini hanya rana + cip timer/tombol frame. */}
          {pro.timer > 0 && cam.mode === 'photo' && cam.status === 'live' && !cam.recording && (
            <span className="timerchip" title="Timer aktif — ketuk untuk mematikan" onClick={() => { cancelCountdown(); setPro({ timer: 0 }); }}><Timer size={13} />{pro.timer}s</span>
          )}
          {/* R87: chip rasio — rasio aktif selalu terlihat & bisa diganti cepat
              (Bebas → 4:3 → 16:9 → 1:1) tanpa buka menu PRO. Hasil mengikuti
              bingkai panduan di pratinjau. */}
          {pro.aspect !== 'free' && cam.status === 'live' && (
            <span className="aspectchip" title="Rasio foto aktif — ketuk untuk ganti (Bebas = seluas pratinjau)" onClick={() => { const list: AspectOpt[] = ['free', '4:3', '16:9', '1:1']; const i = list.indexOf(pro.aspect); setPro({ aspect: list[(i + 1) % list.length] }); }}><Crop size={13} />{pro.aspect}</span>
          )}
          {cam.recording && (
            <button className="btn grabframe" onClick={grabNow} aria-label="Ambil foto frame saat merekam">
              <Camera size={18} />Frame
            </button>
          )}
          <button
            className={`shutter ${cam.mode === 'video' ? 'vid' : ''} ${cam.recording ? 'rec' : ''}`}
            onClick={shutterPress}
            disabled={cam.status !== 'live' || busy || countdown != null}
            aria-label={cam.recording ? 'Hentikan perekaman' : cam.mode === 'video' ? `Mulai merekam video (maks ${fmtMs(cam.maxRecMs)})` : pro.timer > 0 ? `Ambil foto dengan timer ${pro.timer} detik` : 'Ambil foto'}
          />
        </div>
        <div className="side r">
          {cam.torchOk && <button className={`icon-btn ${cam.torchOn ? 'on' : ''}`} onClick={cam.toggleTorch} aria-label="Lampu">{cam.torchOn ? <Zap size={22} /> : <ZapOff size={22} />}</button>}
          <button className={`icon-btn ${pro.grid !== 'off' ? 'on' : ''}`} onClick={() => { const i = GRID_CYCLE.indexOf(pro.grid); void selectGrid(GRID_CYCLE[(i + 1) % GRID_CYCLE.length]); }} aria-label={`Gaya grid: ${GRID_LABEL[pro.grid]} (ketuk untuk ganti)`} title={`Grid: ${GRID_LABEL[pro.grid]}`}><Grid3x3 size={22} /></button>
          <button className="icon-btn" onClick={cam.switchFacing} disabled={cam.recording} aria-label="Ganti kamera"><SwitchCamera size={22} /></button>
        </div>
      </div>
      )}

      {/* R67: bilah info disembunyikan saat lanskap ringkas */}
      {!land && (
      <div className="infobar">
        <span>{lastNamed ? <>Terakhir: <b>{lastNamed.childName}</b></> : 'Ambil foto, lalu beri nama anak'}</span>
        <span className="spacer" />
        <span>{cam.status === 'live'
          ? `Kamera ${cam.facing === 'user' ? 'depan' : 'belakang'}${cam.info ? ` · ${cam.info}` : ''}${cam.mode === 'video' ? ' · VIDEO' : ''}${remoteOn ? ' · REMOTE' : ''}${geoLabel ? ` · ${geoLabel}` : ''}${dev.label ? ` · ${dev.label}` : ''}`
          : cam.status === 'starting' ? 'Memulai kamera…' : 'Kamera nonaktif'}</span>
      </div>
      )}

      {/* R85: panel PRO dirombak — sheet besar (menutupi layar) diganti
          DOCK IKON kompak: ketuk ikon = nilai langsung berganti (siklus /
          nyala-mati), ikon ber-slider (EV/ISO/WB/fokus) + preset/watermark/
          kemampuan membuka modal kecil fokus — tinggal klik-klik. Pola yang
          sama dgn menu PRO lanskap (.landpro). State & verifikasi perangkat
          tidak berubah (setPro/applyProCtl/slidePro dipakai apa adanya). */}
      {proOpen && !land && (
        <div className="prodim" onClick={(e) => { if (e.target === e.currentTarget) { setProOpen(false); setProSub(null); } }}>
          <div className="prodock" role="dialog" aria-label="Menu Mode PRO — kumpulan ikon">
            <div className="prodock-head">
              <b><SlidersHorizontal size={14} />MODE PRO</b>
              <button className="icon-btn" onClick={() => { setProOpen(false); setProSub(null); }} aria-label="Tutup menu PRO"><X size={18} /></button>
            </div>
            <div className="prodock-grid">
              <button className="pdico" onClick={() => setProSub('preset')} aria-label={'Preset adegan: ' + (activePreset ? activePreset.name : 'standar') + ' — ketuk untuk memilih'} title="Preset adegan"><Sparkles size={20} /><span className="pdbadge">{activePreset ? activePreset.name : 'Standar'}</span></button>
              <button className={'pdico' + (pro.grid !== 'off' ? ' on' : '')} onClick={() => { const i = GRID_CYCLE.indexOf(pro.grid); void selectGrid(GRID_CYCLE[(i + 1) % GRID_CYCLE.length]); }} aria-label={'Gaya grid: ' + GRID_LABEL[pro.grid] + ' — ketuk untuk ganti'} title={'Grid: ' + GRID_LABEL[pro.grid]}><Grid3x3 size={20} />{pro.grid !== 'off' && <span className="pdbadge">{GRID_SHORT[pro.grid]}</span>}</button>
              <button className={'pdico' + (pro.timer > 0 ? ' on' : '')} onClick={() => { const i = TIMER_OPTS.indexOf(pro.timer); setPro({ timer: TIMER_OPTS[(i + 1) % TIMER_OPTS.length] }); }} aria-label={'Timer: ' + (pro.timer > 0 ? pro.timer + ' detik' : 'mati') + ' — ketuk untuk ganti'} title="Timer"><Timer size={20} />{pro.timer > 0 && <span className="pdbadge">{pro.timer}s</span>}</button>
              <button className={'pdico' + (pro.aspect !== 'free' ? ' on' : '')} onClick={() => { const list: AspectOpt[] = ['free', '4:3', '16:9', '1:1']; const i = list.indexOf(pro.aspect); setPro({ aspect: list[(i + 1) % list.length] }); }} aria-label={'Rasio foto: ' + ASPECT_LABEL[pro.aspect] + ' — ketuk untuk ganti'} title="Rasio foto"><Crop size={20} />{pro.aspect !== 'free' && <span className="pdbadge">{pro.aspect}</span>}</button>
              <button className={'pdico' + (pro.histogram ? ' on' : '')} onClick={() => setPro({ histogram: !pro.histogram })} aria-pressed={pro.histogram} aria-label={'Histogram langsung: ' + (pro.histogram ? 'nyala' : 'mati')} title="Histogram langsung"><BarChart3 size={20} /></button>
              <button className={'pdico' + (pro.peaking ? ' on' : '')} onClick={() => setPro({ peaking: !pro.peaking })} aria-pressed={pro.peaking} aria-label={'Focus peaking: ' + (pro.peaking ? 'nyala' : 'mati')} title="Focus peaking"><Focus size={20} /></button>
              <button className={'pdico' + (pro.expo ? ' on' : '')} onClick={() => setPro({ expo: !pro.expo })} aria-pressed={pro.expo} aria-label={'Verifikasi eksposur: ' + (pro.expo ? 'nyala' : 'mati')} title="Verifikasi eksposur setelah jepret"><Ruler size={20} /></button>
              <button className={'pdico' + (pro.geo ? ' on' : '')} onClick={() => setPro({ geo: !pro.geo })} aria-pressed={pro.geo} aria-label={'Tanda lokasi GPS: ' + (pro.geo ? 'nyala' : 'mati')} title="Tanda lokasi (GPS) pada foto"><MapPin size={20} /></button>
              <button className={'pdico' + (pro.wmOn ? ' on' : '')} onClick={() => { if (pro.wmOn) setPro({ wmOn: false }); else { setPro({ wmOn: true }); setProSub('wm'); } }} aria-pressed={pro.wmOn} aria-label={'Watermark: ' + (pro.wmOn ? 'nyala — ketuk untuk matikan' : 'mati — ketuk untuk nyalakan & atur teks')} title="Watermark pada foto"><Stamp size={20} />{pro.wmOn && <span className="pdbadge">T</span>}</button>
              <button className="pdico on" onClick={() => { const i = CAM_THEMES.indexOf(pro.camTheme); setPro({ camTheme: CAM_THEMES[(i + 1) % CAM_THEMES.length] }); }} aria-label={'Tema tampilan kamera: ' + CAM_THEME_LABEL[pro.camTheme] + ' — ketuk untuk ganti'} title={'Tema tampilan: ' + CAM_THEME_LABEL[pro.camTheme]}><Palette size={20} /><span className="pdbadge">{CAM_THEME_LABEL[pro.camTheme].slice(0, 5)}</span></button>
              {!!caps?.ev && <button className="pdico" onClick={() => setProSub('ev')} aria-label={'Eksposur EV — ' + (pro.ev == null ? 'otomatis' : 'tersimpan ' + pro.ev) + ' — ketuk untuk atur'} title="Eksposur (EV)"><Sun size={20} /><span className="pdbadge">{pro.ev == null ? 'A' : String(pro.ev)}</span></button>}
              {!!caps?.iso && <button className="pdico" onClick={() => setProSub('iso')} aria-label={'ISO — ' + (pro.iso == null ? 'otomatis' : 'tersimpan ' + pro.iso) + ' — ketuk untuk atur'} title="ISO"><Aperture size={20} /><span className="pdbadge">{pro.iso == null ? 'A' : 'ISO'}</span></button>}
              {!!caps?.wbK && <button className="pdico" onClick={() => setProSub('wb')} aria-label={'White balance — ' + (pro.wbK == null ? 'otomatis' : 'tersimpan ' + pro.wbK + 'K') + ' — ketuk untuk atur'} title="White balance (Kelvin)"><Thermometer size={20} /><span className="pdbadge">{pro.wbK == null ? 'A' : pro.wbK + 'K'}</span></button>}
              {caps?.focusDistance != null && caps.focusModes.includes('manual') && <button className="pdico" onClick={() => setProSub('focus')} aria-label="Jarak fokus manual — ketuk untuk atur" title="Fokus manual"><Crosshair size={20} /></button>}
              <button className="pdico" onClick={() => setProSub('caps')} aria-label="Kemampuan perangkat ini" title="Kemampuan perangkat"><Info size={20} /></button>
              <button className="pdico" onClick={() => void resetProAll()} aria-label="Kembalikan EV/ISO/WB/fokus ke otomatis" title="Kembalikan EV/ISO/WB/Fokus ke otomatis"><RotateCcw size={20} /></button>
            </div>
          </div>
        </div>
      )}

      {/* R85: modal kecil fokus PRO — dibuka dari dock ikon. */}
      {proSub && !land && (
        <div className="modal" onClick={(e) => { if (e.target === e.currentTarget) setProSub(null); }}>
          <div className="sheet prosub" role="dialog" aria-label="Pengaturan Mode PRO">
            {proSub === 'preset' && (<>
              <div className="prohead"><h2><Sparkles size={16} />Preset adegan</h2><button className="icon-btn" onClick={() => setProSub(null)} aria-label="Tutup"><X size={18} /></button></div>
              <div className="row wrap" style={{ gap: 6 }}>
                {PRO_PRESETS.map((p) => (
                  <button key={p.id} className={'chip' + (pro.preset === p.id ? ' sel' : '')} onClick={() => applyPresetValues(p.id, p.values)} title={p.hint}>{p.name}</button>
                ))}
                {pro.custom && <button className={'chip' + (pro.preset === 'kustom' ? ' sel' : '')} onClick={() => applyPresetValues('kustom', pro.custom!)}>Kustom</button>}
                <button className="chip" onClick={saveCustomPreset} title="Simpan pengaturan saat ini sebagai preset Kustom">+ Simpan kustom</button>
              </div>
              {activePreset && <p className="hint" style={{ marginTop: 6 }}>{activePreset.name}: {activePreset.hint}.</p>}
              <button className="btn primary block" style={{ marginTop: 10 }} onClick={() => setProSub(null)}>Selesai</button>
            </>)}
            {proSub === 'ev' && !!caps?.ev && (<>
              <div className="prohead"><h2><Sun size={16} />Eksposur (EV)</h2><button className="icon-btn" onClick={() => setProSub(null)} aria-label="Tutup"><X size={18} /></button></div>
              <div className="prorow">
                <div className="prolabel">Eksposur <span className={'prores ' + (proResult.ev ?? '')}>{proResult.ev ? RESULT_LABEL[proResult.ev] : pro.ev == null ? 'otomatis' : 'tersimpan ' + pro.ev}</span></div>
                <div className="proctl">
                  <input type="range" min={caps.ev.min} max={caps.ev.max} step={caps.ev.step} value={proSlide.ev ?? caps.ev.min} onChange={(e) => slidePro('ev', Number(e.target.value))} aria-label="Eksposur EV" />
                  <button className="chip" onClick={() => { setProSlide((s) => ({ ...s, ev: null })); void applyProCtl('ev', null); }}>Auto</button>
                </div>
              </div>
              <p className="hint">Setiap perubahan diverifikasi ulang dari perangkat. Bila label menulis "DITOLAK", perangkat menolak nilainya dan kembali ke otomatis — kejujuran perangkat, bukan galat aplikasi.</p>
              <button className="btn primary block" style={{ marginTop: 10 }} onClick={() => setProSub(null)}>Selesai</button>
            </>)}
            {proSub === 'iso' && !!caps?.iso && (<>
              <div className="prohead"><h2><Aperture size={16} />ISO</h2><button className="icon-btn" onClick={() => setProSub(null)} aria-label="Tutup"><X size={18} /></button></div>
              <div className="prorow">
                <div className="prolabel">ISO <span className={'prores ' + (proResult.iso ?? '')}>{proResult.iso ? RESULT_LABEL[proResult.iso] : pro.iso == null ? 'otomatis' : 'tersimpan ' + pro.iso}</span></div>
                <div className="proctl">
                  <input type="range" min={caps.iso.min} max={caps.iso.max} step={caps.iso.step} value={proSlide.iso ?? caps.iso.min} onChange={(e) => slidePro('iso', Number(e.target.value))} aria-label="ISO" />
                  <button className="chip" onClick={() => { setProSlide((s) => ({ ...s, iso: null })); void applyProCtl('iso', null); }}>Auto</button>
                </div>
              </div>
              <button className="btn primary block" style={{ marginTop: 10 }} onClick={() => setProSub(null)}>Selesai</button>
            </>)}
            {proSub === 'wb' && !!caps?.wbK && (<>
              <div className="prohead"><h2><Thermometer size={16} />White balance (Kelvin)</h2><button className="icon-btn" onClick={() => setProSub(null)} aria-label="Tutup"><X size={18} /></button></div>
              <div className="prorow">
                <div className="prolabel">White balance <span className={'prores ' + (proResult.wb ?? '')}>{proResult.wb ? RESULT_LABEL[proResult.wb] : pro.wbK == null ? 'otomatis' : 'tersimpan ' + pro.wbK + 'K'}</span></div>
                <div className="proctl">
                  <input type="range" min={caps.wbK.min} max={caps.wbK.max} step={caps.wbK.step} value={proSlide.wbK ?? caps.wbK.min} onChange={(e) => slidePro('wbK', Number(e.target.value))} aria-label="White balance Kelvin" />
                  <button className="chip" onClick={() => { setProSlide((s) => ({ ...s, wbK: null })); void applyProCtl('wb', null); }}>Auto</button>
                </div>
              </div>
              <button className="btn primary block" style={{ marginTop: 10 }} onClick={() => setProSub(null)}>Selesai</button>
            </>)}
            {proSub === 'focus' && caps?.focusDistance != null && caps.focusModes.includes('manual') && (<>
              <div className="prohead"><h2><Crosshair size={16} />Jarak fokus manual</h2><button className="icon-btn" onClick={() => setProSub(null)} aria-label="Tutup"><X size={18} /></button></div>
              <div className="prorow">
                <div className="prolabel">Fokus <span className={'prores ' + (proResult.focus ?? '')}>{proResult.focus ? RESULT_LABEL[proResult.focus] : 'ketuk pratinjau untuk fokus otomatis'}</span></div>
                <div className="proctl">
                  <input type="range" min={caps.focusDistance.min} max={caps.focusDistance.max} step={caps.focusDistance.step} value={proSlide.focusDist ?? caps.focusDistance.min} onChange={(e) => slidePro('focusDist', Number(e.target.value))} aria-label="Jarak fokus" />
                  <button className="chip" onClick={() => { setProSlide((s) => ({ ...s, focusDist: null })); void applyProCtl('focus', null); }}>Auto</button>
                </div>
              </div>
              <button className="btn primary block" style={{ marginTop: 10 }} onClick={() => setProSub(null)}>Selesai</button>
            </>)}
            {proSub === 'wm' && (<>
              <div className="prohead"><h2><Stamp size={16} />Watermark</h2><button className="icon-btn" onClick={() => setProSub(null)} aria-label="Tutup"><X size={18} /></button></div>
              <div className="field">
                <label>Teks watermark (maks 40 karakter)</label>
                <input className="input" value={pro.watermark} maxLength={40} placeholder="mis. Sekolah Lensa · PA 2026" onChange={(e) => setPro({ watermark: e.target.value })} />
              </div>
              <p className="hint">Digambar halus di pojok kanan bawah setiap FOTO (tidak pada video; tidak pada foto yang sudah ada).</p>
              <button className="btn primary block" style={{ marginTop: 10 }} onClick={() => setProSub(null)}>Selesai</button>
            </>)}
            {proSub === 'caps' && (<>
              <div className="prohead"><h2><Info size={16} />Kemampuan perangkat ini</h2><button className="icon-btn" onClick={() => setProSub(null)} aria-label="Tutup"><X size={18} /></button></div>
              <div className="row wrap" style={{ gap: 6 }}>
                {caps ? (<>
                  {capRow(!!caps.ev, 'EV')}
                  {capRow(!!caps.iso, 'ISO')}
                  {capRow(!!caps.wbK, 'White balance')}
                  {capRow(caps.focusDistance != null && caps.focusModes.includes('manual'), 'Fokus manual')}
                  {capRow(caps.focusModes.includes('single-shot'), 'Ketuk-fokus')}
                  {capRow(!!caps.zoom, 'Zoom')}
                  {capRow(caps.torch, 'Lampu')}
                </>) : <span className="hint">Membaca kemampuan perangkat…</span>}
              </div>
              <p className="hint">Perangkat yang tidak melaporkan kendali lanjutan (umum di iPhone/iOS) tetap bisa memakai fitur bingkai — grid, timer, rasio, histogram, peaking.</p>
              <button className="btn primary block" style={{ marginTop: 10 }} onClick={() => setProSub(null)}>Tutup</button>
            </>)}
          </div>
        </div>
      )}

      {/* R47: formulir baru pra-jepret "Data anak / Judul kegiatan" — dipakai SEBELUM memotret. */}
      {preCapOpen && (
        <div style={{ position: 'fixed', inset: 0, zIndex: 80, background: 'rgba(0,0,0,.55)', overflow: 'auto' }} role="dialog" aria-modal="true" aria-label="Data anak dan judul kegiatan pra-jepret">
          <div style={{ maxWidth: 520, margin: '20px auto', padding: '0 12px 24px' }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: 8, margin: '4px 0 10px' }}>
              <b style={{ color: '#fff', flex: 1, fontSize: 'var(--fs-l)' }}>Sebelum memotret</b>
              <button className="icon-btn" onClick={() => setPreCapOpen(false)} aria-label="Tutup"><X size={20} /></button>
            </div>
            <PreCapForm
              roster={children}
              projects={projects}
              projectLimited={isProjectLimited()}
              initial={{ names: pre?.names ?? [], className: pre?.className ?? '', activityName: settings.activityName, note: pre?.note ?? '' }}
              submitLabel="Pasang & jepret"
              onCancel={() => setPreCapOpen(false)}
              onSubmit={(v) => {
                setSettings({
                  activityName: v.activityName,
                  preCap: { names: v.names, className: v.className, note: v.note },
                  pendingChild: v.names.length ? { name: v.names[0], className: v.className } : null,
                });
                setPreCapOpen(false);
                toast(v.names.length ? `Siap jepret: ${v.names.join(', ')}` : 'Siap jepret — dokumentasi umum', 'ok', 1800);
              }}
            />
          </div>
        </div>
      )}

      {/* R56: modal rekam suara — kamera dijeda selama terbuka (suspend), lanjut otomatis. */}
      {recOpen && (
        <AudioRecorder account={account} activityName={settings.activityName}
          onClose={() => setRecOpen(false)}
          onSaved={(r) => { setRecOpen(false); go('review', r.id); }} />
      )}

      {/* R67: dialog info mode lanskap — jawaban atas "kenapa tombolnya tinggal
          sedikit": mode mendatar memang sengaja hanya untuk memotret. Foto &
          video tetap tersimpan normal; semua menu menunggu posisi tegak. */}
      {landInfo && (
        <div className="modal" onClick={(e) => { if (e.target === e.currentTarget) setLandInfo(false); }}>
          <div className="sheet" role="dialog" aria-modal="true" aria-label="Mode lanskap ringkas">
            <b>Mode lanskap ringkas</b>
            <p className="hint" style={{ marginTop: 8 }}>Saat HP mendatar, kamera hanya menampilkan tombol penting: rana, pilihan Foto/Video, grid, dan lampu. Foto &amp; video yang diambil tetap tersimpan seperti biasa.</p>
            <p className="hint">Untuk membuka galeri, pengaturan, daftar, dan menu lainnya, putar kembali HP ke posisi tegak.</p>
            <button className="btn primary block" style={{ marginTop: 10 }} onClick={() => setLandInfo(false)}><Info size={16} />Oke, mengerti</button>
          </div>
        </div>
      )}
    </div>
  );
}

/** R101 FREEZE-SHOT — kanvas frame bekuan dipasang imperatif (elemen kanvas
 *  hasil viewfinder dipindah ke DOM, bukan digambar ulang React) supaya tampil
 *  di frame yang sama dengan tekanan rana. useLayoutEffect = terpasang SEBELUM
 *  cat layar — tak ada kilat pratinjau hidup di antaranya. */
function FreezeShot({ canvas, mirror }: { canvas: HTMLCanvasElement; mirror: boolean }) {
  const hostRef = useRef<HTMLDivElement | null>(null);
  useLayoutEffect(() => {
    const host = hostRef.current;
    if (!host) return;
    host.replaceChildren(canvas);
    return () => { if (canvas.parentNode === host) canvas.remove(); };
  }, [canvas]);
  return <div ref={hostRef} className={'freezeov' + (mirror ? ' mirror' : '')} aria-hidden="true" />;
}
R103EOF
echo "   [OK] src/screens/CameraScreen.tsx"
cat > src/screens/SettingsScreen.tsx <<'R103EOF'
import { useEffect, useRef, useState, useSyncExternalStore } from 'react';
import { Download, Share2, ShieldCheck, Smartphone } from 'lucide-react';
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
import { checkUpdate, type UpdateResult } from '../lib/update'; // R103: periksa pembaruan (pindah dari sheet "Lainnya")
import { appConfirm } from '../components/Dialog';
// R36: ikon info — penjelasan panjang (>=2 kalimat) dipindah ke dialog info
import { InfoDot } from '../components/InfoDot';
import { getPwaState, installApp, subscribePwa } from '../lib/pwa';
import { gateHints, getGateSnap, refreshGate, reportGate, subscribeGate, type GateSnap } from '../lib/devicegate'; // R63: status gerbang perangkat
import { addWsByCode, forgetWs, listSavedWs, normWsCode, rememberWs, type SavedWs } from '../lib/workspaces'; // R95: ganti workspace tanpa keluar
import { SPEED_INFO, getSyncSpeed, setSyncSpeed, subscribeSpeed, type SyncSpeed } from '../lib/syncspeed'; // R95: rem sinkronisasi
import { isNativeApp } from '../lib/native'; // R95: pwaInstalled saat pindah workspace
import type { Account } from '../lib/types';
import { getParallelSaveMode, setParallelSaveMode, type ParallelSaveMode } from '../lib/parallelsave'; // R98: simpan paralel
import { readKbdPref, writeKbdPref, type KbdPref } from '../lib/kbd'; // R98: preferensi keyboard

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

// ===== R98: kartu Pengaturan swasembada (localStorage sendiri, tanpa state React) =====
// R103: kartu kini PANEL SENDIRI dgn tombol .seg baku (senada sisa aplikasi);
// dulu terjebak DI DALAM .seg profil kompresi (section berjudul ikut masuk
// baris segmen = berantakan) + memakai outline inline (bukan gaya baku).
function ParallelSaveCard() {
  const mode = getParallelSaveMode();
  const pilih = (v: ParallelSaveMode) => (ev: any) => {
    setParallelSaveMode(v);
    const seg = ev && ev.currentTarget ? ev.currentTarget.closest('.seg') : null;
    if (seg && typeof seg.querySelectorAll === 'function') {
      seg.querySelectorAll('button').forEach((b: any) => {
        if (b && b.classList) b.classList.toggle('sel', b.dataset && b.dataset.psel === v);
      });
    }
  };
  return (
    <section className="panel" style={{ marginTop: 12 }}>
      <b>Simpan paralel</b>
      <p className="hint" style={{ margin: '4px 0 8px' }}>Hasil foto / video / suara tetap tersimpan ke internal Ocami dan bisa sekalian ter-unduh otomatis ke perangkat — siap langsung diedit di aplikasi lain, tanpa buka galeri lalu unduh manual.</p>
      <div className="seg" role="radiogroup" aria-label="Simpan paralel">
        <button type="button" role="radio" aria-checked={mode === 'internal'} className={mode === 'internal' ? 'sel' : ''} data-psel="internal" onClick={pilih('internal')}>Internal saja</button>
        <button type="button" role="radio" aria-checked={mode === 'both'} className={mode === 'both' ? 'sel' : ''} data-psel="both" onClick={pilih('both')}>Internal + unduh otomatis</button>
      </div>
    </section>
  );
}
function KbdPrefCard() {
  const pref = readKbdPref();
  const ubah = (p: Partial<KbdPref>, kunci: string) => (ev: any) => {
    writeKbdPref({ ...readKbdPref(), ...p });
    const seg = ev && ev.currentTarget ? ev.currentTarget.closest('.seg') : null;
    if (seg && typeof seg.querySelectorAll === 'function') {
      seg.querySelectorAll('button').forEach((b: any) => {
        if (b && b.classList) b.classList.toggle('sel', b.dataset && b.dataset.kpref === kunci);
      });
    }
  };
  const tinggi: [KbdPref['tinggi'], string][] = [['rendah', 'Rendah'], ['normal', 'Normal'], ['tinggi', 'Tinggi']];
  return (
    <section className="panel" style={{ marginTop: 12 }}>
      <b>Keyboard aplikasi</b>
      <p className="hint" style={{ margin: '4px 0 8px' }}>Tinggi tombol dan mode apung (berlaku juga untuk papan angka/PIN). Perubahan aktif saat kolom difokuskan berikutnya.</p>
      <div className="seg" role="radiogroup" aria-label="Tinggi keyboard aplikasi">
        {tinggi.map(([v, l]) => (
          <button key={v} type="button" role="radio" aria-checked={pref.tinggi === v} className={pref.tinggi === v ? 'sel' : ''} data-kpref={`t:${v}`} onClick={ubah({ tinggi: v }, `t:${v}`)}>{l}</button>
        ))}
      </div>
      <div className="seg" role="radiogroup" aria-label="Mode keyboard" style={{ marginTop: 8 }}>
        <button type="button" role="radio" aria-checked={pref.apung} className={pref.apung ? 'sel' : ''} data-kpref="a:ya" onClick={ubah({ apung: true }, 'a:ya')}>Melayang</button>
        <button type="button" role="radio" aria-checked={!pref.apung} className={!pref.apung ? 'sel' : ''} data-kpref="a:tidak" onClick={ubah({ apung: false }, 'a:tidak')}>Dock bawah</button>
      </div>
    </section>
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
  // R103: periksa pembaruan (pindah dari sheet "Lainnya" yang dihapus)
  const [upd, setUpd] = useState<UpdateResult | null>(null);
  const [updBusy, setUpdBusy] = useState(false);
  const doCheckUpdate = async () => {
    if (updBusy) return;
    setUpdBusy(true);
    try {
      const r = await checkUpdate();
      if (r.status === 'update') setUpd(r);
      else toast(r.detail, r.status === 'latest' ? 'ok' : r.status === 'dev' ? 'info' : 'err', 4500);
    } catch (e: any) {
      toast(e?.message ?? 'Gagal memeriksa pembaruan.', 'err', 4500);
    } finally { setUpdBusy(false); }
  };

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
          {/* R103: Simpan paralel & Keyboard aplikasi kini PANEL SENDIRI di bawah kartu
              Kompresi video — dulu terjebak DI DALAM .seg profil A/B/C (section berjudul
              ikut masuk baris segmen = kartu berantakan). Tombol memakai .seg baku. */}
          <ParallelSaveCard />
          <KbdPrefCard />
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
            {/* R103: "Periksa pembaruan" pindah dari sheet "Lainnya" (menu itu sudah dihapus — pil navigasi 5 tombol). */}
            {upd ? (
              <button className="btn primary block" style={{ marginTop: 8 }} onClick={() => location.reload()}>Muat ulang — pembaruan siap</button>
            ) : (
              <button className="btn block" style={{ marginTop: 8 }} disabled={updBusy} onClick={() => { void doCheckUpdate(); }}>{updBusy ? 'Memeriksa…' : 'Periksa pembaruan'}</button>
            )}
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
            <p className="hint">Saklar ini menampilkan tombol "Buka Halaman Admin" di bawah (HP/tablet) dan di sidebar (PC) — membuka halaman kelola lembaga di tab terpisah. Perlu nama pengguna &amp; kata sandi admin; staf biasa tidak perlu menyalakan ini. Pilihan tersimpan hanya untuk perangkat ini.</p>
            <label className="list-item" style={{ cursor: 'pointer', marginTop: 6, paddingLeft: 0 }}>
              <input type="checkbox" checked={settings.adminShortcut} onChange={(e) => setSettings({ adminShortcut: e.target.checked })} />
              <span style={{ flex: 1 }}>Tampilkan pintasan Admin</span>
            </label>
            {settings.adminShortcut && <button className="btn block" style={{ marginTop: 8 }} onClick={() => { window.open('/admin', '_blank', 'noopener'); }}><ShieldCheck size={16} />Buka Halaman Admin</button>}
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
R103EOF
echo "   [OK] src/screens/SettingsScreen.tsx"
cat > src/screens/GalleryScreen.tsx <<'R103EOF'
import { lazy, Suspense, useDeferredValue, useEffect, useMemo, useRef, useState, useSyncExternalStore, type ReactNode } from 'react';
import { AlertTriangle, Archive, ArrowDownUp, Camera, CheckCheck, CheckSquare, ChevronLeft, ChevronRight, Clapperboard, ClipboardPaste, Cloud, CloudOff, Copy, Crop, Download, ExternalLink, Eye, FileText, FileVideo, Folder, FolderInput, FolderKanban, FolderPlus, Grip, HardDrive, Info, LayoutGrid, List, MapPin, Music, Pencil, Printer, RefreshCw, Rows3, ScanText, Scissors, Search, Server, Share2, SlidersHorizontal, Sparkles, Star, StarOff, StickyNote, Tag, Tags, Trash2, Undo2, Upload, Users, X, ZoomIn, ZoomOut } from 'lucide-react';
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
import { syncBadge, syncBadgeTitle } from '../lib/syncbadge'; // R103: ikon status simpan (logika murni, diuji) — dipakai kisi/tabel/rincian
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
import { PEEK_DRIFT_PX, PEEK_LOOK_MS, PEEK_MOVE_PX, PEEK_RING_MS, peekAllowed } from '../lib/quicklook'; // R98: ambang baru — cincin 1→2,5 dtk
// R30: korpus teks OCR — hasil baca teks tersimpan lokal & ikut dicari
import { OCR_BULK_MAX, ocrAll, ocrDelete, ocrPrune, ocrSave, onOcrChange, pickOcrTargets, planOcrSave, type OcrEntry } from '../lib/ocrcorpus';
import { PH_BULK_MAX, computePhash, onPhChange, phAll, phPrune, phSave, pickPhTargets, planPhSave, twinGroups, type PhEntry } from '../lib/phash';
import { labelSuggestions, onSlChange, pickSlTargets, planSlSave, slAll, slDelete, slPrune, slSave, slText, SL_BULK_MAX, SL_MIN_SIM, SL_TOP, SL_VOCAB, type SlEntry, type SlSuggestion } from '../lib/slabels';

type F = 'all' | 'review' | 'pending' | 'synced' | 'failed';
const FILTERS: [F, string][] = [['all', 'Semua'], ['review', 'Perlu nama'], ['pending', 'Menunggu'], ['synced', 'Tersinkron'], ['failed', 'Gagal']];
const matchS = (f: F, p: PhotoRec) => p.state !== 'delete_pending' && (
  f === 'all' || (f === 'review' && p.state === 'needs_review') || (f === 'pending' && (p.state === 'ready_to_upload' || p.state === 'uploading')) ||
  (f === 'synced' && p.state === 'synced') || (f === 'failed' && (p.state === 'upload_failed' || p.state === 'quota_blocked')));
// R103: IKON STATUS SIMPAN ala WhatsApp (permintaan pengguna) — logika murni di
// src/lib/syncbadge.ts (diuji tests/r103-uinav.test.ts), satu sumber untuk kisi
// (Cell), tabel (Row), dan rincian (DetailRow):
//   ✓✓ perangkat+cloud · awan hijau = R2 darurat · server = hanya gudang ·
//   panah naik = mengunggah (denyut pelan, .st-up di app.css).
const label = (p: PhotoRec) => {
  const b = syncBadge(p);
  if (b.kind === 'double') return <CheckCheck size={13} style={{ color: '#4ade80' }} aria-label="Tersimpan di perangkat + cloud" />;
  if (b.kind === 'cloud') return <Cloud size={13} style={{ color: '#4ade80' }} aria-label="Tersimpan di R2 (cadangan cloud)" />;
  if (b.kind === 'server') return <Server size={13} style={{ color: '#e2e8f0' }} aria-label="Hanya di gudang lembaga (cloud)" />;
  if (b.kind === 'up') return <Upload size={13} className="st-up" aria-label="Sedang mengunggah" />;
  if (b.kind === 'queue') return <IcQueue />;
  if (b.kind === 'warn') return <IcWarn />;
  return b.text ?? '';
};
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

// R99: ikon lencana pengganti teks status — SVG inline, tanpa dependensi baru.
const IcCloud = ({ s = 13 }: { s?: number }) => (
  <svg width={s} height={s} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" role="img" aria-label="Di cloud"><path d="M17.5 19H9a7 7 0 1 1 6.71-9h1.79a4.5 4.5 0 1 1 0 9Z" /></svg>
);
// R99b: ikon antre (kuning) — pelengkap IcCloud/IcWarn. R103: lencana "tersinkron"
// lama (IcCloudCheck) diganti keluarga ikon syncbadge (✓✓ / awan / server / panah).
const IcQueue = ({ s = 13 }: { s?: number }) => (
  <svg width={s} height={s} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" role="img" aria-label="Antre" style={{ color: '#eab308' }}><circle cx="4.5" cy="6" r="2" /><path d="M9.5 6h11" /><circle cx="4.5" cy="12" r="2" /><path d="M9.5 12h11" /><circle cx="4.5" cy="18" r="2" /><path d="M9.5 18h11" /></svg>
);
const IcWarn = ({ s = 13 }: { s?: number }) => (
  <svg width={s} height={s} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" role="img" aria-label="Gagal" style={{ color: '#f87171' }}><path d="m21.73 18-8-14a2 2 0 0 0-3.46 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3Z" /><path d="M12 9v4" /><path d="M12 17h.01" /></svg>
);

function Cell({ p, onOpen, syncTick, selMode, selected, active, onToggle, onCtx, ocr, twin, onPeek, onPeekMenu }: {
  p: PhotoRec; onOpen: () => void; syncTick: number | null;
  selMode: boolean; selected: boolean; active?: boolean; onToggle: () => void; onCtx: (p: PhotoRec, x: number, y: number) => void; ocr?: boolean; twin?: string[];
  onPeek?: (p: PhotoRec, x: number, y: number) => void; onPeekMenu?: (p: PhotoRec, x: number, y: number) => void; // R59: Quick Look (tak diteruskan saat mode seret aktif) — R93: +posisi tekan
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
  // R59: Quick Look — TAHAN kartu foto ±0,4 dtk -> pratinjau; tahan
  // sampai ±1 dtk -> menu konteks. R93: pratinjau TETAP TAMPIL selama jari
  // menahan (menu muncul BERSAMAAN di sampingnya dan bertahan setelah jari
  // diangkat — dulu pratinjau ditutup begitu menu muncul, terlalu kilas).
  // Mouse tak berubah: klik = buka Detail, klik kanan = menu. Mode seret
  // (dragOn) memakai tahan 320ms sendiri — induk tak meneruskan onPeek saat itu.
  const tPeek = useRef<number | null>(null);
  const tMenu = useRef<number | null>(null);
  const startPos = useRef<{ x: number; y: number } | null>(null);
  const longFired = useRef(false);
  // R98: cincin progres (muncul ±1 dtk, penuh 2,5 dtk) — lihat .peckring di app.css
  const ringHidup = useRef(false);
  const [ringTampil, setRingTampil] = useState(false);
  useEffect(() => () => {
    if (tPeek.current != null) clearTimeout(tPeek.current);
    if (tMenu.current != null) clearTimeout(tMenu.current);
  }, []);
  const clearHold = () => {
    if (tPeek.current != null) { clearTimeout(tPeek.current); tPeek.current = null; }
    if (tMenu.current != null) { clearTimeout(tMenu.current); tMenu.current = null; }
  };
  // R60: kartu yang sedang terbuka di panel kanan — sorot + pastikan terlihat
  const ref = useRef<HTMLButtonElement | null>(null);
  useEffect(() => { if (active) ref.current?.scrollIntoView({ block: 'nearest', inline: 'nearest' }); }, [active]);
  return (
    <button ref={ref} className={`cell${aud ? ' audcell' : ''}${active ? ' dp-on' : ''}`} style={url ? { width: '100%', height: '100%', backgroundImage: `url(${url})` } : { width: '100%', height: '100%' }}
      onPointerDown={(e) => {
        longFired.current = false;
        ringHidup.current = false;
        if (!onPeek || !onPeekMenu || !peekAllowed(p.kind, selMode, e.pointerType)) return;
        startPos.current = { x: e.clientX, y: e.clientY };
        clearHold();
        tPeek.current = window.setTimeout(() => { // R98: ±1 dtk — cincin muncul & mulai mengisi
          tPeek.current = null;
          if (longFired.current) return;
          ringHidup.current = true;
          setRingTampil(true);
          try { navigator.vibrate?.(10); } catch { /* iPhone tak punya getar */ }
        }, PEEK_RING_MS);
        tMenu.current = window.setTimeout(() => { // R98: 2,5 dtk — Quick Look penuh: pratinjau + aksi cepat
          tMenu.current = null;
          longFired.current = true;
          ringHidup.current = false;
          setRingTampil(false);
          const sp = startPos.current;
          onPeek(p, sp?.x ?? 0, sp?.y ?? 0);
          onPeekMenu(p, sp?.x ?? 0, sp?.y ?? 0);
        }, PEEK_LOOK_MS);
      }}
      onPointerMove={(e) => {
        if ((tPeek.current == null && tMenu.current == null) || !startPos.current) return;
        const dx = e.clientX - startPos.current.x, dy = e.clientY - startPos.current.y;
        const jauh = dx * dx + dy * dy;
        if (!ringHidup.current && jauh > PEEK_MOVE_PX * PEEK_MOVE_PX) clearHold(); // bergeser = maksud menggulir
        else if (ringHidup.current && jauh > PEEK_DRIFT_PX * PEEK_DRIFT_PX) { clearHold(); setRingTampil(false); ringHidup.current = false; } // R98: geser jauh saat cincin = batal
      }}
      onPointerUp={(e) => { // R98: lepas pada 1–2,5 dtk → menu klik-kanan biasa
        const sudahCincin = ringHidup.current;
        clearHold();
        setRingTampil(false);
        ringHidup.current = false;
        if (sudahCincin && !longFired.current) {
          longFired.current = true;
          onPeekMenu?.(p, e.clientX, e.clientY);
        }
      }}
      onPointerCancel={() => { clearHold(); setRingTampil(false); ringHidup.current = false; }}
      onClick={(e) => {
        if (longFired.current) { longFired.current = false; e.preventDefault(); return; } // klik sisa tahan-lama: telan
        if (selMode) onToggle(); else onOpen();
      }}
      onContextMenu={(e) => { e.preventDefault(); if (longFired.current) return; onCtx(p, e.clientX, e.clientY); }}
      aria-label={photoNames(p).join(', ') || 'Media'} aria-pressed={selMode ? selected : undefined}>
      {ringTampil && <svg className="peckring" viewBox="0 0 44 44" aria-hidden="true"><circle className="pr-bg" cx="22" cy="22" r="18" /><circle className="pr-fg" cx="22" cy="22" r="18" /></svg>}
      {selMode && <span className={`selcheck ${selected ? 'on' : ''}`}>{selected ? '✓' : ''}</span>}
      {p.kind === 'video' && <span className="vidmark">▶</span>}
      {p.kind === 'video' && videoFormatOf(p.mime, p.filename) === 'webm' && <span className="vfmt webm oncell" title="WebM — tidak dapat diputar di iPhone/iPad">WebM</span>}
      {aud && <span className="audmark" aria-hidden="true">♪</span>}
      {ocr && <span className="ocrmark" aria-hidden="true">Aa</span>}
      {!selMode && twin && twin.length >= 2 && <span className="twinmark" title={`Foto kembar — ${twin.length} foto mirip terdeteksi (indeks perangkat ini)`}>×{twin.length}</span>}
      {!selMode && !!p.starred && <span className="starmark" title="Favorit" aria-label="Favorit">★</span>}
      {!url && p.loc === 'none' && (
        <span className="cell-ph" aria-hidden="true"><CloudOff size={18} /><IcCloud /></span>
      )}
      <span className={`st ${cls(p.state)}`} title={syncBadgeTitle(p)}>{label(p)}</span>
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
      <td><span className={`tchip ${cls(p.state)}`} title={syncBadgeTitle(p)}>{label(p)}</span></td>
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
      <span className={`tchip ${cls(p.state)}`} title={syncBadgeTitle(p)}>{label(p)}</span>
    </button>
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

function Detail({ ai, p, nav, veEng, pane, onClose, onEdit, folderName, ocrEntry, onSaveOcr, onDeleteOcr, twinPeers = [], slEntry, onSuggestSl, onSaveSl, onDeleteSl }: { ai: AiModules; p: PhotoRec; nav?: DetailNav; veEng?: 'webcodecs' | 'realtime' | null; pane?: boolean; onClose: () => void; onEdit: () => void; folderName?: string; ocrEntry?: OcrEntry; onSaveOcr: (text: string) => Promise<void>; onDeleteOcr: () => Promise<void>; twinPeers?: { id: string; name: string; at: number }[]; slEntry?: SlEntry; onSuggestSl: (onProgress: (label: string, pct: number | null) => void) => Promise<SlSuggestion[]>; onSaveSl: (labels: string[]) => Promise<void>; onDeleteSl: () => Promise<void> }) {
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
        {!isVideo && !audio && false && twinPeers && twinPeers.length > 0 && ( /* R99: cari kembar dipensiunkan */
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
  // R99: penjaga pemakai — modul AI pensiun dipaksa mati walau setelan lama menyimpan true
  const __aiR99 = ai as unknown as Record<string, unknown> | null;
  if (__aiR99) for (const __k of Object.keys(__aiR99)) if (!/cutout|potong|denoise|bersih|suara/i.test(__k)) __aiR99[__k] = false;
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
                onPeek={dragOn ? undefined : (q, x, y) => setPeek({ p: q, x, y })} onPeekMenu={dragOn ? undefined : (q, x, y) => onCtx(q, x, y)} /> {/* R93: menu muncul TANPA menutup pratinjau — tutup saat jari dilepas */}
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
          {/* R103: aksi pilihan jadi STRIP IKON + LABEL TEKS di bawahnya, bisa
              DIGESER ke kanan/kiri (scroll-snap, lihat .selstrip di app.css) —
              pengguna tahu tiap ikon apa tanpa menebak (permintaan pengguna:
              "biar user juga tahu itu menu yang mau dia klik itu aslinya menu apa"). */}
          <div className="selstrip" role="toolbar" aria-label="Aksi item terpilih — geser menyamping untuk menu lainnya">
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={doShareSel} title="Bagikan"><span className="selact-ic"><Share2 size={19} /></span><span className="selact-t">Bagikan</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={doExportSel} title="Ekspor — unduh berkas terpilih"><span className="selact-ic"><Download size={19} /></span><span className="selact-t">Unduh</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={() => setBulkProject(true)} title="Pindah ke project…"><span className="selact-ic"><FolderKanban size={19} /></span><span className="selact-t">Project</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={() => { setBulkClassName(''); setBulkClass(true); }} title="Ubah kelas…"><span className="selact-ic"><Users size={19} /></span><span className="selact-t">Kelas</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} title="Favorit" onClick={async () => { const n = await bulkStar(account.id, [...selIds], true); toast(n > 0 ? `${n} item ditandai favorit.` : 'Semua pilihan sudah favorit.', 'ok'); }}><span className="selact-ic"><Star size={19} /></span><span className="selact-t">Favorit</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} title="Batal favorit — lepas bintang dari pilihan" onClick={async () => { const n = await bulkStar(account.id, [...selIds], false); toast(n > 0 ? `${n} item dilepas dari favorit.` : 'Tidak ada yang perlu dilepas.', 'info'); }}><span className="selact-ic"><StarOff size={19} /></span><span className="selact-t">Lepas ★</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={salinSel} title="Salin ke papan — tempel di folder lain sebagai berkas baru"><span className="selact-ic"><Copy size={19} /></span><span className="selact-t">Salin</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={() => setKolaseSel(photos.filter((p) => selIds.has(p.id) && p.kind === 'photo' && p.state !== 'delete_pending'))} title="Kolase — gabungkan foto terpilih jadi SATU foto kolase persegi (1:1) — karya baru, foto asli tidak diubah"><span className="selact-ic"><LayoutGrid size={19} /></span><span className="selact-t">Kolase</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={() => setA4Sel(photos.filter((p) => selIds.has(p.id) && p.kind === 'photo' && p.state !== 'delete_pending'))} title="A4 — susun foto terpilih jadi lembar cetak A4 300 DPI (unduhan JPEG siap cetak)"><span className="selact-ic"><Printer size={19} /></span><span className="selact-t">A4</span></button>
            {ai.cutout && (
              <button className="selact" disabled={!selIds.size || bulkBusy} onClick={() => setCutSel(photos.filter((p) => selIds.has(p.id) && p.kind === 'photo' && p.state !== 'delete_pending'))} title="Potong latar — salinan baru dengan latar transparan (AI di perangkat)"><span className="selact-ic"><Scissors size={19} /></span><span className="selact-t">Potong bg</span></button>
            )}
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={() => setMoveOpen(true)} title="Pindah ke folder…"><span className="selact-ic"><FolderInput size={19} /></span><span className="selact-t">Folder</span></button>
            {trashF === 'trash' ? ( // R90: tampilan Sampah — pulihkan terpilih
              <button className="selact" disabled={!selIds.size || bulkBusy} onClick={doBulkRestore} title="Pulihkan terpilih ke galeri utama"><span className="selact-ic"><Undo2 size={19} /></span><span className="selact-t">Pulihkan</span></button>
            ) : ( // R90: galeri utama — masukkan terpilih ke sampah (bisa dipulihkan)
              <button className="selact" disabled={!selIds.size || bulkBusy} onClick={doBulkArchive} title="Masukkan terpilih ke Sampah — bisa dipulihkan kapan saja"><span className="selact-ic"><Archive size={19} /></span><span className="selact-t">Sampah</span></button>
            )}
            <button className="selact danger" disabled={!selIds.size || bulkBusy} onClick={doBulkRemove} title={trashF === 'trash' ? 'Hapus permanen' : 'Hapus'}><span className="selact-ic"><Trash2 size={19} /></span><span className="selact-t">{trashF === 'trash' ? 'Hapus permanen' : 'Hapus'}</span></button>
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
      {dupOpen && dupHeld.length > 0 && <DupReview held={dupHeld} photos={photos} syncTick={syncTick} onClose={() => setDupOpen(false)} />}
    </div>
  );
}
R103EOF
echo "   [OK] src/screens/GalleryScreen.tsx"
cat > src/screens/ListsScreen.tsx <<'R103EOF'
import { useMemo, useState } from 'react';
import { Camera, Download, Pencil, Plus, Trash2, Upload } from 'lucide-react';
import { nameKey, validateClass, validateName, validateActivity, type ProjectType } from '../../shared/validation';
import { parseChildLines } from '../../shared/childlist';
import { Bar } from '../components/Bar';
import { api } from '../lib/api';
import { deleteChild, listChildren, listPhotos, listProjects, putChild, putProject, deleteProject } from '../lib/db';
import { useDb } from '../lib/hooks';
import { exportAllZip } from '../lib/photos';
import { isProjectLimited } from '../lib/sync'; // R44: pembatasan project per perangkat
import { toast } from '../lib/toast';
import { appConfirm } from '../components/Dialog';
import type { Settings } from '../lib/settings';
import type { Account, ChildRec, ProjectRec } from '../lib/types';

interface P { account: Account; settings: Settings; setSettings: (p: Partial<Settings>) => void; back: () => void }
type Tab = 'anak' | 'project' | 'checklist';

const TYPE_LABEL: Record<ProjectType, string> = {
  per_anak: 'Per anak — nama & kelas',
  per_anak_catatan: 'Per anak + catatan',
  umum: 'Dokumentasi umum',
};
const TYPE_DESC: Record<ProjectType, string> = {
  per_anak: 'Pembaruan data & dokumentasi kelas: tiap foto diberi nama anak.',
  per_anak_catatan: 'Seperti per anak, plus catatan bebas per foto (cita-cita, alamat, dll).',
  umum: 'Tanpa nama anak — cukup judul/keterangan (acara, kegiatan).',
};

export function ListsScreen({ account, settings, setSettings, back }: P) {
  const [tab, setTab] = useState<Tab>('anak');
  const [q, setQ] = useState('');
  const [cls, setCls] = useState('');
  const [err, setErr] = useState('');
  const children = useDb(() => listChildren(account.id), [account.id], []);
  const projects = useDb(() => listProjects(account.id), [account.id], []);
  const photos = useDb(() => listPhotos(account.id), [account.id], []);
  const key = nameKey(q);

  const [showImport, setShowImport] = useState(false);
  const [importText, setImportText] = useState('');
  const [importErr, setImportErr] = useState('');
  const [importing, setImporting] = useState(false);

  const [pName, setPName] = useState('');
  const [pType, setPType] = useState<ProjectType>('per_anak');
  const [pErr, setPErr] = useState('');

  const [expProj, setExpProj] = useState<string | null>(null);
  const [expInfo, setExpInfo] = useState('');

  const [clsFilter, setClsFilter] = useState('');

  // R29: sunting nama & kelas anak yang sudah ada (dulu hanya tambah/hapus).
  const [editChild, setEditChild] = useState<ChildRec | null>(null);
  const [editName, setEditName] = useState('');
  const [editCls, setEditCls] = useState('');
  const [editErr, setEditErr] = useState('');

  const activeProject = settings.activityName;
  const activeType = projects.find((p) => p.name === activeProject)?.type;
  const checklistOff = !!activeProject && activeType === 'umum';
  const seqOn = settings.seq !== false;

  const shotMap = useMemo(() => {
    const m = new Map<string, { count: number; lastAt: number }>();
    for (const p of photos) {
      if (p.state === 'delete_pending' || !p.childName) continue;
      if (activeProject && p.activityName !== activeProject) continue;
      const k = nameKey(p.childName);
      const cur = m.get(k) ?? { count: 0, lastAt: 0 };
      cur.count++;
      cur.lastAt = Math.max(cur.lastAt, p.capturedAt);
      m.set(k, cur);
    }
    return m;
  }, [photos, activeProject]);

  const classes = useMemo(() => Array.from(new Set(children.map((c) => c.className).filter(Boolean))).sort((a, b) => a.localeCompare(b)), [children]);
  const checkList = useMemo(() => children.filter((c) => !clsFilter || c.className === clsFilter).sort((a, b) => a.name.localeCompare(b.name)), [children, clsFilter]);
  const doneCount = useMemo(() => checkList.filter((c) => (shotMap.get(nameKey(c.name))?.count ?? 0) > 0).length, [checkList, shotMap]);

  async function add() {
    setErr('');
    const t = Date.now();
    const n = validateName(q); const k = validateClass(cls);
    if (!n.ok) return setErr(n.error);
    if (!k.ok) return setErr(k.error);
    if (children.some((c) => nameKey(c.name) === nameKey(n.value))) return setErr('Nama sudah ada di daftar.');
    const c: ChildRec = { id: crypto.randomUUID(), accountId: account.id, name: n.value, className: k.value, createdAt: t, lastUsedAt: 0 };
    await putChild(c); api.addChild({ id: c.id, name: c.name, className: c.className }).catch(() => {});
    setQ(''); setCls('');
  }

  // R29: simpan suntingan nama/kelas. Foto lama TETAP memakai nama semula
  // (konsisten dengan perilaku hapus); daftar & foto berikutnya memakai nama baru.
  async function saveEdit() {
    if (!editChild) return;
    setEditErr('');
    const n = validateName(editName);
    const k = validateClass(editCls);
    if (!n.ok) return setEditErr(n.error);
    if (!k.ok) return setEditErr(k.error);
    if (children.some((c) => c.id !== editChild.id && nameKey(c.name) === nameKey(n.value)))
      return setEditErr('Nama itu sudah dipakai anak lain di daftar.');
    const nameChanged = nameKey(n.value) !== nameKey(editChild.name);
    await putChild({ ...editChild, name: n.value, className: k.value });
    // Daftar nama di server per workspace: kelas = pembaruan; ganti nama = baris baru + hapus lama.
    if (nameChanged) {
      api.addChild({ id: crypto.randomUUID(), name: n.value, className: k.value }).catch(() => {});
      api.delChild(editChild.id).catch(() => {});
    } else {
      api.addChild({ id: editChild.id, name: n.value, className: k.value }).catch(() => {});
    }
    toast(`Tersimpan: ${n.value}${k.value ? ` · ${k.value}` : ''}`, 'ok');
    setEditChild(null);
  }

  async function doImport() {
    setImporting(true); setImportErr('');
    try {
      const rep = parseChildLines(importText);
      const existingKeys = new Set(children.map((c) => nameKey(c.name)));
      const fresh = rep.added.filter((a) => !existingKeys.has(nameKey(a.name)));
      const skippedExisting = rep.added.length - fresh.length;
      const t = Date.now();
      for (const a of fresh) {
        const c: ChildRec = { id: crypto.randomUUID(), accountId: account.id, name: a.name, className: a.className, createdAt: t, lastUsedAt: 0 };
        await putChild(c);
        api.addChild({ id: c.id, name: c.name, className: c.className }).catch(() => {});
      }
      const parts = [`${fresh.length} nama ditambahkan`];
      if (skippedExisting) parts.push(`${skippedExisting} sudah ada`);
      if (rep.duplicates.length) parts.push(`${rep.duplicates.length} dobel dalam tempelan`);
      if (rep.invalid.length) parts.push(`${rep.invalid.length} baris tidak valid`);
      toast(parts.join(' · '), fresh.length ? 'ok' : 'info', 5000);
      if (rep.invalid.length) {
        setImportErr(rep.invalid.slice(0, 3).map((v) => `Baris ${v.line}: ${v.reason}`).join(' · ') + (rep.invalid.length > 3 ? ` (+${rep.invalid.length - 3} lagi)` : ''));
      } else { setShowImport(false); setImportText(''); }
    } finally { setImporting(false); }
  }

  async function createProject() {
    setPErr('');
    const n = validateActivity(pName);
    if (!n.ok || !n.value) return setPErr(n.ok ? 'Nama project wajib diisi.' : n.error);
    if (projects.some((p) => nameKey(p.name) === nameKey(n.value!))) return setPErr('Sudah ada project dengan nama itu.');
    const rec: ProjectRec = { id: crypto.randomUUID(), accountId: account.id, name: n.value!, type: pType, createdAt: Date.now() };
    await putProject(rec);
    api.addProject({ id: rec.id, name: rec.name, type: rec.type }).catch(() => {});
    setSettings({ activityName: rec.name });
    toast(`Project "${rec.name}" dibuat & diaktifkan`, 'ok');
    setPName('');
  }

  async function exportProject(p: ProjectRec) {
    if (expProj) return;
    setExpProj(p.name); setExpInfo(`Menyiapkan ZIP project "${p.name}"… 0`);
    try {
      const r = await exportAllZip(account.id, (d, t) => setExpInfo(`Menyiapkan ZIP project "${p.name}"… ${d}/${t}`), { project: p.name, folders: true });
      toast(r.failed ? `${r.ok} foto masuk ZIP, ${r.failed} gagal (cek koneksi lalu ulangi)` : `${r.ok} foto project "${p.name}" diekspor (folder per kelas + CSV)`, r.failed ? 'err' : 'ok', 5000);
    } catch { toast('Ekspor gagal. Coba lagi.', 'err'); }
    finally { setExpProj(null); setExpInfo(''); }
  }

  function pickNext(c: { name: string; className: string }) {
    setSettings({ pendingChild: { name: c.name, className: c.className } });
    toast(`Berikutnya: ${c.name} — silakan motret`, 'ok', 2000);
    back();
  }

  const cl = children.filter((c) => !key || nameKey(c.name).includes(key)).sort((a, b) => a.name.localeCompare(b.name));

  return (
    <div className="screen">
      <Bar title="Project" onBack={back} /> {/* R103: "Daftar" berganti nama "Project" (senada pil navigasi) */}
      <div className="tabs">
        <button className={tab === 'anak' ? 'sel' : ''} onClick={() => setTab('anak')}>Nama anak ({children.length})</button>
        <button className={tab === 'project' ? 'sel' : ''} onClick={() => setTab('project')}>Project ({projects.length})</button>
        <button className={tab === 'checklist' ? 'sel' : ''} onClick={() => setTab('checklist')}>Checklist</button>
      </div>

      {tab === 'anak' && !showImport && (
        <div className="scroll" style={{ padding: 0 }}>
          <div style={{ padding: 12 }}>
            <div className="row">
              <input className="input" style={{ flex: 1 }} value={q} onChange={(e) => setQ(e.target.value)} placeholder="Cari atau tambah nama anak" onKeyDown={(e) => e.key === 'Enter' && add()} />
              <input className="input" style={{ width: 80 }} value={cls} onChange={(e) => setCls(e.target.value)} placeholder="Kelas" />
              <button className="btn primary" onClick={add} aria-label="Tambah"><Plus size={20} /></button>
            </div>
            {err && <p className="err-text">{err}</p>}
            <button className="btn block" style={{ marginTop: 8 }} onClick={() => { setShowImport(true); setErr(''); }}><Upload size={18} />Impor banyak nama (tempel dari Excel/WhatsApp)</button>
          </div>
          {cl.length === 0 ? <p className="empty">Belum ada nama. Nama juga otomatis tersimpan saat Anda memberi nama foto.</p> :
            cl.map((c) => (
              <div key={c.id} className="list-item"><span style={{ flex: 1 }}>{c.name} <span className="dim">{c.className}</span></span>
                <button className="icon-btn" aria-label={`Sunting ${c.name}`} title="Sunting nama / kelas" onClick={() => { setEditChild(c); setEditName(c.name); setEditCls(c.className); setEditErr(''); }}><Pencil size={20} /></button>
                <button className="icon-btn" aria-label={`Hapus ${c.name}`} onClick={async () => {
                  if (await appConfirm(`Hapus "${c.name}" dari daftar? Foto yang sudah ada tetap memakai nama ini.`, { title: 'Hapus nama', danger: true, okLabel: 'Hapus' })) { await deleteChild(c.id); api.delChild(c.id).catch(() => {}); }
                }}><Trash2 size={20} /></button></div>
            ))}
        </div>
      )}

      {tab === 'anak' && showImport && (
        <div className="scroll">
          <div className="field">
            <label>Tempel daftar nama — satu anak per baris, kelas opsional setelah koma</label>
            <textarea className="input" style={{ height: 180, paddingTop: 10, fontFamily: 'inherit' }} value={importText}
              onChange={(e) => setImportText(e.target.value)}
              placeholder={'Ahmad Fauzan, 6A\nBudi Santoso, 6A\nSiti Aminah'} />
          </div>
          {importErr && <p className="err-text">{importErr}</p>}
          <div className="row">
            <button className="btn primary" style={{ flex: 1 }} disabled={importing || !importText.trim()} onClick={doImport}>{importing ? 'Menambahkan…' : 'Tambahkan ke daftar'}</button>
            <button className="btn" onClick={() => { setShowImport(false); setImportText(''); setImportErr(''); }}>Tutup</button>
          </div>
          <p className="hint">Bisa ditempel langsung dari Excel (dua kolom: Nama, Kelas) atau salinan daftar WhatsApp. Penomoran (1. 2. dst.) otomatis dibuang, nama dobel otomatis dilewati. Bisa dijalankan walau offline — tersinkron otomatis saat online.</p>
        </div>
      )}

      {tab === 'project' && (
        <div className="scroll" style={{ padding: 0 }}>
          <div style={{ padding: 12 }}>
            {isProjectLimited() ? ( // R44: perangkat dibatasi admin — buat/hapus project dimatikan
              <div className="panel" style={{ marginBottom: 0 }}>
                <b>Project perangkat ini dibatasi admin</b>
                <p className="hint" style={{ marginBottom: 0 }}>Hanya project yang ditetapkan admin (daftar di bawah) yang bisa dipakai perangkat ini. Membuat &amp; menghapus project dimatikan di sini — hubungi admin bila butuh project baru. Foto lama dengan project lain tetap aman dan tetap tersimpan.</p>
              </div>
            ) : (<>
              <b>Buat project baru (pendahuluan sebelum memotret)</b>
              <div className="field" style={{ marginTop: 8 }}><label htmlFor="pn">Nama project</label>
                <input id="pn" className="input" value={pName} onChange={(e) => setPName(e.target.value)} placeholder="cth: Pembaruan Data Semester 1" onKeyDown={(e) => e.key === 'Enter' && createProject()} /></div>
              <div className="field"><label>Jenis project</label>
                <div className="ptype">
                  {(Object.keys(TYPE_LABEL) as ProjectType[]).map((t) => (
                    <button key={t} className={pType === t ? 'sel' : ''} onClick={() => setPType(t)}>
                      {TYPE_LABEL[t]}<span className="d">{TYPE_DESC[t]}</span>
                    </button>
                  ))}
                </div>
                {pErr && <p className="err-text">{pErr}</p>}
              </div>
              <button className="btn primary block" disabled={pName.trim().length < 2} onClick={createProject}><Plus size={18} />Buat & aktifkan project</button>
            </>)}
            {expInfo && <p className="hint" style={{ marginTop: 8 }}>{expInfo}</p>}
          </div>
          <button className={`list-item ${!settings.activityName ? 'sel' : ''}`} onClick={() => setSettings({ activityName: '' })}>
            <span style={{ flex: 1 }}>Tanpa project</span>{!settings.activityName && <span className="chip sel">Aktif</span>}
          </button>
          {projects.length === 0 ? <p className="empty">Belum ada project. Kegiatan lama otomatis menjadi project saat aplikasi tersinkron.</p> :
            projects.map((p) => (
              <div key={p.id} className="list-item">
                <button style={{ flex: 1, textAlign: 'left', minHeight: 44 }} onClick={() => { setSettings({ activityName: p.name }); toast(`Project aktif: ${p.name}`, 'ok', 1500); }}>
                  {p.name} <span className="dim">· {TYPE_LABEL[p.type]}</span>
                  <span className="hint" style={{ display: 'block' }}>{photos.filter((x) => x.activityName === p.name && x.state !== 'delete_pending').length} foto</span>
                </button>
                {settings.activityName === p.name && <span className="chip sel">Aktif</span>}
                <button className="icon-btn" aria-label={`Ekspor project ${p.name} sebagai ZIP`} disabled={expProj !== null}
                  onClick={() => exportProject(p)}><Download size={20} /></button>
                {!isProjectLimited() && ( // R44: perangkat dibatasi tak boleh menghapus project
                  <button className="icon-btn" aria-label={`Hapus project ${p.name}`} onClick={async () => {
                    if (await appConfirm(`Hapus project "${p.name}" dari daftar?\nFoto yang sudah ada TIDAK ikut terhapus dan tetap menyimpan nama project ini.`, { title: 'Hapus project', danger: true, okLabel: 'Hapus' })) {
                      await deleteProject(p.id);
                      api.delProject(p.id).catch(() => {});
                      if (settings.activityName === p.name) setSettings({ activityName: '' });
                    }
                  }}><Trash2 size={20} /></button>
                )}
              </div>
            ))}
        </div>
      )}

      {tab === 'checklist' && (
        <div className="scroll" style={{ padding: 0 }}>
          <div style={{ padding: '12px 12px 4px' }}>
            <div className="row wrap" style={{ gap: 6 }}>
              <button className={`chip ${!clsFilter ? 'sel' : ''}`} onClick={() => setClsFilter('')}>Semua kelas</button>
              {classes.map((c) => <button key={c} className={`chip ${clsFilter === c ? 'sel' : ''}`} onClick={() => setClsFilter(c)}>{c}</button>)}
              <button className={`chip ${seqOn ? 'ok' : 'warn'}`} onClick={() => { setSettings({ seq: !seqOn }); toast(seqOn ? 'Mode berurutan MATI — pilih anak manual setiap foto' : 'Mode berurutan AKTIF — setelah simpan, anak berikutnya otomatis siap', 'info', 2500); }}>
                Berurutan: {seqOn ? 'AKTIF ✓' : 'MATI'}
              </button>
            </div>
            {checklistOff ? (
              <p className="empty">Project aktif bertipe dokumentasi umum (tanpa nama anak) — checklist tidak berlaku. Nonaktifkan project di tab Project untuk melihat progres semua anak.</p>
            ) : checkList.length > 0 ? (
              <div style={{ marginTop: 10 }}>
                <div className="meter"><div style={{ width: `${Math.round((doneCount / checkList.length) * 100)}%` }} /></div>
                <p className="hint">{doneCount} dari {checkList.length} anak sudah difoto{activeProject ? ` dalam project "${activeProject}"` : ' (semua foto)'} — ketuk nama untuk memotret anak tersebut.</p>
              </div>
            ) : null}
          </div>
          {!checklistOff && (checkList.length === 0 ? <p className="empty">Belum ada nama anak{clsFilter ? ` di kelas ${clsFilter}` : ''}. Tambahkan lewat tab Nama anak atau tombol impor.</p> :
            checkList.map((c) => {
              const s = shotMap.get(nameKey(c.name));
              const done = (s?.count ?? 0) > 0;
              return (
                <button key={c.id} className="list-item" onClick={() => pickNext(c)}>
                  <span className={`chip ${done ? 'ok' : 'warn'}`} style={{ minWidth: 28, justifyContent: 'center' }}>{done ? '✓' : '—'}</span>
                  <span style={{ flex: 1, textAlign: 'left' }}>
                    {c.name} <span className="dim">{c.className}</span>
                    {s && <span className="hint" style={{ display: 'block' }}>{s.count} foto · terakhir {new Date(s.lastAt).toLocaleDateString('id-ID')}</span>}
                  </span>
                  <Camera size={20} />
                </button>
              );
            }))}
        </div>
      )}

      {editChild && (
        <div className="modal dlg-modal" onClick={() => setEditChild(null)}>
          <div className="sheet dlg" onClick={(e) => e.stopPropagation()}>
            <b>Sunting nama &amp; kelas</b>
            <div className="field" style={{ marginTop: 10 }}>
              <label htmlFor="r29edn">Nama anak</label>
              <input id="r29edn" className="input" value={editName} autoFocus maxLength={60}
                onChange={(e) => setEditName(e.target.value)}
                onKeyDown={(e) => { if (e.key === 'Enter') void saveEdit(); }} />
            </div>
            <div className="field">
              <label htmlFor="r29edc">Kelas</label>
              <input id="r29edc" className="input" value={editCls} maxLength={20} placeholder="cth: 6A"
                onChange={(e) => setEditCls(e.target.value)}
                onKeyDown={(e) => { if (e.key === 'Enter') void saveEdit(); }} />
            </div>
            {editErr && <p className="err-text">{editErr}</p>}
            <p className="hint">Foto yang sudah ada TIDAK ikut berganti nama — hanya daftar dan foto berikutnya yang memakai nama baru.</p>
            <div className="row">
              <button className="btn primary" style={{ flex: 1 }} onClick={() => void saveEdit()}>Simpan</button>
              <button className="btn" onClick={() => setEditChild(null)}>Batal</button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
R103EOF
echo "   [OK] src/screens/ListsScreen.tsx"
cat > src/styles/app.css <<'R103EOF'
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
/* ---- R101: freeze-shot pasca-rana + chip proses ---------------------------- */
.freezeov { position: absolute; inset: 0; pointer-events: none; z-index: 3; overflow: hidden; background: #000; }
.freezeov canvas { width: 100%; height: 100%; object-fit: cover; display: block; }
.freezeov.mirror canvas { transform: scaleX(-1); }
.procchip { position: absolute; left: 50%; top: 50%; transform: translate(-50%, -50%); min-height: 34px; padding: 0 16px; border-radius: 999px; background: rgba(0,0,0,.74); color: #fff; font-size: 12px; font-weight: 700; letter-spacing: .04em; display: inline-flex; align-items: center; gap: 8px; z-index: 6; border: 1px solid rgba(255,255,255,.18); animation: slDrop .18s ease-out; pointer-events: none; }
.procchip::before { content: ''; width: 10px; height: 10px; border-radius: 50%; border: 2px solid rgba(255,255,255,.35); border-top-color: #fff; animation: r101spin .8s linear infinite; }
@keyframes r101spin { to { transform: rotate(360deg); } }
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
/* R103: PRO + ikon offline sejajar — pembungkus kiri-atas pratinjau (prochip kini statis di dalamnya) */
.chips-topleft { position: absolute; top: 12px; left: 12px; display: flex; align-items: center; gap: 8px; z-index: 4; }
.prochip { position: static; display: inline-flex; align-items: center; gap: 6px; min-height: 32px; padding: 0 14px; border-radius: 999px; background: rgba(0,0,0,.72); color: #fff; font-size: 12px; font-weight: 800; letter-spacing: .08em; z-index: 4; border: 1px solid rgba(255,255,255,.18); animation: slDrop .24s ease-out; }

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
/* R103: PILL NAVIGASI MENGAMBANG 5 TOMBOL (Galeri · Project · Kamera (tengah)
   · Pengaturan · WorkSpace) — melayang di atas konten; .bnav-space menahan
   ruang di kolom aplikasi supaya konten yang digulir sampai bawah TIDAK PERNAH
   tertutup pil (permintaan pengguna: "dikasih gap biar nggak ketutupan"). */
.app { --bnav-h: calc(62px * var(--ui-k)); }
.bnav { position: fixed; left: 14px; right: 14px; bottom: calc(12px + var(--safe-b)); display: flex; align-items: stretch; min-height: var(--bnav-h); padding: 6px 8px; background: var(--surface); background: color-mix(in srgb, var(--surface) 84%, transparent); -webkit-backdrop-filter: blur(16px) saturate(1.35); backdrop-filter: blur(16px) saturate(1.35); border: 1px solid var(--line); border-radius: 999px; box-shadow: 0 14px 34px rgba(0,0,0,.42), 0 2px 8px rgba(0,0,0,.24); z-index: var(--z-bar); }
.bnav-item { flex: 1; min-width: 0; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 2px; color: var(--text-2); font-size: calc(11px * var(--ui-k)); font-weight: 600; border-radius: calc(20px * var(--ui-k)); padding: 4px 0; }
.bnav-item .bnav-ic { display: grid; place-items: center; min-height: calc(26px * var(--ui-k)); }
.bnav-item.sel { color: var(--accent); }
.bnav-item:active { background: var(--line); }
/* tombol KAMERA (tengah) — lingkaran menonjol ke atas pil, ala menu apung */
.bnav-item.cam .bnav-ic { width: calc(52px * var(--ui-k)); height: calc(52px * var(--ui-k)); margin-top: calc(-22px * var(--ui-k)); border-radius: 50%; background: var(--accent); color: var(--on-accent); border: 4px solid var(--surface); box-shadow: 0 8px 20px rgba(0,0,0,.35); }
.bnav-item.cam.sel .bnav-ic { color: #fff; }
/* penahan ruang pil: konten bergulir berhento SEBELUM pil (+ tombol kamera yang menonjol 22px ke atas) */
.bnav-space { flex: none; height: calc(var(--bnav-h) + 36px + var(--safe-b)); }
@media (min-width: 960px) { .bnav, .bnav-space { display: none; } }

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
  .app { flex-direction: column; padding-top: var(--safe-t); --bnav-h: calc(46px * var(--ui-k)); }
  .app .screen { min-width: 0; }
  .sidebar { display: none; }
  .bnav { min-height: var(--bnav-h); padding: 3px 8px; bottom: calc(8px + var(--safe-b)); }
  .bnav-item { flex-direction: row; align-items: center; justify-content: center; gap: 7px; padding: 0 14px; }
  .bnav-item .bnav-ic { min-height: 22px; }
  .bnav-item.cam .bnav-ic { width: calc(32px * var(--ui-k)); height: calc(32px * var(--ui-k)); margin-top: 0; border-width: 0; box-shadow: 0 4px 12px rgba(0,0,0,.3); }
  .bnav-item > span:not(.bnav-ic) { display: none; }
  .bnav-item.sel .bnav-ic { position: relative; }
  .bnav-item.sel .bnav-ic::after { content: ''; position: absolute; left: 50%; transform: translateX(-50%); bottom: -4px; width: 16px; height: 3px; border-radius: 2px; background: var(--accent); }
  .bnav-space { height: calc(var(--bnav-h) + 18px + var(--safe-b)); }
  /* toast & chip papan-salin tidak menutupi pil melayang */
  .toast-wrap { bottom: calc(var(--bnav-h) + 18px + var(--safe-b)); }
  .r23-clipchip { bottom: calc(var(--bnav-h) + 82px + var(--safe-b, 0px)); }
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

/* (9) Toast & chip papan salin tidak menabrak pil + tombol kamera menonjol (R103) */
@media (max-width: 959.98px) and (orientation: portrait) {
  .toast-wrap { bottom: calc(var(--bnav-h, 62px) + 38px + var(--safe-b)); }
  .r23-clipchip { bottom: calc(var(--bnav-h, 62px) + 104px + var(--safe-b, 0px)); }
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
  .app.camfull .bnav-space,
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

/* R100[4]: keyboard internal — kolom terbawah sheet bisa naik di atas panel
   (tinggi panel diumumkan lewat var --kbd-h oleh lib/kbd.ts). */
.sheet { scroll-padding-bottom: var(--kbd-h, 0px); }
/* R100[2]: chip pindah workspace cepat (WsQuick) */
.wsquick { display: flex; flex-wrap: wrap; gap: 8px; margin: 8px 0; }

/* ===== R103: IKON OFFLINE PULSING + STRIP AKSI PILIHAN + IKON STATUS SIMPAN ===== */

/* OFFLINE — ikon kuning berdenyut semi-transparan DI SAMPING tombol PRO
   (pengganti banner offline global yang panjang — "biar lebih bersih").
   Ketuk = toast keterangan lengkap (lihat CameraScreen). */
.offchip { display: inline-flex; align-items: center; justify-content: center; gap: 6px; min-height: 32px; padding: 0 11px; border-radius: 999px; background: rgba(0,0,0,.45); color: #ffd24d; border: 1px solid rgba(255,210,77,.38); font-size: 12px; font-weight: 800; letter-spacing: .04em; z-index: 4; animation: offchipPulse 1.6s ease-in-out infinite; }
.offchip:active { background: rgba(0,0,0,.7); }
@keyframes offchipPulse { 0%, 100% { opacity: .55; } 50% { opacity: 1; } }
/* varian ikon-saja di rel lanskap (kiri-atas) */
.land-rail .offrail { color: #ffd24d; opacity: .8; border: 1px solid rgba(255,210,77,.35); animation: offchipPulse 1.6s ease-in-out infinite; }

/* IKON STATUS SIMPAN — panah "sedang mengunggah" berdenyut pelan
   (✓✓ / awan / server statis, lihat src/lib/syncbadge.ts) */
.st-up { animation: stUpPulse 1.15s ease-in-out infinite; }
@keyframes stUpPulse { 0%, 100% { opacity: 1; transform: translateY(0); } 50% { opacity: .4; transform: translateY(-1.5px); } }

/* STRIP AKSI MODE PILIH — ikon + label teks di bawahnya, DIGESER ke
   kanan/kiri (scroll-snap) supaya semua aksi muat & tiap ikon jelas apa */
.selstrip { display: flex; gap: 2px; overflow-x: auto; overflow-y: hidden; -webkit-overflow-scrolling: touch; scroll-snap-type: x proximity; scrollbar-width: none; padding: 2px 24px 2px 2px; }
.selstrip::-webkit-scrollbar { display: none; }
.selact { flex: none; display: flex; flex-direction: column; align-items: center; gap: 5px; min-width: calc(66px * var(--ui-k)); padding: 4px 4px 2px; border: 0; border-radius: 14px; background: transparent; color: var(--text-2); font: inherit; scroll-snap-align: start; }
.selact:active { background: var(--line); }
.selact:disabled { opacity: .38; }
.selact-ic { width: calc(46px * var(--ui-k)); height: calc(46px * var(--ui-k)); border-radius: 50%; display: grid; place-items: center; background: var(--surface-2); border: 1px solid var(--line); color: var(--text-1); }
.selact-t { font-size: calc(10.5px * var(--ui-k)); font-weight: 700; max-width: calc(78px * var(--ui-k)); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.selact.danger { color: var(--err); }
.selact.danger .selact-ic { color: var(--err); border-color: var(--err); }
/* gradasi tepi kanan strip = isyarat masih ada aksi lain (geser) */
.selbar { position: relative; }
.selbar::after { content: ''; position: absolute; top: 44px; right: 0; bottom: 0; width: 26px; background: linear-gradient(to right, transparent, var(--surface)); pointer-events: none; }

/* Banner pasang PWA — melayang TETAP di atas pil + tombol kamera menonjol */
@media (max-width: 959.98px) {
  .pwabanner { position: fixed; left: 14px; right: 14px; bottom: calc(var(--bnav-h, 62px) + 38px + var(--safe-b)); margin: 0; z-index: var(--z-bar); }
}
R103EOF
echo "   [OK] src/styles/app.css"
cat > worker/src/mediastore.ts <<'R103EOF'
import type { Env } from './env';
import { HttpError } from './util';

/** Lapisan gudang media: worker membaca/menulis berkas di VPS lewat terowongan,
 *  dengan fallback darurat ke R2 bila VPS sedang perawatan. */

const EMERG_PREFIX = 'emerg:';

export function mediaConfigured(env: Env): boolean {
  return !!(env.MEDIA_BASE_URL && env.MEDIA_TOKEN);
}

function authed(env: Env, key: string, init: RequestInit = {}): Request {
  const headers = new Headers(init.headers);
  headers.set('x-media-token', env.MEDIA_TOKEN!);
  return new Request(`${(env.MEDIA_BASE_URL ?? '').replace(/\/+$/, '')}/media/${key}`, { ...init, headers });
}

// ---- Kesehatan gudang (di-cache ±15 detik agar hemat permintaan) ----
let healthCache: { ok: boolean; at: number } = { ok: true, at: 0 };

export async function mediaHealthy(env: Env, force = false): Promise<boolean> {
  const now = Date.now();
  if (!force && now - healthCache.at < 15_000) return healthCache.ok;
  if (!mediaConfigured(env)) return false;
  try {
    const res = await fetch(authed(env, 'photos/.healthcheck', { method: 'HEAD', signal: AbortSignal.timeout(8000) }));
    // 404 dari gudang yang HIDUP = respons normal (berkas uji memang tak ada).
    healthCache = { ok: res.status === 404 || res.status === 200, at: now };
  } catch {
    healthCache = { ok: false, at: now };
  }
  return healthCache.ok;
}

export function markMediaHealth(ok: boolean) { healthCache = { ok, at: Date.now() }; }

// ---- Fungsi dasar (VPS via terowongan) ----

export async function mediaPut(env: Env, key: string, body: ArrayBuffer | ReadableStream, contentType: string): Promise<void> {
  const res = await fetch(authed(env, key, { method: 'PUT', body, headers: { 'content-type': contentType } }));
  if (!res.ok) throw new HttpError(502, 'storage_error', 'Gudang media (server lembaga) tidak menerima berkas. Coba lagi.');
}

export async function mediaGet(env: Env, key: string, req: Request, extra: Record<string, string> = {}): Promise<Response> {
  const headers: Record<string, string> = {};
  const range = req.headers.get('range');
  if (range) headers.range = range;
  const res = await fetch(authed(env, key, { method: 'GET', headers }));
  const h = new Headers(res.headers);
  for (const [k, v] of Object.entries(extra)) h.set(k, v);
  return new Response(res.body, { status: res.status, headers: h });
}

export async function mediaHead(env: Env, key: string): Promise<{ ok: boolean; size: number }> {
  try {
    const res = await fetch(authed(env, key, { method: 'HEAD', signal: AbortSignal.timeout(30_000) }));
    if (!res.ok) return { ok: false, size: 0 };
    return { ok: true, size: Number(res.headers.get('x-size') ?? res.headers.get('content-length') ?? 0) };
  } catch { return { ok: false, size: 0 }; }
}

export async function mediaDelete(env: Env, key: string): Promise<boolean> {
  try {
    const res = await fetch(authed(env, key, { method: 'DELETE', signal: AbortSignal.timeout(30_000) }));
    return res.ok || res.status === 404;
  } catch { return false; }
}

export async function mediaBytes(env: Env, key: string): Promise<ArrayBuffer | null> {
  try {
    const res = await fetch(authed(env, key, { method: 'GET', signal: AbortSignal.timeout(30_000) }));
    if (!res.ok) return null;
    return await res.arrayBuffer();
  } catch { return null; }
}

// ---- R81: JALUR BONGKAH (dest tetap) ----------------------------------------
// Unggahan berkelah MEMILIH tujuan SEKALI (di bongkah pertama: gudang VPS bila
// sehat, selain itu R2 darurat) lalu KONSISTEN memakainya sampai selesai.
// Dulu (mediaPutSmart per bongkah): gudang tumbang di tengah unggahan membuat
// bongkah tersebar di dua tempat — perakitan jadi tidak bisa andal.

export type MediaDest = 'vps' | 'emerg';

export async function mediaPutDest(env: Env, dest: MediaDest, key: string, body: ArrayBuffer, contentType: string): Promise<void> {
  if (dest === 'vps') {
    if (!mediaConfigured(env)) throw new HttpError(502, 'storage_error', 'Gudang media tidak terpasang.');
    await mediaPut(env, key, body, contentType);
    return;
  }
  await env.PHOTOS.put(EMERG_PREFIX + key, body, { httpMetadata: { contentType } });
}

export async function mediaDeleteDest(env: Env, dest: MediaDest, key: string): Promise<void> {
  if (dest === 'vps') {
    if (mediaConfigured(env)) await mediaDelete(env, key);
    return;
  }
  try { await env.PHOTOS.delete(EMERG_PREFIX + key); } catch { /* */ }
}

/** Baca objek KECIL (berkas status bongkah) — gudang dulu, lalu R2 darurat. */
export async function mediaBytesSmart(env: Env, key: string): Promise<Uint8Array | null> {
  if (mediaConfigured(env) && await mediaHealthy(env)) {
    const b = await mediaBytes(env, key);
    if (b) return new Uint8Array(b);
  }
  try {
    const obj = await env.PHOTOS.get(EMERG_PREFIX + key);
    if (obj) return new Uint8Array(await obj.arrayBuffer());
  } catch { /* */ }
  return null;
}

/** R81: rakit bongkah menjadi berkas final. Jalur VPS: POST /media/assemble —
 *  perakitan LOKAL di gudang (bongkah tidak lewat terowongan dua kali).
 *  Jalur darurat: worker menyambung aliran tiap bongkah dari R2. */
export async function mediaAssembleSmart(env: Env, dest: MediaDest, key: string, parts: string[]): Promise<void> {
  if (dest === 'vps') {
    if (!mediaConfigured(env)) throw new HttpError(502, 'storage_error', 'Gudang media tidak terpasang.');
    const res = await fetch(authed(env, key, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ parts }),
      signal: AbortSignal.timeout(120_000),
    }));
    if (res.ok) return;
    let msg = 'Gudang gagal merakit berkas.';
    try { const j = await res.json() as { error?: string }; if (j?.error) msg = j.error; } catch { /* */ }
    throw new HttpError(502, 'storage_error', msg);
  }
  // Darurat: rakit di worker (aliran beruntun — memori tetap kecil).
  // R2.put menuntut panjang pasti → total dihitung lewat HEAD tiap bongkah.
  let total = 0;
  for (const p of parts) {
    const h = await env.PHOTOS.head(EMERG_PREFIX + p).catch(() => null);
    if (!h) throw new HttpError(409, 'part_missing', 'Bongkah tidak ditemukan di penyimpanan darurat.');
    total += h.size;
  }
  const fixed = new FixedLengthStream(total);
  const done = (async () => {
    try {
      for (const p of parts) {
        const obj = await env.PHOTOS.get(EMERG_PREFIX + p).catch(() => null);
        if (!obj) throw new Error('bongkah hilang: ' + p);
        await obj.body.pipeTo(fixed.writable, { preventClose: true, preventAbort: true });
      }
      await fixed.writable.close();
    } catch (e) {
      try { await fixed.writable.abort(e); } catch { /* */ }
    }
  })();
  const p0 = await env.PHOTOS.head(EMERG_PREFIX + parts[0]).catch(() => null);
  const ct = p0?.httpMetadata?.contentType ?? 'application/octet-stream';
  try {
    await env.PHOTOS.put(EMERG_PREFIX + key, fixed.readable, { httpMetadata: { contentType: ct } });
    await done;
  } catch {
    throw new HttpError(502, 'storage_error', 'Perakitan bongkah gagal.');
  }
}


// ---- JALUR PINTAR (fallback darurat R2 otomatis) ----

/** Simpan berkas: ke gudang VPS bila sehat; bila tidak / gagal → R2 darurat.
 *  VIDEO (stream): bila gudang gagal di tengah jalan, stream sudah setengah terpakai
 *  dan TIDAK bisa dipakai ulang — kami lempar error agar klien mencoba ulang;
 *  percobaan berikutnya langsung ke R2 darurat (kesehatan sudah dicap tidak sehat).
 *  FOTO (buffer): aman dipakai ulang → langsung jatuh ke R2 darurat. */
export async function mediaPutSmart(env: Env, key: string, body: ArrayBuffer | ReadableStream, contentType: string): Promise<'vps' | 'emergency'> {
  if (mediaConfigured(env) && await mediaHealthy(env)) {
    try {
      await mediaPut(env, key, body, contentType);
      return 'vps';
    } catch {
      markMediaHealth(false); // percepat: percobaan berikutnya langsung ke darurat
      if (typeof ReadableStream !== 'undefined' && body instanceof ReadableStream) {
        throw new HttpError(502, 'storage_error', 'Gudang media tidak terjangkau. Akan dicoba lagi.');
      }
      // buffer: jatuh ke R2 darurat di bawah
    }
  }
  await env.PHOTOS.put(EMERG_PREFIX + key, body, { httpMetadata: { contentType } });
  return 'emergency';
}

/** Ukuran berkas: gudang VPS dulu (bila sehat); bila tidak → R2 darurat.
 *  R103: `where` memberi tahu di mana berkas ditemukan ('vps' | 'emerg') —
 *  dipakai finalize untuk mencatat photos.media_dest (ikon status galeri). */
export async function mediaHeadSmart(env: Env, key: string): Promise<{ ok: boolean; size: number; where?: 'vps' | 'emerg' }> {
  if (mediaConfigured(env) && await mediaHealthy(env)) {
    const h = await mediaHead(env, key);
    if (h.ok) return { ok: true, size: h.size, where: 'vps' };
  }
  const obj = await env.PHOTOS.head(EMERG_PREFIX + key).catch(() => null);
  if (obj) return { ok: true, size: obj.size, where: 'emerg' };
  return { ok: false, size: 0 };
}

/** Baca berkas — Range didukung. Jalur: gudang → (gagal) → R2 darurat → 404. */
export async function mediaGetSmart(env: Env, key: string, req: Request, extra: Record<string, string> = {}): Promise<Response> {
  if (mediaConfigured(env) && await mediaHealthy(env)) {
    try { return await mediaGet(env, key, req, extra); } catch { /* jatuh ke darurat */ }
  }
  const ek = EMERG_PREFIX + key;
  const range = req.headers.get('range');
  if (range) {
    const m = /^bytes=(\d*)-(\d*)$/.exec(range.trim());
    if (m && (m[1] !== '' || m[2] !== '')) {
      const head = await env.PHOTOS.head(ek).catch(() => null);
      if (head) {
        const total = head.size;
        let start: number, end: number;
        if (m[1] === '') { const suf = Math.max(1, parseInt(m[2], 10)); start = Math.max(0, total - suf); end = total - 1; }
        else { start = parseInt(m[1], 10); end = m[2] === '' ? total - 1 : Math.min(parseInt(m[2], 10), total - 1); }
        if (start > end || start >= total) return new Response(null, { status: 416, headers: { 'content-range': `bytes */${total}` } });
        const obj = await env.PHOTOS.get(ek, { range: { offset: start, length: end - start + 1 } });
        if (obj) {
          const h = new Headers({
            'content-type': obj.httpMetadata?.contentType ?? 'application/octet-stream',
            'accept-ranges': 'bytes', 'x-emergency': '1',
            'content-range': `bytes ${start}-${end}/${total}`,
          });
          for (const [k, v] of Object.entries(extra)) h.set(k, v);
          return new Response(obj.body, { status: 206, headers: h });
        }
      }
    }
  }
  const obj = await env.PHOTOS.get(ek);
  if (obj) {
    const h = new Headers({
      'content-type': obj.httpMetadata?.contentType ?? 'application/octet-stream',
      'accept-ranges': 'bytes', 'x-emergency': '1',
    });
    for (const [k, v] of Object.entries(extra)) h.set(k, v);
    return new Response(obj.body, { status: 200, headers: h });
  }
  throw new HttpError(404, 'object_missing', 'Berkas tidak ditemukan di penyimpanan.');
}

/** Hapus berkas — dari gudang VPS DAN R2 darurat sekaligus. */
export async function mediaDeleteSmart(env: Env, key: string): Promise<boolean> {
  let vpsOk = true;
  if (mediaConfigured(env) && await mediaHealthy(env)) {
    vpsOk = await mediaDelete(env, key);
  }
  try { await env.PHOTOS.delete(EMERG_PREFIX + key); } catch { /* */ }
  return vpsOk;
}
R103EOF
echo "   [OK] worker/src/mediastore.ts"
cat > worker/src/uploads.ts <<'R103EOF'
import { requireWriteAuth } from './auth'; // R63: semua rute di berkas ini kini digerbang (tulisan)
import { assertProjectAllowed, assertCaptureAllowed } from './data'; // R44: pembatasan project; R49: delegasi capture
import { HttpError, audit, json, now, readJson, route, toHex, uuid } from './util';
import { detectMediaMime, isAllowedMime, isAllowedVideoMime, isSafeFilename, isUuid, isValidSize, validateActivity, validateClass, validateExtraNames, validateNameOrEmpty, validateNote, MAX_PHOTO_BYTES, MAX_VIDEO_BYTES, MAX_SINGLE_PUT_BYTES, MAX_CHUNK_BYTES, MAX_VIDEO_PARTS, isAllowedAudioMime, MAX_AUDIO_BYTES } from '../../shared/validation';
import { mediaConfigured, mediaPutSmart, mediaHeadSmart, mediaDeleteSmart, mediaPutDest, mediaDeleteDest, mediaBytesSmart, mediaAssembleSmart, mediaHealthy, type MediaDest } from './mediastore';

// R20: audio — audio/webm & audio/mp4 hidup di kontainer yang sama dengan video
// (magic bytes tidak bisa membedakan treknya), jadi deteksi kontainer diterima untuk
// deklarasi audio; WAV/MP3 punya tanda tangan unik (deteksi persis).
function r20MimeOk(detected: string | null, declared: string): boolean {
  if (detected === declared) return true;
  return (detected === 'video/webm' && declared === 'audio/webm')
    || (detected === 'video/mp4' && declared === 'audio/mp4');
}
function r20AudioDetOk(detected: string | null): boolean {
  return isAllowedAudioMime(detected) || detected === 'video/webm' || detected === 'video/mp4';
}

const RESERVATION_TTL = 15 * 60_000;

interface ReserveBody {
  photoId?: string; size?: number; mime?: string; filename?: string;
  childName?: string; className?: string; activityName?: string; note?: string;
  extraNames?: string[]; // R47: foto bersama
  capturedAt?: number; savedAt?: number; sha256?: string;
  deviceId?: string; deviceLabel?: string; kind?: string;
  chunked?: boolean; // R81: video besar diunggah berkelah
}
interface Reservation { id: string; photo_id: string; r2_key: string; reserved_size: number; status: string; meta_json: string }

// ---- R81: status unggahan berkelah (objek kecil di penyimpanan, bukan DB —
// tanpa migrasi). Kunci: {r2_key}.cst, bongkah: {r2_key}.c{n} (n mulai 0). ----
interface ChunkState { n: number; off: number; dest: MediaDest }

export function parseChunkState(b: Uint8Array | null): ChunkState | null {
  if (!b) return null;
  try {
    const j = JSON.parse(new TextDecoder().decode(b)) as { n?: unknown; off?: unknown; dest?: unknown };
    if (typeof j.n !== 'number' || !Number.isInteger(j.n) || j.n < 0) return null;
    if (typeof j.off !== 'number' || !Number.isInteger(j.off) || j.off < 0) return null;
    if (j.dest !== 'vps' && j.dest !== 'emerg') return null;
    return { n: j.n, off: j.off, dest: j.dest };
  } catch { return null; }
}

export const stateKeyOf = (r2Key: string) => `${r2Key}.cst`;
export const partKeyOf = (r2Key: string, n: number) => `${r2Key}.c${n}`;

/** Pemetaan Meta+R81 untuk pemeriksaan cepat (chunked?). */
function metaQuick(rsv: Reservation): { kind?: string; chunked?: boolean; sha256?: string | null } {
  try { return JSON.parse(rsv.meta_json) ?? {}; } catch { return {}; }
}

async function sha256HexBuf(buf: ArrayBuffer): Promise<string> {
  return toHex(new Uint8Array(await crypto.subtle.digest('SHA-256', buf)));
}

export const uploadRoutes = [
  route('POST', '/api/uploads/reserve', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const b = await readJson<ReserveBody>(c.req);
    if (!isUuid(b.photoId)) throw new HttpError(400, 'invalid_photo_id', 'ID foto tidak valid.');
    const kind = b.kind === 'video' ? 'video' : b.kind === 'audio' ? 'audio' : 'photo'; // R20: audio
    const max = kind === 'video' ? MAX_VIDEO_BYTES : kind === 'audio' ? MAX_AUDIO_BYTES : MAX_PHOTO_BYTES; // R20: audio
    if (typeof b.size !== 'number' || !Number.isInteger(b.size) || b.size <= 0 || b.size > max) {
      throw new HttpError(400, 'invalid_size', `Ukuran berkas tidak valid (maks ${Math.floor(max / 1e6)} MB).`);
    }
    // R81: jalur tunggal (PUT content) praktis dibatasi batas body request
    // Cloudflare (~100 MB) — video di atas itu WAJIB berkelah (rute /chunk).
    const chunked = b.chunked === true; // R81: video besar; R86: dibuka utk semua jenis (foto pelan selama kamera terbuka — klien yang memutuskan)
    if (kind === 'video' && b.size > MAX_SINGLE_PUT_BYTES && !chunked) {
      throw new HttpError(413, 'use_chunks', `Video > ${Math.floor(MAX_SINGLE_PUT_BYTES / 1e6)} MB wajib diunggah berkelah.`, { chunked: true });
    }
    const mime = typeof b.mime === 'string' ? b.mime.split(';')[0] : '';
    const mimeOk = kind === 'video' ? isAllowedVideoMime(mime) : kind === 'audio' ? isAllowedAudioMime(mime) : isAllowedMime(mime); // R20: audio
    if (!mimeOk) throw new HttpError(400, 'invalid_mime', 'Jenis berkas tidak didukung.');
    if (!isSafeFilename(b.filename)) throw new HttpError(400, 'invalid_filename', 'Nama file tidak valid.');
    const n = validateNameOrEmpty(b.childName); if (!n.ok) throw new HttpError(400, 'invalid_name', n.error);
    const k = validateClass(b.className); if (!k.ok) throw new HttpError(400, 'invalid_class', k.error);
    const t = validateActivity(b.activityName); if (!t.ok) throw new HttpError(400, 'invalid_activity', t.error);
    await assertProjectAllowed(c.env, a.id, a.deviceId, t.value); // R44: project di luar penetapan admin -> 403 (foto tetap aman di perangkat)
    await assertCaptureAllowed(c.env, a.id, a.deviceId, kind); // R49: delegasi capture per perangkat -> 403 (foto tetap aman di perangkat)
    const nt = validateNote(b.note); if (!nt.ok) throw new HttpError(400, 'invalid_note', nt.error);
    const ex = validateExtraNames(b.extraNames, n.value); if (!ex.ok) throw new HttpError(400, 'invalid_extra_names', ex.error); // R47: foto bersama
    const ts = (v: unknown) => (typeof v === 'number' && Number.isFinite(v) && v > 0 && v < 4102444800000 ? Math.floor(v) : now());
    const deviceId = typeof b.deviceId === 'string' ? b.deviceId.slice(0, 64) : '';
    const deviceLabel = typeof b.deviceLabel === 'string' ? b.deviceLabel.slice(0, 40) : '';
    const t0 = now();

    const exp = await c.env.DB.prepare(
      "SELECT COALESCE(SUM(reserved_size),0) AS s FROM upload_reservations WHERE account_id=?1 AND status IN ('pending','uploaded') AND expires_at < ?2",
    ).bind(a.id, t0).first<{ s: number }>();
    if (exp && exp.s > 0) {
      await c.env.DB.batch([
        c.env.DB.prepare('UPDATE accounts SET reserved_bytes = MAX(0, reserved_bytes - ?1) WHERE id = ?2').bind(exp.s, a.id),
        c.env.DB.prepare("UPDATE upload_reservations SET status='expired' WHERE account_id=?1 AND status IN ('pending','uploaded') AND expires_at < ?2").bind(a.id, t0),
      ]);
    }

    const existing = await c.env.DB.prepare('SELECT 1 AS x FROM photos WHERE account_id=?1 AND id=?2').bind(a.id, b.photoId).first();
    if (existing) return json({ status: 'already_synced' });

    const active = await c.env.DB.prepare(
      "SELECT id FROM upload_reservations WHERE account_id=?1 AND photo_id=?2 AND status IN ('pending','uploaded')",
    ).bind(a.id, b.photoId).first<{ id: string }>();
    if (active) return json({ status: 'reserved', uploadId: active.id });

    const r = await c.env.DB.prepare(
      'UPDATE accounts SET reserved_bytes = reserved_bytes + ?1 WHERE id = ?2 AND used_bytes + reserved_bytes + ?1 <= quota_bytes',
    ).bind(b.size, a.id).run();
    if (!r.meta.changes) throw new HttpError(413, 'quota_exceeded', 'Kuota cloud workspace penuh. Hapus foto lama atau hubungi admin.');

    const id = uuid();
    const meta = {
      filename: b.filename, childName: n.value, className: k.value, activityName: t.value, note: nt.value,
      extraNames: ex.value, // R47: foto bersama
      capturedAt: ts(b.capturedAt), savedAt: ts(b.savedAt), mime,
      sha256: typeof b.sha256 === 'string' && b.sha256.length === 64 ? b.sha256 : null,
      deviceId, deviceLabel, kind,
      chunked, // R81
    };
    await c.env.DB.prepare(
      "INSERT INTO upload_reservations(id,account_id,photo_id,r2_key,reserved_size,status,meta_json,created_at,expires_at) VALUES(?1,?2,?3,?4,?5,'pending',?6,?7,?8)",
    ).bind(id, a.id, b.photoId, `photos/${a.id}/${b.photoId}`, b.size, JSON.stringify(meta), t0, t0 + (chunked ? 60 : 15) * 60_000).run(); // R81: berkelah butuh waktu lebih (60 menit)
    return json({ status: 'reserved', uploadId: id }, 201);
  }),

  route('PUT', '/api/uploads/:id/content', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const rsv = await c.env.DB.prepare('SELECT id,r2_key,reserved_size,status,meta_json FROM upload_reservations WHERE id=?1 AND account_id=?2')
      .bind(c.params.id, a.id).first<Reservation>();
    if (!rsv) throw new HttpError(404, 'not_found', 'Reservasi tidak ditemukan.');
    if (rsv.status !== 'pending') throw new HttpError(409, 'invalid_state', 'Reservasi sudah tidak aktif.');
    const rmeta = metaQuick(rsv); // R81: + chunked
    if (rmeta.chunked === true) throw new HttpError(409, 'chunk_mode', 'Reservasi berkelah — gunakan rute /api/uploads/:id/chunk.');
    const kind = rmeta.kind === 'video' ? 'video' : rmeta.kind === 'audio' ? 'audio' : 'photo'; // R20: audio
    const declared = (c.req.headers.get('content-type') ?? '').split(';')[0].trim();

    if (!mediaConfigured(c.env)) {
      // ===== JALUR LAMA (aplikasi VPS) =====
      const buf = await c.req.arrayBuffer();
      const size = buf.byteLength;
      if (size <= 0 || size > rsv.reserved_size) throw new HttpError(413, 'file_too_large', 'Ukuran berkas melebihi reservasi.');
      const detected = detectMediaMime(new Uint8Array(buf, 0, Math.min(16, size)));
      if (!detected) throw new HttpError(415, 'unsupported_media', 'Berkas bukan gambar/video yang valid.');
      const kindOk = kind === 'video' ? isAllowedVideoMime(detected) : kind === 'audio' ? r20AudioDetOk(detected) : isAllowedMime(detected); // R20: audio
      if (!kindOk || !r20MimeOk(detected, declared)) throw new HttpError(415, 'unsupported_media', 'Jenis berkas tidak cocok dengan yang dipesan.');
      if (rmeta.sha256) {
        const got = await sha256HexBuf(buf);
        if (got !== rmeta.sha256.toLowerCase()) throw new HttpError(400, 'checksum_mismatch', 'Berkas rusak saat pengiriman. Akan dicoba lagi.');
      }
      await c.env.PHOTOS.put(rsv.r2_key, buf, { httpMetadata: { contentType: detected } });
      await c.env.DB.prepare("UPDATE upload_reservations SET status='uploaded', actual_size=?1 WHERE id=?2 AND status='pending'").bind(size, rsv.id).run();
      return json({ ok: true });
    }

    // ===== JALUR WORKER (gudang VPS atau R2 darurat — otomatis) =====
    const len = Number(c.req.headers.get('content-length') ?? '0');
    if (!Number.isFinite(len) || len <= 0) throw new HttpError(411, 'length_required', 'Ukuran berkas wajib disertakan.');
    if (len > rsv.reserved_size) throw new HttpError(413, 'file_too_large', 'Ukuran berkas melebihi reservasi.');

    if (len <= MAX_PHOTO_BYTES) {
      const buf = await c.req.arrayBuffer();
      if (buf.byteLength > rsv.reserved_size) throw new HttpError(413, 'file_too_large', 'Ukuran berkas melebihi reservasi.');
      const detected = detectMediaMime(new Uint8Array(buf, 0, Math.min(16, buf.byteLength)));
      if (!detected) throw new HttpError(415, 'unsupported_media', 'Berkas bukan gambar/video yang valid.');
      const kindOk = kind === 'video' ? isAllowedVideoMime(detected) : kind === 'audio' ? r20AudioDetOk(detected) : isAllowedMime(detected); // R20: audio
      if (!kindOk || !r20MimeOk(detected, declared)) throw new HttpError(415, 'unsupported_media', 'Jenis berkas tidak cocok dengan yang dipesan.');
      if (rmeta.sha256) {
        const got = await sha256HexBuf(buf);
        if (got !== rmeta.sha256.toLowerCase()) throw new HttpError(400, 'checksum_mismatch', 'Berkas rusak saat pengiriman. Akan dicoba lagi.');
      }
      // FIX BUG #1: mediaPutSmart kini jatuh ke R2 darurat bila VPS gagal — TIDAK melempar error.
      await mediaPutSmart(c.env, rsv.r2_key, buf, detected);
      await c.env.DB.prepare("UPDATE upload_reservations SET status='uploaded', actual_size=?1 WHERE id=?2 AND status='pending'").bind(buf.byteLength, rsv.id).run();
      return json({ ok: true });
    }

    // Video (besar): alirkan langsung — memori worker tetap kecil.
    if (!c.req.body) throw new HttpError(400, 'bad_request', 'Berkas kosong.');
    const [toWarehouse, peek] = c.req.body.tee();
    const reader = peek.getReader();
    const first = await reader.read();
    await reader.cancel();
    const head16 = first.value ? new Uint8Array(first.value.slice(0, 16)) : new Uint8Array(0);
    const detected = detectMediaMime(head16);
    if (!detected) { await toWarehouse.cancel(); throw new HttpError(415, 'unsupported_media', 'Berkas bukan gambar/video yang valid.'); }
    const kindOk = kind === 'video' ? isAllowedVideoMime(detected) : kind === 'audio' ? r20AudioDetOk(detected) : isAllowedMime(detected); // R20: audio
    if (!kindOk || !r20MimeOk(detected, declared)) { await toWarehouse.cancel(); throw new HttpError(415, 'unsupported_media', 'Jenis berkas tidak cocok dengan yang dipesan.'); }
    await mediaPutSmart(c.env, rsv.r2_key, toWarehouse, detected);
    await c.env.DB.prepare("UPDATE upload_reservations SET status='uploaded', actual_size=?1 WHERE id=?2 AND status='pending'").bind(len, rsv.id).run();
    return json({ ok: true });
  }),

  // R81: UNGGAH BERKELAH — satu bongkah ≤ 10 MB per permintaan (melewati batas
  // body request Cloudflare). Berurutan ketat: part n hanya diterima pada
  // offset yang tepat; bila tidak cocok, server menjawab chunk_out_of_order
  // DENGAN expectPart/expectOff sehingga klien bisa lanjut tanpa mengulang.
  // Status kemajuan disimpan sebagai objek kecil di penyimpanan ({r2_key}.cst)
  // — tanpa migrasi DB. Tujuan gudang dipilih SEKALI di bongkah 0 lalu konsisten.
  route('PUT', '/api/uploads/:id/chunk', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const rsv = await c.env.DB.prepare('SELECT id,r2_key,reserved_size,status,meta_json FROM upload_reservations WHERE id=?1 AND account_id=?2')
      .bind(c.params.id, a.id).first<Reservation>();
    if (!rsv) throw new HttpError(404, 'not_found', 'Reservasi tidak ditemukan.');
    if (rsv.status !== 'pending') throw new HttpError(409, 'invalid_state', 'Reservasi sudah tidak aktif.');
    const rmeta = metaQuick(rsv);
    if (rmeta.chunked !== true) throw new HttpError(409, 'chunk_not_allowed', 'Reservasi ini bukan unggahan berkelah.');
    const kind = rmeta.kind === 'video' ? 'video' : rmeta.kind === 'audio' ? 'audio' : 'photo';

    const n = Number(c.url.searchParams.get('part'));
    const off = Number(c.url.searchParams.get('offset'));
    if (!Number.isInteger(n) || n < 0 || n >= MAX_VIDEO_PARTS) throw new HttpError(400, 'bad_part', 'Nomor bongkah tidak valid.');
    if (!Number.isInteger(off) || off < 0 || off > rsv.reserved_size) throw new HttpError(400, 'bad_offset', 'Offset bongkah tidak valid.');
    const len = Number(c.req.headers.get('content-length') ?? '0');
    if (!Number.isFinite(len) || len <= 0 || len > MAX_CHUNK_BYTES) throw new HttpError(413, 'chunk_too_large', 'Bongkah maksimal 10 MB.');
    if (off + len > rsv.reserved_size) throw new HttpError(413, 'file_too_large', 'Total melebihi reservasi.');

    const stateKey = stateKeyOf(rsv.r2_key);
    const st = parseChunkState(await mediaBytesSmart(c.env, stateKey));
    if (st) {
      // Duplikat jujur: klien mengirim ulang bongkah yang sudah tercatat
      // (mis. jawaban hilang karena jaringan) → ack tanpa menulis ulang.
      if (st.n === n + 1 && st.off === off + len) return json({ ok: true, off: st.off });
      if (st.n !== n || st.off !== off) {
        throw new HttpError(409, 'chunk_out_of_order',
          `Bongkah tidak berurutan (server menunggu #${st.n} pada offset ${st.off}).`,
          { expectPart: st.n, expectOff: st.off });
      }
    } else if (n !== 0 || off !== 0) {
      throw new HttpError(409, 'chunk_out_of_order', 'Bongkah pertama harus #0 pada offset 0.', { expectPart: 0, expectOff: 0 });
    }

    const buf = await c.req.arrayBuffer();
    const size = buf.byteLength;
    if (size !== len) throw new HttpError(400, 'bad_length', 'Ukuran isi tidak cocok dengan header.');
    const declared = (c.req.headers.get('content-type') ?? '').split(';')[0].trim();

    // Tujuan gudang dipilih SEKALI (bongkah 0) lalu konsisten sampai selesai —
    // gudang tumbang di tengah jalan tidak boleh memecah bongkah ke dua tempat.
    const dest: MediaDest = st?.dest ?? ((mediaConfigured(c.env) && await mediaHealthy(c.env)) ? 'vps' : 'emerg');

    let ct = 'application/octet-stream';
    if (n === 0) {
      const head16 = new Uint8Array(buf, 0, Math.min(16, size));
      const detected = detectMediaMime(head16);
      if (!detected) throw new HttpError(415, 'unsupported_media', 'Berkas bukan gambar/video yang valid.');
      const kindOk = kind === 'video' ? isAllowedVideoMime(detected) : kind === 'audio' ? r20AudioDetOk(detected) : isAllowedMime(detected); // R20: audio
      if (!kindOk || !r20MimeOk(detected, declared)) throw new HttpError(415, 'unsupported_media', 'Jenis berkas tidak cocok dengan yang dipesan.');
      ct = detected; // content-type final diambil dari sini saat perakitan
    }

    await mediaPutDest(c.env, dest, partKeyOf(rsv.r2_key, n), buf, ct);
    await mediaPutDest(c.env, dest, stateKey,
      new TextEncoder().encode(JSON.stringify({ n: n + 1, off: off + size, dest })).buffer as ArrayBuffer,
      'application/json');
    return json({ ok: true, off: off + size });
  }),

  // 3) FINALIZE — FIX BUG #2: ukuran dibaca dari gudang ATAU R2 darurat (yang mana saja yang punya berkasnya).
  route('POST', '/api/uploads/:id/finalize', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const rsv = await c.env.DB.prepare('SELECT id,photo_id,r2_key,reserved_size,status,meta_json FROM upload_reservations WHERE id=?1 AND account_id=?2')
      .bind(c.params.id, a.id).first<Reservation>();
    if (!rsv) throw new HttpError(404, 'not_found', 'Reservasi tidak ditemukan.');
    if (rsv.status === 'committed') return json({ status: 'synced' });
    if (rsv.status !== 'uploaded') throw new HttpError(409, 'invalid_state', 'Reservasi belum mengunggah berkas.');
    let mediaDest: MediaDest = 'vps'; // R103: lokasi blob final — dicatat ke photos.media_dest (ikon status galeri)

    // R81: unggahan berkelah — rakit bongkah menjadi berkas final dulu.
    const cm = metaQuick(rsv);
    if (cm.chunked === true) {
      const stateKey = stateKeyOf(rsv.r2_key);
      const st = parseChunkState(await mediaBytesSmart(c.env, stateKey));
      if (!st || st.n <= 0 || st.off <= 0) throw new HttpError(409, 'no_chunks', 'Bongkah belum diunggah.');
      if (st.n > MAX_VIDEO_PARTS) throw new HttpError(413, 'too_many_parts', 'Terlalu banyak bongkah.');
      const parts: string[] = [];
      for (let i = 0; i < st.n; i++) parts.push(partKeyOf(rsv.r2_key, i));
      await mediaAssembleSmart(c.env, st.dest, rsv.r2_key, parts);
      await mediaDeleteDest(c.env, st.dest, stateKey); // berkas status tak lagi diperlukan
      mediaDest = st.dest; // R103: tujuan dipilih sekali di bongkah 0 — inilah lokasi blob
    }

    let actualSize = 0;
    if (mediaConfigured(c.env)) {
      const h = await mediaHeadSmart(c.env, rsv.r2_key); // ← FIX: cek VPS atau R2 darurat
      if (!h.ok) throw new HttpError(409, 'object_missing', 'Berkas belum ada di penyimpanan.');
      actualSize = h.size;
      if (h.where === 'emerg') mediaDest = 'emerg'; // R103: hanya ada di R2 darurat
    } else {
      const head = await c.env.PHOTOS.head(rsv.r2_key);
      if (!head) throw new HttpError(409, 'object_missing', 'Berkas belum ada di penyimpanan.');
      actualSize = head.size;
    }
    if (actualSize > rsv.reserved_size) {
      await mediaDeleteSmart(c.env, rsv.r2_key);
      await c.env.DB.batch([
        c.env.DB.prepare('UPDATE accounts SET reserved_bytes = MAX(0, reserved_bytes - ?1) WHERE id = ?2').bind(rsv.reserved_size, a.id),
        c.env.DB.prepare("UPDATE upload_reservations SET status='released' WHERE id=?1").bind(rsv.id),
      ]);
      throw new HttpError(413, 'file_too_large', 'Ukuran berkas melebihi reservasi.');
    }
    // R81: bongkah — ukuran rakitan HARUS sama persis dengan reservasi
    // (klien memesan blob.size; tidak ada alasan hasil rakitan berbeda).
    if (cm.chunked === true && actualSize !== rsv.reserved_size) {
      await mediaDeleteSmart(c.env, rsv.r2_key);
      await c.env.DB.batch([
        c.env.DB.prepare('UPDATE accounts SET reserved_bytes = MAX(0, reserved_bytes - ?1) WHERE id = ?2').bind(rsv.reserved_size, a.id),
        c.env.DB.prepare("UPDATE upload_reservations SET status='released' WHERE id=?1").bind(rsv.id),
      ]);
      throw new HttpError(413, 'size_mismatch', 'Hasil rakitan bongkah tidak sama dengan yang dipesan — unggah diulang.');
    }

    const meta = JSON.parse(rsv.meta_json) as {
      filename: string; childName: string; className: string; activityName: string; note: string;
      extraNames?: string[]; // R47: foto bersama
      capturedAt: number; savedAt: number; mime: string; sha256: string | null;
      deviceId: string; deviceLabel: string; kind: string;
    };
    const already = await c.env.DB.prepare('SELECT 1 AS x FROM photos WHERE account_id=?1 AND id=?2').bind(a.id, rsv.photo_id).first();
    const t = now();
    if (!already) {
      await c.env.DB.batch([
        c.env.DB.prepare(
          'INSERT INTO photos(account_id,id,kind,filename,child_name,class_name,activity_name,note,extra_names,captured_at,saved_at,mime,size_bytes,sha256,device_id,device_label,r2_key,created_at,updated_at,version,media_dest) VALUES(?1,?2,?3,?4,?5,?6,?7,?8,?18,?9,?10,?11,?12,?13,?14,?15,?16,?17,?17,1,?19)',
        ).bind(a.id, rsv.photo_id, meta.kind === 'video' ? 'video' : meta.kind === 'audio' ? 'audio' : 'photo', meta.filename, meta.childName, meta.className, meta.activityName, meta.note, meta.capturedAt, meta.savedAt, meta.mime, actualSize, meta.sha256, meta.deviceId, meta.deviceLabel, rsv.r2_key, t, JSON.stringify(meta.extraNames ?? []), mediaDest), // R47: extra_names (param ?18); R103: media_dest (param ?19)
        c.env.DB.prepare('UPDATE accounts SET used_bytes = used_bytes + ?1, reserved_bytes = MAX(0, reserved_bytes - ?2) WHERE id = ?3').bind(actualSize, rsv.reserved_size, a.id),
        c.env.DB.prepare("UPDATE upload_reservations SET status='committed', actual_size=?1 WHERE id=?2 AND status='uploaded'").bind(actualSize, rsv.id),
      ]);
    } else {
      await c.env.DB.batch([
        c.env.DB.prepare('UPDATE accounts SET reserved_bytes = MAX(0, reserved_bytes - ?1) WHERE id = ?2').bind(rsv.reserved_size, a.id),
        c.env.DB.prepare("UPDATE upload_reservations SET status='committed', actual_size=?1 WHERE id=?2 AND status='uploaded'").bind(actualSize, rsv.id),
      ]);
    }
    await audit(c.env, a.id, meta.kind === 'video' ? 'video_upload' : meta.kind === 'audio' ? 'audio_upload' : 'photo_upload');
    return json({ status: 'synced', dest: mediaDest }); // R103: klien mencatat lokasi blob utk ikon status
  }),

  route('POST', '/api/uploads/:id/cancel', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const rsv = await c.env.DB.prepare('SELECT id,r2_key,reserved_size,status FROM upload_reservations WHERE id=?1 AND account_id=?2')
      .bind(c.params.id, a.id).first<{ id: string; r2_key: string; reserved_size: number; status: string }>();
    if (!rsv) throw new HttpError(404, 'not_found', 'Reservasi tidak ditemukan.');
    if (rsv.status === 'pending' || rsv.status === 'uploaded') {
      if (rsv.status === 'uploaded') await mediaDeleteSmart(c.env, rsv.r2_key);
      // R81: bersihkan sisa bongkah + berkas status (bila unggahan berkelah).
      try {
        const st = parseChunkState(await mediaBytesSmart(c.env, stateKeyOf(rsv.r2_key)));
        if (st && st.n > 0) {
          for (let i = 0; i < Math.min(st.n, MAX_VIDEO_PARTS); i++) {
            await mediaDeleteDest(c.env, st.dest, partKeyOf(rsv.r2_key, i));
          }
          await mediaDeleteDest(c.env, st.dest, stateKeyOf(rsv.r2_key));
        }
      } catch { /* pembersihan terbaik — jangan menolak cancel */ }
      await c.env.DB.batch([
        c.env.DB.prepare('UPDATE accounts SET reserved_bytes = MAX(0, reserved_bytes - ?1) WHERE id = ?2').bind(rsv.reserved_size, a.id),
        c.env.DB.prepare("UPDATE upload_reservations SET status='released' WHERE id=?1").bind(rsv.id),
      ]);
    }
    return json({ ok: true });
  }),
];
R103EOF
echo "   [OK] worker/src/uploads.ts"
cat > worker/src/recovery.ts <<'R103EOF'
import type { Env } from './env';
import { mediaHealthy, mediaPut, mediaHead } from './mediastore';

/** Pemulihan berkas darurat (R2 → gudang VPS): dipicu otomatis (aplikasi dibuka
 *  staf / cron harian) dan manual dari halaman admin. Satu proses pada satu waktu;
 *  hanya jalan bila gudang sehat; ukuran diverifikasi SEBELUM salinan darurat dihapus. */

const EMERG_PREFIX = 'emerg:';
const BATCH = 8;

let running = false;
let lastRun = 0;

export function recoveryStatus(): { running: boolean; lastRunAt: number } {
  return { running, lastRunAt: lastRun };
}

/** Hitung berkas di cadangan darurat (maks dihitung 2000; lebih dari itu dilaporkan 'more'). */
export async function countEmergency(env: Env): Promise<{ count: number; more: boolean }> {
  let n = 0;
  let cursor: string | undefined;
  let page = await env.PHOTOS.list({ prefix: EMERG_PREFIX, limit: 500, cursor });
  n += page.objects.length;
  while (page.truncated && n < 2000) {
    cursor = page.cursor;
    page = await env.PHOTOS.list({ prefix: EMERG_PREFIX, limit: 500, cursor });
    n += page.objects.length;
  }
  return { count: n, more: page.truncated };
}

export async function runRecovery(env: Env, force = false): Promise<{ done: number; failed: number; remaining: number; note?: string }> {
  const now = Date.now();
  if (running) return { done: 0, failed: 0, remaining: -1, note: 'sudah berjalan' };
  if (!force && now - lastRun < 5 * 60_000) return { done: 0, failed: 0, remaining: -1, note: 'jeda 5 menit' };
  if (!(await mediaHealthy(env, true))) return { done: 0, failed: 0, remaining: -1, note: 'gudang belum sehat' };

  running = true;
  let done = 0, failed = 0, aborted = false;
  try {
    let cursor: string | undefined;
    let page = await env.PHOTOS.list({ prefix: EMERG_PREFIX, limit: BATCH, cursor });
    while (true) {
      for (const obj of page.objects) {
        try {
          const got = await env.PHOTOS.get(obj.key);
          const buf = got ? await got.arrayBuffer() : null;
          if (!buf) { failed++; continue; }
          const destKey = obj.key.slice(EMERG_PREFIX.length);
          await mediaPut(env, destKey, buf, obj.httpMetadata?.contentType ?? 'application/octet-stream');
          const head = await mediaHead(env, destKey);
          if (!head.ok || head.size !== buf.byteLength) { failed++; continue; } // verifikasi gagal: salinan darurat DIPERTAHANKAN
          await env.PHOTOS.delete(obj.key); // dihapus HANYA setelah verifikasi
          // R103: blob kini di gudang — catat lokasinya di D1 (ikon galeri ✓✓/server
          // berganti otomatis via feed). Kunci part (.cN/.cst) tak pernah cocok
          // dengan r2_key foto → UPDATE no-op aman.
          await env.DB.prepare("UPDATE photos SET media_dest='vps' WHERE r2_key=?1").bind(destKey).run().catch(() => {});
          done++;
        } catch { failed++; }
        if (!(await mediaHealthy(env))) { aborted = true; break; } // gudang drop di tengah jalan: berhenti
      }
      if (aborted || !page.truncated) break;
      cursor = page.cursor;
      page = await env.PHOTOS.list({ prefix: EMERG_PREFIX, limit: BATCH, cursor });
    }
    lastRun = Date.now();
    const rem = await countEmergency(env);
    return { done, failed, remaining: aborted ? -1 : rem.count };
  } finally {
    running = false;
  }
}
R103EOF
echo "   [OK] worker/src/recovery.ts"
cat > worker/src/photocopy.ts <<'R103EOF'
// R23: Salin/tempel fisik - menyalin foto/video/audio ke folder tujuan sebagai
// berkas BARU: objek media baru (gudang VPS, jatuh ke R2 darurat bila perlu) +
// baris photos baru (version 1) + kuota terpakai baru. Sumber tetap utuh.
// Berbeda dengan "pindah" (R22: hanya mengubah folder_id lewat
// /api/folders/move-photos), salinan bersifat fisik dan ikut tersinkron ke
// semua perangkat lewat trigger photo_changes (INSERT menyalakan trigger).
// R64: copyMedia & copyThumb diekspor + copyThumb kini LINTAS-AKUN (sumber &
// tujuan boleh beda workspace) — dipakai adminmedia.ts (salin lintas workspace
// oleh super admin). Pemakaian salin-staf tidak berubah.
import { requireWriteAuth } from './auth'; // R63: semua rute di berkas ini kini digerbang (tulisan)
import { thumbKey } from './sync';
import { HttpError, audit, json, now, readJson, route, uuid } from './util';
import type { Env } from './env';
import { isUuid } from '../../shared/validation';
import { mediaConfigured, mediaHealthy, mediaGet, mediaPut, mediaPutSmart, mediaDeleteSmart, mediaBytes } from './mediastore';

const MAX_COPY = 10; // item per permintaan (hemat subrequest worker: 2-3 fetch per item)
const MAX_TOTAL_BYTES = 250_000_000; // total per permintaan (stream besar memakan waktu)
const EMERG = 'emerg:'; // HARUS sama dengan prefiks darurat di mediastore.ts

interface SrcRow {
  id: string; kind: string; filename: string; child_name: string; class_name: string;
  activity_name: string; note: string; extra_names: string; captured_at: number; mime: string; size_bytes: number; // R47: extra_names ikut tersalin
  sha256: string | null; device_id: string; device_label: string; r2_key: string;
}

/** Salin isi berkas media. Jalur: gudang -> gudang (stream, tanpa buffer besar).
 *  Bila sumber hanya ada di R2 darurat (unggahan dari zaman gudang mati), baca
 *  dari R2 lalu tulis lewat mediaPutSmart (mendarat kembali di gudang bila sehat).
 *  Bila gudang sedang tidak sehat: R2 darurat -> R2 darurat (tetap bisa jalan).
 *  R64: kini diekspor — dipakai juga oleh adminmedia.ts (salin lintas workspace).
 *  R103: mengembalikan LOKASI salinan hasil ('vps' | 'emerg') — dicatat ke
 *  photos.media_dest (ikon status galeri). */
export async function copyMedia(env: Env, srcKey: string, dstKey: string, mime: string): Promise<'vps' | 'emerg'> {
  if (mediaConfigured(env) && await mediaHealthy(env)) {
    let streamed = false;
    try {
      const res = await mediaGet(env, srcKey, new Request('https://media.internal/fetch'), {});
      if (res.status === 200 && res.body) {
        await mediaPut(env, dstKey, res.body, mime);
        streamed = true;
      }
      // status lain (mis. 404) = sumber kemungkinan hanya di R2 darurat -> lanjut
    } catch { /* gudang terganggu di tengah jalan -> coba R2 darurat */ }
    if (streamed) return 'vps';
  }
  const obj = await env.PHOTOS.get(EMERG + srcKey).catch(() => null);
  if (!obj || !obj.body) throw new HttpError(404, 'object_missing', 'Berkas sumber tidak ditemukan di penyimpanan.');
  const r = await mediaPutSmart(env, dstKey, obj.body, mime); // R103: 'vps' | 'emergency'
  return r === 'emergency' ? 'emerg' : 'vps';
}

/** Salin thumbnail (kecil, hidup langsung di R2) — R64: LINTAS-AKUN: sumber dari
 *  thumbs/<srcAccountId>/<srcId>, tujuan thumbs/<dstAccountId>/<dstId> (akun
 *  sumber & tujuan boleh beda workspace — salin lintas workspace super admin).
 *  Kegagalan TIDAK fatal - perangkat lain tetap bisa meminta ulang / mengunggah
 *  thumbnail nanti. */
export async function copyThumb(env: Env, srcAccountId: string, srcId: string, dstAccountId: string, dstId: string): Promise<void> {
  try {
    const src = await env.PHOTOS.get(thumbKey(srcAccountId, srcId)).catch(() => null);
    if (src) {
      await env.PHOTOS.put(thumbKey(dstAccountId, dstId), await src.arrayBuffer(), {
        httpMetadata: { contentType: src.httpMetadata?.contentType ?? 'image/jpeg' },
      });
      return;
    }
    // thumbnail lama kadang masih di gudang (migrasi malas, ala sync.ts)
    if (mediaConfigured(env)) {
      const buf = await mediaBytes(env, thumbKey(srcAccountId, srcId));
      if (buf) await env.PHOTOS.put(thumbKey(dstAccountId, dstId), buf, { httpMetadata: { contentType: 'image/jpeg' } });
    }
  } catch { /* thumbnail opsional - jangan gagalkan salinan */ }
}

export const copyRoutes = [
  // PENTING: terdaftar SEBELUM dataRoutes agar POST /api/photos/copy tidak
  // tertelan pola /api/photos/:id (pelajaran rute "changes" di sync.ts).
  route('POST', '/api/photos/copy', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const b = await readJson<{ photoIds?: unknown; folderId?: unknown }>(c.req);
    if (!Array.isArray(b.photoIds) || b.photoIds.length === 0)
      throw new HttpError(400, 'invalid_photos', 'Pilih foto yang ingin disalin.');
    if (b.photoIds.length > MAX_COPY)
      throw new HttpError(400, 'too_many', 'Maksimal ' + MAX_COPY + ' berkas per salinan.');
    if (b.photoIds.some((x) => !isUuid(x)))
      throw new HttpError(400, 'invalid_photos', 'Ada ID foto yang tidak valid.');
    const ids = Array.from(new Set(b.photoIds as string[]));

    // Folder tujuan ('' / null = galeri akar)
    let target: string | null = null;
    if (b.folderId != null && b.folderId !== '') {
      if (!isUuid(b.folderId)) throw new HttpError(400, 'invalid_folder', 'Folder tujuan tidak valid.');
      const f = await c.env.DB.prepare('SELECT id FROM folders WHERE account_id=?1 AND id=?2')
        .bind(a.id, b.folderId).first();
      if (!f) throw new HttpError(404, 'folder_not_found', 'Folder tujuan tidak ditemukan.');
      target = b.folderId;
    }

    // Ambil baris sumber (foto yang tak ada dilaporkan per-item, bukan gagal total)
    const srcs: SrcRow[] = [];
    const missing: string[] = [];
    for (const id of ids) {
      const r = await c.env.DB.prepare(
        'SELECT id,kind,filename,child_name,class_name,activity_name,note,extra_names,captured_at,mime,size_bytes,sha256,device_id,device_label,r2_key FROM photos WHERE account_id=?1 AND id=?2',
      ).bind(a.id, id).first<SrcRow>();
      if (r) srcs.push(r); else missing.push(id);
    }
    if (!srcs.length) throw new HttpError(404, 'not_found', 'Foto sumber tidak ditemukan.');

    const total = srcs.reduce((s, r) => s + r.size_bytes, 0);
    if (total > MAX_TOTAL_BYTES)
      throw new HttpError(413, 'too_large', 'Total ukuran salinan maksimal 250 MB per permintaan. Salin sedikit-sedikit.');

    // Kuota: naikkan atomik untuk seluruh batch; yang gagal di tengah di-refund.
    const q = await c.env.DB.prepare(
      'UPDATE accounts SET used_bytes = used_bytes + ?1 WHERE id = ?2 AND used_bytes + reserved_bytes + ?1 <= quota_bytes',
    ).bind(total, a.id).run();
    if (!q.meta.changes)
      throw new HttpError(413, 'quota_exceeded', 'Kuota cloud tidak cukup untuk menyalin ' + srcs.length + ' berkas.');

    const t = now();
    const created: string[] = [];
    const failed: Array<{ id: string; code: string; message: string }> =
      missing.map((id) => ({ id, code: 'not_found', message: 'Foto tidak ditemukan.' }));
    let refund = 0;
    for (const src of srcs) {
      const newId = uuid();
      const newKey = 'photos/' + a.id + '/' + newId;
      try {
        const mdest = await copyMedia(c.env, src.r2_key, newKey, src.mime); // R103: lokasi salinan (vps/emerg)
        try {
          await c.env.DB.prepare(
            'INSERT INTO photos(account_id,id,kind,filename,child_name,class_name,activity_name,note,extra_names,captured_at,saved_at,mime,size_bytes,sha256,device_id,device_label,r2_key,created_at,updated_at,version,folder_id,media_dest) ' +
            'VALUES(?1,?2,?3,?4,?5,?6,?7,?8,?19,?9,?10,?11,?12,?13,?14,?15,?16,?17,?17,1,?18,?20)',
          ).bind(a.id, newId, src.kind, src.filename, src.child_name, src.class_name, src.activity_name, src.note, src.captured_at, t, src.mime, src.size_bytes, src.sha256, src.device_id, src.device_label, newKey, t, target, src.extra_names, mdest).run(); // R47: extra_names (param ?19); R103: media_dest (param ?20)
          await copyThumb(c.env, a.id, src.id, a.id, newId); // R64: tanda tangan lintas-akun (salin-staf: akun sama)
          created.push(newId);
        } catch (e) {
          // Baris gagal (sangat jarang) - bersihkan salinan media agar tak jadi sampah.
          await mediaDeleteSmart(c.env, newKey).catch(() => {});
          throw e;
        }
      } catch (e) {
        refund += src.size_bytes;
        const he = e instanceof HttpError ? e : null;
        failed.push({ id: src.id, code: he ? he.code : 'copy_failed', message: he ? he.message : 'Gagal menyalin berkas. Coba lagi.' });
      }
    }
    if (refund > 0) {
      await c.env.DB.prepare('UPDATE accounts SET used_bytes = MAX(0, used_bytes - ?1) WHERE id = ?2')
        .bind(refund, a.id).run();
    }
    await audit(c.env, a.id, 'photos_copy', (target === null ? 'akar' : target) + ' ok=' + created.length + ' gagal=' + failed.length);
    return json({ ok: true, created, failed });
  }),
];
R103EOF
echo "   [OK] worker/src/photocopy.ts"
cat > worker/src/adminmedia.ts <<'R103EOF'
// R64: Super admin lintas workspace — rute /api/admin/* KHUSUS bendera super
// (admins.super, D1 0019). Super admin (SATU akun, dipromosikan lewat
// scripts/make-super-admin.mjs) dapat:
//   - LIHAT daftar media + thumbnail + media asli (Range utk video) SEMUA
//     workspace (paginasi + filter folder);
//   - SALIN berkas lintas workspace scope EVERYTHING: semua jenis (foto/video/
//     audio) + seluruh metadata ikut; berkas FISIK baru di tujuan (id & r2_key
//     baru, version 1, thumbnail ikut); kuota TUJUAN yang dibebani; folder
//     tujuan opsional; sumber tidak tersentuh.
// Admin BIASA tetap TIDAK bisa (requireSuper → 403) — invarian privasi lama
// ("admin tidak dapat melihat foto anak") hanya dilonggarkan untuk super admin.
// Gerbang perangkat R63 tidak berlaku di sini: konsol admin adalah halaman web
// PC lembaga, bukan perangkat staf.
import { requireSuper } from './admin';
import { checkRate } from './auth';
import { copyMedia, copyThumb } from './photocopy';
import { thumbKey } from './sync';
import { mediaConfigured, mediaGetSmart, mediaBytes, mediaDeleteSmart } from './mediastore';
import { HttpError, audit, json, now, readJson, route, uuid, type Ctx } from './util';
import { detectMime, isUuid, parseExtraNames } from '../../shared/validation';
import { buildCopiedRow, crossCopyTotal, parseCrossCopyBody, type CrossSrc } from './supercopy';

interface Ws { id: string; name: string; code: string }

async function requireWs(c: Ctx): Promise<Ws> {
  const w = await c.env.DB.prepare('SELECT id,name,code FROM accounts WHERE id=?1').bind(c.params.id).first<Ws>();
  if (!w) throw new HttpError(404, 'not_found', 'Workspace tidak ditemukan.');
  return w;
}

export const adminMediaRoutes = [
  // ---- daftar media workspace (paginasi; filter folder opsional) ----
  route('GET', '/api/admin/workspaces/:id/photos', async (c) => {
    await requireSuper(c);
    const w = await requireWs(c);
    const limit = Math.min(200, Math.max(1, Math.floor(Number(c.url.searchParams.get('limit')) || 60)));
    const offset = Math.max(0, Math.floor(Number(c.url.searchParams.get('offset')) || 0));
    // Filter folder: '' = semua · 'root' = akar galeri (folder_id kosong) · uuid = folder itu.
    const folder = (c.url.searchParams.get('folder') ?? '').trim();
    if (folder && folder !== 'root' && !isUuid(folder))
      throw new HttpError(400, 'invalid_folder', 'Filter folder tidak valid.');
    let sql = 'SELECT id,kind,filename,child_name AS childName,class_name AS className,activity_name AS activityName,note,extra_names,captured_at AS capturedAt,mime,size_bytes AS size,folder_id AS folderId,starred,device_id AS deviceId,device_label AS deviceLabel FROM photos WHERE account_id=?1';
    const args: unknown[] = [w.id];
    if (folder === 'root') sql += " AND (folder_id IS NULL OR folder_id='')";
    else if (folder) { sql += ` AND folder_id=?${args.length + 1}`; args.push(folder); }
    sql += ` ORDER BY captured_at DESC LIMIT ?${args.length + 1} OFFSET ?${args.length + 2}`;
    args.push(limit, offset);
    const r = await c.env.DB.prepare(sql).bind(...args).all<Record<string, unknown>>();
    const photos = r.results.map((row) => {
      const { extra_names, ...rest } = row;
      return { ...(rest as object), extraNames: parseExtraNames(extra_names as string) };
    });
    return json({ workspace: { id: w.id, name: w.name }, photos, hasMore: photos.length === limit });
  }),

  // ---- daftar folder workspace (pemilih folder tujuan salin + filter) ----
  route('GET', '/api/admin/workspaces/:id/folders', async (c) => {
    await requireSuper(c);
    const w = await requireWs(c);
    const r = await c.env.DB.prepare('SELECT id,name,parent_id AS parentId,created_at AS createdAt FROM folders WHERE account_id=?1 ORDER BY created_at LIMIT 500')
      .bind(w.id).all<{ id: string; name: string; parentId: string | null; createdAt: number }>();
    return json({ workspace: { id: w.id, name: w.name }, folders: r.results });
  }),

  // ---- thumbnail (R2 dulu, lalu gudang — migrasi malas, cermin sync.ts) ----
  route('GET', '/api/admin/workspaces/:id/photos/:pid/thumb', async (c) => {
    await requireSuper(c);
    const w = await requireWs(c);
    const exists = await c.env.DB.prepare('SELECT 1 AS x FROM photos WHERE account_id=?1 AND id=?2').bind(w.id, c.params.pid).first();
    if (!exists) throw new HttpError(404, 'not_found', 'Foto tidak ditemukan.');
    const obj = await c.env.PHOTOS.get(thumbKey(w.id, c.params.pid));
    if (obj) {
      return new Response(obj.body, { headers: { 'content-type': obj.httpMetadata?.contentType ?? 'image/jpeg', 'cache-control': 'private, no-store', 'x-content-type-options': 'nosniff' } });
    }
    if (mediaConfigured(c.env)) {
      const buf = await mediaBytes(c.env, thumbKey(w.id, c.params.pid));
      if (buf) {
        const mime = detectMime(new Uint8Array(buf, 0, Math.min(16, buf.byteLength))) ?? 'image/jpeg';
        await c.env.PHOTOS.put(thumbKey(w.id, c.params.pid), buf, { httpMetadata: { contentType: mime } }).catch(() => {});
        return new Response(buf, { headers: { 'content-type': mime, 'cache-control': 'private, no-store', 'x-content-type-options': 'nosniff' } });
      }
    }
    return new Response(null, { status: 204, headers: { 'cache-control': 'no-store' } });
  }),

  // ---- media asli (Range didukung — video bisa diputar & digeser; cermin data.ts) ----
  route('GET', '/api/admin/workspaces/:id/photos/:pid/content', async (c) => {
    await requireSuper(c);
    const w = await requireWs(c);
    const row = await c.env.DB.prepare('SELECT r2_key,mime,filename FROM photos WHERE account_id=?1 AND id=?2').bind(w.id, c.params.pid)
      .first<{ r2_key: string; mime: string; filename: string }>();
    if (!row) throw new HttpError(404, 'not_found', 'Foto tidak ditemukan.');

    if (mediaConfigured(c.env)) {
      // Jalur worker: berkas di gudang VPS ATAU R2 darurat (otomatis) — proxy apa adanya.
      return mediaGetSmart(c.env, row.r2_key, c.req, {
        'content-disposition': `inline; filename="${row.filename.replace(/[^\w.-]/g, '_')}"`,
        'x-content-type-options': 'nosniff',
      });
    }

    // Jalur lama (aplikasi VPS).
    const head = await c.env.PHOTOS.head(row.r2_key);
    if (!head) throw new HttpError(404, 'object_missing', 'Berkas tidak ditemukan di penyimpanan.');
    const total = head.size;
    const base: Record<string, string> = {
      'content-type': row.mime, 'cache-control': 'private, no-store', 'x-content-type-options': 'nosniff',
      'content-disposition': `inline; filename="${row.filename.replace(/[^\w.-]/g, '_')}"`,
      'accept-ranges': 'bytes', 'content-length': String(total),
    };
    const range = c.req.headers.get('range');
    if (range) {
      const m = /^bytes=(\d*)-(\d*)$/.exec(range.trim());
      if (m && (m[1] !== '' || m[2] !== '')) {
        let start: number; let end: number;
        if (m[1] === '') { const suf = Math.max(1, parseInt(m[2], 10)); start = Math.max(0, total - suf); end = total - 1; }
        else { start = parseInt(m[1], 10); end = m[2] === '' ? total - 1 : Math.min(parseInt(m[2], 10), total - 1); }
        if (Number.isNaN(start) || Number.isNaN(end) || start > end || start >= total) {
          return new Response(null, { status: 416, headers: { 'content-range': `bytes */${total}` } });
        }
        const obj = await c.env.PHOTOS.get(row.r2_key, { range: { offset: start, length: end - start + 1 } });
        if (!obj) throw new HttpError(404, 'object_missing', 'Berkas tidak ditemukan di penyimpanan.');
        return new Response(obj.body, { status: 206, headers: { ...base, 'content-range': `bytes ${start}-${end}/${total}`, 'content-length': String(end - start + 1) } });
      }
    }
    const obj = await c.env.PHOTOS.get(row.r2_key);
    if (!obj) throw new HttpError(404, 'object_missing', 'Berkas tidak ditemukan di penyimpanan.');
    return new Response(obj.body, { status: 200, headers: base });
  }),

  // ---- salin lintas workspace (scope EVERYTHING) — super admin saja ----
  route('POST', '/api/admin/cross-copy', async (c) => {
    const adm = await requireSuper(c);
    await checkRate(c, [[`xcopy:${adm.username}`, 30]]); // ringan: 30 salin / jendela
    const parsed = parseCrossCopyBody(await readJson<unknown>(c.req));
    if (!parsed.ok) throw new HttpError(400, parsed.code, parsed.message);
    const req = parsed.req;

    const srcW = await c.env.DB.prepare('SELECT id,name,code FROM accounts WHERE id=?1').bind(req.sourceWorkspaceId).first<Ws>();
    if (!srcW) throw new HttpError(404, 'not_found', 'Workspace sumber tidak ditemukan.');
    const dstW = await c.env.DB.prepare('SELECT id,name,code FROM accounts WHERE id=?1').bind(req.targetWorkspaceId).first<Ws>();
    if (!dstW) throw new HttpError(404, 'not_found', 'Workspace tujuan tidak ditemukan.');

    // Folder tujuan harus milik workspace TUJUAN ('' / null = akar galeri).
    let target: string | null = null;
    if (req.targetFolderId) {
      const f = await c.env.DB.prepare('SELECT id FROM folders WHERE account_id=?1 AND id=?2').bind(dstW.id, req.targetFolderId).first();
      if (!f) throw new HttpError(404, 'folder_not_found', 'Folder tujuan tidak ditemukan di workspace tujuan.');
      target = req.targetFolderId;
    }

    // Baris sumber (per-item — yang hilang dilaporkan per-item, bukan gagal total).
    const srcs: CrossSrc[] = [];
    const missing: string[] = [];
    for (const id of req.photoIds) {
      const r = await c.env.DB.prepare(
        'SELECT id,kind,filename,child_name,class_name,activity_name,note,extra_names,captured_at,mime,size_bytes,sha256,device_id,device_label,r2_key FROM photos WHERE account_id=?1 AND id=?2',
      ).bind(srcW.id, id).first<CrossSrc>();
      if (r) srcs.push(r); else missing.push(id);
    }
    if (!srcs.length) throw new HttpError(404, 'not_found', 'Foto sumber tidak ditemukan.');

    const { total, tooLarge } = crossCopyTotal(srcs);
    if (tooLarge) throw new HttpError(413, 'too_large', 'Total ukuran salinan maksimal 250 MB per permintaan. Salin sedikit-sedikit.');

    // Kuota workspace TUJUAN naik atomik untuk seluruh batch; gagal di tengah di-refund.
    const q = await c.env.DB.prepare(
      'UPDATE accounts SET used_bytes = used_bytes + ?1 WHERE id = ?2 AND used_bytes + reserved_bytes + ?1 <= quota_bytes',
    ).bind(total, dstW.id).run();
    if (!q.meta.changes)
      throw new HttpError(413, 'quota_exceeded', `Kuota workspace "${dstW.name}" tidak cukup untuk ${srcs.length} berkas.`);

    const t = now();
    const created: string[] = [];
    const failed: Array<{ id: string; code: string; message: string }> =
      missing.map((id) => ({ id, code: 'not_found', message: 'Foto tidak ditemukan.' }));
    let refund = 0;
    for (const s of srcs) {
      const newId = uuid();
      const newKey = 'photos/' + dstW.id + '/' + newId;
      try {
        const mdest = await copyMedia(c.env, s.r2_key, newKey, s.mime); // R103: lokasi salinan (vps/emerg)
        try {
          const row = buildCopiedRow(s, { accountId: dstW.id, photoId: newId, r2Key: newKey, folderId: target, at: t });
          await c.env.DB.prepare(
            'INSERT INTO photos(account_id,id,kind,filename,child_name,class_name,activity_name,note,extra_names,captured_at,saved_at,mime,size_bytes,sha256,device_id,device_label,r2_key,created_at,updated_at,version,folder_id,media_dest) ' +
            'VALUES(?1,?2,?3,?4,?5,?6,?7,?8,?19,?9,?10,?11,?12,?13,?14,?15,?16,?17,?17,1,?18,?20)',
          ).bind(row.account_id, row.id, row.kind, row.filename, row.child_name, row.class_name, row.activity_name, row.note, row.captured_at, row.saved_at, row.mime, row.size_bytes, row.sha256, row.device_id, row.device_label, row.r2_key, row.created_at, row.folder_id, row.extra_names, mdest).run();
          await copyThumb(c.env, srcW.id, s.id, dstW.id, newId);
          created.push(newId);
        } catch (e) {
          // Baris gagal (sangat jarang) - bersihkan salinan media agar tak jadi sampah.
          await mediaDeleteSmart(c.env, newKey).catch(() => {});
          throw e;
        }
      } catch (e) {
        refund += s.size_bytes;
        const he = e instanceof HttpError ? e : null;
        failed.push({ id: s.id, code: he ? he.code : 'copy_failed', message: he ? he.message : 'Gagal menyalin berkas. Coba lagi.' });
      }
    }
    if (refund > 0) {
      await c.env.DB.prepare('UPDATE accounts SET used_bytes = MAX(0, used_bytes - ?1) WHERE id = ?2')
        .bind(refund, dstW.id).run();
    }
    await audit(c.env, dstW.id, 'admin_cross_copy', `${adm.username}:${srcW.code}->${dstW.code}${target ? ':' + target.slice(0, 8) : ''} ok=${created.length} gagal=${failed.length}`);
    return json({ ok: true, created, failed, totalBytes: total });
  }),
];
R103EOF
echo "   [OK] worker/src/adminmedia.ts"
cat > worker/src/sync.ts <<'R103EOF'
import { requireAuth, requireWriteAuth } from './auth'; // R63: + requireWriteAuth (gerbang perangkat)
import { HttpError, json, route } from './util';
import { detectMime, isAllowedMime, parseExtraNames } from '../../shared/validation';
import { mediaConfigured, mediaBytes } from './mediastore';

const MAX_THUMB = 300_000;
export const thumbKey = (accountId: string, photoId: string) => `thumbs/${accountId}/${photoId}`;

interface Row { id: string; seq: number; filename: string | null; child_name: string; class_name: string; activity_name: string; note: string; extra_names: string; starred: number; archived: number; captured_at: number; saved_at: number; mime: string; size_bytes: number; version: number; device_id: string; device_label: string; kind: string; folder_id: string | null; media_dest: string } // R22; R47: extra_names; R50: starred; R90: archived; R103: media_dest (lokasi blob — ikon status galeri)

// PENTING: route ini terdaftar SEBELUM GET /api/photos/:id agar "changes" tidak dianggap ID.
export const syncRoutes = [
  route('GET', '/api/photos/changes', async (c) => {
    const a = await requireAuth(c);
    const since = Math.max(0, Math.floor(Number(c.url.searchParams.get('since')) || 0));
    const limit = Math.min(500, Math.max(1, Math.floor(Number(c.url.searchParams.get('limit')) || 100)));
    const headRow = await c.env.DB.prepare('SELECT MAX(seq) AS h FROM photo_changes WHERE account_id=?1').bind(a.id).first<{ h: number | null }>();
    const head = headRow?.h ?? 0;
    const rows = await c.env.DB.prepare(
      `SELECT g.id AS id, g.seq AS seq, p.filename AS filename, p.child_name AS child_name, p.class_name AS class_name,
              p.activity_name AS activity_name, p.note AS note, p.extra_names AS extra_names, p.starred AS starred, p.archived AS archived, p.captured_at AS captured_at, p.saved_at AS saved_at, p.mime AS mime,
              p.size_bytes AS size_bytes, p.version AS version, p.device_id AS device_id, p.device_label AS device_label, p.kind AS kind, p.folder_id AS folder_id, p.media_dest AS media_dest
       FROM (SELECT photo_id AS id, MAX(seq) AS seq FROM photo_changes WHERE account_id=?1 AND seq>?2 GROUP BY photo_id ORDER BY MAX(seq) LIMIT ?3) g
       LEFT JOIN photos p ON p.account_id=?1 AND p.id=g.id ORDER BY g.seq`,
    ).bind(a.id, since, limit).all<Row>();
    const list = rows.results;
    const more = list.length === limit;
    const last = list.length ? list[list.length - 1].seq : since;
    return json({
      changes: list.map((r) => r.filename === null
        ? { id: r.id, seq: r.seq, deleted: true }
        : { id: r.id, seq: r.seq, deleted: false, photo: { filename: r.filename, childName: r.child_name, className: r.class_name, activityName: r.activity_name, note: r.note, extraNames: parseExtraNames(r.extra_names), starred: r.starred ? 1 : 0, archived: r.archived ? 1 : 0, capturedAt: r.captured_at, savedAt: r.saved_at, mime: r.mime, size: r.size_bytes, version: r.version, deviceId: r.device_id, deviceLabel: r.device_label, kind: r.kind, folderId: r.folder_id, mediaDest: r.media_dest === 'emerg' ? 'emerg' : 'vps' } }), // R22; R47: extraNames; R50: starred; R90: archived; R103: mediaDest (lokasi blob)
      cursor: more ? last : Math.max(head, last),
      more,
      head,
    });
  }),

  route('PUT', '/api/photos/:id/thumb', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const exists = await c.env.DB.prepare('SELECT 1 AS x FROM photos WHERE account_id=?1 AND id=?2').bind(a.id, c.params.id).first();
    if (!exists) throw new HttpError(404, 'not_found', 'Foto tidak ditemukan.');
    const buf = await c.req.arrayBuffer();
    if (buf.byteLength === 0 || buf.byteLength > MAX_THUMB) throw new HttpError(413, 'file_too_large', 'Ukuran thumbnail tidak valid.');
    const mime = detectMime(new Uint8Array(buf, 0, Math.min(16, buf.byteLength)));
    if (!mime || !isAllowedMime(mime)) throw new HttpError(415, 'unsupported_media', 'Thumbnail bukan gambar yang valid.');
    await c.env.PHOTOS.put(thumbKey(a.id, c.params.id), buf, { httpMetadata: { contentType: mime } });
    return json({ ok: true });
  }),

  route('GET', '/api/photos/:id/thumb', async (c) => {
    const a = await requireAuth(c);
    const exists = await c.env.DB.prepare('SELECT 1 AS x FROM photos WHERE account_id=?1 AND id=?2').bind(a.id, c.params.id).first();
    if (!exists) throw new HttpError(404, 'not_found', 'Foto tidak ditemukan.');
    const obj = await c.env.PHOTOS.get(thumbKey(a.id, c.params.id));
    if (obj) {
      return new Response(obj.body, { headers: { 'content-type': obj.httpMetadata?.contentType ?? 'image/jpeg', 'cache-control': 'private, no-store', 'x-content-type-options': 'nosniff' } });
    }
    // R2 belum punya? Ambil dari gudang media (migrasi malas) lalu simpan ke R2 untuk selamanya.
    if (mediaConfigured(c.env)) {
      const buf = await mediaBytes(c.env, thumbKey(a.id, c.params.id));
      if (buf) {
        const mime = detectMime(new Uint8Array(buf, 0, Math.min(16, buf.byteLength))) ?? 'image/jpeg';
        await c.env.PHOTOS.put(thumbKey(a.id, c.params.id), buf, { httpMetadata: { contentType: mime } }).catch(() => {});
        return new Response(buf, { headers: { 'content-type': mime, 'cache-control': 'private, no-store', 'x-content-type-options': 'nosniff' } });
      }
    }
    return new Response(null, { status: 204, headers: { 'cache-control': 'no-store' } });
  }),
];
R103EOF
echo "   [OK] worker/src/sync.ts"
cat > tests/r103-uinav.test.ts <<'R103EOF'
// R103: uji murni — nav pill 5 tombol + ikon status simpan (WhatsApp) + lokasi blob.
//  (1) syncBadge: matriks status → jenis ikon (✓✓ perangkat+cloud, awan R2,
//      server gudang-saja, panah unggah, antre, gagal, teks khusus);
//  (2) syncBadgeTitle: keterangan panjang (tooltip) satu bahasa;
//  (3) mergeRemote: mediaDest dari feed R103+ menular ke rekaman lokal
//      (foto baru dari perangkat lain + pembaruan foto lama; feed lama tanpa
//      mediaDest TIDAK menghapus nilai yang sudah ada);
//  (4) naik versi 2.96 → 2.97.
import { describe, expect, it } from 'vitest';
import { syncBadge, syncBadgeTitle } from '../src/lib/syncbadge';
import { mergeRemote, type RemoteChange } from '../src/lib/merge';
import { APP_VERSION } from '../src/lib/settings';
import type { PhotoRec } from '../src/lib/types';

const base = {
  id: 'f1', accountId: 'a1', kind: 'photo' as const, childName: 'Anak', className: '6B',
  activityName: 'Kegiatan', capturedAt: 1, savedAt: 1, mime: 'image/jpeg', size: 100,
  filename: 'x.jpg', deviceId: 'd', deviceLabel: 'HP', state: 'synced' as const,
  loc: 'idb' as const, attempts: 0, nextRetryAt: 0,
};

describe('R103 — syncBadge: ikon status simpan (ala WhatsApp)', () => {
  it('tersimpan di perangkat + cloud → ✓✓ dua centang (double)', () => {
    expect(syncBadge({ state: 'synced', loc: 'idb', mediaDest: 'vps' }).kind).toBe('double');
    expect(syncBadge({ state: 'synced', loc: 'opfs', mediaDest: 'vps' }).kind).toBe('double');
    expect(syncBadge({ state: 'synced', loc: 'idb', mediaDest: undefined }).kind).toBe('double');
  });
  it('blob di R2 darurat → awan outline (cloud), MENIMPA segalanya', () => {
    expect(syncBadge({ state: 'synced', loc: 'idb', mediaDest: 'emerg' }).kind).toBe('cloud');
    expect(syncBadge({ state: 'synced', loc: 'none', mediaDest: 'emerg' }).kind).toBe('cloud');
  });
  it('hanya di gudang lembaga, tidak di perangkat → ikon server', () => {
    expect(syncBadge({ state: 'synced', loc: 'none', mediaDest: 'vps' }).kind).toBe('server');
    expect(syncBadge({ state: 'synced', loc: 'none', mediaDest: undefined }).kind).toBe('server');
  });
  it('mengunggah → panah naik; antre → antrean; gagal → seru', () => {
    expect(syncBadge({ state: 'uploading', loc: 'idb' }).kind).toBe('up');
    expect(syncBadge({ state: 'ready_to_upload', loc: 'idb' }).kind).toBe('queue');
    expect(syncBadge({ state: 'upload_failed', loc: 'idb' }).kind).toBe('warn');
  });
  it('status ber-teks tetap ber-teks', () => {
    expect(syncBadge({ state: 'needs_review', loc: 'idb' })).toEqual({ kind: 'text', text: 'Perlu nama' });
    expect(syncBadge({ state: 'quota_blocked', loc: 'idb' })).toEqual({ kind: 'text', text: 'Kuota penuh' });
    expect(syncBadge({ state: 'delete_pending', loc: 'idb' })).toEqual({ kind: 'text', text: 'Menghapus' });
  });
  it('urutan prioritas benar: emerg > loc-none > double', () => {
    // emerg lebih dulu — blob belum di gudang, apa pun keadaan perangkat
    expect(syncBadge({ state: 'synced', loc: 'none', mediaDest: 'emerg' }).kind).toBe('cloud');
    expect(syncBadge({ state: 'synced', loc: 'none', mediaDest: 'vps' }).kind).toBe('server');
    expect(syncBadge({ state: 'synced', loc: 'idb', mediaDest: 'vps' }).kind).toBe('double');
  });
});

describe('R103 — syncBadgeTitle: keterangan tooltip', () => {
  it('empat lokasi/status inti punya keterangan berbeda & menyebut lokasinya', () => {
    const tDouble = syncBadgeTitle({ state: 'synced', loc: 'idb', mediaDest: 'vps' });
    const tCloud = syncBadgeTitle({ state: 'synced', loc: 'idb', mediaDest: 'emerg' });
    const tServer = syncBadgeTitle({ state: 'synced', loc: 'none', mediaDest: 'vps' });
    const tUp = syncBadgeTitle({ state: 'uploading', loc: 'idb' });
    expect(tDouble).toContain('perangkat + cloud');
    expect(tCloud).toContain('R2');
    expect(tServer).toContain('gudang');
    expect(new Set([tDouble, tCloud, tServer, tUp]).size).toBe(4);
  });
});

describe('R103 — mergeRemote: lokasi blob (mediaDest) ikut feed', () => {
  const ch = (photo: Record<string, unknown>, version = 3): RemoteChange =>
    ({ id: 'f1', seq: 9, deleted: false, photo: { childName: 'Anak', className: '6B', activityName: 'K', note: '', capturedAt: 1, savedAt: 1, mime: 'image/jpeg', size: 100, version, deviceId: 'd', deviceLabel: 'HP', kind: 'photo', filename: 'x.jpg', ...photo } as RemoteChange['photo'] });

  it('foto BARU dari perangkat lain: mediaDest ikut tersimpan', () => {
    const r = mergeRemote(undefined, ch({ mediaDest: 'emerg' }), 'a1', 5);
    expect(r.type).toBe('put');
    if (r.type === 'put') expect(r.rec.mediaDest).toBe('emerg');
  });
  it('pembaruan: mediaDest baru menimpa; feed LAMA tanpa mediaDest mempertahankan nilai lama', () => {
    const existing: PhotoRec = { ...base, version: 2, mediaDest: 'vps' };
    const a = mergeRemote(existing, ch({ mediaDest: 'emerg' }), 'a1', 5);
    if (a.type === 'put') expect(a.rec.mediaDest).toBe('emerg');
    // feed pra-R103 (tanpa kolom) — jangan hapus mediaDest yang sudah ada
    const tanpa = ch({});
    const b = mergeRemote({ ...base, version: 2, mediaDest: 'emerg' }, tanpa, 'a1', 5);
    if (b.type === 'put') expect(b.rec.mediaDest).toBe('emerg');
  });
  it('rekaman unggahan-berjalan tidak pernah disentuh feed masuk', () => {
    const r = mergeRemote({ ...base, state: 'uploading', version: 1 }, ch({ mediaDest: 'vps' }), 'a1', 5);
    expect(r.type).toBe('skip');
  });
});

describe('R103 — versi aplikasi', () => {
  it('naik 2.96 → 2.97 (nav pill + ikon status + kartu rapi)', () => {
    expect(APP_VERSION).toBe('2.97');
  });
});
R103EOF
echo "   [OK] tests/r103-uinav.test.ts"
cat > tests/r98-lapangan.test.ts <<'R103EOF'
// R98: uji lapangan — Quick Look cincin 1→2,5 dtk, Simpan Paralel,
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

it('R98 — versi aplikasi (R103: kini 2.97 — nav pill + ikon status simpan)', () => { expect(APP_VERSION).toBe('2.97'); });
R103EOF
echo "   [OK] tests/r98-lapangan.test.ts"

echo "== 2. tsc (pintu cepat — sama dengan build) =="
npx tsc --noEmit -p tsconfig.json || DIE "tsc app merah"
npx tsc --noEmit -p worker/tsconfig.json || DIE "tsc worker merah"
echo "   [OK] tsc bersih"

echo "== 3. vitest seluruh suite (sekitar 1-3 menit) =="
npx vitest run > .r103-uji.log 2>&1
UJI=$?
tail -5 .r103-uji.log
[ $UJI -eq 0 ] || DIE "uji merah — lihat .r103-uji.log"
echo "   [OK] uji hijau"

echo "== 4. migrasi D1 0024 (reparasi) + 0025 (photos.media_dest) SEBELUM deploy =="
echo y | npx wrangler d1 migrations apply sekolah-lens-v2 --remote || DIE "migrasi D1 gagal"
echo "   [OK] migrasi diterapkan"

echo "== 5. build + deploy =="
npm run deploy || DIE "deploy gagal"
echo "   [OK] deploy selesai — versi 2.97 + nav pill R103 aktif"

echo "== 6. push snapshot bersih ke GitHub =="
echo "    (jawab 'y' saat konfirmasi scan rahasia)"
chmod +x up-gh.sh 2>/dev/null || true
bash up-gh.sh || { echo "   [STOP] push GitHub gagal — deploy TETAP AKTIF; ulangi nanti cukup: bash up-gh.sh"; exit 1; }

echo ""
echo "[SELESAI] R103 terpasang — permintaan UI aktif:"
echo "  - Ikon status simpan ala WhatsApp (✓✓ / awan R2 / server / panah unggah)"
echo "  - Kartu Pengaturan (Kompresi video / Simpan paralel / Keyboard) rapi"
echo "  - Mode pilih galeri: strip ikon + label teks, bisa digeser"
echo "  - Offline: ikon kuning pulsing di samping tombol PRO"
echo "  - Pil navigasi 5 tombol melayang (Galeri · Project · Kamera · Pengaturan · WorkSpace), default view Galeri"
echo "Sisa kerja manual: rm -f .r103-uji.log  (opsional, hanya merapikan)"
echo ""
echo "CATATAN R103.1 (migrasi smart): 0022 jalur-lama membuat ulang tabel SMART —"
echo "  konfigurasi integrasi (Base URL / Token / Secret / Sekolah / Semester) di"
echo "  Admin -> Smart perlu diisi ULANG sekali, lalu cukup 'Tarik Data'."
echo "  Data foto, akun, & Daftar Anak TIDAK tersentuh (children utuh)."
