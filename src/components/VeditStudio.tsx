// R110 — STUDIO VIDEO TAMPILAN ALA CAPCUT: LAYAR PENUH + LINIMASA VISUAL.
// Keluhan lapangan: "kok tampilannya nggak kayak CapCut? bayangan saya ada
// menu editor video sendiri — ada TIMELINE." Jawaban jujur: repo yang pernah
// diteliti MEMANG punya (OpenCut = klon CapCut; openreel = linimasa; Remotion
// = kode, tanpa GUI) — dan mesin R109 sudah tepat, hanya kulitnya formulir.
// R110 mengganti kulitnya, mesin & kontrak TIDAK disentuh:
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
  Captions, ChevronLeft, Download, Droplet, Film, GripVertical, Music, Pause, Play,
  Scissors, Server, Smartphone, Stamp, Trash2, Type, Undo2, X,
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
import { drawVeditFrame } from '../lib/vedit-overlay';
import { loadMediaBlob, renderVeditOnDevice, enqueueVeditRender } from '../lib/vedit-render';
import { api, type VeditJobInfo, type VeditNodeInfo } from '../lib/api';
import {
  defaultVeditTimeline, validateVeditTimeline, VEDIT_BLUR_MAX, VEDIT_BLUR_MIN, VEDIT_TEXT_POS,
  VEDIT_MAX_OVERLAYS, VEDIT_TL_MIN_CLIP, VEDIT_TL_MIN_PXPS, VEDIT_TL_SNAP_PX,
  veMoveClip, veResizeClip, veSnap, veTickStep,
  type VeditText, type VeditTextPos, type VeditTimeline,
} from '../../shared/vedit';
import type { PhotoRec } from '../lib/types';

const JOB_LABEL: Record<VeditJobInfo['status'], string> = {
  queued: 'menunggu node (antrean)', claimed: 'diambil node', running: 'sedang dirender di server',
  done: 'selesai', failed: 'gagal', cancelled: 'dibatalkan',
};

const uid = () => Math.random().toString(36).slice(2, 10);

/** Yang sedang dipilih di linimasa / strip alat → menentukan panel sunting. */
type Sel =
  | { k: 'trim' }
  | { k: 'text'; id: string }
  | { k: 'caption'; id: string }
  | { k: 'blur' }
  | { k: 'music' }
  | { k: 'tanda' };

