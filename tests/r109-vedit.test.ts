// R109: UJI JALUR FASE 2 (antrean render server) — R112 TRIM:
// editor built-in (renderer-HP vedit-overlay/vedit-render) dipensiunkan
// (editing pindah ke aplikasi OpenReel di /editor/), jadi bagian overlay &
// klien dihapus; YANG DIPERTAHANKAN (fase 2 tetap disiapkan):
// 1) Kontrak timeline JSON v1 (shared/vedit.ts — kontrak bersama): validasi
//    menyeluruh, durasi, jendela overlay [from,to), payload job, TTL
//    heartbeat node, klaim basi, batas ukuran simpan.
// 2) Antrean render server (worker/src/vedit.ts): rute terdaftar lengkap
//    (kontrak jalur staff + agen node), heartbeat + claim dengan D1 palsu.
import { afterEach, describe, expect, it, vi } from 'vitest';
import {
  captionAt, defaultVeditTimeline, overlaysAt, timelineJson, validateVeditTimeline,
  veditClaimStale, veditDuration, veditJobPayload, veditNodeOnline,
  VEDIT_BLUR_MAX, VEDIT_MIN_TRIM_SEC, VEDIT_NODE_TTL_MS, VEDIT_SCHEMA_VERSION,
  type VeditTimeline,
} from '../shared/vedit';
import { veditRoutes } from '../worker/src/vedit';
import type { PhotoRec } from '../src/lib/types';

afterEach(() => {
  vi.unstubAllGlobals();
});

const tlOk = (over: Partial<VeditTimeline> = {}): VeditTimeline => ({
  v: 1,
  srcPhotoId: 'src-1',
  trim: { from: 0, to: 10 },
  texts: [{ id: 't1', text: 'Halo', pos: 'bc', size: 0.07, color: '#ffffff', from: 0, to: 5 }],
  captions: [{ id: 'c1', text: 'Selamat datang', from: 1, to: 4 }],
  blurs: [{ id: 'b1', x: 0.1, y: 0.2, w: 0.3, h: 0.25, strength: 16 }],
  watermark: true,
  watermarkText: 'OCAMI',
  music: { name: 'lagu.webm', photoId: 'au-1', volume: 0.7, duck: true },
  ...over,
});

