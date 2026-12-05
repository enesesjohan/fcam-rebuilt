#!/usr/bin/env bash
# ============================================================================
# BLOK-R86 — 4 MASUKAN LAPANGAN (screenshot pengguna 2026-11-18)
# Pemilik & penerbit kode PWA: Z.ai · pola blok R83-C/R84/R85 (copy-paste)
#
#   (A) PIL FOTO & VIDEO DIPISAH — dua pil terpisah KIRI (FOTO) & KANAN (VIDEO)
#       di baris bawah pratinjau, persis coretan merah di screenshot ("rawan
#       salah pencet. sangat rawan. berlaku di setiap tema"). Lanskap pun
#       terpisah (renggang, atas-tengah). Aktif = pil putih pekat senada pil
#       zoom; tema kamera hanya mewarnai ulang.
#   (B) BUG "foto posisi potrait, hasilnya landscape": jepretan kini WYSIWYG —
#       kanvas still dipotong ke bidangan yang TERLIHAT di pratinjau
#       (object-fit: cover; akar: still sensor penuh melintang walau pratinjau
#       tegak). Rasio 4:3/16:9 kini IKUT ORIENTASI (tegak = 3:4 / 9:16).
#       Jalur native APK tidak disentuh.
#   (C) METER PUNCAK video dirampingkan: pil 112×40 senada tombol Frame
#       (latar/border sama persis), 12 segmen, label kecil.
#   (D) "sendat-sendat setelah memfoto": selama layar kamera terbuka — 12 dtk
#       pertama pasca-jepret unggah DITUNDA total, lalu dibatasi ±200 KB/s
#       (bongkah 512 KB via rute berkelah R81 yang dibuka utk semua jenis);
#       kamera tertutup / aplikasi tersembunyi = kecepatan penuh. Tarik
#       sinkronisasi = metadata kecil, diberi jeda antar halaman.
#
# Versi 2.82 → 2.83 · TANPA perubahan manifest/ikon/SW/scope.
# ============================================================================
set -u
BASIS="/opt/fcam-rebuilt"
echo "BLOK-R86 · basis: $BASIS · patcher: scripts/r86/r86_patch.mjs"
echo "== R86 PATCHER: masukan lapangan — pil terpisah · WYSIWYG · meter ramping · unggah hemat == $(date -u +%Y-%m-%dT%H:%M:%S).000Z =="
echo "BASIS: $BASIS"
echo

echo "== [1] gerbang =="
if [ ! -d "$BASIS" ]; then echo "  gerbang GAGAL: basis tidak ada"; exit 1; fi
cd "$BASIS" || { echo "  gerbang GAGAL: tidak bisa cd"; exit 1; }
command -v node >/dev/null 2>&1 || { echo "  gerbang GAGAL: node tidak ada"; exit 1; }
command -v npx  >/dev/null 2>&1 || { echo "  gerbang GAGAL: npx tidak ada"; exit 1; }
[ -f vitest.config.ts ] || { echo "  gerbang GAGAL: vitest.config.ts (R84) tidak ada — dasar salah"; exit 1; }
echo "  gerbang OK · node $(node -v)"
echo

echo "== [2] GUARD (tri-state) =="
ST="src/lib/settings.ts"
if grep -q "APP_VERSION = '2.83'" "$ST" 2>/dev/null; then
  echo "  settings.ts: R86 dikenali -> SUDAH DIPASANG (blok tidak mengubah apa pun)"
  echo "  (bila maksudnya menjalankan ulang uji/deploy: npx vitest run && npx wrangler deploy)"
  exit 0
elif grep -q "APP_VERSION = '2.82'" "$ST" 2>/dev/null; then
  echo "  settings.ts: R85 (2.82) dikenali -> PASANG"
else
  echo "  settings.ts: versi tidak dikenal -> STOP (dasar bukan R85 bersih)"; exit 1
fi
if grep -q '"version": "2.82.0"' package.json; then echo "  package.json: 2.82.0 dikenali -> PASANG"
elif grep -q '"version": "2.83.0"' package.json; then echo "  package.json: sudah 2.83.0 -> STOP (setengah terpasang? pulihkan dari scripts/patch-backups/ *.r86)"; exit 1
else echo "  package.json: versi tidak dikenal -> STOP"; exit 1; fi
if grep -q 'className="modepill"' src/screens/CameraScreen.tsx && grep -q 'zoompills' src/screens/CameraScreen.tsx; then
  echo "  CameraScreen.tsx: pra-R86 utuh (modepill masih satu pil) -> AMAN dipatch"
else
  echo "  CameraScreen.tsx: penanda pra-R86 tidak utuh -> STOP"; exit 1
fi
if grep -q "kind === 'video' && b.chunked === true" worker/src/uploads.ts; then
  echo "  worker/uploads.ts: gerbang berkelah R81 (video-only) utuh -> AMAN dipatch"
else
  echo "  worker/uploads.ts: penanda pra-R86 tidak utuh -> STOP"; exit 1
fi
echo

echo "== [3] pasang =="
mkdir -p scripts/r86
cat > scripts/r86/r86_patch.mjs <<'R86_PATCH_EOF'
#!/usr/bin/env node
// R86 PATCHER — 4 MASUKAN LAPANGAN (screenshot pengguna 2026-11-18).
// Pemilik kode: Z.ai. Jalur: blok r86-blok.sh menulis berkas ini lalu
// menjalankannya. Idempoten-guard: berhenti rapi bila R86 sudah terpasang.
//
//  (A) PIL FOTO & VIDEO DIPISAH (coretan merah di screenshot: "rawan salah
//      pencet. sangat rawan. berlaku di setiap tema"): toggle mode SATU pil
//      diganti DUA PIL TERPISAH — FOTO di KIRI, VIDEO di KANAN baris bawah
//      pratinjau (posisi persis coretan merah). Tidak pernah bersebelahan.
//      Lanskap: tetap dua pil terpisah (renggang) di atas-tengah.
//  (B) BUG "foto posisi potrait, hasilnya landscape": still sensor penuh
//      (ImageCapture/bump) berorientasi melintang walau pratinjau tegak;
//      pratinjau memakai object-fit:cover → pengguna hanya melihat potongan
//      tengah, tapi foto tersimpan = sensor penuh (melintang, FOV lebih
//      lebar dari yang dilihat). FIX WYSIWYG: capture()/grabFrame() memotong
//      kanvas hasil ke bidangan yang TERLIHAT (coverCrop → coverRect, sudah
//      ada sejak R57 untuk peaking) + cropRect jadi SADAR-ORIENTASI (kanvas
//      tegak + 4:3 = 3:4 TEGAK, bukan potongan 4:3 melintang dari tengah).
//      Jalur native APK tidak disentuh (rotasi sudah diterapkan Java).
//  (C) METER PUNCAK ramping (video): kotak 138×40 radius-9 → PIL 112×40
//      radius-999 SENADA tombol "Frame" (latar/border sama persis), 12
//      segmen + label mengecil (peakLayout murni, diuji).
//  (D) "sendat-sendat setelah memfoto" (autosave unggah otomatis): selama
//      layar Kamera terbuka — (1) 12 dtk pertama setelah SETIAP hasil baru,
//      antrean unggah DITUNDA total (pratinjau stabil dulu; phash ikut
//      tertunda); (2) setelahnya unggah tetap jalan namun DIBATASI ±200 KB/s
//      (bongkah 512 KB + jeda antar-bongkah) lewat rute berkelah R81 yang
//      kini DIBUKA UNTUK SEMUA JENIS berkas (worker: chunked tidak lagi
//      video-only — klien yang memutuskan); (3) tarik perubahan (metadata
//      kecil) diberi jeda antar halaman. Kamera tertutup / aplikasi
//      tersembunyi → kecepatan penuh seperti biasa.
//  BARU: tests/r86-lapangan.test.ts (20 uji murni). Versi 2.82 → 2.83.
//  TANPA perubahan manifest / ikon / SW / scope (notif LLM-PCMED ringan).
import fs from 'node:fs';
import path from 'node:path';

