/** R51 #2: pembangun CSV utk laporan admin (dasbor & laporan percobaan masuk).
 * Pemisah ';' + desimal koma + BOM UTF-8 + CRLF - terbuka rapi di Excel/LibreOffice
 * locale Indonesia tanpa dialog impor. Semua sel di-escape (tanda kutip ganda,
 * titik koma, baris baru) supaya nama workspace yang aneh tidak merusak kolom. */

export interface CsvWsRow {
  code: string; name: string; status: string;
  photoCount: number; starredCount: number;
  usedBytes: number; reservedBytes: number; quotaBytes: number;
  compression: string; videoProfile: string; createdAt: number;
}

export interface CsvLoginRow {
  at: number; ok: boolean; code: string; device: string; ip: string; reason: string;
}

/** Escape satu sel CSV: kutip ganda bila mengandung ; " baris-baris. */
export function csvCell(v: string | number): string {
  const s = String(v ?? '');
  return /[";\r\n]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s;
}

/** Rangkai baris jadi teks CSV (CRLF - konvensi Excel). */
export function toCsv(rows: Array<Array<string | number>>): string {
  return rows.map((r) => r.map(csvCell).join(';')).join('\r\n');
}

/** Unduh berkas CSV di browser (BOM UTF-8 agar Excel membaca huruf non-ASCII). */
export function downloadCsv(filename: string, rows: Array<Array<string | number>>): void {
  const blob = new Blob(['\ufeff' + toCsv(rows)], { type: 'text/csv;charset=utf-8' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  a.click();
  setTimeout(() => URL.revokeObjectURL(url), 5000);
}

const MB = (n: number) => (n / 1e6).toFixed(1).replace('.', ',');
const stamp = () => new Date().toISOString().slice(0, 16).replace(/[:T]/g, '-'); // 2026-10-27-09-30

/** Laporan workspace: kode;nama;status;foto;favorit;terpakai MB;direservasi MB;kuota GB;persen;kompresi;profil;dibuat. */
export function workspaceCsvRows(wss: CsvWsRow[]): Array<Array<string | number>> {
  const head = ['Kode', 'Nama', 'Status', 'Foto', 'Favorit', 'Terpakai (MB)', 'Direservasi (MB)', 'Kuota (GB)', 'Terpakai (%)', 'Kompresi media', 'Profil video', 'Dibuat'];
  return [head, ...wss.map((w) => {
    const pct = w.quotaBytes > 0 ? Math.min(999, Math.floor(((w.usedBytes + w.reservedBytes) / w.quotaBytes) * 100)) : 0;
    return [
      `${w.code.slice(0, 4)}-${w.code.slice(4)}`,
      w.name,
      w.status === 'locked' ? 'Dikunci' : 'Aktif',
      w.photoCount,
      w.starredCount,
      MB(w.usedBytes),
      MB(w.reservedBytes),
      (w.quotaBytes / 1e9).toFixed(2).replace('.', ','),
      pct,
      w.compression,
      String(w.videoProfile || '').toUpperCase(),
      new Date(w.createdAt).toLocaleDateString('id-ID'),
    ];
  })];
}

/** Laporan percobaan masuk: waktu;hasil;kode/pengguna;perangkat;ip;alasan. */
export function loginCsvRows(logs: CsvLoginRow[]): Array<Array<string | number>> {
  const head = ['Waktu', 'Hasil', 'Kode / Pengguna', 'Perangkat', 'IP', 'Alasan'];
  return [head, ...logs.map((l) => [
    new Date(l.at).toLocaleString('id-ID'),
    l.ok ? 'Berhasil' : 'Gagal',
    l.code,
    l.device || '-',
    l.ip || '-',
    l.reason || '-',
  ])];
}

/** Nama berkas unduhan, cth: fcam-workspace-2026-10-27-09-30.csv */
export const csvFilename = (prefix: string) => `${prefix}-${stamp()}.csv`;
