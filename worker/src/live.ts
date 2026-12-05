import { requireAuth, requireWriteAuth } from './auth'; // R63: + requireWriteAuth (gerbang perangkat)
import { HttpError, json, now, readJson, route } from './util';
import type { Env } from './env';

// R53: live view (remote viewfinder) — backend semi real-time.
// Arsitektur: 1 workspace = 1 sesi live (mengikuti pola Remote shutter R14:
// HP penyiara & laptop pengendali masuk workspace yang sama, tanpa kode pairing).
//   1. WebRTC P2P: offer/answer/ICE ditukarkan lewat bus live_signals (polling
//      D1, konsum-sekali & atomik). Setelah jabat tangan, video mengalir
//      LANGSUNG antar perangkat (LAN/internet) — tidak melewati Cloudflare.
//   2. Fallback "CCTV jadul": bila P2P gagal (NAT ketat/jaringan lambat), HP
//      menyalurkan JPEG kecil berkala ke live_state.snapshot; laptop mem-poll.
//      Hint laju (kind 'rate') dari laptop mengatur interval dorong snapshot.
// Hemat tulis D1: detak jantung poll ditulis maksimal 1x per TOUCH_MIN_MS;
// baris sinyal terkonsumsi & kedaluwarsa dipangkas inkremental di setiap kirim.

const ALIVE_MS = 15_000;      // dianggap hidup bila terlihat < 15 detik lalu
const TOUCH_MIN_MS = 4_000;   // detak jantung maks 1x per 4 detik (hemat kuota tulis D1)
const SIGNAL_MAX = 65_536;    // muatan sinyal (SDP/kandidat ICE) maks 64 KB
const SNAPSHOT_MAX = 180_000; // data URL snapshot maks 180 KB (di bawah batas readJson 200 KB)
const SIGNAL_TTL = 10 * 60_000; // sinyal tak terbaca > 10 menit = hangus
const KINDS = new Set(['offer', 'answer', 'ice', 'rate', 'bye']);

const normRole = (s: unknown): 'hp' | 'pc' | '' => (s === 'hp' || s === 'pc' ? s : '');

/** Upsert kehadiran peran (selalu tulis — dipakai hello & kirim sinyal, frekuensi rendah). */
async function upsertSeen(env: Env, accountId: string, role: 'hp' | 'pc', t: number): Promise<void> {
  await env.DB.prepare(
    `INSERT INTO live_state(account_id,hp_seen,pc_seen,updated_at) VALUES(?1,?2,?3,?4)
     ON CONFLICT(account_id) DO UPDATE SET
       hp_seen = CASE WHEN ?2 > 0 THEN ?2 ELSE live_state.hp_seen END,
       pc_seen = CASE WHEN ?3 > 0 THEN ?3 ELSE live_state.pc_seen END,
       updated_at = ?4`,
  ).bind(accountId, role === 'hp' ? t : 0, role === 'pc' ? t : 0, t).run();
}

/** Detak jantung hemat: hanya menulis bila catatan terakhir lebih tua dari TOUCH_MIN_MS. */
async function touchSeen(env: Env, accountId: string, role: 'hp' | 'pc', t: number): Promise<void> {
  const col = role === 'hp' ? 'hp_seen' : 'pc_seen';
  await env.DB.prepare(`UPDATE live_state SET ${col}=?2, updated_at=?3 WHERE account_id=?1 AND ${col} < ?4`)
    .bind(accountId, t, t, t - TOUCH_MIN_MS).run().catch(() => {});
}

async function readState(env: Env, accountId: string, t: number) {
  const row = await env.DB.prepare('SELECT hp_seen,pc_seen,snapshot_ts FROM live_state WHERE account_id=?1')
    .bind(accountId).first<{ hp_seen: number; pc_seen: number; snapshot_ts: number }>();
  return {
    hp_alive: !!row && t - row.hp_seen < ALIVE_MS,
    pc_alive: !!row && t - row.pc_seen < ALIVE_MS,
    snapshot_ts: row?.snapshot_ts ?? 0,
  };
}

