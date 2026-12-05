#!/usr/bin/env bash
# ============================================================================
# BLOK-R89 — "SUNTING VIDEO DI SEMUA PERANGKAT"
# Pemilik & penerbit kode PWA: Z.ai · pola blok R84/R85/R86/R87/R88 (copy-paste)
#
#   PERMINTAAN LAPANGAN (2026-11-18): "kasih fitur edit video seperti rotate
#   atau cropping sebagaimana fitur yang ada pada foto editor ini" —
#   TERNYATA editor video R41 SUDAH ADA lengkap (putar/balik/luruskan/
#   pangkas rasio 1:1/4:3/16:9/cerah-kontras-warna/ukuran/bandingkan/
#   salinan-baru _sunting), tapi menu R57 DISSEMBUNYIKAN TOTAL di perangkat
#   yang gagal probe H.264 WebCodecs format 'avc' — banyak enkoder hardware
#   Android hanya menerima 'annexb' → pengguna tidak pernah melihat fiturnya.
#
#   (1) PROBE DIPERLEBAR: 'avc' LALU 'annexb' + konversi MURNI Annex-B →
#       AVCC (splitAnnexbNalus/annexbSampleToAvcc/buildAvcC/
#       avccFromAnnexbSamples — avcC dirakit dari SPS/PPS in-band keyframe)
#       → jalur cepat WebCodecs terbuka di lebih banyak perangkat.
#   (2) MESIN REALTIME BARU: encodeVideoEditRealtime — MediaRecorder +
#       canvas.captureStream(30), suara via MediaElementSource →
#       MediaStreamDestination (tak terdengar keras), mime dinegosiasi
#       MP4 → WebM (jujur dilabeli), proses ± selama durasi video,
#       DIBATALKAN via AbortSignal — editor jalan di perangkat TANPA
#       WebCodecs sekalipun.
#   (3) MENU SELALU TAMPIL bila ada salah satu mesin (penyembunyian total
#       R57 dicabut); konversi WebM→MP4 digerbangkan recorderMp4Supported;
#       tombol BATAL saat menyandi (kedua mesin); saveEditedVideo sadar-mime
#       (ekstensi .webm + PhotoRec.mime utk badge R58).
#
# Versi 2.85 → 2.86 · BARU tests/r89-videoedit.test.ts (25 uji, total 512)
# TANPA perubahan manifest/ikon/SW/scope.
# ============================================================================
set -u
BASIS="/opt/fcam-rebuilt"
echo "BLOK-R89 · basis: $BASIS · patcher: scripts/r89/r89_patch.mjs"
echo "== R89 PATCHER: sunting video di semua perangkat (probe annexb + mesin realtime) == $(date -u +%Y-%m-%dT%H:%M:%S).000Z =="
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
if grep -q "APP_VERSION = '2.86'" "$ST" 2>/dev/null; then
  echo "  settings.ts: R89 dikenali -> SUDAH DIPASANG (blok tidak mengubah apa pun)"
  echo "  (bila maksudnya menjalankan ulang uji/deploy: npx vitest run && npx wrangler deploy)"
  exit 0
elif grep -q "APP_VERSION = '2.85'" "$ST" 2>/dev/null; then
  echo "  settings.ts: R88 (2.85) dikenali -> PASANG"
else
  echo "  settings.ts: versi tidak dikenal -> STOP (dasar bukan R88 bersih)"; exit 1
fi
if grep -q '"version": "2.85.0"' package.json; then echo "  package.json: 2.85.0 dikenali -> PASANG"
elif grep -q '"version": "2.86.0"' package.json; then echo "  package.json: sudah 2.86.0 -> STOP (setengah terpasang? pulihkan dari scripts/patch-backups/ *.r89)"; exit 1
else echo "  package.json: versi tidak dikenal -> STOP"; exit 1; fi
if grep -q 'wysiwygCropRect' src/camera/useCamera.ts && [ -f src/camera/wysiwyg.ts ]; then
  echo "  useCamera.ts + wysiwyg.ts: R88 utuh -> AMAN dipatch"
else
  echo "  penanda R88 tidak utuh -> STOP (dasar bukan R88)"; exit 1
fi
if grep -q 'export function h264EncodeSupported' src/lib/videoeditor.ts && grep -q "avc: { format: 'avc' }" src/lib/videoeditor.ts; then
  echo "  videoeditor.ts: basis R41/R57 dikenali -> AMAN dipatch"
else
  echo "  videoeditor.ts: penanda pra-R89 tidak ada -> STOP"; exit 1
fi
if grep -q 'veH264' src/screens/GalleryScreen.tsx; then
  echo "  GalleryScreen.tsx: gerbang R57 dikenali -> AMAN dipatch"
else
  echo "  GalleryScreen.tsx: penanda veH264 tidak ada -> STOP (sudah terpatch?)"; exit 1
fi
if [ -f tests/r88-wysiwyg-match.test.ts ]; then
  echo "  tests/r88-wysiwyg-match.test.ts ada -> AMAN"
else
  echo "  tests/r88-wysiwyg-match.test.ts tidak ada -> STOP (dasar bukan R88)"; exit 1
fi
if [ -f tests/r89-videoedit.test.ts ]; then
  echo "  tests/r89-videoedit.test.ts SUDAH ADA -> STOP (bukan dasar bersih; hapus/manual pulihkan dulu)"
  exit 1
fi
if grep -q 'encodeVideoEditRealtime' src/lib/videoeditor.ts 2>/dev/null; then
  echo "  penanda R89 sudah ada di videoeditor.ts -> STOP (setengah terpasang)"; exit 1
fi
echo

echo "== [3] pasang =="
mkdir -p scripts/r89
cat > scripts/r89/r89_patch.mjs <<'R89_PATCH_EOF'
#!/usr/bin/env node
// R89 PATCHER — "SUNTING VIDEO DI SEMUA PERANGKAT".
// Pemilik kode: Z.ai. Jalur: blok r89-blok.sh menulis berkas ini lalu
// menjalankannya. Idempoten-guard: berhenti rapi bila R89 sudah terpasang.
//
//  PERMINTAAN (2026-11-18): "kasih fitur edit video seperti rotate atau
//  cropping sebagaimana fitur yang ada pada foto editor ini" — padahal
//  editor video R41 SUDAH ADA (putar/balik/luruskan/pangkas rasio/warna/
//  ukuran/bandingkan/salinan-baru). AKAR: gerbang R57 menyembunyikan menu
//  TOTAL di perangkat yang gagal probe H.264 WebCodecs format 'avc' —
//  banyak enkoder hardware Android HANYA menerima 'annexb' → pengguna
//  tidak pernah melihat fiturnya ("masak kamu nggak bisa sih").
//
//  (1) PROBE DIPERLEBAR: 'avc' LALU 'annexb' (checkEncoderSupport &
//      h264EncodeSupported) + KONVERSI MURNI Annex-B → AVCC
//      (splitAnnexbNalus / annexbSampleToAvcc / buildAvcC /
//      avccFromAnnexbSamples — avcC dirakit dari SPS/PPS in-band keyframe)
//      → jalur cepat WebCodecs terbuka di lebih banyak perangkat.
//  (2) MESIN REALTIME BARU: encodeVideoEditRealtime — MediaRecorder +
//      canvas.captureStream(30), suara via MediaElementSource →
//      MediaStreamDestination (tidak terdengar keras), mime dinegosiasi
//      MP4 → WebM (jujur dilabeli), proses ± selama durasi video,
//      DIBATALKAN via AbortSignal. Editor kini jalan di perangkat TANPA
//      WebCodecs sekalipun.
//  (3) MENU SELALU TAMPIL bila ada salah satu mesin (R57 penyembunyian
//      total dicabut); konversi WebM→MP4 digerbangkan recorderMp4Supported;
//      tombol BATAL saat menyandi (kedua mesin); saveEditedVideo sadar-mime
//      (ekstensi .webm + PhotoRec.mime untuk badge R58).
//  BARU: tests/r89-videoedit.test.ts (25 uji murni). Versi 2.85 → 2.86.
//  TANPA perubahan manifest/ikon/SW/scope (notif LLM-PCMED ringan).
import fs from 'node:fs';
import path from 'node:path';

const BASIS = process.argv[2] || '/opt/fcam-rebuilt';
const log = (m) => console.log(m);
const fail = (m) => { console.error('GAGAL: ' + m); process.exit(1); };

function read(rel) { return fs.readFileSync(path.join(BASIS, rel), 'utf8'); }
function write(rel, s) { fs.writeFileSync(path.join(BASIS, rel), s); }
function backup(rel) {
  const dst = path.join(BASIS, 'scripts/patch-backups', rel + '.r89');
  fs.mkdirSync(path.dirname(dst), { recursive: true });
  fs.copyFileSync(path.join(BASIS, rel), dst);
  return path.relative(BASIS, dst);
}
function once(src, oldStr, newStr, label) {
  const n = src.split(oldStr).length - 1;
  if (n !== 1) fail('penanda [' + label + '] ' + (n === 0 ? 'tidak ditemukan' : 'ambigu ' + n + 'x'));
  return src.replace(oldStr, newStr);
}
function writeNew(rel, content) {
  const p = path.join(BASIS, rel);
  if (fs.existsSync(p)) {
    const cur = fs.readFileSync(p, 'utf8');
    if (cur === content) { log('  ' + rel + ': sudah identik — lewati'); return; }
    fail(rel + ' sudah ada tapi BEDA isi — dasar tidak bersih (lihat scripts/patch-backups/ *.r89)');
  }
  fs.mkdirSync(path.dirname(p), { recursive: true });
  fs.writeFileSync(p, content);
  log('  ' + rel + ': BARU (' + content.length + ' bita)');
}

