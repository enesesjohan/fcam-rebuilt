import type { Env } from './env';
import { mediaHealthy, mediaPut, mediaHead } from './mediastore';

/** Pemulihan berkas darurat (R2 → gudang VPS): dipicu otomatis (aplikasi dibuka
 *  staf / cron harian) dan manual dari halaman admin. Satu proses pada satu waktu;
 *  hanya jalan bila gudang sehat; ukuran diverifikasi SEBELUM salinan darurat dihapus. */

const EMERG_PREFIX = 'emerg:';
const BATCH = 8;

let running = false;
let lastRun = 0;

export function recoveryStatus(): { running: boolean; lastRunAt: number } {
  return { running, lastRunAt: lastRun };
}

/** Hitung berkas di cadangan darurat (maks dihitung 2000; lebih dari itu dilaporkan 'more'). */
export async function countEmergency(env: Env): Promise<{ count: number; more: boolean }> {
  let n = 0;
  let cursor: string | undefined;
  let page = await env.PHOTOS.list({ prefix: EMERG_PREFIX, limit: 500, cursor });
  n += page.objects.length;
  while (page.truncated && n < 2000) {
    cursor = page.cursor;
    page = await env.PHOTOS.list({ prefix: EMERG_PREFIX, limit: 500, cursor });
    n += page.objects.length;
  }
  return { count: n, more: page.truncated };
}

export async function runRecovery(env: Env, force = false): Promise<{ done: number; failed: number; remaining: number; note?: string }> {
  const now = Date.now();
  if (running) return { done: 0, failed: 0, remaining: -1, note: 'sudah berjalan' };
  if (!force && now - lastRun < 5 * 60_000) return { done: 0, failed: 0, remaining: -1, note: 'jeda 5 menit' };
  if (!(await mediaHealthy(env, true))) return { done: 0, failed: 0, remaining: -1, note: 'gudang belum sehat' };

  running = true;
  let done = 0, failed = 0, aborted = false;
  try {
    let cursor: string | undefined;
    let page = await env.PHOTOS.list({ prefix: EMERG_PREFIX, limit: BATCH, cursor });
    while (true) {
      for (const obj of page.objects) {
        try {
          const got = await env.PHOTOS.get(obj.key);
          const buf = got ? await got.arrayBuffer() : null;
          if (!buf) { failed++; continue; }
          const destKey = obj.key.slice(EMERG_PREFIX.length);
          await mediaPut(env, destKey, buf, obj.httpMetadata?.contentType ?? 'application/octet-stream');
          const head = await mediaHead(env, destKey);
          if (!head.ok || head.size !== buf.byteLength) { failed++; continue; } // verifikasi gagal: salinan darurat DIPERTAHANKAN
          await env.PHOTOS.delete(obj.key); // dihapus HANYA setelah verifikasi
          // R103: blob kini di gudang — catat lokasinya di D1 (ikon galeri ✓✓/server
          // berganti otomatis via feed). Kunci part (.cN/.cst) tak pernah cocok
          // dengan r2_key foto → UPDATE no-op aman.
          await env.DB.prepare("UPDATE photos SET media_dest='vps' WHERE r2_key=?1").bind(destKey).run().catch(() => {});
          done++;
        } catch { failed++; }
        if (!(await mediaHealthy(env))) { aborted = true; break; } // gudang drop di tengah jalan: berhenti
      }
      if (aborted || !page.truncated) break;
      cursor = page.cursor;
      page = await env.PHOTOS.list({ prefix: EMERG_PREFIX, limit: BATCH, cursor });
    }
    lastRun = Date.now();
    const rem = await countEmergency(env);
    return { done, failed, remaining: aborted ? -1 : rem.count };
  } finally {
    running = false;
  }
}
