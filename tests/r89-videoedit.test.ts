// R89: uji helper murni editor video UNTUK SEMUA PERANGKAT — konversi
// Annex-B → AVCC (pecah NALU / prefiks panjang / kotak avcC / batch keyframe),
// negosiasi mime perekam realtime, normalisasi wadah (MP4/WebM), penamaan
// ekstensi, gerbang mesin di lingkungan tanpa DOM, dan bukti muxer MP4 tetap
// sehat memakai sampel AVCC hasil konversi (pola uji R58).
import { describe, expect, it } from 'vitest';
import {
  annexbSampleToAvcc, avccFromAnnexbSamples, buildAvcC, containerExt, containerMime,
  editorVideoFilename, muxMp4, muxToBlob, pickRecorderMime, recorderMp4Supported,
  realtimeEngineSupported, splitAnnexbNalus,
} from '../src/lib/videoeditor';

// NALU contoh (header byte menandai tipe: 0x67=SPS tipe 7, 0x68=PPS tipe 8,
// 0x65=IDR tipe 5, 0x41=non-IDR tipe 1 — persis pola keluaran enkoder H.264)
const SPS = [0x67, 0x64, 0x0c, 0xac, 0xaa, 0x38];
const PPS = [0x68, 0xeb, 0xe3, 0xcb, 0x22];
/** Rakit sampel annexb: tiap NALU dibungkus start-code 4-byte (pola Chrome). */
const pack = (...nalus: number[][]): Uint8Array => {
  const parts: number[] = [];
  for (const n of nalus) parts.push(0, 0, 0, 1, ...n);
  return new Uint8Array(parts);
};
const sc3 = (...b: number[]) => new Uint8Array([0, 0, 1, ...b]);
const sc4 = (...b: number[]) => new Uint8Array([0, 0, 0, 1, ...b]);
const arr = (u: Uint8Array) => Array.from(u);

describe('R89 splitAnnexbNalus: pecah stream Annex-B', () => {
  it('start-code 3-byte: satu NALU murni', () => {
    const r = splitAnnexbNalus(sc3(0x65, 1, 2, 3));
    expect(r.length).toBe(1);
    expect(arr(r[0])).toEqual([0x65, 1, 2, 3]);
  });
  it('dua NALU dipisah start-code 3-byte', () => {
    const r = splitAnnexbNalus(new Uint8Array([0, 0, 1, 0x67, 9, 0, 0, 1, 0x68, 7]));
    expect(r.length).toBe(2);
    expect(arr(r[0])).toEqual([0x67, 9]);
    expect(arr(r[1])).toEqual([0x68, 7]);
  });
  it('start-code 4-byte di depan diserap utuh (bukan NALU kosong)', () => {
    const r = splitAnnexbNalus(sc4(0x41, 5));
    expect(r.length).toBe(1);
    expect(arr(r[0])).toEqual([0x41, 5]);
  });
  it('nol ekstra sebelum start-code berikut dibuang bersama kodenya', () => {
    const r = splitAnnexbNalus(new Uint8Array([0, 0, 1, 0x41, 0, 0, 0, 1, 0x42]));
    expect(r.length).toBe(2);
    expect(arr(r[0])).toEqual([0x41]);
    expect(arr(r[1])).toEqual([0x42]);
  });
  it('tanpa start-code → [] (bukan stream annexb — jujur, bukan tebakan)', () => {
    expect(splitAnnexbNalus(new Uint8Array([1, 2, 3]))).toEqual([]);
  });
});

describe('R89 annexbSampleToAvcc: prefiks panjang 4-byte per NALU', () => {
  it('satu NALU → [00 00 00 panjang] + isi', () => {
    expect(arr(annexbSampleToAvcc(sc3(0x65, 1, 2, 3, 4, 5)))).toEqual([0, 0, 0, 6, 0x65, 1, 2, 3, 4, 5]);
  });
  it('dua NALU → dua prefiks; total = 8 + payload', () => {
    const r = annexbSampleToAvcc(new Uint8Array([0, 0, 1, 0x67, 9, 0, 0, 1, 0x68, 7]));
    expect(r.length).toBe(12);
    expect(arr(r.subarray(0, 6))).toEqual([0, 0, 0, 2, 0x67, 9]);
    expect(arr(r.subarray(6))).toEqual([0, 0, 0, 2, 0x68, 7]);
  });
});

describe('R89 buildAvcC: kotak avcC v1 (satu SPS + satu PPS)', () => {
  it('layout byte persis (profile/compat/level dari SPS, lengthSize 4 byte)', () => {
    expect(arr(buildAvcC(new Uint8Array(SPS), new Uint8Array(PPS)))).toEqual([
      1, SPS[1], SPS[2], SPS[3], 0xff, 0xe1,
      0, SPS.length, ...SPS,
      1, 0, PPS.length, ...PPS,
    ]);
  });
  it('SPS < 4 byte → ditolak (profile/level tak terbaca)', () => {
    expect(() => buildAvcC(new Uint8Array([0x67, 1]), new Uint8Array(PPS))).toThrow();
  });
});

