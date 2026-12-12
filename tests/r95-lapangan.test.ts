// R95: uji murni 3 fitur lapangan (semua tanpa DOM nyata):
//  (1) REM SINKRONISASI — normSpeed, applySpeedCap (bongkah & jeda Sedang/Lambat,
//      tidak pernah lebih cepat dari mode hemat-kamera R86), jeda antar-item,
//      SyncPausedError, setSyncSpeed + hook kick;
//  (2) GANTI WORKSPACE — daftar workspace per perangkat (localStorage stub):
//      rememberWs pindah ke depan & nama kosong tak menghapus nama lama,
//      addWsByCode idempoten, forgetWs, normWsCode;
//  (3) BAGIKAN KE APLIKASI — shareKey terurut leksikografis, decodeShareName
//      (sandi ulang nama + header rusak), readShareInbox tanpa caches => [].
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { applySpeedCap, getSyncSpeed, normSpeed, setSpeedKick, setSyncSpeed, SPEED_INFO, speedItemPauseMs, SyncPausedError } from '../src/lib/syncspeed';
import { uploadPlan, SLOW_CHUNK_BYTES, SLOW_BYTES_PER_SEC } from '../src/lib/sync';
import { addWsByCode, forgetWs, listSavedWs, normWsCode, rememberWs } from '../src/lib/workspaces';
import { decodeShareName, readShareInbox, SHARE_INBOX_MAX, shareKey } from '../src/lib/shareinbox';

describe('R95 rem sinkron — normSpeed', () => {
  it('nilai sah diterima; sampah apa pun jatuh ke penuh', () => {
    expect(normSpeed('penuh')).toBe('penuh');
    expect(normSpeed('sedang')).toBe('sedang');
    expect(normSpeed('lambat')).toBe('lambat');
    expect(normSpeed('berhenti')).toBe('berhenti');
    expect(normSpeed('full')).toBe('penuh');
    expect(normSpeed('')).toBe('penuh');
    expect(normSpeed(undefined)).toBe('penuh');
    expect(normSpeed(42)).toBe('penuh');
  });
});

describe('R95 rem sinkron — applySpeedCap', () => {
  it('penuh/berhenti: rencana dasar lolos apa adanya', () => {
    const base = uploadPlan(90_000_000, 'video', false); // R81: berkelah 8 MB
    expect(applySpeedCap(base, 90_000_000, 'penuh')).toBe(base);
    expect(applySpeedCap(base, 90_000_000, 'berhenti')).toBe(base);
  });
  it('sedang: berkas besar dipaksa bongkah 384 KB @ 4000 ms', () => {
    const r = applySpeedCap(uploadPlan(5_000_000, 'photo', false), 5_000_000, 'sedang');
    expect(r.chunked).toBe(true);
    expect(r.chunkSize).toBe(384_000);
    expect(r.minMsPerChunk).toBe(4000);
  });
  it('lambat: bongkah 128 KB @ ±5333 ms (24 KB/s)', () => {
    const r = applySpeedCap(uploadPlan(5_000_000, 'photo', false), 5_000_000, 'lambat');
    expect(r.chunked).toBe(true);
    expect(r.chunkSize).toBe(128_000);
    expect(r.minMsPerChunk).toBe(Math.round((128_000 / 24_000) * 1000));
  });
  it('berkas kecil (<= bongkah) tetap satu permintaan — diatur jeda antar-item', () => {
    expect(applySpeedCap(uploadPlan(200_000, 'photo', false), 200_000, 'sedang').chunked).toBe(false);
    expect(applySpeedCap(uploadPlan(100_000, 'photo', false), 100_000, 'lambat').chunked).toBe(false);
  });
  it('rem SELALU lebih ketat dari mode hemat-kamera R86 (bongkah lebih kecil / jeda lebih besar)', () => {
    const cam = uploadPlan(5_000_000, 'photo', true); // R86: 512 KB @ 200 KB/s
    expect(cam.chunked).toBe(true);
    expect(cam.chunkSize).toBe(SLOW_CHUNK_BYTES);
    for (const sp of ['sedang', 'lambat'] as const) {
      const r = applySpeedCap(cam, 5_000_000, sp);
      expect(r.chunkSize).toBeLessThan(cam.chunkSize);
      expect(r.chunkSize / ((r.minMsPerChunk || 1) / 1000)).toBeLessThanOrEqual(SLOW_BYTES_PER_SEC + 1);
    }
  });
  it('video berkelah R81 (8 MB, tanpa jeda) diperketat oleh Sedang/Lambat', () => {
    const base = uploadPlan(90_000_000, 'video', false);
    expect(base.chunked).toBe(true);
    expect(base.minMsPerChunk).toBe(0);
    expect(applySpeedCap(base, 90_000_000, 'sedang').minMsPerChunk).toBe(4000);
  });
});