const BASIS = process.argv[2] || '/opt/fcam-rebuilt';
const log = (m) => console.log(m);
const fail = (m) => { console.error('GAGAL: ' + m); process.exit(1); };

function read(rel) { return fs.readFileSync(path.join(BASIS, rel), 'utf8'); }
function write(rel, s) { fs.writeFileSync(path.join(BASIS, rel), s); }
function backup(rel) {
  const dst = path.join(BASIS, 'scripts/patch-backups', rel + '.r86');
  fs.mkdirSync(path.dirname(dst), { recursive: true });
  fs.copyFileSync(path.join(BASIS, rel), dst);
  return path.relative(BASIS, dst);
}
function once(src, oldStr, newStr, label) {
  const n = src.split(oldStr).length - 1;
  if (n !== 1) fail('penanda [' + label + '] ' + (n === 0 ? 'tidak ditemukan' : 'ambigu ' + n + 'x'));
  return src.replace(oldStr, newStr);
}

// ---- GUARD: tri-state ----
const st = read('src/lib/settings.ts');
const pj = read('package.json');
if (st.includes("APP_VERSION = '2.83'")) { log('  settings.ts: R86 SUDAH terpasang — tidak ada yang dilakukan.'); process.exit(0); }
if (!st.includes("APP_VERSION = '2.82'")) fail('settings.ts bukan 2.82 (pasca-R85) — dasar tidak dikenal.');
if (pj.includes('"version": "2.83.0"')) fail('package.json sudah 2.83.0 tapi settings belum — setengah terpasang? pulihkan dari scripts/patch-backups/ (berkas *.r86).');
if (!pj.includes('"version": "2.82.0"')) fail('package.json bukan 2.82.0 — dasar tidak dikenal.');
for (const [rel, marker] of [
  ['src/screens/CameraScreen.tsx', 'className="modepill"'],
  ['src/screens/CameraScreen.tsx', "import { getSyncStatus, getCapPolicy, isProjectLimited, subscribeSync } from '../lib/sync';"],
  ['src/camera/useCamera.ts', 'restoreAfterBump'],
  ['src/camera/useCamera.ts', "import { cropRect, drawWatermark } from './promode';"],
  ['src/camera/promode.ts', 'export function cropRect'],
  ['src/lib/waveform.ts', 'export class PeakMeter'],
  ['src/lib/sync.ts', 'CHUNK_UPLOAD_THRESHOLD'],
  ['src/lib/photos.ts', "import { kick } from './sync';"],
  ['worker/src/uploads.ts', "kind === 'video' && b.chunked === true"],
  ['src/styles/app.css', '.peakmet'],
]) { if (!read(rel).includes(marker)) fail('penanda pra-R86 tidak ada di ' + rel + ' (' + marker + ')'); }
log('  GUARD OK: dasar R85 (2.82) dikenali.');

// ================ 1. src/camera/promode.ts — cropRect sadar-orientasi ================
{
  const rel = 'src/camera/promode.ts';
  let s = read(rel);
  const bak = backup(rel);
  s = once(s,
`export function cropRect(w: number, h: number, a: AspectOpt): { sx: number; sy: number; sw: number; sh: number } | null {
  const r = aspectNum(a);
  if (!r || w <= 0 || h <= 0) return null;`,
`export function cropRect(w: number, h: number, a: AspectOpt): { sx: number; sy: number; sw: number; sh: number } | null {
  let r = aspectNum(a);
  if (!r || w <= 0 || h <= 0) return null;
  // R86: rasio mengikuti ORIENTASI bidangan — kanvas tegak (w<h) + 4:3 berarti
  // 3:4 TEGAK (dulu: dipotong jadi 4:3 melintang dari tengah — tidak ada kamera
  // yang begitu; kini konsisten dgn perbaikan WYSIWYG di useCamera). Murni —
  // diuji di tests/r86-lapangan.test.ts.
  if (w < h && r > 1) r = 1 / r;`,
  'cropRect-orientasi');
  write(rel, s);
  log('  promode.ts: cropRect sadar-orientasi (cadangan: ' + bak + ')');
}

