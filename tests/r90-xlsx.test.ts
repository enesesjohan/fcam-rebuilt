import { describe, expect, it } from 'vitest';
import { buildXlsx, colLetter, sheetXml, xmlEscape, xlsxFilename } from '../src/lib/xlsx';

// R90: uji pembangun XLSX — murni (Blob tersedia di lingkungan uji Node 18+).

describe('R90 XLSX — bagian murni', () => {
  it('xmlEscape meloloskan karakter XML', () => {
    expect(xmlEscape('a<b>&"c\'d')).toBe('a&lt;b&gt;&amp;&quot;c&apos;d');
  });
  it('colLetter: A..Z lalu AA', () => {
    expect(colLetter(0)).toBe('A');
    expect(colLetter(25)).toBe('Z');
    expect(colLetter(26)).toBe('AA');
    expect(colLetter(27)).toBe('AB');
  });
  it('sheetXml: kepala tebal (s="1"), teks inlineStr, angka numerik, sel kosong dilewati', () => {
    const x = sheetXml([['Nama', 'Foto', ''], ['6A', 12, '']]);
    expect(x).toContain('<row r="1"><c r="A1" t="inlineStr" s="1"><is><t xml:space="preserve">Nama</t></is></c>');
    expect(x).toContain('<c r="B2"><v>12</v></c>');
    expect(x).not.toContain('C1'); // kolom kosong tidak menghasilkan sel
    expect(x).toContain('<cols>');
  });
  it('sheetXml: teks aneh di-escape (nama workspace & karakter formula-injection)', () => {
    const x = sheetXml([['WS "A&B" <kunci>']]);
    expect(x).toContain('&quot;A&amp;B&quot; &lt;kunci&gt;');
  });
});

describe('R90 XLSX — wadah ZIP (dibangun oleh zip.ts)', () => {
  it('berkas diawali tanda tangan ZIP (PK\\x03\\x04)', async () => {
    const blob = await buildXlsx([['A', 'B'], [1, 2]]);
    const head = new Uint8Array(await blob.slice(0, 4).arrayBuffer());
    expect([head[0], head[1], head[2], head[3]]).toEqual([0x50, 0x4b, 0x03, 0x04]);
  });
  it('memuat semua bagian OOXML yang wajib (disimpan tanpa kompresi -> terbaca sebagai teks)', async () => {
    const blob = await buildXlsx([['Kode', 'Foto'], ['1234', 7]]);
    const text = new TextDecoder().decode(await blob.arrayBuffer());
    for (const part of ['[Content_Types].xml', '_rels/.rels', 'xl/workbook.xml', 'xl/_rels/workbook.xml.rels', 'xl/styles.xml', 'xl/worksheets/sheet1.xml']) {
      expect(text).toContain(part);
    }
    expect(text).toContain('sheetId="1"');
    expect(text).toContain('xml:space="preserve">Kode<');
    expect(text).toContain('<v>7</v>');
    expect(text).toContain('PK\x05\x06'); // EOCD — wadah ZIP lengkap
  });
  it('nama sheet dibersihkan (maks 31 karakter, tanpa []:*?/\\)', async () => {
    const blob = await buildXlsx([['A']], { sheetName: 'Laporan[2026]/Q4:*?\\ "Percobaan Masuk Staf" yang panjang sekali' });
    const text = new TextDecoder().decode(await blob.arrayBuffer());
    const m = /<sheet name="([^"]+)"/.exec(text);
    expect(m).toBeTruthy();
    if (m) {
      // nama di-escape XML (&quot; dll) — dekode dulu sebelum diukur
      const name = m[1].replace(/&quot;/g, '"').replace(/&apos;/g, "'").replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&');
      expect(name.length).toBeLessThanOrEqual(31);
      expect(name).not.toMatch(/[\[\]:*?\/\\]/);
    }
  });
  it('xlsxFilename berakhiran .xlsx', () => {
    expect(xlsxFilename('fcam-workspace')).toMatch(/^fcam-workspace-\d{4}-\d{2}-\d{2}-\d{2}-\d{2}\.xlsx$/);
  });
});