describe('R95 rem sinkron — jeda antar-item & keadaan', () => {
  it('penuh & berhenti tanpa jeda; sedang 1,5 dtk; lambat 8 dtk', () => {
    expect(speedItemPauseMs('penuh')).toBe(0);
    expect(speedItemPauseMs('berhenti')).toBe(0);
    expect(speedItemPauseMs('sedang')).toBe(1500);
    expect(speedItemPauseMs('lambat')).toBe(8000);
  });
  it('SPEED_INFO lengkap 4 kedudukan + label ramah staf', () => {
    expect(Object.keys(SPEED_INFO)).toEqual(['penuh', 'sedang', 'lambat', 'berhenti']);
    expect(SPEED_INFO.sedang.label).toBe('Sedang');
    expect(SPEED_INFO.berhenti.label).toBe('Berhenti');
  });
  it('SyncPausedError adalah Error (bisa ditangkap bersama alur catch umum)', () => {
    const e = new SyncPausedError();
    expect(e).toBeInstanceOf(Error);
    expect(e.name).toBe('SyncPausedError');
  });
  it('setSyncSpeed: nilai tak sah ditolak, hook kick dipanggil saat berubah', () => {
    const fn = vi.fn();
    setSpeedKick(fn);
    try {
      setSyncSpeed('gibberish');
      expect(getSyncSpeed()).toBe('penuh');
      expect(fn).not.toHaveBeenCalled();
      setSyncSpeed('berhenti');
      expect(getSyncSpeed()).toBe('berhenti');
      expect(fn).toHaveBeenCalledTimes(1);
      setSyncSpeed('berhenti'); // tak berubah -> tak menendang lagi
      expect(fn).toHaveBeenCalledTimes(1);
      setSyncSpeed('penuh');
      expect(getSyncSpeed()).toBe('penuh');
      expect(fn).toHaveBeenCalledTimes(2);
    } finally {
      setSpeedKick(null);
    }
  });
});

describe('R95 ganti workspace — daftar per perangkat', () => {
  const mem: Record<string, string> = {};
  const stub = {
    getItem: (k: string) => (k in mem ? mem[k] : null),
    setItem: (k: string, v: string) => { mem[k] = String(v); },
    removeItem: (k: string) => { delete mem[k]; },
    clear: () => { for (const k of Object.keys(mem)) delete mem[k]; },
  };
  beforeEach(() => { for (const k of Object.keys(mem)) delete mem[k]; vi.stubGlobal('localStorage', stub); });
  afterEach(() => { vi.unstubAllGlobals(); });

  it('normWsCode: huruf besar, buang selain alfanumerik, maks 16', () => {
    expect(normWsCode('abcd1234')).toBe('ABCD1234');
    expect(normWsCode(' abcd-1234 ')).toBe('ABCD1234');
    expect(normWsCode('ABCD123456789012345')).toBe('ABCD123456789012');
    expect(normWsCode('')).toBe('');
    expect(normWsCode(null)).toBe('');
    expect(normWsCode(123)).toBe('');
  });
  it('rememberWs: menambah, paling baru di depan, nama kosong tak menghapus nama lama', () => {
    rememberWs('ABCD1111', 'TKIT');
    rememberWs('ABCD2222', 'SDIT');
    let l = rememberWs('ABCD1111', ''); // login ulang pertama (nama belum diketahui)
    expect(l[0].code).toBe('ABCD1111');
    expect(l[0].name).toBe('TKIT'); // nama lama dipertahankan
    expect(l.map((w) => w.code)).toEqual(['ABCD1111', 'ABCD2222']);
    l = rememberWs('ABCD2222', 'Pondok Modern');
    expect(l[0].name).toBe('Pondok Modern');
  });
  it('addWsByCode idempoten; forgetWs menghapus; daftar mentah tak merusak', () => {
    addWsByCode('abcd3333');
    addWsByCode('ABCD3333'); // dobel
    expect(listSavedWs().length).toBe(1);
    expect(listSavedWs()[0].name).toBe(''); // nama terisi setelah pindah/login pertama
    rememberWs('ABCD3333', 'Pondok');
    expect(listSavedWs()[0].name).toBe('Pondok');
    expect(forgetWs('abcd3333').length).toBe(0);
  });
});

describe('R95 bagikan ke aplikasi — kotak masuk SW', () => {
  it('shareKey terurut leksikografis (share-000 < share-001 < ... < share-030)', () => {
    const keys = [shareKey(2), shareKey(10), shareKey(0), shareKey(30)].sort();
    expect(keys).toEqual(['share-000', 'share-002', 'share-010', 'share-030']);
    expect(shareKey(-5)).toBe('share-000'); // pengaman
    expect(shareKey(9999)).toBe('share-999');
  });
  it('decodeShareName: sandi ulang nama berisi spasi/kurung; persen rusak jatuh ke teks mentah', () => {
    expect(decodeShareName(encodeURIComponent('Foto Anak (1).jpg'))).toBe('Foto Anak (1).jpg');
    expect(decodeShareName('IMG_1234.HEIC')).toBe('IMG_1234.HEIC');
    expect(decodeShareName('100%buruk')).toBe('100%buruk'); // decodeURIComponent gagal → mentah
    expect(decodeShareName(null)).toBe('');
    expect(decodeShareName('')).toBe('');
  });
  it('SHARE_INBOX_MAX = 30 (batas aman cache)', () => {
    expect(SHARE_INBOX_MAX).toBe(30);
  });
  it('readShareInbox tanpa Cache API (lingkungan uji) → daftar kosong, bukan error', async () => {
    await expect(readShareInbox()).resolves.toEqual([]);
  });
});
