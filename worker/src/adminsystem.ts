import { requireAdmin } from './admin';
import { json, route } from './util';
import { mediaHealthy, mediaConfigured } from './mediastore';
import { runRecovery, recoveryStatus, countEmergency } from './recovery';

export const adminSystemRoutes = [
  // Status untuk papan kendali admin: kesehatan gudang + jumlah berkas darurat.
  route('GET', '/api/admin/system', async (c) => {
    await requireAdmin(c);
    const healthy = mediaConfigured(c.env) ? await mediaHealthy(c.env) : null;
    const em = await countEmergency(c.env).catch(() => ({ count: 0, more: false }));
    return json({
      warehouse: healthy === null ? 'unknown' : healthy ? 'ok' : 'down',
      emergencyCount: em.count,
      emergencyMore: em.more,
      recovery: recoveryStatus(),
    });
  }),

  // Pemicu manual: "Pulihkan sekarang" dari halaman admin.
  route('POST', '/api/admin/recovery', async (c) => {
    await requireAdmin(c);
    const r = await runRecovery(c.env, true);
    return json(r);
  }),
];
