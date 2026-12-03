// R109 — STUDIO VIDEO, SISI SERVER: antrean render (fase 2) + daftar node
// render yayasan + heartbeat. Jalannya DISIAPKAN dari fase 1 ("render di HP"):
//   * POST /api/vedit/jobs         — staff (HP) memasukkan timeline ke antrean;
//   * GET  /api/vedit/jobs[/:id]   — status/polling job milik sendiri;
//   * POST /api/vedit/jobs/:id/cancel — batalkan selagi masih mengantre;
//   * GET  /api/vedit/nodes        — daftar node + badge online/offline
//                                    (heartbeat < 3 menit = online);
// KONTRAK AGEN NODE (dipakai fase 2 oleh agent di ThinkPad/ThinkCentre/PC
// media — kunci lewat header x-node-key, daftar di env RENDER_NODE_KEYS):
//   * POST /api/vedit/nodes/:id/heartbeat — absen berkala {label, caps[]};
//   * POST /api/vedit/jobs/:id/claim      — tarik job antrean tertua →
//     'claimed' (klaim basi >30 mnt otomatis dikembalikan ke antrean);
//   * POST /api/vedit/jobs/:id/result     — laporkan hasil/done|failed.
// HP tidak pernah bicara langsung ke sekolah; node menarik job lewat koneksi
// keluar — persis pola sinkronisasi unggahan (tidak ada port dibuka).
import { requireAuth, requireWriteAuth } from './auth';
import { HttpError, json, now, readJson, route, uuid } from './util';
import {
  timelineJson, validateVeditTimeline, veditNodeOnline,
  VEDIT_CLAIM_STALE_MS, VEDIT_NODE_TTL_MS,
} from '../../shared/vedit';

/** Jumlah job yang sama-sama menunggu di antrean per account (pagar ramah). */
const MAX_QUEUED_PER_ACCOUNT = 20;
/** Baris job yang dianggap basi (ditampilkan sebagai job lama). */
const JOB_KEEP_MS = 7 * 24 * 3_600_000;

interface JobRow {
  id: string; account_id: string; photo_id: string; timeline: string;
  status: 'queued' | 'claimed' | 'running' | 'done' | 'failed' | 'cancelled';
  node_id: string | null; result_photo_id: string | null; error: string | null;
  created_at: number; updated_at: number;
}
interface NodeRow { node_id: string; label: string; caps: string; last_seen: number }

const jobInfo = (r: JobRow) => ({
  id: r.id, photoId: r.photo_id, status: r.status,
  resultPhotoId: r.result_photo_id, error: r.error,
  createdAt: r.created_at, updatedAt: r.updated_at,
});

/** Kunci node sah? (env RENDER_NODE_KEYS = daftar koma; fase 2 dipasang
 *  sebagai secret worker — tidak pernah dikirim ke klien.) */
function nodeKeyOk(req: Request, env: { RENDER_NODE_KEYS?: string }): boolean {
  const key = req.headers.get('x-node-key') ?? '';
  const list = (env.RENDER_NODE_KEYS ?? '').split(',').map((s) => s.trim()).filter(Boolean);
  return key.length >= 16 && list.includes(key);
}

/** Klaim basi → kembalikan ke antrean (idempoten; dipanggil sebelum claim
 *  dan saat listing — "setengah masakan dibuang, order diulang").
 *  Batas basi memakai konstanta kontrak bersama (VEDIT_CLAIM_STALE_MS). */
async function reclaimStale(env: { DB: D1Database }, t: number): Promise<void> {
  await env.DB.prepare(
    "UPDATE vedit_jobs SET status='queued', node_id=NULL, updated_at=?1 WHERE status IN ('claimed','running') AND updated_at < ?2",
  ).bind(t, t - VEDIT_CLAIM_STALE_MS).run().catch(() => {});
}

