// R74: uji konektivitas native — apiUrl()/apiCredentials() + FIX call().
// Latar laporan lapangan APK #1: login gagal dengan
// "Cannot read properties of null (reading 'gate')" karena jawaban 2xx
// non-JSON (server lokal Capacitor) dulu lolos sebagai `null` dari call()
// lalu dibaca .gate. Kini: ApiError 'network' berpesan ramah.
import { afterEach, describe, expect, it, vi } from 'vitest';
import { api, ApiError } from '../src/lib/api';
import { apiUrl, apiCredentials, isNativeApp, NATIVE_API_BASE } from '../src/lib/native';

const g = globalThis as { Capacitor?: { isNativePlatform: () => boolean } | undefined };

function capOn() { g.Capacitor = { isNativePlatform: () => true }; }
function capOff() { delete g.Capacitor; }

afterEach(() => {
  capOff();
  vi.unstubAllGlobals();
  expect(isNativeApp()).toBe(false); // pulih — uji lain tak terkontaminasi
});

describe('R74 apiUrl/apiCredentials', () => {
  it('browser: path relatif apa adanya + kredensial same-origin', () => {
    expect(apiUrl('/api/branding')).toBe('/api/branding');
    expect(apiCredentials()).toBe('same-origin');
  });

  it('APK: URL absolut worker + kredensial include', () => {
    capOn();
    expect(apiUrl('/api/auth/session')).toBe(NATIVE_API_BASE + '/api/auth/session');
    expect(apiCredentials()).toBe('include');
  });
});

describe('R74 call() tahan jawaban non-JSON (akar error gate APK #1)', () => {
  it('200 JSON → objek; di APK fetch ke URL absolut worker', async () => {
    capOn();
    const f = vi.fn(async () => new Response(JSON.stringify({ account: { id: 'a1' } }), { status: 200, headers: { 'content-type': 'application/json' } }));
    vi.stubGlobal('fetch', f);
    const r = await api.session();
    expect(r.account.id).toBe('a1');
    const url = String(f.mock.calls[0][0]);
    expect(url.startsWith(NATIVE_API_BASE + '/api/')).toBe(true);
    const init = f.mock.calls[0][1] as RequestInit;
    expect(init.credentials).toBe('include');
  });

  it('200 HTML (shell lokal Capacitor) → ApiError "network" berpesan ramah, BUKAN TypeError null', async () => {
    vi.stubGlobal('fetch', async () => new Response('<!doctype html><html><body>index</body></html>', { status: 200, headers: { 'content-type': 'text/html' } }));
    let err: unknown;
    try { await api.session(); } catch (e) { err = e; }
    expect(err).toBeInstanceOf(ApiError);
    const a = err as ApiError;
    expect(a.status).toBe(0);
    expect(a.code).toBe('network');
    expect(a.message).toContain('Server tidak menjawab');
  });

  it('204 tanpa isi → undefined sah (tanpa meledak)', async () => {
    vi.stubGlobal('fetch', async () => new Response(null, { status: 204, headers: { 'cache-control': 'no-store' } }));
    const r = await api.session();
    expect(r).toBeUndefined();
  });

  it('401 tetap ApiError unauthorized seperti semula (regresi nol)', async () => {
    vi.stubGlobal('fetch', async () => new Response(JSON.stringify({ error: { code: 'unauthorized', message: 'Belum masuk.' } }), { status: 401, headers: { 'content-type': 'application/json' } }));
    let err: unknown;
    try { await api.session(); } catch (e) { err = e; }
    expect((err as ApiError).status).toBe(401);
    expect((err as ApiError).code).toBe('unauthorized');
  });
});
