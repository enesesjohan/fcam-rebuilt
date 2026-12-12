// R74: CORS MINIMAL UTK SHELL NATIVE (APK Capacitor) — konektivitas tahap
// kedua jalur hybrid (R72 fondasi -> R73 toolchain -> R74 konektivitas).
// Latar: di APK, halaman berjalan di origin https://localhost (server aset
// lokal Capacitor) sedangkan API hidup di worker -> setiap fetch lintas
// origin. Tanpa header CORS browser memblokir jawabannya, dan tanpa
// SameSite=None cookie sesi tidak ikut — itulah sebabnya APK #1 tidak bisa
// login. Browser/PWA (tanpa Origin ini) NOL berubah: header hanya dipasang
// bila Origin persis asal WebView Capacitor; situs web lain TETAP ditolak
// (tanpa header) sehingga permukaan CSRF/keamanan PWA tidak melebar.

/** Asal yang diizinkan HANYA shell native Capacitor (Android/iOS). */
export const NATIVE_ORIGINS: ReadonlySet<string> = new Set([
  'https://localhost',   // Android (androidScheme https)
  'http://localhost',    // Android lama (scheme http)
  'capacitor://localhost', // iOS
  'ionic://localhost',   // skema warisan Ionic
]);

/** Header CORS utk permintaan ber-Origin native — null bila bukan native
 *  (pemanggil membiarkan respons apa adanya). ACAO eksplisit (bukan *)
 *  karena kredensial (cookie sesi) ikut dikirim. */
export function nativeCors(req: Request): Record<string, string> | null {
  const o = req.headers.get('origin') ?? '';
  if (!NATIVE_ORIGINS.has(o)) return null;
  return {
    'access-control-allow-origin': o,
    'access-control-allow-credentials': 'true',
    vary: 'Origin',
  };
}

/** Tempel header CORS pada jawaban akhir (termasuk jalur error) — aman
 *  dipanggil dengan h = null (balikkan respons apa adanya). */
export function addCors(h: Record<string, string> | null, res: Response): Response {
  if (!h) return res;
  for (const [k, v] of Object.entries(h)) { try { res.headers.set(k, v); } catch { /* jawaban immutable — abaikan */ } }
  return res;
}
