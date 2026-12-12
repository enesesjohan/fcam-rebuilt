/* R116 — JEMBATAN OCAMI → EDITOR (dipasang di dist OpenReel oleh
 * scripts/editor/postprocess-openreel.mjs & r116.sh; sumber kebenaran:
 * repo utama scripts/editor/ocami-bridge.js).
 * Galeri aplikasi utama (satu origin) mengirim video lewat BroadcastChannel
 * 'ocami-editor'; skrip ini memasukkannya ke panel media OpenReel PERSIS
 * seperti dijatuhkan pemakai: DataTransfer -> input.files -> event 'change'
 * (kontrak DOM standar — tidak menyentuh internal OpenReel yang di-minify,
 * jadi tahan terhadap pembaruan dist).
 * Perilaku:
 *   - tiap kiriman di-ACK seketika (__ocami:'editor-import-ack') supaya
 *     pengirim berhenti mengulang;
 *   - dedupe ID: kiriman ulang (pengirim belum sempat berhenti) TIDAK jadi
 *     impor ganda;
 *   - bila panel media belum ada (masih di halaman pilih/buat proyek), video
 *     ditahan: pil melayang "menunggu proyek" + MutationObserver memasukkan
 *     begitu input impor muncul. */
(function () {
  'use strict';
  if (window.__ocamiBridge) return; // jangan dobel-init
  window.__ocamiBridge = true;
  if (typeof BroadcastChannel === 'undefined') return;

  var SEND = 'editor-import';
  var ACK = 'editor-import-ack';
  var tahan = null; // { id, files:[File], n }

  function ack() {
    try { kanal.postMessage({ __ocami: ACK }); } catch (e) { /* */ }
  }

  var kanal;
  try {
    kanal = new BroadcastChannel('ocami-editor');
  } catch (e) { return; }

  /* Cari input impor media OpenReel: <input type=file multiple> yang menerima
   * video. Utama: input panel media (accept memuat video+audio+gambar).
   * Cadangan: input lain yang multiple & menerima video. */
  function cariInput() {
    var semua = document.querySelectorAll('input[type=file]');
    var cadangan = null;
    for (var i = 0; i < semua.length; i++) {
      var el = semua[i];
      if (el.disabled || !el.multiple) continue;
      var a = (el.getAttribute('accept') || '').toLowerCase();
      if (a.indexOf('video') < 0) continue;
      if (a.indexOf('audio') >= 0 && a.indexOf('image') >= 0) return el; // panel media
      if (!cadangan) cadangan = el;
    }
    return cadangan;
  }

  function masukkan() {
    if (!tahan) return true;
    var inp = cariInput();
    if (!inp) return false;
    try {
      var dt = new DataTransfer();
      for (var i = 0; i < tahan.files.length; i++) dt.items.add(tahan.files[i]);
      inp.files = dt.files;
      inp.dispatchEvent(new Event('change', { bubbles: true }));
      var n = tahan.n;
      tahan = null;
      pil(true, n + ' media dari galeri Ocami sudah masuk ke Editor');
      return true;
    } catch (e) {
      return false;
    }
  }

  /* Pil melayang di bawah tengah — status jembatan (menunggu/sukses/gagal). */
  var pilEl = null;
  function pil(sukses, teks) {
    if (pilEl) { try { pilEl.remove(); } catch (e) { /* */ } pilEl = null; }
    if (teks == null) return;
    var d = document.createElement('div');
    d.setAttribute('role', 'status');
    d.style.cssText = 'position:fixed;left:50%;bottom:18px;transform:translateX(-50%);z-index:2147483000;'
      + 'display:flex;align-items:center;gap:10px;max-width:min(92vw,560px);padding:10px 14px;border-radius:12px;'
      + 'background:' + (sukses === true ? '#10241a' : sukses === false ? '#2a1416' : '#101322') + ';'
      + 'color:#e8ebf2;font:13px/1.45 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;'
      + 'border:1px solid ' + (sukses === true ? '#2c6e4e' : sukses === false ? '#7e2d33' : '#2b3350') + ';'
      + 'box-shadow:0 6px 24px rgba(0,0,0,.45);';
    var s = document.createElement('span');
    s.textContent = teks;
    s.style.cssText = 'flex:1;min-width:0;';
    d.appendChild(s);
    if (sukses === true) {
      setTimeout(function () { if (pilEl === d) { try { d.remove(); } catch (e) { /* */ } pilEl = null; } }, 4200);
    } else {
      var ulang = document.createElement('button');
      ulang.textContent = 'Coba impor';
      ulang.style.cssText = 'flex:none;border:1px solid #3d466b;background:#1a2140;color:#dbe2f5;padding:6px 10px;border-radius:8px;font:inherit;cursor:pointer;';
      ulang.onclick = function () { if (!masukkan()) pil(false, 'Panel media Editor belum siap — buka/buat proyek dulu, lalu tekan Coba impor.'); };
      var buang = document.createElement('button');
      buang.textContent = '\u00d7';
      buang.setAttribute('aria-label', 'Buang kiriman');
      buang.style.cssText = 'flex:none;border:none;background:transparent;color:#9aa3bd;font:inherit;font-size:16px;cursor:pointer;padding:2px 4px;';
      buang.onclick = function () { tahan = null; pil(null, null); };
      d.appendChild(ulang);
      d.appendChild(buang);
    }
    document.body.appendChild(d);
    pilEl = d;
  }

  kanal.onmessage = function (ev) {
    var d = ev.data;
    if (!d || d.__ocami !== SEND || !Array.isArray(d.files) || !d.files.length) return;
    ack(); // pengirim boleh berhenti mengulang
    if (tahan && tahan.id === d.id) return; // dedupe — sudah dipegang/diimpor
    var files = [];
    for (var i = 0; i < d.files.length; i++) {
      var f = d.files[i];
      if (!f || !f.blob) continue;
      files.push(new File([f.blob], f.name || 'video.mp4', { type: f.mime || 'video/mp4' }));
    }
    if (!files.length) { pil(false, 'Kiriman dari galeri Ocami tidak terbaca — coba kirim ulang.'); return; }
    tahan = { id: d.id, files: files, n: files.length };
    if (!masukkan()) {
      pil(null, files.length + ' media dari galeri Ocami menunggu — buka/buat proyek di Editor, video masuk otomatis.');
    }
  };

  /* begitu proyek dibuka & panel media muncul, video yang ditahan langsung masuk */
  try {
    new MutationObserver(function () { if (tahan) masukkan(); })
      .observe(document.documentElement, { childList: true, subtree: true });
  } catch (e) { /* */ }
})();