describe('R109 — kontrak timeline JSON v1 (bersama HP & server)', () => {
  it('timeline sah lolos validasi + durasi = jendela trim', () => {
    const tl = tlOk();
    const c = validateVeditTimeline(tl, 30);
    expect(c.ok).toBe(true);
    if (c.ok) expect(c.duration).toBe(10);
    expect(veditDuration(tl)).toBe(10);
  });

  it('versi salah / bentuk salah ditolak dengan pesan', () => {
    expect(validateVeditTimeline(null).ok).toBe(false);
    const bad = { ...tlOk(), v: 2 };
    expect(validateVeditTimeline(bad).ok).toBe(false);
    expect(validateVeditTimeline({ ...tlOk(), srcPhotoId: '' }).ok).toBe(false);
  });

  it('trim: terlalu pendek / negatif / melewati durasi sumber ditolak', () => {
    expect(validateVeditTimeline(tlOk({ trim: { from: 0, to: 0.5 } })).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ trim: { from: -1, to: 9 } })).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ trim: { from: 0, to: 11 } }), 10).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ trim: { from: 0, to: 10 } }), 10).ok).toBe(true);
    expect(VEDIT_MIN_TRIM_SEC).toBeGreaterThanOrEqual(1);
  });

  it('overlay: batas jumlah, teks kosong/kepanjangan, posisi & warna sah, jendela waktu', () => {
    const many = Array.from({ length: 17 }, (_, i) => ({ id: `c${i}`, text: `x${i}`, from: 0, to: 2 }));
    expect(validateVeditTimeline(tlOk({ captions: many })).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ texts: [{ ...tlOk().texts[0]!, text: '' }] })).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ texts: [{ ...tlOk().texts[0]!, text: 'x'.repeat(201) }] })).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ texts: [{ ...tlOk().texts[0]!, pos: 'xx' as never }] })).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ texts: [{ ...tlOk().texts[0]!, color: 'ffffff' }] })).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ texts: [{ ...tlOk().texts[0]!, to: 0 }] })).ok).toBe(false);
  });

  it('blur: di luar frame / kekuatan liar ditolak', () => {
    expect(validateVeditTimeline(tlOk({ blurs: [{ id: 'b', x: 0.8, y: 0, w: 0.5, h: 0.5, strength: 16 }] })).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ blurs: [{ id: 'b', x: 0, y: 0, w: 0.5, h: 0.5, strength: 3 }] })).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ blurs: [{ id: 'b', x: 0, y: 0, w: 0.5, h: 0.5, strength: VEDIT_BLUR_MAX + 1 }] })).ok).toBe(false);
  });

  it('musik & tanda air: volume liar / teks kepanjangan ditolak', () => {
    expect(validateVeditTimeline(tlOk({ music: { name: 'm', photoId: 'au', volume: 1.5, duck: false } })).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ watermarkText: 'x'.repeat(61) })).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ watermark: false })).ok).toBe(true);
  });

  it('jendela overlay [from,to): aktif di from, mati tepat di to; takarir terakhir menang', () => {
    const tl = tlOk();
    expect(overlaysAt(tl, 1).captions).toHaveLength(1);   // from → aktif
    expect(overlaysAt(tl, 4).captions).toHaveLength(0);   // to → mati
    expect(overlaysAt(tl, 0).texts).toHaveLength(1);
    expect(overlaysAt(tl, 5).texts).toHaveLength(0);
    const t2 = tlOk({ captions: [{ id: 'c1', text: 'a', from: 1, to: 4 }, { id: 'c2', text: 'b', from: 1, to: 4 }] });
    expect(captionAt(t2, 2)?.text).toBe('b');
  });

  it('payload job = photoId + salinan-dalam timeline (mutasi payload tak menyentuh asli)', () => {
    const tl = tlOk();
    const pl = veditJobPayload(tl);
    expect(pl.photoId).toBe('src-1');
    expect(pl.timeline.v).toBe(VEDIT_SCHEMA_VERSION);
    (pl.timeline as { trim: { to: number } }).trim.to = 99;
    expect(tl.trim.to).toBe(10);
  });

  it('default: watermark nyala, trim diklem ke durasi & plafon 5 menit', () => {
    const d = defaultVeditTimeline('p1', 90, 'Yayasan OCAMI');
    expect(d.watermark).toBe(true);
    expect(d.watermarkText).toBe('Yayasan OCAMI');
    expect(d.trim).toEqual({ from: 0, to: 90 });
    expect(defaultVeditTimeline('p1', 99999, 'x').trim.to).toBe(300);
    expect(defaultVeditTimeline('p1', 0.2, 'x').trim.to).toBeGreaterThanOrEqual(1);
  });

  it('heartbeat node & klaim basi (kontrak TTL fase 2)', () => {
    const t = 1_000_000;
    expect(veditNodeOnline(t - VEDIT_NODE_TTL_MS + 1, t)).toBe(true);
    expect(veditNodeOnline(t - VEDIT_NODE_TTL_MS, t)).toBe(false);
    expect(veditClaimStale(t - 31 * 60_000, t)).toBe(true);
    expect(veditClaimStale(t - 29 * 60_000, t)).toBe(false);
  });

  it('timelineJson: string JSON; terlalu besar melempar', () => {
    expect(typeof timelineJson(tlOk())).toBe('string');
    const huge = { ...tlOk(), watermarkText: 'x'.repeat(70_000) };
    expect(() => timelineJson(huge as VeditTimeline)).toThrow();
  });
});

