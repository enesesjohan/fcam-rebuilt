// R64: pembantu MURNI tab Media super admin (admin.html) — tanpa React/DOM,
// teruji unit di tests/superadmin.test.ts. URL builder dipakai komponen grid;
// parser sesi toleran bentuk lama (respons pra-R64 tanpa `super` = admin biasa).
export interface AdminPhoto {
  id: string; kind: string; filename: string; childName: string; className: string; activityName: string;
  note: string; extraNames: string[]; capturedAt: number; mime: string; size: number;
  folderId: string | null; starred: number; deviceId: string; deviceLabel: string;
}
export interface AdminFolder { id: string; name: string; parentId: string | null; createdAt: number }

/** Label ramah jenis media (photo/video/audio; nilai asing ditampilkan apa adanya). */
export function mediaKindLabel(kind: string): string {
  return kind === 'photo' ? 'Foto' : kind === 'video' ? 'Video' : kind === 'audio' ? 'Audio' : kind;
}

export function adminThumbUrl(wsId: string, photoId: string): string {
  return `/api/admin/workspaces/${wsId}/photos/${photoId}/thumb`;
}
export function adminContentUrl(wsId: string, photoId: string): string {
  return `/api/admin/workspaces/${wsId}/photos/${photoId}/content`;
}

/** Respons /api/admin/session (atau login) → { username, superAdmin }.
 *  Bentuk lama tanpa `super` (pra-R64) / respons rusak → admin biasa
 *  (aman-default: tab Media TIDAK muncul). */
export function parseSuperSession(r: unknown): { username: string; superAdmin: boolean } {
  const o = (typeof r === 'object' && r !== null ? r : {}) as { admin?: { username?: unknown; super?: unknown } };
  const a = (typeof o.admin === 'object' && o.admin !== null ? o.admin : {}) as { username?: unknown; super?: unknown };
  return { username: typeof a.username === 'string' ? a.username : '', superAdmin: a.super === 1 || a.super === true };
}

/** Ringkasan hasil salin lintas workspace untuk pesan sukses/peringatan. */
export function crossCopySummary(r: { created?: unknown; failed?: unknown }, dstName: string): string {
  const created = Array.isArray(r.created) ? r.created.length : 0;
  const failed = Array.isArray(r.failed) ? (r.failed as Array<{ message?: unknown }>) : [];
  const head = `${created} berkas tersalin ke "${dstName}".`;
  if (failed.length === 0) return head;
  const msgs = failed.slice(0, 3).map((f) => (typeof f.message === 'string' ? f.message : 'gagal')).join('; ');
  return `${head} ${failed.length} gagal: ${msgs}${failed.length > 3 ? '…' : ''}`;
}

/** Total byte item yang terpilih (label ukuran sebelum salin). */
export function selectedBytes(photos: AdminPhoto[], sel: Set<string>): number {
  return photos.reduce((s, p) => (sel.has(p.id) ? s + p.size : s), 0);
}

/** Label folder bertingkat "Kelas A / Trip 1" untuk pemilih tujuan.
 *  id kosong/null = akar galeri; id tak dikenal = 'Folder' (tak crash);
 *  siklus parent (data aneh) diputus pada kedalaman 20. */
export function folderPathLabel(folders: AdminFolder[], id: string | null): string {
  if (!id) return 'Akar galeri';
  const byId = new Map(folders.map((f) => [f.id, f]));
  const parts: string[] = [];
  let cur = byId.get(id);
  let guard = 0;
  while (cur && guard++ < 20) {
    parts.unshift(cur.name);
    cur = cur.parentId ? byId.get(cur.parentId) : undefined;
  }
  return parts.length ? parts.join(' / ') : 'Folder';
}
