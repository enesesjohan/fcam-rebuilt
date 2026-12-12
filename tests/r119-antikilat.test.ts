// R119 — UJI GALERI ANTI-KEDIP SAAT MENGULIR (perbaikan laporan pengguna
// 2026-12-10: "pas saya scroll kok semacam di ngelfash atau muncul hilang
// muncul hilang foto video nya di gallery... kaya lazy load gitu... tapi ini
// semuanya yang lazy load").
//
// Akar masalah (3 lapis, semua ditambal):
//  (1) CSS: animasi masuk sel `.vgcell` (slCell — pudar dari opasitas 0)
//      dijalankan ulang SETIAP sel yang DIPASANG ULANG oleh jendela kisi
//      virtual saat menggulir → sel terus pudar-muncul. Kini animasi hanya
//      absah selama bendera `data-fresh` (±0,45 dtk sejak kisi muncul).
//  (2) Data: tiap sel yang dipasang ulang menunggu baca IndexedDB
//      (ensureThumb → getThumb) → kosong → isi — terlihat seperti semua
//      mini dimuat ulang. Kini URL mini ditembolok di RAM (peekThumbUrl —
//      sel yang pernah tampil MENEGCAT SINKRON, tanpa IDB, tanpa kedip).
//  (3) Jendela: OVERSCAN 4→8 — baris kepala grup tanggal (R118, 46px)
//      ikut terhitung cadangan sehingga hanya 2-3 baris SEL tersisa di
//      atas layar; 8 baris memberi bantal sel nyata di kedua arah gulir.
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { peekThumbUrl } from '../src/lib/photos';

const src = (rel: string) => readFileSync(fileURLToPath(new URL(rel, import.meta.url)), 'utf8');

describe('R119 — tembolok URL mini di RAM (photos.ts)', () => {
  it('peekThumbUrl: id tak dikenal → null (murni lihat RAM, tak sentuh IndexedDB)', () => {
    expect(peekThumbUrl('id-yang-pasti-tidak-ada-r119')).toBeNull();
  });

  it('peekThumbUrl & ensureThumbUrl diekspor dari photos.ts', () => {
    const s = src('../src/lib/photos.ts');
    expect(s).toContain('export function peekThumbUrl');
    expect(s).toContain('export async function ensureThumbUrl');
  });

  it('ensureThumbUrl: tembolok RAM dulu, lalu jalur lama (ensureThumb), URL disimpan + LRU dengan revoke', () => {
    const s = src('../src/lib/photos.ts');
    // jalur lama dipertahankan (IDB/jaringan) untuk mini yang belum pernah tampil
    expect(s).toContain('await ensureThumb(id, allowFull)');
    // URL dibuat sekali lalu dipetakan
    expect(s).toContain('URL.createObjectURL(b)');
    // LRU: batas jumlah + pembebasan (revoke) entri termenung
    expect(s).toContain('URL_CACHE_MAX = 1400');
    expect(s).toContain('URL.revokeObjectURL(v.url)');
    // LRU: yang dipakai menyegarkan umur ('at') supaya entri aktif tak terlempar
    expect(s).toMatch(/peekThumbUrl[\s\S]{0,240}e\.at = Date\.now\(\)/);
  });
});

describe('R119 — kisi virtual: cadangan sel + animasi hanya muat pertama (VirtualGrid.tsx)', () => {
  it('OVERSCAN dinaikkan 4 → 8 (baris kepala grup tak lagi memakan jatah cadangan sel)', () => {
    const s = src('../src/components/VirtualGrid.tsx');
    expect(s).toContain('const OVERSCAN = 8;');
    expect(s).not.toContain('const OVERSCAN = 4;');
  });

  it('bendera data-fresh: menyala saat muat, dilepas ±0,45 dtk — animasi sel tak berulang saat gulir', () => {
    const s = src('../src/components/VirtualGrid.tsx');
    expect(s).toContain("useState(true)");
    expect(s).toContain('setFresh(false), 450');
    expect(s).toContain('data-fresh={fresh');
  });

  it('CSS: animasi sel HANYA di bawah [data-fresh] — aturan lepas .vgcell tidak ada lagi', () => {
    const css = src('../src/styles/app.css');
    expect(css).toContain('.vgridwrap[data-fresh] .vgcell { animation: slCell .16s ease-out; }');
    // aturan LAMA (berkedip) harus sudah TIDAK ada: animasi di setiap pemasangan ulang
    expect(css).not.toMatch(/^\.vgcell \{ animation: slCell/m);
  });

  it('keyframes slCell tetap ada (muat pertama galeri tetap manis)', () => {
    expect(src('../src/styles/app.css')).toContain('@keyframes slCell');
  });
});

describe('R119 — Cell galeri: mengecat sinkron dari tembolok (GalleryScreen.tsx)', () => {
  const s = src('../src/screens/GalleryScreen.tsx');

  it('pola lama Cell (menunggu Blob + useObjectUrl) diganti URL tembolok RAM', () => {
    // potongan komponen Cell: dari "function Cell(" sampai "function Row("
    const mulai = s.indexOf('function Cell(');
    const akhir = s.indexOf('function Row(', mulai);
    expect(mulai).toBeGreaterThan(-1);
    expect(akhir).toBeGreaterThan(mulai);
    const cell = s.slice(mulai, akhir);
    // inisialisasi SINKRON: sel yang pernah tampil langsung mengecat saat dipasang ulang
    expect(cell).toContain('useState<string | null>(() => peekThumbUrl(p.id))');
    // muat async hanya untuk mini yang belum pernah tampil
    expect(cell).toContain('ensureThumbUrl(p.id)');
    // pola lama (menunggu Blob → objectURL) sudah tidak dipakai Cell
    expect(cell).not.toContain('useObjectUrl(t)');
  });

  it('impor peekThumbUrl + ensureThumbUrl terpasang di galeri', () => {
    expect(s).toContain('ensureThumbUrl, peekThumbUrl');
  });

  it('VirtualGrid galeri tetap satu (tak ada kisi kedua yang lepas dari perbaikan)', () => {
    expect(s).toContain('<VirtualGrid items={sorted}');
  });
});

describe('R119 — versi naik (paket 3.0.2 · APP 3.11 · SW tetap v37)', () => {
  it('versi aplikasi & paket', () => {
    expect(src('../src/lib/settings.ts')).toContain("APP_VERSION = '3.14'");
    expect(src('../package.json')).toContain('"version": "3.0.5"');
    expect(src('../public/sw.js')).toContain("const VERSION = 'v37'");
  });
});
