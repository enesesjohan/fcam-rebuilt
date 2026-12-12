#!/usr/bin/env bash
# ============================================================================
# BLOK-R87 — "HASIL MENYEMPIT PADAHAL PRATINJAU LUAS" (lapangan 2026-11-18)
# Pemilik & penerbit kode PWA: Z.ai · pola blok R84/R85/R86 (copy-paste)
#
#   AKAR (satu cerita dgn keluhan "landscape" kemarin): rasio PRO 4:3
#   TERSIMPAN di pengaturan kamera. Kemarin: still melintang + crop 4:3 =
#   no-op → hasil landscape penuh. R86: hasil sudah benar TEGAK, tapi crop
#   3:4 memotong ±38% lebar bidangan → terlihat "zoom sendiri" (screenshot:
#   viewfinder 6 anak, hasil 4). Pratinjau TIDAK PERNAH menunjukkan batas
#   rasio — potongan terasa diam-diam.
#
#   (1) PANDUAN RASIO di pratinjau: area di luar bingkai jepret DIGELAPKAN
#       + bingkai putih tipis. Apa yang terlihat di dalam bingkai = persis
#       yang tersimpan. Sadar-orientasi; tampil juga di lanskap.
#   (2) CHIP RASIO di kolom rana: "4:3"/"16:9"/"1:1" selalu terlihat — ketuk
#       untuk ganti (Bebas → 4:3 → 16:9 → 1:1) tanpa buka menu PRO.
#       Mau hasil seluas pratinjau? Ketuk sampai "Bebas".
#   (3) WYSIWYG DUA-TAHAP: still dipotong dulu ke ASPEK STREAM lalu ke ASPEK
#       BIDANG — perangkat dgn still 4:3 + stream 16:9 (dsb.) kini hasil =
#       potongan pratinjau PERSIS (dulu lebih luas dari pratinjau).
#   (4) PENJAGA ORIENTASI BUMP: perangkat yang membalik frame (potret↔
#       melintang) saat resolusi tinggi → bump dibatalkan + frame pratinjau
#       yang dipakai — still tidak pernah terputar.
#
# Versi 2.83 → 2.84 · TANPA perubahan manifest/ikon/SW/scope.
# ============================================================================
set -u
BASIS="/opt/fcam-rebuilt"
echo "BLOK-R87 · basis: $BASIS · patcher: scripts/r87/r87_patch.mjs"
echo "== R87 PATCHER: panduan rasio + chip rasio + WYSIWYG dua-tahap + penjaga orientasi == $(date -u +%Y-%m-%dT%H:%M:%S).000Z =="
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
if grep -q "APP_VERSION = '2.84'" "$ST" 2>/dev/null; then
  echo "  settings.ts: R87 dikenali -> SUDAH DIPASANG (blok tidak mengubah apa pun)"
  echo "  (bila maksudnya menjalankan ulang uji/deploy: npx vitest run && npx wrangler deploy)"
  exit 0
elif grep -q "APP_VERSION = '2.83'" "$ST" 2>/dev/null; then
  echo "  settings.ts: R86 (2.83) dikenali -> PASANG"
else
  echo "  settings.ts: versi tidak dikenal -> STOP (dasar bukan R86 bersih)"; exit 1
fi
if grep -q '"version": "2.83.0"' package.json; then echo "  package.json: 2.83.0 dikenali -> PASANG"
elif grep -q '"version": "2.84.0"' package.json; then echo "  package.json: sudah 2.84.0 -> STOP (setengah terpasang? pulihkan dari scripts/patch-backups/ *.r87)"; exit 1
else echo "  package.json: versi tidak dikenal -> STOP"; exit 1; fi
if grep -q 'setCameraSyncBusy' src/screens/CameraScreen.tsx && grep -q 'moderow' src/screens/CameraScreen.tsx; then
  echo "  CameraScreen.tsx: R86 utuh -> AMAN dipatch"
else
  echo "  CameraScreen.tsx: penanda R86 tidak utuh -> STOP"; exit 1
fi
if grep -q 'coverCrop' src/camera/useCamera.ts; then
  echo "  useCamera.ts: coverCrop R86 utuh -> AMAN dipatch"
else
  echo "  useCamera.ts: penanda R86 tidak utuh -> STOP"; exit 1
fi
if grep -q '.moderow' src/styles/app.css; then
  echo "  app.css: blok R86 utuh -> AMAN dipatch"
else
  echo "  app.css: penanda R86 tidak utuh -> STOP"; exit 1
fi
echo

