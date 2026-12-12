import { describe, expect, it } from 'vitest';
import { pickRecorderMime, mimeBase } from '../src/camera/recorder';

describe('pickRecorderMime (MP4 didahulukan agar video diputar di iPhone)', () => {
  it('memilih MP4 bila didukung — walau webm juga tersedia', () => {
    expect(pickRecorderMime((m) => m.startsWith('video/'))).toContain('mp4');
  });
  it('MP4 generik dipilih bila varian codecs tidak didukung', () => {
    expect(pickRecorderMime((m) => m === 'video/mp4')).toBe('video/mp4');
  });
  it('jatuh ke WebM bila MP4 tidak didukung (Android lama)', () => {
    expect(pickRecorderMime((m) => m.startsWith('video/webm'))).toBe('video/webm;codecs=vp9,opus');
  });
  it('kosong bila tak satu pun didukung', () => {
    expect(pickRecorderMime(() => false)).toBe('');
  });
  it('mimeBase memotong codecs & punya fallback', () => {
    expect(mimeBase('video/mp4;codecs=avc1.42E01E,mp4a.40.2')).toBe('video/mp4');
    expect(mimeBase('video/webm;codecs=vp8,opus')).toBe('video/webm');
    expect(mimeBase('')).toBe('video/webm');
  });
});
