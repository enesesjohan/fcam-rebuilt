// R34: bersih salinan lokal — hapus salinan lokal media TERSINKRON saja;
// thumbnail tetap. Ini aksi MENGHAPUS pertama di klien, karena itu
// gerbangnya ketat: state 'synced' dicek ULANG dari basis data sesaat
// sebelum hapus (bukan percaya salinan memori), media dengan metaDirty
// (metadata belum tersinkron) dilewati, dan thumbnail TIDAK disentuh
// supaya galeri tetap cepat. Media penuh tinggal ditarik lagi dari cloud
// (downloadFull) — alur lama yang sudah terbukti sejak R20.
import { deleteBlob, getBlob } from './blobstore';
import { getPhoto, listPhotos, putPhoto } from './db';
import type { PhotoRec } from './types';

/** Media yang aman dibersihkan salinan lokalnya: sudah tersinkron penuh di
 *  cloud, masih punya salinan lokal, dan metadata-nya tidak menunggu
 *  perubahan apa pun (metaDirty). */
export function localCleanCandidates(photos: PhotoRec[]): PhotoRec[] {
  return photos.filter((p) => p.state === 'synced' && p.loc !== 'none' && !p.metaDirty);
}

/** Perkiraan byte yang bisa dibebaskan (dari p.size record); hasil
 *  sebenarnya diukur ulang dari blob saat penghapusan berjalan. */
export function localCleanBytes(list: PhotoRec[]): number {
  let s = 0;
  for (const p of list) s += p.size || 0;
  return s;
}

/** Hapus SATU salinan lokal (tombol di panel Detail galeri).
 *  Mengembalikan byte yang benar-benar terbebaskan (0 = tak ada yang dihapus). */
export async function cleanLocalOne(p: PhotoRec): Promise<number> {
  const cur = await getPhoto(p.id);
  if (!cur || cur.state !== 'synced' || cur.loc === 'none' || cur.metaDirty) return 0;
  let freed = 0;
  try { const b = await getBlob(cur.id, cur.loc); if (b) freed = b.size; } catch { freed = 0; }
  await deleteBlob(cur.id, cur.loc, true); // true = thumbnail TETAP disimpan
  await putPhoto({ ...cur, loc: 'none' });
  return freed;
}

export interface LocalCleanProgress { done: number; total: number; freed: number }
export interface LocalCleanResult { cleaned: number; freed: number; skipped: number; stopped: boolean }

/** Bersihkan SEMUA salinan tersinkron (tombol Pengaturan -> Penyimpanan).
 *  Dapat dihentikan; kemajuan aman — yang sudah bersih tetap bersih.
 *  Setiap media dicek ulang dari basis data sebelum dihapus, jadi media
 *  yang statusnya berubah di tengah jalan otomatis dilewati. */
export async function cleanLocalBulk(
  accountId: string,
  onProgress?: (p: LocalCleanProgress) => void,
  shouldStop?: () => boolean,
): Promise<LocalCleanResult> {
  const targets = localCleanCandidates(await listPhotos(accountId));
  let cleaned = 0, freed = 0, skipped = 0, stopped = false;
  for (const t of targets) {
    if (shouldStop?.()) { stopped = true; break; }
    const cur = await getPhoto(t.id);
    if (!cur || cur.state !== 'synced' || cur.loc === 'none' || cur.metaDirty) { skipped++; }
    else {
      try {
        let sz = 0;
        try { const b = await getBlob(cur.id, cur.loc); if (b) sz = b.size; } catch { sz = 0; }
        await deleteBlob(cur.id, cur.loc, true); // thumbnail TETAP
        await putPhoto({ ...cur, loc: 'none' });
        cleaned++; freed += sz;
      } catch { skipped++; }
    }
    onProgress?.({ done: cleaned + skipped, total: targets.length, freed });
  }
  return { cleaned, freed, skipped, stopped };
}