echo "== [3] pasang =="
mkdir -p scripts/r87
cat > scripts/r87/r87_patch.mjs <<'R87_PATCH_EOF'
#!/usr/bin/env node
// R87 PATCHER — "HASIL MENYEMPIT PADAHAL PRATINJAU LUAS" (lapangan 2026-11-18,
// screenshot: viewfinder 6 anak, hasil cuma 4 = potongan tengah ~60%).
// Pemilik kode: Z.ai. Jalur: blok r87-blok.sh menulis berkas ini lalu
// menjalankannya. Idempoten-guard: berhenti rapi bila R87 sudah terpasang.
//
//  AKAR (satu cerita dengan keluhan "landscape" kemarin): rasio PRO 4:3
//  tersimpan di pengaturan kamera. Kemarin (pra-R86): still sensor melintang
//  + cropRect 4:3 = no-op (sudah 4:3) → hasil landscape penuh. R86: hasil
//  sudah benar TEGAK, tapi crop 3:4 memotong ~38% lebra bidangan → pengguna
//  melihat "zoom sendiri". MASALAH SEBENARNYA: pratinjau TIDAK PERNAH
//  menunjukkan batas rasio — potongan terasa diam-diam.
//
//  (1) PANDUAN RASIO di pratinjau (aspectGuideRect): saat rasio ≠ Bebas,
//      area di luar bingkai jepret DIGELAPKAN + bingkai putih tipis —
//      apa yang terlihat di dalam bingkai = persis yang tersimpan.
//      Sadar-orientasi (tegak + 4:3 = bingkai 3:4), tampil juga di lanskap.
//  (2) CHIP RASIO di kolom rana (aspectchip): "4:3"/"16:9"/"1:1" — ketuk
//      untuk GANTI RASIO tanpa buka menu PRO (Bebas → 4:3 → 16:9 → 1:1).
//      Mau hasil seluas pratinjau? Ketuk sampai "Bebas".
//  (3) WYSIWYG DUA-TAHAP (wysiwygCropRect): still dipotong dulu ke ASPEK
//      STREAM (buang kelebihan sensor foto yang tak terlihat di pratinjau —
//      mis. still 4:3 vs stream 16:9, dulu hasil lebih LUAS dari pratinjau),
//      lalu ke ASPEK BIDANG. Komposisi dua potong-tengah = potongan
//      pratinjau PERSIS, tak peduli aspek still perangkat.
//  (4) PENJAGA ORIENTASI BUMP (bumpFlippedOrientation): perangkat yang
//      membalik frame (potret↔melintang) saat resolusi tinggi → bump DIBATALKAN,
//      pakai frame pratinjau — still tidak pernah terputar.
//  BARU: tests/r87-wysiwyg.test.ts (11 uji murni). Versi 2.83 → 2.84.
//  TANPA perubahan manifest / ikon / SW / scope (notif LLM-PCMED ringan).
import fs from 'node:fs';
import path from 'node:path';

const BASIS = process.argv[2] || '/opt/fcam-rebuilt';
const log = (m) => console.log(m);
const fail = (m) => { console.error('GAGAL: ' + m); process.exit(1); };