// ---- GUARD: tri-state ----
const st = read('src/lib/settings.ts');
const pj = read('package.json');
if (st.includes("APP_VERSION = '2.86'")) { log('  settings.ts: R89 SUDAH terpasang — tidak ada yang dilakukan.'); process.exit(0); }
if (!st.includes("APP_VERSION = '2.85'")) fail('settings.ts bukan 2.85 (pra-R89) — dasar tidak dikenal.');
if (!pj.includes('"version": "2.85.0"')) fail('package.json bukan 2.85.0 — dasar tidak dikenal.');
for (const [rel, marker] of [
  ['src/lib/videoeditor.ts', 'export function h264EncodeSupported'],
  ['src/lib/videoeditor.ts', "avc: { format: 'avc' }"],
  ['src/components/VideoEditor.tsx', 'checkEncoderSupport(m.w, m.h'],
  ['src/screens/GalleryScreen.tsx', 'veH264'],
  ['src/camera/wysiwyg.ts', 'wysiwyg'],
  ['tests/r88-wysiwyg-match.test.ts', 'describe'],
]) { if (!read(rel).includes(marker)) fail('penanda pra-R89 tidak ada di ' + rel + ' (' + marker + ')'); }
for (const [rel, marker] of [
  ['src/lib/videoeditor.ts', 'encodeVideoEditRealtime'],
  ['src/components/VideoEditor.tsx', 'encodeVideoEditRealtime'],
  ['tests/r89-videoedit.test.ts', 'describe'],
]) { if (fs.existsSync(path.join(BASIS, rel)) && read(rel).includes(marker)) fail('penanda R89 sudah ada di ' + rel + ' — dasar tidak bersih'); }
log('  GUARD OK: dasar R88 (2.85) dikenali.');

