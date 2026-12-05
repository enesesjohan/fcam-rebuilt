// R102: uji murni "upgrade diam-diam" (tanpa DOM/IndexedDB) — photoupgrade
// sengaja murni supaya perilaku penantian/penelanan galat teruji penuh:
//  (1) blob tajam diterapkan TEPAT SETELAH siap (bukan sebelum);
//  (2) sharp gagal / null / 0-byte → draf instan tetap, tanpa lemparan;
//  (3) apply melempar → ditelan, awaitUpgrade tetap selesai;
//  (4) awaitUpgrade tanpa rencana → seketika;
//  (5) satu rencana per id (pendaftaran dobel diabaikan).
import { describe, expect, it } from 'vitest';
import { awaitUpgrade, planUpgrade } from '../src/lib/photoupgrade';

const tick = () => new Promise((r) => setTimeout(r, 0));

describe('R102 photoupgrade (draf instan → versi tajam menyusul)', () => {
  it('blob tajam diterapkan tepat setelah siap', async () => {
    const calls: string[] = [];
    let resolveSharp: ((b: Blob | null) => void) | null = null;
    const sharp = new Promise<Blob | null>((res) => { resolveSharp = res; });
    planUpgrade('id-a', sharp, async (id) => { calls.push(id); });
    await tick();
    expect(calls).toEqual([]); // belum diterapkan sebelum tajam siap
    resolveSharp!(new Blob(['x'], { type: 'image/jpeg' }));
    await awaitUpgrade('id-a');
    expect(calls).toEqual(['id-a']); // diterapkan setelah siap
  });

  it('sharp gagal / null / 0-byte → draf instan tetap, tanpa lemparan', async () => {
    const a: string[] = []; const b: string[] = []; const c: string[] = [];
    planUpgrade('id-err', Promise.reject(new Error('sensor gagal')), async (id) => { a.push(id); });
    planUpgrade('id-null', Promise.resolve(null), async (id) => { b.push(id); });
    planUpgrade('id-nol', Promise.resolve(new Blob([])), async (id) => { c.push(id); });
    await awaitUpgrade('id-err'); await awaitUpgrade('id-null'); await awaitUpgrade('id-nol');
    expect(a).toEqual([]); expect(b).toEqual([]); expect(c).toEqual([]);
  });

  it('apply melempar → ditelan; awaitUpgrade tetap selesai', async () => {
    planUpgrade('id-aplfail', Promise.resolve(new Blob(['y'])), async () => { throw new Error('db sibuk'); });
    await awaitUpgrade('id-aplfail'); // tidak melempar
  });

  it('awaitUpgrade tanpa rencana → selesai seketika', async () => {
    await awaitUpgrade('id-takada');
  });

  it('satu rencana per id — pendaftaran dobel diabaikan', async () => {
    const calls: number[] = [];
    const apply = async () => { calls.push(Date.now()); };
    let res1: ((b: Blob | null) => void) | null = null;
    planUpgrade('id-dobel', new Promise<Blob | null>((r) => { res1 = r; }), apply);
    planUpgrade('id-dobel', Promise.resolve(new Blob(['z'])), apply); // dobel — diabaikan
    res1!(new Blob(['z']));
    await awaitUpgrade('id-dobel');
    expect(calls.length).toBe(1);
  });
});
