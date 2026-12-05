import { describe, expect, it } from 'vitest';
import { mergeRemote, type RemoteChange } from '../src/lib/merge';
import type { PhotoRec } from '../src/lib/types';

const photo = (v = 1, over = {}) => ({ filename: 'a_001.jpg', childName: 'Ahmad', className: '6A', activityName: '', capturedAt: 1, savedAt: 2, mime: 'image/jpeg', size: 100, version: v, deviceId: 'dev-1', deviceLabel: 'HP A', kind: 'photo' as const, ...over });
const up = (v = 1, over = {}): RemoteChange => ({ id: 'p1', seq: 1, deleted: false, photo: photo(v, over) });
const del: RemoteChange = { id: 'p1', seq: 2, deleted: true };
const local = (over: Partial<PhotoRec> = {}): PhotoRec => ({
  id: 'p1', accountId: 'A', kind: 'photo', childName: 'Ahmad', className: '6A', activityName: '', capturedAt: 1, savedAt: 2, mime: 'image/jpeg', size: 100,
  filename: 'a_001.jpg', deviceId: 'dev-1', deviceLabel: 'HP A',
  state: 'synced', loc: 'opfs', attempts: 0, nextRetryAt: 0, version: 1, ...over,
});

describe('mergeRemote', () => {
  it('foto baru dari perangkat lain menjadi record cloud-only', () => {
    const r = mergeRemote(undefined, up(), 'A', 5);
    expect(r.type).toBe('put');
    if (r.type === 'put') { expect(r.rec.loc).toBe('none'); expect(r.rec.state).toBe('synced'); expect(r.rec.accountId).toBe('A'); }
  });
  it('identitas perangkat & jenis ikut dari server', () => {
    const r = mergeRemote(undefined, up(2, { deviceId: 'dev-9', deviceLabel: 'HP B' }), 'A', 5);
    expect(r.type === 'put' && r.rec.deviceId).toBe('dev-9');
    expect(r.type === 'put' && r.rec.deviceLabel).toBe('HP B');
  });
  it('perubahan nama dari perangkat lain menimpa synced versi lebih tinggi; file lokal tidak hilang', () => {
    const r = mergeRemote(local(), up(2, { childName: 'Budi', filename: 'b_001.jpg' }), 'A', 5);
    expect(r.type === 'put' && r.rec.childName).toBe('Budi');
    expect(r.type === 'put' && r.rec.loc).toBe('opfs');
  });
  it('versi sama atau lebih lama diabaikan (idempoten)', () => {
    expect(mergeRemote(local({ version: 2 }), up(2), 'A', 5).type).toBe('skip');
    expect(mergeRemote(local({ version: 3 }), up(2), 'A', 5).type).toBe('skip');
  });
  it('perubahan lokal yang belum terkirim tidak ditimpa', () => {
    expect(mergeRemote(local({ metaDirty: true }), up(5, { childName: 'X' }), 'A', 5).type).toBe('skip');
  });
  it('foto lokal yang belum selesai diunggah / draft tidak pernah disentuh', () => {
    for (const state of ['needs_review', 'ready_to_upload', 'uploading', 'upload_failed', 'quota_blocked'] as const) {
      expect(mergeRemote(local({ state }), up(9), 'A', 5).type).toBe('skip');
      expect(mergeRemote(local({ state }), del, 'A', 5).type).toBe('skip');
    }
  });
  it('penghapusan dari perangkat lain menghapus foto synced / delete_pending', () => {
    expect(mergeRemote(local(), del, 'A', 5).type).toBe('delete');
    expect(mergeRemote(local({ state: 'delete_pending' }), del, 'A', 5).type).toBe('delete');
    expect(mergeRemote(undefined, del, 'A', 5).type).toBe('skip');
  });
  it('record milik akun lain tidak disentuh', () => {
    expect(mergeRemote(local({ accountId: 'B' }), up(9), 'A', 5).type).toBe('skip');
    expect(mergeRemote(local({ accountId: 'B' }), del, 'A', 5).type).toBe('skip');
  });
  it('foto yang sedang dihapus lokal tidak dihidupkan lagi', () => {
    expect(mergeRemote(local({ state: 'delete_pending' }), up(9), 'A', 5).type).toBe('skip');
  });
});