export const liveRoutes = [
  // HP masuk mode siar / laptop membuka ruang kendali: daftar diri + lihat kehadiran.
  route('POST', '/api/live/hello', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const role = normRole((await readJson<{ role?: string }>(c.req)).role);
    if (!role) throw new HttpError(400, 'invalid_role', 'Peran harus hp atau pc.');
    const t = now();
    await upsertSeen(c.env, a.id, role, t);
    return json({ ok: true, ...(await readState(c.env, a.id, t)) });
  }),

  // Kirim sinyal (offer/answer/ice/rate/bye) ke peran seberang via bus D1.
  route('POST', '/api/live/signal', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const b = await readJson<{ role?: string; kind?: string; payload?: string }>(c.req);
    const role = normRole(b.role);
    const kind = typeof b.kind === 'string' ? b.kind : '';
    if (!role) throw new HttpError(400, 'invalid_role', 'Peran harus hp atau pc.');
    if (!KINDS.has(kind)) throw new HttpError(400, 'invalid_kind', 'Jenis sinyal tidak dikenal.');
    const payload = typeof b.payload === 'string' ? b.payload : '{}';
    if (payload.length > SIGNAL_MAX) throw new HttpError(413, 'payload_too_large', 'Muatan sinyal terlalu besar.');
    const t = now();
    await c.env.DB.batch([
      c.env.DB.prepare('INSERT INTO live_signals(account_id,from_role,kind,payload,created_at) VALUES(?1,?2,?3,?4,?5)')
        .bind(a.id, role, kind, payload, t),
      // Pemangkasan inkremental: baris terkonsumsi & kedaluwarsa untuk workspace ini ikut terangkat.
      c.env.DB.prepare('DELETE FROM live_signals WHERE account_id=?1 AND (consumed=1 OR created_at<?2)')
        .bind(a.id, t - SIGNAL_TTL),
      upsertSeenStmt(c.env, a.id, role, t),
    ]);
    return json({ ok: true });
  }),

  // Polling bus sinyal: klaim pesan dari peran SEBERANG (konsum-sekali, atomik
  // via UPDATE ... RETURNING — dua poll bersamaan tak pernah mengklaim baris sama),
  // sekalian detak jantung + status kehadiran (utk indikator "HP / laptop terhubung").
  route('GET', '/api/live/signal', async (c) => {
    const a = await requireAuth(c);
    const role = normRole(c.url.searchParams.get('role'));
    if (!role) throw new HttpError(400, 'invalid_role', 'Peran harus hp atau pc.');
    const t = now();
    const claimed = await c.env.DB.prepare(
      `UPDATE live_signals SET consumed=1
         WHERE account_id=?1 AND consumed=0 AND from_role<>?2
           AND id IN (SELECT id FROM live_signals
                        WHERE account_id=?1 AND consumed=0 AND from_role<>?2
                        ORDER BY id LIMIT 20)
         RETURNING id, kind, payload`,
    ).bind(a.id, role).all<{ id: number; kind: string; payload: string }>();
    const messages = (claimed.results ?? []).map((r) => ({ id: r.id, kind: r.kind, payload: r.payload }));
    await touchSeen(c.env, a.id, role, t);
    return json({ messages, ...(await readState(c.env, a.id, t)) });
  }),

  // Mode fallback: HP mendorong JPEG kecil (data URL) sebagai "frame CCTV terakhir".
  route('POST', '/api/live/snapshot', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const b = await readJson<{ data?: string }>(c.req);
    const data = typeof b.data === 'string' ? b.data : '';
    if (!data.startsWith('data:image/') || data.length > SNAPSHOT_MAX)
      throw new HttpError(400, 'invalid_snapshot', 'Snapshot harus data URL gambar (maks 180 KB).');
    const t = now();
    await c.env.DB.prepare(
      `INSERT INTO live_state(account_id,hp_seen,snapshot,snapshot_ts,updated_at) VALUES(?1,?2,?3,?4,?5)
       ON CONFLICT(account_id) DO UPDATE SET hp_seen=?2, snapshot=?3, snapshot_ts=?4, updated_at=?5`,
    ).bind(a.id, t, data, t, t).run();
    return json({ ok: true });
  }),

  // Mode fallback: laptop mem-poll frame terakhir (sekaligus detak jantung laptop).
  route('GET', '/api/live/snapshot', async (c) => {
    const a = await requireAuth(c);
    const t = now();
    const row = await c.env.DB.prepare('SELECT snapshot,snapshot_ts,hp_seen,pc_seen FROM live_state WHERE account_id=?1')
      .bind(a.id).first<{ snapshot: string; snapshot_ts: number; hp_seen: number; pc_seen: number }>();
    if (row) await touchSeen(c.env, a.id, 'pc', t);
    return json({
      ts: row?.snapshot_ts ?? 0,
      data: row?.snapshot ?? '',
      hp_alive: !!row && t - row.hp_seen < ALIVE_MS,
      pc_alive: !!row && t - row.pc_seen < ALIVE_MS,
    });
  }),

  // Perangkat keluar dari sesi: bersihkan seluruh keadaan live workspace ini.
  route('POST', '/api/live/bye', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    await c.env.DB.batch([
      c.env.DB.prepare('DELETE FROM live_signals WHERE account_id=?1').bind(a.id),
      c.env.DB.prepare('DELETE FROM live_state WHERE account_id=?1').bind(a.id),
    ]);
    return json({ ok: true });
  }),
];

/** Versi prepared-statement dari upsertSeen (untuk digabung ke dalam batch D1). */
function upsertSeenStmt(env: Env, accountId: string, role: 'hp' | 'pc', t: number) {
  return env.DB.prepare(
    `INSERT INTO live_state(account_id,hp_seen,pc_seen,updated_at) VALUES(?1,?2,?3,?4)
     ON CONFLICT(account_id) DO UPDATE SET
       hp_seen = CASE WHEN ?2 > 0 THEN ?2 ELSE live_state.hp_seen END,
       pc_seen = CASE WHEN ?3 > 0 THEN ?3 ELSE live_state.pc_seen END,
       updated_at = ?4`,
  ).bind(accountId, role === 'hp' ? t : 0, role === 'pc' ? t : 0, t);
}
