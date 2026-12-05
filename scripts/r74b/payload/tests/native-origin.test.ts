// R74b: uji lapisan kedua origin worker — akar bug APK #2 "Permintaan
// ditolak." (403 bad_origin) saat POST /api/auth/login dari shell native
// (WebView Capacitor, origin https://localhost). Lapisan CORS R74
// (worker/src/cors.ts) sudah benar sejak v2.71; lapisan CSRF ini kini juga
// mengizinkan PERSIS origin shell native — semua origin lain tetap ditolak.
import { describe, expect, it } from 'vitest';
import { assertSameOrigin } from '../worker/src/auth';
import type { Ctx } from '../worker/src/util';

const HOST = 'sekolah-lens-v2.lazismualfurqonlampung.workers.dev';

/** Ctx palsu — assertSameOrigin hanya membaca method, header origin,
 * url.host, dan env.ALLOWED_HOSTS; sisanya tak disentuh. */
function makeCtx(method: string, origin: string | null, allowedHosts = ''): Ctx {
  const url = new URL(`https://${HOST}/api/auth/login`);
  const headers = new Headers();
  if (origin !== null) headers.set('origin', origin);
  return {
    req: new Request(url, { method, headers }),
    env: { ALLOWED_HOSTS: allowedHosts } as unknown as Ctx['env'],
    ctx: {} as unknown as Ctx['ctx'],
    url,
    params: {},
  } as unknown as Ctx;
}

/** null = lolos; objek error = ditolak (bawa status/code/message). */
const cek = (c: Ctx): { status?: number; code?: string; message?: string } | null => {
  try { assertSameOrigin(c); return null; } catch (e) { return e as { status?: number; code?: string; message?: string }; }
};

describe('R74b assertSameOrigin — lapisan CSRF vs shell native', () => {
  it('POST dari origin native Android (https://localhost) DIIZINKAN — akar bug APK #2', () => {
    expect(cek(makeCtx('POST', 'https://localhost'))).toBeNull();
  });
  it('POST dari origin native iOS (capacitor://localhost) diizinkan', () => {
    expect(cek(makeCtx('POST', 'capacitor://localhost'))).toBeNull();
  });
  it('POST dari origin native warisan (http://localhost, ionic://localhost) diizinkan', () => {
    expect(cek(makeCtx('POST', 'http://localhost'))).toBeNull();
    expect(cek(makeCtx('POST', 'ionic://localhost'))).toBeNull();
  });
  it('POST same-origin (host worker sendiri) tetap diizinkan — jalur web tak berubah', () => {
    expect(cek(makeCtx('POST', `https://${HOST}`))).toBeNull();
  });
  it('POST dari origin ASING tetap ditolak 403 bad_origin (permukaan CSRF tak melebar)', () => {
    const e = cek(makeCtx('POST', 'https://evil.example'));
    expect(e?.status).toBe(403);
    expect(e?.code).toBe('bad_origin');
    expect(e?.message).toBe('Permintaan ditolak.');
  });
  it('POST TANPA Origin tetap ditolak (klien non-browser)', () => {
    expect(cek(makeCtx('POST', null))?.code).toBe('bad_origin');
  });
  it('POST dgn Origin tanpa host (about:blank) tetap ditolak', () => {
    expect(cek(makeCtx('POST', 'about:blank'))?.code).toBe('bad_origin');
  });
  it('GET/HEAD tetap BEBAS cek origin (perilaku lama terjaga)', () => {
    expect(cek(makeCtx('GET', 'https://evil.example'))).toBeNull();
    expect(cek(makeCtx('HEAD', null))).toBeNull();
  });
  it('ALLOWED_HOSTS tetap dihormati (origin kustom diizinkan, lainnya ditolak)', () => {
    expect(cek(makeCtx('POST', 'https://fcam.sekolah.id', 'fcam.sekolah.id'))).toBeNull();
    expect(cek(makeCtx('POST', 'https://bukan.fcam.sekolah.id', 'fcam.sekolah.id'))?.code).toBe('bad_origin');
  });
});
