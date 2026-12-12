// R76: uji kamera full native — logika MURNI (tanpa perangkat):
//   (1) gerbang plugin: browser/PWA = null; Capacitor palsu = null;
//       Capacitor dengan registerPlugin = proxy aktif (memo di-reset antar uji);
//   (2) matematika bongkah readChunk (chunkPlan) + dekode base64 (b64ToBytes);
//   (3) nativeReadFile end-to-end dengan plugin PALSU (berkas 2,5 MB → Blob
//       video/mp4 + progres sampai 100) dan jalur tolakan path asing;
//   (4) konversi EV native (indeks+step CameraX) ↔ satuan stop web;
//   (5) nativeVideoQuality — satu sumber kebenaran dgn videoStartSize R75.
import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import {
  b64ToBytes, chunkPlan, evRangeFromIndices, evToIndex, nativeCamOk, nativeCamPlugin,
  nativeReadFile, NATIVE_CHUNK, __resetNativeCamForTests,
} from '../src/lib/nativecam';
import { videoStartSize, nativeVideoQuality } from '../src/camera/useCamera';

beforeEach(() => { __resetNativeCamForTests(); });
afterEach(() => { delete (globalThis as { Capacitor?: unknown }).Capacitor; __resetNativeCamForTests(); });

describe('R76 gerbang plugin NativeCam', () => {
  it('browser/PWA (tanpa Capacitor global): plugin null, nativeCamOk false', () => {
    expect(nativeCamPlugin()).toBeNull();
    expect(nativeCamOk()).toBe(false);
  });

  it('Capacitor palsu (tanpa registerPlugin & tanpa Plugins): null', () => {
    (globalThis as { Capacitor?: unknown }).Capacitor = { isNativePlatform: () => true, hello: 1 };
    __resetNativeCamForTests();
    expect(nativeCamPlugin()).toBeNull();
  });

  it('isNativePlatform false (bukan APK): null walau registerPlugin ada', () => {
    (globalThis as { Capacitor?: unknown }).Capacitor = { isNativePlatform: () => false, registerPlugin: () => ({}) };
    __resetNativeCamForTests();
    expect(nativeCamPlugin()).toBeNull();
  });

  it('APK dengan registerPlugin: proxy aktif (dan di-memo utk sesi)', () => {
    const proxy = { open: async () => ({}) };
    (globalThis as { Capacitor?: unknown }).Capacitor = {
      isNativePlatform: () => true,
      registerPlugin: (name: string) => (name === 'NativeCam' ? proxy : {}),
    };
    __resetNativeCamForTests();
    expect(nativeCamPlugin()).toBe(proxy);
    expect(nativeCamOk()).toBe(true);
    expect(nativeCamPlugin()).toBe(proxy); // memo stabil
  });

  it('fallback warisan Capacitor.Plugins dipakai bila registerPlugin absen', () => {
    const proxy = { close: async () => {} };
    (globalThis as { Capacitor?: unknown }).Capacitor = {
      isNativePlatform: () => true,
      Plugins: { NativeCam: proxy },
    };
    __resetNativeCamForTests();
    expect(nativeCamPlugin()).toBe(proxy);
  });
});

describe('R76 matematika bongkah readChunk', () => {
  it('chunkPlan: total kosong/negatif = tanpa bongkah', () => {
    expect(chunkPlan(0)).toEqual([]);
    expect(chunkPlan(-5)).toEqual([]);
    expect(chunkPlan(Number.NaN)).toEqual([]);
  });

  it('chunkPlan: 2,5 MB dgn bongkah 1 MB = [1MB, 1MB, 0,5MB]', () => {
    const mb = 1024 * 1024;
    expect(chunkPlan(2.5 * mb, mb)).toEqual([[0, mb], [mb, mb], [2 * mb, 0.5 * mb]]);
  });

  it('chunkPlan: total < bongkah = satu bongkah penuh-total', () => {
    expect(chunkPlan(123, NATIVE_CHUNK)).toEqual([[0, 123]]);
  });

  it('b64ToBytes: identitas pulang-pergi dgn btoa (potongan kecil)', () => {
    const bytes = new Uint8Array([0, 1, 2, 250, 251, 252, 255]);
    const u8 = b64ToBytes(btoa(String.fromCharCode(...bytes)));
    expect(Array.from(u8)).toEqual(Array.from(bytes));
  });

  it('b64ToBytes: string kosong = 0 byte', () => {
    expect(b64ToBytes('').length).toBe(0);
  });
});

