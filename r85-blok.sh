#!/usr/bin/env bash
# ============================================================================
# BLOK-R85 — ROMBAKAN UI KAMERA + BUG ZOOM AUTOSAVE (4 keluhan lapangan)
# Pemilik & penerbit kode PWA: Z.ai · pola blok R83-C/R84 (copy-paste协议)
#
#   (A) pil zoom 1×/2× pindah ke DALAM pratinjau (di atas FOTO/VIDEO)
#       — dulu menumpuk di kolom rana & MENUTUPI toggle mode (fatal).
#   (B) sudut kiri-atas jadi kolom tunggal: PRO → hist → banner project;
#       tombol ⓘ info project turun ke bawah PRO — dulu TERTUTUP prochip.
#   (C) menu PRO portrait dirombak: sheet besar → DOCK IKON 4×4 kompak +
#       modal kecil per-kelompok (klik-klik). Pil zoom sadar rentang persen.
#   (D) BUG "kamera zoom sendiri setelah foto di project autosave":
#       bump resolusi kini menjaga rasio pratinjau + verifikasi pemulihan +
#       penyelamatan buka-ulang sesi otomatis (rate-limit 10 dtk).
#
# Versi 2.81 → 2.82 · TANPA perubahan manifest/ikon/SW/scope.
# ============================================================================
set -u
BASIS="/opt/fcam-rebuilt"
echo "BLOK-R85 · basis: $BASIS · patcher: scripts/r85/r85_patch.mjs"
echo "== R85 PATCHER: rombakan UI kamera + bug zoom autosave == $(date -u +%Y-%m-%dT%H:%M:%S).000Z =="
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
if grep -q "APP_VERSION = '2.82'" "$ST" 2>/dev/null; then
  echo "  settings.ts: R85 dikenali -> SUDAH DIPASANG (blok tidak mengubah apa pun)"
  echo "  (bila maksudnya menjalankan ulang uji/deploy: npx vitest run && npm run deploy)"
  exit 0
elif grep -q "APP_VERSION = '2.81'" "$ST" 2>/dev/null; then
  echo "  settings.ts: R84 (2.81) dikenali -> PASANG"
else
  echo "  settings.ts: versi tidak dikenal -> STOP (dasar bukan R84 bersih)"; exit 1
fi
if grep -q '"version": "2.81.0"' package.json; then echo "  package.json: 2.81.0 dikenali -> PASANG"
elif grep -q '"version": "2.82.0"' package.json; then echo "  package.json: sudah 2.82.0 -> STOP (setengah terpasang? pulihkan dari scripts/patch-backups/)"; exit 1
else echo "  package.json: versi tidak dikenal -> STOP"; exit 1; fi
if grep -q 'prosheet' src/screens/CameraScreen.tsx && grep -q 'zoompills' src/screens/CameraScreen.tsx; then
  echo "  CameraScreen.tsx: pra-R85 utuh -> AMAN dipatch"
else
  echo "  CameraScreen.tsx: penanda pra-R85 tidak utuh -> STOP"; exit 1
fi
echo

echo "== [3] pasang =="
mkdir -p scripts/r85
cat > scripts/r85/r85_patch.mjs <<'R85_PATCH_EOF'
#!/usr/bin/env node
// R85 PATCHER — ROMBAKAN UI KAMERA + BUG ZOOM AUTOSAVE (4 keluhan lapangan).
// Pemilik kode: Z.ai. Jalur: blok r85-blok.sh menulis berkas ini lalu
// menjalankannya. Idempoten-guard: berhenti rapi bila R85 sudah terpasang.
//
//  (A) Pil zoom 1×/2× pindah KE DALAM pratinjau, tepat di atas modepill
//      FOTO/VIDEO — dulu menumpuk di kolom rana & menimpa toggle mode.
//  (B) Sudut kiri-atas pratinjau jadi KOLOM TUNGGAL: prochip (12px) →
//      histchip (52px) → banner project (56px / 110px dgn hist) → draf.
//      Tombol ⓘ .preinfo turun ke 52px — dulu SEBELAH-SAMPING prochip
//      (menimpa) → info project tak bisa dibuka.
//  (C) Panel PRO portrait dirombak: sheet besar (menutupi layar) → DOCK
//      IKON 4×4 kompak. Ketuk ikon = nilai LANGSUNG berganti (siklus /
//      nyala-mati); EV/ISO/WB/fokus/preset/watermark/kemampuan membuka
//      modal kecil fokus — klik-klik, pola yang sama dgn .landpro.
//      Pil zoom kini sadar-rentang persen (quickZoomSteps — dulu tak
//      pernah terpilih di perangkat dgn rentang zoom 100–400).
//  (D) BUG "kamera zoom sendiri setelah foto di project autosave":
//      di alur autosave pengguna TETAP di layar kamera (tidak ada remount),
//      sementara pemulihan pasca-bump resolusi di sebagian perangkat gagal /
//      memotong (crop) trek → bidangan bergeser (terlihat "zoom in") sampai
//      kamera dibuka ulang. FIX ganda:
//      1. photoBumpTarget kini MENJAGA RASIO pratinjau (param curH) —
//         potongan pemulihan jatuh di area yang sama → bidangan tak bergeser.
//      2. restoreAfterBump VERIFIKASI lebar trek (bumpRestoreStuck) → bila
//         masih ter-bump: sesi dibuka ulang otomatis (rate-limit 10 dtk) —
//         persis "buka Galeri lalu balik" yang terbukti memulihkan.
//      3. Fallback ukuran dari elemen video bila getSettings tak melaporkan
//         width/height (dulu: pemulihan resolusi DILONGGARKI total).
//  BARU: tests/r85-procam.test.ts (16 uji murni). Versi 2.81 → 2.82.
//  TANPA perubahan manifest / ikon / SW / scope (notif LLM-PCMED ringan).
import fs from 'node:fs';
import path from 'node:path';

const BASIS = process.argv[2] || '/opt/fcam-rebuilt';
const log = (m) => console.log(m);
const fail = (m) => { console.error('GAGAL: ' + m); process.exit(1); };