// ================ 2. src/lib/waveform.ts — peakLayout + meter kompak ================
{
  const rel = 'src/lib/waveform.ts';
  let s = read(rel);
  const bak = backup(rel);
  s = once(s,
`/* ------------------------------------------------------------------ */
/* PeakMeter — meter puncak L/R hijau→kuning→merah (rekam video)       */
/* ------------------------------------------------------------------ */`,
`/** R86: tata letak meter puncak KOMPAK — pil ramping (CSS 112×40) seukuran
 *  tombol Ambil Frame: 12 segmen, label L/R/MONO mengecil, dua baris muat
 *  rapi. Murni — diuji di tests/r86-lapangan.test.ts. */
export function peakLayout(pw: number, ph: number, dpr: number, stereo: boolean): { rows: number; pad: number; labW: number; rowH: number; barW: number; segN: number; segGap: number; segW: number; segH: number } {
  const rows = stereo ? 2 : 1;
  const pad = Math.max(2, Math.round(2.5 * dpr));
  const labW = Math.round((stereo ? 12 : 26) * dpr);
  const rowH = (ph - pad * (rows + 1)) / rows;
  const barW = Math.max(0, pw - labW - pad * 2);
  const segN = 12;
  const segGap = Math.max(1, Math.round(dpr));
  const segW = (barW - segGap * (segN - 1)) / segN;
  const segH = Math.max(2, rowH - segGap * 2);
  return { rows, pad, labW, rowH, barW, segN, segGap, segW, segH };
}

/* ------------------------------------------------------------------ */
/* PeakMeter — meter puncak L/R hijau→kuning→merah (rekam video)       */
/* ------------------------------------------------------------------ */`,
  'peakLayout-baru');
  s = once(s,
`  private draw(cv: HTMLCanvasElement) {
    const f = fit(cv);
    if (!f) return;
    const { g, pw, ph, dpr } = f;
    g.clearRect(0, 0, pw, ph);
    const rows = this.stereo ? 2 : 1;
    const pad = Math.round(3 * dpr);
    const labW = Math.round(26 * dpr); // ruang label L/R/MONO
    const rowH = (ph - pad * (rows + 1)) / rows;
    const barW = pw - labW - pad * 2;
    const segN = 16;
    const segGap = Math.max(1, Math.round(dpr));
    const segW = (barW - segGap * (segN - 1)) / segN;
    const segH = Math.max(2, rowH - segGap * 2);
    for (let r = 0; r < rows; r++) {
      const chIdx = this.stereo ? r : 0;
      const y = pad + r * (rowH + pad);
      // label saluran
      g.font = \`700 \${Math.max(8, Math.round(8.5 * dpr))}px -apple-system, system-ui, sans-serif\`;
      g.textBaseline = 'middle';
      g.fillStyle = 'rgba(255,255,255,.75)';
      g.fillText(this.stereo ? (r === 0 ? 'L' : 'R') : 'MONO', pad, y + rowH / 2);
      // bar tersegmen
      const lit = this.disp[chIdx] * segN;
      for (let s = 0; s < segN; s++) {
        const x = labW + pad + s * (segW + segGap);
        const on = s < lit;
        g.fillStyle = on ? segColor(s / (segN - 1)) : 'rgba(255,255,255,.13)';
        if (typeof g.roundRect === 'function') {
          g.beginPath();
          g.roundRect(x, y + (rowH - segH) / 2, Math.max(1, segW), segH, Math.min(segW / 2, 2 * dpr));
          g.fill();
        } else g.fillRect(x, y + (rowH - segH) / 2, Math.max(1, segW), segH);
      }
      // tanda puncak (peak-hold) — segmen terang pada level tertinggi
      const hp = Math.min(segN - 1, Math.floor(this.hold[chIdx] * segN));
      if (this.hold[chIdx] > 0.03) {
        g.fillStyle = '#ffffff';
        const x = labW + pad + hp * (segW + segGap);
        if (typeof g.roundRect === 'function') {
          g.beginPath();
          g.roundRect(x, y + (rowH - segH) / 2, Math.max(1, segW), segH, Math.min(segW / 2, 2 * dpr));
          g.fill();
        } else g.fillRect(x, y + (rowH - segH) / 2, Math.max(1, segW), segH);
      }
    }
  }`,
`  private draw(cv: HTMLCanvasElement) {
    const f = fit(cv);
    if (!f) return;
    const { g, pw, ph, dpr } = f;
    g.clearRect(0, 0, pw, ph);
    // R86: tata letak kompak via peakLayout (murni, diuji) — pil ramping
    // 112×40 seukuran tombol Ambil Frame (dulu kotak 138×40, 16 segmen).
    const L = peakLayout(pw, ph, dpr, this.stereo);
    for (let r = 0; r < L.rows; r++) {
      const chIdx = this.stereo ? r : 0;
      const y = L.pad + r * (L.rowH + L.pad);
      // label saluran
      g.font = '700 ' + Math.max(7, Math.round((this.stereo ? 7.5 : 8.5) * dpr)) + 'px -apple-system, system-ui, sans-serif';
      g.textBaseline = 'middle';
      g.fillStyle = 'rgba(255,255,255,.75)';
      g.fillText(this.stereo ? (r === 0 ? 'L' : 'R') : 'MONO', L.pad, y + L.rowH / 2);
      // bar tersegmen
      const lit = this.disp[chIdx] * L.segN;
      for (let s = 0; s < L.segN; s++) {
        const x = L.labW + L.pad + s * (L.segW + L.segGap);
        const on = s < lit;
        g.fillStyle = on ? segColor(s / (L.segN - 1)) : 'rgba(255,255,255,.13)';
        if (typeof g.roundRect === 'function') {
          g.beginPath();
          g.roundRect(x, y + (L.rowH - L.segH) / 2, Math.max(1, L.segW), L.segH, Math.min(L.segW / 2, 2 * dpr));
          g.fill();
        } else g.fillRect(x, y + (L.rowH - L.segH) / 2, Math.max(1, L.segW), L.segH);
      }
      // tanda puncak (peak-hold) — segmen terang pada level tertinggi
      const hp = Math.min(L.segN - 1, Math.floor(this.hold[chIdx] * L.segN));
      if (this.hold[chIdx] > 0.03) {
        g.fillStyle = '#ffffff';
        const x = L.labW + L.pad + hp * (L.segW + L.segGap);
        if (typeof g.roundRect === 'function') {
          g.beginPath();
          g.roundRect(x, y + (L.rowH - L.segH) / 2, Math.max(1, L.segW), L.segH, Math.min(L.segW / 2, 2 * dpr));
          g.fill();
        } else g.fillRect(x, y + (L.rowH - L.segH) / 2, Math.max(1, L.segW), L.segH);
      }
    }
  }`,
  'peakmeter-draw');
  write(rel, s);
  log('  waveform.ts: peakLayout + meter kompak (cadangan: ' + bak + ')');
}

// ================ 3. src/camera/useCamera.ts — WYSIWYG ================
{
  const rel = 'src/camera/useCamera.ts';
  let s = read(rel);
  const bak = backup(rel);
  s = once(s,
`import { cropRect, drawWatermark } from './promode';`,
`import { coverRect, cropRect, drawWatermark } from './promode'; // R86: +coverRect (WYSIWYG)`,
  'usecamera-import');
  s = once(s,
`  /** Frame pratinjau apa adanya (fallback akhir — perilaku pra-R75). */
  const plainFrame = (v: HTMLVideoElement): HTMLCanvasElement | null => {
    if (!v.videoWidth) return null;
    const c = document.createElement('canvas');
    c.width = v.videoWidth; c.height = v.videoHeight;
    c.getContext('2d')!.drawImage(v, 0, 0);
    return c;
  };`,
`  /** Frame pratinjau apa adanya (fallback akhir — perilaku pra-R75). */
  const plainFrame = (v: HTMLVideoElement): HTMLCanvasElement | null => {
    if (!v.videoWidth) return null;
    const c = document.createElement('canvas');
    c.width = v.videoWidth; c.height = v.videoHeight;
    c.getContext('2d')!.drawImage(v, 0, 0);
    return c;
  };

  /** R86: WYSIWYG — potong kanvas hasil jepret ke bidangan yang TERLIHAT
   *  pengguna di pratinjau (object-fit: cover). Akar bug "foto posisi tegak,
   *  hasilnya melintang": still sensor penuh (ImageCapture / bump resolusi)
   *  berorientasi melintang walau pratinjau tegak; tanpa potong ini foto =
   *  sensor penuh (melintang, FOV jauh lebih lebar dari pratinjau). Memakai
   *  coverRect (promode, sejak R57 dipakai peaking) — matematika sama,
   *  tinggal diterapkan ke hasil jepret. Jalur native APK TIDAK memakai ini
   *  (rotasi sudah diterapkan Java di still sensor). */
  const coverCrop = (c: HTMLCanvasElement, v: HTMLVideoElement | null): HTMLCanvasElement => {
    const dw = v?.clientWidth ?? 0;
    const dh = v?.clientHeight ?? 0;
    if (!dw || !dh || !c.width || !c.height) return c;
    const r = coverRect(c.width, c.height, dw, dh);
    if (Math.abs(r.sw - c.width) < 2 && Math.abs(r.sh - c.height) < 2) return c; // sejajar — tak perlu
    const c2 = document.createElement('canvas');
    c2.width = r.sw; c2.height = r.sh;
    c2.getContext('2d')!.drawImage(c, r.sx, r.sy, r.sw, r.sh, 0, 0, r.sw, r.sh);
    return c2;
  };`,
  'covercrop-baru');
  s = once(s,
`    const t = stream.current?.getVideoTracks()[0];
    const c = await stillCanvas(t, videoRef.current);
    if (!c) throw new Error('Kamera belum siap.');
    return canvasBlob(finishCanvas(c, aspect, watermark), q);`,
`    const t = stream.current?.getVideoTracks()[0];
    const c = await stillCanvas(t, videoRef.current);
    if (!c) throw new Error('Kamera belum siap.');
    // R86: WYSIWYG — hasil = bidangan yang TERLIHAT di pratinjau, bukan
    // sensor penuh. (Jalur native di atas tidak lewat sini.)
    return canvasBlob(finishCanvas(coverCrop(c, videoRef.current), aspect, watermark), q);`,
  'capture-wysiwyg');
  s = once(s,
`    const c = document.createElement('canvas');
    c.width = v.videoWidth; c.height = v.videoHeight;
    c.getContext('2d')!.drawImage(v, 0, 0);
    return canvasBlob(finishCanvas(c, opts?.aspect ?? 'free', opts?.watermark ?? ''), tierSpec().jpegQ);`,
`    const c = document.createElement('canvas');
    c.width = v.videoWidth; c.height = v.videoHeight;
    c.getContext('2d')!.drawImage(v, 0, 0);
    // R86: WYSIWYG — frame saat merekam pun dipotong ke bidangan pratinjau.
    return canvasBlob(finishCanvas(coverCrop(c, v), opts?.aspect ?? 'free', opts?.watermark ?? ''), tierSpec().jpegQ);`,
  'grabframe-wysiwyg');
  write(rel, s);
  log('  useCamera.ts: coverCrop WYSIWYG di capture+grabFrame (cadangan: ' + bak + ')');
}