// ================ 1. src/lib/videoeditor.ts ================
{
  const rel = 'src/lib/videoeditor.ts';
  let s = read(rel);
  const bak = backup(rel);

  // (1a) header: catatan R89 setelah blok R41
  s = once(s,
'// KEPUTUSAN TERKUNCI #4 (R34): jalur cepat WebCodecs — Chrome/Edge Android\n// modern saja; perangkat lama DITOLAK dengan pesan jelas (user menerima\n// risiko). Fitur Potong video (R19) tetap ada di semua peramban.',
'// KEPUTUSAN TERKUNCI #4 (R34): jalur cepat WebCodecs — Chrome/Edge Android\n// modern saja; perangkat lama DITOLAK dengan pesan jelas (user menerima\n// risiko). Fitur Potong video (R19) tetap ada di semua peramban.\n//\n// R89: SUNTING VIDEO DI SEMUA PERANGKAT — lapangan: pengguna tak pernah\n// melihat editor ini (gerbang R57 menyembunyikan menu total bila probe\n// H.264 format \'avc\' gagal; banyak enkoder hardware Android hanya menerima\n// \'annexb\'). Tiga lapis: (1) probe \'avc\' LALU \'annexb\' + konversi murni\n// Annex-B → AVCC (avcC dibangun dari SPS/PPS in-band); (2) MESIN REALTIME\n// BARU encodeVideoEditRealtime — canvas.captureStream + audio\n// MediaElementSource → MediaRecorder (mime mp4 → webm dinegosiasi), proses\n// ± selama durasi video, bisa dibatalkan (AbortSignal) — jalan di perangkat\n// TANPA WebCodecs sekalipun; (3) menu editor tampil bila ada salah satu\n// mesin (penyembunyian total R57 dicabut).',
'header R89');

  // (1b) AVC_FORMATS setelah AVC_CANDIDATES
  s = once(s,
"export const AVC_CANDIDATES = ['avc1.42E01E', 'avc1.4D401E', 'avc1.64001E'];",
"export const AVC_CANDIDATES = ['avc1.42E01E', 'avc1.4D401E', 'avc1.64001E'];\n/** R89: format bitstream AVC yang dicoba berurutan — 'avc' (AVCC,\n *  description = kotak avcC) dulu lalu 'annexb' (start-code; banyak enkoder\n *  hardware Android HANYA menerima annexb — akar menu editor tersembunyi\n *  di lapangan). Sampel annexb dikonversi murni ke AVCC sebelum mux. */\nexport const AVC_FORMATS: readonly ('avc' | 'annexb')[] = ['avc', 'annexb'];",
'AVC_FORMATS');

  // (1c) helper konversi Annex-B → AVCC setelah evenDim
  s = once(s,
"/** H.264 (yuv420) wajib sisi genap — minimal 2 px. */\nexport function evenDim(n: number): number {\n  const w = Math.round(n);\n  return w < 2 ? 2 : w % 2 === 0 ? w : w - 1;\n}",
"/** H.264 (yuv420) wajib sisi genap — minimal 2 px. */\nexport function evenDim(n: number): number {\n  const w = Math.round(n);\n  return w < 2 ? 2 : w % 2 === 0 ? w : w - 1;\n}\n\n// ---- R89: konversi Annex-B → AVCC (murni — diuji tests/r89-videoedit.test.ts) ----\n\n/** Pecah sampel Annex-B menjadi daftar NALU (start-code dibuang; nol ekstra\n *  tepat sebelum 00 00 01 diserap sebagai bagian kode start 4-byte — pola\n *  parser umum; byte nol di ujung NALU adalah trailing-zero yang diabaikan\n *  dekoder H.264, jadi serapan ini aman). Murni. */\nexport function splitAnnexbNalus(buf: Uint8Array): Uint8Array[] {\n  const at: number[] = [];\n  for (let i = 0; i + 2 < buf.length; i++) {\n    if (buf[i] === 0 && buf[i + 1] === 0 && buf[i + 2] === 1) { at.push(i); i += 2; }\n  }\n  const out: Uint8Array[] = [];\n  for (let k = 0; k < at.length; k++) {\n    let cs = at[k]; // awal start-code (bisa jadi byte ke-4 dari kode 4-byte)\n    if (cs > 0 && buf[cs - 1] === 0) cs--;\n    const data = at[k] + 3; // byte pertama NALU (setelah 00 00 01)\n    let end = k + 1 < at.length ? at[k + 1] : buf.length;\n    if (k + 1 < at.length && end > 0 && buf[end - 1] === 0) end--; // nol depan kode berikut = bagian kode itu\n    if (end > data) out.push(buf.subarray(data, end));\n  }\n  return out;\n}\n\nfunction nalusToAvcc(nalus: Uint8Array[]): Uint8Array {\n  let len = 0;\n  for (const n of nalus) len += 4 + n.length;\n  const out = new Uint8Array(len);\n  let p = 0;\n  for (const n of nalus) {\n    out[p++] = (n.length >>> 24) & 255;\n    out[p++] = (n.length >>> 16) & 255;\n    out[p++] = (n.length >>> 8) & 255;\n    out[p++] = n.length & 255;\n    out.set(n, p);\n    p += n.length;\n  }\n  return out;\n}\n\n/** R89: satu sampel Annex-B → sampel AVCC (tiap NALU diberi prefiks panjang\n *  4-byte — cocok dgn lengthSizeMinusOne=3 di avcC). Murni. */\nexport function annexbSampleToAvcc(buf: Uint8Array): Uint8Array {\n  return nalusToAvcc(splitAnnexbNalus(buf));\n}\n\n/** R89: rakit kotak avcC v1 (satu SPS + satu PPS). Murni. */\nexport function buildAvcC(sps: Uint8Array, pps: Uint8Array): Uint8Array {\n  if (sps.length < 4) throw new Error('buildAvcC: SPS terlalu pendek.');\n  if (pps.length < 1) throw new Error('buildAvcC: PPS kosong.');\n  const out = new Uint8Array(11 + sps.length + pps.length);\n  let p = 0;\n  out[p++] = 1; // configurationVersion\n  out[p++] = sps[1]; out[p++] = sps[2]; out[p++] = sps[3]; // profile / compat / level\n  out[p++] = 0xff; // 0xFC | lengthSizeMinusOne = 3 (prefiks panjang 4 byte)\n  out[p++] = 0xe1; // 0xE0 | jumlah SPS = 1\n  out[p++] = (sps.length >>> 8) & 255; out[p++] = sps.length & 255;\n  out.set(sps, p); p += sps.length;\n  out[p++] = 1; // jumlah PPS\n  out[p++] = (pps.length >>> 8) & 255; out[p++] = pps.length & 255;\n  out.set(pps, p);\n  return out;\n}\n\n/** R89: konversi batch sampel annexb → { avcC, sampel avcc }. SPS (tipe 7) &\n *  PPS (tipe 8) dicari di seluruh keyframe (enkoder annexb mengulangnya\n *  in-band). null bila tak pernah muncul — encoder tak sehat, ditolak jujur.\n *  Murni. */\nexport function avccFromAnnexbSamples(samples: readonly Uint8Array[]): { avcC: Uint8Array; samples: Uint8Array[] } | null {\n  let sps: Uint8Array | null = null;\n  let pps: Uint8Array | null = null;\n  const out: Uint8Array[] = [];\n  for (const sm of samples) {\n    const nalus = splitAnnexbNalus(sm);\n    for (const nu of nalus) {\n      const t = nu.length ? nu[0] & 31 : 0;\n      if (t === 7 && !sps && nu.length >= 4) sps = nu;\n      else if (t === 8 && !pps && nu.length >= 1) pps = nu;\n    }\n    out.push(nalus.length ? nalusToAvcc(nalus) : new Uint8Array(0));\n  }\n  if (!sps || !pps) return null;\n  return { avcC: buildAvcC(sps, pps), samples: out };\n}",
'annexb helpers');

  // (1d) h264EncodeSupported: probe diperlebar + catatan R89
  s = once(s,
" *  menyandikan video penuh. */\nlet h264Cache: Promise<boolean> | null = null;\nexport function h264EncodeSupported(): Promise<boolean> {\n  if (!videoEditorSupported()) return Promise.resolve(false);\n  if (!h264Cache) {\n    h264Cache = (async () => {\n      for (const codec of AVC_CANDIDATES) {\n        try {\n          const cfg: VideoEncoderConfig = { codec, width: 640, height: 360, bitrate: 800_000, framerate: 30, avc: { format: 'avc' } };\n          const s = await VideoEncoder.isConfigSupported(cfg);\n          if (s.supported) return true;\n        } catch { /* coba kandidat berikutnya */ }\n      }\n      return false;\n    })().catch(() => false);\n  }\n  return h264Cache;\n}",
" *  menyandikan video penuh.\n *  R89: 'annexb' ikut dicoba — banyak enkoder hardware Android HANYA\n *  menerima annexb (akar menu editor tak pernah muncul di lapangan). */\nlet h264Cache: Promise<boolean> | null = null;\nexport function h264EncodeSupported(): Promise<boolean> {\n  if (!videoEditorSupported()) return Promise.resolve(false);\n  if (!h264Cache) {\n    h264Cache = (async () => {\n      for (const codec of AVC_CANDIDATES) {\n        for (const format of AVC_FORMATS) {\n          try {\n            const cfg: VideoEncoderConfig = { codec, width: 640, height: 360, bitrate: 800_000, framerate: 30, avc: { format } };\n            const s = await VideoEncoder.isConfigSupported(cfg);\n            if (s.supported) return true;\n          } catch { /* coba kombinasi berikutnya */ }\n        }\n      }\n      return false;\n    })().catch(() => false);\n  }\n  return h264Cache;\n}\n\n// ---- R89: mesin REALTIME MediaRecorder — editor video tanpa WebCodecs ----\n\n/** Kandidat mime perekam — MP4 didahulukan (bisa diputar di iPhone/iPad);\n *  bila perangkat tak sanggup, WebM (VP9 lalu VP8) — tetap jujur\n *  dilabeli (badge R58). Murni. */\nexport const REC_MIME_CANDIDATES: readonly string[] = [\n  'video/mp4;codecs=\"avc1.42E01E,mp4a.40.2\"',\n  'video/mp4;codecs=avc1.42E01E,mp4a.40.2',\n  'video/mp4',\n  'video/webm;codecs=vp9,opus',\n  'video/webm;codecs=vp8,opus',\n  'video/webm',\n];\n\n/** Pilih mime perekam pertama yang didukung. Murni — pemeriksa\n *  disuntikkan supaya bisa diuji. */\nexport function pickRecorderMime(isSupported: (m: string) => boolean): string | null {\n  for (const m of REC_MIME_CANDIDATES) {\n    try { if (isSupported(m)) return m; } catch { /* kandidat berikut */ }\n  }\n  return null;\n}\n\n/** Apakah perangkat ini bisa membuat MP4 lewat MediaRecorder (gerbang\n *  tombol Konversi WebM→MP4 di perangkat tanpa WebCodecs). */\nexport function recorderMp4Supported(): boolean {\n  try {\n    if (typeof MediaRecorder === 'undefined') return false;\n    return REC_MIME_CANDIDATES.some((m) => m.startsWith('video/mp4') && MediaRecorder.isTypeSupported(m));\n  } catch { return false; }\n}\n\n/** Normalisasi mime hasil → wadah bersih (dibaca lencana format R58). Murni. */\nexport function containerMime(mime: string): 'video/mp4' | 'video/webm' {\n  return /webm/i.test(mime || '') ? 'video/webm' : 'video/mp4';\n}\n\n/** Ekstensi berkas hasil dari mime wadah. Murni. */\nexport function containerExt(mime: string): 'mp4' | 'webm' {\n  return containerMime(mime) === 'video/webm' ? 'webm' : 'mp4';\n}\n\n/** Gerbang sinkron mesin realtime: MediaRecorder + canvas.captureStream +\n *  minimal satu mime hidup. Jalan di Chrome/Edge/WebView modern — termasuk\n *  perangkat TANPA WebCodecs. */\nexport function realtimeEngineSupported(): boolean {\n  try {\n    if (typeof window === 'undefined' || typeof MediaRecorder === 'undefined' || typeof HTMLCanvasElement === 'undefined') return false;\n    if (typeof HTMLCanvasElement.prototype.captureStream !== 'function') return false;\n    return pickRecorderMime((m) => MediaRecorder.isTypeSupported(m)) != null;\n  } catch { return false; }\n}",
'h264 probe + realtime helpers');

  // (1e) checkEncoderSupport: dua format + pesan jujur
  s = once(s,
"export interface EncoderSupport { ok: boolean; codec: string; error: string }\n\n/** Cek codec H.264 yang didukung encoder ini (async, gerbang di dalam modal). */\nexport async function checkEncoderSupport(w: number, h: number, bitrate: number): Promise<EncoderSupport> {\n  if (!videoEditorSupported()) return { ok: false, codec: '', error: 'Perangkat ini belum mendukung WebCodecs — editor video tidak tersedia.' };\n  for (const codec of AVC_CANDIDATES) {\n    try {\n      const cfg: VideoEncoderConfig = { codec, width: evenDim(w), height: evenDim(h), bitrate, framerate: OUT_FPS, avc: { format: 'avc' } };\n      const s = await VideoEncoder.isConfigSupported(cfg);\n      if (s.supported) return { ok: true, codec, error: '' };\n    } catch { /* kandidat berikut */ }\n  }\n  return { ok: false, codec: '', error: 'Perangkat ini tidak bisa menyandikan video H.264 (WebCodecs) — editor video tidak tersedia. Gunakan fitur Potong video, atau sunting di perangkat lain.' };\n}",
"export interface EncoderSupport { ok: boolean; codec: string; avcFormat: 'avc' | 'annexb'; error: string }\n\n/** Cek codec H.264 yang didukung encoder ini (async, gerbang di dalam modal).\n *  R89: dua format bitstream dicoba — 'avc' (AVCC + description avcC) lalu\n *  'annexb' (start-code; dikonversi murni ke AVCC saat mux — banyak enkoder\n *  hardware Android HANYA menerima annexb). */\nexport async function checkEncoderSupport(w: number, h: number, bitrate: number): Promise<EncoderSupport> {\n  if (!videoEditorSupported()) return { ok: false, codec: '', avcFormat: 'avc', error: 'Perangkat ini belum mendukung WebCodecs — mesin realtime akan dipakai bila tersedia.' };\n  for (const codec of AVC_CANDIDATES) {\n    for (const format of AVC_FORMATS) {\n      try {\n        const cfg: VideoEncoderConfig = { codec, width: evenDim(w), height: evenDim(h), bitrate, framerate: OUT_FPS, avc: { format } };\n        const s = await VideoEncoder.isConfigSupported(cfg);\n        if (s.supported) return { ok: true, codec, avcFormat: format, error: '' };\n      } catch { /* kombinasi berikut */ }\n    }\n  }\n  return { ok: false, codec: '', avcFormat: 'avc', error: 'Perangkat ini tidak bisa menyandikan video H.264 (WebCodecs) — mesin realtime akan dipakai bila tersedia.' };\n}",
'checkEncoderSupport');

  // (1f) EditResult + tanda tangan encodeVideoEdit + abort di loop suara
  s = once(s,
"export interface EditResult { blob: Blob; w: number; h: number; audioKept: boolean; frames: number; codec: string }",
"export interface EditResult { blob: Blob; w: number; h: number; audioKept: boolean; frames: number; codec: string; mime: string; engine: 'webcodecs' | 'realtime' }",
'EditResult');
  s = once(s,
"export async function encodeVideoEdit(file: Blob, plan: EditPlan, onProgress?: (pct: number, stage: string) => void): Promise<EditResult> {",
"export async function encodeVideoEdit(file: Blob, plan: EditPlan, onProgress?: (pct: number, stage: string) => void, signal?: AbortSignal): Promise<EditResult> {",
'sig encodeVideoEdit');
  s = once(s,
"        for (let off = 0; off < buf.length && !aerr; off += STEP) {\n          const n = Math.min(STEP, buf.length - off);",
"        for (let off = 0; off < buf.length && !aerr; off += STEP) {\n          if (signal?.aborted) throw new Error('Dibatalkan.');\n          const n = Math.min(STEP, buf.length - off);",
'abort audio loop');

  // (1g) configure pakai format hasil probe
  s = once(s,
"    enc.configure({ codec: sup.codec, width: g.w, height: g.h, bitrate: vs.bps, framerate: OUT_FPS, avc: { format: 'avc' } } as VideoEncoderConfig);",
"    enc.configure({ codec: sup.codec, width: g.w, height: g.h, bitrate: vs.bps, framerate: OUT_FPS, avc: { format: sup.avcFormat } } as VideoEncoderConfig);",
'configure format');

  // (1h) abort di loop frame
  s = once(s,
"    for (let k = 0; k < N; k++) {\n      if (encErr) break;\n      video.currentTime = Math.min(k / OUT_FPS, Math.max(0, meta.duration - 0.001));",
"    for (let k = 0; k < N; k++) {\n      if (signal?.aborted) { try { enc.close(); } catch { /* sudah tertutup */ } throw new Error('Dibatalkan.'); }\n      if (encErr) break;\n      video.currentTime = Math.min(k / OUT_FPS, Math.max(0, meta.duration - 0.001));",
'abort frame loop');

  // (1i) konversi annexb→avcc pasca-flush + mux pakai hasil konversi
  s = once(s,
"    await enc.flush();\n    enc.close();\n    if (!vsamples.length || !avcC) throw new Error('Hasil penyandian kosong.');\n\n    onProgress?.(96, 'menulis berkas');\n    const blob = muxToBlob(muxMp4({ width: g.w, height: g.h, fps: OUT_FPS, video: vsamples, avcC, audio }));",
"    await enc.flush();\n    enc.close();\n    if (!vsamples.length) throw new Error('Hasil penyandian kosong.');\n    let muxSamples: MuxVideoSample[] = vsamples;\n    if (sup.avcFormat === 'annexb') {\n      // R89: sampel annexb dikonversi murni ke AVCC (avcC dari SPS/PPS in-band)\n      const conv = avccFromAnnexbSamples(vsamples.map((x) => x.data));\n      if (!conv) throw new Error('Penyandi annexb tidak mengirim SPS/PPS — MP4 tidak bisa dirakit.');\n      muxSamples = conv.samples.map((data, i) => ({ data, key: vsamples[i].key }));\n      avcC = conv.avcC;\n    }\n    if (!avcC) throw new Error('Hasil penyandian kosong.');\n\n    onProgress?.(96, 'menulis berkas');\n    const blob = muxToBlob(muxMp4({ width: g.w, height: g.h, fps: OUT_FPS, video: muxSamples, avcC, audio }));",
'annexb mux');
  s = once(s,
"    return { blob, w: g.w, h: g.h, audioKept, frames: N, codec: sup.codec };",
"    return { blob, w: g.w, h: g.h, audioKept, frames: N, codec: sup.codec, mime: 'video/mp4', engine: 'webcodecs' };",
'return webcodecs');

  // (1j) editorVideoFilename: ekstensi sadar-wadah
  s = once(s,
"export function editorVideoFilename(srcFilename: string, taken: Iterable<string>, fallbackBase: string, suffix = '_sunting'): string {",
"export function editorVideoFilename(srcFilename: string, taken: Iterable<string>, fallbackBase: string, suffix = '_sunting', ext: 'mp4' | 'webm' = 'mp4'): string {",
'sig filename');
  s = once(s,
"    const f = `${base}${suffix}${n > 1 ? n : ''}.mp4`;",
"    const f = `${base}${suffix}${n > 1 ? n : ''}.${ext}`;",
'f ext');
  s = once(s,
"  return `${base}${suffix}_${Date.now()}.mp4`;",
"  return `${base}${suffix}_${Date.now()}.${ext}`;",
'fallback ext');

  // (1k) convertVideoToMp4: fallback mesin realtime
  s = once(s,
"export async function convertVideoToMp4(file: Blob, onProgress?: (pct: number, stage: string) => void): Promise<EditResult> {\n  onProgress?.(0, 'membaca video');\n  const meta = await loadVideoMeta(file);\n  return encodeVideoEdit(file, initialPlan(meta.w, meta.h), onProgress);\n}",
"export async function convertVideoToMp4(file: Blob, onProgress?: (pct: number, stage: string) => void): Promise<EditResult> {\n  onProgress?.(0, 'membaca video');\n  const meta = await loadVideoMeta(file);\n  if (await h264EncodeSupported()) return encodeVideoEdit(file, initialPlan(meta.w, meta.h), onProgress);\n  if (realtimeEngineSupported() && recorderMp4Supported()) {\n    // R89: tetap MP4 lewat mesin realtime (proses ± selama durasi video)\n    return encodeVideoEditRealtime(file, initialPlan(meta.w, meta.h), { onProgress });\n  }\n  throw new Error('Perangkat ini tidak bisa membuat MP4 — konversi tersedia di Chrome/Edge Android modern (atau perangkat dengan WebCodecs).');\n}",
'convert fallback');

  // (1l) saveEditedVideo: sadar-mime
  s = once(s,
"export async function saveEditedVideo(src: PhotoRec, out: Blob, suffix = '_sunting'): Promise<PhotoRec> {",
"export async function saveEditedVideo(src: PhotoRec, out: Blob, suffix = '_sunting', mime?: string): Promise<PhotoRec> {",
'sig save');
  s = once(s,
"  const filename = editorVideoFilename(src.filename, taken, fallback, suffix);",
"  const outMime = containerMime(mime || out.type || 'video/mp4');\n  const filename = editorVideoFilename(src.filename, taken, fallback, suffix, containerExt(outMime));",
'filename ext');
  s = once(s,
"    mime: 'video/mp4', size: out.size, filename,",
"    mime: outMime, size: out.size, filename,",
'rec mime');

  write(rel, s);
  log('  ' + rel + ': 19 suntingan (probe annexb + konversi AVCC + mime sadar-wadah) — cadangan ' + bak);
}