describe('R76 nativeReadFile (plugin palsu)', () => {
  /** Pasang plugin palsu dengan "berkas" sebesar N byte; catat panggilan. */
  function pasang(total: number, tolak = false) {
    const data = new Uint8Array(total);
    for (let i = 0; i < total; i++) data[i] = i % 251;
    // base64 per potongan kecil (spread 1 juta argumen = stack overflow)
    const bytesToB64 = (u8: Uint8Array): string => {
      let s = '';
      for (let i = 0; i < u8.length; i += 0x8000) s += String.fromCharCode(...u8.subarray(i, i + 0x8000));
      return btoa(s);
    };
    const calls: number[] = [];
    const fake = {
      readChunk: async (a: { path: string; offset: number; len: number }) => {
        if (tolak) throw Object.assign(new Error('Berkas tidak dikenal (hanya hasil kamera plugin ini).'), { code: 'forbidden' });
        calls.push(a.offset);
        const n = Math.min(a.len, total - a.offset);
        const b64 = n > 0 ? bytesToB64(data.subarray(a.offset, a.offset + n)) : '';
        return { b64, eof: a.offset + n >= total };
      },
    };
    (globalThis as { Capacitor?: unknown }).Capacitor = {
      isNativePlatform: () => true,
      registerPlugin: () => fake,
    };
    __resetNativeCamForTests();
    return { calls, data };
  }

  it('berkas 2,5 MB dirakit utuh jadi Blob video/mp4 + progres sampai 100', async () => {
    const total = Math.round(2.5 * 1024 * 1024);
    const { calls, data } = pasang(total);
    const progres: number[] = [];
    const blob = await nativeReadFile('/cache/ncam-x.mp4', 'video/mp4', total, (p) => progres.push(p));
    expect(calls.length).toBe(3); // 1 MiB + 1 MiB + sisa
    expect(blob.size).toBe(total);
    expect(blob.type).toBe('video/mp4');
    expect(progres[progres.length - 1]).toBe(100);
    // isi utuh (ujung awal & akhir)
    const u8 = new Uint8Array(await blob.slice(0, 8).arrayBuffer());
    expect(Array.from(u8)).toEqual(Array.from(data.subarray(0, 8)));
  });

  it('eof pada bongkah pertama (berkas kecil) = satu panggilan', async () => {
    const { calls } = pasang(1000);
    const blob = await nativeReadFile('/cache/ncam-y.jpg', 'image/jpeg', 1000);
    expect(calls.length).toBe(1);
    expect(blob.size).toBe(1000);
  });

  it('path asing ditolak native → nativeReadFile melempar (jujur)', async () => {
    pasang(10, true);
    await expect(nativeReadFile('/etc/passwd', 'image/jpeg')).rejects.toThrow(/tidak dikenal/);
  });

  it('tanpa plugin (browser): melempar — tak pernah diam', async () => {
    await expect(nativeReadFile('/x', 'image/jpeg')).rejects.toThrow(/tidak tersedia/);
  });
});

describe('R76 konversi EV native (indeks CameraX ↔ stop web)', () => {
  it('rentang step 1/6 dgn indeks -6..6 → ±1 stop, step 0,17 (2 desimal)', () => {
    expect(evRangeFromIndices(-6, 6, 1 / 6)).toEqual({ min: -1, max: 1, step: 0.17 });
  });

  it('step 1/3 dgn indeks -3..3 → ±1 stop, step 0,33', () => {
    expect(evRangeFromIndices(-3, 3, 1 / 3)).toEqual({ min: -1, max: 1, step: 0.33 });
  });

  it('step 0 / rentang terbalik / tak hingga → null (jujur tak didukung)', () => {
    expect(evRangeFromIndices(-6, 6, 0)).toBeNull();
    expect(evRangeFromIndices(6, -6, 0.5)).toBeNull();
    expect(evRangeFromIndices(Number.NaN, 6, 0.5)).toBeNull();
  });

  it('evToIndex: 0,5 stop dgn step 1/6 → indeks 3', () => {
    expect(evToIndex(0.5, 1 / 6, -6, 6)).toBe(3);
  });

  it('evToIndex: dipatok ke rentang (100 → max, -100 → min, NaN → 0-aman)', () => {
    expect(evToIndex(100, 1 / 6, -6, 6)).toBe(6);
    expect(evToIndex(-100, 1 / 6, -6, 6)).toBe(-6);
    expect(evToIndex(Number.NaN, 1 / 6, -6, 6)).toBe(0);
  });
});

describe('R76 nativeVideoQuality — satu sumber dgn videoStartSize R75', () => {
  it('perangkat kuat + tier Asli = FHD 1080p (jalur native penuh)', () => {
    expect(nativeVideoQuality(false, 'original')).toBe('fhd');
  });

  it('HP lemah TETAP HD 720p walau tier Asli (filosofi R69 terjaga)', () => {
    expect(nativeVideoQuality(true, 'original')).toBe('hd');
  });

  it('tier kompresi = HD 720p (tuas penyimpanan admin utuh)', () => {
    expect(nativeVideoQuality(false, 'medium')).toBe('hd');
    expect(nativeVideoQuality(false, 'extreme')).toBe('hd');
  });

  it('konsisten dgn videoStartSize (1920 lebar ⇔ fhd)', () => {
    for (const tier of ['original', 'low', 'medium', 'high', 'extreme'] as const) {
      for (const lowEnd of [true, false]) {
        const s = videoStartSize(lowEnd, tier);
        expect(nativeVideoQuality(lowEnd, tier)).toBe(s.w >= 1920 ? 'fhd' : 'hd');
      }
    }
  });
});

