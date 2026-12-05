// =====================================================================
// R92 — entry pembungkus (wrapper). Menangani /smart + /api/admin/smart/*
// lewat modul smart.ts, lalu meneruskan SEMUA permintaan lain (termasuk
// cron "scheduled") ke entry asli main.ts — main.ts tidak diubah.
// Dipasang dengan mengarahkan "main" di wrangler.jsonc ke file ini.
// =====================================================================
import * as mainMod from './main';
import { handleSmart } from './smart';

const m: any = mainMod as any;

// deteksi bentuk entry asli: default object {fetch,...} | default function | named export
let mainRef: any = null;
if (m && m.default) {
  const d = m.default;
  if (typeof d === 'function') mainRef = { fetch: d };
  else if (d && typeof d === 'object' && typeof d.fetch === 'function') mainRef = d;
}
if (!mainRef && typeof m.fetch === 'function') mainRef = m;

function isSmartPath(p: string): boolean {
  return p === '/smart' || p === '/smart/' || p === '/api/admin/smart/' || p.indexOf('/api/admin/smart/') === 0;
}

async function smartEntryFetch(request: Request, env: any, ctx: any): Promise<Response> {
  let p = '';
  try {
    p = new URL(request.url).pathname;
  } catch {
    p = '';
  }
  if (isSmartPath(p)) {
    try {
      const res = await handleSmart(request, env, ctx);
      if (res) return res;
    } catch (e: any) {
      return new Response('smart module error: ' + (e && e.message ? e.message : String(e)), {
        status: 500,
        headers: { 'content-type': 'text/plain; charset=utf-8' },
      });
    }
  }
  if (mainRef && typeof mainRef.fetch === 'function') return mainRef.fetch(request, env, ctx);
  return new Response('Entry utama tidak terdeteksi oleh r92. Jalankan: bash /root/r92-revert.sh', {
    status: 500,
    headers: { 'content-type': 'text/plain; charset=utf-8' },
  });
}

const entry: any = { fetch: smartEntryFetch };
if (mainRef && typeof mainRef.scheduled === 'function') {
  entry.scheduled = function (event: any, env: any, ctx: any): any {
    return mainRef.scheduled(event, env, ctx);
  };
}
// teruskan handler lain bila ada (queue, test, tail, dll.)
if (mainRef) {
  const keys = Object.keys(mainRef);
  for (let i = 0; i < keys.length; i++) {
    const k = keys[i];
    if (k !== 'fetch' && k !== 'scheduled' && entry[k] === undefined && typeof mainRef[k] === 'function') entry[k] = mainRef[k];
  }
}
export default entry;
