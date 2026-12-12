// R22: folder galeri — pembantu sisi klien: cache daftar folder, jalur pohon,
// dan pemindahan foto terpilih ke folder (via API server; sinkron antar perangkat).
import { api } from './api';
import { getPhoto, putPhoto } from './db';
import type { FolderRec, PhotoRec } from './types';

const CACHE_KEY = 'r22.folders.';

/** Cache daftar folder per akun (supaya mode Folder tetap terpakai saat offline). */
export function readFolderCache(accountId: string): FolderRec[] | null {
  try {
    const raw = localStorage.getItem(CACHE_KEY + accountId);
    if (!raw) return null;
    const v: unknown = JSON.parse(raw);
    return Array.isArray(v) ? (v as FolderRec[]) : null;
  } catch { return null; }
}

export function writeFolderCache(accountId: string, folders: FolderRec[]): void {
  try { localStorage.setItem(CACHE_KEY + accountId, JSON.stringify(folders)); } catch { /* penyimpanan penuh — abaikan */ }
}

/** Ambil daftar folder terbaru dari server (melempar bila gagal — pemanggil menangani). */
export async function fetchFolders(): Promise<FolderRec[]> {
  const r = await api.listFolders();
  return r.folders;
}

/** Rantai folder dari akar sampai id (eksklusif akar). Aman terhadap data rusak: maks 16 lompatan + anti-siklus. */
export function folderPath(folders: FolderRec[], id: string): FolderRec[] {
  const byId = new Map(folders.map((f) => [f.id, f]));
  const out: FolderRec[] = [];
  const seen = new Set<string>();
  let cur = id;
  for (let hop = 0; cur && hop < 16 && !seen.has(cur); hop++) {
    seen.add(cur);
    const f: FolderRec | undefined = byId.get(cur);
    if (!f) break;
    out.unshift(f);
    cur = f.parentId;
  }
  return out;
}

/** Label jalur penuh: "Kelas 6A / Pramuka". Kosong bila tidak diketahui. */
export function folderLabel(folders: FolderRec[] | null | undefined, id?: string | null): string {
  if (!id || !folders) return '';
  return folderPath(folders, id).map((f) => f.name).join(' / ');
}

/** Anak langsung sebuah folder (parentId '' = anak akar). */
export function childFolders(folders: FolderRec[] | null, parentId: string): FolderRec[] {
  return (folders ?? []).filter((f) => f.parentId === parentId);
}

const MAX_MOVE = 500; // batas server per permintaan pindah

/** R59: catatan folder — batas & pembersih CERMIN validasi server
 *  (worker/src/folders.ts). Klien membersihkan dulu supaya permintaan
 *  nyaris selalu diterima; server tetap berlaku sebagai penegak akhir. */
export const MAX_FOLDER_NOTE = 280;

/** Rapih teks catatan folder: NFC, buang karakter kendali (baris baru tetap
 *  diizinkan), pangkas spasi ujung, dan batasi 280 karakter. */
export function sanitizeFolderNote(raw: string): string {
  return raw.normalize('NFC').replace(/[\u0000-\u0009\u000b-\u001f\u007f]/g, '').trim().slice(0, MAX_FOLDER_NOTE);
}

/**
 * Pindah foto terpilih ke folder. Hanya foto tersinkron (Cloud, tanpa edit lokal
 * tertunda) yang dikirim — sisanya dilewati dan dilaporkan. Foto lokal diperbarui
 * segera agar galeri ikut berubah; sinkronisasi akan menegaskan nilai sama dari server.
 */
export async function moveSelectedToFolder(photos: PhotoRec[], ids: Set<string>, folderId: string | null): Promise<{ moved: number; skipped: number }> {
  const list = photos.filter((p) => ids.has(p.id) && p.state === 'synced' && !p.metaDirty).slice(0, MAX_MOVE);
  const skipped = ids.size - list.length;
  let moved = 0;
  if (list.length) {
    const r = await api.movePhotos({ photoIds: list.map((p) => p.id), folderId });
    moved = r.moved;
  }
  for (const p of list) {
    try {
      const rec = await getPhoto(p.id);
      if (rec && rec.folderId !== folderId) await putPhoto({ ...rec, folderId });
    } catch { /* IDB gagal — biarkan sinkronisasi yang memperbarui */ }
  }
  return { moved, skipped };
}
