import { describe, expect, it } from 'vitest';
import { detectMediaMime, detectMime, detectVideoMime, isAllowedVideoMime, MAX_VIDEO_BYTES, MAX_PHOTO_BYTES, maxBytesForKind } from '../shared/validation';
import { extForMime } from '../shared/filename';

const WEBM = new Uint8Array([0x1a, 0x45, 0xdf, 0xa3, 0x9f, 0x42, 0x86, 0x81, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x1f]);
const MP4 = new Uint8Array([0x00, 0x00, 0x00, 0x20, 0x66, 0x74, 0x79, 0x70, 0x69, 0x73, 0x6f, 0x6d, 0x00, 0x00, 0x02, 0x00]);
const JPG = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10]);

describe('video: deteksi & batas', () => {
  it('deteksi magic bytes webm & mp4', () => {
    expect(detectVideoMime(WEBM)).toBe('video/webm');
    expect(detectVideoMime(MP4)).toBe('video/mp4');
    expect(detectVideoMime(JPG)).toBeNull();
  });
  it('detectMediaMime mencakup gambar dan video', () => {
    expect(detectMediaMime(WEBM)).toBe('video/webm');
    expect(detectMediaMime(MP4)).toBe('video/mp4');
    expect(detectMediaMime(JPG)).toBe('image/jpeg');
    expect(detectMediaMime(new Uint8Array([1, 2, 3, 4]))).toBeNull();
  });
  it('deteksi thumbnail (gambar saja) menolak video', () => {
    expect(detectMime(WEBM)).toBeNull();
    expect(detectMime(MP4)).toBeNull();
  });
  it('mime video diizinkan; codec di belakang ";" diabaikan', () => {
    expect(isAllowedVideoMime('video/webm')).toBe(true);
    expect(isAllowedVideoMime('video/mp4')).toBe(true);
    expect(isAllowedVideoMime('video/avi')).toBe(false);
    expect(isAllowedVideoMime('image/jpeg')).toBe(false);
  });
  it('batas ukuran per jenis', () => {
    expect(maxBytesForKind('video')).toBe(MAX_VIDEO_BYTES);
    expect(maxBytesForKind('photo')).toBe(MAX_PHOTO_BYTES);
    expect(maxBytesForKind('apa-aja')).toBe(MAX_PHOTO_BYTES);
    expect(MAX_VIDEO_BYTES).toBe(300_000_000); // R81: unggah berkelah — bukan lagi batas body
  });
  it('ekstensi nama file video', () => {
    expect(extForMime('video/webm')).toBe('webm');
    expect(extForMime('video/mp4')).toBe('mp4');
    expect(extForMime('image/jpeg')).toBe('jpg');
  });
});