// ================ 2. src/lib/videoeditor.ts — encodeVideoEditRealtime (sisipan besar) ================
{
  const rel = 'src/lib/videoeditor.ts';
  let s = read(rel);
  const REALTIME = `

/** R89: sanding suntingan lewat MESIN REALTIME (MediaRecorder) — untuk
 *  perangkat TANPA WebCodecs/H.264. Video diputar 1\u00d7 sementara tiap frame
 *  digambar ke kanvas dengan komposisi IDENTIK encodeVideoEdit (dan
 *  pratinjau editor), lalu direkam bersama suaranya (MediaElementSource \u2192
 *  MediaStreamDestination \u2014 graph TIDAK disambung ke speaker, jadi tak
 *  terdengar keras). JUJUR:
 *  - proses berjalan \u00b1 selama durasi video (30 dtk \u2248 30 dtk) \u2014 layar
 *    harus tetap menyala & tab tetap terbuka;
 *  - hasil MP4 bila perangkat sanggup (Chrome/WebView modern), WebM bila
 *    tidak \u2014 dilabeli jujur (badge R58);
 *  - signal.abort() membatalkan: perekaman dihentikan & hasil dibuang. */
export async function encodeVideoEditRealtime(file: Blob, plan: EditPlan, opts: { onProgress?: (pct: number, stage: string) => void; signal?: AbortSignal } = {}): Promise<EditResult> {
  const { onProgress, signal } = opts;
  onProgress?.(0, 'membaca video');
  const vs = videoSpec();
  const meta = await loadVideoMeta(file);
  const check = planVideoEdit(meta.duration, vs);
  if (!check.ok) throw new Error(check.error);
  const g = editGeometry(meta.w, meta.h, plan, vs.maxDim);
  const mime = pickRecorderMime((m) => MediaRecorder.isTypeSupported(m));
  if (!mime) throw new Error('Peramban ini tidak bisa merekam video (MediaRecorder) \u2014 sunting tidak tersedia.');

  const url = URL.createObjectURL(file);
  let video: HTMLVideoElement | null = null;
  let ac: AudioContext | null = null;
  const tracks: MediaStreamTrack[] = [];
  try {
    video = document.createElement('video');
    video.playsInline = true; video.preload = 'auto'; video.src = url;
    await new Promise<void>((res, rej) => {
      const to = setTimeout(() => rej(new Error('Video terlalu lama dibaca')), 30_000);
      video!.onloadeddata = () => { clearTimeout(to); res(); };
      video!.onerror = () => { clearTimeout(to); rej(new Error('Video tidak dapat dibaca browser ini')); };
    });
    if (video.currentTime > 0.05) { // seek ke awal hanya bila perlu (hemat waktu)
      video.currentTime = 0;
      await waitEvent(video, 'seeked', 2500);
    }

    const canvas = document.createElement('canvas');
    canvas.width = g.w; canvas.height = g.h;
    const ctx = canvas.getContext('2d', { alpha: false })!;
    const stream = canvas.captureStream(OUT_FPS);
    tracks.push(...stream.getTracks());

    // suara: graph AudioContext TANPA sambungan ke speaker (tak terdengar)
    let audioKept = false;
    try {
      ac = new AudioContext();
      const src = ac.createMediaElementSource(video);
      const dest = ac.createMediaStreamDestination();
      src.connect(dest);
      const at0 = dest.stream.getAudioTracks()[0];
      if (at0) { tracks.push(at0); stream.addTrack(at0); }
      await ac.resume();
      audioKept = !!at0;
    } catch { video.muted = true; audioKept = false; }

    const rec = new MediaRecorder(stream, { mimeType: mime, videoBitsPerSecond: vs.bps, audioBitsPerSecond: VIDEO_AUDIO_BPS });
    const chunks: Blob[] = [];
    rec.ondataavailable = (e) => { if (e.data && e.data.size) chunks.push(e.data); };
    const stopped = new Promise<void>((res, rej) => { rec.onstop = () => res(); rec.onerror = () => rej(new Error('Perekaman gagal \u2014 coba lagi.')); });
    stopped.catch(() => undefined); // cegah unhandled-rejection di jalur batal (await tetap melempar)

    // komposisi IDENTIK encodeVideoEdit: T(-pangkas)\u00b7S(k)\u00b7T(pusat)\u00b7R(lurus)\u00b7R(90)\u00b7S(balik)
    const draw = () => {
      ctx.setTransform(1, 0, 0, 1, 0, 0);
      ctx.fillStyle = '#000';
      ctx.fillRect(0, 0, g.w, g.h);
      const kOut = g.w / g.crop.w;
      ctx.setTransform(kOut, 0, 0, kOut, -g.crop.x * kOut, -g.crop.y * kOut);
      ctx.translate(g.s.w / 2, g.s.h / 2);
      if (plan.angleDeg) ctx.rotate(rad(plan.angleDeg));
      if (plan.quarterTurns) ctx.rotate(rad(plan.quarterTurns * 90));
      ctx.scale(plan.flipH ? -1 : 1, plan.flipV ? -1 : 1);
      ctx.filter = enhanceFilter(plan.enhance);
      ctx.drawImage(video!, -meta.w / 2, -meta.h / 2);
      ctx.filter = 'none';
    };

    const ended = new Promise<void>((res) => { video!.onended = () => res(); });
    const watchdog = signal ? new Promise<never>((_, rej) => {
      const iv = setInterval(() => { if (signal.aborted) { clearInterval(iv); rej(new Error('Dibatalkan.')); } }, 150);
      ended.then(() => clearInterval(iv)).catch(() => clearInterval(iv));
    }) : null;

    draw(); // frame pertama siap sebelum perekam menyala
    rec.start(500);
    await video.play();

    let done = false;
    const step = () => {
      if (done) return;
      draw();
      onProgress?.(Math.min(99, 2 + Math.round((video!.currentTime / Math.max(0.01, meta.duration)) * 96)), 'menyandi (realtime)');
      if (video!.ended || video!.currentTime >= meta.duration - 0.04) { done = true; return; }
      const rvfc = (video as HTMLVideoElement & { requestVideoFrameCallback?: (cb: () => void) => number }).requestVideoFrameCallback;
      if (typeof rvfc === 'function') rvfc.call(video, step);
      else requestAnimationFrame(step);
    };
    step();

    await (watchdog ? Promise.race([ended, watchdog]) : ended);
    done = true;
    await sleep(160); // bilas frame akhir ke perekam
    if (signal?.aborted) throw new Error('Dibatalkan.');
    try { rec.stop(); } catch { /* sudah berhenti */ }
    await stopped;
    if (!chunks.length) throw new Error('Hasil perekaman kosong.');

    onProgress?.(99, 'menulis berkas');
    const outMime = containerMime(mime);
    const blob = new Blob(chunks, { type: outMime });
    if (!blob.size) throw new Error('Hasil suntingan kosong.');
    onProgress?.(100, 'selesai');
    return { blob, w: g.w, h: g.h, audioKept, frames: Math.max(1, Math.round(meta.duration * OUT_FPS)), codec: mime, mime: outMime, engine: 'realtime' };
  } finally {
    try { video?.pause(); } catch { /* */ }
    try { ac?.close(); } catch { /* */ }
    for (const t of tracks) { try { t.stop(); } catch { /* */ } }
    URL.revokeObjectURL(url);
  }
}
`;
  s = once(s,
"  } finally {\n    URL.revokeObjectURL(url);\n  }\n}\n\n/** Simpan hasil suntingan sebagai video BARU (meniru jalur R19 saveTrimmedVideo).",
"  } finally {\n    URL.revokeObjectURL(url);\n  }\n}\n" + REALTIME + "\n/** Simpan hasil suntingan sebagai video BARU (meniru jalur R19 saveTrimmedVideo).",
'sisip encodeVideoEditRealtime');
  write(rel, s);
  log('  ' + rel + ': encodeVideoEditRealtime tersisip (' + REALTIME.length + ' bita).');
}

