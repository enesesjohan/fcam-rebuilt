// R116 — JEMBATAN GALERI → EDITOR (opsi 1 pengguna 2026-12-09, PC/laptop):
// tombol "Kirim video ini ke Editor" di kartu Detail / menu konteks video.
// Cara kerja (tab editor = aplikasi OpenReel di /editor/, satu origin):
//   1. kirim berkas lewat BroadcastChannel 'ocami-editor' (structured clone
//      menyalin Blob — video tidak pernah melewati server). Tiap kiriman
//      punya ID unik; editor yang sudah terbuka menjawab 'editor-import-ack'
//      dan menolak kiriman ID yang sudah diimpor (dedupe — pengulangan dari
//      pengirim tidak pernah menjadi impor ganda);
//   2. bila belum dijawab ±350 ms (masih dalam jendela aktivasi klik, aman
//      dari pemblokir pop-up) → buka tab baru /editor/ (window.open
//      '_blank noopener' — pola R115), lalu terus kirim ulang sampai
//      dijawab (BroadcastChannel TIDAK menampung pesan untuk pendengar
//      yang belum ada — pengulangan itu wajib);
//   3. skrip kecil yang disuntik ke dist editor (scripts/editor/ocami-bridge.js,
//      dipasang postprocess + langsung ke dist terpasang oleh r116.sh)
//      menerima berkas, menunggu panel media OpenReel siap (input impor),
//      lalu memasukkannya seperti dijatuhkan pemakai (DataTransfer →
//      input.files → event change — kontrak DOM standar, tanpa menyentuh
//      internal OpenReel yang di-minify).
// Murni sebisanya (payload/ack bisa diuji — tests/r116-editorbridge.test.ts);
// bagian DOM dijaga minimal & selalu try/catch (editor boleh dibuka manual).
export interface EditorFile { name: string; mime: string; blob: Blob }

export const EDITOR_CHANNEL = 'ocami-editor';
export const ACK_MARK = 'editor-import-ack';
export const SEND_MARK = 'editor-import';
export const MAX_KIRIM_ULANG = 14; // ±25 dtk total — tab editor besar butuh waktu memuat
export const JEDA_ACK_MS = 350; // tunggu editor-yang-sudah-terbuka menjawab sebelum buka tab baru

export interface EditorPayload {
  __ocami: string;
  id: string;
  files: { name: string; mime: string; blob: Blob }[];
}

/** Bentuk pesan kirim berkas — ID unik per kiriman (murni — diuji; ID dipakai
 *  jembatan editor untuk dedupe sehingga pengulangan tak jadi impor ganda). */
export function buildEditorPayload(files: readonly EditorFile[], id: string): EditorPayload {
  return {
    __ocami: SEND_MARK,
    id,
    files: files.map((f) => ({ name: f.name || 'video.mp4', mime: f.mime || 'video/mp4', blob: f.blob })),
  };
}

/** Apakah pesan masuk adalah jawaban editor (murni — diuji). */
export function isEditorAck(d: unknown): boolean {
  return !!d && typeof d === 'object' && (d as Record<string, unknown>).__ocami === ACK_MARK;
}

/** Kirim berkas ke editor; hasil: delivered = editor menjawab ack. Tab baru
 *  hanya dibuka bila editor belum menjawab (tidak menumpuk tab). */
export function sendToEditorTab(files: readonly EditorFile[]): Promise<{ delivered: boolean; tabBaru: boolean }> {
  return new Promise((resolve) => {
    if (typeof window === 'undefined' || typeof BroadcastChannel === 'undefined') {
      resolve({ delivered: false, tabBaru: false });
      return;
    }
    let id = '';
    try { id = crypto.randomUUID(); } catch { id = 'ed-' + Date.now() + '-' + Math.random().toString(36).slice(2, 8); }
    const payload = buildEditorPayload(files, id);
    let selesai = false;
    let tabBaru = false;
    let coba = 0;
    let ch: BroadcastChannel | null = null;
    const rampung = (delivered: boolean) => {
      if (selesai) return;
      selesai = true;
      try { ch?.close(); } catch { /* */ }
      resolve({ delivered, tabBaru });
    };
    try {
      ch = new BroadcastChannel(EDITOR_CHANNEL);
      ch.onmessage = (ev: MessageEvent) => { if (isEditorAck(ev.data)) rampung(true); };
    } catch { ch = null; }
    const kirim = () => {
      if (selesai) return;
      if (coba >= MAX_KIRIM_ULANG) { rampung(false); return; }
      coba++;
      try { ch?.postMessage(payload); } catch { /* editor belum siap — ulangi */ }
      setTimeout(kirim, Math.min(2500, 700 + coba * 400));
    };
    kirim(); // kiriman pertama: editor-yang-sudah-terbuka menjawab dari sini
    // belum dijawab setelah jeda pendek → editor belum terbuka: buka tab baru
    setTimeout(() => {
      if (selesai || tabBaru) return;
      tabBaru = true;
      window.open('/editor/', '_blank', 'noopener'); // noopener = pola aman R115
    }, JEDA_ACK_MS);
  });
}