describe('R109 — antrean render server: rute worker (kontrak jalur fase 2)', () => {
  const ROUTES = [
    'POST /api/vedit/jobs',
    'GET /api/vedit/jobs',
    'GET /api/vedit/jobs/:id',
    'POST /api/vedit/jobs/:id/cancel',
    'GET /api/vedit/nodes',
    'POST /api/vedit/nodes/:id/heartbeat',
    'POST /api/vedit/jobs/:id/claim',
    'POST /api/vedit/jobs/:id/result',
  ];
  it('semua rute terdaftar & polanya cocok dengan jalur sesungguhnya', () => {
    for (const r of ROUTES) {
      const [m, p] = r.split(' ');
      const hit = veditRoutes.find((x) => x.method === m && x.pattern.test(p));
      expect(hit, r).toBeTruthy();
    }
    expect(veditRoutes.length).toBe(ROUTES.length);
  });

  // D1 palsu — cukup untuk jalur agen node (tanpa sesi staff)
  function fakeDB() {
    const stmts: { sql: string; args: unknown[] }[] = [];
    const mk = (sql: string): Record<string, unknown> => ({
      bind: (...args: unknown[]) => { stmts.push({ sql, args }); return mk(sql); },
      first: async () => null,
      run: async () => ({ meta: { changes: 0 } }),
      all: async () => ({ results: [] }),
    });
    return { stmts, db: { prepare: (s: string) => mk(s), batch: async () => undefined } };
  }
  const KEY = 'k'.repeat(24);
  const call = async (path: string, body?: unknown) => {
    const { db, stmts } = fakeDB();
    const req = new Request(`https://app.test${path}`, {
      method: 'POST',
      headers: { 'x-node-key': KEY, 'content-type': 'application/json' },
      body: body === undefined ? undefined : JSON.stringify(body),
    });
    const hit = veditRoutes.find((x) => x.method === 'POST' && x.pattern.test(path));
    if (!hit) throw new Error('rute tidak ditemukan: ' + path);
    const m = hit.pattern.exec(path);
    const res = await hit.handler({ req, env: { DB: db, RENDER_NODE_KEYS: KEY } as never, ctx: {} as never, url: new URL(`https://app.test${path}`), params: m?.groups ?? {} });
    return { stmts, res };
  };

  it('heartbeat node: upsert label+caps+last_seen, TTL dibalas', async () => {
    const { res, stmts } = await call('/api/vedit/nodes/pc-media/heartbeat', { label: 'PC Media', caps: ['ffmpeg', 'remotion'] });
    const j = await res.json() as { ok: boolean; ttlMs: number };
    expect(j.ok).toBe(true);
    expect(j.ttlMs).toBe(VEDIT_NODE_TTL_MS);
    expect(stmts[0]!.sql).toContain('INSERT INTO vedit_nodes');
    expect(stmts[0]!.args[0]).toBe('pc-media');
    expect(String(stmts[0]!.args[1])).toBe('PC Media');
    expect(JSON.parse(String(stmts[0]!.args[2]))).toEqual(['ffmpeg', 'remotion']);
  });

  it('kunci node salah → 401; antrean kosong → pending:false', async () => {
    const bad = new Request('https://app.test/api/vedit/nodes/x/heartbeat', { method: 'POST', headers: { 'x-node-key': 'pendek' } });
    const hit = veditRoutes.find((x) => x.method === 'POST' && x.pattern.test('/api/vedit/nodes/x/heartbeat'))!;
    await expect(hit.handler({ req: bad, env: { DB: fakeDB().db, RENDER_NODE_KEYS: KEY } as never, ctx: {} as never, url: new URL('https://app.test/x'), params: { id: 'x' } })).rejects.toThrow();
    const { res } = await call('/api/vedit/jobs/next/claim');
    const j = await res.json() as { pending: boolean };
    expect(j.pending).toBe(false);
  });
});