export const veditRoutes = [
  // ---- SISI STAFF (HP / aplikasi) ----
  route('POST', '/api/vedit/jobs', async (c) => {
    const a = await requireWriteAuth(c);
    await reclaimStale(c.env, now());
    const b = await readJson<{ photoId?: string; timeline?: unknown }>(c.req);
    const photoId = typeof b.photoId === 'string' ? b.photoId : '';
    if (!photoId) throw new HttpError(400, 'invalid_photo', 'ID media sumber wajib.');
    const check = validateVeditTimeline(b.timeline, null);
    if (!check.ok) throw new HttpError(400, 'invalid_timeline', check.error);
    const t = now();
    const n = await c.env.DB.prepare(
      "SELECT COUNT(*) AS n FROM vedit_jobs WHERE account_id=?1 AND status='queued'",
    ).bind(a.id).first<{ n: number }>();
    if ((n?.n ?? 0) >= MAX_QUEUED_PER_ACCOUNT)
      throw new HttpError(429, 'too_many_jobs', `Antrean penuh (maks ${MAX_QUEUED_PER_ACCOUNT} job menunggu). Tunggu hasil yang lain dulu.`);
    const row: JobRow = {
      id: uuid(), account_id: a.id, photo_id: photoId,
      timeline: timelineJson(b.timeline as never), status: 'queued',
      node_id: null, result_photo_id: null, error: null,
      created_at: t, updated_at: t,
    } as unknown as JobRow;
    await c.env.DB.prepare(
      'INSERT INTO vedit_jobs(id,account_id,photo_id,device_id,timeline,format,status,node_id,result_photo_id,error,created_at,updated_at) VALUES(?1,?2,?3,?4,?5,\'mp4\',?6,NULL,NULL,NULL,?7,?7)',
    ).bind(row.id, a.id, photoId, (a as { deviceId?: string }).deviceId ?? null, row.timeline, row.status, t).run();
    return json({ job: jobInfo(row) });
  }),

  route('GET', '/api/vedit/jobs', async (c) => {
    const a = await requireAuth(c);
    await reclaimStale(c.env, now());
    const t = now();
    const rows = await c.env.DB.prepare(
      'SELECT * FROM vedit_jobs WHERE account_id=?1 AND created_at > ?2 ORDER BY created_at DESC LIMIT 20',
    ).bind(a.id, t - JOB_KEEP_MS).all<JobRow>();
    return json({ jobs: (rows.results ?? []).map(jobInfo) });
  }),

  route('GET', '/api/vedit/jobs/:id', async (c) => {
    const a = await requireAuth(c);
    await reclaimStale(c.env, now());
    const row = await c.env.DB.prepare(
      'SELECT * FROM vedit_jobs WHERE id=?1 AND account_id=?2',
    ).bind(c.params.id, a.id).first<JobRow>();
    if (!row) throw new HttpError(404, 'not_found', 'Job tidak ditemukan.');
    return json({ job: jobInfo(row) });
  }),

  route('POST', '/api/vedit/jobs/:id/cancel', async (c) => {
    const a = await requireWriteAuth(c);
    const r = await c.env.DB.prepare(
      "UPDATE vedit_jobs SET status='cancelled', updated_at=?3 WHERE id=?1 AND account_id=?2 AND status='queued'",
    ).bind(c.params.id, a.id, now()).run();
    if (r.meta.changes === 0)
      throw new HttpError(409, 'not_cancellable', 'Job sudah diambil node — tidak bisa dibatalkan.');
    return json({ ok: true });
  }),

  // ---- DAFTAR NODE (badge online/offline di Studio) ----
  route('GET', '/api/vedit/nodes', async (c) => {
    await requireAuth(c);
    const t = now();
    const rows = await c.env.DB.prepare(
      'SELECT * FROM vedit_nodes ORDER BY last_seen DESC LIMIT 50',
    ).all<NodeRow>();
    const nodes = (rows.results ?? []).map((n) => ({
      id: n.node_id, label: n.label,
      caps: (() => { try { return JSON.parse(n.caps) as string[]; } catch { return []; } })(),
      online: veditNodeOnline(n.last_seen, t),
      lastSeen: n.last_seen,
    }));
    return json({ nodes });
  }),

  // ---- KONTRAK AGEN NODE (fase 2; kunci x-node-key) ----
  route('POST', '/api/vedit/nodes/:id/heartbeat', async (c) => {
    if (!nodeKeyOk(c.req, c.env)) throw new HttpError(401, 'bad_node_key', 'Kunci node tidak sah.');
    const b = await readJson<{ label?: string; caps?: string[] }>(c.req).catch(() => ({ label: '', caps: [] as string[] }));
    const label = typeof b.label === 'string' && b.label.trim() ? b.label.trim().slice(0, 60) : c.params.id;
    const caps = Array.isArray(b.caps) ? b.caps.filter((x) => typeof x === 'string').slice(0, 8).map((x) => x.slice(0, 20)) : [];
    const t = now();
    await c.env.DB.prepare(
      'INSERT INTO vedit_nodes(node_id,label,caps,last_seen) VALUES(?1,?2,?3,?4) ON CONFLICT(node_id) DO UPDATE SET label=?2, caps=?3, last_seen=?4',
    ).bind(c.params.id.slice(0, 64), label, JSON.stringify(caps), t).run();
    return json({ ok: true, ttlMs: VEDIT_NODE_TTL_MS });
  }),

  route('POST', '/api/vedit/jobs/:id/claim', async (c) => {
    if (!nodeKeyOk(c.req, c.env)) throw new HttpError(401, 'bad_node_key', 'Kunci node tidak sah.');
    await reclaimStale(c.env, now());
    // :id = 'next' → tarik job ANTREAN TER TUA (sekaligus ditandai claimed).
    if (c.params.id === 'next') {
      const idOfNode = (c.req.headers.get('x-node-id') ?? 'node').replace(/[^0-9a-zA-Z-]/g, '').slice(0, 64) || 'node';
      const t = now();
      const row = await c.env.DB.prepare(
        "SELECT * FROM vedit_jobs WHERE status='queued' ORDER BY created_at ASC LIMIT 1",
      ).first<JobRow>();
      if (!row) return json({ pending: false });
      const r = await c.env.DB.prepare(
        "UPDATE vedit_jobs SET status='claimed', node_id=?2, updated_at=?3 WHERE id=?1 AND status='queued'",
      ).bind(row.id, idOfNode, t).run();
      if (r.meta.changes === 0) return json({ pending: false });
      return json({ pending: true, job: { id: row.id, photoId: row.photo_id, timeline: JSON.parse(row.timeline), format: 'mp4' } });
    }
    // :id job tertentu (klaim ulang setelah basi).
    const row = await c.env.DB.prepare('SELECT * FROM vedit_jobs WHERE id=?1').bind(c.params.id).first<JobRow>();
    if (!row || row.status !== 'queued') return json({ pending: false });
    const r = await c.env.DB.prepare(
      "UPDATE vedit_jobs SET status='claimed', node_id=?2, updated_at=?3 WHERE id=?1 AND status='queued'",
    ).bind(row.id, (c.req.headers.get('x-node-id') ?? 'node').replace(/[^0-9a-zA-Z-]/g, '').slice(0, 64) || 'node', now()).run();
    if (r.meta.changes === 0) return json({ pending: false });
    return json({ pending: true, job: { id: row.id, photoId: row.photo_id, timeline: JSON.parse(row.timeline), format: 'mp4' } });
  }),

  route('POST', '/api/vedit/jobs/:id/result', async (c) => {
    if (!nodeKeyOk(c.req, c.env)) throw new HttpError(401, 'bad_node_key', 'Kunci node tidak sah.');
    const b = await readJson<{ ok?: boolean; resultPhotoId?: string; error?: string }>(c.req);
    const okFlag = b.ok !== false;
    const resultPhotoId = typeof b.resultPhotoId === 'string' ? b.resultPhotoId.slice(0, 64) : null;
    const err = typeof b.error === 'string' ? b.error.slice(0, 400) : null;
    const r = await c.env.DB.prepare(
      okFlag
        ? "UPDATE vedit_jobs SET status='done', result_photo_id=?2, updated_at=?3 WHERE id=?1 AND status IN ('claimed','running')"
        : "UPDATE vedit_jobs SET status='failed', error=?2, updated_at=?3 WHERE id=?1 AND status IN ('claimed','running')",
    ).bind(c.params.id, okFlag ? resultPhotoId : err, now()).run();
    if (r.meta.changes === 0) throw new HttpError(409, 'not_claimed', 'Job tidak dalam keadaan diambil node.');
    return json({ ok: true });
  }),
];