/** Seretan aktif di linimasa (penggaris / pegangan potong / badan & tepi klip). */
type TlDrag =
  | { kind: 'scrub'; left: number; x0: number; t: number }
  | { kind: 'trim'; edge: 'from' | 'to'; v0: number; x0: number; moved: boolean }
  | {
    kind: 'clip'; ck: 'text' | 'caption'; id: string; edge: 'move' | 'l' | 'r';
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
  const [histN, setHistN] = useState(0);     // jumlah langkah yang bisa diurungkan
  const [tlW, setTlW] = useState(0);        // lebar area linimasa (diukur)
  // jalur server (fase 2)
  const [nodes, setNodes] = useState<VeditNodeInfo[] | null>(null);
  const [job, setJob] = useState<VeditJobInfo | null>(null);
  const [jobErr, setJobErr] = useState('');
  // musik
  const [audioList, setAudioList] = useState<PhotoRec[] | null>(null);

  const videoRef = useRef<HTMLVideoElement | null>(null);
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
  const histMetaRef = useRef({ key: '', at: 0 });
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
  const pxps = useMemo(() => (tlW > 0 ? Math.max(VEDIT_TL_MIN_PXPS, tlW / dur) : VEDIT_TL_MIN_PXPS), [tlW, dur]);
  pxpsRef.current = pxps;
  const tlWpx = Math.max(tlW, dur * pxps);            // lebar isi (menggulir bila perlu)
  const step = useMemo(() => veTickStep(pxps), [pxps]);
  const ticks = useMemo(() => {
    const arr: number[] = [];
    for (let t = 0; t <= dur + 1e-6; t += step) arr.push(Math.min(dur, Math.round(t * 1000) / 1000));
    return arr;
  }, [dur, step]);

  // ---- pratinjau: SATU jalur lukis dengan render final (WYSIWYG) ----
  const pvDims = useMemo(() => {
    if (!meta) return { w: 720, h: 720 };
    const k = Math.min(1, 720 / Math.max(meta.w, meta.h));
    return { w: Math.max(2, Math.round(meta.w * k)) & ~1, h: Math.max(2, Math.round(meta.h * k)) & ~1 };
  }, [meta]);
  const redraw = () => {
    const v = videoRef.current, cv = canvasRef.current, ctx = cv?.getContext('2d');
    if (!v || !cv || !ctx || !tl || !meta || v.readyState < 2) return; // frame belum siap → lewati
    drawVeditFrame(ctx, v, meta.w, meta.h, tl, v.currentTime, pvDims, cv);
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
  const seekTo = (t: number) => {
    const v = videoRef.current;
    if (!v || !meta) return;
    const t2 = Math.max(0, Math.min(meta.duration - 0.05, t));
    try { v.currentTime = t2; } catch { /* */ }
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
        if (v.currentTime >= tl.trim.to - 0.04) { v.pause(); setPlaying(false); v.removeEventListener('timeupdate', onTime); }
      };
      v.addEventListener('timeupdate', onTime);
    } else { v.pause(); setPlaying(false); }
  };

  // ---- daftar musik (media audio galeri) + status job/nodes (lembar Ekspor) ----
  useEffect(() => {
    if (sel?.k !== 'music' || audioList) return;
    listPhotos(p.accountId).then((all) => {
      setAudioList(all.filter((x) => x.kind === 'audio' && !x.archived).slice(0, 60));
    }).catch(() => setAudioList([]));
  }, [sel, audioList, p.accountId]);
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

  // ---- pengeditan timeline + URUNGKAN ----
  const patchTl = (fn: (t: VeditTimeline) => VeditTimeline) => setTl((t) => (t ? fn(t) : t));
  const pushHist = (key = '') => {
    if (!tl) return;
    const now = performance.now();
    if (key && histMetaRef.current.key === key && now - histMetaRef.current.at < 1500) return; // ketikan/slider = satu langkah per ±1,5 dtk
    histMetaRef.current = { key, at: now };
    histRef.current.push(tl);
    if (histRef.current.length > 40) histRef.current.shift();
    setHistN(histRef.current.length);
  };
  const withHist = (fn: (t: VeditTimeline) => VeditTimeline, key = '') => { pushHist(key); patchTl(fn); };
  const undo = () => {
    const prev = histRef.current.pop();
    setHistN(histRef.current.length);
    histMetaRef.current = { key: '', at: 0 };
    if (!prev) { toast('Tidak ada lagi yang bisa diurungkan.'); return; }
    setTl(prev);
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
  const overlaysFull = (tl ? tl.texts.length + tl.captions.length + tl.blurs.length : 0) >= VEDIT_MAX_OVERLAYS;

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

  // ---- seretan linimasa: penggaris (scrub), pegangan potong, klip teks/takarir ----
  const snapCands = (): number[] => {
    if (!tl) return [0, dur];
    return [0, dur, tl.trim.from, tl.trim.to, curT,
      ...tl.texts.flatMap((x) => [x.from, x.to]), ...tl.captions.flatMap((x) => [x.from, x.to])];
  };
  const ruDown = (e: React.PointerEvent) => {
    if (!meta) return;
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
    const v = videoRef.current;
    if (v && !v.paused) { v.pause(); setPlaying(false); }
    tlDragRef.current = { kind: 'scrub', left: e.currentTarget.getBoundingClientRect().left, x0: e.clientX, t: curT };
    ruMove(e); // ketuk penggaris = langsung lompat ke situ
  };
  const ruMove = (e: React.PointerEvent) => {
    const d = tlDragRef.current;
    if (!d || d.kind !== 'scrub' || !meta) return;
    d.t = Math.max(0, Math.min(meta.duration, (e.clientX - d.left) / pxps));
    scrubTo(d.t);
  };
  const ruUp = () => {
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
  const clipDown = (ck: 'text' | 'caption', id: string, edge: 'move' | 'l' | 'r') => (e: React.PointerEvent) => {
    if (!tl) return;
    e.stopPropagation(); e.preventDefault();
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
    const it = ck === 'text' ? tl.texts.find((x) => x.id === id) : tl.captions.find((x) => x.id === id);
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
      : { ...t, captions: t.captions.map((x) => (x.id === id ? { ...x, from: w.from, to: w.to } : x)) });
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
        <b>Studio video <InfoDot title="Studio video" text={'Editor video layar penuh ala CapCut, TANPA langganan dan tanpa tanda air pihak ketiga: linimasa di bawah bisa diseret — geser badan klip teks/takarir untuk memindah, seret tepinya untuk memanjang, pegangan putih di jalur video untuk memotong, garis tunjuk merah untuk melompat waktu, penggaris untuk menyapu. Kotak BLUR privasi aktif sepanjang hasil. Render di HP ini (langsung jadi, offline pun bisa) atau masuk antrean render server yayasan (fase 2 — node sekolah). Video asli tidak pernah berubah: hasil = salinan baru berakhiran _studio yang ikut antre unggah.'} /></b>
        <span className="ve-fname">{p.filename}</span>
      </div>
      <button type="button" className="ve-ib" onClick={undo} disabled={histN === 0} aria-label="Urungkan perubahan" title="Urungkan"><Undo2 size={17} /></button>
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

  // ---- panel sunting mengikuti pilihan di linimasa / strip alat ----
  const insp = (() => {
    if (sel?.k === 'trim') return (
      <div className="ve-insp">
        <div className="ve-lab2"><span>Potongan (awal → akhir)</span><b>{fmtDur(tl.trim.from)} – {fmtDur(tl.trim.to)} · panjang {fmtDur(durSpan)}</b></div>
        <p className="hint">Seret pegangan putih di jalur VIDEO untuk memotong — atau set ke posisi garis tunjuk sekarang:</p>
        <div className="ve-rowi">
          <button type="button" className="ve-btn" onClick={() => withHist((t) => {
            const nv = Math.max(0, Math.min(meta?.duration ?? curT, curT));
            const from = Math.max(0, Math.min(nv, t.trim.to - 1));
            return { ...t, trim: { from, to: t.trim.to } };
          }, 'trim')}>Jadikan awal di sini</button>
          <button type="button" className="ve-btn" onClick={() => withHist((t) => {
            const nv = Math.max(0, Math.min(meta?.duration ?? curT, curT));
            const to = Math.min(meta?.duration ?? nv, Math.max(nv, t.trim.from + 1));
            return { ...t, trim: { from: t.trim.from, to } };
          }, 'trim')}>Jadikan akhir di sini</button>
        </div>
      </div>
    );
    if (sel?.k === 'text') {
      const tx = tl.texts.find((x) => x.id === sel.id);
      if (!tx) return null;
      return (
        <div className="ve-insp">
          <input className="ve-inp" value={tx.text} autoFocus aria-label="Isi teks" maxLength={200}
            onChange={(e) => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, text: e.currentTarget.value.slice(0, 200) } : x)) }), `text:${tx.id}`)} />
          <div className="ve-rowi" style={{ marginTop: 8 }}>
            <select aria-label="Posisi teks" value={tx.pos} onChange={(e) => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, pos: e.currentTarget.value as VeditTextPos } : x)) }), `tpos:${tx.id}`)}>
              {VEDIT_TEXT_POS.map((pp) => <option key={pp} value={pp}>{pp}</option>)}
            </select>
            <input type="color" value={tx.color} aria-label="Warna teks" onChange={(e) => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, color: e.currentTarget.value } : x)) }), `tcol:${tx.id}`)} style={{ width: 42, height: 36 }} />
            <input type="range" min={0.03} max={0.14} step={0.005} value={tx.size} aria-label="Ukuran teks"
              onChange={(e) => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, size: +e.currentTarget.value } : x)) }), `tsz:${tx.id}`)} style={{ flex: 1, minWidth: 90 }} />
          </div>
          <div className="ve-lab2"><span>Muncul</span><b>{fmtDur(tx.from)} – {fmtDur(tx.to)}</b></div>
          <div className="ve-rowi">
            <button type="button" className="ve-btn" onClick={() => withHist((t) => {
              const len = Math.max(VEDIT_TL_MIN_CLIP, tx.to - tx.from);
              const f = Math.max(0, Math.min(curT, Math.max(0, dur - len)));
              return { ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, from: f, to: Math.min(dur, f + len) } : x)) };
            })}>Pindahkan ke garis tunjuk</button>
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
          <div className="ve-lab2"><span>Muncul</span><b>{fmtDur(cp.from)} – {fmtDur(cp.to)}</b></div>
          <div className="ve-rowi">
            <button type="button" className="ve-btn" onClick={() => withHist((t) => {
              const len = Math.max(VEDIT_TL_MIN_CLIP, cp.to - cp.from);
              const f = Math.max(0, Math.min(curT, Math.max(0, dur - len)));
              return { ...t, captions: t.captions.map((x) => (x.id === cp.id ? { ...x, from: f, to: Math.min(dur, f + len) } : x)) };
            })}>Pindahkan ke garis tunjuk</button>
            <button type="button" className="ve-btn dng" onClick={() => { withHist((t) => ({ ...t, captions: t.captions.filter((x) => x.id !== cp.id) })); setSel(null); }}><Trash2 size={14} /> Hapus</button>
          </div>
        </div>
      );
    }
    if (sel?.k === 'blur') return (
      <div className="ve-insp">
        <p className="hint">Mode BLUR aktif — <b>seret di atas video</b> untuk membuat kotak. Kotak aktif SEPANJANG hasil (privasi anak tidak boleh bolong di detik tertentu).</p>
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
              <span className="ve-t">Kecilkan suara asli video saat musik nyala (duck)</span>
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
          <span className="ve-t">Tanda air yayasan di pojok kanan-bawah</span>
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
    { id: 'takarir', Ic: Captions, lab: 'Takarir', on: addCaption, act: selIs('caption') },
    { id: 'blur', Ic: Droplet, lab: 'Blur', on: () => setSel((s) => (s?.k === 'blur' ? null : { k: 'blur' })), act: selIs('blur') },
    { id: 'musik', Ic: Music, lab: 'Musik', on: () => setSel((s) => (s?.k === 'music' ? null : { k: 'music' })), act: selIs('music') },
    { id: 'tanda', Ic: Stamp, lab: 'Tanda air', on: () => setSel((s) => (s?.k === 'tanda' ? null : { k: 'tanda' })), act: selIs('tanda') },
  ];

  return (
    <div className="ve">
      {head}

      {/* PRATINJAU — video tersembunyi, kanvas = komposit akhir (WYSIWYG) */}
      <div className="ve-stage">
        <video ref={videoRef} src={url ?? undefined} playsInline preload="auto" style={{ display: 'none' }}
          onLoadedData={redraw} onSeeked={redraw} />
        <canvas ref={canvasRef} width={pvDims.w} height={pvDims.h} className="ve-cv"
          onPointerDown={pvDown} onPointerMove={pvMove} onPointerUp={pvUp} onPointerCancel={() => { bDragRef.current = null; }} />
        {blurOn && <span className="ve-hint">Seret di atas video untuk membuat kotak blur privasi</span>}
      </div>

      <div className="ve-ctl">
        <button type="button" className="ve-ib" onClick={togglePlay} aria-label={playing ? 'Jeda' : 'Putar pratinjau'}>{playing ? <Pause size={17} /> : <Play size={17} />}</button>
        <span className="ve-t">{fmtDur(curT)}</span>
        <span className="ve-t ve-dim">/ {fmtDur(dur)}</span>
      </div>

      {/* strip alat ala CapCut */}
      <nav className="ve-tools" role="toolbar" aria-label="Alat studio">
        {TOOLS.map(({ id, Ic, lab, on, act }) => (
          <button key={id} type="button" className={`ve-tb${act ? ' on' : ''}`} onClick={on} aria-pressed={act}>
            <Ic size={16} aria-hidden /> {lab}
          </button>
        ))}
      </nav>

      {insp}

      {/* LINIMASA — penggaris + 5 jalur + garis tunjuk */}
      <div className="ve-tl">
        <div className="ve-gut" aria-hidden>
          <i className="sp" />
          <span className="gv"><Film size={13} /></span>
          <span className="gt"><Type size={13} /></span>
          <span className="gt"><Captions size={13} /></span>
          <span className="gb"><Droplet size={13} /></span>
          <span className="gm"><Music size={13} /></span>
        </div>
        <div className="ve-scroll" ref={scrollerRef}>
          <div className="ve-cnt" style={{ width: `${tlWpx}px` }}>
            <div className="ve-ruler" role="slider" tabIndex={0} aria-label="Posisi pratinjau" aria-valuemin={0} aria-valuemax={dur} aria-valuenow={curT}
              onPointerDown={ruDown} onPointerMove={ruMove} onPointerUp={ruUp} onPointerCancel={ruUp}>
              {ticks.map((t) => <div key={t} className="ve-tick" style={{ left: `${t * pxps}px` }}><span>{fmtDur(t)}</span></div>)}
            </div>

            <div className="ve-row v" onClick={() => setSel({ k: 'trim' })}>
              <div className="ve-vdim" style={{ left: 0, width: `${tl.trim.from * pxps}px` }} />
              <div className="ve-vdim" style={{ left: `${tl.trim.to * pxps}px`, width: `${Math.max(0, dur - tl.trim.to) * pxps}px` }} />
              <div className={`ve-vclip${selIs('trim') ? ' sel' : ''}`} style={{ left: `${tl.trim.from * pxps}px`, width: `${Math.max(10, (tl.trim.to - tl.trim.from) * pxps)}px` }}>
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
                  <span className="ve-lab">{tx.text || 'Teks'}</span>
                  <i className="ve-e r" onPointerDown={clipDown('text', tx.id, 'r')} onPointerMove={clipMove} onPointerUp={clipUp} onPointerCancel={clipUp} />
                </div>
              ))}
              {!tl.texts.length && <span className="ve-ghost">Jalur teks — alat Teks menambah di garis tunjuk</span>}
            </div>

            <div className="ve-row c">
              {tl.captions.map((cp) => (
                <div key={cp.id} className={`ve-clip cp${selIs('caption', cp.id) ? ' sel' : ''}`}
                  style={{ left: `${cp.from * pxps}px`, width: `${Math.max(10, (cp.to - cp.from) * pxps)}px` }}
                  onPointerDown={clipDown('caption', cp.id, 'move')} onPointerMove={clipMove} onPointerUp={clipUp} onPointerCancel={clipUp}>
                  <i className="ve-e l" onPointerDown={clipDown('caption', cp.id, 'l')} onPointerMove={clipMove} onPointerUp={clipUp} onPointerCancel={clipUp} />
                  <span className="ve-lab">{cp.text || 'Takarir'}</span>
                  <i className="ve-e r" onPointerDown={clipDown('caption', cp.id, 'r')} onPointerMove={clipMove} onPointerUp={clipUp} onPointerCancel={clipUp} />
                </div>
              ))}
              {!tl.captions.length && <span className="ve-ghost">Jalur takarir — alat Takarir menambah di garis tunjuk</span>}
            </div>

            <div className="ve-row b" onClick={() => setSel({ k: 'blur' })}>
              {tl.blurs.length
                ? tl.blurs.map((b, i) => <span key={b.id} className="ve-bchip">Blur {i + 1} · {b.strength}</span>)
                : <span className="ve-ghost">Kotak blur privasi aktif SEPANJANG hasil — alat Blur, seret di video</span>}
            </div>

            <div className="ve-row m">
              {tl.music ? (
                <div className={`ve-clip mu${selIs('music') ? ' sel' : ''}`}
                  style={{ left: `${tl.trim.from * pxps}px`, width: `${Math.max(12, (tl.trim.to - tl.trim.from) * pxps)}px` }}
                  onClick={() => setSel({ k: 'music' })}>
                  <span className="ve-lab"><Music size={11} aria-hidden /> {tl.music.name}</span>
                </div>
              ) : <span className="ve-ghost">Jalur musik — alat Musik memakai audio galeri anak</span>}
            </div>

            <div className="ve-ph" ref={phRef} aria-hidden><i /></div>
          </div>
        </div>
      </div>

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
                <p className="hint">Langsung jadi sekarang, offline pun bisa. Proses ± {fmtDur(durSpan)}, layar harus tetap menyala. Hasil: salinan baru _studio (MP4/WebM mengikuti perangkat).</p>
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
                <p className="hint">Timeline dikirim ke antrean; node sekolah (ThinkPad / ThinkCentre / PC media) menariknya lewat koneksi keluar saat hidup — HP tidak pernah bicara langsung ke sekolah.</p>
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
            <p className="hint" style={{ marginTop: 10 }}>Video asli tidak pernah berubah — hasil selalu SALINAN BARU berakhiran _studio yang ikut antre unggah.</p>
          </div>
        </div>
      )}
    </div>
  );
}

export type { VeditText, VeditTimeline };
