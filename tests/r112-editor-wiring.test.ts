// R112: UJI KABELAN EDITOR VIDEO OPENREEL — bagian TANPA dist (dist diuji di
// r112-editor-dist.test.ts yang hanya lulus setelah langkah unduh editor).
// Yang diuji di sini:
// 1) Tautan & gerbang: lib/editorlink (WebCodecs + R115 gerbang PC), tombol
//    Editor di SIDEBAR (nav PC — R115; pil bawah HP tidak lagi memuatnya),
//    alat video kartu Detail, menu konteks video — semua lewat dialog
//    penjelasan lalu tab baru /editor/.
// 2) R116 EDITOR DUA JALUR: PC = OpenReel (/editor/ + jembatan kirim video
//    dari galeri); HP = Studio video BUILT-IN R109-R111 DIHIDUPKAN KEMBALI
//    (OpenReel rusak di layar HP) — komponen + 3 lib + 2 uji lamanya ADA
//    LAGI; FrameStrip (tinjau) + lib videoeditor (konversi MP4) + lib
//    videostudio (filmstrip/fmtDur) tetap dipakai.
// 3) Fase 2 tetap disiapkan: shared/vedit.ts (kontrak timeline JSON v1) +
//    worker/src/vedit.ts (antrean render + node heartbeat) tak tersentuh.
// 4) Infrastruktur build CI ada: workflow + scripts/editor/* + editor-dist.sha
//    + up-gh tidak mengemas public/editor + .gitignore mengecualikannya.
// 5) SW v37 menangani /editor/ (navigasi jaringan-dulu; R115: kunci kanonis
//    '/editor/' — '/editor/index.html' di-307 hosting kembali ke '/editor/',
//    dan respons ikut-redirect itu pernah mematikan tombol Editor total).
import { describe, expect, it } from 'vitest';
import { existsSync, readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { askOpenVideoEditor, editorPcOk, openreelSupported, openVideoEditor } from '../src/lib/editorlink';

const root = fileURLToPath(new URL('..', import.meta.url));
const read = (p: string) => readFileSync(root + p, 'utf8');

describe('R112 tautan editor: lib/editorlink', () => {
  it('tanpa window (node): tidak didukung, bukan PC, tidak menavigasi, ask damai', async () => {
    expect(openreelSupported()).toBe(false);
    expect(editorPcOk()).toBe(false);
    expect(openVideoEditor()).toBe(false);
    await expect(askOpenVideoEditor()).resolves.toBeUndefined();
  });
});

describe('R112+R115 kabelan UI ke /editor/ (khusus PC)', () => {
  it('Sidebar (nav PC/laptop) punya tombol Editor — dialog penjelasan lalu tab baru', () => {
    const s = read('src/components/Sidebar.tsx');
    expect(s).toContain('askOpenVideoEditor');
    expect(s).toContain("import { askOpenVideoEditor, editorPcOk } from '../lib/editorlink'");
    expect(s).toContain('<Clapperboard size={20} />');
    expect(s).toContain('<span className="snav-l">Editor</span>');
  });
  it('kartu Detail video (PC): alat + panel + tombol pembuka editor + KIRIM VIDEO (R116)', () => {
    const g = read('src/screens/GalleryScreen.tsx');
    expect(g).toContain("import { askOpenVideoEditor, editorPcOk, EDITOR_NOTE } from '../lib/editorlink'");
    expect(g).toContain("vtool === 'editor'");
    expect(g).toContain('onClick={goEditor}');
    expect(g).toContain('Buka Editor');
    expect(g).toContain('Kirim video ini ke Editor');
    expect(g).toContain('editorPcOk() && (');
  });
  it('menu konteks video: PC → kirim ke OpenReel; HP → Studio built-in (R116)', () => {
    const g = read('src/screens/GalleryScreen.tsx');
    expect(g).toContain(`label: editorPcOk() ? 'Edit video (OpenReel)…' : 'Edit video (Studio HP)…'`);
    expect(g).toContain("(p.kind === 'video' && (editorPcOk() || !!veEng))");
    expect(g).toContain('setStudioP(p)');
    expect(g).not.toContain('setVedSel');
  });
});

describe('R116 Studio built-in dipulihkan sebagai editor HP', () => {
  it('berkas editor built-in ADA LAGI (dipulihkan final R109/R111)', () => {
    for (const f of [
      'src/components/VeditStudio.tsx',
      'src/lib/vedit-client.ts', 'src/lib/vedit-render.ts', 'src/lib/vedit-overlay.ts',
      'tests/r110-vedit-timeline.test.ts', 'tests/r111-capcutfeel.test.ts',
    ]) expect(existsSync(root + f), f).toBe(true);
    expect(existsSync(root + 'src/components/VideoEditor.tsx')).toBe(false); // editor R57 lama tetap pensiun
  });
  it('galeri membuka Studio dari kartu Detail (HP) + modal tingkat galeri', () => {
    const g = read('src/screens/GalleryScreen.tsx');
    expect(g).toContain("'../components/VeditStudio'");
    expect(g).toContain('setStudioP');
    expect(g).toContain('<VeditStudio');
    expect(g).toContain('Buka Studio video');
    expect(g).not.toContain("vtool === 'trim'");
    expect(g).not.toContain("vtool === 'studio'");
  });
  it('yang masih dipakai tetap ada (FrameStrip tinjauan + konversi MP4 + filmstrip)', () => {
    for (const f of [
      'src/components/FrameStrip.tsx', 'src/lib/videoeditor.ts', 'src/lib/videostudio.ts',
    ]) expect(existsSync(root + f), f).toBe(true);
    expect(read('src/screens/ReviewScreen.tsx')).toContain("import('../components/FrameStrip')");
  });
});

describe('R112 fase 2 (render server) tetap disiapkan', () => {
  it('kontrak timeline JSON v1 + antrean worker tak tersentuh', () => {
    expect(read('shared/vedit.ts')).toContain('VeditTimeline');
    const w = read('worker/src/vedit.ts');
    expect(w).toContain('/api/vedit/jobs');
    expect(w).toContain('vedit_nodes');
  });
});

describe('R112 infrastruktur build CI editor', () => {
  it('workflow + resep build + SHA terpaku ada', () => {
    expect(read('.github/workflows/editor-build.yml')).toContain('Augani/openreel-video');
    for (const f of [
      'scripts/editor/build-openreel.sh', 'scripts/editor/patch-openreel.sh',
      'scripts/editor/postprocess-openreel.mjs', 'scripts/editor/vite.config.ocami.ts',
    ]) expect(existsSync(root + f), f).toBe(true);
    expect(read('editor-dist.sha').trim()).toMatch(/^[0-9a-f]{40}$/);
  });
  it('dist editor tidak ikut ter-push ke GitHub (hasil build, bukan sumber)', () => {
    expect(read('.gitignore')).toContain('public/editor/');
    expect(read('up-gh.sh')).toContain("--exclude='./public/editor'");
  });
});

describe('R112+R115 SW v37 menangani /editor/', () => {
  it('versi tetap v37 + cabang khusus editor sebelum navigasi umum', () => {
    const sw = read('public/sw.js');
    expect(sw).toContain("const VERSION = 'v37'");
    expect(sw).toContain("url.pathname === '/editor' || url.pathname.startsWith('/editor/')");
    // R115: kunci kanonis '/editor/' — '/editor/index.html' justru di-307
    // hosting kembali ke '/editor/', jadi mengambil html lewat index.html
    // menghasilkan respons ikut-redirect yang DILARANG dibalaskan ke navigasi
    // (mode redirect navigasi 'manual' → ERR_FAILED, tombol Editor mati).
    expect(sw).toContain("const path = url.pathname === '/editor' ? '/editor/' : url.pathname;");
    // R115: sabuk pengaman — respons ter-redirect diambil ulang di URL akhirnya.
    expect(sw).toContain('if (res.redirected) res = await fetch(res.url');
    const navPos = sw.indexOf('if (req.mode === \'navigate\') {');
    const editorPos = sw.indexOf("url.pathname === '/editor'");
    expect(editorPos).toBeGreaterThan(-1);
    expect(editorPos).toBeLessThan(navPos);
  });
  it('headers editor: COOP/COEP + cache immutable untuk aset di-hash', () => {
    const h = read('public/_headers');
    expect(h).toContain('/editor/*');
    expect(h).toContain('Cross-Origin-Embedder-Policy: require-corp');
    expect(h).toContain('/editor/assets/*');
  });
});
