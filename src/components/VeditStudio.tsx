// R121 — SEMPURNAKAN EDITOR PASS 3 (permintaan: "sempurnakan lagi video
// editornya fitur fiturnya"). Enam tambalan, kontrak inti timeline v1 tetap:
//   * STIKER EMOJI (port "stickers" OpenReel/CapCut): overlay teks emoji-saja
//     (isEmojiOnly) dilukis TANPA outline/latar — dipilih dari VEDIT_STICKERS,
//     panel alat Stiker + lembar Tambah cepat.
//   * POSISI TEKS JADI GRID 3×3 (dulu <select> mentah tl/tc/tr… yang teknis —
//     kini ketuk kotak posisi ala CapCut, label manusiawi).
//   * WARNA CEPAT: chip 6 warna umum di samping pemilih warna bebas.
//   * PRATINJAU MUSIK: dulu musik hanya terdengar di HASIL — menyuntingnya
//     bisu. Kini <audio> loop tersinkron putar/jeda/seek; volume suara asli
//     + duck ikut di pratinjau (WYSIWYG suara penuh).
//   * MUSIK PENDEK BERULANG di render (ms.loop — port "loop music" OpenReel).
//   * DUPLIKAT teks/takarir sekali ketuk + lencana panggung (kecepatan/
//     saringan/volume/musik) + PRATINJAU MINI saringan (bingkai filmstrip
//     pertama + CSS filter veFilterCss di chip saringan).
//
// R116 — PULIHAN EDITOR MOBILE ALA CAPCUT (keputusan pengguna 2026-12-09).
// R112 memensiunkan Studio ini saat OpenReel (/editor/) menggantikannya;
// R115 menggerbang OpenReel jadi PC-saja (di HP tampilannya rusak). Maka
// Studio video BUILT-IN ini dipulihkan sebagai editor HP — sama persis
// dengan kondisi final R111 (mesin & kontrak timeline JSON v1 tak berubah):
//   * PC/laptop  → OpenReel (/editor/, tab baru) + jembatan kirim video
//                  dari galeri (R116) — lihat src/lib/editorbridge.ts.
//   * HP         → Studio ini, dibuka dari kartu Detail video / menu konteks.
// R111 — STUDIO VIDEO: CENGKERAMAN CAPCUT PASS 2 (masukan staf: "masih
// kurang feel CapCut-nya — ayo disempurnakan"). R110 sudah punya linimasa,
// tapi masih ada 4 tanda tangan CapCut yang hilang — R111 menambalnya SATU-SATU,
// mesin render & kontrak timeline JSON v1 TIDAK disentuh:
//   * FILMSTRIP ala CapCut di klip VIDEO: bingkai-bingkai kecil video asli
//     dilukis ke strip di dalam klip (decoder <video> KEDUA, terpisah dari
//     pratinjau — jari staf di pratinjasa tak pernah terganggu). Strip
//     TERJANGKAR ke waktu sumber: digeser/dipanjangkan potongan, bingkai
//     tetap di detiknya (pola CapCut asli).
//   * TOMBOL PUTAR BULAT di kolom kiri linimasa (sejajar jalur video) +
//     TOMBOL TAMBAH (+) di bawahnya — lembar "Tambah apa?": Teks, Takarir,
//     Musik, Blur privasi, Tanda air. Waktu kini CHIP DI PRATINJAU atas
//     (posisi CapCut), bukan baris terpisah.
//   * CUBIT-ZOOM LINIMASA: dua jari mencubit = skala 24..240 px/dtk
//     (veClampPxps) dengan titik cubit TETAP DI WAKTU YANG SAMA (jangkar
//     scrollLeft). Dua jari di penggaris = zoom, bukan sapuan — dijaga.
//   * KULIT: tombol alat BULAT ikon+label ala CapCut, klip teks/takarir jadi
//     PIL dengan ikon di dalamnya, pegangan garis tunjuk ala CapCut,
//     layar HITAM PEKAT penuh (pratinjau tanpa margin).
//
// R110 — STUDIO VIDEO TAMPILAN ALA CAPCUT: LAYAR PENUH + LINIMASA VISUAL.
// Keluhan lapangan: "kok tampilannya nggak kayak CapCut? bayangan saya ada
// menu editor video sendiri — ada TIMELINE." R110 mengganti kulitnya:
//   * LAYAR PENUH ala CapCut mobile: kepala (kembali / urungkan / Ekspor),
//     pratinjau WYSIWYG di atas, strip alat, lalu LINIMASA di bawah.
//   * LINIMASA: penggaris detik + garis tunjuk merah yang bisa diseret,
//     jalur VIDEO (pegangan putih untuk memotong — area terpotong bergaris),
//     jalur TEKS (blok kuning), jalur TAKARIR (blok biru), jalur BLUR
//     (band ungu — privasi anak AKTIF SEPANJANG hasil, bukan berjendela
//     waktu), jalur MUSIK (blok hijau sepanjang potongan).
//   * Klip diseret: geser badan = pindah jendela, seret tepi = ubah panjang,
//     TEMPEL-SNAP ke tepi klip lain / potongan / garis tunjuk (±8 px).
//     Ketuk klip = pilih → panel sunting di atas linimasa.
//   * Video panjang: linimasa MENGGULIR (skala minimum 24 px/dtk) — garis
//     tunjuk mengikuti putaran otomatis; penggaris melompat 0,5 dtk…60 dtk
//     sesuai keramaian (veTickStep) supaya label selalu lega.
//   * URUNGKAN (maks 40 langkah; ketikan digabung ±1,5 dtk per langkah).
//   * Ekspor = lembar bawah pilih tempat render — fase 1 HP (mesin realtime)
//     atau fase 2 antrean server (node sekolah; heartbeat badge online).
// "Satu editor, satu timeline JSON, dua tempat render" TETAP: drawVeditFrame
// dipakai pratinjau & hasil; renderVeditOnDevice / enqueueVeditRender utuh.
// Video asli TIDAK PERNAH diubah — hasil = SALINAN BARU _studio (R19/R39/R41/R89).
import { useEffect, useMemo, useRef, useState } from 'react';
import {
  Captions, ChevronLeft, Copy, Download, Droplet, FlipHorizontal, FlipVertical, FolderOpen, Gauge, GripVertical, Music,
  Palette, Pause, Play, Plus, Redo2, RotateCw, Save, Scissors, Server, Shapes, Smartphone, Smile, Sparkles, Stamp, Trash2,
  Type, Undo2, Volume2, Wand2, X, ZoomIn,
} from 'lucide-react';
import { InfoDot } from './InfoDot';
import { toast } from '../lib/toast';
import { getBlob } from '../lib/blobstore';
import { downloadFull } from '../lib/photos';
import { listPhotos } from '../lib/db';
import { useObjectUrl } from '../lib/hooks';
import { useAppName } from '../lib/branding';
import { loadVideoMeta, realtimeEngineSupported } from '../lib/videoeditor';
import { fmtDur } from '../lib/videostudio';
import { drawVeditFrame, veFilterCss, veditFilterSupported } from '../lib/vedit-overlay';
import { loadMediaBlob, renderVeditOnDevice, enqueueVeditRender } from '../lib/vedit-render';
import { api, type VeditJobInfo, type VeditNodeInfo } from '../lib/api';
import {
  defaultVeditTimeline, isEmojiOnly, parseSrt, validateVeditTimeline, VEDIT_BLUR_MAX, VEDIT_BLUR_MIN, VEDIT_FILTERS, VEDIT_STICKERS,
  VEDIT_TEXT_POS, VEDIT_TEXT_SIZE_MAX, VEDIT_TEXT_SIZE_MIN,
  VEDIT_MAX_OVERLAYS, VEDIT_TL_MIN_CLIP, VEDIT_TL_MIN_PXPS, VEDIT_TL_SNAP_PX,
  veClampPxps, veFadeFactor, veMoveClip, veResizeClip, veRotDims, veSnap, veTickStep,
  VEDIT_SPEEDS, veditOutSec,
  VEDIT_ANIMS, VEDIT_FX, VEDIT_SHAPES, VEDIT_TRANS, VEDIT_SHAPE_SIZE_MAX, VEDIT_SHAPE_SIZE_MIN,
  type VeditFilter, type VeditRot, type VeditShape, type VeditShapeKind, type VeditText, type VeditTextPos, type VeditTimeline,
} from '../../shared/vedit';
import type { PhotoRec } from '../lib/types';

const JOB_LABEL: Record<VeditJobInfo['status'], string> = {
  queued: 'menunggu node (antrean)', claimed: 'diambil node', running: 'sedang dirender di server',
  done: 'selesai', failed: 'gagal', cancelled: 'dibatalkan',
};

/** R117 — port "quality presets" OpenReel: pilihan resolusi + bitrate hasil
 *  render di lembar Ekspor. 'auto' = ikut spek kompresi workspace (perilaku
 *  lama; medan diteruskan sebagai undefined). */
const EXPORT_PRESETS: Record<'auto' | 'hemat' | 'sedang' | 'tajam', { maxDim: number | null; bps: number; label: string }> = {
  auto: { maxDim: null, bps: 0, label: 'Ikut pengaturan workspace' },
  hemat: { maxDim: 854, bps: 1_000_000, label: 'Hemat 480p' },
  sedang: { maxDim: 1280, bps: 2_500_000, label: 'Sedang 720p' },
  tajam: { maxDim: 1920, bps: 5_000_000, label: 'Tajam 1080p' },
};

/** R122 — port "background generator (solid colors)" OpenReel: warna papan
 *  hasil — mengisi bar letterbox saat rasio 1:1 / 9:16 dipilih di lembar
 *  Ekspor. Bawaan hitam = perilaku lama.
 *  R123 — port "background gradients": dua kunci gradasi (g-biru/g-senja)
 *  dikenali mesin lewat VEDIT_BG_GRADS di vedit-overlay. */
const EXPORT_BGS: readonly [string, string][] = [
  ['#000000', 'Hitam'],
  ['#ffffff', 'Putih'],
  ['#102a43', 'Biru'],
  ['#2b2b33', 'Abu'],
  ['g-biru', 'Gradasi Biru'],
  ['g-senja', 'Gradasi Senja'],
];

const uid = () => Math.random().toString(36).slice(2, 10);

/** R121 — label posisi teks yang manusiawi (dipakai grid 3×3 + aksesibilitas). */
const POS_LABEL: Record<VeditTextPos, string> = {
  tl: 'kiri atas', tc: 'tengah atas', tr: 'kanan atas',
  ml: 'kiri tengah', mc: 'tengah', mr: 'kanan tengah',
  bl: 'kiri bawah', bc: 'tengah bawah', br: 'kanan bawah',
};

/** R121 — chip warna teks cepat (ala CapCut), di samping pemilih warna bebas. */
const TEXT_COLORS = ['#ffffff', '#ffe066', '#ff6b6b', '#51cf66', '#339af0', '#111111'];

/** R123 — pilihan zoom video (port "crop & transform: scale" OpenReel). */
const EXPORT_ZOOMS: readonly number[] = [1, 1.25, 1.5, 2];

/** Yang sedang dipilih di linimasa / strip alat → menentukan panel sunting. */
type Sel =
  | { k: 'trim' }
  | { k: 'text'; id: string }
  | { k: 'caption'; id: string }
  | { k: 'takarir' }
  | { k: 'stiker' }
  | { k: 'bentuk' }
  | { k: 'shape'; id: string }
  | { k: 'blur' }
  | { k: 'music' }
  | { k: 'tanda' };

/** Seretan aktif di linimasa (penggaris / pegangan potong / badan & tepi klip). */
type TlDrag =
  | { kind: 'scrub'; left: number; x0: number; t: number }
  | { kind: 'trim'; edge: 'from' | 'to'; v0: number; x0: number; moved: boolean }
  | {
    kind: 'clip'; ck: 'text' | 'caption' | 'shape'; id: string; edge: 'move' | 'l' | 'r';
    from0: number; to0: number; x0: number; moved: boolean; cands: number[];
  };

