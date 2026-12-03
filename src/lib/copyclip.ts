// R23: salin/tempel fisik — potong permintaan (server maksimal 10 item sekali
// salin) dan pantau hasil per potongan, supaya kegagalan di tengah jalan
// (jaringan / kuota) tidak mengulang potongan yang sudah berhasil.
import { api } from './api';
import type { PhotoRec } from './types';

export const MAX_COPY_CHUNK = 10; // HARUS sama dengan batas server (worker photocopy.ts)

/** Bagi daftar ID menjadi potongan maksimal size item. */
export function chunkIds(ids: string[], size = MAX_COPY_CHUNK): string[][] {
  const out: string[][] = [];
  for (let i = 0; i < ids.length; i += size) out.push(ids.slice(i, i + size));
  return out;
}

export interface CopyOutcome {
  copied: number;      // item yang berhasil dibuat server (berkas baru)
  skipped: number;     // dilewati klien: belum tersinkron / sedang diedit / duplikat
  failed: number;      // ditolak server per-item (mis. berkas sumber hilang)
  remaining: string[]; // ID yang belum sempat diproses — bisa ditempel ulang
  error?: string;      // pesan bila terhenti di tengah (jaringan / kuota)
}

/**
 * Salin foto terpilih ke folder tujuan sebagai berkas BARU (fisik, memakai
 * kuota). Hanya foto tersinkron yang dikirim; sisanya dihitung sebagai skipped.
 * Bila satu potongan gagal, potongan berikutnya tidak dijalankan dan sisa ID
 * dikembalikan lewat remaining supaya pengguna cukup menempel ulang sisanya.
 */
export async function copyPhotosToFolder(photos: PhotoRec[], ids: string[], folderId: string | null): Promise<CopyOutcome> {
  const synced = new Set(photos.filter((p) => p.state === 'synced' && !p.metaDirty).map((p) => p.id));
  const seen = new Set<string>();
  const list: string[] = [];
  for (const id of ids) {
    if (seen.has(id) || !synced.has(id)) continue;
    seen.add(id);
    list.push(id);
  }
  const out: CopyOutcome = { copied: 0, skipped: ids.length - list.length, failed: 0, remaining: [] };
  const chunks = chunkIds(list);
  for (let i = 0; i < chunks.length; i++) {
    try {
      const r = await api.copyPhotos({ photoIds: chunks[i], folderId });
      out.copied += r.created.length;
      out.failed += r.failed.length;
    } catch (e: any) {
      out.remaining = chunks.slice(i).flat();
      out.error = e?.message ?? 'Gagal menyalin.';
      break;
    }
  }
  return out;
}
