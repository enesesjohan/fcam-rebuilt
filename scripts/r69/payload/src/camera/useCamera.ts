import { RefObject, useCallback, useEffect, useRef, useState } from 'react';
import { pickRecorderMime, mimeBase } from './recorder';
import { tierSpec, videoSpec, videoMaxRecMs, VIDEO_AUDIO_BPS } from '../lib/compression';
import { cropRect, drawWatermark } from './promode';
import { isLowEndDevice } from '../lib/perf'; // R69: mulai 720p di HP lemah
import type { AspectOpt } from '../lib/settings';

export type CamStatus = 'starting' | 'live' | 'paused' | 'denied' | 'unavailable' | 'busy' | 'unsupported' | 'error';
export type CamMode = 'photo' | 'video';

export interface ZoomRange { min: number; max: number; step: number }
export interface NumRange { min: number; max: number; step: number }

/** Kemampuan perangkat yang relevan untuk Mode PRO (dibaca jujur dari getCapabilities). */
export interface CamCaps {
  torch: boolean;
  zoom: NumRange | null;
  focusModes: string[];
  focusDistance: NumRange | null;
  exposureModes: string[];
  ev: NumRange | null;      // exposureCompensation
  iso: NumRange | null;
  wbModes: string[];
  wbK: NumRange | null;     // colorTemperature (Kelvin)
}

/** Hasil permintaan kendali — diverifikasi ulang dari perangkat (jujur, bukan asal teriak "ok"). */
export type ApplyResult = 'unsupported' | 'applied' | 'rejected';
export type ProKey = 'ev' | 'iso' | 'wb' | 'focus';

function canvasBlob(c: HTMLCanvasElement, q: number): Promise<Blob> {
  return new Promise((res, rej) => c.toBlob((b) => (b ? res(b) : rej(new Error('encode'))), 'image/jpeg', q));
}

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));
// R40: batas rekam DINAMIS (videoMaxRecMs) — plafon 3 menit ATAU batas aman 78 MB,
// mana yang lebih pendek, sesuai profil video + tier workspace.

function numRange(v: unknown): NumRange | null {
  if (!v || typeof v !== 'object') return null;
  const r = v as { min?: unknown; max?: unknown; step?: unknown };
  const min = typeof r.min === 'number' ? r.min : null;
  const max = typeof r.max === 'number' ? r.max : null;
  if (min == null || max == null || max <= min) return null;
  const step = typeof r.step === 'number' && r.step > 0 ? r.step : (max - min) / 100;
  return { min, max, step };
}

function strArr(v: unknown): string[] {
  return Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string') : [];
}

/** Baca kemampuan trek kamera secara defensif (Safari iOS sering kosong — itu jujur dilaporkan). */
export function parseCaps(raw: unknown): CamCaps {
  const c = (raw ?? {}) as Record<string, unknown>;
  return {
    torch: c.torch === true,
    zoom: numRange(c.zoom),
    focusModes: strArr(c.focusMode),
    focusDistance: numRange(c.focusDistance),
    exposureModes: strArr(c.exposureMode),
    ev: numRange(c.exposureCompensation),
    iso: numRange(c.iso),
    wbModes: strArr(c.whiteBalanceMode),
    wbK: numRange(c.colorTemperature),
  };
}

