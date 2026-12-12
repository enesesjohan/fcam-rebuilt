// R46: periksa pembaruan aplikasi — tombol "Periksa pembaruan" (menu Lainnya)
// + cek otomatis saat aplikasi dibuka / tiap 6 jam / saat kembali aktif.
// Cara kerja (jujur, tanpa service worker baru): aset produksi di-hash per
// build (main-XXXX.js), jadi kita bandingkan daftar /assets/ yang DILAYAR vs
// yang DISAJIKAN SERVER saat ini. Beda = build baru sudah ter-deploy ->
// tawarkan muat ulang. /sw.js (v16, cache-first) tidak menghalangi: URL dengan
// query unik = cache miss = selalu diambil dari jaringan, jadi hasil cek
// selalu segar. Gagal menghubungi server = "tak tahu" (bukan dikira terbaru).
import { APP_VERSION } from './settings';

export type UpdateStatus = 'update' | 'latest' | 'dev' | 'unknown';
export interface UpdateResult {
  status: UpdateStatus;
  version: string;   // versi yang sedang berjalan
  detail: string;    // kalimat siap-tampil untuk toast/konfirmasi
  signature: string; // sidik jari build server (dedupe toast; '' bila tak tahu)
}

/** true hanya di build produksi (vite mengganti statis saat build; node = false). */
function prodBuild(): boolean {
  try { return (import.meta.env as { PROD?: boolean } | undefined)?.PROD === true; } catch { return false; }
}

/** Daftar aset /assets/ yang dimuat aplikasi yang sedang berjalan. */
function loadedAssets(): string[] {
  try {
    return [...document.querySelectorAll('script[src*="/assets/"], link[href*="/assets/"]')]
      .map((e) => e.getAttribute('src') || e.getAttribute('href') || '')
      .filter(Boolean).sort();
  } catch { return []; }
}

/** Ambil index.html segar dari server, kumpulkan daftar asetnya. */
async function serverAssets(): Promise<string[]> {
  const res = await fetch('/?slupd=' + Date.now(), { cache: 'no-store' });
  if (!res.ok) throw new Error('HTTP ' + res.status);
  const html = await res.text();
  return [...html.matchAll(/(?:src|href)="(\/assets\/[^"?]+)"/g)].map((m) => m[1]).sort();
}

/**
 * Bandingkan aset layar vs server.
 * - 'update'  : build baru tersedia -> UI menawarkan muat ulang.
 * - 'latest'  : sama persis.
 * - 'unknown' : server tak terjangkau/di luar dugaan -> jujur "tak tahu".
 * - 'dev'     : mode pengembangan (deteksi hanya jalan di build terpasang).
 */
export async function checkUpdate(): Promise<UpdateResult> {
  if (!prodBuild()) {
    return { status: 'dev', version: APP_VERSION, detail: 'Mode pengembangan — deteksi pembaruan hanya jalan di aplikasi terpasang.', signature: '' };
  }
  const cur = loadedAssets();
  let srv: string[];
  try { srv = await serverAssets(); }
  catch { return { status: 'unknown', version: APP_VERSION, detail: 'Tidak bisa menghubungi server — periksa koneksi lalu coba lagi.', signature: '' }; }
  if (!srv.length) return { status: 'unknown', version: APP_VERSION, detail: 'Server tidak merespons seperti biasa — coba lagi nanti.', signature: '' };
  const changed = srv.some((a) => !cur.includes(a)); // R99b: satu arah — pembaruan hanya bila server menyajikan aset yang tidak dimiliki build berjalan; dulu dua arah: potongan layar lazy (galeri dsb.) yang termuat saat runtime menambah URL /assets/ di DOM yang tidak tercantum di index.html, jadi tombol menyala terus padahal sudah termutakhir
  const sig = srv.join(',');
  return changed
    ? { status: 'update', version: APP_VERSION, detail: 'Pembaruan tersedia. Muat ulang untuk memakai versi baru — foto yang belum terunggah tetap aman di perangkat.', signature: sig }
    : { status: 'latest', version: APP_VERSION, detail: 'Sudah versi terbaru (' + APP_VERSION + ').', signature: sig };
}
