// R103: uji murni — nav pill 5 tombol + ikon status simpan (WhatsApp) + lokasi blob.
//  (1) syncBadge: matriks status → jenis ikon (✓✓ perangkat+cloud, awan R2,
//      server gudang-saja, panah unggah, antre, gagal, teks khusus);
//  (2) syncBadgeTitle: keterangan panjang (tooltip) satu bahasa;
//  (3) mergeRemote: mediaDest dari feed R103+ menular ke rekaman lokal
//      (foto baru dari perangkat lain + pembaruan foto lama; feed lama tanpa
//      mediaDest TIDAK menghapus nilai yang sudah ada);
//  (4) naik versi 2.96 → 2.97.
import { describe, expect, it } from 'vitest';
import { syncBadge, syncBadgeTitle } from '../src/lib/syncbadge';
import { mergeRemote, type RemoteChange } from '../src/lib/merge';
import { APP_VERSION } from '../src/lib/settings';
import type { PhotoRec } from '../src/lib/types';

const base = {
  id: 'f1', accountId: 'a1', kind: 'photo' as const, childName: 'Anak', className: '6B',
  activityName: 'Kegiatan', capturedAt: 1, savedAt: 1, mime: 'image/jpeg', size: 100,
  filename: 'x.jpg', deviceId: 'd', deviceLabel: 'HP', state: 'synced' as const,
  loc: 'idb' as const, attempts: 0, nextRetryAt: 0,
};

describe('R103 — syncBadge: ikon status simpan (ala WhatsApp)', () => {
  it('tersimpan di perangkat + cloud → ✓✓ dua centang (double)', () => {
    expect(syncBadge({ state: 'synced', loc: 'idb', mediaDest: 'vps' }).kind).toBe('double');
    expect(syncBadge({ state: 'synced', loc: 'opfs', mediaDest: 'vps' }).kind).toBe('double');
    expect(syncBadge({ state: 'synced', loc: 'idb', mediaDest: undefined }).kind).toBe('double');
  });
  it('blob di R2 darurat → awan outline (cloud), MENIMPA segalanya', () => {
    expect(syncBadge({ state: 'synced', loc: 'idb', mediaDest: 'emerg' }).kind).toBe('cloud');
    expect(syncBadge({ state: 'synced', loc: 'none', mediaDest: 'emerg' }).kind).toBe('cloud');
  });
  it('hanya di gudang lembaga, tidak di perangkat → ikon server', () => {
    expect(syncBadge({ state: 'synced', loc: 'none', mediaDest: 'vps' }).kind).toBe('server');
    expect(syncBadge({ state: 'synced', loc: 'none', mediaDest: undefined }).kind).toBe('server');
  });
  it('mengunggah → panah naik; antre → antrean; gagal → seru', () => {
    expect(syncBadge({ state: 'uploading', loc: 'idb' }).kind).toBe('up');
    expect(syncBadge({ state: 'ready_to_upload', loc: 'idb' }).kind).toBe('queue');
    expect(syncBadge({ state: 'upload_failed', loc: 'idb' }).kind).toBe('warn');
  });
  it('status ber-teks tetap ber-teks', () => {
    expect(syncBadge({ state: 'needs_review', loc: 'idb' })).toEqual({ kind: 'text', text: 'Perlu nama' });
    expect(syncBadge({ state: 'quota_blocked', loc: 'idb' })).toEqual({ kind: 'text', text: 'Kuota penuh' });
    expect(syncBadge({ state: 'delete_pending', loc: 'idb' })).toEqual({ kind: 'text', text: 'Menghapus' });
  });
  it('urutan prioritas benar: emerg > loc-none > double', () => {
    // emerg lebih dulu — blob belum di gudang, apa pun keadaan perangkat
    expect(syncBadge({ state: 'synced', loc: 'none', mediaDest: 'emerg' }).kind).toBe('cloud');
    expect(syncBadge({ state: 'synced', loc: 'none', mediaDest: 'vps' }).kind).toBe('server');
    expect(syncBadge({ state: 'synced', loc: 'idb', mediaDest: 'vps' }).kind).toBe('double');
  });
});

describe('R103 — syncBadgeTitle: keterangan tooltip', () => {
  it('empat lokasi/status inti punya keterangan berbeda & menyebut lokasinya', () => {
    const tDouble = syncBadgeTitle({ state: 'synced', loc: 'idb', mediaDest: 'vps' });
    const tCloud = syncBadgeTitle({ state: 'synced', loc: 'idb', mediaDest: 'emerg' });
    const tServer = syncBadgeTitle({ state: 'synced', loc: 'none', mediaDest: 'vps' });
    const tUp = syncBadgeTitle({ state: 'uploading', loc: 'idb' });
    expect(tDouble).toContain('perangkat + cloud');
    expect(tCloud).toContain('R2');
    expect(tServer).toContain('gudang');
    expect(new Set([tDouble, tCloud, tServer, tUp]).size).toBe(4);
  });
});

describe('R103 — mergeRemote: lokasi blob (mediaDest) ikut feed', () => {
  const ch = (photo: Record<string, unknown>, version = 3): RemoteChange =>
    ({ id: 'f1', seq: 9, deleted: false, photo: { childName: 'Anak', className: '6B', activityName: 'K', note: '', capturedAt: 1, savedAt: 1, mime: 'image/jpeg', size: 100, version, deviceId: 'd', deviceLabel: 'HP', kind: 'photo', filename: 'x.jpg', ...photo } as RemoteChange['photo'] });

  it('foto BARU dari perangkat lain: mediaDest ikut tersimpan', () => {
    const r = mergeRemote(undefined, ch({ mediaDest: 'emerg' }), 'a1', 5);
    expect(r.type).toBe('put');
    if (r.type === 'put') expect(r.rec.mediaDest).toBe('emerg');
  });
  it('pembaruan: mediaDest baru menimpa; feed LAMA tanpa mediaDest mempertahankan nilai lama', () => {
    const existing: PhotoRec = { ...base, version: 2, mediaDest: 'vps' };
    const a = mergeRemote(existing, ch({ mediaDest: 'emerg' }), 'a1', 5);
    if (a.type === 'put') expect(a.rec.mediaDest).toBe('emerg');
    // feed pra-R103 (tanpa kolom) — jangan hapus mediaDest yang sudah ada
    const tanpa = ch({});
    const b = mergeRemote({ ...base, version: 2, mediaDest: 'emerg' }, tanpa, 'a1', 5);
    if (b.type === 'put') expect(b.rec.mediaDest).toBe('emerg');
  });
  it('rekaman unggahan-berjalan tidak pernah disentuh feed masuk', () => {
    const r = mergeRemote({ ...base, state: 'uploading', version: 1 }, ch({ mediaDest: 'vps' }), 'a1', 5);
    expect(r.type).toBe('skip');
  });
});

describe('R103 — versi aplikasi', () => {
  it('naik 2.96 → 2.97 (nav pill + ikon status + kartu rapi) — R112: 3.05; R115: 3.06; R116: 3.07; R117: 3.08 — port OpenReel ke editor HP + unduh tanpa ZIP + ceklis kanan-atas; R118: 3.09 — galeri per tanggal + pil nav naik; R119: 3.10 — galeri anti-kedip saat gulir', () => {
    expect(APP_VERSION).toBe('3.14');
  });
});
