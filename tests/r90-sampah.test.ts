import { describe, expect, it } from 'vitest';
import { mergeRemote, type RemoteChange } from '../src/lib/merge';
import type { PhotoRec } from '../src/lib/types';

// R90: uji sampah (soft delete) — pola merge uji favorit R50 di merge.test.ts.
const photo = (v = 1, over = {}) => ({ filename: 'a_001.jpg', childName: 'Ahmad', className: '6A', activityName: '', capturedAt: 1, savedAt: 2, mime: 'image/jpeg', size: 100, version: v, deviceId: 'dev-1', deviceLabel: 'HP A', kind: 'photo' as const, ...over });
const up = (v = 1, over = {}): RemoteChange => ({ id: 'p1', seq: 1, deleted: false, photo: photo(v, over) });
const local = (over: Partial<PhotoRec> = {}): PhotoRec => ({
  id: 'p1', accountId: 'A', kind: 'photo', childName: 'Ahmad', className: '6A', activityName: '', capturedAt: 1, savedAt: 2, mime: 'image/jpeg', size: 100,
  filename: 'a_001.jpg', deviceId: 'dev-1', deviceLabel: 'HP A',
  state: 'synced', loc: 'opfs', attempts: 0, nextRetryAt: 0, version: 1, ...over,
});

describe('R90 sampah — mergeRemote archived', () => {
  it('foto baru dari perangkat lain membawa status sampah (default 0)', () => {
    const r = mergeRemote(undefined, up(1, { archived: 1 }), 'A', 5);
    expect(r.type === 'put' && r.rec.archived).toBe(1);
    const r0 = mergeRemote(undefined, up(1, { archived: 0 }), 'A', 5);
    expect(r0.type === 'put' && r0.rec.archived).toBe(0);
  });
  it('feed tanpa field archived (server pra-R90) tidak mengubah nilai lokal', () => {
    const r = mergeRemote(local({ archived: 1 }), up(2, { childName: 'Budi' }), 'A', 5);
    expect(r.type === 'put' && r.rec.archived).toBe(1);
  });
  it('perangkat lain memasukkan item ke sampah -> lokal ikut (disembunyikan galeri)', () => {
    const r = mergeRemote(local(), up(2, { archived: 1 }), 'A', 5);
    expect(r.type === 'put' && r.rec.archived).toBe(1);
  });
  it('perangkat lain memulihkan item -> lokal ikut kembali aktif', () => {
    const r = mergeRemote(local({ archived: 1 }), up(3, { archived: 0 }), 'A', 5);
    expect(r.type === 'put' && r.rec.archived).toBe(0);
  });
  it('item di sampah TIDAK dihapus dari IDB oleh feed (hanya ditandai)', () => {
    const r = mergeRemote(local({ archived: 1 }), up(2, { archived: 1, childName: 'Budi' }), 'A', 5);
    expect(r.type).toBe('put'); // bukan 'delete' — berkas & metadata tetap utuh
  });
  it('hapus permanen (deleted) tetap menghapus item walau di sampah', () => {
    const r = mergeRemote(local({ archived: 1, state: 'synced' }), { id: 'p1', seq: 9, deleted: true }, 'A', 5);
    expect(r.type).toBe('delete');
  });
});
