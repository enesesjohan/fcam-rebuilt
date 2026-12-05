// R75: uji kualitas kamera — logika MURNI (tanpa perangkat):
//  (1) ladder video tier "Asli" baru (A 6 Mbps, B 8 Mbps, C tetap 3),
//  (2) tier kompresi TIDAK tersentuh (tuas penyimpanan admin),
//  (3) matematika batas rekam (78 MB aman -> durasi maks per profil),
//  (4) photoBumpTarget — target bump momen-jepret,
//  (5) videoStartSize — gerbang 1080p (perangkat kuat + tier Asli saja).
import { describe, expect, it } from 'vitest';
import { videoSpec, videoMaxRecMs, videoMbPerMin, VIDEO_AUDIO_BPS } from '../src/lib/compression';
import { photoBumpTarget, videoStartSize } from '../src/camera/useCamera';

describe('R75 ladder video — tier "Asli" dinaikkan', () => {
  it('profil A/original = 6 Mbps tanpa cap resolusi (dulu 4)', () => {
    expect(videoSpec('original', 'a').bps).toBe(6_000_000);
    expect(videoSpec('original', 'a').maxDim).toBeNull();
  });
  it('profil B/original = 8 Mbps tanpa cap (dulu 5)', () => {
    expect(videoSpec('original', 'b').bps).toBe(8_000_000);
    expect(videoSpec('original', 'b').maxDim).toBeNull();
  });
  it('profil C/original tetap 3 Mbps — profil hemat tak tersentuh', () => {
    expect(videoSpec('original', 'c').bps).toBe(3_000_000);
  });
  it('tier kompresi tetap persis (a/low 2,5M · a/medium 1,5M · b/medium 2M) — tuas admin utuh', () => {
    expect(videoSpec('low', 'a').bps).toBe(2_500_000);
    expect(videoSpec('medium', 'a').bps).toBe(1_500_000);
    expect(videoSpec('medium', 'b').bps).toBe(2_000_000);
  });
});

describe('R75 matematika batas rekam (78 MB aman unggah)', () => {
  it('A/Asli: maks 102 detik per take (naik bitrate = take lebih pendek, jujur)', () => {
    expect(videoMaxRecMs(videoSpec('original', 'a'))).toBe(102_000);
  });
  it('B/Asli: maks 77 detik per take', () => {
    expect(videoMaxRecMs(videoSpec('original', 'b'))).toBe(77_000);
  });
  it('estimasi ukuran A/Asli ±45,7 MB/menit (label admin jujur)', () => {
    expect(videoMbPerMin(videoSpec('original', 'a'))).toBeCloseTo(((6_000_000 + VIDEO_AUDIO_BPS) * 60) / 8 / 1_000_000, 5);
  });
});

describe('R75 photoBumpTarget — target bump momen-jepret', () => {
  it('kemampuan besar (4000×3000) dari pratinjau 1920 -> bump ke 4000×3000', () => {
    expect(photoBumpTarget(4000, 3000, 1920)).toEqual({ w: 4000, h: 3000 });
  });
  it('kemampuan tak terbaca -> default 4096×3072 (cap 12–16 MP)', () => {
    expect(photoBumpTarget(null, null, 1920)).toEqual({ w: 4096, h: 3072 });
  });
  it('kemampuan di atas cap dipatok ke 4096×3072', () => {
    expect(photoBumpTarget(9280, 6944, 1920)).toEqual({ w: 4096, h: 3072 });
  });
  it('pratinjau sudah maksimum -> null (tak perlu bump)', () => {
    expect(photoBumpTarget(3840, 2160, 3840)).toBeNull();
  });
  it('kamera depan 2592×1944 tetap dapat bump dari 1920', () => {
    expect(photoBumpTarget(2592, 1944, 1920)).toEqual({ w: 2592, h: 1944 });
  });
});

describe('R75 videoStartSize — gerbang 1080p mode video', () => {
  it('perangkat kuat + tier "Asli" -> 1080p (baru; dulu selalu 720p)', () => {
    expect(videoStartSize(false, 'original')).toEqual({ w: 1920, h: 1080 });
  });
  it('perangkat kuat + tier kompresi -> tetap 720p (bits-per-pixel sehat)', () => {
    expect(videoStartSize(false, 'medium')).toEqual({ w: 1280, h: 720 });
    expect(videoStartSize(false, 'low')).toEqual({ w: 1280, h: 720 });
  });
  it('HP lemah -> tetap 720p walau tier Asli (gubernur R69 dihormati)', () => {
    expect(videoStartSize(true, 'original')).toEqual({ w: 1280, h: 720 });
  });
});