export function useCamera(videoRef: RefObject<HTMLVideoElement>, initialFacing: 'environment' | 'user') {
  const [facing, setFacing] = useState(initialFacing);
  const [mode, setMode] = useState<CamMode>('photo');
  const [status, setStatus] = useState<CamStatus>('starting');
  const [info, setInfo] = useState('');
  const [torchOk, setTorchOk] = useState(false);
  const [torchOn, setTorchOn] = useState(false);
  const [nonce, setNonce] = useState(0);
  const [recording, setRecording] = useState(false);
  const [recMs, setRecMs] = useState(0);
  const [zoom, setZoomState] = useState(1);
  const [zoomRange, setZoomRangeState] = useState<ZoomRange | null>(null);
  const [focusOk, setFocusOk] = useState(false);
  const [caps, setCaps] = useState<CamCaps | null>(null);
  /** Nilai aktual terakhir yang dikonfirmasi perangkat (untuk label jujur di panel). */
  const [proActual, setProActual] = useState<{ ev: number | null; iso: number | null; wbK: number | null; focusDist: number | null } | null>(null);
  const stream = useRef<MediaStream | null>(null);
  const rec = useRef<MediaRecorder | null>(null);
  const chunks = useRef<Blob[]>([]);
  const stopResolve = useRef<((b: Blob) => void) | null>(null);
  const autoStop = useRef<number>(0);
  const recTicker = useRef<number>(0);
  const recStart = useRef<number>(0);
  // R69: jam rekam di REF — dulu setState 250ms selama merekam me-render ulang
  // SELURUH layar kamera 4x/dtk tepat saat perekaman paling berat. RecClock
  // (di CameraScreen) kini membaca ref ini; state recMs hanya awal/akhir.
  const recMsRef = useRef(0);
  const zoomRangeRef = useRef<ZoomRange | null>(null);
  // R56: mode rekam suara — kamera dimatikan total (trek distop, hemat baterai),
  // sumber daya dialihkan ke perekaman suara; hidup lagi via unsuspend().
  const suspended = useRef(false);

  const setZoomRange = (zr: ZoomRange | null) => { zoomRangeRef.current = zr; setZoomRangeState(zr); };

  const stop = useCallback(() => {
    stream.current?.getTracks().forEach((t) => t.stop());
    stream.current = null;
    if (videoRef.current) videoRef.current.srcObject = null;
  }, [videoRef]);

  const stopRec = useCallback(() => new Promise<Blob>((resolve) => {
    const r = rec.current;
    window.clearTimeout(autoStop.current);
    window.clearInterval(recTicker.current);
    if (!r || r.state === 'inactive') { setRecording(false); resolve(new Blob()); return; }
    stopResolve.current = resolve;
    try { r.stop(); } catch { setRecording(false); resolve(new Blob()); }
  }), []);

  const discardRec = useCallback(() => {
    const r = rec.current;
    if (!r) return;
    stopResolve.current = null;
    window.clearTimeout(autoStop.current);
    window.clearInterval(recTicker.current);
    try { r.stop(); } catch { /* */ }
    rec.current = null;
    chunks.current = [];
    setRecording(false);
    setRecMs(0);
  }, []);

  /** Baca ulang nilai aktual EV/ISO/WB/fokus dari perangkat. */
  const refreshProActual = useCallback(() => {
    const t = stream.current?.getVideoTracks()[0];
    if (!t) return;
    try {
      const s = t.getSettings() as Record<string, unknown>;
      setProActual({
        ev: typeof s.exposureCompensation === 'number' ? s.exposureCompensation : null,
        iso: typeof s.iso === 'number' ? s.iso : null,
        wbK: typeof s.colorTemperature === 'number' ? s.colorTemperature : null,
        focusDist: typeof s.focusDistance === 'number' ? s.focusDistance : null,
      });
    } catch { /* abaikan */ }
  }, []);

  useEffect(() => {
    let cancelled = false;

    async function gum(c: MediaStreamConstraints, retry = true): Promise<MediaStream> {
      try {
        return await navigator.mediaDevices.getUserMedia(c);
      } catch (e: any) {
        if (retry && (e?.name === 'NotReadableError' || e?.name === 'AbortError')) {
          await sleep(600);
          return gum(c, false);
        }
        throw e;
      }
    }

    async function start() {
      discardRec();
      stop(); setStatus('starting'); setTorchOn(false); setCaps(null); setProActual(null);
      if (!navigator.mediaDevices?.getUserMedia || !window.isSecureContext) { setStatus('unsupported'); return; }
      // R69: HP lemah (RAM kecil / core CPU sedikit) memulai pratinjau di 720p
      // supaya mulus — foto tetap mengupayakan resolusi penuh lewat
      // ImageCapture.takePhoto() di jalur utama capture().
      const lowEnd = isLowEndDevice((navigator as any).deviceMemory, navigator.hardwareConcurrency);
      const video: MediaTrackConstraints = mode === 'video'
        ? { facingMode: { ideal: facing }, width: { ideal: 1280 }, height: { ideal: 720 }, frameRate: { ideal: 30, max: 30 } } // R40: 30fps — bitrate dipakai utk kualitas per frame, bukan jumlah frame
        : { facingMode: { ideal: facing }, width: { ideal: lowEnd ? 1280 : 1920 }, height: { ideal: lowEnd ? 720 : 1080 } };
      try {
        let s: MediaStream | null = null;
        try {
          s = await gum({ video, audio: mode === 'video' });
        } catch (e: any) {
          if (mode === 'video' && (e?.name === 'NotAllowedError' || e?.name === 'NotFoundError')) {
            s = await gum({ video, audio: false }).catch(() => null);
          }
          if (!s) throw e;
        }
        if (cancelled) { s.getTracks().forEach((t) => t.stop()); return; }
        stream.current = s;
        const v = videoRef.current;
        if (v) { v.srcObject = s; await v.play().catch(() => {}); }
        const t = s.getVideoTracks()[0];
        const st = t.getSettings();
        setInfo(st.width && st.height ? `${st.width}×${st.height}${st.frameRate ? ` · ${Math.round(st.frameRate)}fps` : ''}` : '');
        const rawCaps = (t.getCapabilities?.() ?? {}) as { torch?: boolean; zoom?: { min: number; max: number; step?: number }; focusMode?: unknown };
        setTorchOk(!!rawCaps.torch);
        const pc = parseCaps(rawCaps);
        setCaps(pc);
        if (pc.zoom) {
          const zr: ZoomRange = { min: pc.zoom.min, max: pc.zoom.max, step: pc.zoom.step };
          setZoomRange(zr);
          setZoomState(zr.min);
        } else {
          setZoomRange(null);
          setZoomState(1);
        }
        setFocusOk(pc.focusModes.includes('single-shot'));
        refreshProActual();
        setStatus('live');
      } catch (e: any) {
        if (cancelled) return;
        const n = e?.name;
        setStatus(n === 'NotAllowedError' || n === 'SecurityError' ? 'denied'
          : n === 'NotFoundError' || n === 'OverconstrainedError' ? 'unavailable'
          : n === 'NotReadableError' || n === 'AbortError' ? 'busy' : 'error');
      }
    }
    start();
    const vis = () => { if (document.hidden) { discardRec(); stop(); } else if (!suspended.current) void start(); };
    document.addEventListener('visibilitychange', vis);
    return () => { cancelled = true; document.removeEventListener('visibilitychange', vis); discardRec(); stop(); };
  }, [facing, nonce, mode, stop, discardRec, videoRef, refreshProActual]);

  // R56: jeda kamera untuk mode rekam suara — trek distop (kamera sensor benar-benar
  // mati, bukan sekadar disembunyikan) supaya baterai tidak terkuras dua arah.
  const suspend = useCallback(() => {
    if (suspended.current) return;
    suspended.current = true;
    discardRec();
    stop();
    setStatus('paused');
  }, [stop, discardRec]);
  const unsuspend = useCallback(() => {
    if (!suspended.current) return;
    suspended.current = false;
    setNonce((n) => n + 1); // efek utama jalan lagi → start()
  }, []);

  const toggleTorch = useCallback(async () => {
    const t = stream.current?.getVideoTracks()[0];
    if (!t) return;
    try { await t.applyConstraints({ advanced: [{ torch: !torchOn } as any] }); setTorchOn(!torchOn); } catch { /* tidak didukung */ }
  }, [torchOn]);

  const applyZoom = useCallback(async (raw: number) => {
    const zr = zoomRangeRef.current;
    const t = stream.current?.getVideoTracks()[0];
    if (!zr || !t) return;
    let v = Math.round(raw / zr.step) * zr.step;
    v = Math.min(zr.max, Math.max(zr.min, v));
    setZoomState(v);
    try { await t.applyConstraints({ advanced: [{ zoom: v }] as any }); } catch { /* sesaat tidak didukung */ }
  }, []);

  const focusNow = useCallback(async (): Promise<boolean> => {
    const t = stream.current?.getVideoTracks()[0];
    if (!t) return false;
    try { await t.applyConstraints({ advanced: [{ focusMode: 'single-shot' }] as any }); return true; }
    catch { return false; }
  }, []);

  // ---- Kendali PRO: terapkan + VERIFIKASI jujur ----

  const near = (a: number, b: number, step: number) => Math.abs(a - b) <= Math.max(Math.abs(step), Math.abs(b) * 0.02, 1e-6);

  /**
   * Terapkan satu kendali pro ke trek kamera, lalu verifikasi hasilnya:
   * - 'unsupported': perangkat tidak punya kemampuan itu;
   * - 'applied':     applyConstraints berhasil (dan nilai terbaca cocok bila bisa dibaca);
   * - 'rejected':    perangkat menolak / diam-diam mengubah nilai.
   * value === null berarti kembali ke otomatis (mode continuous).
   */
  const applyPro = useCallback(async (key: ProKey, value: number | null): Promise<ApplyResult> => {
    const t = stream.current?.getVideoTracks()[0];
    const c = caps;
    if (!t || !c) return 'unsupported';
    let adv: Record<string, unknown>;
    let verifyKey: string | null = null;
    let range: NumRange | null = null;
    if (key === 'ev') {
      range = c.ev;
      if (value == null) adv = { exposureMode: 'continuous' };
      else { if (!range) return 'unsupported'; adv = { exposureCompensation: value }; verifyKey = 'exposureCompensation'; }
    } else if (key === 'iso') {
      range = c.iso;
      if (value == null) adv = { exposureMode: 'continuous' };
      else { if (!range) return 'unsupported'; adv = { exposureMode: 'manual', iso: value }; verifyKey = 'iso'; }
    } else if (key === 'wb') {
      range = c.wbK;
      if (value == null) adv = { whiteBalanceMode: 'continuous' };
      else { if (!range) return 'unsupported'; adv = { whiteBalanceMode: 'manual', colorTemperature: value }; verifyKey = 'colorTemperature'; }
    } else {
      range = c.focusDistance;
      if (value == null) adv = { focusMode: 'continuous' };
      else {
        if (!range || !c.focusModes.includes('manual')) return 'unsupported';
        adv = { focusMode: 'manual', focusDistance: value };
        verifyKey = 'focusDistance';
      }
    }
    try {
      await t.applyConstraints({ advanced: [adv] as any });
    } catch {
      return 'rejected';
    }
    if (verifyKey) {
      const want = value as number;
      const read = async () => {
        const s = t.getSettings() as Record<string, unknown>;
        return typeof s[verifyKey!] === 'number' ? (s[verifyKey!] as number) : null;
      };
      let got = await read();
      if (got != null && !near(got, want, range?.step ?? 0) ) {
        await sleep(150); // beri kesempatan perangkat menyetel nilai
        got = await read();
      }
      refreshProActual();
      if (got != null && !near(got, want, range?.step ?? 0)) return 'rejected';
    } else {
      refreshProActual();
    }
    return 'applied';
  }, [caps, refreshProActual]);

  /** Kembalikan semua kendali pro ke otomatis (best-effort, jujur soal hasil). */
  const resetPro = useCallback(async () => {
    const t = stream.current?.getVideoTracks()[0];
    if (!t) return;
    const tries = [
      { exposureMode: 'continuous' },
      { whiteBalanceMode: 'continuous' },
      { focusMode: 'continuous' },
    ];
    for (const adv of tries) {
      try { await t.applyConstraints({ advanced: [adv] as any }); } catch { /* perangkat menolak — biarkan */ }
    }
    refreshProActual();
  }, [refreshProActual]);

  /** Terapkan pasca-proses (potong rasio + watermark) pada kanvas hasil jepret. */
  const finishCanvas = (c: HTMLCanvasElement, aspect: AspectOpt, watermark: string): HTMLCanvasElement => {
    const rect = cropRect(c.width, c.height, aspect);
    let out = c;
    if (rect) {
      const c2 = document.createElement('canvas');
      c2.width = rect.sw;
      c2.height = rect.sh;
      c2.getContext('2d')!.drawImage(c, rect.sx, rect.sy, rect.sw, rect.sh, 0, 0, rect.sw, rect.sh);
      out = c2;
    }
    if (watermark.trim()) drawWatermark(out, watermark);
    return out;
  };

  const capture = useCallback(async (opts?: { aspect?: AspectOpt; watermark?: string }): Promise<Blob> => {
    const q = tierSpec().jpegQ; // kualitas mengikuti tingkat kompresi workspace
    const aspect = opts?.aspect ?? 'free';
    const watermark = opts?.watermark ?? '';
    const t = stream.current?.getVideoTracks()[0];
    const IC = (window as any).ImageCapture;
    if (t && IC) {
      try {
        const raw: Blob = await new IC(t).takePhoto();
        const bmp = await createImageBitmap(raw);
        const c = document.createElement('canvas');
        c.width = bmp.width; c.height = bmp.height;
        c.getContext('2d')!.drawImage(bmp, 0, 0);
        bmp.close();
        return await canvasBlob(finishCanvas(c, aspect, watermark), q);
      } catch { /* fallback */ }
    }
    const v = videoRef.current;
    if (!v || !v.videoWidth) throw new Error('Kamera belum siap.');
    const c = document.createElement('canvas');
    c.width = v.videoWidth; c.height = v.videoHeight;
    c.getContext('2d')!.drawImage(v, 0, 0);
    return canvasBlob(finishCanvas(c, aspect, watermark), q);
  }, [videoRef]);

  /** Ambil frame saat merekam — kualitas mengikuti tingkat kompresi workspace. */
  const grabFrame = useCallback(async (opts?: { aspect?: AspectOpt; watermark?: string }): Promise<Blob> => {
    const v = videoRef.current;
    if (!v || !v.videoWidth) throw new Error('Kamera belum siap.');
    const c = document.createElement('canvas');
    c.width = v.videoWidth; c.height = v.videoHeight;
    c.getContext('2d')!.drawImage(v, 0, 0);
    return canvasBlob(finishCanvas(c, opts?.aspect ?? 'free', opts?.watermark ?? ''), tierSpec().jpegQ);
  }, [videoRef]);

  const capturePoster = useCallback(async (): Promise<Blob | null> => {
    const v = videoRef.current;
    if (!v || !v.videoWidth) return null;
    try {
      const c = document.createElement('canvas');
      c.width = v.videoWidth; c.height = v.videoHeight;
      c.getContext('2d')!.drawImage(v, 0, 0);
      return await canvasBlob(c, 0.85);
    } catch { return null; }
  }, [videoRef]);

  /** Mulai merekam (maks dinamis — profil video + tier workspace). Bitrate ladder profil A/B/C. */
  const startRec = useCallback((): boolean => {
    const s = stream.current;
    if (!s || rec.current) return false;
    if (typeof MediaRecorder === 'undefined') return false;
    const mime = pickRecorderMime((m) => { try { return MediaRecorder.isTypeSupported(m); } catch { return false; } });
    const vbps = videoSpec().bps; // R40: ladder profil video (bukan lagi field tier)
    let r: MediaRecorder;
    try {
      r = new MediaRecorder(s, mime
        ? { mimeType: mime, videoBitsPerSecond: vbps, audioBitsPerSecond: VIDEO_AUDIO_BPS }
        : { videoBitsPerSecond: vbps });
    } catch { return false; }
    chunks.current = [];
    r.ondataavailable = (e) => { if (e.data && e.data.size > 0) chunks.current.push(e.data); };
    r.onstop = () => {
      const base = mimeBase(r.mimeType || mime);
      const blob = new Blob(chunks.current, { type: base });
      chunks.current = [];
      rec.current = null;
      setRecording(false);
      setRecMs(recMsRef.current); // R69: durasi akhir (RecClock sudah tak memakai state)
      window.clearInterval(recTicker.current);
      const resolve = stopResolve.current;
      stopResolve.current = null;
      resolve?.(blob);
    };
    r.start(1000);
    rec.current = r;
    setRecording(true);
    recStart.current = Date.now();
    recMsRef.current = 0;
    setRecMs(0);
    recTicker.current = window.setInterval(() => { recMsRef.current = Date.now() - recStart.current; }, 250); // R69: ref saja — nol re-render
    autoStop.current = window.setTimeout(() => { void stopRec(); }, videoMaxRecMs()); // R40: dinamis — selalu lolos 80 MB
    return true;
  }, [stopRec]);

  // R40: batas rekam tampil di pil rekaman (03:00 / 02:32 / 02:02 … sesuai profil+tier)
  const maxRecMs = videoMaxRecMs();
  return {
    facing, switchFacing: () => setFacing((f) => (f === 'environment' ? 'user' : 'environment')),
    mode, setMode, status, info, torchOk, torchOn, toggleTorch, capture, capturePoster, grabFrame,
    recording, recMs, recMsRef, startRec, stopRec, maxRecMs,
    zoom, zoomRange, applyZoom, focusOk, focusNow,
    caps, applyPro, resetPro, proActual,
    streamRef: stream, suspend, unsuspend,
    retry: () => setNonce((n) => n + 1),
  };
}
