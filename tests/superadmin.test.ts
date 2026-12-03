// R64: uji super admin lintas workspace — logika murni worker
// (worker/src/supercopy.ts) + pembantu klien (src/lib/superadmin.ts).
import { describe, expect, it } from 'vitest';
import {
  MAX_CROSS_COPY, MAX_CROSS_TOTAL_BYTES, buildCopiedRow, crossCopyTotal, isSuper, parseCrossCopyBody,
  type CrossSrc,
} from '../worker/src/supercopy';
import {
  adminContentUrl, adminThumbUrl, crossCopySummary, folderPathLabel, mediaKindLabel, parseSuperSession, selectedBytes,
  type AdminFolder, type AdminPhoto,
} from '../src/lib/superadmin';

const UUID_A = '11111111-1111-4111-8111-111111111111';
const UUID_B = '22222222-2222-4222-8222-222222222222';
const UUID_F = '33333333-3333-4333-8333-333333333333';
const UUID_P1 = '44444444-4444-4444-8444-444444444441';
const UUID_P2 = '44444444-4444-4444-8444-444444444442';

function src(over: Partial<CrossSrc> = {}): CrossSrc {
  return {
    id: UUID_P1, kind: 'photo', filename: 'foto.jpg', child_name: 'Anak', class_name: 'Kelas A',
    activity_name: 'Trip', note: 'catatan', extra_names: '["B"]', captured_at: 1000, mime: 'image/jpeg',
    size_bytes: 123, sha256: 'abc', device_id: 'dev-1', device_label: 'HP Staf', r2_key: 'photos/x/y',
    ...over,
  };
}

describe('R64 supercopy — parseCrossCopyBody', () => {
  it('menolak body bukan objek', () => {
    for (const b of [null, undefined, 'x', 5]) {
      const r = parseCrossCopyBody(b);
      expect(r.ok).toBe(false);
      if (!r.ok) expect(r.code).toBe('invalid_body');
    }
  });
  it('menolak workspace sumber/tujuan bukan uuid', () => {
    expect(parseCrossCopyBody({ sourceWorkspaceId: 'bukan', targetWorkspaceId: UUID_B, photoIds: [UUID_P1] }).ok).toBe(false);
    const r2 = parseCrossCopyBody({ sourceWorkspaceId: UUID_A, targetWorkspaceId: 42, photoIds: [UUID_P1] });
    expect(r2.ok).toBe(false);
    if (!r2.ok) expect(r2.code).toBe('invalid_target');
  });
  it('menolak photoIds hilang / kosong / terlalu banyak / ada yang bukan uuid', () => {
    expect(parseCrossCopyBody({ sourceWorkspaceId: UUID_A, targetWorkspaceId: UUID_B }).ok).toBe(false);
    expect(parseCrossCopyBody({ sourceWorkspaceId: UUID_A, targetWorkspaceId: UUID_B, photoIds: [] }).ok).toBe(false);
    const banyak = parseCrossCopyBody({ sourceWorkspaceId: UUID_A, targetWorkspaceId: UUID_B, photoIds: Array(MAX_CROSS_COPY + 1).fill(UUID_P1) });
    expect(banyak.ok).toBe(false);
    if (!banyak.ok) expect(banyak.code).toBe('too_many');
    const asing = parseCrossCopyBody({ sourceWorkspaceId: UUID_A, targetWorkspaceId: UUID_B, photoIds: [UUID_P1, 'zzz'] });
    expect(asing.ok).toBe(false);
  });
  it('menolak folder tujuan bukan uuid; kosong/null/undefined = akar', () => {
    expect(parseCrossCopyBody({ sourceWorkspaceId: UUID_A, targetWorkspaceId: UUID_B, photoIds: [UUID_P1], targetFolderId: 'xxx' }).ok).toBe(false);
    for (const f of ['', null, undefined]) {
      const r = parseCrossCopyBody({ sourceWorkspaceId: UUID_A, targetWorkspaceId: UUID_B, photoIds: [UUID_P1], targetFolderId: f });
      expect(r.ok).toBe(true);
      if (r.ok) expect(r.req.targetFolderId).toBeNull();
    }
  });
  it('menerima bentuk sah lengkap + folder uuid; id ganda dirapatkan', () => {
    const r = parseCrossCopyBody({ sourceWorkspaceId: UUID_A, targetWorkspaceId: UUID_B, photoIds: [UUID_P1, UUID_P1, UUID_P2], targetFolderId: UUID_F });
    expect(r.ok).toBe(true);
    if (r.ok) {
      expect(r.req.sourceWorkspaceId).toBe(UUID_A);
      expect(r.req.targetWorkspaceId).toBe(UUID_B);
      expect(r.req.photoIds).toEqual([UUID_P1, UUID_P2]);
      expect(r.req.targetFolderId).toBe(UUID_F);
    }
  });
  it('mengizinkan sumber = tujuan (salin di dalam workspace oleh admin)', () => {
    const r = parseCrossCopyBody({ sourceWorkspaceId: UUID_A, targetWorkspaceId: UUID_A, photoIds: [UUID_P1] });
    expect(r.ok).toBe(true);
  });
});

