// R115: UJI EDITOR PC-SAJA + DIALOG PENJELASAN + TAB BARU.
// Keputusan pengguna 2026-12-06: openreel dioptimalkan layar lebar → entri
// editor HIDUP HANYA DI PC (Sidebar — nav PC; .bnav memang tersembunyi
// >= 960px), di HP disembunyikan total; sebelum membuka tampil DIALOG
// PENJELASAN jujur (semua proses di perangkat, video tidak diunggah,
// editor berbasis server masih dikembangkan); editor dibuka di TAB BARU
// (aplikasi tetap terbuka — dulu window.location menelan menu OCAMI).
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { askOpenVideoEditor, EDITOR_NOTE, editorPcOk, openVideoEditor, openreelSupported } from '../src/lib/editorlink';

const root = fileURLToPath(new URL('..', import.meta.url));
const read = (p: string) => readFileSync(root + p, 'utf8');

describe('R115 editorlink: gerbang PC + tab baru + dialog', () => {
  it('tanpa window (node): PC gate false, editor tidak didukung, tidak membuka apa pun', () => {
    expect(editorPcOk()).toBe(false);
    expect(openreelSupported()).toBe(false);
    expect(openVideoEditor()).toBe(false);
  });
  it('askOpenVideoEditor aman tanpa window (gerbang menolak damai, tidak melempar)', async () => {
    await expect(askOpenVideoEditor()).resolves.toBeUndefined();
  });
  it('catatan penjelasan jujur: di perangkat (PC/laptop), tidak diunggah, server dikembangkan, tab baru', () => {
    expect(EDITOR_NOTE).toContain('PC/laptop');
    expect(EDITOR_NOTE).toMatch(/tidak diunggah/i);
    expect(EDITOR_NOTE).toContain('masih dalam pengembangan');
    expect(EDITOR_NOTE).toContain('tab baru');
  });
  it('openVideoEditor membuka TAB BARU (_blank + noopener), bukan navigasi halaman', () => {
    const e = read('src/lib/editorlink.ts');
    expect(e).toContain("window.open('/editor/', '_blank', 'noopener')");
    expect(e).not.toContain('window.location.href');
  });
  it('gerbang PC: pointer fine + lebar >= 1024 + UA bukan HP', () => {
    const e = read('src/lib/editorlink.ts');
    expect(e).toContain('(pointer: fine)');
    expect(e).toContain('1024');
    expect(e).toMatch(/Android\|iPhone/);
  });
});

describe('R115 entri editor hanya di navigasi PC (Sidebar)', () => {
  it('Sidebar punya tombol Editor via askOpenVideoEditor, digerbang editorPcOk', () => {
    const s = read('src/components/Sidebar.tsx');
    expect(s).toContain('askOpenVideoEditor');
    expect(s).toContain('editorPcOk()');
    expect(s).toContain('<Clapperboard size={20} />');
    expect(s).toContain('<span className="snav-l">Editor</span>');
  });
  it('pil navigasi bawah (HP) TIDAK lagi memuat tombol Editor', () => {
    const b = read('src/components/BottomNav.tsx');
    expect(b).not.toContain('editorlink');
    expect(b).not.toContain('Clapperboard');
    expect(b).not.toContain('<span>Editor</span>');
  });
});

describe('R115 galeri: pintasan editor disembunyikan di HP', () => {
  it('alat video + panel digerbang editorPcOk; R116: menu konteks dua jalur (PC=OpenReel, HP=Studio)', () => {
    const g = read('src/screens/GalleryScreen.tsx');
    expect(g).toContain('askOpenVideoEditor');
    expect(g).toContain('editorPcOk() && (');
    expect(g).toContain('function goEditor()');
    expect(g).not.toContain("import { openVideoEditor } from '../lib/editorlink'");
    // R116: menu konteks video kini dua jalur — PC kirim ke OpenReel, HP buka
    // Studio built-in (OpenReel tetap PC-saja).
    expect(g).toContain("(p.kind === 'video' && (editorPcOk() || !!veEng))");
    expect(g).toContain('Edit video (Studio HP)…');
  });
});

describe('R115 font editor tak lagi 404 (kurasi menjaga rujukan semua css)', () => {
  it('postprocess memindai SEMUA css dist sebelum membuang font woff2', () => {
    const p = read('scripts/editor/postprocess-openreel.mjs');
    expect(p).toContain("endsWith('.css')");
    expect(p).toContain('jetbrains'); // jejak akar masalah R115 di komentar
  });
});
