// R69: GUBERNUR PERFORMA — logika MURNI (tanpa DOM) untuk meredam pratinjau
// patah-patah yang dilaporkan tim lapangan di HP menengah-bawah saat acara
// outdoor. Empat biang keladi yang ketemu di kode (semua ditambal di R69):
//   (1) waterpass: setTilt di laju sensor ±60Hz → me-render ulang SELURUH
//       layar kamera 60×/dtk (kini digerbang tiltShouldUpdate);
//   (2) jam rekam: setState 250ms selama merekam → re-render penuh 4×/dtk
//       tepat di momen paling berat (kini RecClock baca ref, nol re-render);
//   (3) analisis frame: kanvas + Float32Array baru setiap 260ms → tekanan GC
//       (kini buffer dipakai ulang di promode.ts);
//   (4) pratinjau 1080p dipaksa di HP lemah tanpa ampun (kini mulai 720p
//       utk perangkat lemah + gubernur fps menurunkan resolusi saat perlu).
// Modul ini bagian murni yang bisa diuji (tests/perf.test.ts).

/**
 * Deteksi perangkat lemah (heuristik jujur, best-effort):
 * - deviceMemory (Chrome/Android, satuan GB; Safari tidak melaporkan) ≤ 3;
 * - hardwareConcurrency (jumlah core CPU) ≤ 4.
 * Tak ada keduanya → false (asumsi mampu; gubernur runtime tetap berjaga).
 */
export function isLowEndDevice(deviceMemory?: number, cores?: number): boolean {
  const mem = typeof deviceMemory === 'number' && Number.isFinite(deviceMemory) && deviceMemory > 0 ? deviceMemory : null;
  const c = typeof cores === 'number' && Number.isFinite(cores) && cores > 0 ? cores : null;
  if (mem != null && mem <= 3) return true;
  if (c != null && c <= 4) return true;
  return false;
}

/** Ambang-ambang gubernur fps pratinjau. */
export const PERF_THRESH = {
  tighten: 22,   // < 22fps 3 sampel berturut-turut → perketat (level naik)
  downscale: 15, // < 15fps 3 sampel berturut-turut saat level 1 → turunkan resolusi
  recover: 27,   // > 27fps 8 sampel berturut-turut → longgarkan (level turun)
  needBad: 3,
  needGood: 8,
} as const;

export type PerfAction = 'tetap' | 'perketat' | 'turunkan-resolusi' | 'longgarkan';

/**
 * Keputusan gubernur berikutnya (murni; sampel fps terbaru di ekor array).
 * - level 0 → 1 : 'perketat' — jarak analisis bingkai dilipatgandakan;
 * - level 1 → 2 : 'turunkan-resolusi' — applyConstraints 720p (HANYA di luar
 *                 rekaman; pemanggil wajib menjaga itu);
 * - pemulihan   : 'longgarkan' — level 2→1 / 1→0. Resolusi TIDAK dinaikkan
 *                 balik otomatis (menunggu stream hidup ulang) supaya tidak
 *                 flip-flop naik-turun.
 * level 2 + tetap buruk = 'tetap' (tak ada lagi yang bisa dikorbankan).
 * Sampel bukan angka dibuang diam-diam.
 */
export function nextPerfLevel(level: number, samples: number[]): { level: number; action: PerfAction } {
  const lv = Math.max(0, Math.min(2, Math.floor(level)));
  const s = samples.filter((x) => typeof x === 'number' && Number.isFinite(x));
  const buruk = (limit: number, n: number) => {
    const t = s.slice(-n);
    return t.length === n && t.every((x) => x < limit);
  };
  const baik = (n: number) => {
    const t = s.slice(-n);
    return t.length === n && t.every((x) => x > PERF_THRESH.recover);
  };
  if (lv === 0 && buruk(PERF_THRESH.tighten, PERF_THRESH.needBad)) return { level: 1, action: 'perketat' };
  if (lv === 1 && buruk(PERF_THRESH.downscale, PERF_THRESH.needBad)) return { level: 2, action: 'turunkan-resolusi' };
  if (lv > 0 && baik(PERF_THRESH.needGood)) return { level: lv - 1, action: 'longgarkan' };
  return { level: lv, action: 'tetap' };
}

/** Jarak antar putaran analisis bingkai (ms) per level gubernur. */
export function analysisIntervalMs(level: number): number {
  return level >= 1 ? 520 : 260;
}

/**
 * Gerbang pembaruan waterpass. Sensor deviceorientation datang ±60Hz —
 * tanpa gerbang ini setTilt me-render ulang seluruh layar kamera 60×/dtk.
 * Pembaruan hanya bila: (a) ≥100ms sejak pembaruan terakhir, DAN
 * (b) sudut bergeser ≥0,5° — atau barusan MELEWATI titik datar (umpan balik
 * "sudah level" itu penting, walau geserannya kecil).
 */
export function tiltShouldUpdate(prev: number | null, next: number, lastAt: number, now: number): boolean {
  if (!Number.isFinite(next)) return false;
  if (prev == null) return true;
  if (now - lastAt < 100) return false;
  if (Math.abs(next - prev) >= 0.5) return true;
  return prev > 0 !== next > 0 && Math.abs(next) <= 1.5;
}