describe('R64 supercopy — crossCopyTotal', () => {
  it('menjumlahkan ukuran semua item', () => {
    expect(crossCopyTotal([{ size_bytes: 100 }, { size_bytes: 23 }]).total).toBe(123);
    expect(crossCopyTotal([]).total).toBe(0);
  });
  it('tepat batas 250 MB tidak dianggap lewat; melewati = tooLarge', () => {
    expect(crossCopyTotal([{ size_bytes: MAX_CROSS_TOTAL_BYTES }]).tooLarge).toBe(false);
    expect(crossCopyTotal([{ size_bytes: MAX_CROSS_TOTAL_BYTES + 1 }]).tooLarge).toBe(true);
  });
});

describe('R64 supercopy — buildCopiedRow (scope EVERYTHING)', () => {
  const at = 999_999;
  const row = buildCopiedRow(src({ id: UUID_P1, r2_key: 'photos/A/old' }), { accountId: UUID_B, photoId: UUID_P2, r2Key: 'photos/B/new', folderId: UUID_F, at });
  it('seluruh metadata sumber ikut (kind, nama file, anak, kelas, project, catatan, extra, captured_at, mime, ukuran, sha256)', () => {
    expect(row.kind).toBe('photo');
    expect(row.filename).toBe('foto.jpg');
    expect(row.child_name).toBe('Anak');
    expect(row.class_name).toBe('Kelas A');
    expect(row.activity_name).toBe('Trip');
    expect(row.note).toBe('catatan');
    expect(row.extra_names).toBe('["B"]');
    expect(row.captured_at).toBe(1000);
    expect(row.mime).toBe('image/jpeg');
    expect(row.size_bytes).toBe(123);
    expect(row.sha256).toBe('abc');
  });
  it('perangkat diganti penanda admin (bukan perangkat staf sumber/tujuan)', () => {
    expect(row.device_id).toBe('');
    expect(row.device_label).toBe('Salinan admin');
  });
  it('identitas tujuan segar: account/id/r2_key/folder tujuan + saved_at/created_at = waktu salin + version 1', () => {
    expect(row.account_id).toBe(UUID_B);
    expect(row.id).toBe(UUID_P2);
    expect(row.r2_key).toBe('photos/B/new');
    expect(row.folder_id).toBe(UUID_F);
    expect(row.saved_at).toBe(at);
    expect(row.created_at).toBe(at);
    expect(row.updated_at).toBe(at);
    expect(row.version).toBe(1);
  });
  it('folder tujuan null dipertahankan (akar galeri)', () => {
    const r2 = buildCopiedRow(src(), { accountId: UUID_B, photoId: UUID_P2, r2Key: 'k', folderId: null, at: 1 });
    expect(r2.folder_id).toBeNull();
  });
});

describe('R64 supercopy — isSuper', () => {
  it('hanya super=1 / true yang lolos', () => {
    expect(isSuper({ super: 1 })).toBe(true);
    expect(isSuper({ super: true })).toBe(true);
    expect(isSuper({ super: 0 })).toBe(false);
    expect(isSuper({ super: null })).toBe(false);
    expect(isSuper({})).toBe(false);
    expect(isSuper(null)).toBe(false);
    expect(isSuper(undefined)).toBe(false);
  });
});

describe('R64 superadmin (klien) — label & URL', () => {
  it('mediaKindLabel ramah utk foto/video/audio; asing apa adanya', () => {
    expect(mediaKindLabel('photo')).toBe('Foto');
    expect(mediaKindLabel('video')).toBe('Video');
    expect(mediaKindLabel('audio')).toBe('Audio');
    expect(mediaKindLabel('lain')).toBe('lain');
  });
  it('URL thumbnail & konten menunjuk rute admin workspace yang tepat', () => {
    expect(adminThumbUrl(UUID_A, UUID_P1)).toBe(`/api/admin/workspaces/${UUID_A}/photos/${UUID_P1}/thumb`);
    expect(adminContentUrl(UUID_B, UUID_P2)).toBe(`/api/admin/workspaces/${UUID_B}/photos/${UUID_P2}/content`);
  });
});