// ================ 4. src/screens/CameraScreen.tsx — pil terpisah + sinyal kamera ================
{
  const rel = 'src/screens/CameraScreen.tsx';
  let s = read(rel);
  const bak = backup(rel);
  s = once(s,
`import { getSyncStatus, getCapPolicy, isProjectLimited, subscribeSync } from '../lib/sync';`,
`import { getSyncStatus, getCapPolicy, isProjectLimited, subscribeSync, setCameraSyncBusy } from '../lib/sync';`,
  'cs-import-sync');
  s = once(s,
`        {cam.status === 'live' && !cam.recording && (
          <div className="modepill" role="radiogroup" aria-label="Mode kamera">
            <button className={cam.mode === 'photo' ? 'sel' : ''} role="radio" aria-checked={cam.mode === 'photo'} onClick={() => { cancelCountdown(); if (fotoBlocked) { toast(policy === 'blokir' ? BLOKIR_MSG : 'Perangkat Anda didelegasikan Untuk Video', 'info', 4200); return; } cam.setMode('photo'); }}>FOTO</button>
            <button className={cam.mode === 'video' ? 'sel' : ''} role="radio" aria-checked={cam.mode === 'video'} disabled={nat && cam.videoOk === false} title={nat && cam.videoOk === false ? 'Perekaman video tidak didukung perangkat ini' : undefined} onClick={() => { cancelCountdown(); if (vidBlocked) { toast(policy === 'blokir' ? BLOKIR_MSG : 'Perangkat Anda didelegasikan Untuk Foto', 'info', 4200); return; } cam.setMode('video'); }}>VIDEO</button>
          </div>
        )}`,
`        {/* R86: FOTO & VIDEO DIPISAH (coretan merah pengguna — "rawan salah
            pencet"): dua pil TERPISAH kiri & kanan, tidak pernah bersebelahan.
            Posisi & gaya diatur .moderow/.modebtn (app.css), berlaku semua tema. */}
        {cam.status === 'live' && !cam.recording && (
          <div className="moderow" role="radiogroup" aria-label="Mode kamera">
            <button className={'modebtn mb-foto' + (cam.mode === 'photo' ? ' sel' : '')} role="radio" aria-checked={cam.mode === 'photo'} onClick={() => { cancelCountdown(); if (fotoBlocked) { toast(policy === 'blokir' ? BLOKIR_MSG : 'Perangkat Anda didelegasikan Untuk Video', 'info', 4200); return; } cam.setMode('photo'); }}>FOTO</button>
            <button className={'modebtn mb-vid' + (cam.mode === 'video' ? ' sel' : '')} role="radio" aria-checked={cam.mode === 'video'} disabled={nat && cam.videoOk === false} title={nat && cam.videoOk === false ? 'Perekaman video tidak didukung perangkat ini' : undefined} onClick={() => { cancelCountdown(); if (vidBlocked) { toast(policy === 'blokir' ? BLOKIR_MSG : 'Perangkat Anda didelegasikan Untuk Foto', 'info', 4200); return; } cam.setMode('video'); }}>VIDEO</button>
          </div>
        )}`,
  'moderow-jsx');
  s = once(s,
`  useEffect(() => {
    if (recOpen) cam.suspend();
    else cam.unsuspend();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [recOpen]);`,
`  useEffect(() => {
    if (recOpen) cam.suspend();
    else cam.unsuspend();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [recOpen]);

  // R86: beri tahu mesin sinkronisasi bahwa kamera sedang dipakai — unggah
  // otomatis menurunkan diri (jeda 12 dtk pasca-jepret + kecepatan terbatas
  // ±200 KB/s) supaya memotret tetap mulus di jalur data lambat; kamera
  // ditutup → kecepatan penuh kembali segera.
  useEffect(() => {
    setCameraSyncBusy(true);
    return () => setCameraSyncBusy(false);
  }, []);`,
  'cs-efek-sync');
  write(rel, s);
  log('  CameraScreen.tsx: pil FOTO/VIDEO terpisah + efek setCameraSyncBusy (cadangan: ' + bak + ')');
}

