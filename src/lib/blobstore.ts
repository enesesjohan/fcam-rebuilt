import { getDb } from './db';

async function opfsDir(): Promise<FileSystemDirectoryHandle | null> {
  try {
    if (!navigator.storage?.getDirectory) return null;
    const root = await navigator.storage.getDirectory();
    return await root.getDirectoryHandle('photos', { create: true });
  } catch { return null; }
}

export class LocalStorageError extends Error {}

/** Menyimpan blob: OPFS dulu, fallback IndexedDB. Tulis diverifikasi (ukuran). */
export async function putBlob(id: string, blob: Blob): Promise<'opfs' | 'idb'> {
  const dir = await opfsDir();
  if (dir) {
    try {
      const fh = await dir.getFileHandle(id, { create: true });
      const w = await (fh as any).createWritable();
      await w.write(blob); await w.close();
      const f = await fh.getFile();
      if (f.size === blob.size) return 'opfs';
      await dir.removeEntry(id).catch(() => {});
    } catch { /* jatuh ke IndexedDB */ }
  }
  try {
    const db = await getDb();
    await db.put('blobs', blob, id);
    const back = await db.get('blobs', id);
    if (back && back.size === blob.size) return 'idb';
    throw new Error('verify');
  } catch (e: any) {
    if (e?.name === 'QuotaExceededError') throw new LocalStorageError('Penyimpanan perangkat penuh. Kosongkan ruang lalu coba lagi.');
    throw new LocalStorageError('Foto tidak dapat disimpan di penyimpanan browser.');
  }
}

export async function getBlob(id: string, loc: 'opfs' | 'idb' | 'none'): Promise<Blob | null> {
  if (loc === 'none') return null;
  try {
    if (loc === 'opfs') {
      const dir = await opfsDir();
      if (!dir) return null;
      return await (await dir.getFileHandle(id)).getFile();
    }
    return (await (await getDb()).get('blobs', id)) ?? null;
  } catch { return null; }
}

export async function deleteBlob(id: string, loc: 'opfs' | 'idb' | 'none', keepThumb = false) {
  try {
    if (loc === 'opfs') await (await opfsDir())?.removeEntry(id);
    else if (loc === 'idb') await (await getDb()).delete('blobs', id);
  } catch { /* sudah tidak ada */ }
  if (!keepThumb) { try { await (await getDb()).delete('thumbs', id); } catch { /* */ } }
}
