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
