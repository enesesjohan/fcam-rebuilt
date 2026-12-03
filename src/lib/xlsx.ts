/** R90: pembangun berkas XLSX SUNGGUHAN (bukan CSV bergaya Excel) — laporan
 *  admin kini bisa diunduh sebagai .xlsx asli: kepala tebal, lebar kolom
 *  nyata, angka jadi angka (bisa dijumlah/difilter), teks aman di-escape.
 *  TANPA dependensi baru: XLSX hanyalah ZIP berisi beberapa XML kecil, jadi
 *  wadahnya dipakai ulang dari zip.ts (mode store — berkas hasil memang
 *  lebih besar sedikit, tapi laporan ini puluhan KB, tak terasa; Excel/
 *  LibreOffice/Google Sheets menerimanya tanpa komplain).
 *  Bagian: [Content_Types].xml + _rels/.rels + xl/workbook.xml +
 *  xl/_rels/workbook.xml.rels + xl/styles.xml (2 xf: normal & kepala tebal)
 *  + xl/worksheets/sheet1.xml (inline string — tanpa sharedStrings, sederhana
 *  dan tetap sah menurut spec OOXML). Murni — diuji di tests/r90-xlsx.test.ts. */

import { buildZip, type ZipEntry } from './zip';

export interface XlsxOpts { sheetName?: string }

/** Escape satu teks untuk badan XML (& < > " '). */
export function xmlEscape(s: string): string {
  return s.replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&apos;' }[c] as string));
}

/** Huruf kolom Excel dari indeks 0 (A, B, …, Z, AA, AB …). Murni. */
export function colLetter(i: number): string {
  let s = '';
  for (let n = i; n >= 0; n = Math.floor(n / 26) - 1) s = String.fromCharCode(65 + (n % 26)) + s;
  return s;
}

const XMLH = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';

/** XML worksheet dari baris: baris pertama = kepala (tebal), angka jadi sel
 *  numerik <v>, teks jadi inlineStr, sel kosong dilewati. Murni. */
export function sheetXml(rows: Array<Array<string | number>>): string {
  const body = rows.map((row, r) => {
    const cells = row.map((v, c) => {
      const ref = `${colLetter(c)}${r + 1}`;
      if (v === null || v === undefined || v === '') return '';
      if (typeof v === 'number' && Number.isFinite(v)) return `<c r="${ref}"${r === 0 ? ' s="1"' : ''}><v>${v}</v></c>`;
      return `<c r="${ref}" t="inlineStr"${r === 0 ? ' s="1"' : ''}><is><t xml:space="preserve">${xmlEscape(String(v))}</t></is></c>`;
    }).join('');
    return `<row r="${r + 1}">${cells}</row>`;
  }).join('');
  const nCols = rows.reduce((m, r) => Math.max(m, r.length), 0);
  const cols = nCols
    ? `<cols><col min="1" max="1" width="26" customWidth="1"/>${nCols > 1 ? `<col min="2" max="${nCols}" width="18" customWidth="1"/>` : ''}</cols>`
    : '';
  return `${XMLH}<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">${cols}<sheetData>${body}</sheetData></worksheet>`;
}

const CONTENT_TYPES = `${XMLH}<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/></Types>`;

const ROOT_RELS = `${XMLH}<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>`;

const STYLES = `${XMLH}<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><name val="Calibri"/></font></fonts><fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills><borders count="1"><border/></borders><cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs><cellXfs count="2"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/><xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/></cellXfs><cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>`;

const WORKBOOK_RELS = `${XMLH}<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>`;

/** Nama sheet maks 31 karakter & tanpa karakter terlarang Excel. */
function safeSheetName(name: string): string {
  const s = (name || 'Laporan').replace(/[\\/*?:[\]]/g, ' ').slice(0, 31).trim();
  return s || 'Laporan';
}

/** Bangun berkas .xlsx sebagai Blob. Murni (tanpa DOM) supaya bisa diuji. */
export async function buildXlsx(rows: Array<Array<string | number>>, opts: XlsxOpts = {}): Promise<Blob> {
  const name = safeSheetName(opts.sheetName ?? 'Laporan');
  const workbook = `${XMLH}<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="${xmlEscape(name)}" sheetId="1" r:id="rId1"/></sheets></workbook>`;
  const enc = new TextEncoder();
  // Bagian OOXML: [nama berkas, isi XML]. Di-sandi UTF-8 sekali di sini.
  const parts: Array<[string, string]> = [
    ['[Content_Types].xml', CONTENT_TYPES],
    ['_rels/.rels', ROOT_RELS],
    ['xl/workbook.xml', workbook],
    ['xl/_rels/workbook.xml.rels', WORKBOOK_RELS],
    ['xl/styles.xml', STYLES],
    ['xl/worksheets/sheet1.xml', sheetXml(rows)],
  ];
  const entries: ZipEntry[] = parts.map(([fname, xml]) => ({ name: fname, data: new Blob([enc.encode(xml) as BlobPart]) }));
  return buildZip(entries);
}

const stamp = () => new Date().toISOString().slice(0, 16).replace(/[:T]/g, '-'); // 2026-11-20-09-30

/** Nama berkas unduhan, cth: fcam-workspace-2026-11-20-09-30.xlsx */
export const xlsxFilename = (prefix: string) => `${prefix}-${stamp()}.xlsx`;

/** Unduh berkas .xlsx di browser (pola downloadCsv R51). */
export async function downloadXlsx(filename: string, rows: Array<Array<string | number>>, opts: XlsxOpts = {}): Promise<void> {
  const blob = await buildXlsx(rows, opts);
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  a.click();
  setTimeout(() => URL.revokeObjectURL(url), 5000);
}
