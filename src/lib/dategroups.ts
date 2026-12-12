// R118: PENGELOMPOKAN GALERI PER TANGGAL (permintaan pengguna 2026-12-10):
// "tampilan gallery diberikan opsi untuk view photonya... bukan di group tapi
// di pisah pisah berdasarkan tanggal... misal ditulis 16 Oktober 2026. tapi
// yang misal berdekatan bisa pakai bahasa nya misalnya Kemarin, Minggu Lalu,
// Lusa, Sebulan yang lalu, Setahun yang lalu, lalu di samping tulisan itu ada
// chip kecil keterangan detail tanggalnya misal 16 Oktober 2026."
//
// Modul MURNI (tanpa DOM — bisa diuji node): label hari yang ramah + tanggal
// detail, kunci hari 'YYYY-MM-DD' (waktu LOKAL perangkat — staf melihat hari
// yang sama dengan galeri HP-nya), dan pembangun grup untuk tampilan Rincian.
//
// Aturan label (jarak hari-kalender terhadap HARI INI):
//   0        → Hari Ini
//   1        → Kemarin
//   2        → Kemarin Lusa
//   3..7     → Minggu Lalu
//   8..14    → Dua Minggu Lalu
//   15..29   → Sebulan yang lalu
//   30..364  → nama bulan + tahun (mis. "Oktober 2026") — jelas untuk arsip
//   365..729 → Setahun yang lalu
//   ≥730     → nama bulan + tahun
//   masa depan (jam perangkat salah) → tanggal detail saja, jujur tanpa embel
// Chip detail SELALU menampilkan tanggal lengkap (mis. "16 Oktober 2026")
// sehingga label ramah tak pernah menyesatkan.

const BULAN = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'] as const;

/** Kunci hari lokal 'YYYY-MM-DD' — dua foto satu hari (menurut perangkat) = satu grup. */
export function localDayKey(ts: number): string {
  const d = new Date(ts);
  const m = d.getMonth() + 1;
  const g = d.getDate();
  return `${d.getFullYear()}-${m < 10 ? '0' : ''}${m}-${g < 10 ? '0' : ''}${g}`;
}

/** Balik kunci 'YYYY-MM-DD' ke tengah hari (lokal) — untuk label di kepala grup. */
export function dayKeyToTs(key: string): number {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(key);
  if (!m) return NaN;
  return new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]), 12).getTime();
}

/** Jarak hari-kalender (waktu lokal) dari `ts` ke `now` — positif = lampau.
 *  Aman terhadap perubahan musim (DST): hanya Y/M/D yang dibandingkan. */
export function dayDistance(ts: number, now: number): number {
  const a = new Date(ts);
  const b = new Date(now);
  return Math.round((Date.UTC(b.getFullYear(), b.getMonth(), b.getDate()) - Date.UTC(a.getFullYear(), a.getMonth(), a.getDate())) / 86400000);
}

/** Tanggal detail panjang — "16 Oktober 2026" (persis contoh permintaan). */
export function detailDayLabel(ts: number): string {
  const d = new Date(ts);
  return `${d.getDate()} ${BULAN[d.getMonth()]} ${d.getFullYear()}`;
}

/** Nama bulan + tahun — "Oktober 2026" (label grup berumur ≥ sebulan). */
export function monthYearLabel(ts: number): string {
  const d = new Date(ts);
  return `${BULAN[d.getMonth()]} ${d.getFullYear()}`;
}

/** Label ramah grup hari (lihat peta di kepala berkas). */
export function friendlyDayLabel(ts: number, now: number): string {
  const n = dayDistance(ts, now);
  if (n < 0) return detailDayLabel(ts); // masa depan: jangan bohong "besok"
  if (n === 0) return 'Hari Ini';
  if (n === 1) return 'Kemarin';
  if (n === 2) return 'Kemarin Lusa';
  if (n <= 7) return 'Minggu Lalu';
  if (n <= 14) return 'Dua Minggu Lalu';
  if (n <= 29) return 'Sebulan yang lalu';
  if (n <= 364) return monthYearLabel(ts);
  if (n <= 729) return 'Setahun yang lalu';
  return monthYearLabel(ts);
}

/** Info satu grup hari: kunci + label ramah + tanggal detail. */
export interface DayGroupInfo { key: string; label: string; detail: string; }

/** Info grup untuk sebuah stempel waktu (dipakai VirtualGrid lewat sectionInfoOf). */
export function dayGroupInfo(ts: number, now: number): DayGroupInfo {
  return { key: localDayKey(ts), label: friendlyDayLabel(ts, now), detail: detailDayLabel(ts) };
}

export interface DayGroup<T> extends DayGroupInfo { items: T[] }

/**
 * Kelompokkan daftar MENGIKUTI URUTAN yang diberikan (staf mengurutkan dulu —
 * biasanya terbaru-dulu; grup mengikuti arah itu apa adanya). Dipakai
 * tampilan Rincian: kepala tanggal disisip di antara baris.
 * Masukan kosong → daftar kosong. Semua satu hari → satu grup.
 */
export function buildDayGroups<T>(items: T[], tsOf: (t: T) => number, now: number): DayGroup<T>[] {
  const out: DayGroup<T>[] = [];
  for (const it of items) {
    const ts = tsOf(it);
    const key = localDayKey(ts);
    const last = out.length - 1;
    if (last >= 0 && out[last].key === key) out[last].items.push(it);
    else out.push({ ...dayGroupInfo(ts, now), items: [it] });
  }
  return out;
}
