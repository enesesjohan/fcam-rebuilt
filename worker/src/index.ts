import type { Env } from './env';
import { authRoutes } from './auth';
import { adminRoutes } from './admin';
import { adminSystemRoutes } from './adminsystem';
import { adminMediaRoutes } from './adminmedia'; // R64: super admin lintas workspace
import { brandingRoutes } from './branding';
import { dataRoutes } from './data';
import { folderRoutes } from './folders'; // R22: folder galeri
import { copyRoutes } from './photocopy'; // R23: salin/tempel fisik
import { modelRoutes } from './models'; // R24: hosting model cutout
import { uploadRoutes } from './uploads';
import { syncRoutes } from './sync';
import { shutterRoutes } from './shutter';
import { liveRoutes } from './live'; // R53: live view (remote viewfinder)
import { veditRoutes } from './vedit'; // R109: Studio video — antrean render server (fase 2) + node + heartbeat
import { handleMedia } from './media';
import { runRecovery, recoveryStatus } from './recovery';
import { mediaHealthy, mediaConfigured } from './mediastore';
import { HttpError, Route, json } from './util';
import { nativeCors, addCors } from './cors'; // R74: CORS shell native (APK)

// Urutan penting: syncRoutes & copyRoutes sebelum dataRoutes (GET /api/photos/changes,
// POST /api/photos/copy vs /api/photos/:id).
const routes: Route[] = [...authRoutes, ...adminRoutes, ...adminSystemRoutes, ...adminMediaRoutes, ...brandingRoutes, ...shutterRoutes, ...liveRoutes, ...veditRoutes, ...syncRoutes, ...copyRoutes, ...dataRoutes, ...folderRoutes, ...modelRoutes, ...uploadRoutes]; // R24; R53: +liveRoutes; R64: +adminMediaRoutes; R109: +veditRoutes

export default {
  async fetch(req: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
    const url = new URL(req.url);
    if (url.pathname.startsWith('/api/')) {
      // R74: CORS shell native — pra-terbang OPTIONS dijawab di sini (tak ada
      // rute OPTIONS), dan setiap jawaban (termasuk error) ditempeli header.
      const cors = nativeCors(req);
      if (cors && req.method === 'OPTIONS') {
        return new Response(null, {
          status: 204,
          headers: {
            ...cors,
            'access-control-allow-methods': 'GET,POST,PUT,PATCH,DELETE,OPTIONS',
            'access-control-allow-headers': 'content-type',
            'access-control-max-age': '86400',
          },
        });
      }
      try {
        // Pemicu pemulihan otomatis: setiap GET /api/photos/changes (aplikasi dibuka staf).
        if (req.method === 'GET' && url.pathname === '/api/photos/changes' && mediaConfigured(env)) {
          ctx.waitUntil(runRecovery(env).catch(() => {}));
        }
        // Status sistem (publik ringan) — dipakai alat ukur & papan kendali.
        if (req.method === 'GET' && url.pathname === '/api/system/status') {
          const healthy = mediaConfigured(env) ? await mediaHealthy(env) : null;
          return addCors(cors, json({
            warehouse: healthy === null ? 'unknown' : healthy ? 'ok' : 'down',
            recovery: recoveryStatus(),
          }));
        }
        let pathMatched = false;
        for (const r of routes) {
          const m = r.pattern.exec(url.pathname);
          if (!m) continue;
          pathMatched = true;
          if (r.method !== req.method) continue;
          return addCors(cors, await r.handler({ req, env, ctx, url, params: m.groups ?? {} }));
        }
        throw pathMatched ? new HttpError(405, 'method_not_allowed', 'Metode tidak diizinkan.') : new HttpError(404, 'not_found', 'Endpoint tidak ditemukan.');
      } catch (e) {
        if (e instanceof HttpError) return addCors(cors, json({ error: { code: e.code, message: e.message, ...(e.extra ?? {}) } }, e.status, e.headers));
        console.error('unhandled', e instanceof Error ? e.message : 'unknown');
        return addCors(cors, json({ error: { code: 'internal', message: 'Terjadi kesalahan pada server.' } }, 500));
      }
    }
    if (url.pathname.startsWith('/media/')) {
      try { return await handleMedia(req, env, url); }
      catch (e) {
        console.error('media error', e instanceof Error ? e.message : 'unknown');
        return new Response('Internal Server Error', { status: 500 });
      }
    }
    if (url.pathname === '/admin') {
      return env.ASSETS.fetch(new Request(new URL('/admin.html', url.origin), req));
    }
    return env.ASSETS.fetch(req);
  },

  // Perawatan harian otomatis — pengganti timer VPS yang dimatikan.
  // Cron: 03:43 WIB setiap hari (20:43 UTC). Jalan walau VPS sedang mati.
  async scheduled(controller: ScheduledController, env: Env, ctx: ExecutionContext): Promise<void> {
    const t = Date.now();
    // 1) Lepaskan kuota reservasi kedaluwarsa (idempoten).
    await env.DB.batch([
      env.DB.prepare(
        "UPDATE accounts SET reserved_bytes = MAX(0, reserved_bytes - (SELECT COALESCE(SUM(r.reserved_size),0) FROM upload_reservations r WHERE r.account_id = accounts.id AND r.status IN ('pending','uploaded') AND r.expires_at < ?1))",
      ).bind(t),
      env.DB.prepare("UPDATE upload_reservations SET status='expired' WHERE status IN ('pending','uploaded') AND expires_at < ?1").bind(t),
      // R53: pangkas perintah jepret kedaluwarsa (sekaligus membebaskan blob precap).
      env.DB.prepare('DELETE FROM shutter_commands WHERE expires_at < ?1').bind(t),
    ]).catch(() => {});
    // 2) Pangkas log sinkronisasi (simpan hanya baris terbaru per foto).
    await env.DB.prepare(
      'DELETE FROM photo_changes WHERE seq NOT IN (SELECT MAX(seq) FROM photo_changes GROUP BY account_id, photo_id)',
    ).run().catch(() => {});
    // 3) Pulihkan berkas darurat ke gudang (hanya bila gudang sehat).
    if (mediaConfigured(env)) await runRecovery(env, true).catch(() => {});
    // 4) R53: perawatan sesi live — sinyal tua dipangkas, blob snapshot mengendap dibebaskan.
    await env.DB.batch([
      env.DB.prepare('DELETE FROM live_signals WHERE created_at < ?1').bind(t - 3_600_000),
      env.DB.prepare("UPDATE live_state SET snapshot='' WHERE snapshot<>'' AND updated_at < ?1").bind(t - 3_600_000),
    ]).catch(() => {});
  },
} satisfies ExportedHandler<Env>;
