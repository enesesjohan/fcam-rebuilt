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
