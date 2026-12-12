import { RefObject, useCallback, useEffect, useRef, useState } from 'react';
import { pickRecorderMime, mimeBase } from './recorder';
import { tierSpec } from '../lib/compression';

export type CamStatus = 'starting' | 'live' | 'denied' | 'unavailable' | 'busy' | 'unsupported' | 'error';
export type CamMode = 'photo' | 'video';

export interface ZoomRange { min: number; max: number; step: number }

function canvasBlob(c: HTMLCanvasElement, q: number): Promise<Blob> {
  return new Promise((res, rej) => c.toBlob((b) => (b ? res(b) : rej(new Error('encode'))), 'image/jpeg', q));
}

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));
const MAX_VIDEO_MS = 180_000; // 3 menit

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
  const stream = useRef<MediaStream | null>(null);
  const rec = useRef<MediaRecorder | null>(null);
  const chunks = useRef<Blob[]>([]);
  const stopResolve = useRef<((b: Blob) => void) | null>(null);
  const autoStop = useRef<number>(0);
  const recTicker = useRef<number>(0);
  const recStart = useRef<number>(0);
  const zoomRangeRef = useRef<ZoomRange | null>(null);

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
      stop(); setStatus('starting'); setTorchOn(false);
      if (!navigator.mediaDevices?.getUserMedia || !window.isSecureContext) { setStatus('unsupported'); return; }
      const video: MediaTrackConstraints = mode === 'video'
        ? { facingMode: { ideal: facing }, width: { ideal: 1280 }, height: { ideal: 720 }, frameRate: { ideal: 60, max: 60 } }
        : { facingMode: { ideal: facing }, width: { ideal: 1920 }, height: { ideal: 1080 } };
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
        const caps = (t.getCapabilities?.() ?? {}) as { torch?: boolean; zoom?: { min: number; max: number; step?: number }; focusMode?: unknown };
        setTorchOk(!!caps.torch);
        if (caps.zoom && typeof caps.zoom.min === 'number' && typeof caps.zoom.max === 'number' && caps.zoom.max > caps.zoom.min) {
          const zr: ZoomRange = { min: caps.zoom.min, max: caps.zoom.max, step: caps.zoom.step && caps.zoom.step > 0 ? caps.zoom.step : (caps.zoom.max - caps.zoom.min) / 100 };
          setZoomRange(zr);
          setZoomState(zr.min);
        } else {
          setZoomRange(null);
          setZoomState(1);
        }
        setFocusOk(Array.isArray(caps.focusMode) && (caps.focusMode as string[]).includes('single-shot'));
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
    const vis = () => { if (document.hidden) { discardRec(); stop(); } else void start(); };
    document.addEventListener('visibilitychange', vis);
    return () => { cancelled = true; document.removeEventListener('visibilitychange', vis); discardRec(); stop(); };
  }, [facing, nonce, mode, stop, discardRec, videoRef]);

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

  const capture = useCallback(async (): Promise<Blob> => {
    const q = tierSpec().jpegQ; // kualitas mengikuti tingkat kompresi workspace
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
        return await canvasBlob(c, q);
      } catch { /* fallback */ }
    }
    const v = videoRef.current;
    if (!v || !v.videoWidth) throw new Error('Kamera belum siap.');
    const c = document.createElement('canvas');
    c.width = v.videoWidth; c.height = v.videoHeight;
    c.getContext('2d')!.drawImage(v, 0, 0);
    return canvasBlob(c, q);
  }, [videoRef]);

  /** Ambil frame saat merekam — kualitas mengikuti tingkat kompresi workspace. */
  const grabFrame = useCallback(async (): Promise<Blob> => {
    const v = videoRef.current;
    if (!v || !v.videoWidth) throw new Error('Kamera belum siap.');
    const c = document.createElement('canvas');
    c.width = v.videoWidth; c.height = v.videoHeight;
    c.getContext('2d')!.drawImage(v, 0, 0);
    return canvasBlob(c, tierSpec().jpegQ);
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

  /** Mulai merekam (maks 3 menit). Bitrate mengikuti tingkat kompresi workspace. */
  const startRec = useCallback((): boolean => {
    const s = stream.current;
    if (!s || rec.current) return false;
    if (typeof MediaRecorder === 'undefined') return false;
    const mime = pickRecorderMime((m) => { try { return MediaRecorder.isTypeSupported(m); } catch { return false; } });
    let r: MediaRecorder;
    try {
      r = new MediaRecorder(s, mime
        ? { mimeType: mime, videoBitsPerSecond: tierSpec().videoBps, audioBitsPerSecond: 96_000 }
        : { videoBitsPerSecond: tierSpec().videoBps });
    } catch { return false; }
    chunks.current = [];
    r.ondataavailable = (e) => { if (e.data && e.data.size > 0) chunks.current.push(e.data); };
    r.onstop = () => {
      const base = mimeBase(r.mimeType || mime);
      const blob = new Blob(chunks.current, { type: base });
      chunks.current = [];
      rec.current = null;
      setRecording(false);
      setRecMs(0);
      window.clearInterval(recTicker.current);
      const resolve = stopResolve.current;
      stopResolve.current = null;
      resolve?.(blob);
    };
    r.start(1000);
    rec.current = r;
    setRecording(true);
    recStart.current = Date.now();
    setRecMs(0);
    recTicker.current = window.setInterval(() => setRecMs(Date.now() - recStart.current), 250);
    autoStop.current = window.setTimeout(() => { void stopRec(); }, MAX_VIDEO_MS);
    return true;
  }, [stopRec]);

  return {
    facing, switchFacing: () => setFacing((f) => (f === 'environment' ? 'user' : 'environment')),
    mode, setMode, status, info, torchOk, torchOn, toggleTorch, capture, capturePoster, grabFrame,
    recording, recMs, startRec, stopRec,
    zoom, zoomRange, applyZoom, focusOk, focusNow,
    retry: () => setNonce((n) => n + 1),
  };
}