// ================ 5. src/lib/sync.ts — hemat saat kamera terbuka ================
{
  const rel = 'src/lib/sync.ts';
  let s = read(rel);
  const bak = backup(rel);
  s = once(s,
`export const getCapPolicy = (): CapPolicy => capPolicy; // R49: dipakai CameraScreen`,
`export const getCapPolicy = (): CapPolicy => capPolicy; // R49: dipakai CameraScreen

// ---- R86: HEMAT SAMBIL MEMOTRET (keluhan: "sendat-sendat setelah memfoto") ----
// Selama layar Kamera terbuka & aplikasi terlihat, mesin sinkronisasi menurunkan
// diri: (1) 12 dtk pertama setelah SETIAP hasil baru (noteCapture dipanggil
// photos.saveDraft) antrean unggah DITUNDA total; (2) setelahnya unggah tetap
// jalan namun DIKECEPATAN-BATASI (bongkah 512 KB + jeda antar-bongkah =
// ±200 KB/s) lewat rute berkelah R81 yang kini terbuka untuk semua jenis
// berkas; (3) tarik perubahan (metadata kecil) diberi jeda antar-halaman.
// Kamera tertutup / aplikasi tersembunyi → kecepatan penuh seperti biasa.
// Foto/video tetap aman di perangkat sebelum terunggah (janji lama R70).
const sleep = (ms: number) => new Promise<void>((r) => setTimeout(r, ms));
let cameraOpen = false;
let holdUntil = 0;
export const CAPTURE_HOLD_MS = 12_000;
export const SLOW_CHUNK_BYTES = 512_000;
export const SLOW_BYTES_PER_SEC = 200_000;
export function setCameraSyncBusy(v: boolean) { cameraOpen = v; if (!v) kick(); }
export function noteCapture() { holdUntil = Date.now() + CAPTURE_HOLD_MS; }
export function holdActiveAt(now: number, holdUntilTs: number): boolean { return now < holdUntilTs; }
export function uploadHoldActive(): boolean { return holdActiveAt(Date.now(), holdUntil); }
export function slowLinkActive(): boolean {
  if (!cameraOpen) return false;
  try { if (document.hidden) return false; } catch { return true; } // lingkungan uji tanpa DOM
  return true;
}
/** R86: rencana unggah — berkelah atau tunggal, ukuran bongkah & jeda pelan.
 *  Murni — diuji di tests/r86-lapangan.test.ts. */
export function uploadPlan(size: number, kind: 'photo' | 'video' | 'audio', slow: boolean): { chunked: boolean; chunkSize: number; minMsPerChunk: number } {
  if (slow && size > SLOW_CHUNK_BYTES) return { chunked: true, chunkSize: SLOW_CHUNK_BYTES, minMsPerChunk: Math.round((SLOW_CHUNK_BYTES / SLOW_BYTES_PER_SEC) * 1000) };
  if (kind === 'video' && size > CHUNK_UPLOAD_THRESHOLD) return { chunked: true, chunkSize: CHUNK_UPLOAD_SIZE, minMsPerChunk: 0 };
  return { chunked: false, chunkSize: 0, minMsPerChunk: 0 };
}`,
  'sync-blok-r86');
  s = once(s,
`  for (let page = 0; page < 1000; page++) {`,
`  for (let page = 0; page < 1000; page++) {
    if (slowLinkActive()) await sleep(120); // R86: jeda kecil antar halaman saat kamera terbuka`,
  'pull-jeda');
  s = once(s,
`async function putChunked(uploadId: string, blob: Blob, mime: string, onProgress: (loaded: number, total: number) => void): Promise<void> {
  let sent = 0;
  let part = 0;
  let resumes = 0; // anti-lilit: batasi negosiasi ulang
  for (;;) {
    const end = Math.min(blob.size, sent + CHUNK_UPLOAD_SIZE);`,
`/** R86: opts.chunkSize (default 8 MB R81) + opts.minMsPerChunk — jeda minimal
 *  antar bongkah supaya kecepatan terbatas (mode hemat saat kamera terbuka). */
async function putChunked(uploadId: string, blob: Blob, mime: string, onProgress: (loaded: number, total: number) => void, opts?: { chunkSize?: number; minMsPerChunk?: number }): Promise<void> {
  const chunkSize = Math.max(64_000, Math.round(opts?.chunkSize ?? CHUNK_UPLOAD_SIZE));
  const minMs = Math.max(0, opts?.minMsPerChunk ?? 0);
  let sent = 0;
  let part = 0;
  let resumes = 0; // anti-lilit: batasi negosiasi ulang
  for (;;) {
    const end = Math.min(blob.size, sent + chunkSize);`,
  'putchunked-opts');
  s = once(s,
`    const piece = blob.slice(sent, end);
    try {
      await api.putChunk(uploadId, part, sent, piece, mime,
        (loaded) => onProgress(Math.min(sent + loaded, blob.size), blob.size));
    } catch (e) {`,
`    const piece = blob.slice(sent, end);
    const t0 = minMs > 0 ? Date.now() : 0;
    try {
      await api.putChunk(uploadId, part, sent, piece, mime,
        (loaded) => onProgress(Math.min(sent + loaded, blob.size), blob.size));
      if (minMs > 0) { const el = Date.now() - t0; if (el < minMs) await sleep(minMs - el); } // R86: batasi kecepatan
    } catch (e) {`,
  'putchunked-jeda');
  s = once(s,
`      // R50: anti-dobel — foto yang ditahan (kembar terdeteksi, menunggu keputusan`,
`      // R86: jeda pasca-jepret — selama kamera terbuka, 12 dtk pertama setelah
      // hasil baru antrean unggah DITUNDA total (pratinjau stabil dulu; hitung
      // pHash anti-dobel ikut tertunda karena ada di dalam uploadOne).
      if (slowLinkActive() && uploadHoldActive()) break;
      // R50: anti-dobel — foto yang ditahan (kembar terdeteksi, menunggu keputusan`,
  'run-hold');
  s = once(s,
`      const chunked = cur.kind === 'video' && blob.size > CHUNK_UPLOAD_THRESHOLD; // R81`,
`      const plan = uploadPlan(blob.size, cur.kind, slowLinkActive()); // R81 + R86 hemat-kamera`,
  'uploadone-plan');
  s = once(s,
`        chunked, // R81`,
`        chunked: plan.chunked, // R81 + R86 (foto pun berkelah saat kamera terbuka)`,
  'reserve-chunked');
  s = once(s,
`        if (chunked) await putChunked(uploadId, blob, cur.mime, prog);
        else await api.putContent(uploadId, blob, cur.mime, prog);`,
`        if (plan.chunked) await putChunked(uploadId, blob, cur.mime, prog, { chunkSize: plan.chunkSize, minMsPerChunk: plan.minMsPerChunk });
        else await api.putContent(uploadId, blob, cur.mime, prog);`,
  'uploadone-kirim');
  write(rel, s);
  log('  sync.ts: hemat-kamera (jeda pasca-jepret + kecepatan terbatas) (cadangan: ' + bak + ')');
}

// ================ 6. src/lib/photos.ts — noteCapture di saveDraft ================
{
  const rel = 'src/lib/photos.ts';
  let s = read(rel);
  const bak = backup(rel);
  s = once(s,
`import { kick } from './sync';`,
`import { kick, noteCapture } from './sync';`,
  'photos-import');
  s = once(s,
`  try { await putPhoto(rec); } catch (e) { await deleteBlob(id, loc); throw e; }
  if (kind === 'video') {`,
`  try { await putPhoto(rec); } catch (e) { await deleteBlob(id, loc); throw e; }
  noteCapture(); // R86: tunda unggah otomatis 12 dtk — pratinjau kamera stabil dulu
  if (kind === 'video') {`,
  'photos-noteCapture');
  write(rel, s);
  log('  photos.ts: saveDraft → noteCapture (cadangan: ' + bak + ')');
}

// ================ 7. worker/src/uploads.ts — berkelah terbuka semua jenis ================
{
  const rel = 'worker/src/uploads.ts';
  let s = read(rel);
  const bak = backup(rel);
  s = once(s,
`    const chunked = kind === 'video' && b.chunked === true;`,
`    const chunked = b.chunked === true; // R81: video besar; R86: dibuka utk semua jenis (foto pelan selama kamera terbuka — klien yang memutuskan)`,
  'worker-chunked');
  write(rel, s);
  log('  worker/uploads.ts: rute berkelah terbuka utk semua jenis (cadangan: ' + bak + ')');
}

// ================ 8. src/styles/app.css — meter ramping + pil terpisah ================
{
  const rel = 'src/styles/app.css';
  let s = read(rel);
  const bak = backup(rel);
  s = once(s,
`.peakmet { position: absolute; left: 10px; bottom: 12px; width: 138px; height: 40px; pointer-events: none; z-index: 4; background: rgba(0,0,0,.42); border-radius: 9px; border: 1px solid rgba(255,255,255,.16); }`,
`.peakmet { position: absolute; left: 10px; bottom: 12px; width: 112px; height: 40px; pointer-events: none; z-index: 4; background: rgba(0,0,0,.6); border-radius: 999px; border: 1px solid rgba(255,255,255,.28); } /* R86: pil ramping senada tombol Frame (dulu kotak 138×40 radius 9) */`,
  'peakmet-css');
  s = s + `
/* ===== R86: MASUKAN LAPANGAN — pil mode terpisah (FOTO kiri, VIDEO kanan) ===== */
/* (A) Dua pil TERPISAH di kiri & kanan baris bawah pratinjau (coretan merah
   pengguna: "rawan salah pencet. sangat rawan") — tidak pernah bersebelahan.
   Aktif = pil putih pekat, senada pil zoom. Kontainer tidak menangkap sentuhan
   (pointer-events:none) — hanya pil yang bisa diketuk. */
.moderow { position: absolute; left: 14px; right: 14px; bottom: 10px; display: flex; justify-content: space-between; align-items: center; z-index: 4; pointer-events: none; }
.modebtn { pointer-events: auto; min-height: 40px; padding: 0 22px; border-radius: 999px; background: rgba(0,0,0,.55); border: 1px solid rgba(255,255,255,.22); color: rgba(255,255,255,.62); font-size: var(--fs-xs); font-weight: 800; letter-spacing: .07em; text-shadow: 0 1px 6px rgba(0,0,0,.8); transition: transform .12s ease, background-color .15s ease, color .15s ease, border-color .15s ease; animation: slPop .25s cubic-bezier(.2, .8, .3, 1); }
.modebtn:active { transform: scale(.96); }
.modebtn.sel { background: rgba(255,255,255,.94); border-color: transparent; color: #101114; text-shadow: none; }
.modebtn:disabled { opacity: .45; }
/* Lanskap: tetap DUA PIL terpisah (renggang) di atas-tengah — tak menabrak
   rel alat kiri-atas (R68). */
.cam.cam-land .moderow { left: 50%; right: auto; bottom: auto; top: calc(10px + var(--safe-t)); transform: translateX(-50%); justify-content: center; gap: 16px; width: max-content; }
/* Tema kamera hanya mewarnai ulang pil yang sama ("berlaku di setiap tema"). */
.cam[data-camtheme='minimal'] .modebtn { background: rgba(0,0,0,.5); border-color: rgba(255,255,255,.32); min-height: 32px; padding: 0 16px; font-weight: 600; }
.cam[data-camtheme='dslr'] .modebtn { border-radius: 6px; font-family: var(--mono, monospace); letter-spacing: .1em; }
.cam[data-camtheme='dslr'] .modebtn.sel { background: #ffb454; color: #17130a; text-shadow: none; }
`;
  write(rel, s);
  log('  app.css: peakmet ramping + blok moderow/modebtn (cadangan: ' + bak + ')');
}

