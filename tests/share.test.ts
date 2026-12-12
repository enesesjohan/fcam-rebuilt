import { describe, expect, it } from 'vitest';
import { blobToFile } from '../src/lib/share';

describe('blobToFile (label MIME untuk berbagi)', () => {
  it('memakai mime eksplisit bila blob tanpa tipe (kasus OPFS)', () => {
    const b = new Blob([new Uint8Array([1, 2, 3])]); // tanpa type
    const f = blobToFile(b, 'a.jpg', 'image/jpeg');
    expect(f.type).toBe('image/jpeg');
    expect(f.name).toBe('a.jpg');
  });
  it('mime blob dipakai bila tidak ada override', () => {
    expect(blobToFile(new Blob(['x'], { type: 'video/mp4' }), 'a.mp4').type).toBe('video/mp4');
  });
  it('codec di belakang ";" dipotong', () => {
    expect(blobToFile(new Blob(['x']), 'a', 'video/mp4;codecs=avc1').type).toBe('video/mp4');
  });
  it('fallback octet-stream bila keduanya kosong', () => {
    expect(blobToFile(new Blob(['x']), 'a').type).toBe('application/octet-stream');
  });
});