function read(rel) { return fs.readFileSync(path.join(BASIS, rel), 'utf8'); }
function write(rel, s) { fs.writeFileSync(path.join(BASIS, rel), s); }
function backup(rel) {
  const dst = path.join(BASIS, 'scripts/patch-backups', rel + '.r85');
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
if (st.includes("APP_VERSION = '2.82'")) { log('  settings.ts: R85 SUDAH terpasang — tidak ada yang dilakukan.'); process.exit(0); }
if (!st.includes("APP_VERSION = '2.81'")) fail('settings.ts bukan 2.81 (pra-R85) — dasar tidak dikenal.');
if (!pj.includes('"version": "2.81.0"')) fail('package.json bukan 2.81.0 — dasar tidak dikenal.');
for (const [rel, marker] of [
  ['src/camera/useCamera.ts', 'export function photoBumpTarget'],
  ['src/screens/CameraScreen.tsx', 'zoompills'],
  ['src/screens/CameraScreen.tsx', 'prosheet'],
  ['src/styles/app.css', '.cam:not(.cam-land) .preinfo'],
]) { if (!read(rel).includes(marker)) fail('penanda pra-R85 tidak ada di ' + rel + ' (' + marker + ')'); }
log('  GUARD OK: dasar R84 (2.81) dikenali.');

// ================ 1. src/camera/useCamera.ts ================
{
  const rel = 'src/camera/useCamera.ts';
  let s = read(rel);
  const bak = backup(rel);

  // (1a) photoBumpTarget jaga-rasio + 3 fungsi murni baru
  s = once(s,
`/** Target bump momen-jepret R75: resolusi foto tertinggi yang diaku trek
 *  (dibatasi 4096\u00d73072 \u2014 cukup untuk sensor 12\u201316 MP). null = tak perlu
 *  bump (pratinjau sudah maksimum / ukuran kini tak terbaca).
 *  Murni \u2014 diuji di tests/camera-quality.test.ts. */
export function photoBumpTarget(capsW: number | null, capsH: number | null, curW: number): { w: number; h: number } | null {
  const w = typeof capsW === 'number' && capsW > 0 ? Math.min(capsW, 4096) : 4096;
  const h = typeof capsH === 'number' && capsH > 0 ? Math.min(capsH, 3072) : 3072;
  return curW > 0 && w > curW ? { w, h } : null;
}`,
`/** Target bump momen-jepret R75: resolusi foto tertinggi yang diaku trek
 *  (dibatasi 4096\u00d73072 \u2014 cukup untuk sensor 12\u201316 MP). null = tak perlu
 *  bump (pratinjau sudah maksimum / ukuran kini tak terbaca).
 *  R85: bila rasio pratinjau diketahui (curH > 0), target MENJAGA RASIO itu.
 *  Pemulihan pasca-bump di sebagian perangkat memotong (crop) trek resolusi
 *  tinggi ke rasio pratinjau; bila rasio target = rasio pratinjau, potongan
 *  itu jatuh tepat di area yang sama \u2192 bidangan (FOV) tidak bergeser \u2014
 *  akar bug "kamera zoom sendiri setelah foto di project autosave" dicabut.
 *  curH tak diketahui \u2192 perilaku lama (target dari kemampuan, 4:3).
 *  Murni \u2014 diuji di tests/camera-quality.test.ts + tests/r85-procam.test.ts. */
export function photoBumpTarget(capsW: number | null, capsH: number | null, curW: number, curH?: number): { w: number; h: number } | null {
  const wCap = typeof capsW === 'number' && capsW > 0 ? Math.min(capsW, 4096) : 4096;
  const hCap = typeof capsH === 'number' && capsH > 0 ? Math.min(capsH, 3072) : 3072;
  if (curW <= 0) return null;
  if (!(typeof curH === 'number' && curH > 0)) return wCap > curW ? { w: wCap, h: hCap } : null;
  let tw = wCap;
  let th = Math.round(tw * curH / curW);
  if (th > hCap) { th = hCap; tw = Math.round(th * curW / curH); }
  return tw > curW && th > curH ? { w: tw, h: th } : null;
}

/** R85: apakah trek masih ter-bump setelah pemulihan? (lebar hasil jauh
 *  lebih besar dari sebelum bump \u2192 perangkat gagal memulihkan resolusi
 *  pratinjau \u2192 sesi perlu dibuka ulang). Murni \u2014 diuji r85-procam. */
export function bumpRestoreStuck(beforeW: number, afterW: number): boolean {
  return beforeW > 0 && afterW > 0 && afterW > beforeW * 1.25;
}

/** R85: pil zoom cepat dari rentang zoom perangkat \u2014 dinormalisasi ke
 *  zr.min. Sebagian perangkat melaporkan rentang PERSEN (100\u2013400), bukan
 *  1\u20134; pil lama membandingkan zoom dgn literal 1/2 sehingga di rentang
 *  persen tak pernah ada pil terpilih & tombol 2\u00d7 diklem ke minimum.
 *  Murni \u2014 diuji r85-procam. */
export function quickZoomSteps(zr: { min: number; max: number } | null | undefined): { label: string; value: number }[] {
  if (!zr || !(zr.max > zr.min)) return [];
  const base = zr.min;
  const out = [{ label: '1\u00d7', value: base }];
  const dua = base * 2;
  if (dua <= zr.max + 0.05) out.push({ label: '2\u00d7', value: Math.min(dua, zr.max) });
  return out;
}

/** R85: apakah pil faktor ini yang sedang aktif? (relatif thd zr.min \u2014
 *  konsisten dgn label zoom di CameraScreen yang memakai zoom/zr.min). */
export function zoomStepActive(zoom: number, zr: { min: number } | null | undefined, value: number): boolean {
  if (!zr || !(zr.min > 0)) return Math.abs(zoom - value) < 0.05;
  return Math.abs(zoom / zr.min - value / zr.min) <= 0.06;
}`,
  'photoBumpTarget+baru');

  // (1b) bumpRescueRef
  s = once(s,
`  // R75: bump momen-jepret sedang aktif \u2014 gubernur performa di CameraScreen
  // menjauh dari jendela ini (frame bisa sesaat beku/berubah ukuran).
  const capBusyRef = useRef(false);`,
`  // R75: bump momen-jepret sedang aktif \u2014 gubernur performa di CameraScreen
  // menjauh dari jendela ini (frame bisa sesaat beku/berubah ukuran).
  const capBusyRef = useRef(false);
  // R85: waktu penyelamatan terakhir (buka-ulang sesi bila trek gagal pulih
  // pasca-bump) \u2014 dijeda 10 dtk agar tidak berulang tanpa henti.
  const bumpRescueRef = useRef(0);`,
  'bumpRescueRef');

  // (1c) restoreAfterBump: fallback ukuran + verifikasi + penyelamatan
  s = once(s,
`  /** Pulihkan trek pasca-bump R75 (best-effort): resolusi semula + torch +
   *  zoom \u2014 kendali advanced bisa ter-reset oleh applyConstraints resolusi. */
  const restoreAfterBump = useCallback(async (t: MediaStreamTrack, before: { width?: number; height?: number }) => {
    const bw = typeof before.width === 'number' ? before.width : 0;
    const bh = typeof before.height === 'number' ? before.height : 0;
    if (bw > 0 && bh > 0) { try { await t.applyConstraints({ width: { ideal: bw }, height: { ideal: bh } }); } catch { /* best-effort */ } }
    if (torchOn) { try { await t.applyConstraints({ advanced: [{ torch: true } as any] }); } catch { /* best-effort */ } }
    const zr = zoomRangeRef.current;
    if (zr && Number.isFinite(zoom) && zoom > zr.min) { try { await t.applyConstraints({ advanced: [{ zoom } as any] }); } catch { /* best-effort */ } }
    refreshProActual();
  }, [torchOn, zoom, refreshProActual]);`,
`  /** Pulihkan trek pasca-bump R75 (best-effort): resolusi semula + torch +
   *  zoom \u2014 kendali advanced bisa ter-reset oleh applyConstraints resolusi.
   *  R85: (1) fallback ukuran dari elemen video bila getSettings tak
   *  melaporkan width/height (dulu pemulihan resolusi dilonggarki total);
   *  (2) VERIFIKASI hasil \u2014 bila trek masih ter-bump, sesi dibuka ulang
   *  (nonce++, rate-limit 10 dtk). Di alur autosave project pengguna TETAP
   *  di layar kamera (tidak ada remount alami seperti buka Galeri/Daftar),
   *  jadi pemulihan ini wajib dijamin \u2014 akar "kamera zoom sendiri setelah
   *  foto di project autosave & tidak bisa balik". */
  const restoreAfterBump = useCallback(async (t: MediaStreamTrack, before: { width?: number; height?: number }, fb?: { w: number; h: number }) => {
    const bw = typeof before.width === 'number' && before.width > 0 ? before.width : (fb?.w ?? 0);
    const bh = typeof before.height === 'number' && before.height > 0 ? before.height : (fb?.h ?? 0);
    if (bw > 0 && bh > 0) { try { await t.applyConstraints({ width: { ideal: bw }, height: { ideal: bh } }); } catch { /* best-effort */ } }
    if (torchOn) { try { await t.applyConstraints({ advanced: [{ torch: true } as any] }); } catch { /* best-effort */ } }
    const zr = zoomRangeRef.current;
    if (zr && Number.isFinite(zoom) && zoom > zr.min) { try { await t.applyConstraints({ advanced: [{ zoom } as any] }); } catch { /* best-effort */ } }
    refreshProActual();
    if (bw > 0 && !nat && !rec.current) {
      await sleep(220);
      try {
        const s2 = t.getSettings() as { width?: number };
        if (typeof s2.width === 'number' && bumpRestoreStuck(bw, s2.width)) {
          const now = Date.now();
          if (now - bumpRescueRef.current > 10_000) {
            bumpRescueRef.current = now;
            setNonce((n) => n + 1); // buka ulang sesi \u2014 pemulihan terjamin
          }
        }
      } catch { /* abaikan */ }
    }
  }, [torchOn, zoom, refreshProActual, nat]);`,
  'restoreAfterBump');

  // (1d) stillCanvas: rasio pratinjau + fallback ukuran ke restore
  s = once(s,
`      const caps = (t.getCapabilities?.() ?? {}) as { width?: { max?: number }; height?: { max?: number } };
      const before = t.getSettings() as { width?: number; height?: number };
      const tgt = photoBumpTarget(caps.width?.max ?? null, caps.height?.max ?? null, v.videoWidth);`,
`      const caps = (t.getCapabilities?.() ?? {}) as { width?: { max?: number }; height?: { max?: number } };
      const before = t.getSettings() as { width?: number; height?: number };
      // R85: rasio pratinjau dibawa ke target bump (bidangan tak bergeser
      // pasca-pulih) + fallback ukuran bila getSettings kosong.
      const fb = { w: v.videoWidth, h: v.videoHeight };
      const tgt = photoBumpTarget(caps.width?.max ?? null, caps.height?.max ?? null, v.videoWidth, v.videoHeight);`,
  'stillCanvas-bump');
  const nRest = s.split('await restoreAfterBump(t, before);').length - 1;
  if (nRest !== 2) fail('pemanggil restoreAfterBump = ' + nRest + ' (harapan 2)');
  s = s.split('await restoreAfterBump(t, before);').join('await restoreAfterBump(t, before, fb);');

  write(rel, s);
  log('  useCamera.ts: 4 suntingan OK (cadangan: ' + bak + ')');
}

// ================ 2. src/screens/CameraScreen.tsx ================
{
  const rel = 'src/screens/CameraScreen.tsx';
  let s = read(rel);
  const bak = backup(rel);

  // (2a) ikon lucide baru utk dock PRO
  s = once(s,
"import { BarChart3, Camera, ChevronUp, Cloud, CloudOff, Crop, Focus, Grid3x3, Image as ImageIcon, Info, MapPin, Mic, Palette, Radio, RefreshCw, RotateCcw, Ruler, Settings as Cog, SlidersHorizontal, Stamp, SwitchCamera, Timer, X, Zap, ZapOff } from 'lucide-react';",
"import { Aperture, BarChart3, Camera, ChevronUp, Cloud, CloudOff, Crosshair, Crop, Focus, Grid3x3, Image as ImageIcon, Info, MapPin, Mic, Palette, Radio, RefreshCw, RotateCcw, Ruler, Settings as Cog, SlidersHorizontal, Sparkles, Stamp, Sun, SwitchCamera, Thermometer, Timer, X, Zap, ZapOff } from 'lucide-react';",
  'lucide-import');

  // (2b) helper zoom sadar-rentang
  s = once(s,
"import { useCamera, nativeVideoQuality, type ApplyResult, type ProKey } from '../camera/useCamera';",
"import { useCamera, nativeVideoQuality, quickZoomSteps, zoomStepActive, type ApplyResult, type ProKey } from '../camera/useCamera';",
  'usecamera-import');

  // (2c) GRID_SHORT lencana dock
  s = once(s,
"const GRID_CYCLE: GridOpt[] = ['off', 'thirds', 'golden', 'center', 'level'];",
"const GRID_CYCLE: GridOpt[] = ['off', 'thirds', 'golden', 'center', 'level'];\n// R85: lencana pendek utk ikon grid di dock PRO (label penuh ada di aria-label).\nconst GRID_SHORT: Record<GridOpt, string> = { off: '', thirds: '3\u00d73', golden: '\u03c6', center: '+', level: 'L' };",
  'grid-short');

  // (2d) state sub-menu PRO
  s = once(s,
`  // ---- Rilis 18: Mode PRO ----
  const [proOpen, setProOpen] = useState(false);`,
`  // ---- Rilis 18: Mode PRO ----
  const [proOpen, setProOpen] = useState(false);
  // R85: sub-menu PRO yang terbuka dari dock ikon (null = tertutup).
  // Mengganti sheet besar: dock = kumpulan ikon; ikon ber-slider/preset/
  // watermark/kemampuan membuka modal kecil ini \u2014 tinggal klik-klik.
  const [proSub, setProSub] = useState<null | 'preset' | 'ev' | 'iso' | 'wb' | 'focus' | 'wm' | 'caps'>(null);`,
  'prosub-state');

  // (2e) pil zoom masuk pratinjau (portrait) \u2014 sisip sebelum modepill
  s = once(s,
`        {cam.status === 'live' && !cam.recording && (
          <div className="modepill" role="radiogroup" aria-label="Mode kamera">`,
`        {/* R85: pil zoom cepat pindah KE DALAM pratinjau, tepat di atas
            modepill \u2014 dulu menumpuk di kolom rana & menimpa FOTO/VIDEO. */}
        {!land && cam.zoomRange && cam.status === 'live' && !cam.recording && quickZoomSteps(cam.zoomRange).length > 1 && (
          <div className="zoompills" role="group" aria-label="Zoom cepat">
            {quickZoomSteps(cam.zoomRange).map((s) => (
              <button key={s.label} className={zoomStepActive(cam.zoom, cam.zoomRange, s.value) ? 'sel' : ''} onClick={() => void cam.applyZoom(s.value)} aria-pressed={zoomStepActive(cam.zoom, cam.zoomRange, s.value)}>{s.label}</button>
            ))}
          </div>
        )}
        {cam.status === 'live' && !cam.recording && (
          <div className="modepill" role="radiogroup" aria-label="Mode kamera">`,
  'preview-zoompills');

  // (2f) buang pil zoom dari kolom rana portrait
  s = once(s,
`        <div className="shutter-wrap">
          {/* R82-apk Tahap 9: pil zoom cepat ala One UI (1\u00d7/2\u00d7) */}
          {cam.zoomRange && cam.zoomRange.max >= 1.9 && cam.status === 'live' && !cam.recording && (
            <div className="zoompills" role="group" aria-label="Zoom cepat">
              <button className={Math.abs(cam.zoom - 1) < 0.05 ? 'sel' : ''} onClick={() => void cam.applyZoom(1)} aria-pressed={Math.abs(cam.zoom - 1) < 0.05}>1\u00d7</button>
              <button className={Math.abs(cam.zoom - 2) < 0.05 ? 'sel' : ''} onClick={() => void cam.applyZoom(2)} aria-pressed={Math.abs(cam.zoom - 2) < 0.05}>2\u00d7</button>
            </div>
          )}
          {pro.timer > 0 && cam.mode === 'photo' && cam.status === 'live' && !cam.recording && (`,
`        <div className="shutter-wrap">
          {/* R85: pil zoom cepat pindah ke pratinjau (di atas modepill) \u2014
              kolom rana kini hanya rana + cip timer/tombol frame. */}
          {pro.timer > 0 && cam.mode === 'photo' && cam.status === 'live' && !cam.recording && (`,
  'portrait-shutter');

  // (2g) pil zoom lanskap \u2192 sadar rentang
  s = once(s,
`            {/* R82-apk Tahap 9: pil zoom cepat ala One UI (1\u00d7/2\u00d7) */}
            {cam.zoomRange && cam.zoomRange.max >= 1.9 && cam.status === 'live' && !cam.recording && (
              <div className="zoompills" role="group" aria-label="Zoom cepat">
                <button className={Math.abs(cam.zoom - 1) < 0.05 ? 'sel' : ''} onClick={() => void cam.applyZoom(1)} aria-pressed={Math.abs(cam.zoom - 1) < 0.05}>1\u00d7</button>
                <button className={Math.abs(cam.zoom - 2) < 0.05 ? 'sel' : ''} onClick={() => void cam.applyZoom(2)} aria-pressed={Math.abs(cam.zoom - 2) < 0.05}>2\u00d7</button>
              </div>
            )}`,
`            {/* R82-apk Tahap 9: pil zoom cepat ala One UI \u2014 R85: sadar rentang */}
            {cam.zoomRange && quickZoomSteps(cam.zoomRange).length > 1 && cam.status === 'live' && !cam.recording && (
              <div className="zoompills" role="group" aria-label="Zoom cepat">
                {quickZoomSteps(cam.zoomRange).map((s) => (
                  <button key={s.label} className={zoomStepActive(cam.zoom, cam.zoomRange, s.value) ? 'sel' : ''} onClick={() => void cam.applyZoom(s.value)} aria-pressed={zoomStepActive(cam.zoom, cam.zoomRange, s.value)}>{s.label}</button>
                ))}
              </div>
            )}`,
  'land-zoompills');

  // (2h) GANTI sheet PRO besar \u2192 dock ikon + modal kecil (marker slicing)
  const START = '      {/* R68: panel PRO ber-teks penuh hanya di posisi tegak';
  const END = '      {/* R47: formulir baru pra-jepret';
  const iS = s.indexOf(START);
  const iE = s.indexOf(END);
  if (iS < 0 || iE < 0 || iE <= iS) fail('blok prosheet tidak ditemukan (start=' + iS + ', end=' + iE + ')');
  const DOCK = `      {/* R85: panel PRO dirombak \u2014 sheet besar (menutupi layar) diganti
          DOCK IKON kompak: ketuk ikon = nilai langsung berganti (siklus /
          nyala-mati), ikon ber-slider (EV/ISO/WB/fokus) + preset/watermark/
          kemampuan membuka modal kecil fokus \u2014 tinggal klik-klik. Pola yang
          sama dgn menu PRO lanskap (.landpro). State & verifikasi perangkat
          tidak berubah (setPro/applyProCtl/slidePro dipakai apa adanya). */}
      {proOpen && !land && (
        <div className="prodim" onClick={(e) => { if (e.target === e.currentTarget) { setProOpen(false); setProSub(null); } }}>
          <div className="prodock" role="dialog" aria-label="Menu Mode PRO \u2014 kumpulan ikon">
            <div className="prodock-head">
              <b><SlidersHorizontal size={14} />MODE PRO</b>
              <button className="icon-btn" onClick={() => { setProOpen(false); setProSub(null); }} aria-label="Tutup menu PRO"><X size={18} /></button>
            </div>
            <div className="prodock-grid">
              <button className="pdico" onClick={() => setProSub('preset')} aria-label={'Preset adegan: ' + (activePreset ? activePreset.name : 'standar') + ' \u2014 ketuk untuk memilih'} title="Preset adegan"><Sparkles size={20} /><span className="pdbadge">{activePreset ? activePreset.name : 'Standar'}</span></button>
              <button className={'pdico' + (pro.grid !== 'off' ? ' on' : '')} onClick={() => { const i = GRID_CYCLE.indexOf(pro.grid); void selectGrid(GRID_CYCLE[(i + 1) % GRID_CYCLE.length]); }} aria-label={'Gaya grid: ' + GRID_LABEL[pro.grid] + ' \u2014 ketuk untuk ganti'} title={'Grid: ' + GRID_LABEL[pro.grid]}><Grid3x3 size={20} />{pro.grid !== 'off' && <span className="pdbadge">{GRID_SHORT[pro.grid]}</span>}</button>
              <button className={'pdico' + (pro.timer > 0 ? ' on' : '')} onClick={() => { const i = TIMER_OPTS.indexOf(pro.timer); setPro({ timer: TIMER_OPTS[(i + 1) % TIMER_OPTS.length] }); }} aria-label={'Timer: ' + (pro.timer > 0 ? pro.timer + ' detik' : 'mati') + ' \u2014 ketuk untuk ganti'} title="Timer"><Timer size={20} />{pro.timer > 0 && <span className="pdbadge">{pro.timer}s</span>}</button>
              <button className={'pdico' + (pro.aspect !== 'free' ? ' on' : '')} onClick={() => { const list: AspectOpt[] = ['free', '4:3', '16:9', '1:1']; const i = list.indexOf(pro.aspect); setPro({ aspect: list[(i + 1) % list.length] }); }} aria-label={'Rasio foto: ' + ASPECT_LABEL[pro.aspect] + ' \u2014 ketuk untuk ganti'} title="Rasio foto"><Crop size={20} />{pro.aspect !== 'free' && <span className="pdbadge">{pro.aspect}</span>}</button>
              <button className={'pdico' + (pro.histogram ? ' on' : '')} onClick={() => setPro({ histogram: !pro.histogram })} aria-pressed={pro.histogram} aria-label={'Histogram langsung: ' + (pro.histogram ? 'nyala' : 'mati')} title="Histogram langsung"><BarChart3 size={20} /></button>
              <button className={'pdico' + (pro.peaking ? ' on' : '')} onClick={() => setPro({ peaking: !pro.peaking })} aria-pressed={pro.peaking} aria-label={'Focus peaking: ' + (pro.peaking ? 'nyala' : 'mati')} title="Focus peaking"><Focus size={20} /></button>
              <button className={'pdico' + (pro.expo ? ' on' : '')} onClick={() => setPro({ expo: !pro.expo })} aria-pressed={pro.expo} aria-label={'Verifikasi eksposur: ' + (pro.expo ? 'nyala' : 'mati')} title="Verifikasi eksposur setelah jepret"><Ruler size={20} /></button>
              <button className={'pdico' + (pro.geo ? ' on' : '')} onClick={() => setPro({ geo: !pro.geo })} aria-pressed={pro.geo} aria-label={'Tanda lokasi GPS: ' + (pro.geo ? 'nyala' : 'mati')} title="Tanda lokasi (GPS) pada foto"><MapPin size={20} /></button>
              <button className={'pdico' + (pro.wmOn ? ' on' : '')} onClick={() => { if (pro.wmOn) setPro({ wmOn: false }); else { setPro({ wmOn: true }); setProSub('wm'); } }} aria-pressed={pro.wmOn} aria-label={'Watermark: ' + (pro.wmOn ? 'nyala \u2014 ketuk untuk matikan' : 'mati \u2014 ketuk untuk nyalakan & atur teks')} title="Watermark pada foto"><Stamp size={20} />{pro.wmOn && <span className="pdbadge">T</span>}</button>
              <button className="pdico on" onClick={() => { const i = CAM_THEMES.indexOf(pro.camTheme); setPro({ camTheme: CAM_THEMES[(i + 1) % CAM_THEMES.length] }); }} aria-label={'Tema tampilan kamera: ' + CAM_THEME_LABEL[pro.camTheme] + ' \u2014 ketuk untuk ganti'} title={'Tema tampilan: ' + CAM_THEME_LABEL[pro.camTheme]}><Palette size={20} /><span className="pdbadge">{CAM_THEME_LABEL[pro.camTheme].slice(0, 5)}</span></button>
              {!!caps?.ev && <button className="pdico" onClick={() => setProSub('ev')} aria-label={'Eksposur EV \u2014 ' + (pro.ev == null ? 'otomatis' : 'tersimpan ' + pro.ev) + ' \u2014 ketuk untuk atur'} title="Eksposur (EV)"><Sun size={20} /><span className="pdbadge">{pro.ev == null ? 'A' : String(pro.ev)}</span></button>}
              {!!caps?.iso && <button className="pdico" onClick={() => setProSub('iso')} aria-label={'ISO \u2014 ' + (pro.iso == null ? 'otomatis' : 'tersimpan ' + pro.iso) + ' \u2014 ketuk untuk atur'} title="ISO"><Aperture size={20} /><span className="pdbadge">{pro.iso == null ? 'A' : 'ISO'}</span></button>}
              {!!caps?.wbK && <button className="pdico" onClick={() => setProSub('wb')} aria-label={'White balance \u2014 ' + (pro.wbK == null ? 'otomatis' : 'tersimpan ' + pro.wbK + 'K') + ' \u2014 ketuk untuk atur'} title="White balance (Kelvin)"><Thermometer size={20} /><span className="pdbadge">{pro.wbK == null ? 'A' : pro.wbK + 'K'}</span></button>}
              {caps?.focusDistance != null && caps.focusModes.includes('manual') && <button className="pdico" onClick={() => setProSub('focus')} aria-label="Jarak fokus manual \u2014 ketuk untuk atur" title="Fokus manual"><Crosshair size={20} /></button>}
              <button className="pdico" onClick={() => setProSub('caps')} aria-label="Kemampuan perangkat ini" title="Kemampuan perangkat"><Info size={20} /></button>
              <button className="pdico" onClick={() => void resetProAll()} aria-label="Kembalikan EV/ISO/WB/fokus ke otomatis" title="Kembalikan EV/ISO/WB/Fokus ke otomatis"><RotateCcw size={20} /></button>
            </div>
          </div>
        </div>
      )}

      {/* R85: modal kecil fokus PRO \u2014 dibuka dari dock ikon. */}
      {proSub && !land && (
        <div className="modal" onClick={(e) => { if (e.target === e.currentTarget) setProSub(null); }}>
          <div className="sheet prosub" role="dialog" aria-label="Pengaturan Mode PRO">
            {proSub === 'preset' && (<>
              <div className="prohead"><h2><Sparkles size={16} />Preset adegan</h2><button className="icon-btn" onClick={() => setProSub(null)} aria-label="Tutup"><X size={18} /></button></div>
              <div className="row wrap" style={{ gap: 6 }}>
                {PRO_PRESETS.map((p) => (
                  <button key={p.id} className={'chip' + (pro.preset === p.id ? ' sel' : '')} onClick={() => applyPresetValues(p.id, p.values)} title={p.hint}>{p.name}</button>
                ))}
                {pro.custom && <button className={'chip' + (pro.preset === 'kustom' ? ' sel' : '')} onClick={() => applyPresetValues('kustom', pro.custom!)}>Kustom</button>}
                <button className="chip" onClick={saveCustomPreset} title="Simpan pengaturan saat ini sebagai preset Kustom">+ Simpan kustom</button>
              </div>
              {activePreset && <p className="hint" style={{ marginTop: 6 }}>{activePreset.name}: {activePreset.hint}.</p>}
              <button className="btn primary block" style={{ marginTop: 10 }} onClick={() => setProSub(null)}>Selesai</button>
            </>)}
            {proSub === 'ev' && !!caps?.ev && (<>
              <div className="prohead"><h2><Sun size={16} />Eksposur (EV)</h2><button className="icon-btn" onClick={() => setProSub(null)} aria-label="Tutup"><X size={18} /></button></div>
              <div className="prorow">
                <div className="prolabel">Eksposur <span className={'prores ' + (proResult.ev ?? '')}>{proResult.ev ? RESULT_LABEL[proResult.ev] : pro.ev == null ? 'otomatis' : 'tersimpan ' + pro.ev}</span></div>
                <div className="proctl">
                  <input type="range" min={caps.ev.min} max={caps.ev.max} step={caps.ev.step} value={proSlide.ev ?? caps.ev.min} onChange={(e) => slidePro('ev', Number(e.target.value))} aria-label="Eksposur EV" />
                  <button className="chip" onClick={() => { setProSlide((s) => ({ ...s, ev: null })); void applyProCtl('ev', null); }}>Auto</button>
                </div>
              </div>
              <p className="hint">Setiap perubahan diverifikasi ulang dari perangkat. Bila label menulis "DITOLAK", perangkat menolak nilainya dan kembali ke otomatis \u2014 kejujuran perangkat, bukan galat aplikasi.</p>
              <button className="btn primary block" style={{ marginTop: 10 }} onClick={() => setProSub(null)}>Selesai</button>
            </>)}
            {proSub === 'iso' && !!caps?.iso && (<>
              <div className="prohead"><h2><Aperture size={16} />ISO</h2><button className="icon-btn" onClick={() => setProSub(null)} aria-label="Tutup"><X size={18} /></button></div>
              <div className="prorow">
                <div className="prolabel">ISO <span className={'prores ' + (proResult.iso ?? '')}>{proResult.iso ? RESULT_LABEL[proResult.iso] : pro.iso == null ? 'otomatis' : 'tersimpan ' + pro.iso}</span></div>
                <div className="proctl">
                  <input type="range" min={caps.iso.min} max={caps.iso.max} step={caps.iso.step} value={proSlide.iso ?? caps.iso.min} onChange={(e) => slidePro('iso', Number(e.target.value))} aria-label="ISO" />
                  <button className="chip" onClick={() => { setProSlide((s) => ({ ...s, iso: null })); void applyProCtl('iso', null); }}>Auto</button>
                </div>
              </div>
              <button className="btn primary block" style={{ marginTop: 10 }} onClick={() => setProSub(null)}>Selesai</button>
            </>)}
            {proSub === 'wb' && !!caps?.wbK && (<>
              <div className="prohead"><h2><Thermometer size={16} />White balance (Kelvin)</h2><button className="icon-btn" onClick={() => setProSub(null)} aria-label="Tutup"><X size={18} /></button></div>
              <div className="prorow">
                <div className="prolabel">White balance <span className={'prores ' + (proResult.wb ?? '')}>{proResult.wb ? RESULT_LABEL[proResult.wb] : pro.wbK == null ? 'otomatis' : 'tersimpan ' + pro.wbK + 'K'}</span></div>
                <div className="proctl">
                  <input type="range" min={caps.wbK.min} max={caps.wbK.max} step={caps.wbK.step} value={proSlide.wbK ?? caps.wbK.min} onChange={(e) => slidePro('wbK', Number(e.target.value))} aria-label="White balance Kelvin" />
                  <button className="chip" onClick={() => { setProSlide((s) => ({ ...s, wbK: null })); void applyProCtl('wb', null); }}>Auto</button>
                </div>
              </div>
              <button className="btn primary block" style={{ marginTop: 10 }} onClick={() => setProSub(null)}>Selesai</button>
            </>)}
            {proSub === 'focus' && caps?.focusDistance != null && caps.focusModes.includes('manual') && (<>
              <div className="prohead"><h2><Crosshair size={16} />Jarak fokus manual</h2><button className="icon-btn" onClick={() => setProSub(null)} aria-label="Tutup"><X size={18} /></button></div>
              <div className="prorow">
                <div className="prolabel">Fokus <span className={'prores ' + (proResult.focus ?? '')}>{proResult.focus ? RESULT_LABEL[proResult.focus] : 'ketuk pratinjau untuk fokus otomatis'}</span></div>
                <div className="proctl">
                  <input type="range" min={caps.focusDistance.min} max={caps.focusDistance.max} step={caps.focusDistance.step} value={proSlide.focusDist ?? caps.focusDistance.min} onChange={(e) => slidePro('focusDist', Number(e.target.value))} aria-label="Jarak fokus" />
                  <button className="chip" onClick={() => { setProSlide((s) => ({ ...s, focusDist: null })); void applyProCtl('focus', null); }}>Auto</button>
                </div>
              </div>
              <button className="btn primary block" style={{ marginTop: 10 }} onClick={() => setProSub(null)}>Selesai</button>
            </>)}
            {proSub === 'wm' && (<>
              <div className="prohead"><h2><Stamp size={16} />Watermark</h2><button className="icon-btn" onClick={() => setProSub(null)} aria-label="Tutup"><X size={18} /></button></div>
              <div className="field">
                <label>Teks watermark (maks 40 karakter)</label>
                <input className="input" value={pro.watermark} maxLength={40} placeholder="mis. Sekolah Lensa \u00b7 PA 2026" onChange={(e) => setPro({ watermark: e.target.value })} />
              </div>
              <p className="hint">Digambar halus di pojok kanan bawah setiap FOTO (tidak pada video; tidak pada foto yang sudah ada).</p>
              <button className="btn primary block" style={{ marginTop: 10 }} onClick={() => setProSub(null)}>Selesai</button>
            </>)}
            {proSub === 'caps' && (<>
              <div className="prohead"><h2><Info size={16} />Kemampuan perangkat ini</h2><button className="icon-btn" onClick={() => setProSub(null)} aria-label="Tutup"><X size={18} /></button></div>
              <div className="row wrap" style={{ gap: 6 }}>
                {caps ? (<>
                  {capRow(!!caps.ev, 'EV')}
                  {capRow(!!caps.iso, 'ISO')}
                  {capRow(!!caps.wbK, 'White balance')}
                  {capRow(caps.focusDistance != null && caps.focusModes.includes('manual'), 'Fokus manual')}
                  {capRow(caps.focusModes.includes('single-shot'), 'Ketuk-fokus')}
                  {capRow(!!caps.zoom, 'Zoom')}
                  {capRow(caps.torch, 'Lampu')}
                </>) : <span className="hint">Membaca kemampuan perangkat\u2026</span>}
              </div>
              <p className="hint">Perangkat yang tidak melaporkan kendali lanjutan (umum di iPhone/iOS) tetap bisa memakai fitur bingkai \u2014 grid, timer, rasio, histogram, peaking.</p>
              <button className="btn primary block" style={{ marginTop: 10 }} onClick={() => setProSub(null)}>Tutup</button>
            </>)}
          </div>
        </div>
      )}

`;
  s = s.slice(0, iS) + DOCK + s.slice(iE);

  write(rel, s);
  log('  CameraScreen.tsx: 8 suntingan OK (cadangan: ' + bak + ')');
}

// ================ 3. src/styles/app.css ================
{
  const rel = 'src/styles/app.css';
  let s = read(rel);
  const bak = backup(rel);

  s = once(s, '.cam:not(.cam-land) .preview .next-banner { top: 12px; bottom: auto; }',
              '.cam:not(.cam-land) .preview .next-banner { top: 56px; bottom: auto; }', 'next-banner');
  s = once(s, '.cam:not(.cam-land) .preview .draft-banner { top: 74px; } /* tumpuk di bawah banner project */',
              '.cam:not(.cam-land) .preview .draft-banner { top: 108px; } /* tumpuk di bawah banner project */', 'draft-banner');
  s = once(s, '.cam:not(.cam-land) .preview.with-hist .histchip { top: 12px; }',
              '.cam:not(.cam-land) .preview.with-hist .histchip { top: 52px; } /* R85: di bawah prochip \u2014 dulu menimpa */', 'histchip');
  s = once(s, '.cam:not(.cam-land) .preview.with-hist .next-banner { top: 66px; }',
              '.cam:not(.cam-land) .preview.with-hist .next-banner { top: 110px; }', 'next-banner-hist');
  s = once(s, '.cam:not(.cam-land) .preview.with-hist .draft-banner { top: 128px; }',
              '.cam:not(.cam-land) .preview.with-hist .draft-banner { top: 162px; }', 'draft-banner-hist');
  s = once(s, `.cam:not(.cam-land) .preinfo {
  position: absolute; top: 12px; left: 12px; width: 36px; height: 36px;`,
`/* R85: tombol \u24d8 info project turun ke bawah prochip \u2014 dulu satu titik
   dgn prochip (tertutup, tak bisa dibuka). */
.cam:not(.cam-land) .preinfo {
  position: absolute; top: 52px; left: 12px; width: 36px; height: 36px;`, 'preinfo');
  s = once(s, '.cam:not(.cam-land) .preview.with-hist .preinfo { top: 66px; }',
              '.cam:not(.cam-land) .preview.with-hist .preinfo { top: 104px; }', 'preinfo-hist');

  s += `

/* ===== R85: tata letak kamera \u2014 pil zoom di pratinjau + dock ikon PRO ===== */
/* Pil zoom cepat pindah KE DALAM pratinjau, tepat di atas modepill FOTO/VIDEO
   (dulu di kolom rana \u2014 menumpuk & menimpa toggle mode). Cip indikator zoom
   (cubit) ikut naik supaya tidak menimpa modepill. */
.cam:not(.cam-land) .preview .zoompills { position: absolute; bottom: 56px; left: 50%; transform: translateX(-50%); z-index: 4; }
.cam:not(.cam-land) .preview .zoomchip { bottom: 108px; }

/* Dock ikon PRO (R85) \u2014 pengganti sheet besar yang menutupi layar.
   Ketuk ikon = nilai langsung berganti; ikon ber-slider membuka modal kecil. */
.prodim { position: absolute; inset: 0; z-index: 40; background: rgba(0,0,0,.32); animation: slFade .12s ease-out; }
.prodock { position: absolute; top: 52px; left: 12px; right: 12px; max-width: 300px; padding: 10px 12px 12px; border-radius: var(--r-m); background: rgba(16,17,20,.97); border: 1px solid rgba(255,255,255,.16); box-shadow: 0 10px 34px rgba(0,0,0,.5); animation: slDrop .18s ease-out; }
.prodock-head { display: flex; align-items: center; justify-content: space-between; gap: 8px; margin-bottom: 8px; color: #fff; }
.prodock-head b { display: inline-flex; align-items: center; gap: 6px; font-size: 12px; font-weight: 800; letter-spacing: .08em; }
.prodock-grid { display: grid; grid-template-columns: repeat(4, 1fr); gap: 8px; }
.pdico { position: relative; display: grid; place-items: center; min-width: 0; min-height: 48px; border-radius: 12px; background: rgba(255,255,255,.07); border: 1px solid rgba(255,255,255,.12); color: #fff; }
.pdico:active { background: rgba(255,255,255,.18); }
.pdico.on { border-color: var(--accent); color: var(--accent); }
.pdbadge { position: absolute; bottom: 3px; left: 50%; transform: translateX(-50%); max-width: 90%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; font-size: 9px; font-weight: 800; color: rgba(255,255,255,.85); }
.pdico.on .pdbadge { color: var(--accent); }

/* Modal kecil fokus PRO (preset/EV/ISO/WB/fokus/watermark/kemampuan) */
.prosub { max-width: 380px; }
`;
  write(rel, s);
  log('  app.css: 7 suntingan + blok R85 OK (cadangan: ' + bak + ')');
}

// ================ 4. tests/r85-procam.test.ts (BARU) ================
{
  const rel = 'tests/r85-procam.test.ts';
  if (fs.existsSync(path.join(BASIS, rel))) fail('tests/r85-procam.test.ts sudah ada — tolak menimpa.');
  write(rel, `// R85: uji unit perbaikan kamera \u2014 semua fungsi murni (tanpa DOM).
// (1) photoBumpTarget kini MENJAGA RASIO pratinjau (param curH) \u2014 akar bug
//     lapangan "kamera zoom sendiri setelah foto di project autosave":
//     pemulihan pasca-bump di sebagian perangkat memotong trek resolusi
//     tinggi ke rasio pratinjau; rasio target = rasio pratinjau \u2192 potongan
//     itu jatuh di area yang sama \u2192 bidangan tidak bergeser.
// (2) bumpRestoreStuck \u2014 deteksi trek yang gagal dipulihkan (pemicu
//     penyelamatan buka-ulang sesi di restoreAfterBump, rate-limit 10 dtk).
// (3) quickZoomSteps / zoomStepActive \u2014 pil zoom 1\u00d7/2\u00d7 sadar-rentang:
//     sebagian perangkat melaporkan zoom dalam persen (100\u2013400); pil lama
//     membandingkan nilai literal 1/2 sehingga tak pernah terpilih.
import { describe, expect, it } from 'vitest';
import { bumpRestoreStuck, photoBumpTarget, quickZoomSteps, zoomStepActive } from '../src/camera/useCamera';

describe('R85 photoBumpTarget \u2014 jaga rasio pratinjau', () => {
  it('pratinjau 16:9 \u2192 target bump 16:9 (lebar sensor penuh)', () => {
    expect(photoBumpTarget(4096, 3072, 1920, 1080)).toEqual({ w: 4096, h: 2304 });
  });
  it('kemampuan tinggi terbatas \u2192 rasio tetap dijaga (lebar ikut turun)', () => {
    expect(photoBumpTarget(4096, 2160, 1920, 1080)).toEqual({ w: 3840, h: 2160 });
  });
  it('tanpa kenaikan lebar \u2192 null (tidak perlu bump)', () => {
    expect(photoBumpTarget(1920, 1080, 1920, 1080)).toBeNull();
  });
  it('curH tidak diketahui (0 / tak diberikan) \u2192 perilaku lama 4:3', () => {
    expect(photoBumpTarget(4096, 3072, 1920, 0)).toEqual({ w: 4096, h: 3072 });
    expect(photoBumpTarget(null, null, 1920)).toEqual({ w: 4096, h: 3072 });
  });
  it('pratinjau 4:3 \u2192 target 4:3 penuh', () => {
    expect(photoBumpTarget(4096, 3072, 4000, 3000)).toEqual({ w: 4096, h: 3072 });
  });
});

describe('R85 bumpRestoreStuck \u2014 deteksi gagal pulih pasca-bump', () => {
  it('trek masih di resolusi bump \u2192 true (perlu penyelamatan)', () => {
    expect(bumpRestoreStuck(1920, 4096)).toBe(true);
  });
  it('pulih tepat / mirip (toleransi 1,25\u00d7) \u2192 false', () => {
    expect(bumpRestoreStuck(1920, 1920)).toBe(false);
    expect(bumpRestoreStuck(1920, 2304)).toBe(false);
  });
  it('ukuran tidak terbaca \u2192 false (jangan menyelamatkan buta)', () => {
    expect(bumpRestoreStuck(0, 4096)).toBe(false);
    expect(bumpRestoreStuck(1920, 0)).toBe(false);
  });
  it('resolusi lebih KECIL dari sebelumnya \u2192 false (bukan masalah bump)', () => {
    expect(bumpRestoreStuck(1920, 1280)).toBe(false);
  });
});

describe('R85 quickZoomSteps \u2014 pil zoom sadar rentang perangkat', () => {
  it('rentang 1\u20134 \u2192 pil 1\u00d7 dan 2\u00d7', () => {
    expect(quickZoomSteps({ min: 1, max: 4, step: 0.1 })).toEqual([
      { label: '1\u00d7', value: 1 }, { label: '2\u00d7', value: 2 },
    ]);
  });
  it('rentang persen 100\u2013400 \u2192 nilai 100/200 (tetap terbaca 1\u00d7/2\u00d7)', () => {
    expect(quickZoomSteps({ min: 100, max: 400, step: 1 })).toEqual([
      { label: '1\u00d7', value: 100 }, { label: '2\u00d7', value: 200 },
    ]);
  });
  it('maksimum < 2\u00d7 minimum \u2192 hanya pil 1\u00d7', () => {
    expect(quickZoomSteps({ min: 1, max: 1.5, step: 0.1 })).toEqual([{ label: '1\u00d7', value: 1 }]);
  });
  it('rentang null \u2192 tanpa pil', () => {
    expect(quickZoomSteps(null)).toEqual([]);
  });
});

describe('R85 zoomStepActive \u2014 status pil dinormalisasi ke zr.min', () => {
  it('rentang persen: zoom 100 = pil 1\u00d7; zoom 200 = pil 2\u00d7; 150 bukan', () => {
    expect(zoomStepActive(100, { min: 100 }, 100)).toBe(true);
    expect(zoomStepActive(200, { min: 100 }, 200)).toBe(true);
    expect(zoomStepActive(150, { min: 100 }, 200)).toBe(false);
  });
  it('rentang biasa: zoom 1 & 1.05 = pil 1\u00d7; 1.2 bukan', () => {
    expect(zoomStepActive(1, { min: 1 }, 1)).toBe(true);
    expect(zoomStepActive(1.05, { min: 1 }, 1)).toBe(true);
    expect(zoomStepActive(1.2, { min: 1 }, 1)).toBe(false);
  });
  it('tanpa rentang \u2192 bandingkan literal', () => {
    expect(zoomStepActive(1, null, 1)).toBe(true);
    expect(zoomStepActive(2, null, 1)).toBe(false);
  });
});
`);
  log('  tests/r85-procam.test.ts: BARU (16 uji)');
}

// ================ 5. versi ================
{
  const rel = 'src/lib/settings.ts';
  let s = read(rel);
  const bak = backup(rel);
  s = once(s, "export const APP_VERSION = '2.81'; // R84: higien PWA",
`export const APP_VERSION = '2.82'; // R85: ROMBAK UI KAMERA (4 keluhan lapangan): (A) pil zoom 1\u00d7/2\u00d7 pindah ke DALAM pratinjau di atas modepill \u2014 dulu menumpuk di kolom rana & menimpa toggle FOTO/VIDEO; (B) sudut kiri-atas jadi kolom tunggal: prochip 12px \u2192 histchip 52px \u2192 banner project 56/110px \u2192 draf 108/162px, tombol \u24d8 .preinfo turun ke 52px (dulu SEJAJAR prochip \u2192 info project tertutup); (C) panel PRO portrait dirombak: sheet besar \u2192 DOCK IKON 4\u00d74 kompak (.prodock/.pdico) \u2014 ketuk = langsung ganti nilai, EV/ISO/WB/fokus/preset/watermark/kemampuan buka modal kecil (.prosub), pola .landpro; pil zoom sadar-rentang persen (quickZoomSteps/zoomStepActive); (D) BUG "kamera zoom sendiri setelah foto di project autosave & tak bisa balik": photoBumpTarget kini MENJAGA RASIO pratinjau (curH) \u2014 crop pemulihan perangkat tak menggeser bidangan; restoreAfterBump verifikasi lebar trek (bumpRestoreStuck) + penyelamatan buka-ulang sesi rate-limit 10 dtk (setNonce \u2014 persis "buka Galeri lalu balik") + fallback ukuran dari elemen video bila getSettings kosong. BARU tests/r85-procam.test.ts (16 uji). Tanpa perubahan manifest/ikon/SW/scope. R84: higien PWA`,
  'settings-version');
  write(rel, s);
  log('  settings.ts: 2.81 \u2192 2.82 (cadangan: ' + bak + ')');
}
{
  const rel = 'package.json';
  let s = read(rel);
  const bak = backup(rel);
  s = once(s, '"version": "2.81.0",', '"version": "2.82.0",', 'package-version');
  write(rel, s);
  log('  package.json: 2.81.0 \u2192 2.82.0 (cadangan: ' + bak + ')');
}

// ---- verifikasi pasca ----
const st2 = read('src/lib/settings.ts');
if (!st2.includes("APP_VERSION = '2.82'")) fail('verifikasi akhir: versi tidak naik.');
const cs = read('src/screens/CameraScreen.tsx');
if (cs.includes('prosheet')) fail('prosheet masih ada di CameraScreen.');
if (!cs.includes('prodock')) fail('prodock tidak ada.');
if (read('src/camera/useCamera.ts').split('restoreAfterBump(t, before, fb);').length - 1 !== 2) fail('restoreAfterBump(fb) bukan 2 panggilan.');
log('  VERIFIKASI AKHIR OK.');
log('R85 PATCH SELESAI: 4 perbaikan terpasang \u00b7 versi 2.82 \u00b7 16 uji baru.');
R85_PATCH_EOF
node scripts/r85/r85_patch.mjs "$BASIS" || { echo "  PATCHER GAGAL — dasar tidak tersentuh sebagian? lihat log di atas"; exit 1; }
echo

echo "== [4] vitest (POLOS — npx vitest run; lingkup permanen dari config R84) =="
npx vitest run 2>&1 | tee /tmp/r85-test.log
VRC=${PIPESTATUS[0]}
SUM=$(grep -E "^ +Tests +[0-9]+ passed" /tmp/r85-test.log | tail -1)
FSUM=$(grep -E "^ +Test Files +[0-9]+ passed" /tmp/r85-test.log | tail -1)
echo "  $FSUM | $SUM"
if [ "$VRC" -ne 0 ]; then echo "  UJI GAGAL (exit $VRC) — DEPLOY DITOLAK"; exit 1; fi
echo "$SUM" | grep -qE "Tests +[0-9]+ passed \([0-9]+\)" || { echo "  SABUK: ringkasan uji tidak ditemukan — DEPLOY DITOLAK"; exit 1; }
echo "$SUM" | grep -q "failed" && { echo "  SABUK: ada uji gagal — DEPLOY DITOLAK"; exit 1; }
TOTAL=$(echo "$SUM" | grep -oE "Tests +[0-9]+" | grep -oE "[0-9]+" | head -1)
NTOTAL=$(echo "$SUM" | grep -oE "\([0-9]+\)" | tr -d '()')
[ "$TOTAL" = "$NTOTAL" ] || { echo "  SABUK: lulus $TOTAL ≠ total $NTOTAL — DEPLOY DITOLAK"; exit 1; }
[ "$TOTAL" -ge 445 ] || { echo "  SABUK: total uji $TOTAL < 445 (harapan R85: 429 lama + 16 baru) — DEPLOY DITOLAK"; exit 1; }
echo "  UJI LULUS: $FSUM | $SUM"
echo

echo "== [5] build (npm run build) =="
npm run build 2>&1 | tee /tmp/r85-build.log
BRC=${PIPESTATUS[0]}
if [ "$BRC" -ne 0 ] || ! grep -q "built in" /tmp/r85-build.log; then
  echo "  BUILD GAGAL — DEPLOY DITOLAK"; exit 1
fi
echo "  BUILD OK"
echo

echo "== [6] deploy (wrangler deploy) =="
npx wrangler deploy 2>&1 | tee /tmp/r85-deploy.log
DRC=${PIPESTATUS[0]}
if [ "$DRC" -ne 0 ] || ! grep -q "Deployed sekolah-lens-v2" /tmp/r85-deploy.log; then
  echo "  DEPLOY GAGAL"; exit 1
fi
VID=$(grep -oE "Current Version ID: [0-9a-f-]+" /tmp/r85-deploy.log | grep -oE "[0-9a-f-]{36}")
echo "  DEPLOY OK: $VID"
echo

echo "== [7] asap produksi =="
BASE="https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev"
echo "  base: $BASE"
GAGAL=0; CATATAN=0
code=$(curl -s -o /tmp/r85-idx.html -w '%{http_code}' "$BASE/")
[ "$code" = "200" ] && echo "  [OK] GET / (halaman)" || { echo "  [GAGAL] GET / ($code)"; GAGAL=1; }
BUNDLE=$(grep -oE 'assets/main-[A-Za-z0-9_-]+\.js' /tmp/r85-idx.html | head -1)
if [ -n "$BUNDLE" ]; then
  code=$(curl -s -o /tmp/r85-main.js -w '%{http_code}' "$BASE/$BUNDLE")
  IM=$(curl -sI "$BASE/$BUNDLE" | grep -i 'cache-control' | grep -c 'immutable')
  V282=$(grep -c '2\.82' /tmp/r85-main.js)
  if [ "$code" = "200" ] && [ "$IM" -ge 1 ] && [ "$V282" -ge 1 ]; then
    echo "  [OK] GET /$BUNDLE + immutable + penanda 2.82"
  else
    echo "  [GAGAL] bundel ($code, immutable=$IM, 2.82=$V282)"; GAGAL=1
  fi
else
  echo "  [GAGAL] bundel entri tidak ditemukan di halaman"; GAGAL=1
fi
code=$(curl -s -o /tmp/r85-sw.js -w '%{http_code}' "$BASE/sw.js")
SWV=$(grep -oE "v1[0-9]+" /tmp/r85-sw.js | head -1)
{ [ "$code" = "200" ] && [ -n "$SWV" ]; } && echo "  [OK] GET /sw.js ($SWV — tak berubah)" || { echo "  [GAGAL] /sw.js ($code)"; GAGAL=1; }
code=$(curl -s -o /tmp/r85-man.json -w '%{http_code}' "$BASE/api/branding/manifest")
MASK=$(grep -c 'maskable' /tmp/r85-man.json)
{ [ "$code" = "200" ] && [ "$MASK" -ge 1 ]; } && echo "  [OK] GET /api/branding/manifest (dinamis + maskable)" || { echo "  [GAGAL] manifest dinamis ($code)"; GAGAL=1; }
code=$(curl -s -o /tmp/r85-ico.png -w '%{http_code}' "$BASE/api/branding/icon")
{ [ "$code" = "200" ] && [ -s /tmp/r85-ico.png ]; } && echo "  [OK] GET /api/branding/icon (PNG)" || { echo "  [GAGAL] ikon branding ($code)"; GAGAL=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/admin")
[ "$code" = "200" ] && echo "  [OK] GET /admin" || { echo "  [GAGAL] /admin ($code)"; GAGAL=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/api/system/status")
[ "$code" = "200" ] && echo "  [OK] GET /api/system/status" || { echo "  [GAGAL] /api/system/status ($code)"; GAGAL=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/api/live/signal")
[ "$code" = "401" ] && echo "  [OK] GET /api/live/signal 401 (regresi R53)" || { echo "  [CATATAN] /api/live/signal = $code (harapan 401)"; CATATAN=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' -X POST "$BASE/api/uploads/reserve" -H 'Content-Type: application/json' -d '{}')
{ [ "$code" = "401" ] || [ "$code" = "403" ]; } && echo "  [OK] POST /api/uploads/reserve $code (regresi R81)" || { echo "  [CATATAN] /api/uploads/reserve = $code (harapan 401/403)"; CATATAN=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/manifest.webmanifest")
[ "$code" = "404" ] && echo "  [OK] manifest statis tetap hilang (404)" || { echo "  [CATATAN] manifest statis = $code (harapan 404)"; CATATAN=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/assets/main-KHCzvNML.js")
[ "$code" = "404" ] && echo "  [CATATAN] bundel LAMA main-KHCzvNML.js (era R84) kini 404 — wajar: hanya berkas yang berubah isi yang berganti hash" || true
if [ "$GAGAL" = "1" ]; then echo "  ASAP: ADA TITIK GAGAL — periksa manual!"; exit 1; fi
[ "$CATATAN" = "1" ] && echo "  ASAP: $CATATAN catatan (0 = semuanya lolos)"
echo

echo "================ RINGKASAN BLOK-R85 (salin semuanya ke chat) ================"
echo "BASIS      : $BASIS"
echo "PASANG     : useCamera(bump-jaga-rasio+rescue+quickZoom) · CameraScreen(dock PRO ikon+modal, pil zoom pratinjau) · app.css(kolom kiri-atas+prodock) · tests/r85-procam.test.ts BARU(16 uji) · settings 2.81→2.82 · package 2.81.0→2.82.0"
echo "PERBAIKAN  : (A) pil zoom tak lagi menimpa FOTO/VIDEO (B) info project tak lagi tertutup tombol PRO (C) menu PRO = dock ikon + modal klik-klik (D) zoom-nyangkut autosave: bump jaga-rasio + verifikasi + auto-restart sesi"
echo "UJI        : $FSUM | $SUM"
echo "BUILD      : OK"
echo "DEPLOY     : $VID"
echo "BUNDLE     : $BUNDLE (versi 2.82)"
echo "ASAP       : inti OK$( [ "$CATATAN" = "1" ] && echo " · $CATATAN catatan" )"
echo "CATATAN LLM-PCMED: R85 murni UI + logika kamera WEB — TIDAK ada perubahan"
echo "  manifest/ikon/SW/scope. Build APK tidak perlu penyesuaian. Cadangan"
echo "  rollback: scripts/patch-backups/*.r85 (settings/package/useCamera/"
echo "  CameraScreen/app.css). Jalur cadangan lama (R84) tetap berlaku."
echo "LOG        : /tmp/r85-test.log · /tmp/r85-build.log · /tmp/r85-deploy.log"
echo "============================================================================"