describe('R89 avccFromAnnexbSamples: batch keyframe → avcC + sampel AVCC', () => {
  it('menemukan SPS+PPS di keyframe & mengonversi SEMUA sampel', () => {
    const r = avccFromAnnexbSamples([pack(SPS, PPS, [0x65, 1, 2]), pack([0x41, 3, 4])]);
    expect(r).not.toBeNull();
    expect(arr(r!.avcC)).toEqual([1, SPS[1], SPS[2], SPS[3], 0xff, 0xe1, 0, SPS.length, ...SPS, 1, 0, PPS.length, ...PPS]);
    // keyframe = 3 NALU → 3 prefiks + payload
    expect(r!.samples[0].length).toBe(12 + SPS.length + PPS.length + 3);
    // delta = 1 NALU → prefiks 4 byte + isi
    expect(arr(r!.samples[1])).toEqual([0, 0, 0, 3, 0x41, 3, 4]);
  });
  it('null bila SPS tak pernah muncul (encoder tak sehat)', () => {
    expect(avccFromAnnexbSamples([pack(PPS, [0x65, 1])])).toBeNull();
  });
  it('null bila PPS tak pernah muncul', () => {
    expect(avccFromAnnexbSamples([pack(SPS, [0x65, 1])])).toBeNull();
  });
});

describe('R89 muxer tetap sehat memakai sampel AVCC hasil konversi', () => {
  it('ftyp + moov + mdat tertata & ukuran blob konsisten', () => {
    const r = avccFromAnnexbSamples([pack(SPS, PPS, [0x65, 1, 2, 3]), pack([0x41, 4])]);
    expect(r).not.toBeNull();
    const parts = muxMp4({
      width: 64, height: 32, fps: 30,
      video: r!.samples.map((data, i) => ({ data, key: i === 0 })),
      avcC: r!.avcC,
      audio: null,
    });
    const blob = muxToBlob(parts);
    expect(blob.type).toBe('video/mp4');
    const u = new Uint8Array(parts.head);
    let at = 0;
    const names: string[] = [];
    while (at + 8 <= u.length) {
      const size = (u[at] << 24) | (u[at + 1] << 16) | (u[at + 2] << 8) | u[at + 3];
      names.push(String.fromCharCode(u[at + 4], u[at + 5], u[at + 6], u[at + 7]));
      at += size;
    }
    expect(names).toEqual(['ftyp', 'moov', 'mdat']);
    const payload = r!.samples.reduce((a, b) => a + b.length, 0);
    expect(blob.size).toBe(parts.head.length + payload);
  });
});

describe('R89 pickRecorderMime: negosiasi mime perekam realtime', () => {
  it('MP4 didahulukan (bisa diputar di iPhone/iPad)', () => {
    expect(pickRecorderMime((m) => m.includes('mp4'))).toContain('video/mp4');
  });
  it('MP4 tak sanggup → WebM VP9', () => {
    expect(pickRecorderMime((m) => m.includes('webm'))).toBe('video/webm;codecs=vp9,opus');
  });
  it('tak ada yang didukung → null (jujur)', () => {
    expect(pickRecorderMime(() => false)).toBeNull();
  });
  it('pemeriksa melempar → kandidat berikut tetap dicoba', () => {
    let call = 0;
    const m = pickRecorderMime(() => { if (call++ === 0) throw new Error('boom'); return true; });
    expect(m).toBe('video/mp4;codecs=avc1.42E01E,mp4a.40.2');
  });
});

describe('R89 containerMime/containerExt: normalisasi wadah hasil', () => {
  it('mime dgn codec dipangkas ke wadah bersih', () => {
    expect(containerMime('video/webm;codecs=vp8,opus')).toBe('video/webm');
    expect(containerMime('video/mp4;codecs="avc1.42E01E,mp4a.40.2"')).toBe('video/mp4');
  });
  it('mime kosong/asing → default mp4 (lencana R58 tetap jujur)', () => {
    expect(containerMime('')).toBe('video/mp4');
    expect(containerMime('application/octet-stream')).toBe('video/mp4');
  });
  it('containerExt mengikuti wadah', () => {
    expect(containerExt('video/webm;codecs=vp9,opus')).toBe('webm');
    expect(containerExt('video/mp4')).toBe('mp4');
  });
});

describe('R89 editorVideoFilename: ekstensi sadar-wadah', () => {
  it('default tetap .mp4 (kompatibilitas R58)', () => {
    expect(editorVideoFilename('kegiatan.mp4', [], 'x')).toBe('kegiatan_sunting.mp4');
  });
  it('hasil WebM → .webm', () => {
    expect(editorVideoFilename('kegiatan.mp4', [], 'x', '_sunting', 'webm')).toBe('kegiatan_sunting.webm');
  });
  it('anti-tabrak tetap jalan di .webm', () => {
    expect(editorVideoFilename('kegiatan.mp4', ['kegiatan_sunting.webm'], 'x', '_sunting', 'webm')).toBe('kegiatan_sunting2.webm');
  });
});

describe('R89 gerbang mesin (lingkungan uji node: tanpa DOM → jujur)', () => {
  it('realtimeEngineSupported tanpa window → false', () => {
    expect(realtimeEngineSupported()).toBe(false);
  });
  it('recorderMp4Supported: tanpa MediaRecorder → false; ada MP4 → true', () => {
    expect(recorderMp4Supported()).toBe(false);
    const g = globalThis as unknown as { MediaRecorder?: unknown };
    const bak = g.MediaRecorder;
    g.MediaRecorder = { isTypeSupported: (m: string) => m.startsWith('video/mp4') };
    try { expect(recorderMp4Supported()).toBe(true); } finally { g.MediaRecorder = bak; }
  });
});
