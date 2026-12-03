// R72: FONDASI HYBRID NATIVE (tahap H — jalur bertahap yang disetujui):
//   R72 fondasi (berkas ini) -> R73 toolchain Android di server-build (8GB)
//   -> R74 konektivitas native (CORS worker, cookie, SW, kamera) -> APK #2.
// isNativeApp() = SATU-SATUNYA tempat deteksi "kode berjalan di dalam APK".
// Dasar: Capacitor runtime menyuntik jembatan global `Capacitor` ke WebView
// SEBELUM kode aplikasi dieksekusi; di browser/PWA biasa global itu tidak
// pernah ada. globalThis dipakai (bukan window) supaya identik di browser
// (globalThis === window di sana) sekaligus bisa diuji di vitest lingkungan
// node. Nol dependensi @capacitor/*: bundel web tetap murni — R73 nanti di
// server-build yang memasang paket Capacitor; npm ci VPS tak berubah.
// Status R72: BELUM dipanggil siapa pun -> perilaku PWA NOL berubah.
// R74: KONEKTIVITAS NATIVE — isNativeApp() kini dipakai api.ts, branding.ts,
//   albums.ts, cutout.ts, denoise.ts, main.tsx (skip SW), AuthScreen &
//   devicegate (pwaInstalled), plus apiUrl()/apiCredentials() di bawah:
//   di APK, origin halaman = https://localhost sedangkan API hidup di worker
//   -> semua panggilan jaringan diarahkan ke URL absolut worker & cookie
//   dikirim lintas origin (include). Di browser/PWA keduanya no-op.

/** True bila kode berjalan di dalam APK/IPA (WebView Capacitor),
 *  false di browser/PWA (termasuk saat diuji unit). Murni & tanpa
 *  cache — aman dipanggil berkali-kali dari mana pun. */
export function isNativeApp(): boolean {
  const cap = (globalThis as { Capacitor?: { isNativePlatform?: () => boolean } }).Capacitor;
  return !!cap && typeof cap.isNativePlatform === 'function' && cap.isNativePlatform() === true;
}

/** URL dasar API saat berjalan di dalam APK (R74). Satu-satunya tempat
 *  alamat worker ditulis — ganti di sini bila pindah deployment. */
export const NATIVE_API_BASE = 'https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev';

/** Path API siap-fetch: absolut ke worker di dalam APK (path relatif di
 *  sana dijawab server lokal Capacitor — bukan API; inilah akar error
 *  "Cannot read properties of null (reading 'gate')" saat login APK #1);
 *  path relatif apa adanya di browser/PWA (nol berubah). */
export function apiUrl(path: string): string {
  return isNativeApp() ? NATIVE_API_BASE + path : path;
}

/** Kredensial fetch: 'include' di APK (cookie sesi worker = cookie pihak
 *  ketiga dari origin https://localhost — worker mengirimnya dengan
 *  SameSite=None), 'same-origin' di browser/PWA (perilaku lama persis
 *  sama). */
export function apiCredentials(): 'include' | 'same-origin' {
  return isNativeApp() ? 'include' : 'same-origin';
}
