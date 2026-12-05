// R58: uji helper murni perbaikan video iPhone — lencana format (videoFormatOf),
// petunjuk WebM (webmHint), penamaan suffix (editorVideoFilename), dan bukti bahwa
// konversi WebM->MP4 memakai geometri IDENTITAS (rencana initialPlan tanpa edit —
// satu-satunya perubahan adalah turun-skala mengikuti ladder workspace).
import { describe, expect, it } from 'vitest';
import { editorVideoFilename, editGeometry, evenDim, initialPlan, planVideoEdit, videoFormatOf, webmHint } from '../src/lib/videoeditor';
import { VIDEO_AUDIO_BPS } from '../src/lib/compression';

describe('R58 videoFormatOf: lencana format dari mime/nama', () => {
  it('mime video/mp4 (dengan/tanpa codec) -> mp4', () => {
    expect(videoFormatOf('video/mp4', 'a.mp4')).toBe('mp4');
    expect(videoFormatOf('video/mp4;codecs=avc1.42E01E,mp4a.40.2', 'a.webm')).toBe('mp4'); // mime menang atas nama
    expect(videoFormatOf('VIDEO/MP4', 'x')).toBe('mp4'); // huruf besar tetap kebaca
  });
  it('mime video/webm (dengan/tanpa codec) -> webm', () => {
    expect(videoFormatOf('video/webm', 'b.webm')).toBe('webm');
    expect(videoFormatOf('video/webm;codecs=vp8,opus', 'b.mp4')).toBe('webm'); // mime menang atas nama
  });
  it('mime kosong/non-video -> fallback ekstensi nama (case-insensitive)', () => {
    expect(videoFormatOf('', 'rapat.webm')).toBe('webm');
    expect(videoFormatOf('', 'rapat.WEBM')).toBe('webm');
    expect(videoFormatOf(null, 'rapat.MP4')).toBe('mp4');
    expect(videoFormatOf(undefined, 'klip.m4v')).toBe('mp4');
    expect(videoFormatOf('image/jpeg', 'foto.jpg.mp4')).toBe('mp4'); // ekstensi terakhir dipakai
  });
  it('tak ada petunjuk format -> null (bukan tebakan)', () => {
    expect(videoFormatOf('', 'video-tanpa-ekstensi')).toBeNull();
    expect(videoFormatOf('application/octet-stream', 'a.doc')).toBeNull();
    expect(videoFormatOf(null, '')).toBeNull();
  });
});

describe('R58 webmHint: petunjuk jujur dua keadaan', () => {
  it('webm + perangkat bisa konversi -> arahkan ke tombol konversi', () => {
    const t = webmHint('webm', true);
    expect(t).toContain('iPhone');
    expect(t).toContain('konversi');
    expect(t.toLowerCase()).toContain('mp4');
  });
  it('webm + perangkat TIDAK bisa (iPhone) -> arahkan ke Android/PC, video aman', () => {
    const t = webmHint('webm', false);
    expect(t).toContain('Android/PC');
    expect(t).toContain('tetap aman');
  });
  it('bukan webm -> string kosong (tidak berisik)', () => {
    expect(webmHint('mp4', true)).toBe('');
    expect(webmHint(null, false)).toBe('');
  });
});

describe('R58 editorVideoFilename: suffix konversi _mp4 (default _sunting utuh)', () => {
  it('default tetap _sunting (kompatibilitas editor R41)', () => {
    expect(editorVideoFilename('kegiatan.webm', [], 'x')).toBe('kegiatan_sunting.mp4');
  });
  it('suffix _mp4 untuk hasil konversi', () => {
    expect(editorVideoFilename('kegiatan.webm', [], 'x', '_mp4')).toBe('kegiatan_mp4.mp4');
  });
  it('anti-tabrak: nama terpakai -> nomor berikutnya (case-insensitive)', () => {
    expect(editorVideoFilename('kegiatan.webm', ['kegiatan_mp4.mp4'], 'x', '_mp4')).toBe('kegiatan_mp42.mp4');
    expect(editorVideoFilename('kegiatan.webm', ['KEGIATAN_MP4.MP4', 'kegiatan_mp42.mp4'], 'x', '_mp4')).toBe('kegiatan_mp43.mp4');
  });
  it('nama sumber kosong -> fallback base (sanitasi tetap jalan)', () => {
    expect(editorVideoFilename('', [], 'Dokumentasi', '_mp4')).toBe('Dokumentasi_mp4.mp4');
  });
});

describe('R58 konversi = geometri IDENTITAS (initialPlan) + batas planVideoEdit', () => {
  it('tanpa cap ladder: dimensi keluaran = sumber (genap)', () => {
    const g = editGeometry(1920, 1080, initialPlan(1920, 1080), null);
    expect(g.w).toBe(1920);
    expect(g.h).toBe(1080);
    expect(g.crop).toEqual({ x: 0, y: 0, w: 1920, h: 1080 });
  });
  it('dengan cap ladder 1280: hanya turun-skala sisi terpanjang (tak pernah membesar)', () => {
    const g = editGeometry(1920, 1080, initialPlan(1920, 1080), 1280);
    expect(g.w).toBe(1280);
    expect(g.h).toBe(720);
  });
  it('dimensi ganjil digenapkan (syarat H.264 yuv420)', () => {
    expect(evenDim(1919)).toBe(1918);
    expect(evenDim(1)).toBe(2);
  });
  it('planVideoEdit menjaga konversi: 10 dtk OK (frames 300 + estimasi byte), 400 dtk DITOLAK', () => {
    const ok = planVideoEdit(10, { bps: 2_500_000, maxDim: 1280 });
    expect(ok.ok).toBe(true);
    if (ok.ok) {
      expect(ok.frames).toBe(300); // 10 dtk × 30 fps
      expect(ok.estBytes).toBe(Math.round(((2_500_000 + VIDEO_AUDIO_BPS) * 10) / 8));
    }
    const tolak = planVideoEdit(400, { bps: 2_500_000, maxDim: 1280 });
    expect(tolak.ok).toBe(false);
    if (!tolak.ok) expect(tolak.error).toContain('menit');
  });
});