// ================ 3. src/components/VideoEditor.tsx ================
{
  const rel = 'src/components/VideoEditor.tsx';
  let s = read(rel);
  const bak = backup(rel);

  // (3a) import: encodeVideoEditRealtime + realtimeEngineSupported
  s = once(s,
"  encodeVideoEdit, enhanceFilter, enhanceSupported, fitRectToAspect, initialPlan, inscribeRect, loadVideoMeta,\n  moveRect, orientedSize, planVideoEdit, resizeRectByHandle, saveEditedVideo, straightSize, videoSizeLabel,",
"  encodeVideoEdit, encodeVideoEditRealtime, enhanceFilter, enhanceSupported, fitRectToAspect, initialPlan, inscribeRect, loadVideoMeta,\n  moveRect, orientedSize, planVideoEdit, realtimeEngineSupported, resizeRectByHandle, saveEditedVideo, straightSize, videoSizeLabel,",
'import realtime');

  // (3b) state mesin + AbortController
  s = once(s,
"  const [supErr, setSupErr] = useState('');",
"  const [supErr, setSupErr] = useState('');\n  const [eng, setEng] = useState<'webcodecs' | 'realtime' | null>(null); // R89: mesin encode (webcodecs cepat / realtime universal)",
'state eng');
  s = once(s,
"  const dragRef = useRef<{ mode: 'move' | 'handle'; handle?: EditHandle; px: number; py: number; rect0: EditRect } | null>(null);",
"  const dragRef = useRef<{ mode: 'move' | 'handle'; handle?: EditHandle; px: number; py: number; rect0: EditRect } | null>(null);\n  const ctrlRef = useRef<AbortController | null>(null); // R89: pembatal proses (tombol BATAL)",
'ctrlRef');

  // (3c) reset + pemilihan mesin saat muat
  s = once(s,
"    setLoadErr(''); setSrc(null); setMeta(null); setPlan(null); setSup('cek'); setSupErr('');",
"    setLoadErr(''); setSrc(null); setMeta(null); setPlan(null); setSup('cek'); setSupErr(''); setEng(null);",
'reset eng');
  s = once(s,
"      if (s.ok) setSup('ok');\n      else { setSup('tidak'); setSupErr(s.error); }",
"      if (s.ok) { setSup('ok'); setEng('webcodecs'); }\n      else if (realtimeEngineSupported()) { setSup('ok'); setEng('realtime'); } // R89: mesin realtime — tetap bisa menyunting di perangkat tanpa WebCodecs\n      else { setSup('tidak'); setSupErr(s.error); }",
'pilih mesin');

  // (3d) doSave: cabang mesin + pembatal + catatan WebM jujur
  s = once(s,
"    setSaving(true); setSaveErr(''); setPct(0); setStage('menyiapkan…');\n    try {\n      const r = await encodeVideoEdit(src, plan, (pc, st) => { setPct(pc); setStage(st); });\n      const rec = await saveEditedVideo(p, r.blob);\n      toast(`Suntingan video tersimpan: ${rec.filename}${r.audioKept ? '' : ' (tanpa suara — perangkat ini tidak bisa menyandikan AAC)'} — ikut antre unggah.`, 'ok', 6000);\n      onSaved(rec);",
"    setSaving(true); setSaveErr(''); setPct(0); setStage('menyiapkan…');\n    const ctrl = new AbortController(); // R89: proses bisa dibatalkan dari tombol BATAL\n    ctrlRef.current = ctrl;\n    try {\n      const prog = (pc: number, st: string) => { setPct(pc); setStage(st); };\n      const r = eng === 'realtime'\n        ? await encodeVideoEditRealtime(src, plan, { onProgress: prog, signal: ctrl.signal })\n        : await encodeVideoEdit(src, plan, prog, ctrl.signal);\n      const rec = await saveEditedVideo(p, r.blob, '_sunting', r.mime);\n      const note = r.mime === 'video/webm'\n        ? ' (format WebM — perangkat ini tidak bisa membuat MP4; bisa diputar di Android/PC)'\n        : r.audioKept ? '' : ' (tanpa suara — perangkat ini tidak bisa menyandikan AAC)';\n      toast(`Suntingan video tersimpan: ${rec.filename}${note} — ikut antre unggah.`, 'ok', 7000);\n      onSaved(rec);",
'doSave cabang');
  s = once(s,
"    } finally {\n      setSaving(false); setStage(''); setPct(null);\n    }",
"    } finally {\n      setSaving(false); setStage(''); setPct(null); ctrlRef.current = null;\n    }",
'finally ctrl');

  // (3e) progres + tombol BATAL
  s = once(s,
"            {saving ? (\n              <div style={{ marginTop: 10 }}>\n                {pct != null && (\n                  <>\n                    <div className=\"meter\" role=\"progressbar\" aria-valuenow={pct} aria-valuemin={0} aria-valuemax={100} aria-label=\"Progres penyandian video\"><div style={{ width: `${pct}%` }} /></div>\n                    <p className=\"hint\">{stage} {pct}% — jangan tutup layar ini; video panjang butuh beberapa menit.</p>\n                  </>\n                )}\n              </div>",
"            {saving ? (\n              <div style={{ marginTop: 10 }}>\n                {pct != null && (\n                  <>\n                    <div className=\"meter\" role=\"progressbar\" aria-valuenow={pct} aria-valuemin={0} aria-valuemax={100} aria-label=\"Progres penyandian video\"><div style={{ width: `${pct}%` }} /></div>\n                    <p className=\"hint\">{stage} {pct}% — {eng === 'realtime' ? 'diproses selama durasi video; jangan tutup layar ini & biarkan menyala.' : 'jangan tutup layar ini; video panjang butuh beberapa menit.'}</p>\n                  </>\n                )}\n                <button className=\"btn\" style={{ marginTop: 8 }} onClick={() => ctrlRef.current?.abort()} aria-label=\"Batalkan proses\" title=\"Batalkan proses (hasil dibuang, video asli aman)\">Batalkan</button>\n              </div>",
'progres batal');

  // (3f) baris info mesin di bawah hint Hasil
  s = once(s,
"            {geo && (\n              <p className=\"hint\">\n                Hasil: {geo.w} × {geo.h} px • {fmtDur(meta.duration)} • perkiraan ±{(guard && guard.ok ? guard.estBytes / 1e6 : 0).toFixed(1)} MB\n                {' '}— mengikuti profil {videoProfileLabel(effectiveVideoProfile())}, tingkat {getWorkspaceCompression()}.\n              </p>\n            )}",
"            {geo && (\n              <p className=\"hint\">\n                Hasil: {geo.w} × {geo.h} px • {fmtDur(meta.duration)} • perkiraan ±{(guard && guard.ok ? guard.estBytes / 1e6 : 0).toFixed(1)} MB\n                {' '}— mengikuti profil {videoProfileLabel(effectiveVideoProfile())}, tingkat {getWorkspaceCompression()}.\n              </p>\n            )}\n            <p className=\"hint\" style={{ marginTop: 4 }}>\n              Mesin: {eng === 'realtime'\n                ? 'realtime MediaRecorder — proses ± selama durasi video (30 dtk ≈ 30 dtk), layar harus tetap menyala; hasil WebM bila perangkat tidak sanggup MP4.'\n                : 'WebCodecs — cepat, memproses per frame (video panjang butuh beberapa menit).'}\n            </p>",
'hint mesin');

  // (3g) InfoDot utama: teks jujur dua mesin
  s = once(s,
"Semua proses berjalan DI PERANGKAT ini dengan WebCodecs (Chrome/Edge Android terbaru) — putar, balik, luruskan, pangkas (bebas atau rasio 1:1/4:3/16:9), perbaiki cerah/kontras/warna, lalu ubah ukuran. Video asli TIDAK berubah: hasilnya SALINAN BARU MP4 (nama berakhiran _sunting) yang langsung ikut antre unggah seperti media baru. Kualitas & ukuran mengikuti profil kompresi video workspace (R40). Geser kotak di video untuk memangkas; pegangan sudut/sisi mengubah ukurannya; tahan tombol \"lihat asli\" untuk membandingkan. Proses menyandi ± beberapa menit untuk video panjang.",
"Semua proses berjalan DI PERANGKAT ini — putar, balik, luruskan, pangkas (bebas atau rasio 1:1/4:3/16:9), perbaiki cerah/kontras/warna, lalu ubah ukuran. Mesin otomatis mengikuti kemampuan perangkat: WebCodecs (cepat, per frame) bila sanggup; kalau tidak, mesin realtime MediaRecorder — proses berjalan ± selama durasi video (30 dtk ≈ 30 dtk) dan hasil bisa WebM bila perangkat tak sanggup MP4. Video asli TIDAK berubah: hasilnya SALINAN BARU (nama berakhiran _sunting) yang langsung ikut antre unggah seperti media baru. Kualitas & ukuran mengikuti profil kompresi video workspace (R40). Geser kotak di video untuk memangkas; pegangan sudut/sisi mengubah ukurannya; tahan tombol \"lihat asli\" untuk membandingkan.",
'infodot utama');

  write(rel, s);
  log('  ' + rel + ': 8 suntingan (pilih mesin + BATAL + hint jujur) — cadangan ' + bak);
}

