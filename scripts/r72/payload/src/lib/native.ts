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

/** True bila kode berjalan di dalam APK/IPA (WebView Capacitor),
 *  false di browser/PWA (termasuk saat diuji unit). Murni & tanpa
 *  cache — aman dipanggil berkali-kali dari mana pun. */
export function isNativeApp(): boolean {
  const cap = (globalThis as { Capacitor?: { isNativePlatform?: () => boolean } }).Capacitor;
  return !!cap && typeof cap.isNativePlatform === 'function' && cap.isNativePlatform() === true;
}
