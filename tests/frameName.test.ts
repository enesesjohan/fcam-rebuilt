import { describe, expect, it } from 'vitest';
import { buildFrameFilename } from '../src/lib/frameName';

const p = { capturedAt: Date.UTC(2026, 9, 14, 0, 39, 52), offsetMin: -420, childName: 'Rega Kenzie Pranaja', className: '4A' };

describe('buildFrameFilename (frame video → foto)', () => {
  it('memuat penanda Frame dan ekstensi jpg', () => {
    expect(buildFrameFilename(p, [])).toBe('20261014_073952_Rega_Kenzie_Pranaja_4A_Frame_001.jpg');
  });
  it('tanpa kelas tetap memuat Frame', () => {
    expect(buildFrameFilename({ ...p, className: '' }, [])).toBe('20261014_073952_Rega_Kenzie_Pranaja_Frame_001.jpg');
  });
  it('nama kosong memakai fallback, penanda tetap ada', () => {
    const f = buildFrameFilename({ ...p, childName: '' }, []);
    expect(f).toContain('Tanpa_Nama');
    expect(f).toContain('Frame');
  });
  it('menaikkan nomor urut sampai unik', () => {
    const a = buildFrameFilename(p, []);
    const b = buildFrameFilename(p, [a]);
    expect(a).not.toBe(b);
    expect(b.endsWith('_002.jpg')).toBe(true);
  });
});