// ================ 4. src/screens/GalleryScreen.tsx ================
{
  const rel = 'src/screens/GalleryScreen.tsx';
  let s = read(rel);
  const bak = backup(rel);

  // (4a) import
  s = once(s,
"import { convertVideoToMp4, h264EncodeSupported, planVideoEdit, saveEditedVideo, videoEditorSupported, videoFormatOf, webmHint } from '../lib/videoeditor';",
"import { convertVideoToMp4, h264EncodeSupported, planVideoEdit, realtimeEngineSupported, recorderMp4Supported, saveEditedVideo, videoEditorSupported, videoFormatOf, webmHint } from '../lib/videoeditor';",
'import');

  // (4b) prop Detail: veOk boolean → veEng pilihan mesin
  s = once(s, "veOk, pane,", "veEng, pane,", 'destructure veEng');
  s = once(s, "veOk?: boolean;", "veEng?: 'webcodecs' | 'realtime' | null;", 'tipe veEng');

  // (4c) gerbang di dalam Detail: ada-mesin + konversi butuh MP4 pasti
  s = once(s,
"  // R57: gerbang Sunting video — WebCodecs ADA dan perangkat benar-benar bisa\n  // menyandikan H.264 (probe async di cache; panel & ikon disembunyikan di\n  // perangkat yang tidak mampu — sesuai permintaan staf, tanpa pesan error).\n  const veGate = veOk ?? videoEditorSupported();",
"  // R89: gerbang Sunting video = ADA MESIN — 'webcodecs' (cepat) ATAU\n  // 'realtime' (MediaRecorder, ± selama durasi video). R57 dulu menyembunyikan\n  // menu total di perangkat tanpa H.264 'avc' — akar \"fiturnya tidak ada\" di\n  // lapangan; sekarang editor tampil bila salah satu mesin hidup.\n  const engNow = veEng ?? (videoEditorSupported() ? 'webcodecs' : realtimeEngineSupported() ? 'realtime' : null);\n  const veGate = engNow != null;\n  const veConv = engNow === 'webcodecs' || recorderMp4Supported(); // R89: konversi WebM→MP4 butuh mesin yang pasti menghasilkan MP4",
'gerbang detail');

  // (4d) webmHint + tombol strip konversi pakai veConv
  s = once(s,
"{webmHint(fmt, veGate)}",
"{webmHint(fmt, veConv)}",
'webmhint conv');
  s = once(s,
"            {veGate && fmt === 'webm' && (",
"            {veConv && fmt === 'webm' && (",
'tombol convert');
  s = once(s,
"        {isVideo && fmt === 'webm' && veGate && (blob || p.state === 'synced') && vtool === 'convert' && (",
"        {isVideo && fmt === 'webm' && veConv && (blob || p.state === 'synced') && vtool === 'convert' && (",
'panel convert');

  // (4e) panel Sunting video: teks dua mesin
  s = once(s,
"semua diproses DI PERANGKAT ini dengan WebCodecs (Chrome/Edge Android terbaru; perangkat lama tidak didukung — gunakan Potong video). Video asli tidak berubah; hasilnya SALINAN BARU MP4 (nama berakhiran _sunting) yang langsung ikut antre unggah seperti media baru.",
"semua diproses DI PERANGKAT ini; mesin otomatis: WebCodecs (cepat) bila sanggup, kalau tidak mesin realtime (proses ± selama durasi video). Video asli tidak berubah; hasilnya SALINAN BARU (MP4 bila perangkat sanggup, selain itu WebM — nama berakhiran _sunting) yang langsung ikut antre unggah seperti media baru.",
'panel edit teks');

  // (4f) runConvert: simpan sadar-mime
  s = once(s,
"      const saved = await saveEditedVideo(p, r.blob, '_mp4');",
"      const saved = await saveEditedVideo(p, r.blob, '_mp4', r.mime);",
'convert save mime');

  // (4g) gerbang layar utama: veH264 → veEng (webcodecs → realtime → null)
  s = once(s,
"  // R57: gerbang Sunting video versi jujur — WebCodecs ADA + hardware sanggup\n  // menyandikan H.264 (probe async di-cache per sesi). Menu & panel hanya tampil\n  // di perangkat yang mampu; perangkat lemah tidak melihat menu sama sekali\n  // (permintaan staf: dinonaktifkan, tanpa pesan error).\n  const [veH264, setVeH264] = useState<boolean>(() => videoEditorSupported());\n  useEffect(() => {\n    if (!veH264) return;\n    let ok = true;\n    h264EncodeSupported().then((v) => { if (ok && !v) setVeH264(false); });\n    return () => { ok = false; };\n  }, []);",
"  // R89: gerbang jadi PILIHAN MESIN — 'webcodecs' (cepat, probe H.264 async\n  // di-cache per sesi, format 'avc'/'annexb' R89) → 'realtime' (MediaRecorder,\n  // proses ± selama durasi video) → null. Editor & menu tampil bila ADA\n  // salah satu mesin (penyembunyian total R57 dicabut); konversi MP4\n  // digerbangkan terpisah (recorderMp4Supported / mesin webcodecs).\n  const [veEng, setVeEng] = useState<'webcodecs' | 'realtime' | null>(() => (videoEditorSupported() ? 'webcodecs' : realtimeEngineSupported() ? 'realtime' : null));\n  useEffect(() => {\n    if (veEng !== 'webcodecs') return;\n    let ok = true;\n    h264EncodeSupported().then((v) => { if (ok && !v) setVeEng(realtimeEngineSupported() ? 'realtime' : null); });\n    return () => { ok = false; };\n  }, []);",
'state veEng');

  // (4h) menu konteks + panggilan Detail
  s = once(s,
"    ...(p.kind === 'video' && veH264 ? [{ label: 'Sunting video…', icon: <Clapperboard size={16} />, onClick: () => setVedSel(p) }] : []),",
"    ...(p.kind === 'video' && !!veEng ? [{ label: 'Sunting video…', icon: <Clapperboard size={16} />, onClick: () => setVedSel(p) }] : []),",
'ctx menu');
  s = once(s,
"veOk={veH264}",
"veEng={veEng}",
'detail call');

  write(rel, s);
  log('  ' + rel + ': 11 suntingan (menu selalu tampil + gerbang konversi) — cadangan ' + bak);
}

// ================ 5. settings.ts + package.json ================
{
  const rel = 'src/lib/settings.ts';
  let s = read(rel);
  backup(rel);
  s = once(s,
"export const APP_VERSION = '2.85'; // R88: \"WYSIWYG TERJAMIN — hasil = pratinjau, PASTI\"",
"export const APP_VERSION = '2.86'; // R89: \"SUNTING VIDEO DI SEMUA PERANGKAT\" (permintaan 2026-11-18: \"kasih fitur edit video seperti rotate/cropping seperti foto editor\" — fitur R41 TERNYATA sudah ada lengkap: putar/balik/luruskan/pangkas rasio/warna/ukuran, tapi menu R57 disembunyikan TOTAL bila probe H.264 WebCodecs format 'avc' gagal; banyak enkoder hardware Android hanya menerima 'annexb' → pengguna tak pernah melihat fiturnya). FIX 3 LAPIS: (1) probe 'avc'→'annexb' + konversi murni Annex-B→AVCC (splitAnnexbNalus/annexbSampleToAvcc/buildAvcC/avccFromAnnexbSamples — avcC dirakit dari SPS/PPS in-band keyframe) sehingga jalur cepat WebCodecs terbuka di lebih banyak perangkat; (2) BARU encodeVideoEditRealtime — mesin MediaRecorder: canvas.captureStream(30) + suara via MediaElementSource→MediaStreamDestination (tak terdengar keras), mime dinegosiasi MP4→WebM, proses ± selama durasi video, DIBATALKAN lewat AbortSignal — editor jalan di perangkat TANPA WebCodecs sekalipun; (3) menu Sunting video (strip ikon + menu konteks + panel) tampil bila ada salah satu mesin — penyembunyian total R57 dicabut; konversi WebM→MP4 digerbangkan recorderMp4Supported; tombol BATAL tampil saat menyandi (kedua mesin); saveEditedVideo sadar-mime (ekstensi .webm + PhotoRec.mime untuk badge R58). BARU tests/r89-videoedit.test.ts (25 uji). Tanpa perubahan manifest/ikon/SW/scope. R88: \"WYSIWYG TERJAMIN — hasil = pratinjau, PASTI\"",
'bump versi');
  write(rel, s);
  log('  ' + rel + ": APP_VERSION 2.85 → 2.86 (R89).");

  const pjRel = 'package.json';
  let pj = read(pjRel);
  backup(pjRel);
  pj = once(pj, '"version": "2.85.0"', '"version": "2.86.0"', 'package version');
  write(pjRel, pj);
  log('  ' + pjRel + ': 2.85.0 → 2.86.0.');
}