// ================ 9. versi ================
{
  const rel = 'src/lib/settings.ts';
  let s = read(rel);
  const bak = backup(rel);
  s = once(s,
`export const APP_VERSION = '2.82'; // R85: ROMBAK UI KAMERA (4 keluhan lapangan): (A) pil zoom`,
`export const APP_VERSION = '2.83'; // R86: 4 MASUKAN LAPANGAN: (A) pil FOTO & VIDEO DIPISAH jadi dua pil terpisah KIRI-KANAN baris bawah pratinjau (coretan merah pengguna: "rawan salah pencet"), lanskap tetap terpisah renggang di atas-tengah, semua tema; (B) BUG "foto posisi tegak hasilnya melintang": capture/grabFrame kini WYSIWYG — kanvas still dipotong ke bidangan pratinjau object-fit:cover (coverCrop+coverRect), cropRect SADAR-ORIENTASI (kanvas tegak + 4:3 = 3:4 tegak, bukan potongan melintang), jalur native tak disentuh; (C) meter puncak video jadi PIL RAMPING 112×40 senada tombol Frame (peakLayout 12 segmen, label kecil); (D) "sendat setelah memfoto": unggah otomatis DITUNDA 12 dtk pasca-jepret (noteCapture di saveDraft) lalu DIBATASI ±200 KB/s selama layar kamera terbuka (uploadPlan bongkah 512 KB + jeda; rute berkelah R81 dibuka utk semua jenis di worker; tarik metadata diberi jeda) — kamera tertutup/tersembunyi = kecepatan penuh. BARU tests/r86-lapangan.test.ts (20 uji). Tanpa perubahan manifest/ikon/SW/scope. R85: ROMBAK UI KAMERA (4 keluhan lapangan): (A) pil zoom`,
  'settings-version');
  write(rel, s);
  log('  settings.ts: 2.82 → 2.83 (cadangan: ' + bak + ')');
}
{
  const rel = 'package.json';
  let s = read(rel);
  const bak = backup(rel);
  s = once(s, '"version": "2.82.0",', '"version": "2.83.0",', 'package-version');
  write(rel, s);
  log('  package.json: 2.82.0 → 2.83.0 (cadangan: ' + bak + ')');
}

// ================ 10. tests/r86-lapangan.test.ts BARU ================
{
  const rel = 'tests/r86-lapangan.test.ts';
  if (fs.existsSync(path.join(BASIS, rel))) fail('tests/r86-lapangan.test.ts sudah ada — dasar tidak bersih.');
  const T = `// R86: uji murni masukan lapangan (semua tanpa DOM):
//  (1) cropRect SADAR-ORIENTASI — kanvas tegak + 4:3 = 3:4 tegak;
//  (2) coverRect WYSIWYG — still sensor melintang → potongan tegak se-aspek pratinjau;
//  (3) uploadPlan — mode hemat-kamera (berkelah 512 KB + jeda ±200 KB/s);
//  (4) holdActiveAt/noteCapture — jeda 12 dtk pasca-jepret;
//  (5) peakLayout — meter puncak kompak 112×40 seukuran tombol Frame.
import { describe, expect, it } from 'vitest';
import { cropRect, coverRect } from '../src/camera/promode';
import { peakLayout } from '../src/lib/waveform';
import { uploadPlan, uploadHoldActive, holdActiveAt, noteCapture, slowLinkActive, setCameraSyncBusy, CAPTURE_HOLD_MS, SLOW_CHUNK_BYTES, SLOW_BYTES_PER_SEC } from '../src/lib/sync';

describe('R86 cropRect — rasio ikut orientasi bidangan', () => {
  it('kanvas TEGAK + 4:3 → hasil 3:4 TEGAK (bukan 4:3 melintang)', () => {
    const r = cropRect(720, 1280, '4:3');
    expect(r).not.toBeNull();
    expect(r!.sw / r!.sh).toBeCloseTo(3 / 4, 2);
    expect(r!.sw).toBe(720); // lebar utuh — potong atas-bawah
    expect(r!.sy).toBe(Math.floor((1280 - 960) / 2));
  });
  it('kanvas TEGAK + 16:9 → hasil 9:16 tegak', () => {
    const r = cropRect(1000, 2000, '16:9');
    expect(r).not.toBeNull();
    expect(r!.sw / r!.sh).toBeCloseTo(9 / 16, 2);
  });
  it('kanvas tegak yang sudah pas rasio → null (tanpa kerja)', () => {
    expect(cropRect(1080, 1920, '16:9')).toBeNull();
  });
  it('kanvas MELINTANG (16:9) + 4:3 → tetap 4:3 melintang (perilaku lama)', () => {
    const r = cropRect(1280, 720, '4:3');
    expect(r!.sw / r!.sh).toBeCloseTo(4 / 3, 2);
    expect(r!.sw).toBe(960); // potong kiri-kanan
  });
  it('kanvas melintang yang sudah pas 4:3 → null (tanpa kerja)', () => {
    expect(cropRect(4000, 3000, '4:3')).toBeNull();
  });
  it('1:1 tak terpengaruh orientasi; free → null', () => {
    expect(cropRect(720, 1280, '1:1')!.sh).toBe(720);
    expect(cropRect(720, 1280, 'free')).toBeNull();
  });
});

describe('R86 coverRect — WYSIWYG (still sensor penuh → bidangan pratinjau)', () => {
  it('still 4000×3000 (melintang) + pratinjau 390×844 (tegak) → potongan TEGAK se-aspek pratinjau', () => {
    const r = coverRect(4000, 3000, 390, 844);
    expect(r.sw / r.sh).toBeCloseTo(390 / 844, 2);
    expect(r.sw).toBe(1386); // 390×3000/844 — lebar dipotong tengah
    expect(r.sh).toBe(3000); // tinggi sensor dipakai penuh
    expect(r.sx).toBe(1306); // (4000 − 1386,26)/2 — pakai sw belum-dibulatkan
  });
  it('rasio sama → tanpa potong (seluruh frame terlihat)', () => {
    const r = coverRect(1280, 720, 640, 360);
    expect(r.sw).toBe(1280);
    expect(r.sh).toBe(720);
  });
  it('dimensi nol → aman (frame utuh)', () => {
    const r = coverRect(0, 720, 100, 100);
    expect(r.sw).toBe(0);
  });
});

describe('R86 uploadPlan — mode hemat selama kamera terbuka', () => {
  it('kamera tertutup: foto biasa → SATU PUT (perilaku lama)', () => {
    expect(uploadPlan(3_000_000, 'photo', false).chunked).toBe(false);
  });
  it('kamera terbuka: foto 3 MB → BERKELAH 512 KB + jeda sesuai ±200 KB/s', () => {
    const p = uploadPlan(3_000_000, 'photo', true);
    expect(p.chunked).toBe(true);
    expect(p.chunkSize).toBe(SLOW_CHUNK_BYTES);
    expect(p.minMsPerChunk).toBe(Math.round((SLOW_CHUNK_BYTES / SLOW_BYTES_PER_SEC) * 1000));
    expect(p.minMsPerChunk).toBe(2560);
  });
  it('kamera terbuka: foto kecil (≤512 KB) → tetap satu put (tak layak dipecah)', () => {
    expect(uploadPlan(400_000, 'photo', true).chunked).toBe(false);
  });
  it('video besar, kamera tertutup → berkelah 8 MB TANPA jeda (R81 murni)', () => {
    const p = uploadPlan(60_000_000, 'video', false);
    expect(p.chunked).toBe(true);
    expect(p.chunkSize).toBe(8_000_000);
    expect(p.minMsPerChunk).toBe(0);
  });
  it('video besar, kamera terbuka → berkelah pelan 512 KB', () => {
    const p = uploadPlan(60_000_000, 'video', true);
    expect(p.chunked).toBe(true);
    expect(p.chunkSize).toBe(SLOW_CHUNK_BYTES);
    expect(p.minMsPerChunk).toBeGreaterThan(0);
  });
});

describe('R86 holdActiveAt / noteCapture — jeda 12 dtk pasca-jepret', () => {
  it('holdActiveAt: true sebelum jatuh tempo, false tepat/sesudahnya', () => {
    const t0 = 1_000_000;
    expect(holdActiveAt(t0 + CAPTURE_HOLD_MS - 1, t0 + CAPTURE_HOLD_MS)).toBe(true);
    expect(holdActiveAt(t0 + CAPTURE_HOLD_MS, t0 + CAPTURE_HOLD_MS)).toBe(false);
  });
  it('noteCapture → uploadHoldActive() true sampai jatuh tempo', () => {
    noteCapture();
    expect(uploadHoldActive()).toBe(true);
  });
  it('slowLinkActive mengikuti setCameraSyncBusy', () => {
    setCameraSyncBusy(true);
    expect(slowLinkActive()).toBe(true);
    setCameraSyncBusy(false);
    expect(slowLinkActive()).toBe(false);
  });
});

describe('R86 peakLayout — meter puncak kompak (pil 112×40 @dpr2 = 224×80)', () => {
  it('stereo: 2 baris, 12 segmen, label sempit, semua ukuran positif', () => {
    const L = peakLayout(224, 80, 2, true);
    expect(L.rows).toBe(2);
    expect(L.segN).toBe(12);
    expect(L.labW).toBe(24);
    expect(L.rowH).toBeGreaterThan(0);
    expect(L.segW).toBeGreaterThan(0);
    expect(L.segH).toBeGreaterThan(0);
  });
  it('mono: 1 baris, label MONO lebih lebar, segmen tegak tinggi', () => {
    const L = peakLayout(224, 80, 2, false);
    expect(L.rows).toBe(1);
    expect(L.labW).toBe(52);
    expect(L.segH).toBeGreaterThan(L.segW);
  });
  it('dpr 1 tetap waras (semua positif)', () => {
    const L = peakLayout(112, 40, 1, true);
    expect(L.segW).toBeGreaterThan(0);
    expect(L.rowH).toBeGreaterThan(0);
  });
});
`;
  write(rel, T);
  log('  tests/r86-lapangan.test.ts: BARU (20 uji)');
}

