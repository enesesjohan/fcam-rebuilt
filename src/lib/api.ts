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

// R109: Studio video — job render server (fase 2) & info node.
export type VeditJobStatus = 'queued' | 'claimed' | 'running' | 'done' | 'failed' | 'cancelled';
export interface VeditJobInfo {
  id: string; photoId: string;
  status: VeditJobStatus;
  resultPhotoId: string | null;
  error: string | null;
  createdAt: number; updatedAt: number;
}
export interface VeditNodeInfo {
  id: string; label: string;
  caps: string[];       // kemampuan (mis. ['ffmpeg','remotion']) — rute kemampuan fase 2
  online: boolean;      // heartbeat < TTL (3 menit)
  lastSeen: number;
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
  // R109: Studio video — antrean render server (fase 2) + daftar node.
  // Klien HP TIDAK pernah bicara langsung ke sekolah: job masuk antrean di
  // worker, node (ThinkPad/ThinkCentre/PC media) yang menarik dengan koneksi
  // keluar — sama seperti pola sinkronisasi unggahan.
  veditJob: (b: { photoId: string; timeline: unknown }) => call<{ job: VeditJobInfo }>('POST', '/api/vedit/jobs', b),
  veditJobs: () => call<{ jobs: VeditJobInfo[] }>('GET', '/api/vedit/jobs'),
  veditJobGet: (id: string) => call<{ job: VeditJobInfo }>('GET', `/api/vedit/jobs/${encodeURIComponent(id)}`),
  veditJobCancel: (id: string) => call<{ ok: true }>('POST', `/api/vedit/jobs/${encodeURIComponent(id)}/cancel`, {}),
  veditNodes: () => call<{ nodes: VeditNodeInfo[] }>('GET', '/api/vedit/nodes'),
};