// ================ 6. tests/r89-videoedit.test.ts (BARU) ================
{
  const T = `// R89: uji helper murni editor video UNTUK SEMUA PERANGKAT — konversi
// Annex-B → AVCC (pecah NALU / prefiks panjang / kotak avcC / batch keyframe),
// negosiasi mime perekam realtime, normalisasi wadah (MP4/WebM), penamaan
// ekstensi, gerbang mesin di lingkungan tanpa DOM, dan bukti muxer MP4 tetap
// sehat memakai sampel AVCC hasil konversi (pola uji R58).
import { describe, expect, it } from 'vitest';
import {
  annexbSampleToAvcc, avccFromAnnexbSamples, buildAvcC, containerExt, containerMime,
  editorVideoFilename, muxMp4, muxToBlob, pickRecorderMime, recorderMp4Supported,
  realtimeEngineSupported, splitAnnexbNalus,
} from '../src/lib/videoeditor';

// NALU contoh (header byte menandai tipe: 0x67=SPS tipe 7, 0x68=PPS tipe 8,
// 0x65=IDR tipe 5, 0x41=non-IDR tipe 1 — persis pola keluaran enkoder H.264)
const SPS = [0x67, 0x64, 0x0c, 0xac, 0xaa, 0x38];
const PPS = [0x68, 0xeb, 0xe3, 0xcb, 0x22];
/** Rakit sampel annexb: tiap NALU dibungkus start-code 4-byte (pola Chrome). */
const pack = (...nalus: number[][]): Uint8Array => {
  const parts: number[] = [];
  for (const n of nalus) parts.push(0, 0, 0, 1, ...n);
  return new Uint8Array(parts);
};
const sc3 = (...b: number[]) => new Uint8Array([0, 0, 1, ...b]);
const sc4 = (...b: number[]) => new Uint8Array([0, 0, 0, 1, ...b]);
const arr = (u: Uint8Array) => Array.from(u);

describe('R89 splitAnnexbNalus: pecah stream Annex-B', () => {
  it('start-code 3-byte: satu NALU murni', () => {
    const r = splitAnnexbNalus(sc3(0x65, 1, 2, 3));
    expect(r.length).toBe(1);
    expect(arr(r[0])).toEqual([0x65, 1, 2, 3]);
  });
  it('dua NALU dipisah start-code 3-byte', () => {
    const r = splitAnnexbNalus(new Uint8Array([0, 0, 1, 0x67, 9, 0, 0, 1, 0x68, 7]));
    expect(r.length).toBe(2);
    expect(arr(r[0])).toEqual([0x67, 9]);
    expect(arr(r[1])).toEqual([0x68, 7]);
  });
  it('start-code 4-byte di depan diserap utuh (bukan NALU kosong)', () => {
    const r = splitAnnexbNalus(sc4(0x41, 5));
    expect(r.length).toBe(1);
    expect(arr(r[0])).toEqual([0x41, 5]);
  });
  it('nol ekstra sebelum start-code berikut dibuang bersama kodenya', () => {
    const r = splitAnnexbNalus(new Uint8Array([0, 0, 1, 0x41, 0, 0, 0, 1, 0x42]));
    expect(r.length).toBe(2);
    expect(arr(r[0])).toEqual([0x41]);
    expect(arr(r[1])).toEqual([0x42]);
  });
  it('tanpa start-code → [] (bukan stream annexb — jujur, bukan tebakan)', () => {
    expect(splitAnnexbNalus(new Uint8Array([1, 2, 3]))).toEqual([]);
  });
});

describe('R89 annexbSampleToAvcc: prefiks panjang 4-byte per NALU', () => {
  it('satu NALU → [00 00 00 panjang] + isi', () => {
    expect(arr(annexbSampleToAvcc(sc3(0x65, 1, 2, 3, 4, 5)))).toEqual([0, 0, 0, 6, 0x65, 1, 2, 3, 4, 5]);
  });
  it('dua NALU → dua prefiks; total = 8 + payload', () => {
    const r = annexbSampleToAvcc(new Uint8Array([0, 0, 1, 0x67, 9, 0, 0, 1, 0x68, 7]));
    expect(r.length).toBe(12);
    expect(arr(r.subarray(0, 6))).toEqual([0, 0, 0, 2, 0x67, 9]);
    expect(arr(r.subarray(6))).toEqual([0, 0, 0, 2, 0x68, 7]);
  });
});

describe('R89 buildAvcC: kotak avcC v1 (satu SPS + satu PPS)', () => {
  it('layout byte persis (profile/compat/level dari SPS, lengthSize 4 byte)', () => {
    expect(arr(buildAvcC(new Uint8Array(SPS), new Uint8Array(PPS)))).toEqual([
      1, SPS[1], SPS[2], SPS[3], 0xff, 0xe1,
      0, SPS.length, ...SPS,
      1, 0, PPS.length, ...PPS,
    ]);
  });
  it('SPS < 4 byte → ditolak (profile/level tak terbaca)', () => {
    expect(() => buildAvcC(new Uint8Array([0x67, 1]), new Uint8Array(PPS))).toThrow();
  });
});

describe('R89 avccFromAnnexbSamples: batch keyframe → avcC + sampel AVCC', () => {
  it('menemukan SPS+PPS di keyframe & mengonversi SEMUA sampel', () => {
    const r = avccFromAnnexbSamples([pack(SPS, PPS, [0x65, 1, 2]), pack([0x41, 3, 4])]);
    expect(r).not.toBeNull();
    expect(arr(r!.avcC)).toEqual([1, SPS[1], SPS[2], SPS[3], 0xff, 0xe1, 0, SPS.length, ...SPS, 1, 0, PPS.length, ...PPS]);
    // keyframe = 3 NALU → 3 prefiks + payload
    expect(r!.samples[0].length).toBe(12 + SPS.length + PPS.length + 3);
    // delta = 1 NALU → prefiks 4 byte + isi
    expect(arr(r!.samples[1])).toEqual([0, 0, 0, 3, 0x41, 3, 4]);
  });
  it('null bila SPS tak pernah muncul (encoder tak sehat)', () => {
    expect(avccFromAnnexbSamples([pack(PPS, [0x65, 1])])).toBeNull();
  });
  it('null bila PPS tak pernah muncul', () => {
    expect(avccFromAnnexbSamples([pack(SPS, [0x65, 1])])).toBeNull();
  });
});

describe('R89 muxer tetap sehat memakai sampel AVCC hasil konversi', () => {
  it('ftyp + moov + mdat tertata & ukuran blob konsisten', () => {
    const r = avccFromAnnexbSamples([pack(SPS, PPS, [0x65, 1, 2, 3]), pack([0x41, 4])]);
    expect(r).not.toBeNull();
    const parts = muxMp4({
      width: 64, height: 32, fps: 30,
      video: r!.samples.map((data, i) => ({ data, key: i === 0 })),
      avcC: r!.avcC,
      audio: null,
    });
    const blob = muxToBlob(parts);
    expect(blob.type).toBe('video/mp4');
    const u = new Uint8Array(parts.head);
    let at = 0;
    const names: string[] = [];
    while (at + 8 <= u.length) {
      const size = (u[at] << 24) | (u[at + 1] << 16) | (u[at + 2] << 8) | u[at + 3];
      names.push(String.fromCharCode(u[at + 4], u[at + 5], u[at + 6], u[at + 7]));
      at += size;
    }
    expect(names).toEqual(['ftyp', 'moov', 'mdat']);
    const payload = r!.samples.reduce((a, b) => a + b.length, 0);
    expect(blob.size).toBe(parts.head.length + payload);
  });
});

describe('R89 pickRecorderMime: negosiasi mime perekam realtime', () => {
  it('MP4 didahulukan (bisa diputar di iPhone/iPad)', () => {
    expect(pickRecorderMime((m) => m.includes('mp4'))).toContain('video/mp4');
  });
  it('MP4 tak sanggup → WebM VP9', () => {
    expect(pickRecorderMime((m) => m.includes('webm'))).toBe('video/webm;codecs=vp9,opus');
  });
  it('tak ada yang didukung → null (jujur)', () => {
    expect(pickRecorderMime(() => false)).toBeNull();
  });
  it('pemeriksa melempar → kandidat berikut tetap dicoba', () => {
    let call = 0;
    const m = pickRecorderMime(() => { if (call++ === 0) throw new Error('boom'); return true; });
    expect(m).toBe('video/mp4;codecs=avc1.42E01E,mp4a.40.2');
  });
});

describe('R89 containerMime/containerExt: normalisasi wadah hasil', () => {
  it('mime dgn codec dipangkas ke wadah bersih', () => {
    expect(containerMime('video/webm;codecs=vp8,opus')).toBe('video/webm');
    expect(containerMime('video/mp4;codecs="avc1.42E01E,mp4a.40.2"')).toBe('video/mp4');
  });
  it('mime kosong/asing → default mp4 (lencana R58 tetap jujur)', () => {
    expect(containerMime('')).toBe('video/mp4');
    expect(containerMime('application/octet-stream')).toBe('video/mp4');
  });
  it('containerExt mengikuti wadah', () => {
    expect(containerExt('video/webm;codecs=vp9,opus')).toBe('webm');
    expect(containerExt('video/mp4')).toBe('mp4');
  });
});

describe('R89 editorVideoFilename: ekstensi sadar-wadah', () => {
  it('default tetap .mp4 (kompatibilitas R58)', () => {
    expect(editorVideoFilename('kegiatan.mp4', [], 'x')).toBe('kegiatan_sunting.mp4');
  });
  it('hasil WebM → .webm', () => {
    expect(editorVideoFilename('kegiatan.mp4', [], 'x', '_sunting', 'webm')).toBe('kegiatan_sunting.webm');
  });
  it('anti-tabrak tetap jalan di .webm', () => {
    expect(editorVideoFilename('kegiatan.mp4', ['kegiatan_sunting.webm'], 'x', '_sunting', 'webm')).toBe('kegiatan_sunting2.webm');
  });
});

describe('R89 gerbang mesin (lingkungan uji node: tanpa DOM → jujur)', () => {
  it('realtimeEngineSupported tanpa window → false', () => {
    expect(realtimeEngineSupported()).toBe(false);
  });
  it('recorderMp4Supported: tanpa MediaRecorder → false; ada MP4 → true', () => {
    expect(recorderMp4Supported()).toBe(false);
    const g = globalThis as unknown as { MediaRecorder?: unknown };
    const bak = g.MediaRecorder;
    g.MediaRecorder = { isTypeSupported: (m: string) => m.startsWith('video/mp4') };
    try { expect(recorderMp4Supported()).toBe(true); } finally { g.MediaRecorder = bak; }
  });
});
`;
  writeNew('tests/r89-videoedit.test.ts', T);
}