// R77a: uji perbaikan 3 bug lapangan APK#4 — logika MURNI:
//   (6) recTickDecision — poller rekaman TIDAK lagi mematikan rekaman baru
//       (tick pertama ±250 ms membaca running=false sebelum event Start
//       CameraX tiba — akar "video langsung berhenti"); grace 4 dtk
//       menyelamatkan rekaman mati tanpa menggantung selamanya;
//   (7) natSessionQ — antrean sesi kamera: open/close bergilir, kegagalan
//       satu operasi tidak menyumbat antrean (anti "busy" palsu).
import { natSessionQ, recTickDecision } from '../src/lib/nativecam';

describe('R77a recTickDecision — poller tak lagi mematikan rekaman baru', () => {
  const SAFE = 78_000_000;
  it('tick pertama 250 ms: Start belum tiba, running=false → WAIT (dulu: mematikan rekaman)', () => {
    expect(recTickDecision(false, false, 0, 180_000, 0, SAFE, 250)).toBe('wait');
  });
  it('Start lambat 1-3 dtk tetap WAIT — HP lambat diberi ruang hidup', () => {
    expect(recTickDecision(false, false, 0, 180_000, 0, SAFE, 1_500)).toBe('wait');
    expect(recTickDecision(false, false, 0, 180_000, 0, SAFE, 3_900)).toBe('wait');
  });
  it('running=true selalu WAIT (rekaman hidup)', () => {
    expect(recTickDecision(true, true, 5_000, 180_000, 4_000_000, SAFE, 5_000)).toBe('wait');
    expect(recTickDecision(false, true, 0, 180_000, 0, SAFE, 0)).toBe('wait');
  });
  it('pernah jalan lalu berhenti (Finalize/watchdog) → FINISH', () => {
    expect(recTickDecision(true, false, 12_000, 180_000, 9_000_000, SAFE, 12_000)).toBe('finish');
  });
  it('batas durasi tercapai → FINISH segera (watchdog dua lapis)', () => {
    expect(recTickDecision(false, true, 180_000, 180_000, 60_000_000, SAFE, 180_000)).toBe('finish');
  });
  it('batas ukuran tercapai → FINISH segera', () => {
    expect(recTickDecision(true, true, 90_000, 180_000, SAFE, SAFE, 90_000)).toBe('finish');
  });
  it('Start tak pernah datang setelah 4 dtk → FINISH (rekaman mati tidak menggantung)', () => {
    expect(recTickDecision(false, false, 0, 180_000, 0, SAFE, 4_000)).toBe('finish');
  });
});

describe('R77a natSessionQ — open/close bergilir (anti busy palsu)', () => {
  it('operasi kedua menunggu operasi pertama selesai (urutan terjaga)', async () => {
    __resetNativeCamForTests(); // antrean bersih utk uji
    const log: string[] = [];
    // operasi pertama LAMBAT (60 ms) — operasi kedua harus menunggu, bukan balapan.
    const a = natSessionQ(() => new Promise<string>((res) => {
      setTimeout(() => { log.push('open-A'); res('open-A'); }, 60);
    }));
    const b = natSessionQ(() => new Promise<string>((res) => {
      log.push('close-B'); res('close-B');
    }));
    const [ra, rb] = await Promise.all([a, b]);
    expect(ra).toBe('open-A');
    expect(rb).toBe('close-B');
    // close-B baru berjalan SETELAH open-A benar-benar selesai (bukti: urutan log).
    expect(log).toEqual(['open-A', 'close-B']);
  });
  it('kegagalan satu operasi tidak menyumbat antrean', async () => {
    __resetNativeCamForTests();
    const gagal = natSessionQ(() => Promise.reject(new Error('kamera sibuk')));
    const lanjut = natSessionQ(() => Promise.resolve('ok'));
    await expect(gagal).rejects.toThrow('kamera sibuk');
    await expect(lanjut).resolves.toBe('ok');
  });
  it('hasil antrean tidak saling tertukar', async () => {
    __resetNativeCamForTests();
    const [r1, r2, r3] = await Promise.all([
      natSessionQ(() => new Promise((res) => setTimeout(() => res(1), 30))),
      natSessionQ(() => new Promise((res) => setTimeout(() => res(2), 5))),
      natSessionQ(() => Promise.resolve(3)),
    ]);
    expect([r1, r2, r3]).toEqual([1, 2, 3]);
  });
});