export function VeditStudio({ p, onClose, onSaved }: { p: PhotoRec; onClose: () => void; onSaved: (rec: PhotoRec) => void }) {
  const appName = useAppName();
  const [src, setSrc] = useState<Blob | null>(null);
  const [meta, setMeta] = useState<{ w: number; h: number; duration: number } | null>(null);
  const [loadErr, setLoadErr] = useState('');
  const [tl, setTl] = useState<VeditTimeline | null>(null);
  const [sel, setSel] = useState<Sel | null>(null);
  const [curT, setCurT] = useState(0);        // detik absolut sumber (garis tunjuk)
  const [playing, setPlaying] = useState(false);
  const [busy, setBusy] = useState(false);   // render di perangkat berjalan
  const [pct, setPct] = useState<number | null>(null);
  const [stage, setStage] = useState('');
  const [err, setErr] = useState('');
  const [expOpen, setExpOpen] = useState(false); // lembar Ekspor (pilih tempat render)
  const [expPreset, setExpPreset] = useState<'auto' | 'hemat' | 'sedang' | 'tajam'>('auto'); // R117: preset kualitas hasil (port OpenReel)
  const [expRatio, setExpRatio] = useState<'' | '1:1' | '9:16'>(''); // R120: rasio hasil (port "canvas format" OpenReel) — '' = aspek sumber
  const [expBg, setExpBg] = useState(EXPORT_BGS[0]![0]); // R122: latar hasil (port "background" OpenReel) — bawaan hitam = perilaku lama
  const [histN, setHistN] = useState(0);     // jumlah langkah yang bisa diurungkan
  const [redoN, setRedoN] = useState(0);     // R123: jumlah langkah yang bisa diulangi
  const [trimTab, setTrimTab] = useState<'klip' | 'warna' | 'efek'>('klip'); // R123: panel klip bertab (peringkas)
  const [srtText, setSrtText] = useState(''); // R123: textarea impor SRT (panel Takarir)
  const [tlW, setTlW] = useState(0);        // lebar area linimasa (diukur)
  const [thumbs, setThumbs] = useState<(string | null)[]>([]); // filmstrip bingkai (R111)
  const [pxpsU, setPxpsU] = useState(0);     // R111: skala cubitan staf (0 = pas-layar otomatis)
  const [quickOpen, setQuickOpen] = useState(false); // R111: lembar "Tambah apa?" (+)
  // jalur server (fase 2)
  const [nodes, setNodes] = useState<VeditNodeInfo[] | null>(null);
  const [job, setJob] = useState<VeditJobInfo | null>(null);
  const [jobErr, setJobErr] = useState('');
  // musik
  const [audioList, setAudioList] = useState<PhotoRec[] | null>(null);
  // R121 — pratinjau musik: URL blob musik terpilih (null = tanpa musik)
  const [musicUrl, setMusicUrl] = useState<string | null>(null);

  const videoRef = useRef<HTMLVideoElement | null>(null);
  const musicRef = useRef<HTMLAudioElement | null>(null); // R121: pratinjau musik
  const tmpCvRef = useRef<HTMLCanvasElement | null>(null); // R122: kanvas sementara mozaik pratinjau — SENDIRI (bukan kanvas pratinjau)
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const abortRef = useRef<AbortController | null>(null);
  const jobRef = useRef<VeditJobInfo | null>(null);
  const lastT = useRef(0);          // pelaporan waktu pratinjau (dithrottle)
  const pxpsRef = useRef(VEDIT_TL_MIN_PXPS); // skala linimasa untuk loop rAF
  const phRef = useRef<HTMLDivElement | null>(null);   // garis tunjuk
  const scrollerRef = useRef<HTMLDivElement | null>(null);
  const tlDragRef = useRef<TlDrag | null>(null);       // seretan linimasa
  const bDragRef = useRef<{ x0: number; y0: number; x1: number; y1: number } | null>(null); // seretan kotak blur di kanvas
  const lastSeekRef = useRef(0);
  const histRef = useRef<VeditTimeline[]>([]);
  const redoRef = useRef<VeditTimeline[]>([]); // R123: tumpukan ULANGI (port "undo/redo" OpenReel)
  const projInputRef = useRef<HTMLInputElement | null>(null); // R123: berkas proyek .json
  const histMetaRef = useRef({ key: '', at: 0 });
  const pinchRef = useRef<{ d0: number; pxps0: number; tMid: number; cx: number } | null>(null); // cubit-zoom (R111)
  const tlPtrs = useRef<Set<number>>(new Set()); // jari yang menekan penggaris — 2 jari = cubit, bukan sapu
  jobRef.current = job;
  const url = useObjectUrl(src);

  const blurOn = sel?.k === 'blur'; // mode: seret di video = kotak blur privasi

  // ---- muat media sumber (pola R39/R41: lokal dulu, cloud bila tersinkron) ----
  useEffect(() => {
    let ok = true;
    setLoadErr(''); setSrc(null); setMeta(null); setTl(null); setSel(null);
    (async () => {
      let b = await getBlob(p.id, p.loc).catch(() => null);
      if (!b) b = await downloadFull(p).catch(() => null);
      if (!b) throw new Error('Berkas tidak tersedia — periksa koneksi lalu coba lagi.');
      const m = await loadVideoMeta(b);
      if (!ok) return;
      setSrc(b);
      setMeta(m);
      setTl(defaultVeditTimeline(p.id, m.duration, appName));
    })().catch((e: unknown) => { if (ok) setLoadErr(e instanceof Error ? e.message : 'Gagal memuat video.'); });
    return () => { ok = false; };
  }, [p.id, p.loc, appName]);

  // ---- geometri linimasa ----
  const dur = Math.max(0.1, meta?.duration ?? 0);
  const ready = !!(meta && tl);
  useEffect(() => {
    if (!ready) return;
    const el = scrollerRef.current;
    if (!el) return;
    const ro = new ResizeObserver((ents) => { const w = ents[0]?.contentRect.width ?? 0; if (w > 0) setTlW(w); });
    ro.observe(el);
    if (el.clientWidth > 0) setTlW(el.clientWidth);
    return () => ro.disconnect();
  }, [ready]);
  const pxpsAuto = useMemo(() => (tlW > 0 ? veClampPxps(tlW / dur) : VEDIT_TL_MIN_PXPS), [tlW, dur]); // pas-layar otomatis (diklem ke rentang cubit)
  const pxps = pxpsU > 0 ? veClampPxps(pxpsU) : pxpsAuto; // R111: cubitan staf menang atas otomatis
  pxpsRef.current = pxps;
  const tlWpx = Math.max(tlW, dur * pxps);            // lebar isi (menggulir bila perlu)
  const step = useMemo(() => veTickStep(pxps), [pxps]);
  const ticks = useMemo(() => {
    const arr: number[] = [];
    for (let t = 0; t <= dur + 1e-6; t += step) arr.push(Math.min(dur, Math.round(t * 1000) / 1000));
    return arr;
  }, [dur, step]);

  // ---- R111: FILMSTRIP ala CapCut — potret bingkai kecil video asli ----
  // Decoder KEDUA (terpisah dari pratinjau): pratinjau tak pernah tersentuh.
  // Slot bingkai TETAP di detiknya (k × dur/N) — gagal memotret = slot kosong,
// bukan bergeser (pemetaan waktu tetap jujur).
  useEffect(() => {
    setThumbs([]);
    if (!src || !meta || !(meta.duration > 0)) return;
    let alive = true;
    const u = URL.createObjectURL(src);
    const v = document.createElement('video');
    v.muted = true; v.playsInline = true; v.preload = 'auto'; v.src = u;
    const N = Math.max(8, Math.min(40, Math.ceil(meta.duration / 2))); // ±1 bingkai per 2 dtk
    const tw = 96, th = Math.max(24, Math.min(72, Math.round(96 * (meta.h / Math.max(1, meta.w)))));
    const cv = document.createElement('canvas'); cv.width = tw; cv.height = th;
    const cx = cv.getContext('2d');
    let fin = false;
    const cleanup = () => {
      if (fin) return; fin = true;
      try { v.pause(); v.removeAttribute('src'); v.load(); } catch { /* */ }
      URL.revokeObjectURL(u);
    };
    const grab = (t: number): Promise<string | null> => new Promise((res) => {
      let settled = false;
      const end = (s: string | null) => {
        if (settled) return; settled = true;
        v.onseeked = null; v.onerror = null; clearTimeout(tm); res(s);
      };
      const tm = setTimeout(() => end(null), 2500); // bingkai bandel → lewati slot, tak menggantung
      v.onseeked = () => {
        if (!cx) return end(null);
        try { cx.drawImage(v, 0, 0, tw, th); end(cv.toDataURL('image/jpeg', 0.5)); }
        catch { end(null); }
      };
      v.onerror = () => end(null);
      try { v.currentTime = Math.min(Math.max(0.02, t), Math.max(0.02, meta.duration - 0.05)); }
      catch { end(null); }
    });
    (async () => {
      await new Promise<void>((res) => { // tunggu metadata bingkai pertama siap
        if (v.readyState >= 1) return res();
        v.onloadeddata = () => res();
        v.onerror = () => res();
        setTimeout(res, 4000);
      });
      if (!alive) return;
      const out: (string | null)[] = [];
      for (let k = 0; k < N; k++) {
        if (!alive) return;
        out.push(await grab(((k + 0.5) / N) * meta.duration));
        if (!alive) return;
        setThumbs([...out]); // progresif — strip terisi pelan, pratinjau tetap jalan
      }
    })().finally(cleanup);
    return cleanup;
  }, [src, meta]);

  // ---- R111: CUBIT-ZOOM linimasa (pendengar sentuh NON-PASIF — preventDefault
  // dibutuhkan supaya dua jari mencubit jangan mem-zoom halaman). Jangkar:
  // waktu di titik tengah cubitan TETAP DI BAWAH JARI saat skala berubah.
  useEffect(() => {
    const el = scrollerRef.current;
    if (!el || !ready) return;
    const cX = (t: Touch): number => t.clientX - el.getBoundingClientRect().left + el.scrollLeft; // x isi (detik × pxps)
    const onStart = (e: TouchEvent) => {
      if (e.touches.length !== 2) return;
      const a = e.touches[0]!, b = e.touches[1]!;
      pinchRef.current = {
        d0: Math.max(1, Math.abs(a.clientX - b.clientX)),
        pxps0: pxpsRef.current,
        tMid: (cX(a) + cX(b)) / 2 / pxpsRef.current, // waktu di titik tengah cubitan
        cx: 0,
      };
      pinchRef.current.cx = ((a.clientX + b.clientX) / 2) - el.getBoundingClientRect().left; // px dari tepi kiri linimasa
    };
    const onMove = (e: TouchEvent) => {
      const d = pinchRef.current;
      if (!d || e.touches.length !== 2) return;
      e.preventDefault(); // cubit = ZOOM LINIMASA, bukan zoom halaman
      const a = e.touches[0]!, b = e.touches[1]!;
      const dist = Math.max(1, Math.abs(a.clientX - b.clientX));
      setPxpsU(veClampPxps(d.pxps0 * (dist / d.d0)));
    };
    const onEnd = () => { pinchRef.current = null; };
    el.addEventListener('touchstart', onStart, { passive: true });
    el.addEventListener('touchmove', onMove, { passive: false });
    el.addEventListener('touchend', onEnd, { passive: true });
    el.addEventListener('touchcancel', onEnd, { passive: true });
    return () => {
      el.removeEventListener('touchstart', onStart);
      el.removeEventListener('touchmove', onMove);
      el.removeEventListener('touchend', onEnd);
      el.removeEventListener('touchcancel', onEnd);
    };
  }, [ready]);
  // jangkar: sesudah skala berubah, gulir supaya waktu titik cubit tetap di tempat jari
  useEffect(() => {
    const el = scrollerRef.current, d = pinchRef.current;
    if (!el || !d || pxpsU <= 0) return;
    el.scrollLeft = Math.max(0, d.tMid * pxps - d.cx);
  }, [pxps, pxpsU]);
  // bocor jari: pointer yang mengangkat DI LUAR penggaris (bocor ke pratinjau)
  // tetap dibersihkan — kalau tidak, sapuan berikutnya salah dianggap cubitan.
  useEffect(() => {
    const clear = (e: PointerEvent) => { tlPtrs.current.delete(e.pointerId); };
    window.addEventListener('pointerup', clear);
    window.addEventListener('pointercancel', clear);
    return () => {
      window.removeEventListener('pointerup', clear);
      window.removeEventListener('pointercancel', clear);
    };
  }, []);

  // ---- pratinjau: SATU jalur lukis dengan render final (WYSIWYG) ----
  const pvDims = useMemo(() => {
    if (!meta) return { w: 720, h: 720 };
    // R122: ikut PUTARAN (port "transform" OpenReel) — 90/270 menukar lebar×
    // tinggi kanvas pratinjau supaya WYSIWYG dengan hasil.
    const rd = veRotDims(meta.w, meta.h, tl?.rot);
    const k = Math.min(1, 720 / Math.max(rd.w, rd.h));
    return { w: Math.max(2, Math.round(rd.w * k)) & ~1, h: Math.max(2, Math.round(rd.h * k)) & ~1 };
  }, [meta, tl?.rot]);
  const redraw = () => {
    const v = videoRef.current, cv = canvasRef.current, ctx = cv?.getContext('2d');
    if (!v || !cv || !ctx || !tl || !meta || v.readyState < 2) return; // frame belum siap → lewati
    // R122: kanvas sementara SENDIRI untuk mozaik pratinjau — dulu kanvas
    // pratinjau sendiri dipakai sebagai tmp (pixelateRect mengubah ukurannya
    // → bingkai hancur setiap ada kotak blur).
    if (!tmpCvRef.current) tmpCvRef.current = document.createElement('canvas');
    drawVeditFrame(ctx, v, meta.w, meta.h, tl, v.currentTime, pvDims, tmpCvRef.current);
    const d = bDragRef.current; // kotak blur yang sedang diseret — umpan balik langsung
    if (d) {
      ctx.save();
      ctx.strokeStyle = '#8fd0ff'; ctx.lineWidth = 2; ctx.setLineDash([6, 4]);
      ctx.strokeRect(Math.min(d.x0, d.x1) * cv.width, Math.min(d.y0, d.y1) * cv.height, Math.abs(d.x1 - d.x0) * cv.width, Math.abs(d.y1 - d.y0) * cv.height);
      ctx.restore();
    }
  };
  useEffect(() => {
    let alive = true;
    const loop = () => {
      if (!alive) return;
      redraw();
      const v = videoRef.current;
      // R122 — WYSIWYG fade suara asli: volume pratinjau mengikuti kurva
      // veFadeFactor (bentuk sama dengan ramp mesin) selama memutar.
      if (v && tl && !v.paused && tl.volFade) {
        const sp = typeof tl.speed === 'number' && tl.speed > 0 ? tl.speed : 1;
        const outSpan = Math.max(0.1, (tl.trim.to - tl.trim.from) / sp);
        const base = (typeof tl.vol === 'number' && Number.isFinite(tl.vol) ? Math.max(0, Math.min(1, tl.vol)) : 1) * (tl.music && tl.music.duck ? 0.35 : 1);
        v.volume = Math.max(0, Math.min(1, base * veFadeFactor(outSpan, (v.currentTime - tl.trim.from) / sp)));
      }
      if (v) {
        // garis tunjuk ikut bingkai (60fps) TANPA re-render React
        const ph = phRef.current, sc = scrollerRef.current, x = v.currentTime * pxpsRef.current;
        if (ph) ph.style.left = `${x}px`;
        if (sc && !v.paused && !v.ended && sc.scrollWidth > sc.clientWidth + 4) {
          if (x < sc.scrollLeft + 24 || x > sc.scrollLeft + sc.clientWidth - 24) sc.scrollLeft = Math.max(0, x - sc.clientWidth * 0.4);
        }
        if (!v.paused && !v.ended && Math.abs(v.currentTime - lastT.current) > 0.2) {
          lastT.current = v.currentTime;
          setCurT(v.currentTime); // throttle ±5x/dtk — label waktu saja
        }
      }
      requestAnimationFrame(loop);
    };
    requestAnimationFrame(loop);
    return () => { alive = false; };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [tl, meta, pvDims]);
  // R121 — posisi musik pratinjau: offset dalam hasil (currentTime − trim.from)
  // dibungkus ke durasi lagu (audio loop = true — musik pendek berulang).
  const musPos = (): number => {
    const a = musicRef.current, v = videoRef.current;
    if (!a || !v || !tl) return 0;
    const d = a.duration && Number.isFinite(a.duration) && a.duration > 0 ? a.duration : 0;
    const off = Math.max(0, v.currentTime - tl.trim.from);
    return d > 0 ? off % d : 0;
  };
  const seekTo = (t: number) => {
    const v = videoRef.current;
    if (!v || !meta) return;
    const t2 = Math.max(0, Math.min(meta.duration - 0.05, t));
    try { v.currentTime = t2; } catch { /* */ }
    const a = musicRef.current; // R121: musik ikut pindah saat pratinjau di-seek
    if (a && !a.paused) { try { a.currentTime = musPos(); } catch { /* */ } }
    setCurT(t2);
    setTimeout(redraw, 120); // setelah seek, lukis ulang
  };
  const scrubTo = (t: number) => { // seret penggaris: seek cukup sering, tanpa banjir
    const now = performance.now();
    if (now - lastSeekRef.current > 90) { lastSeekRef.current = now; seekTo(t); }
  };
  const togglePlay = () => {
    const v = videoRef.current;
    if (!v || !tl || !meta) return;
    if (v.paused) {
      if (v.currentTime < tl.trim.from || v.currentTime >= tl.trim.to - 0.05) seekTo(tl.trim.from);
      v.play().then(() => setPlaying(true)).catch(() => setPlaying(false));
      const onTime = () => {
        if (v.currentTime >= tl.trim.to - 0.04) { v.pause(); musicRef.current?.pause(); setPlaying(false); v.removeEventListener('timeupdate', onTime); }
      };
      v.addEventListener('timeupdate', onTime);
      // R121: musik ikut berbunyi di pratinjau — loop, mulai dari offset hasil
      const a = musicRef.current;
      if (a && tl.music && musicUrl) {
        try { a.currentTime = musPos(); } catch { /* */ }
        a.play().catch(() => { /* pratinjau tanpa musik */ });
      }
    } else { v.pause(); musicRef.current?.pause(); setPlaying(false); }
  };

  // ---- daftar musik (media audio galeri) + status job/nodes (lembar Ekspor) ----
  // R117 (port "speed control" OpenReel): pratinjau ikut kecepatan klip —
  // apa yang didengar staf = apa yang dirender (nada dijaga preservesPitch).
  useEffect(() => {
    const v = videoRef.current;
    if (v) v.playbackRate = tl && typeof tl.speed === 'number' && tl.speed > 0 ? tl.speed : 1;
  }, [tl, src]);
  useEffect(() => {
    if (sel?.k !== 'music' || audioList) return;
    listPhotos(p.accountId).then((all) => {
      setAudioList(all.filter((x) => x.kind === 'audio' && !x.archived).slice(0, 60));
    }).catch(() => setAudioList([]));
  }, [sel, audioList, p.accountId]);
  // R121 — PRATINJAU MUSIK: dengar musik sambil menyunting (dulu musik hanya
  // terdengar di hasil — menyuntingnya bisu). Blob musik dimuat lokal dulu
  // (blobstore, cloud bila perlu); <audio> di bawah disinkronkan dengan
  // putar/jeda/seek pratinjau. Gagal memuat → pratinjau tanpa musik (render
  // tetap jujur mencoba memuatnya sendiri).
  useEffect(() => {
    let alive = true; let u: string | null = null;
    const mid = tl?.music?.photoId;
    if (!mid) { setMusicUrl(null); return; }
    setMusicUrl(null);
    loadMediaBlob({ ...p, id: mid, kind: 'audio' }).then((b) => {
      if (!alive || !b) return;
      u = URL.createObjectURL(b);
      setMusicUrl(u);
    }).catch(() => { /* pratinjau tanpa musik */ });
    return () => { alive = false; if (u) URL.revokeObjectURL(u); };
  }, [tl?.music?.photoId, p]);
  // R121 — WYSIWYG SUARA: volume pratinjau = tl.vol × duck; volume musik =
  // tl.music.volume. Dulu pratinjau selalu 100% — hasil mengejutkan staf yang
  // menurunkan volume di panel.
  useEffect(() => {
    const v = videoRef.current, a = musicRef.current;
    if (v) {
      const vol = tl && typeof tl.vol === 'number' && Number.isFinite(tl.vol) ? Math.max(0, Math.min(1, tl.vol)) : 1;
      v.volume = vol * (tl?.music && tl.music.duck ? 0.35 : 1);
    }
    if (a && tl?.music) a.volume = Math.max(0, Math.min(1, tl.music.volume));
  }, [tl, musicUrl, src]);
  useEffect(() => {
    if (!expOpen) return;
    let alive = true;
    const pull = async () => {
      try {
        const n = await api.veditNodes();
        if (!alive) return;
        setNodes(n.nodes);
        if (jobRef.current) {
          const j = await api.veditJobGet(jobRef.current.id);
          if (alive) setJob(j.job);
        }
      } catch { if (alive) setNodes((x) => x ?? []); }
    };
    pull();
    const iv = setInterval(pull, 5000); // poll 5 dtk — node/jumlah antrean
    return () => { alive = false; clearInterval(iv); };
  }, [expOpen]);

  const guard = useMemo(() => (tl && meta ? validateVeditTimeline(tl, meta.duration) : null), [tl, meta]);
  const durSpan = tl ? Math.max(0, tl.trim.to - tl.trim.from) : 0;

  // ---- pengeditan timeline + URUNGKAN + ULANGI (R123: port "undo/redo" OpenReel) ----
  const patchTl = (fn: (t: VeditTimeline) => VeditTimeline) => setTl((t) => (t ? fn(t) : t));
  const pushHist = (key = '') => {
    if (!tl) return;
    const now = performance.now();
    if (key && histMetaRef.current.key === key && now - histMetaRef.current.at < 1500) return; // ketikan/slider = satu langkah per ±1,5 dtk
    histMetaRef.current = { key, at: now };
    histRef.current.push(tl);
    if (histRef.current.length > 40) histRef.current.shift();
    setHistN(histRef.current.length);
    // suntingan baru membatalkan cabang ulangi (pola undo/redo standar)
    redoRef.current = [];
    setRedoN(0);
  };
  const withHist = (fn: (t: VeditTimeline) => VeditTimeline, key = '') => { pushHist(key); patchTl(fn); };
  const undo = () => {
    const prev = histRef.current.pop();
    setHistN(histRef.current.length);
    histMetaRef.current = { key: '', at: 0 };
    if (!prev) { toast('Tidak ada lagi yang bisa diurungkan.'); return; }
    if (tl) {
      redoRef.current.push(tl);
      if (redoRef.current.length > 40) redoRef.current.shift();
      setRedoN(redoRef.current.length);
    }
    setTl(prev);
  };
  const redo = () => {
    const nx = redoRef.current.pop();
    if (!nx) { toast('Tidak ada lagi yang bisa diulangi.'); return; }
    setRedoN(redoRef.current.length);
    histMetaRef.current = { key: '', at: 0 };
    if (tl) {
      histRef.current.push(tl);
      if (histRef.current.length > 40) histRef.current.shift();
      setHistN(histRef.current.length);
    }
    setTl(nx);
  };
  const setTrim = (side: 'from' | 'to', v: number) => patchTl((t) => {
    const nv = Math.max(0, Math.min(meta?.duration ?? v, v));
    if (side === 'from') {
      const from = Math.min(nv, t.trim.to - 1);
      return { ...t, trim: { from: Math.max(0, from), to: t.trim.to } };
    }
    const to = Math.max(nv, t.trim.from + 1);
    return { ...t, trim: { from: t.trim.from, to: Math.min(meta?.duration ?? to, to) } };
  });
  const overlaysFull = (tl ? tl.texts.length + tl.captions.length + tl.blurs.length + (tl.shapes?.length ?? 0) : 0) >= VEDIT_MAX_OVERLAYS; // R122: bentuk ikut dihitung

  const addText = () => {
    if (!tl || !meta) return;
    if (overlaysFull) { toast(`Maksimal ${VEDIT_MAX_OVERLAYS} overlay gabungan — hapus yang tak perlu dulu.`); return; }
    const len = Math.min(3, Math.max(VEDIT_TL_MIN_CLIP, meta.duration));
    const from = Math.max(0, Math.min(curT, Math.max(0, meta.duration - len)));
    const id = uid();
    pushHist();
    patchTl((t) => ({ ...t, texts: [...t.texts, { id, text: 'Teks baru', pos: 'bc', size: 0.07, color: '#ffffff', from, to: Math.min(meta.duration, from + len) }] }));
    setSel({ k: 'text', id });
  };
  const addCaption = () => {
    if (!tl || !meta) return;
    if (overlaysFull) { toast(`Maksimal ${VEDIT_MAX_OVERLAYS} overlay gabungan — hapus yang tak perlu dulu.`); return; }
    const len = Math.min(3, Math.max(VEDIT_TL_MIN_CLIP, meta.duration));
    const from = Math.max(0, Math.min(curT, Math.max(0, meta.duration - len)));
    const id = uid();
    pushHist();
    patchTl((t) => ({ ...t, captions: [...t.captions, { id, text: 'Takarir baru', from, to: Math.min(meta.duration, from + len) }] }));
    setSel({ k: 'caption', id });
  };
  // R121 — STIKER: overlay teks emoji-saja (mesin melukisnya tanpa outline/
  // latar — lihat drawVeditFrame). Dipasang di TENGAH pada garis tunjuk;
  // panel dibiarkan terbuka supaya staf bisa menempel beberapa stiker beruntun.
  const addSticker = (emoji: string) => {
    if (!tl || !meta) return;
    if (overlaysFull) { toast(`Maksimal ${VEDIT_MAX_OVERLAYS} overlay gabungan — hapus yang tak perlu dulu.`); return; }
    const len = Math.min(3, Math.max(VEDIT_TL_MIN_CLIP, meta.duration));
    const from = Math.max(0, Math.min(curT, Math.max(0, meta.duration - len)));
    pushHist();
    patchTl((t) => ({ ...t, texts: [...t.texts, { id: uid(), text: emoji, pos: 'mc', size: 0.16, color: '#ffffff', from, to: Math.min(meta.duration, from + len) }] }));
  };
  // R122 — BENTUK (port "shape tools" OpenReel): kotak/bulat/panah/bintang
  // ditempel di TENGAH pada garis tunjuk; panel dibiarkan terbuka supaya staf
  // bisa menempel beberapa bentuk beruntun (pola panel Stiker).
  const addShape = (kind: VeditShapeKind) => {
    if (!tl || !meta) return;
    if (overlaysFull) { toast(`Maksimal ${VEDIT_MAX_OVERLAYS} overlay gabungan — hapus yang tak perlu dulu.`); return; }
    const len = Math.min(3, Math.max(VEDIT_TL_MIN_CLIP, meta.duration));
    const from = Math.max(0, Math.min(curT, Math.max(0, meta.duration - len)));
    pushHist();
    patchTl((t) => ({ ...t, shapes: [...(t.shapes ?? []), { id: uid(), kind, pos: 'mc', size: 0.22, color: '#ffd43b', from, to: Math.min(meta.duration, from + len) }] }));
  };
  // R121 — DUPLIKAT teks/takarir: salinan +0,4 dtk setelah aslinya (diklem ke
  // durasi sumber), langsung terpilih — pola CapCut "duplicate".
  const dupText = (id: string) => {
    if (!tl || !meta) return;
    const tx = tl.texts.find((x) => x.id === id);
    if (!tx) return;
    if (overlaysFull) { toast(`Maksimal ${VEDIT_MAX_OVERLAYS} overlay gabungan — hapus yang tak perlu dulu.`); return; }
    const len = Math.max(VEDIT_TL_MIN_CLIP, tx.to - tx.from);
    const from = Math.min(Math.max(0, tx.from + 0.4), Math.max(0, meta.duration - len));
    const nid = uid();
    pushHist();
    patchTl((t) => ({ ...t, texts: [...t.texts, { ...tx, id: nid, from, to: Math.min(meta.duration, from + len) }] }));
    setSel({ k: 'text', id: nid });
  };
  const dupCaption = (id: string) => {
    if (!tl || !meta) return;
    const cp = tl.captions.find((x) => x.id === id);
    if (!cp) return;
    if (overlaysFull) { toast(`Maksimal ${VEDIT_MAX_OVERLAYS} overlay gabungan — hapus yang tak perlu dulu.`); return; }
    const len = Math.max(VEDIT_TL_MIN_CLIP, cp.to - cp.from);
    const from = Math.min(Math.max(0, cp.from + 0.4), Math.max(0, meta.duration - len));
    const nid = uid();
    pushHist();
    patchTl((t) => ({ ...t, captions: [...t.captions, { ...cp, id: nid, from, to: Math.min(meta.duration, from + len) }] }));
    setSel({ k: 'caption', id: nid });
  };

  // R123 — IMPOR SRT (port "subtitle support: SRT import" OpenReel): tempel isi
  // berkas .srt di panel Takarir → semua takarir dibuat sekaligus dengan
  // jendela waktunya. Pagar 16 overlay dipegang di sini (parseSrt murni).
  const srtCount = useMemo(() => parseSrt(srtText, meta?.duration ?? null).length, [srtText, meta]);
  const doSrtImport = () => {
    if (!tl || !meta) return;
    const items = parseSrt(srtText, meta.duration);
    if (!items.length) { toast('Tidak ada takarir yang terbaca — periksa format SRT.'); return; }
    const room = VEDIT_MAX_OVERLAYS - (tl.texts.length + tl.captions.length + tl.blurs.length + (tl.shapes?.length ?? 0));
    if (room <= 0) { toast(`Maksimal ${VEDIT_MAX_OVERLAYS} overlay gabungan — hapus yang tak perlu dulu.`); return; }
    const add = items.slice(0, room).map((it) => ({ id: uid(), text: it.text, from: it.from, to: it.to }));
    pushHist('srt');
    patchTl((t) => ({ ...t, captions: [...t.captions, ...add] }));
    setSrtText('');
    setSel({ k: 'caption', id: add[add.length - 1]!.id });
    toast(`${add.length} takarir diimpor${items.length > add.length ? ` (${items.length - add.length} kelewat pagar 16)` : ''}.`, 'ok', 6000);
  };

  // R123 — SIMPAN/BUKA PROYEK (port "project sharing: export/import project
  // files" OpenReel): berkas .json kecil berisi seluruh suntingan; dibuka
  // lagi di video YANG SAMA (photoId diperiksa — proyek terikat medianya).
  const saveProject = () => {
    if (!tl) return;
    try {
      const data = JSON.stringify({ app: 'ocami-vedit', v: 1, photoId: p.id, filename: p.filename, timeline: tl }, null, 2);
      const blob = new Blob([data], { type: 'application/json' });
      const a = document.createElement('a');
      a.href = URL.createObjectURL(blob);
      a.download = `${(p.filename || 'video').replace(/\.[^.]+$/, '')}_proyek.json`;
      a.click();
      setTimeout(() => URL.revokeObjectURL(a.href), 30_000);
      toast('Proyek tersimpan — berkas .json di folder unduhan.', 'ok');
    } catch { toast('Gagal menyimpan proyek.'); }
  };
  const openProject = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const f = e.currentTarget.files?.[0];
    e.currentTarget.value = '';
    if (!f || !tl) return;
    try {
      const obj = JSON.parse(await f.text()) as { app?: string; photoId?: string; timeline?: unknown };
      if (obj.app !== 'ocami-vedit' || !obj.timeline) throw new Error('Berkas ini bukan proyek editor.');
      if (obj.photoId !== p.id) throw new Error('Proyek ini untuk video lain — buka di video yang sama.');
      const check = validateVeditTimeline(obj.timeline, meta?.duration ?? null);
      if (!check.ok) throw new Error(check.error);
      pushHist('proyek');
      setTl(obj.timeline as VeditTimeline);
      setSel(null);
      setExpOpen(false);
      toast('Proyek dibuka — seluruh suntingan dipulihkan.', 'ok');
    } catch (er: unknown) {
      toast(er instanceof Error ? er.message : 'Gagal membuka proyek.');
    }
  };

  // ---- seretan linimasa: penggaris (scrub), pegangan potong, klip teks/takarir ----
  const snapCands = (): number[] => {
    if (!tl) return [0, dur];
    return [0, dur, tl.trim.from, tl.trim.to, curT,
      ...tl.texts.flatMap((x) => [x.from, x.to]), ...tl.captions.flatMap((x) => [x.from, x.to]),
      ...(tl.shapes ?? []).flatMap((x) => [x.from, x.to])]; // R122: tepi bentuk ikut jadi kandidat tempel
  };
  const ruDown = (e: React.PointerEvent) => {
    tlPtrs.current.add(e.pointerId);
    if (tlPtrs.current.size > 1) { tlDragRef.current = null; return; } // dua jari di penggaris = CUBIT-ZOOM (R111), bukan sapuan
    if (!meta) return;
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
    const v = videoRef.current;
    if (v && !v.paused) { v.pause(); musicRef.current?.pause(); setPlaying(false); }
    tlDragRef.current = { kind: 'scrub', left: e.currentTarget.getBoundingClientRect().left, x0: e.clientX, t: curT };
    ruMove(e); // ketuk penggaris = langsung lompat ke situ
  };
  const ruMove = (e: React.PointerEvent) => {
    const d = tlDragRef.current;
    if (!d || d.kind !== 'scrub' || !meta) return;
    d.t = Math.max(0, Math.min(meta.duration, (e.clientX - d.left) / pxps));
    scrubTo(d.t);
  };
  const ruUp = (e: React.PointerEvent) => {
    tlPtrs.current.delete(e.pointerId);
    const d = tlDragRef.current;
    if (d && d.kind === 'scrub') { seekTo(d.t); tlDragRef.current = null; }
  };
  const trimDown = (edge: 'from' | 'to') => (e: React.PointerEvent) => {
    if (!tl) return;
    e.stopPropagation(); e.preventDefault();
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
    pushHist();
    tlDragRef.current = { kind: 'trim', edge, v0: edge === 'from' ? tl.trim.from : tl.trim.to, x0: e.clientX, moved: false };
  };
  const trimMove = (e: React.PointerEvent) => {
    const d = tlDragRef.current;
    if (!d || d.kind !== 'trim' || !tl) return;
    if (Math.abs(e.clientX - d.x0) > 4) d.moved = true;
    const v = veSnap(d.v0 + (e.clientX - d.x0) / pxps, snapCands(), VEDIT_TL_SNAP_PX / pxps);
    setTrim(d.edge, v);
    scrubTo(v); // pegangan menyeret pratinjau — umpan balik ala CapCut
  };
  const trimUp = () => {
    const d = tlDragRef.current;
    if (d && d.kind === 'trim') { if (!d.moved) setSel({ k: 'trim' }); tlDragRef.current = null; }
  };
  const clipDown = (ck: 'text' | 'caption' | 'shape', id: string, edge: 'move' | 'l' | 'r') => (e: React.PointerEvent) => {
    if (!tl) return;
    e.stopPropagation(); e.preventDefault();
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
    const it = ck === 'text' ? tl.texts.find((x) => x.id === id) : ck === 'caption' ? tl.captions.find((x) => x.id === id) : (tl.shapes ?? []).find((x) => x.id === id);
    if (!it) return;
    pushHist();
    tlDragRef.current = {
      kind: 'clip', ck, id, edge, from0: it.from, to0: it.to, x0: e.clientX, moved: false,
      cands: snapCands().filter((c) => Math.abs(c - it.from) > 1e-9 && Math.abs(c - it.to) > 1e-9), // tepi sendiri tak menempel ke dirinya
    };
  };
  const clipMove = (e: React.PointerEvent) => {
    const d = tlDragRef.current;
    if (!d || d.kind !== 'clip') return;
    if (Math.abs(e.clientX - d.x0) > 4) d.moved = true;
    const dt = (e.clientX - d.x0) / pxps;
    const tol = VEDIT_TL_SNAP_PX / pxps;
    let w: { from: number; to: number };
    if (d.edge === 'move') {
      const sdt = veSnap(d.from0 + dt, d.cands, tol) - d.from0; // geser: panjang dijaga
      w = veMoveClip(d.from0, d.to0, sdt, dur);
    } else if (d.edge === 'l') {
      const v = veSnap(d.from0 + dt, d.cands, tol);
      w = veResizeClip(d.from0, d.to0, 'l', v - d.from0, dur);
    } else {
      const v = veSnap(d.to0 + dt, d.cands, tol);
      w = veResizeClip(d.from0, d.to0, 'r', v - d.to0, dur);
    }
    const ck = d.ck, id = d.id;
    patchTl((t) => ck === 'text'
      ? { ...t, texts: t.texts.map((x) => (x.id === id ? { ...x, from: w.from, to: w.to } : x)) }
      : ck === 'caption'
        ? { ...t, captions: t.captions.map((x) => (x.id === id ? { ...x, from: w.from, to: w.to } : x)) }
        : { ...t, shapes: (t.shapes ?? []).map((x) => (x.id === id ? { ...x, from: w.from, to: w.to } : x)) });
  };
  const clipUp = () => {
    const d = tlDragRef.current;
    if (d && d.kind === 'clip') { if (!d.moved) setSel({ k: d.ck, id: d.id }); tlDragRef.current = null; }
  };

  // ---- kotak blur: seret di kanvas → ternormalisasi 0..1 ----
  const pvDown = (e: React.PointerEvent<HTMLCanvasElement>) => {
    if (!blurOn || !tl) return;
    const r = e.currentTarget.getBoundingClientRect();
    bDragRef.current = { x0: (e.clientX - r.left) / r.width, y0: (e.clientY - r.top) / r.height, x1: (e.clientX - r.left) / r.width, y1: (e.clientY - r.top) / r.height };
    e.currentTarget.setPointerCapture(e.pointerId);
  };
  const pvMove = (e: React.PointerEvent<HTMLCanvasElement>) => {
    const d = bDragRef.current;
    if (!d) return;
    const r = e.currentTarget.getBoundingClientRect();
    d.x1 = (e.clientX - r.left) / r.width; d.y1 = (e.clientY - r.top) / r.height;
  };
  const pvUp = () => {
    const d = bDragRef.current;
    bDragRef.current = null;
    if (!d || !tl) return;
    const x = Math.max(0, Math.min(d.x0, d.x1)), y = Math.max(0, Math.min(d.y0, d.y1));
    const w = Math.min(1 - x, Math.abs(d.x1 - d.x0)), h = Math.min(1 - y, Math.abs(d.y1 - d.y0));
    if (w < 0.03 || h < 0.03) return; // ketukan = abaikan
    if (overlaysFull) { toast(`Maksimal ${VEDIT_MAX_OVERLAYS} overlay gabungan.`); return; }
    pushHist();
    patchTl((t) => ({ ...t, blurs: [...t.blurs, { id: uid(), x, y, w, h, strength: 16 }] }));
    toast('Kotak blur ditambahkan — privasi wajah/identitas anak.', 'ok');
  };

  // ---- eksekusi render (mesin R109 — tak berubah) ----
  const doRenderClient = async () => {
    if (!src || !tl || busy || !guard || !guard.ok) return;
    setBusy(true); setErr(''); setPct(0); setStage('menyiapkan…');
    const ctrl = new AbortController();
    abortRef.current = ctrl;
    try {
      const musicBlob = tl.music ? await loadMediaBlob({ ...p, id: tl.music.photoId, kind: 'audio' }).catch(() => null) : null;
      const rec = await renderVeditOnDevice(p, src, tl, {
        musicBlob,
        onProgress: (pc, st) => { setPct(pc); setStage(st); },
        signal: ctrl.signal,
        outMaxDim: expPreset === 'auto' ? undefined : EXPORT_PRESETS[expPreset].maxDim, // R117: preset ekspor
        outBps: expPreset === 'auto' ? undefined : EXPORT_PRESETS[expPreset].bps,
        outRatio: expRatio || undefined, // R120: rasio hasil (port "canvas format" OpenReel)
        outBg: expBg, // R122: latar hasil (port "background" OpenReel)
      });
      toast(`Studio selesai: ${rec.filename} tersimpan — ikut antre unggah.`, 'ok', 7000);
      onSaved(rec);
    } catch (e: unknown) {
      setErr(e instanceof Error ? e.message : 'Gagal merender video di perangkat ini.');
    } finally {
      setBusy(false); setStage(''); setPct(null); abortRef.current = null;
    }
  };
  const doEnqueue = async () => {
    if (!tl || !guard || !guard.ok) return;
    setJobErr('');
    try {
      const r = await enqueueVeditRender(p, tl);
      setJob(r);
      toast('Job masuk antrean render server — diproses saat node hidup.', 'ok', 6000);
    } catch (e: unknown) {
      setJobErr(e instanceof Error ? e.message : 'Gagal mengantrekan job render.');
    }
  };

  // ---- keyboard: Esc = kembali, Spasi = putar/jeda (saat bukan mengetik) ----
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      const t = e.target as HTMLElement | null;
      if (t && (t.tagName === 'INPUT' || t.tagName === 'TEXTAREA' || t.tagName === 'SELECT')) return;
      if (e.key === 'Escape') { e.preventDefault(); if (!busy) onClose(); }
      else if (e.key === ' ' || e.key === 'Spacebar') { e.preventDefault(); togglePlay(); }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [busy, tl, meta]);

  const nodesOnline = nodes ? nodes.filter((n) => n.online).length : 0;
  const selIs = (k: Sel['k'], id?: string): boolean =>
    sel != null && sel.k === k && (id === undefined || ('id' in sel && sel.id === id));

  // ============ layar penuh ala CapCut ============
  const head = (
    <header className="ve-top">
      <button type="button" className="ve-ib" onClick={() => { if (!busy) onClose(); }} aria-label="Kembali ke galeri" title="Kembali (Esc)"><ChevronLeft size={19} /></button>
      <div className="ve-title">
        <b>Studio video <InfoDot title="Studio video" text={'Potong, kecepatan, zoom, volume, warna, saringan, teks, takarir (karaoke + impor SRT), stiker, bentuk, musik, transisi, efek, putar/balik, blur, tanda air. Hasil = salinan _studio — video asli tak berubah. Render di HP (offline) atau server.'} /></b>
        <span className="ve-fname">{p.filename}</span>
      </div>
      <button type="button" className="ve-ib" onClick={undo} disabled={histN === 0} aria-label="Urungkan perubahan" title="Urungkan"><Undo2 size={17} /></button>
      <button type="button" className="ve-ib" onClick={redo} disabled={redoN === 0} aria-label="Ulangi perubahan" title="Ulangi"><Redo2 size={17} /></button>
      <button type="button" className="ve-exp" onClick={() => setExpOpen(true)} disabled={busy} title="Pilih tempat render"><Download size={15} /> {busy ? `Merender… ${pct ?? 0}%` : 'Ekspor'}</button>
    </header>
  );

  if (loadErr) return (
    <div className="ve">
      {head}
      <div className="ve-center">
        <p className="err-text" role="alert">{loadErr}</p>
        <button type="button" className="ve-btn" onClick={onClose}>Tutup</button>
      </div>
    </div>
  );
  if (!ready) return (
    <div className="ve">
      {head}
      <div className="ve-center"><p className="hint">{p.state === 'synced' ? 'Mengunduh video dari cloud…' : 'Memuat video…'}</p></div>
    </div>
  );
  if (!realtimeEngineSupported()) return (
    <div className="ve">
      {head}
      <div className="ve-center">
        <p className="err-text" role="alert">Peramban ini tidak mendukung perekaman kanvas (MediaRecorder) — Studio tidak tersedia.</p>
        <p className="hint">Alat Sunting &amp; Potong video lama tetap tersedia di panel alat video.</p>
      </div>
    </div>
  );
  if (!tl) return null; // TypeScript: ready sudah menjamin tl ada

  // R121 — bingkai pertama filmstrip: PRATINJAU MINI di chip saringan (pola
  // CapCut — staf melihat efek saringan pada video SENDIRI, bukan teks saja).
  const fthumb = thumbs.find((t) => !!t) ?? null;
  // R121 — LENCANA PANGGUNG: ringkasan efek aktif (kecepatan/saringan/volume/
  // musik) — terlihat sekilas tanpa membuka panel; hanya tampil bila ada.
  const badges: string[] = [];
  if (tl.speed && tl.speed !== 1) badges.push(`${tl.speed}x`);
  if (tl.filter) badges.push(VEDIT_FILTERS.find((f) => f.key === tl.filter)?.label ?? 'Saringan');
  if (typeof tl.vol === 'number' && tl.vol !== 1) badges.push(`Suara ${Math.round(tl.vol * 100)}%`);
  if (tl.music) badges.push('Musik');
  if (tl.rot) badges.push(`${tl.rot}°`); // R122: putar/balik, efek layar & transisi ikut dilencana
  if (tl.zoom && tl.zoom !== 1) badges.push(`${tl.zoom}×`); // R123: zoom video (port "scale" OpenReel)
  if (tl.fx) badges.push(VEDIT_FX.find((x) => x.key === tl.fx)?.label ?? 'Efek');
  if (tl.transIn || tl.transOut) badges.push('Transisi');

  // ---- panel sunting mengikuti pilihan di linimasa / strip alat ----
  const insp = (() => {
    if (sel?.k === 'trim') return (
      <div className="ve-insp">
        {/* R123 — PERINGKAS: panel klip panjang dipecah jadi TAB ala CapCut
            (semua kontrol LAMA tetap ada — hanya dikelompokkan): Klip (potong/
            kecepatan/zoom/volume/putar), Warna (saringan/penyesuai), Efek
            (transisi/efek layar). Tab terakhir diingat selama sesi. */}
        <div className="ve-tabs" role="tablist" aria-label="Bagian suntingan klip">
          {([['klip', 'Klip'], ['warna', 'Warna'], ['efek', 'Efek']] as const).map(([k, lab]) => (
            <button key={k} type="button" role="tab" aria-selected={trimTab === k} className={`ve-tab${trimTab === k ? ' on' : ''}`} onClick={() => setTrimTab(k)}>{lab}</button>
          ))}
        </div>
        {trimTab === 'klip' && (<>
          <div className="ve-lab2" style={{ marginTop: 2 }}><span>Potongan</span><b>{fmtDur(tl.trim.from)} – {fmtDur(tl.trim.to)} · {fmtDur(durSpan)}</b></div>
          <p className="hint">Seret pegangan putih di klip video, atau:</p>
          <div className="ve-rowi">
            <button type="button" className="ve-btn" onClick={() => withHist((t) => {
              const nv = Math.max(0, Math.min(meta?.duration ?? curT, curT));
              const from = Math.max(0, Math.min(nv, t.trim.to - 1));
              return { ...t, trim: { from, to: t.trim.to } };
            }, 'trim')}>Awal di sini</button>
            <button type="button" className="ve-btn" onClick={() => withHist((t) => {
              const nv = Math.max(0, Math.min(meta?.duration ?? curT, curT));
              const to = Math.min(meta?.duration ?? nv, Math.max(nv, t.trim.from + 1));
              return { ...t, trim: { from: t.trim.from, to } };
            }, 'trim')}>Akhir di sini</button>
          </div>
          <div className="ve-lab2" style={{ marginTop: 10 }}>
            <span><Gauge size={13} aria-hidden /> Kecepatan</span>
            <b>{(tl.speed ?? 1) === 1 ? 'Normal' : `${tl.speed}x`} · hasil {fmtDur(veditOutSec(tl))}</b>
          </div>
          <div className="ve-spd" role="group" aria-label="Kecepatan klip">
            {VEDIT_SPEEDS.map((s) => (
              <button key={s} type="button" className={`ve-spd-b${(tl.speed ?? 1) === s ? ' on' : ''}`} onClick={() => withHist((t) => ({ ...t, speed: s === 1 ? undefined : s }), 'spd')} aria-pressed={(tl.speed ?? 1) === s}>{s}x</button>
            ))}
          </div>
          {/* R123 — ZOOM (port "crop & transform: scale" OpenReel): video
              diperbesar dari tengah, tepi terpotong; pratinjau WYSIWYG. */}
          <div className="ve-lab2" style={{ marginTop: 8 }}>
            <span><ZoomIn size={13} aria-hidden /> Zoom</span>
            <b>{(tl.zoom ?? 1) === 1 ? 'Asli' : `${tl.zoom}×`}</b>
          </div>
          <div className="ve-spd" role="group" aria-label="Zoom video">
            {EXPORT_ZOOMS.map((z) => (
              <button key={z} type="button" className={`ve-spd-b${(tl.zoom ?? 1) === z ? ' on' : ''}`} onClick={() => withHist((t) => ({ ...t, zoom: z === 1 ? undefined : z }), 'zoom')} aria-pressed={(tl.zoom ?? 1) === z}>{z === 1 ? 'Asli' : `${z}×`}</button>
            ))}
          </div>
          <div className="ve-lab2" style={{ marginTop: 8 }}>
            <span><Volume2 size={13} aria-hidden /> Volume suara asli</span>
            <b>{Math.round((tl.vol ?? 1) * 100)}%</b>
          </div>
          <div className="ve-rowi">
            <input type="range" min={0} max={1} step={0.05} value={tl.vol ?? 1} aria-label="Volume suara asli video"
              onChange={(e) => withHist((t) => ({ ...t, vol: +e.currentTarget.value }), 'vol')} style={{ flex: 1, minWidth: 90 }} />
            <button type="button" className="ve-btn" onClick={() => withHist((t) => ({ ...t, vol: undefined }), 'volr')}>Reset</button>
          </div>
          <label className="ve-rowi" style={{ marginTop: 6 }}>
            <input type="checkbox" checked={!!tl.volFade} onChange={(e) => withHist((t) => ({ ...t, volFade: e.currentTarget.checked || undefined }), 'vfade')} />
            <span className="ve-t">Pudarkan suara video di awal &amp; akhir</span>
          </label>
          <div className="ve-lab2" style={{ marginTop: 8 }}>
            <span><RotateCw size={13} aria-hidden /> Putar &amp; balik</span>
            <b>{tl.rot ?? 0}°{tl.flipH || tl.flipV ? ' · balik' : ''}</b>
          </div>
          <div className="ve-rowi">
            <button type="button" className="ve-btn" onClick={() => withHist((t) => ({ ...t, rot: (((t.rot ?? 0) + 90) % 360) as VeditRot }), 'rot')}><RotateCw size={14} /> Putar</button>
            <button type="button" className={`ve-btn${tl.flipH ? ' pri' : ''}`} aria-pressed={!!tl.flipH} onClick={() => withHist((t) => ({ ...t, flipH: t.flipH ? undefined : true }), 'flh')}><FlipHorizontal size={14} /> Balik ↔</button>
            <button type="button" className={`ve-btn${tl.flipV ? ' pri' : ''}`} aria-pressed={!!tl.flipV} onClick={() => withHist((t) => ({ ...t, flipV: t.flipV ? undefined : true }), 'flv')}><FlipVertical size={14} /> Balik ↕</button>
            <button type="button" className="ve-btn" onClick={() => withHist((t) => ({ ...t, rot: undefined, flipH: undefined, flipV: undefined }), 'rot0')}>Normal</button>
          </div>
        </>)}
        {trimTab === 'warna' && (<>
          {/* ==== R120 — PORT OPENREEL "filter presets": saringan sekali ketukan ====
              ala CapCut/OpenReel — Normal / B&W / Hangat / Dingin / Vintage.
              Diterapkan pada bingkai video saja; gabungan dengan Penyesuai
              warna tetap boleh (keduanya berlaku berurutan). */}
          <div className="ve-lab2" style={{ marginTop: 2 }}>
            <span><Palette size={13} aria-hidden /> Saringan</span>
            <b>{tl.filter ? (VEDIT_FILTERS.find((f) => f.key === tl.filter)?.label ?? '—') : 'Normal'}</b>
          </div>
          <div className="ve-spd" role="group" aria-label="Saringan tampilan">
            <button type="button" className={`ve-spd-b${!tl.filter ? ' on' : ''}${fthumb ? ' pv' : ''}`} onClick={() => withHist((t) => ({ ...t, filter: undefined }), 'fx')} aria-pressed={!tl.filter}>
              {fthumb && <span className="ve-fp" style={{ backgroundImage: `url(${fthumb})` }} aria-hidden />}
              Normal
            </button>
            {VEDIT_FILTERS.map((f) => (
              <button key={f.key} type="button" className={`ve-spd-b${tl.filter === f.key ? ' on' : ''}${fthumb ? ' pv' : ''}`} onClick={() => withHist((t) => ({ ...t, filter: f.key as VeditFilter }), `fx:${f.key}`)} aria-pressed={tl.filter === f.key}>
                {fthumb && <span className="ve-fp" style={{ backgroundImage: `url(${fthumb})`, filter: veFilterCss(f.key) || 'none' }} aria-hidden />}
                {f.label}
              </button>
            ))}
          </div>
          {veditFilterSupported() ? (
            <>
              <div className="ve-lab2" style={{ marginTop: 8 }}>
                <span><Palette size={13} aria-hidden /> Penyesuai warna</span>
                <button type="button" className="ve-btn" onClick={() => withHist((t) => ({ ...t, adjust: undefined }), 'adjr')}>Netralkan</button>
              </div>
              {([['bright', 'Cerah'], ['contrast', 'Kontras'], ['sat', 'Warna']] as const).map(([k, lab]) => (
                <label key={k} className="ve-rowi" style={{ marginTop: 4 }}>
                  <span className="ve-t">{lab} {Math.round((tl.adjust?.[k] ?? 0) * 100) > 0 ? `+${Math.round((tl.adjust?.[k] ?? 0) * 100)}` : Math.round((tl.adjust?.[k] ?? 0) * 100)}</span>
                  <input type="range" min={-0.5} max={0.5} step={0.05} value={tl.adjust?.[k] ?? 0} aria-label={`Penyesuai ${lab}`}
                    onChange={(e) => withHist((t) => ({ ...t, adjust: { bright: t.adjust?.bright ?? 0, contrast: t.adjust?.contrast ?? 0, sat: t.adjust?.sat ?? 0, [k]: +e.currentTarget.value } }), `adj:${k}`)}
                    style={{ flex: 1, minWidth: 90 }} />
                </label>
              ))}
            </>
          ) : <p className="hint" style={{ marginTop: 6 }}>Penyesuai warna tidak didukung peramban ini — pratinjau & hasil tetap konsisten (tanpa filter).</p>}
        </>)}
        {trimTab === 'efek' && (<>
          {/* R122 — TRANSISI masuk/keluar (port "transitions" OpenReel): tutupan
              0,6 dtk di awal/akhir hasil — terlihat di pratinjau (WYSIWYG). */}
          <div className="ve-lab2" style={{ marginTop: 2 }}>
            <span><Wand2 size={13} aria-hidden /> Transisi masuk</span>
            <b>{tl.transIn ? (VEDIT_TRANS.find((x) => x.key === tl.transIn)?.label ?? '—') : 'Tanpa'}</b>
          </div>
          <div className="ve-spd" role="group" aria-label="Transisi masuk">
            <button type="button" className={`ve-spd-b${!tl.transIn ? ' on' : ''}`} onClick={() => withHist((t) => ({ ...t, transIn: undefined }), 'tin')} aria-pressed={!tl.transIn}>Tanpa</button>
            {VEDIT_TRANS.map((x) => (
              <button key={x.key} type="button" className={`ve-spd-b${tl.transIn === x.key ? ' on' : ''}`} onClick={() => withHist((t) => ({ ...t, transIn: x.key }), `tin:${x.key}`)} aria-pressed={tl.transIn === x.key}>{x.label}</button>
            ))}
          </div>
          <div className="ve-lab2" style={{ marginTop: 8 }}>
            <span><Wand2 size={13} aria-hidden /> Transisi keluar</span>
            <b>{tl.transOut ? (VEDIT_TRANS.find((x) => x.key === tl.transOut)?.label ?? '—') : 'Tanpa'}</b>
          </div>
          <div className="ve-spd" role="group" aria-label="Transisi keluar">
            <button type="button" className={`ve-spd-b${!tl.transOut ? ' on' : ''}`} onClick={() => withHist((t) => ({ ...t, transOut: undefined }), 'tout')} aria-pressed={!tl.transOut}>Tanpa</button>
            {VEDIT_TRANS.map((x) => (
              <button key={x.key} type="button" className={`ve-spd-b${tl.transOut === x.key ? ' on' : ''}`} onClick={() => withHist((t) => ({ ...t, transOut: x.key }), `tout:${x.key}`)} aria-pressed={tl.transOut === x.key}>{x.label}</button>
            ))}
          </div>
          {/* R122 — EFEK LAYAR (port "video effects: vignette" OpenReel) */}
          <div className="ve-lab2" style={{ marginTop: 8 }}>
            <span><Sparkles size={13} aria-hidden /> Efek layar</span>
            <b>{tl.fx ? (VEDIT_FX.find((x) => x.key === tl.fx)?.label ?? '—') : 'Tanpa'}</b>
          </div>
          <div className="ve-spd" role="group" aria-label="Efek layar">
            <button type="button" className={`ve-spd-b${!tl.fx ? ' on' : ''}`} onClick={() => withHist((t) => ({ ...t, fx: undefined }), 'fxv')} aria-pressed={!tl.fx}>Tanpa</button>
            {VEDIT_FX.map((x) => (
              <button key={x.key} type="button" className={`ve-spd-b${tl.fx === x.key ? ' on' : ''}`} onClick={() => withHist((t) => ({ ...t, fx: x.key }), `fxv:${x.key}`)} aria-pressed={tl.fx === x.key}>{x.label}</button>
            ))}
          </div>
        </>)}
      </div>
    );
    if (sel?.k === 'text') {
      const tx = tl.texts.find((x) => x.id === sel.id);
      if (!tx) return null;
      return (
        <div className="ve-insp">
          <input className="ve-inp" value={tx.text} autoFocus aria-label="Isi teks" maxLength={200}
            onChange={(e) => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, text: e.currentTarget.value.slice(0, 200) } : x)) }), `text:${tx.id}`)} />
          {/* R121 — chip warna cepat + pemilih warna bebas (dulu cuma color input) */}
          <div className="ve-lab2" style={{ marginTop: 8 }}><span>Warna</span><b>{tx.color}</b></div>
          <div className="ve-rowi">
            <div className="ve-chipcol" role="group" aria-label="Warna teks cepat">
              {TEXT_COLORS.map((c) => (
                <button key={c} type="button" className={`ve-chip${tx.color === c ? ' on' : ''}`} style={{ background: c }}
                  aria-label={`Warna cepat ${c}`} aria-pressed={tx.color === c}
                  onClick={() => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, color: c } : x)) }), `tcol:${tx.id}`)} />
              ))}
            </div>
            <input type="color" value={tx.color} aria-label="Warna teks" onChange={(e) => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, color: e.currentTarget.value } : x)) }), `tcol:${tx.id}`)} style={{ width: 42, height: 36 }} />
          </div>
          {/* R121 — ukuran (maks naik ke 0.20 utk stiker besar) */}
          <div className="ve-lab2" style={{ marginTop: 8 }}><span>Ukuran</span><b>{Math.round(tx.size * 100)}</b></div>
          <input type="range" min={VEDIT_TEXT_SIZE_MIN} max={VEDIT_TEXT_SIZE_MAX} step={0.005} value={tx.size} aria-label="Ukuran teks"
            onChange={(e) => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, size: +e.currentTarget.value } : x)) }), `tsz:${tx.id}`)} style={{ width: '100%' }} />
          {/* R121 — POSISI jadi GRID 3×3 yang bisa diketuk (dulu <select> mentah
              tl/tc/tr… yang membingungkan staf) */}
          <div className="ve-lab2" style={{ marginTop: 8 }}><span>Posisi</span><b>{POS_LABEL[tx.pos]}</b></div>
          <div className="ve-pos3" role="group" aria-label="Posisi teks">
            {VEDIT_TEXT_POS.map((pp) => (
              <button key={pp} type="button" className={`ve-pos3-b${tx.pos === pp ? ' on' : ''}`} aria-label={`Posisi ${POS_LABEL[pp]}`} aria-pressed={tx.pos === pp}
                onClick={() => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, pos: pp } : x)) }), `tpos:${tx.id}`)}><i /></button>
            ))}
          </div>
          {/* R117 — port "rich text styling" OpenReel: kotak latar teks (ala judul CapCut) */}
          <div className="ve-lab2"><span>Latar teks</span><b>{tx.bg ?? 'tanpa latar'}</b></div>
          <div className="ve-rowi">
            <input type="color" value={tx.bg ?? '#111111'} aria-label="Warna latar teks"
              onChange={(e) => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, bg: e.currentTarget.value } : x)) }), `tbg:${tx.id}`)} style={{ width: 42, height: 36 }} />
            <button type="button" className="ve-btn" onClick={() => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, bg: undefined } : x)) }), `tbgx:${tx.id}`)}>Tanpa latar</button>
          </div>
          {/* R122 — ANIMASI MASUK (port "text animations" OpenReel): pop/naik/
              samping/fade/ketik/mantul — pratinjau & hasil ikut (WYSIWYG). */}
          <div className="ve-lab2" style={{ marginTop: 8 }}><span><Sparkles size={13} aria-hidden /> Animasi</span><b>{tx.anim ? (VEDIT_ANIMS.find((a) => a.key === tx.anim)?.label ?? '—') : 'Tanpa'}</b></div>
          <div className="ve-spd" role="group" aria-label="Animasi teks">
            <button type="button" className={`ve-spd-b${!tx.anim ? ' on' : ''}`} onClick={() => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, anim: undefined } : x)) }), `tan:${tx.id}`)} aria-pressed={!tx.anim}>Tanpa</button>
            {VEDIT_ANIMS.map((a) => (
              <button key={a.key} type="button" className={`ve-spd-b${tx.anim === a.key ? ' on' : ''}`} onClick={() => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, anim: a.key } : x)) }), `tan:${a.key}`)} aria-pressed={tx.anim === a.key}>{a.label}</button>
            ))}
          </div>
          <div className="ve-lab2"><span>Muncul</span><b>{fmtDur(tx.from)} – {fmtDur(tx.to)}</b></div>
          <div className="ve-rowi">
            <button type="button" className="ve-btn" onClick={() => withHist((t) => {
              const len = Math.max(VEDIT_TL_MIN_CLIP, tx.to - tx.from);
              const f = Math.max(0, Math.min(curT, Math.max(0, dur - len)));
              return { ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, from: f, to: Math.min(dur, f + len) } : x)) };
            })}>Ke garis tunjuk</button>
            {/* R121 — Duplikat sekali ketuk (pola CapCut) */}
            <button type="button" className="ve-btn" onClick={() => dupText(tx.id)}><Copy size={14} /> Duplikat</button>
            <button type="button" className="ve-btn dng" onClick={() => { withHist((t) => ({ ...t, texts: t.texts.filter((x) => x.id !== tx.id) })); setSel(null); }}><Trash2 size={14} /> Hapus</button>
          </div>
        </div>
      );
    }
    if (sel?.k === 'caption') {
      const cp = tl.captions.find((x) => x.id === sel.id);
      if (!cp) return null;
      return (
        <div className="ve-insp">
          <input className="ve-inp" value={cp.text} autoFocus aria-label="Isi takarir" maxLength={200}
            onChange={(e) => withHist((t) => ({ ...t, captions: t.captions.map((x) => (x.id === cp.id ? { ...x, text: e.currentTarget.value.slice(0, 200) } : x)) }), `cap:${cp.id}`)} />
          {/* R123 — KARAOKE (port "karaoke-style subtitles" OpenReel): kata
              disorot satu-satu mengikuti waktu — pratinjau & hasil sama. */}
          <div className="ve-lab2" style={{ marginTop: 8 }}><span><Sparkles size={13} aria-hidden /> Gaya takarir</span><b>{cp.karaoke ? 'Karaoke' : 'Biasa'}</b></div>
          <div className="ve-spd" role="group" aria-label="Gaya takarir">
            <button type="button" className={`ve-spd-b${!cp.karaoke ? ' on' : ''}`} aria-pressed={!cp.karaoke}
              onClick={() => withHist((t) => ({ ...t, captions: t.captions.map((x) => (x.id === cp.id ? { ...x, karaoke: undefined } : x)) }), `kx:${cp.id}`)}>Biasa</button>
            <button type="button" className={`ve-spd-b${cp.karaoke ? ' on' : ''}`} aria-pressed={!!cp.karaoke}
              onClick={() => withHist((t) => ({ ...t, captions: t.captions.map((x) => (x.id === cp.id ? { ...x, karaoke: true } : x)) }), `kx:${cp.id}`)}>Karaoke</button>
          </div>
          <div className="ve-lab2"><span>Muncul</span><b>{fmtDur(cp.from)} – {fmtDur(cp.to)}</b></div>
          <div className="ve-rowi">
            <button type="button" className="ve-btn" onClick={() => withHist((t) => {
              const len = Math.max(VEDIT_TL_MIN_CLIP, cp.to - cp.from);
              const f = Math.max(0, Math.min(curT, Math.max(0, dur - len)));
              return { ...t, captions: t.captions.map((x) => (x.id === cp.id ? { ...x, from: f, to: Math.min(dur, f + len) } : x)) };
            })}>Ke garis tunjuk</button>
            {/* R121 — Duplikat sekali ketuk (pola CapCut) */}
            <button type="button" className="ve-btn" onClick={() => dupCaption(cp.id)}><Copy size={14} /> Duplikat</button>
            <button type="button" className="ve-btn dng" onClick={() => { withHist((t) => ({ ...t, captions: t.captions.filter((x) => x.id !== cp.id) })); setSel(null); }}><Trash2 size={14} /> Hapus</button>
          </div>
        </div>
      );
    }
    // R123 — PANEL TAKARIR (port "SRT import" OpenReel): satu pintu — takarir
    // baru SEKALI KETUK (perilaku lama tombol alat) + TEMPEL SRT untuk membuat
    // banyak takarir sekaligus lengkap jendela waktunya.
    if (sel?.k === 'takarir') return (
      <div className="ve-insp">
        <div className="ve-lab2">
          <span><Captions size={13} aria-hidden /> Takarir</span>
          <b>{tl.captions.length} terpasang</b>
        </div>
        <div className="ve-rowi">
          <button type="button" className="ve-btn pri" onClick={addCaption}><Plus size={14} /> Takarir baru</button>
        </div>
        <div className="ve-lab2" style={{ marginTop: 10 }}><span>Impor SRT</span><b>{srtCount ? `${srtCount} terbaca` : 'tempel isi berkas'}</b></div>
        <textarea className="ve-srt" rows={3} value={srtText} aria-label="Teks SRT"
          placeholder={'1\n00:00:01,000 --> 00:00:03,500\nAssalamualaikum'}
          onChange={(e) => setSrtText(e.currentTarget.value)} />
        <div className="ve-rowi" style={{ marginTop: 6 }}>
          <button type="button" className="ve-btn" disabled={!srtText.trim()} onClick={doSrtImport}>Impor takarir</button>
          <button type="button" className="ve-btn" disabled={!srtText} onClick={() => setSrtText('')}>Bersihkan</button>
        </div>
        <p className="hint" style={{ marginTop: 6 }}>Tempel isi berkas .srt — waktunya mengikuti video ini. Ketuk blok takarir di jalur untuk menyunting &amp; mengatur gaya karaoke.</p>
      </div>
    );
    // R121 — PANEL STIKER: emoji sekali ketuk (port "stickers" OpenReel/CapCut).
    // Panel dibiarkan terbuka — menempel beberapa stiker beruntun terasa cepat.
    if (sel?.k === 'stiker') return (
      <div className="ve-insp">
        <div className="ve-lab2">
          <span><Smile size={13} aria-hidden /> Stiker</span>
          <b>{tl.texts.filter((x) => isEmojiOnly(x.text)).length} terpasang</b>
        </div>
        <div className="ve-stkgrid" role="group" aria-label="Stiker emoji">
          {VEDIT_STICKERS.map((e) => (
            <button key={e} type="button" className="ve-stk" aria-label={`Tambah stiker ${e}`} onClick={() => addSticker(e)}>{e}</button>
          ))}
        </div>
        <p className="hint" style={{ marginTop: 8 }}>Ketuk untuk menempel di garis tunjuk — geser bloknya di jalur teks untuk waktunya.</p>
      </div>
    );
    // R122 — PANEL BENTUK: pilihan jenis (port "shape tools" OpenReel); ketuk
    // = menempel di tengah pada garis tunjuk (pola panel Stiker).
    if (sel?.k === 'bentuk') return (
      <div className="ve-insp">
        <div className="ve-lab2">
          <span><Shapes size={13} aria-hidden /> Bentuk</span>
          <b>{tl.shapes?.length ?? 0} terpasang</b>
        </div>
        <div className="ve-spd" role="group" aria-label="Tambah bentuk">
          {VEDIT_SHAPES.map((s) => (
            <button key={s.key} type="button" className="ve-spd-b" onClick={() => addShape(s.key)}>{s.label}</button>
          ))}
        </div>
        <p className="hint" style={{ marginTop: 8 }}>Ketuk untuk menempel di garis tunjuk — geser bloknya di jalur bentuk untuk waktunya.</p>
      </div>
    );
    // R122 — sunting SATU bentuk: jenis/warna/ukuran/posisi/jendela waktu.
    if (sel?.k === 'shape') {
      const sh = (tl.shapes ?? []).find((x) => x.id === sel.id);
      if (!sh) return null;
      const putShape = (fn: (s: VeditShape) => VeditShape, key: string) => withHist((t) => ({ ...t, shapes: (t.shapes ?? []).map((x) => (x.id === sh.id ? fn(x) : x)) }), key);
      return (
        <div className="ve-insp">
          <div className="ve-lab2">
            <span><Shapes size={13} aria-hidden /> Bentuk</span>
            <b>{VEDIT_SHAPES.find((s) => s.key === sh.kind)?.label ?? '—'}</b>
          </div>
          <div className="ve-spd" role="group" aria-label="Jenis bentuk">
            {VEDIT_SHAPES.map((s) => (
              <button key={s.key} type="button" className={`ve-spd-b${sh.kind === s.key ? ' on' : ''}`} aria-pressed={sh.kind === s.key}
                onClick={() => putShape((x) => ({ ...x, kind: s.key }), `shk:${s.key}`)}>{s.label}</button>
            ))}
          </div>
          <div className="ve-lab2" style={{ marginTop: 8 }}><span>Warna</span><b>{sh.color}</b></div>
          <div className="ve-rowi">
            <div className="ve-chipcol" role="group" aria-label="Warna bentuk cepat">
              {TEXT_COLORS.map((c) => (
                <button key={c} type="button" className={`ve-chip${sh.color === c ? ' on' : ''}`} style={{ background: c }}
                  aria-label={`Warna cepat ${c}`} aria-pressed={sh.color === c}
                  onClick={() => putShape((x) => ({ ...x, color: c }), `shc:${c}`)} />
              ))}
            </div>
            <input type="color" value={sh.color} aria-label="Warna bentuk" onChange={(e) => putShape((x) => ({ ...x, color: e.currentTarget.value }), 'shcf')} style={{ width: 42, height: 36 }} />
          </div>
          <div className="ve-lab2" style={{ marginTop: 8 }}><span>Ukuran</span><b>{Math.round(sh.size * 100)}</b></div>
          <input type="range" min={VEDIT_SHAPE_SIZE_MIN} max={VEDIT_SHAPE_SIZE_MAX} step={0.01} value={sh.size} aria-label="Ukuran bentuk"
            onChange={(e) => putShape((x) => ({ ...x, size: +e.currentTarget.value }), 'shsz')} style={{ width: '100%' }} />
          <div className="ve-lab2" style={{ marginTop: 8 }}><span>Posisi</span><b>{POS_LABEL[sh.pos]}</b></div>
          <div className="ve-pos3" role="group" aria-label="Posisi bentuk">
            {VEDIT_TEXT_POS.map((pp) => (
              <button key={pp} type="button" className={`ve-pos3-b${sh.pos === pp ? ' on' : ''}`} aria-label={`Posisi ${POS_LABEL[pp]}`} aria-pressed={sh.pos === pp}
                onClick={() => putShape((x) => ({ ...x, pos: pp }), `shp:${pp}`)}><i /></button>
            ))}
          </div>
          <div className="ve-lab2"><span>Muncul</span><b>{fmtDur(sh.from)} – {fmtDur(sh.to)}</b></div>
          <div className="ve-rowi">
            <button type="button" className="ve-btn" onClick={() => withHist((t) => {
              const len = Math.max(VEDIT_TL_MIN_CLIP, sh.to - sh.from);
              const f = Math.max(0, Math.min(curT, Math.max(0, dur - len)));
              return { ...t, shapes: (t.shapes ?? []).map((x) => (x.id === sh.id ? { ...x, from: f, to: Math.min(dur, f + len) } : x)) };
            })}>Ke garis tunjuk</button>
            <button type="button" className="ve-btn dng" onClick={() => { withHist((t) => ({ ...t, shapes: (t.shapes ?? []).filter((x) => x.id !== sh.id) })); setSel(null); }}><Trash2 size={14} /> Hapus</button>
          </div>
        </div>
      );
    }
    if (sel?.k === 'blur') return (
      <div className="ve-insp">
        <p className="hint">Mode BLUR aktif — <b>seret di atas video</b> untuk kotak privasi. Aktif sepanjang hasil.</p>
        {tl.blurs.map((b, i) => (
          <div key={b.id} className="ve-rowi" style={{ marginTop: 6 }}>
            <span className="ve-t">Kotak {i + 1} · x{b.x.toFixed(2)} y{b.y.toFixed(2)} w{b.w.toFixed(2)} h{b.h.toFixed(2)}</span>
            <select aria-label={`Kekuatan blur kotak ${i + 1}`} value={b.strength} onChange={(e) => withHist((t) => ({ ...t, blurs: t.blurs.map((x) => (x.id === b.id ? { ...x, strength: Math.max(VEDIT_BLUR_MIN, Math.min(VEDIT_BLUR_MAX, +e.currentTarget.value)) } : x)) }), `bstr:${b.id}`)}>
              {[4, 8, 16, 32, 64].map((s) => <option key={s} value={s}>Kekuatan {s}</option>)}
            </select>
            <button type="button" className="ve-btn dng" aria-label={`Hapus kotak blur ${i + 1}`} onClick={() => withHist((t) => ({ ...t, blurs: t.blurs.filter((x) => x.id !== b.id) }))}><Trash2 size={14} /></button>
          </div>
        ))}
        {!tl.blurs.length && <p className="hint">Belum ada kotak blur.</p>}
      </div>
    );
    if (sel?.k === 'music') return (
      <div className="ve-insp">
        {tl.music ? (
          <>
            <div className="ve-lab2"><span>Musik latar</span><b>{tl.music.name}</b></div>
            <div className="ve-rowi">
              <span className="ve-t">Volume {Math.round(tl.music.volume * 100)}%</span>
              <input type="range" min={0} max={1} step={0.05} value={tl.music.volume} aria-label="Volume musik"
                onChange={(e) => withHist((t) => t.music ? { ...t, music: { ...t.music, volume: +e.currentTarget.value } } : t, 'mvol')} style={{ flex: 1, minWidth: 90 }} />
            </div>
            <label className="ve-rowi" style={{ marginTop: 6 }}>
              <input type="checkbox" checked={tl.music.duck} onChange={(e) => withHist((t) => t.music ? { ...t, music: { ...t.music, duck: e.currentTarget.checked } } : t, 'mduck')} />
              <span className="ve-t">Pelankan suara video saat musik nyala (duck)</span>
            </label>
            {/* R117 — port "fade in/out" OpenReel */}
            <label className="ve-rowi" style={{ marginTop: 6 }}>
              <input type="checkbox" checked={!!tl.music.fade} onChange={(e) => withHist((t) => t.music ? { ...t, music: { ...t.music, fade: e.currentTarget.checked } } : t, 'mfade')} />
              <span className="ve-t">Pudarkan musik di awal & akhir (fade)</span>
            </label>
            <button type="button" className="ve-btn dng" style={{ marginTop: 8 }} onClick={() => withHist((t) => ({ ...t, music: null }))}><Trash2 size={14} /> Lepas musik</button>
          </>
        ) : audioList === null ? (
          <p className="hint">Memuat daftar audio galeri…</p>
        ) : audioList.length === 0 ? (
          <p className="hint">Belum ada media audio di galeri — rekam/impor audio dulu (alat suara), lalu kembali ke sini.</p>
        ) : (
          <div className="ve-list">
            {audioList.map((a) => (
              <button key={a.id} type="button" className="ve-mus" onClick={() => withHist((t) => ({ ...t, music: { name: a.filename, photoId: a.id, volume: 0.7, duck: true } }))}>
                <Music size={14} /> {a.filename}
              </button>
            ))}
          </div>
        )}
      </div>
    );
    if (sel?.k === 'tanda') return (
      <div className="ve-insp">
        <label className="ve-rowi">
          <input type="checkbox" checked={tl.watermark} onChange={(e) => withHist((t) => ({ ...t, watermark: e.currentTarget.checked }), 'wm')} />
          <span className="ve-t">Tanda air di pojok kanan-bawah</span>
        </label>
        {tl.watermark && <input className="ve-inp" style={{ marginTop: 8 }} value={tl.watermarkText} aria-label="Teks tanda air" maxLength={60}
          onChange={(e) => withHist((t) => ({ ...t, watermarkText: e.currentTarget.value }), 'wmt')} />}
      </div>
    );
    return null;
  })();

  const TOOLS: ReadonlyArray<{ id: string; Ic: typeof Scissors; lab: string; on: () => void; act: boolean }> = [
    { id: 'potong', Ic: Scissors, lab: 'Potong', on: () => setSel((s) => (s?.k === 'trim' ? null : { k: 'trim' })), act: selIs('trim') },
    { id: 'teks', Ic: Type, lab: 'Teks', on: addText, act: selIs('text') },
    // R123: alat Takarir kini membuka PANEL (takarir baru + impor SRT + karaoke)
    // — menambah takarir tetap sekali ketuk di lembar Tambah (+).
    { id: 'takarir', Ic: Captions, lab: 'Takarir', on: () => setSel((s) => (s?.k === 'takarir' ? null : { k: 'takarir' })), act: selIs('takarir') },
    { id: 'stiker', Ic: Smile, lab: 'Stiker', on: () => setSel((s) => (s?.k === 'stiker' ? null : { k: 'stiker' })), act: selIs('stiker') },
    { id: 'bentuk', Ic: Shapes, lab: 'Bentuk', on: () => setSel((s) => (s?.k === 'bentuk' ? null : { k: 'bentuk' })), act: selIs('bentuk') },
    { id: 'blur', Ic: Droplet, lab: 'Blur', on: () => setSel((s) => (s?.k === 'blur' ? null : { k: 'blur' })), act: selIs('blur') },
    { id: 'musik', Ic: Music, lab: 'Musik', on: () => setSel((s) => (s?.k === 'music' ? null : { k: 'music' })), act: selIs('music') },
    { id: 'tanda', Ic: Stamp, lab: 'Tanda air', on: () => setSel((s) => (s?.k === 'tanda' ? null : { k: 'tanda' })), act: selIs('tanda') },
  ];

  return (
    <div className="ve">
      {head}

      {/* PRATINJAU — video tersembunyi, kanvas = komposit akhir (WYSIWYG).
          R111: chip waktu ala CapCut menempel di atas pratinjau; tombol putar
          pindah ke kolom kiri linimasa (lihat .ve-gut di bawah). */}
      <div className="ve-stage">
        <video ref={videoRef} src={url ?? undefined} playsInline preload="auto" style={{ display: 'none' }}
          onLoadedData={redraw} onSeeked={redraw} />
        {/* R121 — pratinjau musik: loop, tersinkron putar/jeda/seek pratinjau */}
        <audio ref={musicRef} src={musicUrl ?? undefined} loop preload="auto" />
        <canvas ref={canvasRef} width={pvDims.w} height={pvDims.h} className="ve-cv"
          onPointerDown={pvDown} onPointerMove={pvMove} onPointerUp={pvUp} onPointerCancel={() => { bDragRef.current = null; }} />
        <div className="ve-time" aria-hidden>{fmtDur(curT)}<span className="ve-dim"> / {fmtDur(dur)}</span></div>
        {/* R121 — lencana efek aktif (kecepatan/saringan/volume/musik) */}
        {badges.length > 0 && (
          <div className="ve-badges" aria-hidden>
            {badges.map((b) => <span key={b}>{b}</span>)}
          </div>
        )}
        {blurOn && <span className="ve-hint">Seret di video untuk kotak blur</span>}
      </div>

      {/* strip alat ala CapCut — tombol BULAT ikon + label (R111) */}
      <nav className="ve-tools" role="toolbar" aria-label="Alat studio">
        {TOOLS.map(({ id, Ic, lab, on, act }) => (
          <button key={id} type="button" className={`ve-tb${act ? ' on' : ''}`} onClick={on} aria-pressed={act}>
            <span className="ve-tb-i" aria-hidden><Ic size={17} /></span>
            <span className="ve-tb-t">{lab}</span>
          </button>
        ))}
      </nav>

      {insp}

      {/* LINIMASA — kolom kiri ala CapCut: tombol PUTAR bulat sejajar jalur
          video + tombol TAMBAH (+) di bawahnya; penggaris + 5 jalur + garis tunjuk.
          R111: dua jari di area ini = cubit-zoom. Klik-ganda penggaris = pas-layar. */}
      <div className="ve-tl">
        <div className="ve-gut">
          <i className="sp" />
          <span className="slot v">
            <button type="button" className="ve-play" onClick={togglePlay} aria-label={playing ? 'Jeda' : 'Putar pratinjau'} title="Putar/jeda (Spasi)">{playing ? <Pause size={17} /> : <Play size={17} />}</button>
          </span>
          <span className="slot t">
            <button type="button" className="ve-add" onClick={() => setQuickOpen(true)} aria-label="Tambah elemen (teks, takarir, musik, blur, tanda air)" title="Tambah elemen"><Plus size={16} /></button>
          </span>
          <span className="slot s" />
          <span className="slot c" />
          <span className="slot b" />
          <span className="slot m" />
        </div>
        <div className="ve-scroll" ref={scrollerRef}>
          <div className="ve-cnt" style={{ width: `${tlWpx}px` }}>
            <div className="ve-ruler" role="slider" tabIndex={0} aria-label="Posisi pratinjau" aria-valuemin={0} aria-valuemax={dur} aria-valuenow={curT}
              onPointerDown={ruDown} onPointerMove={ruMove} onPointerUp={ruUp} onPointerCancel={ruUp}
              onDoubleClick={() => setPxpsU(0)} title="Seret untuk menyapu — klik ganda: kembalikan skala pas-layar">
              {ticks.map((t) => <div key={t} className="ve-tick" style={{ left: `${t * pxps}px` }}><span>{fmtDur(t)}</span></div>)}
            </div>

            <div className="ve-row v" onClick={() => setSel({ k: 'trim' })}>
              <div className="ve-vdim" style={{ left: 0, width: `${tl.trim.from * pxps}px` }} />
              <div className="ve-vdim" style={{ left: `${tl.trim.to * pxps}px`, width: `${Math.max(0, dur - tl.trim.to) * pxps}px` }} />
              <div className={`ve-vclip${selIs('trim') ? ' sel' : ''}`} style={{ left: `${tl.trim.from * pxps}px`, width: `${Math.max(10, (tl.trim.to - tl.trim.from) * pxps)}px` }}>
                {/* R111: FILMSTRIP ala CapCut — strip terjangkar ke waktu sumber
                    (digeser potongan, bingkai tetap di detiknya; slot kosong = gelap) */}
                {thumbs.length > 0 && (
                  <div className="ve-fstrip" aria-hidden style={{ left: `${-tl.trim.from * pxps}px`, width: `${dur * pxps}px` }}>
                    {thumbs.map((s, k) => (s ? (
                      <img key={k} src={s} alt="" draggable={false}
                        style={{ left: `${(k * dur * pxps) / thumbs.length}px`, width: `${(dur * pxps) / thumbs.length}px` }} />
                    ) : null))}
                  </div>
                )}
                <span className="ve-vt">{fmtDur(tl.trim.from)}</span>
                <button type="button" className="ve-grip" aria-label="Seret awal potongan" title="Awal potongan"
                  onPointerDown={trimDown('from')} onPointerMove={trimMove} onPointerUp={trimUp} onPointerCancel={trimUp}><GripVertical size={14} /></button>
                <button type="button" className="ve-grip" aria-label="Seret akhir potongan" title="Akhir potongan"
                  onPointerDown={trimDown('to')} onPointerMove={trimMove} onPointerUp={trimUp} onPointerCancel={trimUp}><GripVertical size={14} /></button>
                <span className="ve-vt">{fmtDur(tl.trim.to)}</span>
              </div>
            </div>

            <div className="ve-row t">
              {tl.texts.map((tx) => (
                <div key={tx.id} className={`ve-clip tx${selIs('text', tx.id) ? ' sel' : ''}`}
                  style={{ left: `${tx.from * pxps}px`, width: `${Math.max(10, (tx.to - tx.from) * pxps)}px` }}
                  onPointerDown={clipDown('text', tx.id, 'move')} onPointerMove={clipMove} onPointerUp={clipUp} onPointerCancel={clipUp}>
                  <i className="ve-e l" onPointerDown={clipDown('text', tx.id, 'l')} onPointerMove={clipMove} onPointerUp={clipUp} onPointerCancel={clipUp} />
                  <span className="ve-lab"><Type size={10} aria-hidden /> {tx.text || 'Teks'}</span>
                  <i className="ve-e r" onPointerDown={clipDown('text', tx.id, 'r')} onPointerMove={clipMove} onPointerUp={clipUp} onPointerCancel={clipUp} />
                </div>
              ))}
              {!tl.texts.length && <span className="ve-ghost">Jalur teks</span>}
            </div>

            {/* R122 — JALUR BENTUK (port "shape tools" OpenReel): klip bisa
                diseret/dipanjangkan seperti teks & takarir. */}
            <div className="ve-row s">
              {(tl.shapes ?? []).map((sh) => (
                <div key={sh.id} className={`ve-clip sh${selIs('shape', sh.id) ? ' sel' : ''}`}
                  style={{ left: `${sh.from * pxps}px`, width: `${Math.max(10, (sh.to - sh.from) * pxps)}px` }}
                  onPointerDown={clipDown('shape', sh.id, 'move')} onPointerMove={clipMove} onPointerUp={clipUp} onPointerCancel={clipUp}>
                  <i className="ve-e l" onPointerDown={clipDown('shape', sh.id, 'l')} onPointerMove={clipMove} onPointerUp={clipUp} onPointerCancel={clipUp} />
                  <span className="ve-lab"><Shapes size={10} aria-hidden /> {VEDIT_SHAPES.find((s) => s.key === sh.kind)?.label ?? 'Bentuk'}</span>
                  <i className="ve-e r" onPointerDown={clipDown('shape', sh.id, 'r')} onPointerMove={clipMove} onPointerUp={clipUp} onPointerCancel={clipUp} />
                </div>
              ))}
              {!(tl.shapes ?? []).length && <span className="ve-ghost">Jalur bentuk</span>}
            </div>

            <div className="ve-row c">
              {tl.captions.map((cp) => (
                <div key={cp.id} className={`ve-clip cp${selIs('caption', cp.id) ? ' sel' : ''}`}
                  style={{ left: `${cp.from * pxps}px`, width: `${Math.max(10, (cp.to - cp.from) * pxps)}px` }}
                  onPointerDown={clipDown('caption', cp.id, 'move')} onPointerMove={clipMove} onPointerUp={clipUp} onPointerCancel={clipUp}>
                  <i className="ve-e l" onPointerDown={clipDown('caption', cp.id, 'l')} onPointerMove={clipMove} onPointerUp={clipUp} onPointerCancel={clipUp} />
                  <span className="ve-lab"><Captions size={10} aria-hidden /> {cp.text || 'Takarir'}</span>
                  <i className="ve-e r" onPointerDown={clipDown('caption', cp.id, 'r')} onPointerMove={clipMove} onPointerUp={clipUp} onPointerCancel={clipUp} />
                </div>
              ))}
              {!tl.captions.length && <span className="ve-ghost">Jalur takarir</span>}
            </div>

            <div className="ve-row b" onClick={() => setSel({ k: 'blur' })}>
              {tl.blurs.length
                ? tl.blurs.map((b, i) => <span key={b.id} className="ve-bchip">Blur {i + 1} · {b.strength}</span>)
                : <span className="ve-ghost">Jalur blur — kotak privasi aktif sepanjang hasil</span>}
            </div>

            <div className="ve-row m">
              {tl.music ? (
                <div className={`ve-clip mu${selIs('music') ? ' sel' : ''}`}
                  style={{ left: `${tl.trim.from * pxps}px`, width: `${Math.max(12, (tl.trim.to - tl.trim.from) * pxps)}px` }}
                  onClick={() => setSel({ k: 'music' })}>
                  <span className="ve-lab"><Music size={11} aria-hidden /> {tl.music.name}</span>
                </div>
              ) : <span className="ve-ghost">Jalur musik</span>}
            </div>

            <div className="ve-ph" ref={phRef} aria-hidden><i /></div>
          </div>
        </div>
      </div>

      {/* R111: LEMBAR TAMBAH CEPAT (+) — satu pintu untuk semua jenis elemen */}
      {quickOpen && (
        <div className="ve-quick" onClick={() => setQuickOpen(false)}>
          <div className="ve-quick-in" onClick={(e) => e.stopPropagation()}>
            <div className="ve-sheet-hd">
              <b><Plus size={15} /> Tambah apa?</b>
              <button type="button" className="ve-ib" onClick={() => setQuickOpen(false)} aria-label="Tutup lembar tambah"><X size={16} /></button>
            </div>
            <div className="ve-quick-grid">
              <button type="button" className="ve-qa" onClick={() => { setQuickOpen(false); addText(); }}>
                <span className="ve-qa-i"><Type size={17} /></span><b>Teks</b>
              </button>
              <button type="button" className="ve-qa" onClick={() => { setQuickOpen(false); addCaption(); }}>
                <span className="ve-qa-i"><Captions size={17} /></span><b>Takarir</b>
              </button>
              <button type="button" className="ve-qa" onClick={() => { setQuickOpen(false); setSel({ k: 'stiker' }); }}>
                <span className="ve-qa-i"><Smile size={17} /></span><b>Stiker</b>
              </button>
              <button type="button" className="ve-qa" onClick={() => { setQuickOpen(false); setSel({ k: 'bentuk' }); }}>
                <span className="ve-qa-i"><Shapes size={17} /></span><b>Bentuk</b>
              </button>
              <button type="button" className="ve-qa" onClick={() => { setQuickOpen(false); setSel({ k: 'music' }); }}>
                <span className="ve-qa-i"><Music size={17} /></span><b>Musik latar</b>
              </button>
              <button type="button" className="ve-qa" onClick={() => { setQuickOpen(false); setSel({ k: 'blur' }); }}>
                <span className="ve-qa-i"><Droplet size={17} /></span><b>Blur privasi</b>
              </button>
              <button type="button" className="ve-qa" onClick={() => { setQuickOpen(false); setSel({ k: 'tanda' }); }}>
                <span className="ve-qa-i"><Stamp size={17} /></span><b>Tanda air</b>
              </button>
            </div>
            {overlaysFull && <p className="hint" role="status">Maksimal {VEDIT_MAX_OVERLAYS} overlay gabungan — hapus yang tak perlu dulu.</p>}
            <p className="hint" style={{ marginTop: 8 }}>Elemen baru muncul di garis tunjuk — geser bloknya untuk memindah.</p>
          </div>
        </div>
      )}

      {/* LEMBAR EKSPOR — pilih tempat render (fase 1 HP / fase 2 antrean server) */}
      {expOpen && (
        <div className="ve-sheet" onClick={() => { if (!busy) setExpOpen(false); }}>
          <div className="ve-sheet-in" onClick={(e) => e.stopPropagation()}>
            <div className="ve-sheet-hd">
              <b><Download size={15} /> Ekspor — pilih tempat render</b>
              <button type="button" className="ve-ib" onClick={() => { if (!busy) setExpOpen(false); }} aria-label="Tutup lembar ekspor"><X size={16} /></button>
            </div>
            {guard && !guard.ok && <p className="err-text" role="alert">{guard.error}</p>}
            <div className="ve-tgts">
              <div className="ve-tgt">
                <b><Smartphone size={15} /> Render di HP ini</b>
                {/* R117 — port "quality presets" OpenReel */}
                <div className="ve-lab2"><span>Kualitas hasil</span><b>{EXPORT_PRESETS[expPreset].label}</b></div>
                <div className="ve-spd" role="group" aria-label="Preset kualitas hasil">
                  {(Object.keys(EXPORT_PRESETS) as Array<keyof typeof EXPORT_PRESETS>).map((k) => (
                    <button key={k} type="button" className={`ve-spd-b${expPreset === k ? ' on' : ''}`} onClick={() => setExpPreset(k)} aria-pressed={expPreset === k}>
                      {k === 'auto' ? 'Auto' : EXPORT_PRESETS[k].label}
                    </button>
                  ))}
                </div>
                {/* R120 — port "canvas format" OpenReel: rasio kanvas hasil */}
                <div className="ve-lab2"><span>Rasio hasil</span><b>{expRatio === '1:1' ? 'Kotak 1:1' : expRatio === '9:16' ? 'Tegak 9:16' : 'Asli'}</b></div>
                <div className="ve-spd" role="group" aria-label="Rasio hasil">
                  {([['', 'Asli'], ['1:1', '1:1'], ['9:16', '9:16']] as const).map(([k, lab]) => (
                    <button key={k || 'asli'} type="button" className={`ve-spd-b${expRatio === k ? ' on' : ''}`} onClick={() => setExpRatio(k)} aria-pressed={expRatio === k}>{lab}</button>
                  ))}
                </div>
                {/* R122 — port "background generator (solid colors)" OpenReel:
                    warna bar letterbox hasil (berlaku saat rasio ≠ Asli).
                    R123 — port "background gradients": dua gradasi baru. */}
                <div className="ve-lab2"><span>Latar hasil</span><b>{EXPORT_BGS.find(([h]) => h === expBg)?.[1] ?? 'Hitam'}</b></div>
                <div className="ve-spd" role="group" aria-label="Latar hasil">
                  {EXPORT_BGS.map(([hex, lab]) => (
                    <button key={hex} type="button" className={`ve-spd-b${expBg === hex ? ' on' : ''}`} onClick={() => setExpBg(hex)} aria-pressed={expBg === hex}>
                      {hex === 'g-biru' && <i className="ve-grad" style={{ background: 'linear-gradient(135deg,#0b2545,#8ecae6)' }} aria-hidden />}
                      {hex === 'g-senja' && <i className="ve-grad" style={{ background: 'linear-gradient(135deg,#ff9e00,#ff5d8f)' }} aria-hidden />}
                      {lab}
                    </button>
                  ))}
                </div>
                <p className="hint">Langsung jadi, offline bisa. ± {fmtDur(veditOutSec(tl))}, layar tetap menyala. Hasil: salinan _studio.</p>
                <button type="button" className="ve-btn pri" disabled={busy || !guard?.ok} onClick={doRenderClient}>
                  {busy ? 'Merender…' : 'Mulai render di perangkat'}
                </button>
                {busy && pct != null && (
                  <>
                    <div className="meter" role="progressbar" aria-valuenow={pct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres render"><div style={{ width: `${pct}%` }} /></div>
                    <p className="hint">{stage} {pct}% — jangan tutup layar ini.</p>
                  </>
                )}
                {busy && <button type="button" className="ve-btn dng" onClick={() => abortRef.current?.abort()}>Batalkan</button>}
                {err && <p className="err-text" role="alert">{err}</p>}
              </div>
              <div className="ve-tgt">
                <b><Server size={15} /> Render di server (antrean)</b>
                <p className="hint">Job diproses node sekolah saat online — HP tak pernah bicara langsung ke sekolah.</p>
                {nodes === null ? <p className="hint">Memuat daftar node…</p> : (
                  <div className="ve-nodes">
                    {nodes.length === 0 && <p className="hint">Belum ada node terdaftar — job tetap bisa masuk antrean dan diproses begitu node pertama online (fase 2).</p>}
                    {nodes.map((n) => (
                      <span key={n.id} className={`ve-node ${n.online ? 'on' : 'off'}`}>
                        <i className="ve-dot" /> {n.label} · {n.online ? 'online' : 'offline'}
                      </span>
                    ))}
                    {nodes.length > 0 && <p className="hint">{nodesOnline} dari {nodes.length} node online.</p>}
                  </div>
                )}
                {job ? (
                  <div className="ve-job">
                    <p className="hint">Job <b>{job.id.slice(0, 8)}</b> — status: <b>{JOB_LABEL[job.status]}</b>{job.error ? ` — ${job.error}` : ''}</p>
                    {job.status === 'queued' && (
                      <button type="button" className="ve-btn dng" onClick={async () => { try { await api.veditJobCancel(job.id); setJob({ ...job, status: 'cancelled' }); } catch (e) { setJobErr(e instanceof Error ? e.message : 'Gagal membatalkan.'); } }}>Batalkan antrean</button>
                    )}
                    {job.status === 'done' && job.resultPhotoId && <p className="hint">Hasil tersimpan sebagai media baru di galeri.</p>}
                  </div>
                ) : (
                  <button type="button" className="ve-btn" disabled={!guard?.ok} onClick={doEnqueue}>Masukkan ke antrean render server</button>
                )}
                {jobErr && <p className="err-text" role="alert">{jobErr}</p>}
              </div>
            </div>
            {/* R123 — SIMPAN/BUKA PROYEK (port "project sharing" OpenReel): berkas
                .json kecil berisi seluruh suntingan; dibuka lagi di video ini. */}
            <div className="ve-lab2" style={{ marginTop: 12 }}>
              <span><Save size={13} aria-hidden /> Proyek</span>
              <b>berkas .json</b>
            </div>
            <div className="ve-rowi">
              <button type="button" className="ve-btn" disabled={busy} onClick={saveProject}><Save size={14} /> Simpan proyek</button>
              <button type="button" className="ve-btn" disabled={busy} onClick={() => projInputRef.current?.click()}><FolderOpen size={14} /> Buka proyek…</button>
              <input ref={projInputRef} type="file" accept=".json,application/json" style={{ display: 'none' }} aria-label="Buka berkas proyek" onChange={openProject} />
            </div>
            <p className="hint" style={{ marginTop: 6 }}>Berkas kecil berisi seluruh suntingan — bisa dibuka lagi kapan saja di video yang sama.</p>
            <p className="hint" style={{ marginTop: 10 }}>Video asli tak berubah — hasil = salinan baru _studio.</p>
          </div>
        </div>
      )}
    </div>
  );
}

export type { VeditText, VeditTimeline };
