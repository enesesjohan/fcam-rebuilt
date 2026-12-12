// R116: UJI JEMBATAN GALERI → EDITOR (opsi 1) + PULIHAN STUDIO HP (opsi 2).
// JEMBATAN (PC): "Kirim video ini ke Editor" — video dari galeri masuk ke
// panel media OpenReel TANPA melewati server (BroadcastChannel satu origin,
// structured clone menyalin Blob). Bagian murni diuji langsung; bagian
// DOM/string diuji lewat isi berkas:
//   1) buildEditorPayload: bentuk pesan + ID unik (dipakai dedupe editor);
//   2) isEditorAck: hanya ack jembatan yang dianggap jawaban;
//   3) skrip jembatan dist (ocami-bridge.js): dedupe ID, ACK seketika,
//      DataTransfer → input.files → event change (kontrak DOM standar),
//      pil menunggu bila panel media belum ada;
//   4) postprocess menyuntik jembatan ke dist build CI berikutnya;
//   5) galeri: helper kirim (unduh dulu bila perlu) + tombol + menu konteks;
//   6) tanpa window (node): kirim damai gagal (false) — tidak melempar.
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { buildEditorPayload, isEditorAck, sendToEditorTab, ACK_MARK, EDITOR_CHANNEL, SEND_MARK } from '../src/lib/editorbridge';

const root = fileURLToPath(new URL('..', import.meta.url));
const read = (p: string) => readFileSync(root + p, 'utf8');

describe('R116 — payload & ack jembatan (murni)', () => {
  it('buildEditorPayload: bentuk pesan + ID kiriman + nama/mime divalidkan', () => {
    const blob = { size: 123 } as Blob; // cukup untuk cek bentuk (tidak dikirim)
    const p = buildEditorPayload([{ name: 'video.mp4', mime: 'video/mp4', blob }, { name: '', mime: '', blob }], 'id-1');
    expect(p.__ocami).toBe(SEND_MARK);
    expect(p.id).toBe('id-1');
    expect(p.files).toHaveLength(2);
    expect(p.files[0]).toEqual({ name: 'video.mp4', mime: 'video/mp4', blob });
    expect(p.files[1].name).toBe('video.mp4'); // kosong → cadangan
    expect(p.files[1].mime).toBe('video/mp4');
  });
  it('isEditorAck: hanya objek bertanda ack yang diterima', () => {
    expect(isEditorAck({ __ocami: ACK_MARK })).toBe(true);
    expect(isEditorAck({ __ocami: SEND_MARK })).toBe(false);
    expect(isEditorAck(null)).toBe(false);
    expect(isEditorAck('editor-import-ack')).toBe(false);
    expect(isEditorAck(undefined)).toBe(false);
  });
  it('konstanta jembatan stabil (nama saluran + tanda)', () => {
    expect(EDITOR_CHANNEL).toBe('ocami-editor');
    expect(SEND_MARK).toBe('editor-import');
    expect(ACK_MARK).toBe('editor-import-ack');
  });
  it('tanpa window (node): kirim damai gagal — tidak melempar', async () => {
    const r = await sendToEditorTab([{ name: 'a.mp4', mime: 'video/mp4', blob: new Blob([]) }]);
    expect(r.delivered).toBe(false);
    expect(r.tabBaru).toBe(false);
  });
});

describe('R116 — skrip jembatan dist (ocami-bridge.js)', () => {
  const js = read('scripts/editor/ocami-bridge.js');
  it('mendengarkan saluran yang sama, menjawab ACK seketika, dedupe ID', () => {
    expect(js).toContain("BroadcastChannel('ocami-editor')");
    expect(js).toContain(ACK_MARK);
    expect(js).toContain('function ack()');
    expect(js).toContain('tahan.id === d.id'); // kiriman ulang tak jadi impor ganda
  });
  it('impor lewat kontrak DOM standar: DataTransfer → input.files → event change', () => {
    expect(js).toContain('new DataTransfer()');
    expect(js).toContain('dt.items.add');
    expect(js).toContain('inp.files = dt.files');
    expect(js).toContain("dispatchEvent(new Event('change', { bubbles: true })");
    // cari input impor panel media: multiple + menerima video
    expect(js).toContain('input[type=file]');
    expect(js).toContain('menerima');
  });
  it('bila panel media belum ada (halaman pilih proyek): video ditahan + pil menunggu', () => {
    expect(js).toContain('MutationObserver');
    expect(js).toContain('menunggu');
    expect(js).toContain('Coba impor');
  });
  it('anti dobel-init + tanpa BroadcastChannel: aman diam', () => {
    expect(js).toContain('window.__ocamiBridge');
    expect(js).toContain("typeof BroadcastChannel === 'undefined'");
  });
});

describe('R116 — postprocess menyuntik jembatan ke build CI berikutnya', () => {
  it('ocami-bridge.js disalin ke dist + tag script relatif terpasang (idempoten)', () => {
    const m = read('scripts/editor/postprocess-openreel.mjs');
    expect(m).toContain('ocami-bridge.js');
    expect(m).toContain("copyFileSync");
    expect(m).toContain('defer src="./ocami-bridge.js"');
    expect(m).toContain("includes('ocami-bridge.js')"); // sudah ada → lewati suntikan
  });
});

describe('R116 — kabelan galeri: kirim video ke editor (PC)', () => {
  it('helper kirim: blob lokal dulu, unduh bila perlu, toast jujur tiap akhir', () => {
    const g = read('src/screens/GalleryScreen.tsx');
    expect(g).toContain('async function sendVideoToEditor(p: PhotoRec)');
    expect(g).toContain('sendToEditorTab([{ name: p.filename');
    expect(g).toContain('downloadFull(p)');
    expect(g).toContain('Video terkirim ke Editor');
  });
  it('tombol kirim di panel editor (PC) + dialog penjelasan dari menu konteks', () => {
    const g = read('src/screens/GalleryScreen.tsx');
    expect(g).toContain('Kirim video ini ke Editor');
    expect(g).toContain('onSendEditor(p)');
    expect(g).toContain('okLabel: \'Kirim ke Editor\'');
    expect(g).toContain('EDITOR_NOTE'); // catatan jujur R115 dipakai ulang
  });
  it('pulihan Studio HP: modal tingkat galeri + tombol dari kartu Detail', () => {
    const g = read('src/screens/GalleryScreen.tsx');
    expect(g).toContain('setStudioP');
    expect(g).toContain('onStudio={setStudioP}');
    expect(g).toContain('Buka Studio video');
    expect(g).toContain('!editorPcOk() && !!veEng'); // HP + mesin render ada
  });
});

describe('R116 — versi naik', () => {
  it('paket 3.0.3 · APP 3.12 · SW tetap v37 (tak berubah R121)', () => {
    expect(read('package.json')).toContain('"version": "3.0.5"');
    expect(read('src/lib/settings.ts')).toContain("APP_VERSION = '3.14'");
    expect(read('public/sw.js')).toContain("const VERSION = 'v37'");
  });
});
