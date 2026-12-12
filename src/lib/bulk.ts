import { uniqueFilename } from '../../shared/filename';
import type { PhotoRec } from './types';

export interface BulkEdit {
  /** undefined = biarkan kelas masing-masing; '' = kosongkan kelas; '6B' = ubah semua. */
  className?: string;
  /** Nama project tujuan. '' = tanpa project. undefined = biarkan project masing-masing. */
  project?: string;
}
export interface BulkChange { id: string; className: string; activityName: string; filename: string; metaDirty: boolean }

/**
 * Merencanakan aksi massal atas daftar foto (fungsi murni — ada unit test).
 * - Foto 'uploading' / 'delete_pending' dilewati (sedang diproses mesin sinkron).
 * - Nama file dibuat ulang dan DIJAGA TETAP UNIK, termasuk antar-foto yang sedang diubah.
 * - Foto yang sudah sync ditandai metaDirty → dikirim sebagai PATCH oleh mesin sinkron.
 */
export function planBulkEdit(all: PhotoRec[], ids: Set<string>, edit: BulkEdit): { changes: BulkChange[]; skipped: string[] } {
  const used = new Set(all.filter((x) => !ids.has(x.id)).map((x) => x.filename.toLowerCase()).filter(Boolean));
  const changes: BulkChange[] = [];
  const skipped: string[] = [];
  for (const p of all) {
    if (!ids.has(p.id)) continue;
    if (p.state === 'uploading' || p.state === 'delete_pending') { skipped.push(p.id); continue; }
    const className = edit.className !== undefined ? edit.className : p.className;
    const activityName = edit.project !== undefined ? edit.project : p.activityName;
    const fileChild = p.childName || activityName || 'Dokumentasi';
    const filename = uniqueFilename(
      { capturedAt: p.capturedAt, offsetMin: new Date(p.capturedAt).getTimezoneOffset(), childName: fileChild, className, mime: p.mime },
      used,
    );
    used.add(filename.toLowerCase());
    changes.push({ id: p.id, className, activityName, filename, metaDirty: p.state === 'synced' ? true : !!p.metaDirty });
  }
  return { changes, skipped };
}
