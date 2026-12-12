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
