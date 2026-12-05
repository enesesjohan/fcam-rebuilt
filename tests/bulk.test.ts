import { describe, expect, it } from 'vitest';
import { planBulkEdit } from '../src/lib/bulk';
import { buildFilename } from '../shared/filename';
import type { PhotoRec } from '../src/lib/types';

const mk = (id: string, over: Partial<PhotoRec> = {}): PhotoRec => ({
  id, accountId: 'A', kind: 'photo', childName: 'Ahmad', className: '6A', activityName: 'Lama',
  capturedAt: Date.UTC(2026, 0, 2, 3, 4, 5), savedAt: 1, mime: 'image/jpeg', size: 10,
  filename: 'x.jpg', deviceId: 'd', deviceLabel: 'D',
  state: 'synced', loc: 'none', attempts: 0, nextRetryAt: 0, ...over,
});

describe('planBulkEdit (aksi massal)', () => {
  it('memindah project; kelas dibiarkan bila tidak diubah; synced → metaDirty', () => {
    const r = planBulkEdit([mk('a')], new Set(['a']), { project: 'Baru' });
    expect(r.changes[0].activityName).toBe('Baru');
    expect(r.changes[0].className).toBe('6A');
    expect(r.changes[0].metaDirty).toBe(true);
  });
  it('mengubah kelas; draft lokal tidak metaDirty', () => {
    const r = planBulkEdit([mk('a', { state: 'needs_review', loc: 'opfs' })], new Set(['a']), { project: 'Baru', className: '5B' });
    expect(r.changes[0].className).toBe('5B');
    expect(r.changes[0].metaDirty).toBe(false);
  });
  it('melewatkan foto yang sedang mengunggah / sedang dihapus', () => {
    const r = planBulkEdit(
      [mk('u', { state: 'uploading' }), mk('d', { state: 'delete_pending' }), mk('ok')],
      new Set(['u', 'd', 'ok']), { project: 'X' },
    );
    expect(r.changes.map((c) => c.id)).toEqual(['ok']);
    expect(r.skipped.length).toBe(2);
  });
  it('nama file tetap unik: tidak menabrak foto lain MAUPUN sesama terpilih', () => {
    const t = Date.UTC(2026, 0, 2, 3, 4, 5);
    const off = new Date(t).getTimezoneOffset();
    const parts = { capturedAt: t, offsetMin: off, childName: 'Ahmad', className: '5B', mime: 'image/jpeg' as const };
    const e1 = buildFilename(parts, 1);
    const e2 = buildFilename(parts, 2);
    const e3 = buildFilename(parts, 3);
    const other = mk('other', { childName: 'Ahmad', className: '5B', filename: e1 }); // bukan terpilih — menutup urutan 1
    const r = planBulkEdit([other, mk('a'), mk('b')], new Set(['a', 'b']), { project: 'X', className: '5B' });
    expect(r.changes.map((c) => c.filename)).toEqual([e2, e3]);
  });
  it('foto tanpa nama anak (umum) memakai nama project di nama file', () => {
    const r = planBulkEdit([mk('u1', { childName: '', activityName: '' })], new Set(['u1']), { project: 'Upacara' });
    expect(r.changes[0].filename).toContain('Upacara');
  });
});