function read(rel) { return fs.readFileSync(path.join(BASIS, rel), 'utf8'); }
function write(rel, s) { fs.writeFileSync(path.join(BASIS, rel), s); }
function backup(rel) {
  const dst = path.join(BASIS, 'scripts/patch-backups', rel + '.r87');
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
if (st.includes("APP_VERSION = '2.84'")) { log('  settings.ts: R87 SUDAH terpasang — tidak ada yang dilakukan.'); process.exit(0); }
if (!st.includes("APP_VERSION = '2.83'")) fail('settings.ts bukan 2.83 (pasca-R86) — dasar tidak dikenal.');
if (pj.includes('"version": "2.84.0"')) fail('package.json sudah 2.84.0 tapi settings belum — setengah terpasang? pulihkan dari scripts/patch-backups/ (berkas *.r87).');
if (!pj.includes('"version": "2.83.0"')) fail('package.json bukan 2.83.0 — dasar tidak dikenal.');
for (const [rel, marker] of [
  ['src/screens/CameraScreen.tsx', 'setCameraSyncBusy'],
  ['src/screens/CameraScreen.tsx', 'moderow'],
  ['src/screens/CameraScreen.tsx', "import { ASPECT_LABEL, expoVerdict, GRID_LABEL, levelColor, processFrame, PRO_PRESETS, TIMER_OPTS, verdictToast, type FrameStats } from '../camera/promode';"],
  ['src/camera/useCamera.ts', 'coverCrop(c, videoRef.current)'],
  ['src/camera/useCamera.ts', 'export function bumpRestoreStuck'],
  ['src/camera/promode.ts', 'export function coverRect'],
  ['src/styles/app.css', '.moderow'],
  ['src/styles/app.css', '.timerchip'],
]) { if (!read(rel).includes(marker)) fail('penanda pra-R87 tidak ada di ' + rel + ' (' + marker + ')'); }
log('  GUARD OK: dasar R86 (2.83) dikenali.');

// ================ 1. src/camera/promode.ts — aspectGuideRect + wysiwygCropRect ================
{
  const rel = 'src/camera/promode.ts';
  let s = read(rel);
  const bak = backup(rel);
  s = once(s,
`/** Persegi sumber "object-fit: cover" — dipakai agar peaking sejajar dengan pratinjau. */
export function coverRect(vw: number, vh: number, dw: number, dh: number): { sx: number; sy: number; sw: number; sh: number } {
  if (vw <= 0 || vh <= 0 || dw <= 0 || dh <= 0) return { sx: 0, sy: 0, sw: vw, sh: vh };
  const scale = Math.max(dw / vw, dh / vh);
  const sw = Math.min(vw, dw / scale);
  const sh = Math.min(vh, dh / scale);
  return { sx: Math.floor((vw - sw) / 2), sy: Math.floor((vh - sh) / 2), sw: Math.floor(sw), sh: Math.floor(sh) };
}`,
`/** Persegi sumber "object-fit: cover" — dipakai agar peaking sejajar dengan pratinjau. */
export function coverRect(vw: number, vh: number, dw: number, dh: number): { sx: number; sy: number; sw: number; sh: number } {
  if (vw <= 0 || vh <= 0 || dw <= 0 || dh <= 0) return { sx: 0, sy: 0, sw: vw, sh: vh };
  const scale = Math.max(dw / vw, dh / vh);
  const sw = Math.min(vw, dw / scale);
  const sh = Math.min(vh, dh / scale);
  return { sx: Math.floor((vw - sw) / 2), sy: Math.floor((vh - sh) / 2), sw: Math.floor(sw), sh: Math.floor(sh) };
}

/** R87: area panduan rasio di pratinjau — persegi tengah container cw×ch yang
 *  bertahan setelah cropRect R86 (sadar-orientasi: container tegak + 4:3 →
 *  panduan 3:4). null = bebas / sudah pas (tanpa panduan). Murni — diuji di
 *  tests/r87-wysiwyg.test.ts. */
export function aspectGuideRect(cw: number, ch: number, a: AspectOpt): { x: number; y: number; w: number; h: number } | null {
  let r = aspectNum(a);
  if (!r || cw <= 0 || ch <= 0) return null;
  if (cw < ch && r > 1) r = 1 / r; // ikut orientasi container — konsisten dgn cropRect R86
  const cur = cw / ch;
  if (Math.abs(cur - r) < 0.005) return null;
  if (cur < r) { const h = Math.round(cw / r); return { x: 0, y: Math.floor((ch - h) / 2), w: cw, h }; }
  const w = Math.round(ch * r);
  return { x: Math.floor((cw - w) / 2), y: 0, w, h: ch };
}

/** R87: persegi potong WYSIWYG DUA-TAHAP untuk still: (1) ke ASPEK STREAM
 *  (buang kelebihan sensor foto yang tak terlihat di pratinjau — mis. still
 *  4:3 vs stream 16:9; tanpa tahap ini hasil lebih LUAS dari pratinjau),
 *  lalu (2) ke ASPEK BIDANG (object-fit: cover). Komposisi dua potong-tengah
 *  = potongan pratinjau PERSIS. null = tanpa kerja berarti. Murni — diuji. */
export function wysiwygCropRect(stillW: number, stillH: number, streamW: number, streamH: number, dw: number, dh: number): { sx: number; sy: number; sw: number; sh: number } | null {
  if (stillW <= 0 || stillH <= 0 || dw <= 0 || dh <= 0) return null;
  let sx = 0, sy = 0, sw = stillW, sh = stillH;
  if (streamW > 0 && streamH > 0) {
    const r1 = coverRect(sw, sh, streamW, streamH);
    sx += r1.sx; sy += r1.sy; sw = r1.sw; sh = r1.sh;
  }
  const r2 = coverRect(sw, sh, dw, dh);
  sx += r2.sx; sy += r2.sy; sw = r2.sw; sh = r2.sh;
  if (sw > stillW - 2 && sh > stillH - 2) return null;
  return { sx, sy, sw, sh };
}`,
  'promode-r87');
  write(rel, s);
  log('  promode.ts: aspectGuideRect + wysiwygCropRect (cadangan: ' + bak + ')');
}

// ================ 2. src/camera/useCamera.ts — dua-tahap + penjaga orientasi ================
{
  const rel = 'src/camera/useCamera.ts';
  let s = read(rel);
  const bak = backup(rel);
  s = once(s,
`import { coverRect, cropRect, drawWatermark } from './promode'; // R86: +coverRect (WYSIWYG)`,
`import { cropRect, drawWatermark, wysiwygCropRect } from './promode'; // R86 coverRect → R87 wysiwygCropRect (dua-tahap)`,
  'usecamera-import');
  s = once(s,
`export function bumpRestoreStuck(beforeW: number, afterW: number): boolean {
  return beforeW > 0 && afterW > 0 && afterW > beforeW * 1.25;
}`,
`export function bumpRestoreStuck(beforeW: number, afterW: number): boolean {
  return beforeW > 0 && afterW > 0 && afterW > beforeW * 1.25;
}

/** R87: apakah bump resolusi membalik orientasi frame? (potret↔melintang —
 *  sebagian perangkat mengganti mode resolusi-tinggi TANPA rotasi → still
 *  berisi adegan terputar). Bump seperti itu wajib dibatalkan. Murni — diuji. */
export function bumpFlippedOrientation(beforeW: number, beforeH: number, nowW: number, nowH: number): boolean {
  if (beforeW <= 0 || beforeH <= 0 || nowW <= 0 || nowH <= 0) return false;
  return (beforeW > beforeH) !== (nowW > nowH);
}`,
  'bump-flip-baru');
  s = once(s,
`  const coverCrop = (c: HTMLCanvasElement, v: HTMLVideoElement | null): HTMLCanvasElement => {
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
`  const coverCrop = (c: HTMLCanvasElement, v: HTMLVideoElement | null, streamW = 0, streamH = 0): HTMLCanvasElement => {
    const dw = v?.clientWidth ?? 0;
    const dh = v?.clientHeight ?? 0;
    if (!dw || !dh || !c.width || !c.height) return c;
    // R87: DUA-TAHAP via wysiwygCropRect — (1) still ke aspek STREAM,
    // (2) hasilnya ke aspek bidangan. Perangkat dgn still 4:3 + stream 16:9
    // (dsb.) kini menghasilkan potongan pratinjau PERSIS (dulu lebih luas).
    const r = wysiwygCropRect(c.width, c.height, streamW, streamH, dw, dh);
    if (!r) return c; // sejajar — tak perlu
    const c2 = document.createElement('canvas');
    c2.width = r.sw; c2.height = r.sh;
    c2.getContext('2d')!.drawImage(c, r.sx, r.sy, r.sw, r.sh, 0, 0, r.sw, r.sh);
    return c2;
  };`,
  'covercrop-duatahap');
  s = once(s,
`    const t = stream.current?.getVideoTracks()[0];
    const c = await stillCanvas(t, videoRef.current);
    if (!c) throw new Error('Kamera belum siap.');
    // R86: WYSIWYG — hasil = bidangan yang TERLIHAT di pratinjau, bukan
    // sensor penuh. (Jalur native di atas tidak lewat sini.)
    return canvasBlob(finishCanvas(coverCrop(c, videoRef.current), aspect, watermark), q);`,
`    const t = stream.current?.getVideoTracks()[0];
    const v = videoRef.current;
    // R87: aspek stream dicatat SEBELUM stillCanvas (bump bisa mengubah
    // dimensi trek sementara; pemulihan async — jangan percaya dimensi pasca).
    const preW = v?.videoWidth ?? 0;
    const preH = v?.videoHeight ?? 0;
    const c = await stillCanvas(t, v);
    if (!c) throw new Error('Kamera belum siap.');
    // R86: WYSIWYG — hasil = bidangan yang TERLIHAT di pratinjau, bukan
    // sensor penuh. (Jalur native di atas tidak lewat sini.)
    return canvasBlob(finishCanvas(coverCrop(c, v, preW, preH), aspect, watermark), q);`,
  'capture-duatahap');
  s = once(s,
`    const c = document.createElement('canvas');
    c.width = v.videoWidth; c.height = v.videoHeight;
    c.getContext('2d')!.drawImage(v, 0, 0);
    // R86: WYSIWYG — frame saat merekam pun dipotong ke bidangan pratinjau.
    return canvasBlob(finishCanvas(coverCrop(c, v), opts?.aspect ?? 'free', opts?.watermark ?? ''), tierSpec().jpegQ);`,
`    const c = document.createElement('canvas');
    c.width = v.videoWidth; c.height = v.videoHeight;
    c.getContext('2d')!.drawImage(v, 0, 0);
    // R86: WYSIWYG — frame saat merekam pun dipotong ke bidangan pratinjau.
    // R87: dua-tahap (frame = dimensi stream → tahap-1 otomatis no-op).
    return canvasBlob(finishCanvas(coverCrop(c, v, v.videoWidth, v.videoHeight), opts?.aspect ?? 'free', opts?.watermark ?? ''), tierSpec().jpegQ);`,
  'grabframe-duatahap');
  s = once(s,
`        try { await t.applyConstraints(bumpC); } catch { return plainFrame(v); }
        const t0 = performance.now();
        while (performance.now() - t0 < 900 && v.videoWidth < Math.round(tgt.w * 0.9)) await sleep(60);
        if (v.videoWidth >= Math.round(tgt.w * 0.9)) {`,
`        try { await t.applyConstraints(bumpC); } catch { return plainFrame(v); }
        const t0 = performance.now();
        // R87: perangkat yang membalik orientasi frame saat resolusi tinggi
        // (potret↔melintang) akan menghasilkan still TERPUTAR — abort bump,
        // pulihkan, pakai frame pratinjau.
        let flipped = false;
        for (;;) {
          if (bumpFlippedOrientation(fb.w, fb.h, v.videoWidth, v.videoHeight)) { flipped = true; break; }
          if (v.videoWidth >= Math.round(tgt.w * 0.9) || performance.now() - t0 >= 900) break;
          await sleep(60);
        }
        if (flipped) {
          await restoreAfterBump(t, before, fb);
          const t1 = performance.now();
          while (performance.now() - t1 < 400 && bumpFlippedOrientation(fb.w, fb.h, v.videoWidth, v.videoHeight)) await sleep(50); // tunggu orientasi pulih
          return plainFrame(v);
        }
        if (v.videoWidth >= Math.round(tgt.w * 0.9)) {`,
  'bump-flip-guard');
  write(rel, s);
  log('  useCamera.ts: coverCrop dua-tahap + penjaga orientasi bump (cadangan: ' + bak + ')');
}

// ================ 3. src/screens/CameraScreen.tsx — panduan rasio + chip rasio ================
{
  const rel = 'src/screens/CameraScreen.tsx';
  let s = read(rel);
  const bak = backup(rel);
  s = once(s,
`import { ASPECT_LABEL, expoVerdict, GRID_LABEL, levelColor, processFrame, PRO_PRESETS, TIMER_OPTS, verdictToast, type FrameStats } from '../camera/promode';`,
`import { aspectGuideRect, ASPECT_LABEL, expoVerdict, GRID_LABEL, levelColor, processFrame, PRO_PRESETS, TIMER_OPTS, verdictToast, type FrameStats } from '../camera/promode'; // R87: +aspectGuideRect`,
  'cs-import-promode');
  s = once(s,
`  const videoRef = useRef<HTMLVideoElement>(null);`,
`  const videoRef = useRef<HTMLVideoElement>(null);
  // R87: ukuran kotak pratinjau — untuk PANDUAN RASIO (WYSIWYG jujur).
  const prevRef = useRef<HTMLDivElement>(null);
  const [prect, setPrect] = useState<{ w: number; h: number } | null>(null);`,
  'cs-prevref');
  s = once(s,
`  useEffect(() => {
    setCameraSyncBusy(true);
    return () => setCameraSyncBusy(false);
  }, []);`,
`  useEffect(() => {
    setCameraSyncBusy(true);
    return () => setCameraSyncBusy(false);
  }, []);

  // R87: pantau ukuran kotak pratinjau (panduan rasio mengikuti saat layar
  // berubah — camfull, rotasi, dual pane).
  useEffect(() => {
    const el = prevRef.current;
    if (!el || typeof ResizeObserver === 'undefined') return;
    const ro = new ResizeObserver(() => setPrect({ w: el.clientWidth, h: el.clientHeight }));
    ro.observe(el);
    setPrect({ w: el.clientWidth, h: el.clientHeight });
    return () => ro.disconnect();
  }, []);`,
  'cs-observer');
  s = once(s,
'      <div className={`preview ${pro.histogram ? \'with-hist\' : \'\'}`} onClick={onPreviewTap} onTouchStart={onPinchStart} onTouchMove={onPinchMove} onTouchEnd={onPinchEnd} onTouchCancel={onPinchEnd}>',
'      <div ref={prevRef} className={`preview ${pro.histogram ? \'with-hist\' : \'\'}`} onClick={onPreviewTap} onTouchStart={onPinchStart} onTouchMove={onPinchMove} onTouchEnd={onPinchEnd} onTouchCancel={onPinchEnd}>',
  'cs-preview-ref');
  s = once(s,
`        {/* R85: pil zoom cepat pindah KE DALAM pratinjau, tepat di atas
            modepill — dulu menumpuk di kolom rana & menimpa FOTO/VIDEO. */}`,
`        {/* R87: PANDUAN RASIO — area di luar bingkai jepret digelapkan supaya
            apa yang terlihat di DALAM bingkai = persis yang tersimpan. Akar
            keluhan "hasil menyempit padahal pratinjau luas": rasio PRO aktif
            (mis. 4:3) tapi pratinjau tak pernah menunjukkan batasnya. */}
        {cam.status === 'live' && !cam.recording && prect && (() => {
          const g = aspectGuideRect(prect.w, prect.h, pro.aspect);
          if (!g) return null;
          return (
            <div className="aspect-guide" aria-hidden="true">
              {g.y > 0 && <div className="ag-dim" style={{ left: 0, top: 0, width: '100%', height: g.y }} />}
              {g.y + g.h < prect.h && <div className="ag-dim" style={{ left: 0, top: g.y + g.h, width: '100%', height: prect.h - g.y - g.h }} />}
              {g.x > 0 && <div className="ag-dim" style={{ left: 0, top: g.y, width: g.x, height: g.h }} />}
              {g.x + g.w < prect.w && <div className="ag-dim" style={{ left: g.x + g.w, top: g.y, width: prect.w - g.x - g.w, height: g.h }} />}
              <div className="ag-keep" style={{ left: g.x, top: g.y, width: g.w, height: g.h }} />
            </div>
          );
        })()}
        {/* R85: pil zoom cepat pindah KE DALAM pratinjau, tepat di atas
            modepill — dulu menumpuk di kolom rana & menimpa FOTO/VIDEO. */}`,
  'cs-guide-jsx');
  s = once(s,
`            <span className="timerchip" title="Timer aktif — ketuk untuk mematikan" onClick={() => { cancelCountdown(); setPro({ timer: 0 }); }}><Timer size={13} />{pro.timer}s</span>
          )}`,
`            <span className="timerchip" title="Timer aktif — ketuk untuk mematikan" onClick={() => { cancelCountdown(); setPro({ timer: 0 }); }}><Timer size={13} />{pro.timer}s</span>
          )}
          {/* R87: chip rasio — rasio aktif selalu terlihat & bisa diganti cepat
              (Bebas → 4:3 → 16:9 → 1:1) tanpa buka menu PRO. Hasil mengikuti
              bingkai panduan di pratinjau. */}
          {pro.aspect !== 'free' && cam.status === 'live' && (
            <span className="aspectchip" title="Rasio foto aktif — ketuk untuk ganti (Bebas = seluas pratinjau)" onClick={() => { const list: AspectOpt[] = ['free', '4:3', '16:9', '1:1']; const i = list.indexOf(pro.aspect); setPro({ aspect: list[(i + 1) % list.length] }); }}><Crop size={13} />{pro.aspect}</span>
          )}`,
  'cs-aspectchip');
  write(rel, s);
  log('  CameraScreen.tsx: panduan rasio + observer pratinjau + chip rasio (cadangan: ' + bak + ')');
}

// ================ 4. src/styles/app.css — gaya panduan + chip ================
{
  const rel = 'src/styles/app.css';
  let s = read(rel);
  const bak = backup(rel);
  s = s + `
/* ===== R87: PANDUAN RASIO (WYSIWYG jujur) + chip rasio ===== */
/* Area di luar bingkai jepret digelapkan (z-3: di atas grid, di bawah pil/
   banner/cip kontrol z-4+) — bingkai putih tipis menandai area yang tersimpan. */
.aspect-guide { position: absolute; inset: 0; pointer-events: none; z-index: 3; }
.ag-dim { position: absolute; background: rgba(0,0,0,.55); }
.ag-keep { position: absolute; border: 1.5px solid rgba(255,255,255,.7); border-radius: 2px; box-shadow: 0 0 0 1px rgba(0,0,0,.3); }
/* Chip rasio di kolom rana — kembar .timerchip, ketuk = ganti rasio. */
.aspectchip { display: inline-flex; align-items: center; gap: 5px; min-height: 26px; padding: 0 10px; border-radius: 999px; background: rgba(0,0,0,.6); color: #fff; font-size: 12px; font-weight: 700; border: 1px solid rgba(255,255,255,.25); cursor: pointer; }
`;
  write(rel, s);
  log('  app.css: blok panduan rasio + aspectchip (cadangan: ' + bak + ')');
}

// ================ 5. versi ================
{
  const rel = 'src/lib/settings.ts';
  let s = read(rel);
  const bak = backup(rel);
  s = once(s,
`export const APP_VERSION = '2.83'; // R86: 4 MASUKAN LAPANGAN: (A) pil FOTO & VIDEO DIPISAH`,
`export const APP_VERSION = '2.84'; // R87: "HASIL MENYEMPIT PADAHAL PRATINJAU LUAS" (lapangan 2026-11-18: viewfinder 6 anak, hasil 4 = potongan tengah ~60%; AKAR = rasio PRO 4:3 tersimpan — satu cerita dgn keluhan "landscape" kemarin: pra-R86 still melintang + crop 4:3 = no-op → hasil landscape; R86 hasil tegak benar tapi crop 3:4 memotong 38% lebar; masalah sesungguhnya pratinjau tak pernah menunjukkan batas rasio). FIX: (1) PANDUAN RASIO aspectGuideRect — area luar bingkai digelapkan + bingkai putih, sadar-orientasi, tampil juga lanskap; (2) CHIP RASIO aspectchip di kolom rana — ketuk ganti Bebas/4:3/16:9/1:1 tanpa buka PRO; (3) WYSIWYG DUA-TAHAP wysiwygCropRect — still dipotong ke aspek STREAM dulu baru aspek bidangan (still 4:3 + stream 16:9 dsb. kini potongan pratinjau PERSIS, dulu lebih luas); (4) PENJAGA ORIENTASI bumpFlippedOrientation — perangkat yang membalik frame potret↔melintang saat resolusi tinggi: bump dibatalkan + tunggu pemulihan + frame pratinjau (still tak pernah terputar). BARU tests/r87-wysiwyg.test.ts (11 uji). Tanpa perubahan manifest/ikon/SW/scope. R86: 4 MASUKAN LAPANGAN: (A) pil FOTO & VIDEO DIPISAH`,
  'settings-version');
  write(rel, s);
  log('  settings.ts: 2.83 → 2.84 (cadangan: ' + bak + ')');
}
{
  const rel = 'package.json';
  let s = read(rel);
  const bak = backup(rel);
  s = once(s, '"version": "2.83.0",', '"version": "2.84.0",', 'package-version');
  write(rel, s);
  log('  package.json: 2.83.0 → 2.84.0 (cadangan: ' + bak + ')');
}

// ================ 6. tests/r87-wysiwyg.test.ts BARU ================
{
  const rel = 'tests/r87-wysiwyg.test.ts';
  if (fs.existsSync(path.join(BASIS, rel))) fail('tests/r87-wysiwyg.test.ts sudah ada — dasar tidak bersih.');
  const T = `// R87: uji murni WYSIWYG jujur (semua tanpa DOM):
//  (1) aspectGuideRect — panduan rasio di pratinjau (sadar-orientasi);
//  (2) wysiwygCropRect — potong dua-tahap still→aspek stream→aspek bidangan;
//  (3) bumpFlippedOrientation — penjaga orientasi frame saat bump resolusi.
import { describe, expect, it } from 'vitest';
import { aspectGuideRect, wysiwygCropRect } from '../src/camera/promode';
import { bumpFlippedOrientation } from '../src/camera/useCamera';

describe('R87 aspectGuideRect — panduan rasio di pratinjau', () => {
  it('pratinjau TEGAK + 4:3 → bingkai 3:4: lebar penuh, atas-bawah digelapkan', () => {
    expect(aspectGuideRect(390, 844, '4:3')).toEqual({ x: 0, y: 162, w: 390, h: 520 });
  });
  it('pratinjau MELINTANG + 4:3 → bingkai 4:3: tinggi penuh, kiri-kanan digelapkan', () => {
    expect(aspectGuideRect(844, 390, '4:3')).toEqual({ x: 162, y: 0, w: 520, h: 390 });
  });
  it('pratinjau tegak + 16:9 → bingkai 9:16; + 1:1 → kotak sisi terpendek', () => {
    expect(aspectGuideRect(390, 844, '16:9')).toEqual({ x: 0, y: 75, w: 390, h: 693 });
    expect(aspectGuideRect(390, 844, '1:1')).toEqual({ x: 0, y: 227, w: 390, h: 390 });
  });
  it('Bebas → null; rasio sudah pas dgn pratinjau → null (tanpa panduan)', () => {
    expect(aspectGuideRect(390, 844, 'free')).toBeNull();
    expect(aspectGuideRect(1080, 1440, '4:3')).toBeNull(); // 3:4 pas
  });
});

describe('R87 wysiwygCropRect — potong dua-tahap (still → aspek stream → bidangan)', () => {
  it('still 4:3 + stream 16:9 + pratinjau tegak = potongan pratinjau PERSIS (dulu hasil lebih luas)', () => {
    const r = wysiwygCropRect(4000, 3000, 1280, 720, 390, 844);
    expect(r).toEqual({ sx: 1480, sy: 375, sw: 1039, sh: 2250 });
    // fraksi lebar hasil = fraksi lebar pratinjau thd stream (bukti persis)
    expect(r!.sw / 4000).toBeCloseTo((390 / 844) / (1280 / 720), 3);
  });
  it('still & stream sama aspek → tahap-1 no-op (perilaku R86 tetap benar)', () => {
    expect(wysiwygCropRect(4000, 2250, 1280, 720, 390, 844)).toEqual({ sx: 1480, sy: 0, sw: 1039, sh: 2250 });
  });
  it('aspek stream tak diketahui (0) → langsung ke aspek bidangan', () => {
    expect(wysiwygCropRect(4000, 3000, 0, 0, 390, 844)).toEqual({ sx: 1306, sy: 0, sw: 1386, sh: 3000 });
  });
  it('tanpa kerja berarti → null', () => {
    expect(wysiwygCropRect(720, 1280, 720, 1280, 390, 693)).toBeNull();
  });
});

describe('R87 bumpFlippedOrientation — penjaga orientasi frame saat bump', () => {
  it('potret → melintang = TERBALIK (bump wajib dibatalkan)', () => {
    expect(bumpFlippedOrientation(480, 640, 3072, 2304)).toBe(true);
    expect(bumpFlippedOrientation(1280, 720, 720, 1280)).toBe(true);
  });
  it('orientasi sama = aman', () => {
    expect(bumpFlippedOrientation(480, 640, 2304, 3072)).toBe(false);
    expect(bumpFlippedOrientation(1280, 720, 1920, 1080)).toBe(false);
  });
  it('dimensi tak diketahui (0) = jangan menuduh (false)', () => {
    expect(bumpFlippedOrientation(0, 640, 100, 100)).toBe(false);
    expect(bumpFlippedOrientation(480, 640, 0, 0)).toBe(false);
  });
});
`;
  write(rel, T);
  log('  tests/r87-wysiwyg.test.ts: BARU (11 uji)');
}

// ---- verifikasi pasca ----
const st2 = read('src/lib/settings.ts');
if (!st2.includes("APP_VERSION = '2.84'")) fail('verifikasi akhir: versi tidak naik.');
const cs2 = read('src/screens/CameraScreen.tsx');
if (!cs2.includes('aspectGuideRect')) fail('panduan rasio tidak terpasang di CameraScreen.');
if (!cs2.includes('aspectchip')) fail('chip rasio tidak terpasang.');
if (!cs2.includes('prevRef')) fail('observer pratinjau tidak terpasang.');
const uc2 = read('src/camera/useCamera.ts');
if (!uc2.includes('wysiwygCropRect(c.width, c.height, streamW, streamH, dw, dh)')) fail('dua-tahap tidak terpasang di coverCrop.');
if (!uc2.includes('coverCrop(c, v, preW, preH)')) fail('capture tidak meneruskan aspek stream.');
if (!uc2.includes('bumpFlippedOrientation(fb.w, fb.h, v.videoWidth, v.videoHeight)')) fail('penjaga orientasi bump tidak terpasang.');
if (!read('src/camera/promode.ts').includes('export function aspectGuideRect') || !read('src/camera/promode.ts').includes('export function wysiwygCropRect')) fail('fungsi murni R87 tidak ada di promode.');
if (!read('src/styles/app.css').includes('.aspect-guide') || !read('src/styles/app.css').includes('.aspectchip')) fail('CSS R87 tidak ada.');
if (!fs.existsSync(path.join(BASIS, 'tests/r87-wysiwyg.test.ts'))) fail('berkas uji R87 tidak ada.');
log('  VERIFIKASI AKHIR OK.');
log('R87 PATCH SELESAI: panduan rasio + chip + WYSIWYG dua-tahap + penjaga orientasi · versi 2.84 · 11 uji baru.');
R87_PATCH_EOF
node --check scripts/r87/r87_patch.mjs || { echo "  patcher rusak saat ditulis — STOP"; exit 1; }
node scripts/r87/r87_patch.mjs "$BASIS" || { echo "  PATCHER GAGAL — dasar tidak tersentuh sebagian? lihat log di atas"; exit 1; }
echo

echo "== [4] vitest (POLOS — npx vitest run; lingkup permanen dari config R84) =="
npx vitest run 2>&1 | tee /tmp/r87-test.log
VRC=${PIPESTATUS[0]}
SUM=$(grep -E "^ +Tests +[0-9]+ passed" /tmp/r87-test.log | tail -1)
FSUM=$(grep -E "^ +Test Files +[0-9]+ passed" /tmp/r87-test.log | tail -1)
echo "  $FSUM | $SUM"
if [ "$VRC" -ne 0 ]; then echo "  UJI GAGAL (exit $VRC) — DEPLOY DITOLAK"; exit 1; fi
echo "$SUM" | grep -qE "Tests +[0-9]+ passed \([0-9]+\)" || { echo "  SABUK: ringkasan uji tidak ditemukan — DEPLOY DITOLAK"; exit 1; }
echo "$SUM" | grep -q "failed" && { echo "  SABUK: ada uji gagal — DEPLOY DITOLAK"; exit 1; }
TOTAL=$(echo "$SUM" | grep -oE "Tests +[0-9]+" | grep -oE "[0-9]+" | head -1)
NTOTAL=$(echo "$SUM" | grep -oE "\([0-9]+\)" | tr -d '()')
[ "$TOTAL" = "$NTOTAL" ] || { echo "  SABUK: lulus $TOTAL ≠ total $NTOTAL — DEPLOY DITOLAK"; exit 1; }
[ "$TOTAL" -ge 476 ] || { echo "  SABUK: total uji $TOTAL < 476 (harapan R87: 465 lama + 11 baru) — DEPLOY DITOLAK"; exit 1; }
echo "  UJI LULUS: $FSUM | $SUM"
echo

echo "== [5] build (npm run build) =="
npm run build 2>&1 | tee /tmp/r87-build.log
BRC=${PIPESTATUS[0]}
if [ "$BRC" -ne 0 ] || ! grep -q "built in" /tmp/r87-build.log; then
  echo "  BUILD GAGAL — DEPLOY DITOLAK"; exit 1
fi
echo "  BUILD OK"
echo

echo "== [6] deploy (wrangler deploy) =="
npx wrangler deploy 2>&1 | tee /tmp/r87-deploy.log
DRC=${PIPESTATUS[0]}
if [ "$DRC" -ne 0 ] || ! grep -q "Deployed sekolah-lens-v2" /tmp/r87-deploy.log; then
  echo "  DEPLOY GAGAL"; exit 1
fi
VID=$(grep -oE "Current Version ID: [0-9a-f-]+" /tmp/r87-deploy.log | grep -oE "[0-9a-f-]{36}")
echo "  DEPLOY OK: $VID"
echo

echo "== [7] asap produksi =="
BASE="https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev"
echo "  base: $BASE"
GAGAL=0; CATATAN=0
code=$(curl -s -o /tmp/r87-idx.html -w '%{http_code}' "$BASE/")
[ "$code" = "200" ] && echo "  [OK] GET / (halaman)" || { echo "  [GAGAL] GET / ($code)"; GAGAL=1; }
BUNDLE=$(grep -oE 'assets/main-[A-Za-z0-9_-]+\.js' /tmp/r87-idx.html | head -1)
if [ -n "$BUNDLE" ]; then
  code=$(curl -s -o /tmp/r87-main.js -w '%{http_code}' "$BASE/$BUNDLE")
  IM=$(curl -sI "$BASE/$BUNDLE" | grep -i 'cache-control' | grep -c 'immutable')
  V284=$(grep -c '2\.84' /tmp/r87-main.js)
  if [ "$code" = "200" ] && [ "$IM" -ge 1 ] && [ "$V284" -ge 1 ]; then
    echo "  [OK] GET /$BUNDLE + immutable + penanda 2.84"
  else
    echo "  [GAGAL] bundel ($code, immutable=$IM, 2.84=$V284)"; GAGAL=1
  fi
else
  echo "  [GAGAL] bundel entri tidak ditemukan di halaman"; GAGAL=1
fi
code=$(curl -s -o /tmp/r87-sw.js -w '%{http_code}' "$BASE/sw.js")
SWV=$(grep -oE "v1[0-9]+" /tmp/r87-sw.js | head -1)
{ [ "$code" = "200" ] && [ -n "$SWV" ]; } && echo "  [OK] GET /sw.js ($SWV — tak berubah)" || { echo "  [GAGAL] /sw.js ($code)"; GAGAL=1; }
code=$(curl -s -o /tmp/r87-man.json -w '%{http_code}' "$BASE/api/branding/manifest")
MASK=$(grep -c 'maskable' /tmp/r87-man.json)
{ [ "$code" = "200" ] && [ "$MASK" -ge 1 ]; } && echo "  [OK] GET /api/branding/manifest (dinamis + maskable)" || { echo "  [GAGAL] manifest dinamis ($code)"; GAGAL=1; }
code=$(curl -s -o /tmp/r87-ico.png -w '%{http_code}' "$BASE/api/branding/icon")
{ [ "$code" = "200" ] && [ -s /tmp/r87-ico.png ]; } && echo "  [OK] GET /api/branding/icon (PNG)" || { echo "  [GAGAL] ikon branding ($code)"; GAGAL=1; }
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
code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/assets/main-DbhnUkOq.js")
[ "$code" = "404" ] && echo "  [CATATAN] bundel LAMA main-DbhnUkOq.js (era R86) kini 404 — wajar: hanya berkas yang berubah isi yang berganti hash" || true
if [ "$GAGAL" = "1" ]; then echo "  ASAP: ADA TITIK GAGAL — periksa manual!"; exit 1; fi
[ "$CATATAN" = "1" ] && echo "  ASAP: $CATATAN catatan (0 = semuanya lolos)"
echo

echo "================ RINGKASAN BLOK-R87 (salin semuanya ke chat) ================"
echo "BASIS      : $BASIS"
echo "PASANG     : CameraScreen(panduan rasio .aspect-guide + chip rasio + observer pratinjau) · useCamera(coverCrop dua-tahap + penjaga orientasi bump) · promode(aspectGuideRect + wysiwygCropRect) · app.css(panduan + aspectchip) · tests/r87-wysiwyg.test.ts BARU(11 uji) · settings 2.83→2.84 · package 2.83.0→2.84.0"
echo "PERBAIKAN  : hasil menyempit padahal pratinjau luas — kini rasio foto JUJUR: area luar bingkai digelapkan (apa yg terlihat = yg tersimpan), chip rasio bisa diketuk utk ganti/bebaskan, still dipotong 2 tahap (aspek stream → aspek bidangan) = potongan pratinjau persis, bump yang membalik orientasi frame dibatalkan otomatis"
echo "UJI        : $FSUM | $SUM"
echo "BUILD      : OK"
echo "DEPLOY     : $VID"
echo "BUNDLE     : $BUNDLE (versi 2.84)"
echo "ASAP       : inti OK$( [ "$CATATAN" = "1" ] && echo " · $CATATAN catatan" )"
echo "CATATAN LLM-PCMED: R87 murni UI + logika kamera WEB — TIDAK ada perubahan"
echo "  manifest/ikon/SW/scope/worker. Build APK tidak perlu penyesuaian."
echo "  Cadangan rollback: scripts/patch-backups/*.r87 (ranta .r86/.r85 tetap)."
echo "LOG        : /tmp/r87-test.log · /tmp/r87-build.log · /tmp/r87-deploy.log"
echo "============================================================================"