log('');
log('R89 PATCH SELESAI: 5 berkas disunting + 1 berkas uji baru.');
log('  videoeditor.ts    : probe avc+annexb · konversi Annex-B→AVCC · mesin realtime · mime sadar-wadah');
log('  VideoEditor.tsx   : pilih mesin otomatis · tombol BATAL · hint jujur dua mesin');
log('  GalleryScreen.tsx : menu Sunting video tampil di semua mesin · gerbang konversi MP4');
log('  settings.ts       : 2.85 → 2.86');
log('  package.json      : 2.85.0 → 2.86.0');
log('  tests/r89-videoedit.test.ts BARU (25 uji)');
R89_PATCH_EOF
node --check scripts/r89/r89_patch.mjs || { echo "  patcher rusak saat ditulis — STOP"; exit 1; }
node scripts/r89/r89_patch.mjs "$BASIS" || { echo "  PATCHER GAGAL — dasar tidak tersentuh sebagian? lihat log di atas"; exit 1; }
echo

echo "== [4] vitest (POLOS — npx vitest run; lingkup permanen dari config R84) =="
npx vitest run 2>&1 | tee /tmp/r89-test.log
VRC=${PIPESTATUS[0]}
SUM=$(grep -E "^ +Tests +[0-9]+ passed" /tmp/r89-test.log | tail -1)
FSUM=$(grep -E "^ +Test Files +[0-9]+ passed" /tmp/r89-test.log | tail -1)
echo "  $FSUM | $SUM"
if [ "$VRC" -ne 0 ]; then echo "  UJI GAGAL (exit $VRC) — DEPLOY DITOLAK"; exit 1; fi
echo "$SUM" | grep -qE "Tests +[0-9]+ passed \([0-9]+\)" || { echo "  SABUK: ringkasan uji tidak ditemukan — DEPLOY DITOLAK"; exit 1; }
echo "$SUM" | grep -q "failed" && { echo "  SABUK: ada uji gagal — DEPLOY DITOLAK"; exit 1; }
TOTAL=$(echo "$SUM" | grep -oE "Tests +[0-9]+" | grep -oE "[0-9]+" | head -1)
NTOTAL=$(echo "$SUM" | grep -oE "\([0-9]+\)" | tr -d '()')
[ "$TOTAL" = "$NTOTAL" ] || { echo "  SABUK: lulus $TOTAL ≠ total $NTOTAL — DEPLOY DITOLAK"; exit 1; }
[ "$TOTAL" -ge 512 ] || { echo "  SABUK: total uji $TOTAL < 512 (harapan R89: 487 lama + 25 baru) — DEPLOY DITOLAK"; exit 1; }
echo "  UJI LULUS: $FSUM | $SUM"
echo

echo "== [5] build (npm run build) =="
npm run build 2>&1 | tee /tmp/r89-build.log
BRC=${PIPESTATUS[0]}
if [ "$BRC" -ne 0 ] || ! grep -q "built in" /tmp/r89-build.log; then
  echo "  BUILD GAGAL — DEPLOY DITOLAK"; exit 1
fi
echo "  BUILD OK"
echo

echo "== [6] deploy (wrangler deploy) =="
npx wrangler deploy 2>&1 | tee /tmp/r89-deploy.log
DRC=${PIPESTATUS[0]}
if [ "$DRC" -ne 0 ] || ! grep -q "Deployed sekolah-lens-v2" /tmp/r89-deploy.log; then
  echo "  DEPLOY GAGAL"; exit 1
fi
VID=$(grep -oE "Current Version ID: [0-9a-f-]+" /tmp/r89-deploy.log | grep -oE "[0-9a-f-]{36}")
echo "  DEPLOY OK: $VID"
echo

echo "== [7] asap produksi =="
BASE="https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev"
echo "  base: $BASE"
GAGAL=0; CATATAN=0
code=$(curl -s -o /tmp/r89-idx.html -w '%{http_code}' "$BASE/")
[ "$code" = "200" ] && echo "  [OK] GET / (halaman)" || { echo "  [GAGAL] GET / ($code)"; GAGAL=1; }
BUNDLE=$(grep -oE 'assets/main-[A-Za-z0-9_-]+\.js' /tmp/r89-idx.html | head -1)
if [ -n "$BUNDLE" ]; then
  code=$(curl -s -o /tmp/r89-main.js -w '%{http_code}' "$BASE/$BUNDLE")
  IM=$(curl -sI "$BASE/$BUNDLE" | grep -i 'cache-control' | grep -c 'immutable')
  V286=$(grep -c '2\.86' /tmp/r89-main.js)
  # R89b: penanda mesin realtime hidup di chunk lazy VideoEditor-*.js (kode
  # editor terpisah oleh Vite — BUKAN lagi di bundel utama; alarm R89 pertama
  # palsu). Nama chunk dari dist lokal (barusan dibangun & dideploy); bila
  # tak ada, telusuri live: main -> GalleryScreen -> VideoEditor.
  VECHUNK=$(ls "$BASIS/dist/assets/"VideoEditor-*.js 2>/dev/null | head -1)
  VECHUNK=${VECHUNK##*/}
  if [ -z "$VECHUNK" ]; then
    GAL=$(grep -oE 'GalleryScreen-[A-Za-z0-9_-]+\.js' /tmp/r89-main.js | head -1)
    if [ -n "$GAL" ]; then
      curl -s -o /tmp/r89-gal.js "$BASE/assets/$GAL"
      VECHUNK=$(grep -oE 'VideoEditor-[A-Za-z0-9_-]+\.js' /tmp/r89-gal.js | head -1)
    fi
  fi
  RT=0; VECODE="-"; VEIM=0
  if [ -n "$VECHUNK" ]; then
    VECODE=$(curl -s -o /tmp/r89-ve.js -w '%{http_code}' "$BASE/assets/$VECHUNK")
    VEIM=$(curl -sI "$BASE/assets/$VECHUNK" | grep -i 'cache-control' | grep -c 'immutable')
    RT=$(grep -c 'selama durasi video' /tmp/r89-ve.js)
  fi
  if [ "$code" = "200" ] && [ "$IM" -ge 1 ] && [ "$V286" -ge 1 ] && [ "$VECODE" = "200" ] && [ "$VEIM" -ge 1 ] && [ "$RT" -ge 1 ]; then
    echo "  [OK] GET /$BUNDLE + immutable + 2.86 · chunk $VECHUNK 200 + immutable + penanda mesin realtime (R89b)"
  else
    echo "  [GAGAL] bundel (main=$code im=$IM 2.86=$V286 · VideoEditor=${VECHUNK:-tidak ketemu} $VECODE im=$VEIM realtime=$RT)"; GAGAL=1
  fi
else
  echo "  [GAGAL] bundel entri tidak ditemukan di halaman"; GAGAL=1
fi
code=$(curl -s -o /tmp/r89-sw.js -w '%{http_code}' "$BASE/sw.js")
SWV=$(grep -oE "v1[0-9]+" /tmp/r89-sw.js | head -1)
{ [ "$code" = "200" ] && [ -n "$SWV" ]; } && echo "  [OK] GET /sw.js ($SWV — tak berubah)" || { echo "  [GAGAL] /sw.js ($code)"; GAGAL=1; }
code=$(curl -s -o /tmp/r89-man.json -w '%{http_code}' "$BASE/api/branding/manifest")
MASK=$(grep -c 'maskable' /tmp/r89-man.json)
{ [ "$code" = "200" ] && [ "$MASK" -ge 1 ]; } && echo "  [OK] GET /api/branding/manifest (dinamis + maskable)" || { echo "  [GAGAL] manifest dinamis ($code)"; GAGAL=1; }
code=$(curl -s -o /tmp/r89-ico.png -w '%{http_code}' "$BASE/api/branding/icon")
{ [ "$code" = "200" ] && [ -s /tmp/r89-ico.png ]; } && echo "  [OK] GET /api/branding/icon (PNG)" || { echo "  [GAGAL] ikon branding ($code)"; GAGAL=1; }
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
if [ "$GAGAL" = "1" ]; then echo "  ASAP: ADA TITIK GAGAL — periksa manual!"; exit 1; fi
[ "$CATATAN" = "1" ] && echo "  ASAP: $CATATAN catatan (0 = semuanya lolos)"
echo

echo "================ RINGKASAN BLOK-R89 (salin semuanya ke chat) ================"
echo "BASIS      : $BASIS"
echo "PASANG     : videoeditor.ts (probe H.264 'avc'+'annexb' · konversi murni Annex-B→AVCC · BARU encodeVideoEditRealtime mesin MediaRecorder dgn BATAL · mime sadar-wadah MP4/WebM) · VideoEditor.tsx (mesin otomatis + tombol BATAL + hint jujur) · GalleryScreen.tsx (menu Sunting video tampil di SEMUA perangkat bawa mesin · gerbang konversi MP4 jujur) · settings 2.85→2.86 · package 2.85.0→2.86.0 · tests/r89-videoedit.test.ts BARU (25 uji)"
echo "PERBAIKAN  : Sunting video (putar/balik/luruskan/pangkas rasio/cerah-kontras-warna/ukuran — SAMA dgn editor foto) kini TAMPIL & BERFUNGSI di semua perangkat: mesin WebCodecs cepat bila sanggup (kini menerima enkoder annexb juga), mesin realtime MediaRecorder bila tidak — proses ± selama durasi video + tombol BATAL; hasil MP4 bila perangkat sanggup, selain itu WebM (dilabeli jujur); suara asli ikut; video asli tidak pernah diubah (salinan baru _sunting)."
echo "UJI        : $FSUM | $SUM"
echo "BUILD      : OK"
echo "DEPLOY     : $VID"
echo "BUNDLE     : $BUNDLE (versi 2.86)"
echo "ASAP       : inti OK$( [ "$CATATAN" = "1" ] && echo " · $CATATAN catatan" )"
echo "CATATAN LLM-PCMED: R89 murni logika WEB (editor video galeri) + berkas uji"
echo "  baru — TIDAK ada perubahan manifest/ikon/SW/scope/worker. Build APK"
echo "  tidak perlu penyesuaian (jalur native tak tersentuh)."
echo "  Cadangan rollback: scripts/patch-backups/*.r89 (ranta .r88/.r87 tetap)."
echo "LOG        : /tmp/r89-test.log · /tmp/r89-build.log · /tmp/r89-deploy.log"
echo "============================================================================"