describe('R64 superadmin (klien) — parseSuperSession', () => {
  it('mengenali super (1 maupun true)', () => {
    expect(parseSuperSession({ admin: { username: 'bos', super: 1 } })).toEqual({ username: 'bos', superAdmin: true });
    expect(parseSuperSession({ admin: { username: 'bos', super: true } }).superAdmin).toBe(true);
  });
  it('bentuk lama tanpa super (pra-R64) / super=0 → admin biasa (aman-default)', () => {
    expect(parseSuperSession({ admin: { username: 'bos' } }).superAdmin).toBe(false);
    expect(parseSuperSession({ admin: { username: 'bos', super: 0 } }).superAdmin).toBe(false);
  });
  it('respons rusak / null → kosong & bukan super', () => {
    expect(parseSuperSession(null)).toEqual({ username: '', superAdmin: false });
    expect(parseSuperSession({})).toEqual({ username: '', superAdmin: false });
    expect(parseSuperSession({ admin: 'aneh' }).username).toBe('');
  });
});

describe('R64 superadmin (klien) — ringkasan & pilihan', () => {
  it('crossCopySummary: semua sukses', () => {
    expect(crossCopySummary({ created: ['a', 'b'], failed: [] }, 'TK B')).toBe('2 berkas tersalin ke "TK B".');
  });
  it('crossCopySummary: sebagian gagal → pesan gabung (maks 3 + elipsis)', () => {
    const failed = [1, 2, 3, 4].map((i) => ({ id: 'x' + i, message: 'sebab ' + i }));
    expect(crossCopySummary({ created: ['a'], failed }, 'TK B')).toBe('1 berkas tersalin ke "TK B". 4 gagal: sebab 1; sebab 2; sebab 3…');
  });
  it('crossCopySummary: bentuk rusak tidak melempar', () => {
    expect(crossCopySummary({}, 'TK B')).toBe('0 berkas tersalin ke "TK B".');
    expect(crossCopySummary({ created: null, failed: 'x' }, 'TK B')).toBe('0 berkas tersalin ke "TK B".');
  });
  it('selectedBytes hanya menghitung item terpilih', () => {
    const ps: AdminPhoto[] = [
      { id: 'a', kind: 'photo', filename: 'a', childName: '', className: '', activityName: '', note: '', extraNames: [], capturedAt: 0, mime: '', size: 10, folderId: null, starred: 0, deviceId: '', deviceLabel: '' },
      { id: 'b', kind: 'video', filename: 'b', childName: '', className: '', activityName: '', note: '', extraNames: [], capturedAt: 0, mime: '', size: 32, folderId: null, starred: 0, deviceId: '', deviceLabel: '' },
    ];
    expect(selectedBytes(ps, new Set(['a']))).toBe(10);
    expect(selectedBytes(ps, new Set(['a', 'b']))).toBe(42);
    expect(selectedBytes(ps, new Set())).toBe(0);
  });
  it('folderPathLabel: akar, bertingkat, id asing, dan siklus parent diputus', () => {
    const fs: AdminFolder[] = [
      { id: 'f1', name: 'Kelas A', parentId: null, createdAt: 0 },
      { id: 'f2', name: 'Trip 1', parentId: 'f1', createdAt: 1 },
      { id: 'c1', name: 'C1', parentId: 'c2', createdAt: 2 },
      { id: 'c2', name: 'C2', parentId: 'c1', createdAt: 3 },
    ];
    expect(folderPathLabel(fs, null)).toBe('Akar galeri');
    expect(folderPathLabel(fs, 'f2')).toBe('Kelas A / Trip 1');
    expect(folderPathLabel(fs, 'tak-ada')).toBe('Folder');
    // Siklus parent (data aneh) DIPUTUS pada 20 level — tidak menggantung;
    // hasil = 20 segmen bergantian (guard bekerja).
    const cyc = folderPathLabel(fs, 'c1').split(' / ');
    expect(cyc).toHaveLength(20);
    expect(cyc[0]).toBe('C2');
    expect(cyc).toContain('C1');
    expect(cyc).toContain('C2');
  });
});