// ---- verifikasi pasca ----
const st2 = read('src/lib/settings.ts');
if (!st2.includes("APP_VERSION = '2.83'")) fail('verifikasi akhir: versi tidak naik.');
const cs2 = read('src/screens/CameraScreen.tsx');
if (cs2.includes('className="modepill"')) fail('modepill lama masih ada di CameraScreen.');
if (!cs2.includes('moderow')) fail('moderow tidak ada di CameraScreen.');
if (!cs2.includes('setCameraSyncBusy')) fail('setCameraSyncBusy tidak terpasang.');
if (!read('src/camera/useCamera.ts').includes('coverCrop(c, videoRef.current)')) fail('coverCrop tidak terpasang di capture.');
if (!read('src/camera/useCamera.ts').includes('coverCrop(c, v)')) fail('coverCrop tidak terpasang di grabFrame.');
if (!read('src/lib/sync.ts').includes('uploadPlan') || !read('src/lib/sync.ts').includes('noteCapture')) fail('blok R86 sync tidak lengkap.');
if (!read('src/lib/waveform.ts').includes('peakLayout')) fail('peakLayout tidak ada.');
if (!read('src/lib/photos.ts').includes('noteCapture();')) fail('noteCapture tidak ada di photos.');
if (read('worker/src/uploads.ts').includes("kind === 'video' && b.chunked === true")) fail('gerbang chunk worker masih video-only.');
if (!read('src/styles/app.css').includes('.moderow')) fail('blok CSS moderow tidak ada.');
if (!fs.existsSync(path.join(BASIS, 'tests/r86-lapangan.test.ts'))) fail('berkas uji R86 tidak ada.');
log('  VERIFIKASI AKHIR OK.');
log('R86 PATCH SELESAI: 4 masukan lapangan terpasang · versi 2.83 · 20 uji baru.');
R86_PATCH_EOF
node --check scripts/r86/r86_patch.mjs || { echo "  patcher rusak saat ditulis — STOP"; exit 1; }
node scripts/r86/r86_patch.mjs "$BASIS" || { echo "  PATCHER GAGAL — dasar tidak tersentuh sebagian? lihat log di atas"; exit 1; }
echo

echo "== [4] vitest (POLOS — npx vitest run; lingkup permanen dari config R84) =="
npx vitest run 2>&1 | tee /tmp/r86-test.log
VRC=${PIPESTATUS[0]}
SUM=$(grep -E "^ +Tests +[0-9]+ passed" /tmp/r86-test.log | tail -1)
FSUM=$(grep -E "^ +Test Files +[0-9]+ passed" /tmp/r86-test.log | tail -1)
echo "  $FSUM | $SUM"
if [ "$VRC" -ne 0 ]; then echo "  UJI GAGAL (exit $VRC) — DEPLOY DITOLAK"; exit 1; fi
echo "$SUM" | grep -qE "Tests +[0-9]+ passed \([0-9]+\)" || { echo "  SABUK: ringkasan uji tidak ditemukan — DEPLOY DITOLAK"; exit 1; }
echo "$SUM" | grep -q "failed" && { echo "  SABUK: ada uji gagal — DEPLOY DITOLAK"; exit 1; }
TOTAL=$(echo "$SUM" | grep -oE "Tests +[0-9]+" | grep -oE "[0-9]+" | head -1)
NTOTAL=$(echo "$SUM" | grep -oE "\([0-9]+\)" | tr -d '()')
[ "$TOTAL" = "$NTOTAL" ] || { echo "  SABUK: lulus $TOTAL ≠ total $NTOTAL — DEPLOY DITOLAK"; exit 1; }
[ "$TOTAL" -ge 465 ] || { echo "  SABUK: total uji $TOTAL < 465 (harapan R86: 445 lama + 20 baru) — DEPLOY DITOLAK"; exit 1; }
echo "  UJI LULUS: $FSUM | $SUM"
echo

