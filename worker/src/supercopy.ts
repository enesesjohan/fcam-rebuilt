// R64: Super admin lintas workspace — logika MURNI (bebas siklus import, teruji
// unit di tests/superadmin.test.ts; pola worker/src/gate.ts R63). Berkas ini
// TIDAK mengimpor modul runtime worker mana pun sehingga bisa dimuat polos.
//
// Dipakai oleh adminmedia.ts (rute) dan admin.ts (requireSuper):
//  - parseCrossCopyBody : validasi bentuk permintaan salin lintas workspace
//  - crossCopyTotal     : total byte batch + deteksi lewat batas
//  - buildCopiedRow     : baris photos BARU di workspace tujuan (scope
//                         EVERYTHING — seluruh metadata sumber ikut; perangkat
//                         diganti penanda admin; version mulai 1)
//  - isSuper            : bendera SATU akun super admin (admins.super, D1 0019)
import { isUuid } from '../../shared/validation';

export const MAX_CROSS_COPY = 10; // item per permintaan — sama dengan salin staf (photocopy.ts)
export const MAX_CROSS_TOTAL_BYTES = 250_000_000; // total per permintaan — sama dengan salin staf

export interface CrossSrc {
  id: string; kind: string; filename: string; child_name: string; class_name: string;
  activity_name: string; note: string; extra_names: string; captured_at: number; mime: string; size_bytes: number;
  sha256: string | null; device_id: string; device_label: string; r2_key: string;
}

export interface CrossCopyReq {
  sourceWorkspaceId: string; targetWorkspaceId: string; photoIds: string[]; targetFolderId: string | null;
}

export type ParseCrossResult =
  | { ok: true; req: CrossCopyReq }
  | { ok: false; code: string; message: string };

/** Validasi bentuk permintaan salin lintas workspace. Sumber = tujuan
 *  DIIZINKAN (salin di dalam workspace oleh admin — hasil identik salin staf).
 *  ID ganda otomatis dirapatkan; folder tujuan kosong/null = akar galeri. */
export function parseCrossCopyBody(b: unknown): ParseCrossResult {
  if (typeof b !== 'object' || b === null) return { ok: false, code: 'invalid_body', message: 'Permintaan tidak valid.' };
  const o = b as Record<string, unknown>;
  const src = typeof o.sourceWorkspaceId === 'string' ? o.sourceWorkspaceId : '';
  const dst = typeof o.targetWorkspaceId === 'string' ? o.targetWorkspaceId : '';
  if (!isUuid(src)) return { ok: false, code: 'invalid_source', message: 'Workspace sumber tidak valid.' };
  if (!isUuid(dst)) return { ok: false, code: 'invalid_target', message: 'Workspace tujuan tidak valid.' };
  if (!Array.isArray(o.photoIds) || o.photoIds.length === 0)
    return { ok: false, code: 'invalid_photos', message: 'Pilih foto yang ingin disalin.' };
  if (o.photoIds.length > MAX_CROSS_COPY)
    return { ok: false, code: 'too_many', message: 'Maksimal ' + MAX_CROSS_COPY + ' berkas per salinan.' };
  if (o.photoIds.some((x) => !isUuid(x)))
    return { ok: false, code: 'invalid_photos', message: 'Ada ID foto yang tidak valid.' };
  let targetFolderId: string | null = null;
  if (o.targetFolderId != null && o.targetFolderId !== '') {
    if (typeof o.targetFolderId !== 'string' || !isUuid(o.targetFolderId))
      return { ok: false, code: 'invalid_folder', message: 'Folder tujuan tidak valid.' };
    targetFolderId = o.targetFolderId;
  }
  return {
    ok: true,
    req: {
      sourceWorkspaceId: src,
      targetWorkspaceId: dst,
      photoIds: Array.from(new Set(o.photoIds as string[])),
      targetFolderId,
    },
  };
}

/** Total byte batch + deteksi lewat batas (batas = LEWAT, bukan menyentuh). */
export function crossCopyTotal(srcs: Array<{ size_bytes: number }>): { total: number; tooLarge: boolean } {
  const total = srcs.reduce((s, r) => s + (r.size_bytes || 0), 0);
  return { total, tooLarge: total > MAX_CROSS_TOTAL_BYTES };
}

export interface CopiedRow {
  account_id: string; id: string; kind: string; filename: string; child_name: string; class_name: string;
  activity_name: string; note: string; extra_names: string; captured_at: number; saved_at: number; mime: string;
  size_bytes: number; sha256: string | null; device_id: string; device_label: string; r2_key: string;
  created_at: number; updated_at: number; version: number; folder_id: string | null;
}

/** Baris photos BARU di workspace tujuan — scope EVERYTHING: seluruh metadata
 *  sumber ikut (jenis, nama file, anak, kelas, project, catatan, nama bersama,
 *  waktu ambil, mime, ukuran, sha256). Perangkat diganti penanda admin supaya
 *  jelas BUKAN jepretan perangkat staf tujuan; saved_at = waktu salin;
 *  version mulai dari 1 (berkas baru, belum pernah disunting). */
export function buildCopiedRow(
  src: CrossSrc,
  dst: { accountId: string; photoId: string; r2Key: string; folderId: string | null; at: number },
): CopiedRow {
  return {
    account_id: dst.accountId,
    id: dst.photoId,
    kind: src.kind,
    filename: src.filename,
    child_name: src.child_name,
    class_name: src.class_name,
    activity_name: src.activity_name,
    note: src.note,
    extra_names: src.extra_names,
    captured_at: src.captured_at,
    saved_at: dst.at,
    mime: src.mime,
    size_bytes: src.size_bytes,
    sha256: src.sha256,
    device_id: '',
    device_label: 'Salinan admin',
    r2_key: dst.r2Key,
    created_at: dst.at,
    updated_at: dst.at,
    version: 1,
    folder_id: dst.folderId,
  };
}

/** Admin hanya boleh membuka media lintas workspace bila bendera super aktif
 *  (kolom admins.super — D1 0019; dipromosikan via scripts/make-super-admin.mjs). */
export function isSuper(a: { super?: number | boolean | null } | null | undefined): boolean {
  return !!a && (a.super === 1 || a.super === true);
}