echo "== [5] build (npm run build) =="
npm run build 2>&1 | tee /tmp/r86-build.log
BRC=${PIPESTATUS[0]}
if [ "$BRC" -ne 0 ] || ! grep -q "built in" /tmp/r86-build.log; then
  echo "  BUILD GAGAL — DEPLOY DITOLAK"; exit 1
fi
echo "  BUILD OK"
echo

echo "== [6] deploy (wrangler deploy) =="
npx wrangler deploy 2>&1 | tee /tmp/r86-deploy.log
DRC=${PIPESTATUS[0]}
if [ "$DRC" -ne 0 ] || ! grep -q "Deployed sekolah-lens-v2" /tmp/r86-deploy.log; then
  echo "  DEPLOY GAGAL"; exit 1
fi
VID=$(grep -oE "Current Version ID: [0-9a-f-]+" /tmp/r86-deploy.log | grep -oE "[0-9a-f-]{36}")
echo "  DEPLOY OK: $VID"
echo

echo "== [7] asap produksi =="
BASE="https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev"
echo "  base: $BASE"
GAGAL=0; CATATAN=0
code=$(curl -s -o /tmp/r86-idx.html -w '%{http_code}' "$BASE/")
[ "$code" = "200" ] && echo "  [OK] GET / (halaman)" || { echo "  [GAGAL] GET / ($code)"; GAGAL=1; }
BUNDLE=$(grep -oE 'assets/main-[A-Za-z0-9_-]+\.js' /tmp/r86-idx.html | head -1)
if [ -n "$BUNDLE" ]; then
  code=$(curl -s -o /tmp/r86-main.js -w '%{http_code}' "$BASE/$BUNDLE")
  IM=$(curl -sI "$BASE/$BUNDLE" | grep -i 'cache-control' | grep -c 'immutable')
  V283=$(grep -c '2\.83' /tmp/r86-main.js)
  if [ "$code" = "200" ] && [ "$IM" -ge 1 ] && [ "$V283" -ge 1 ]; then
    echo "  [OK] GET /$BUNDLE + immutable + penanda 2.83"
  else
    echo "  [GAGAL] bundel ($code, immutable=$IM, 2.83=$V283)"; GAGAL=1
  fi
else
  echo "  [GAGAL] bundel entri tidak ditemukan di halaman"; GAGAL=1
fi
code=$(curl -s -o /tmp/r86-sw.js -w '%{http_code}' "$BASE/sw.js")
SWV=$(grep -oE "v1[0-9]+" /tmp/r86-sw.js | head -1)
{ [ "$code" = "200" ] && [ -n "$SWV" ]; } && echo "  [OK] GET /sw.js ($SWV — tak berubah)" || { echo "  [GAGAL] /sw.js ($code)"; GAGAL=1; }
code=$(curl -s -o /tmp/r86-man.json -w '%{http_code}' "$BASE/api/branding/manifest")
MASK=$(grep -c 'maskable' /tmp/r86-man.json)
{ [ "$code" = "200" ] && [ "$MASK" -ge 1 ]; } && echo "  [OK] GET /api/branding/manifest (dinamis + maskable)" || { echo "  [GAGAL] manifest dinamis ($code)"; GAGAL=1; }
code=$(curl -s -o /tmp/r86-ico.png -w '%{http_code}' "$BASE/api/branding/icon")
{ [ "$code" = "200" ] && [ -s /tmp/r86-ico.png ]; } && echo "  [OK] GET /api/branding/icon (PNG)" || { echo "  [GAGAL] ikon branding ($code)"; GAGAL=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/admin")
[ "$code" = "200" ] && echo "  [OK] GET /admin" || { echo "  [GAGAL] /admin ($code)"; GAGAL=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/api/system/status")
[ "$code" = "200" ] && echo "  [OK] GET /api/system/status" || { echo "  [GAGAL] /api/system/status ($code)"; GAGAL=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/api/live/signal")
[ "$code" = "401" ] && echo "  [OK] GET /api/live/signal 401 (regresi R53)" || { echo "  [CATATAN] /api/live/signal = $code (harapan 401)"; CATATAN=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' -X POST "$BASE/api/uploads/reserve" -H 'Content-Type: application/json' -d '{}')
{ [ "$code" = "401" ] || [ "$code" = "403" ]; } && echo "  [OK] POST /api/uploads/reserve $code (regresi R81/R86)" || { echo "  [CATATAN] /api/uploads/reserve = $code (harapan 401/403)"; CATATAN=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/manifest.webmanifest")
[ "$code" = "404" ] && echo "  [OK] manifest statis tetap hilang (404)" || { echo "  [CATATAN] manifest statis = $code (harapan 404)"; CATATAN=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/assets/main-CyJFBO0H.js")
[ "$code" = "404" ] && echo "  [CATATAN] bundel LAMA main-CyJFBO0H.js (era R85) kini 404 — wajar: hanya berkas yang berubah isi yang berganti hash" || true
if [ "$GAGAL" = "1" ]; then echo "  ASAP: ADA TITIK GAGAL — periksa manual!"; exit 1; fi
[ "$CATATAN" = "1" ] && echo "  ASAP: $CATATAN catatan (0 = semuanya lolos)"
echo

echo "================ RINGKASAN BLOK-R86 (salin semuanya ke chat) ================"
echo "BASIS      : $BASIS"
echo "PASANG     : CameraScreen(pil FOTO/VIDEO terpisah kiri-kanan + sinyal kamera ke sink) · useCamera(coverCrop WYSIWYG) · promode(cropRect sadar-orientasi) · waveform(peakLayout meter ramping) · sync(jeda 12 dtk pasca-jepret + berkelah 512 KB / ±200 KB/s) · photos(noteCapture) · worker/uploads(berkelah utk semua jenis) · app.css(moderow/modebtn + peakmet 112×40) · tests/r86-lapangan.test.ts BARU(20 uji) · settings 2.82→2.83 · package 2.82.0→2.83.0"
echo "PERBAIKAN  : (A) FOTO kiri · VIDEO kanan — pil terpisah, tak mungkin salah pencet lagi (semua tema, lanskap pun terpisah) (B) foto tegak = hasil TEGAK — WYSIWYG pratinjau, rasio 4:3/16:9 ikut orientasi (C) meter puncak = pil ramping seukuran tombol Frame (D) sendat pasca-foto hilang — unggah ditunda 12 dtk lalu dibatasi ±200 KB/s selama kamera terbuka; kamera tertutup = kecepatan penuh"
echo "UJI        : $FSUM | $SUM"
echo "BUILD      : OK"
echo "DEPLOY     : $VID"
echo "BUNDLE     : $BUNDLE (versi 2.83)"
echo "ASAP       : inti OK$( [ "$CATATAN" = "1" ] && echo " · $CATATAN catatan" )"
echo "CATATAN LLM-PCMED: R86 TANPA perubahan manifest/ikon/SW/scope. Yang berubah:"
echo "  aset web (chunk baru) + 1 baris worker uploads.ts (rute berkelah dibuka"
echo "  untuk semua jenis — server-side, tidak ada di dalam APK). Build APK"
echo "  tidak wajib segera; bila dibangun ulang nanti, WebView rilis ini hemat"
echo "  kuota (cache immutable — hanya chunk yang berubah yang diunduh, chunk"
echo "  vendor tetap). Cadangan rollback: scripts/patch-backups/*.r86 (ranta"
echo "  .r85 tetap berlaku)."
echo "LOG        : /tmp/r86-test.log · /tmp/r86-build.log · /tmp/r86-deploy.log"
echo "============================================================================"
