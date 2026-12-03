import { RefObject, useCallback, useEffect, useRef, useState } from 'react';
import { pickRecorderMime, mimeBase } from './recorder';
import { tierSpec, videoSpec, videoMaxRecMs, VIDEO_AUDIO_BPS, VIDEO_REC_LIMIT_MS, VIDEO_REC_SAFE_BYTES, getWorkspaceCompression, type CompressionTier } from '../lib/compression';
import { cropRect, drawWatermark } from './promode';
import { isLowEndDevice } from '../lib/perf'; // R69: mulai 720p di HP lemah
import type { AspectOpt } from '../lib/settings';
// R76: backend kamera native (CameraX) — aktif otomatis di dalam APK.
// R77a: natSessionQ (anti busy palsu) + recTickDecision (grace Start event).
import { nativeCamPlugin, nativeCamOk, nativeLastFrame, nativeReadFile, nativeGrabDataUrl, natSessionQ, recTickDecision, type NativeShot, type NativeRecResult } from '../lib/nativecam';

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

// ---- R75: kualitas jepret & resolusi video ---------------------------------

/** Target bump momen-jepret R75: resolusi foto tertinggi yang diaku trek
 *  (dibatasi 4096×3072 — cukup untuk sensor 12–16 MP). null = tak perlu
 *  bump (pratinjau sudah maksimum / ukuran kini tak terbaca).
 *  Murni — diuji di tests/camera-quality.test.ts. */
export function photoBumpTarget(capsW: number | null, capsH: number | null, curW: number): { w: number; h: number } | null {
  const w = typeof capsW === 'number' && capsW > 0 ? Math.min(capsW, 4096) : 4096;
  const h = typeof capsH === 'number' && capsH > 0 ? Math.min(capsH, 3072) : 3072;
  return curW > 0 && w > curW ? { w, h } : null;
}

/** Resolusi awal mode video R75: 1080p HANYA untuk perangkat kuat dengan tier
 *  workspace "Asli" (bitrate profil A/B kini 6–8 Mbps menopangnya). HP lemah
 *  dan tier kompresi tetap 720p — bits-per-pixel sehat, filosofi tier R40
 *  (bitrate untuk kualitas per frame) terjaga.
 *  Murni — diuji di tests/camera-quality.test.ts. */
export function videoStartSize(lowEnd: boolean, tier: CompressionTier): { w: number; h: number } {
  return !lowEnd && tier === 'original' ? { w: 1920, h: 1080 } : { w: 1280, h: 720 };
}

/** R76: kualitas video native (CameraX) dari keputusan videoStartSize yang
 *  sama — satu sumber kebenaran utk web & APK. Murni (diuji unit). */
export function nativeVideoQuality(lowEnd: boolean, tier: CompressionTier): 'fhd' | 'hd' {
  return videoStartSize(lowEnd, tier).w >= 1920 ? 'fhd' : 'hd';
}

/** Opsi useCamera R76: callback saat rekaman native berhenti OTOMATIS
 *  (batas 3 menit / 78 MB — watchdog native) — dipakai CameraScreen utk
 *  menyimpan hasilnya; tanpa ini hasil take terakhir hilang diam-diam.
 *  R77a: onRecordingNoAudio dipanggil sekali saat rekaman native berjalan
 *  TANPA suara (izin mikrofon belum diberikan) — pengguna tahu jujur. */
export interface UseCameraOpts {
  onRecordingAutoFinished?: (blob: Blob) => void;
  onRecordingNoAudio?: () => void;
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

export function useCamera(videoRef: RefObject<HTMLVideoElement>, initialFacing: 'environment' | 'user', opts?: UseCameraOpts) {
  // R76: backend native (CameraX) aktif otomatis di dalam APK; browser/PWA
  // memakai jalur getUserMedia lama PERSIS seperti sebelumnya (nol ubahan).
  const nat = nativeCamOk();
  const optsRef = useRef<UseCameraOpts | undefined>(opts);
  optsRef.current = opts;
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
  // R75: bump momen-jepret sedang aktif — gubernur performa di CameraScreen
  // menjauh dari jendela ini (frame bisa sesaat beku/berubah ukuran).
  const capBusyRef = useRef(false);

  // ---- R76: state backend native ----
  /** Poller status rekaman native (250 ms — jam + watchdog byte/durasi). */
  const natPollRef = useRef(0);
  /** Promise finalisasi rekaman native yang sedang berjalan (single-flight). */
  const natFinishRef = useRef<Promise<Blob> | null>(null);
  /** True bila pengguna (bukan watchdog) yang meminta finalisasi — mencegah dobel simpan. */
  const natUserStopRef = useRef(false);
  /** Batas durasi rekaman native utk tick ini (dihitung saat startRec). */
  const natMaxMsRef = useRef(0);
  /** R77a: event Start CameraX sudah terlihat sekali (poller tak mematikan rekaman baru). */
  const natSeenStartRef = useRef(false);
  /** R77a: saat startRec terakhir (grace 4 dtk bila Start tak pernah datang). */
  const natStartTsRef = useRef(0);
  /** R77i: hasil stopRec native terakhir — alasan jujur utk toast "Rekaman kosong"
   *  (none = perekam tak pernah aktif; error = galat Finalize). */
  const natStopInfoRef = useRef<NativeRecResult | null>(null);
  /** R77a: perangkat mendukung rekaman video native (jujur dari open(), dulu dibuang). */
  const [videoOk, setVideoOk] = useState(true);

  const setZoomRange = (zr: ZoomRange | null) => { zoomRangeRef.current = zr; setZoomRangeState(zr); };

  const stop = useCallback(() => {
    stream.current?.getTracks().forEach((t) => t.stop());
    stream.current = null;
    if (videoRef.current) videoRef.current.srcObject = null;
  }, [videoRef]);

  // ---- R76: finalisasi rekaman native (single-flight) ----
  /** Selesaikan rekaman native: hentikan (bila masih jalan), ambil berkas MP4,
   *  baca per-bongkah jadi Blob, lalu hapus berkas native. viaUser=false berarti
   *  dipicu watchdog (batas 3 menit / 78 MB / berhenti sendiri) — hasil diserahkan
   *  ke opts.onRecordingAutoFinished KECUALI pengguna sudah lebih dulu menekan
   *  berhenti (natUserStopRef — anti dobel simpan). */
  const finishNativeRec = useCallback((viaUser: boolean): Promise<Blob> => {
    if (!natFinishRef.current) {
      const p = nativeCamPlugin();
      natFinishRef.current = (async () => {
        window.clearInterval(natPollRef.current);
        setRecording(false); // SEGERA — ciutkan jendela race dobel simpan
        try {
          const r = (await p?.stopRec()) as NativeRecResult | undefined;
          natStopInfoRef.current = r ?? null; // R77i: alasan utk toast diagnosis
          if (r && typeof r.ms === 'number') { recMsRef.current = r.ms; setRecMs(r.ms); }
          if (!r?.ok || !r.path) return new Blob();
          const blob = await nativeReadFile(r.path, 'video/mp4', r.bytes);
          void p?.release({ path: r.path }).catch(() => {});
          if (!viaUser && !natUserStopRef.current && blob.size > 0) {
            optsRef.current?.onRecordingAutoFinished?.(blob);
          }
          return blob;
        } catch {
          return new Blob();
        }
      })();
    }
    return natFinishRef.current;
  }, []);

  /** Poller rekaman native (tiap 250 ms): jam di ref + watchdog JS (cadangan
   *  utk watchdog native 78 MB / 3 menit — dua lapis, saling menjaga).
   *  R77a: keputusan tick kini lewat recTickDecision — tick pertama TIDAK
   *  lagi mematikan rekaman yang baru dimulai (event Start CameraX bisa
   *  terlambat lebih dari 250 ms di HP lambat — akar "video langsung berhenti"). */
  const pollNativeRec = useCallback(async () => {
    if (natFinishRef.current) return; // finalisasi sudah berjalan
    const p = nativeCamPlugin();
    if (!p) return;
    try {
      const s = await p.recStats();
      const running = s?.running === true;
      if (running) natSeenStartRef.current = true;
      const ms = typeof s?.ms === 'number' ? s.ms : 0;
      const bytes = typeof s?.bytes === 'number' ? s.bytes : 0;
      if (ms > 0) recMsRef.current = ms;
      const waited = Date.now() - natStartTsRef.current;
      if (recTickDecision(natSeenStartRef.current, running, ms, natMaxMsRef.current, bytes, VIDEO_REC_SAFE_BYTES, waited) === 'finish') {
        void finishNativeRec(false);
      }
    } catch { /* tick berikut mencoba lagi */ }
  }, [finishNativeRec]);

  const stopRec = useCallback((): Promise<Blob> => {
    // R76 native — tunggu finalisasi native (berkas MP4 → Blob).
    if (nat) {
      natUserStopRef.current = true;
      return finishNativeRec(true);
    }
    return new Promise<Blob>((resolve) => {
      const r = rec.current;
      window.clearTimeout(autoStop.current);
      window.clearInterval(recTicker.current);
      if (!r || r.state === 'inactive') { setRecording(false); resolve(new Blob()); return; }
      stopResolve.current = resolve;
      try { r.stop(); } catch { setRecording(false); resolve(new Blob()); }
    });
  }, [nat, finishNativeRec]);

  const discardRec = useCallback(() => {
    // R76 native — hentikan poller, telan hasil native apa adanya, bersihkan berkas.
    // R77a: stopRec lewat ANTREAN sesi — tak balapan dengan open/close efek.
    if (nat) {
      window.clearInterval(natPollRef.current);
      natFinishRef.current = null;
      natUserStopRef.current = true;
      const p = nativeCamPlugin();
      if (p) {
        void natSessionQ(() => p.stopRec())
          .then((r: NativeRecResult) => { if (r?.path) return p.release({ path: r.path }); })
          .catch(() => {});
      }
      setRecording(false);
      setRecMs(0);
      recMsRef.current = 0;
      return;
    }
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
  }, [nat]);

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
    if (nat) return; // R76: jalur native — siklusnya di efek R76 di bawah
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
      // R75: mode video 1080p untuk perangkat kuat + tier "Asli" (bitrate
      // profil A/B naik 6–8 Mbps menopang); selain itu tetap 720p seperti R40.
      const vs75 = videoStartSize(lowEnd, getWorkspaceCompression());
      const video: MediaTrackConstraints = mode === 'video'
        ? { facingMode: { ideal: facing }, width: { ideal: vs75.w }, height: { ideal: vs75.h }, frameRate: { ideal: 30, max: 30 } } // R40: 30fps — bitrate dipakai utk kualitas per frame, bukan jumlah frame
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
  }, [facing, nonce, mode, stop, discardRec, videoRef, refreshProActual, nat]);

  // ---- R76: SIKLUS KAMERA NATIVE (CameraX) ----
  // Hanya facing/nonce yang membuka ulang — ganti MODE tidak menyentuh kamera
  // (audio & bitrate diatur saat startRec; kualitas dipilih saat open).
  // Latar belakang aplikasi ditangani CameraX sendiri (terikat siklus hidup
  // aktivitas) — tidak perlu visibilitychange di sini.
  // R77a: open/close kini lewat ANTREAN SESI (natSessionQ) — open berikutnya
  // menunggu open/close sebelumnya BENAR-BENAR selesai; Java punya antrean
  // serupa. Dulu: pindah kamera cepat / keluar-masuk layar / jeda rekam suara
  // membuat open beruntun ditolak "busy" → layar kamera mati.
  useEffect(() => {
    if (!nat) return;
    let cancelled = false;
    const p = nativeCamPlugin();
    if (!p) return;
    (async () => {
      discardRec();
      setStatus('starting'); setTorchOn(false); setCaps(null); setProActual(null);
      setZoomRange(null); setZoomState(1); setInfo('');
      setVideoOk(true); // R77a: optimis — dibaca jujur dari open() di bawah
      const lowEnd = isLowEndDevice((navigator as any).deviceMemory, navigator.hardwareConcurrency);
      const tier = getWorkspaceCompression();
      const kualitas = nativeVideoQuality(lowEnd, tier);
      try {
        const r = await natSessionQ(() => p.open({
          facing: facing === 'user' ? 'front' : 'back',
          quality: kualitas,
          bps: videoSpec().bps,
          frame: nativeLastFrame(),
        }));
        // R77a: sesi ini dibatalkan? Cleanup SUDAH mengantrekan close — jangan
        // close lagi di sini (close dobel yang terlambat justeru MEMATIKAN
        // sesi kamera pengganti yang sudah hidup; antrean menjamin urutan).
        if (cancelled) return;
        setInfo(`${kualitas === 'fhd' ? '1080p' : '720p'} · native`);
        setTorchOk(r?.hasFlash === true);
        // R77a: videoSupported dibaca JUJUR (dulu dibuang diam-diam — pengguna
        // baru tahu saat menekan rekam dan ditolak pesan samar).
        setVideoOk(r?.videoSupported !== false);
        const zr = typeof r?.zoomMin === 'number' && typeof r?.zoomMax === 'number' && r.zoomMax > r.zoomMin + 0.01
          ? { min: r.zoomMin, max: r.zoomMax, step: 0.1 }
          : null;
        if (zr) { setZoomRange(zr); setZoomState(zr.min); } else { setZoomRange(null); setZoomState(1); }
        const evr = typeof r?.evStep === 'number' && r.evStep > 0 && typeof r.evMin === 'number' && typeof r.evMax === 'number'
          ? { min: r.evMin, max: r.evMax, step: r.evStep }
          : null;
        setCaps({
          torch: r?.hasFlash === true,
          zoom: zr,
          focusModes: ['single-shot'], // ketuk-fokus native selalu ada
          focusDistance: null,        // fokus manual: jujur tak didukung jalur native
          exposureModes: evr ? ['continuous'] : [],
          ev: evr,
          iso: null,
          wbModes: [],
          wbK: null,
        });
        setFocusOk(true);
        setProActual({ ev: 0, iso: null, wbK: null, focusDist: null });
        setStatus('live');
      } catch (e: any) {
        if (cancelled) return;
        const kode = String(e?.code ?? e?.message ?? '');
        setStatus(kode.includes('denied') ? 'denied'
          : kode.includes('unavailable') ? 'unavailable'
          : kode.includes('busy') ? 'busy' : 'error');
        setInfo(typeof e?.message === 'string' ? e.message : '');
      }
    })();
    // R77a: close lewat ANTREAN — urutan open→close→open selalu terjaga.
    return () => { cancelled = true; void natSessionQ(() => p.close()).catch(() => {}); };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [nat, facing, nonce]);

  // R56: jeda kamera untuk mode rekam suara — trek distop (kamera sensor benar-benar
  // mati, bukan sekadar disembunyikan) supaya baterai tidak terkuras dua arah.
  // R76: native — kamera ditutup lewat plugin (sensor benar-benar lepas).
  const suspend = useCallback(() => {
    if (suspended.current) return;
    suspended.current = true;
    discardRec();
    // R77a: close lewat antrean sesi (tak balapan dengan open yang sedang jalan).
    if (nat) {
      const p = nativeCamPlugin();
      if (p) void natSessionQ(() => p.close()).catch(() => {});
    }
    else stop();
    setStatus('paused');
  }, [nat, stop, discardRec]);
  const unsuspend = useCallback(() => {
    if (!suspended.current) return;
    suspended.current = false;
    setNonce((n) => n + 1); // efek utama jalan lagi → start()
  }, []);

  const toggleTorch = useCallback(async () => {
    if (nat) {
      const p = nativeCamPlugin();
      if (!p) return;
      try { await p.setTorch({ on: !torchOn }); setTorchOn(!torchOn); } catch { /* tak didukung */ }
      return;
    }
    const t = stream.current?.getVideoTracks()[0];
    if (!t) return;
    try { await t.applyConstraints({ advanced: [{ torch: !torchOn } as any] }); setTorchOn(!torchOn); } catch { /* tidak didukung */ }
  }, [nat, torchOn]);

  const applyZoom = useCallback(async (raw: number) => {
    const zr = zoomRangeRef.current;
    if (!zr) return;
    let v = Math.round(raw / zr.step) * zr.step;
    v = Math.min(zr.max, Math.max(zr.min, v));
    setZoomState(v);
    if (nat) {
      try { await nativeCamPlugin()?.setZoom({ factor: v }); } catch { /* sesaat tidak didukung */ }
      return;
    }
    const t = stream.current?.getVideoTracks()[0];
    if (!t) return;
    try { await t.applyConstraints({ advanced: [{ zoom: v }] as any }); } catch { /* sesaat tidak didukung */ }
  }, [nat]);

  const focusNow = useCallback(async (pt?: { x: number; y: number }): Promise<boolean> => {
    if (nat) {
      try { await nativeCamPlugin()?.focusNow(pt ? { x: pt.x, y: pt.y } : {}); return true; }
      catch { return false; }
    }
    const t = stream.current?.getVideoTracks()[0];
    if (!t) return false;
    try { await t.applyConstraints({ advanced: [{ focusMode: 'single-shot' }] as any }); return true; }
    catch { return false; }
  }, [nat]);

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
    // R76: jalur native — EV tersedia (satuan stop, sama seperti web);
    // ISO/WB/fokus manual jujur "tidak didukung" (panel menampilkan ✗).
    if (nat) {
      const p = nativeCamPlugin();
      if (!p) return 'unsupported';
      if (key !== 'ev') return 'unsupported';
      if (value == null) {
        try { await p.setEv({ ev: 0 }); setProActual((s) => s ? { ...s, ev: 0 } : s); return 'applied'; }
        catch { return 'rejected'; }
      }
      try {
        const r = await p.setEv({ ev: value });
        const got = typeof r?.ev === 'number' ? (r.ev as number) : null;
        setProActual((s) => s ? { ...s, ev: got ?? value } : s);
        return got != null && Math.abs(got - value) > 0.01 ? 'rejected' : 'applied';
      } catch { return 'rejected'; }
    }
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
  }, [nat, caps, refreshProActual]);

  /** Kembalikan semua kendali pro ke otomatis (best-effort, jujur soal hasil). */
  const resetPro = useCallback(async () => {
    if (nat) {
      try { await nativeCamPlugin()?.setEv({ ev: 0 }); } catch { /* best-effort */ }
      setProActual((s) => s ? { ...s, ev: 0 } : s);
      return;
    }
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
  }, [nat, refreshProActual]);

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

  /** Frame pratinjau apa adanya (fallback akhir — perilaku pra-R75). */
  const plainFrame = (v: HTMLVideoElement): HTMLCanvasElement | null => {
    if (!v.videoWidth) return null;
    const c = document.createElement('canvas');
    c.width = v.videoWidth; c.height = v.videoHeight;
    c.getContext('2d')!.drawImage(v, 0, 0);
    return c;
  };

  /** Pulihkan trek pasca-bump R75 (best-effort): resolusi semula + torch +
   *  zoom — kendali advanced bisa ter-reset oleh applyConstraints resolusi. */
  const restoreAfterBump = useCallback(async (t: MediaStreamTrack, before: { width?: number; height?: number }) => {
    const bw = typeof before.width === 'number' ? before.width : 0;
    const bh = typeof before.height === 'number' ? before.height : 0;
    if (bw > 0 && bh > 0) { try { await t.applyConstraints({ width: { ideal: bw }, height: { ideal: bh } }); } catch { /* best-effort */ } }
    if (torchOn) { try { await t.applyConstraints({ advanced: [{ torch: true } as any] }); } catch { /* best-effort */ } }
    const zr = zoomRangeRef.current;
    if (zr && Number.isFinite(zoom) && zoom > zr.min) { try { await t.applyConstraints({ advanced: [{ zoom } as any] }); } catch { /* best-effort */ } }
    refreshProActual();
  }, [torchOn, zoom, refreshProActual]);

  /** R75: kanvas jepretan resolusi tertinggi yang bisa diupayakan perangkat:
   *  (a) ImageCapture dengan kemampuan foto ≥3200px — still sensor penuh
   *      (jalur terbaik, dipertahankan; kini dengan syarat ukuran jujur
   *      agar hasil sekecil pratinjau tidak menyamar sebagai "penuh");
   *  (b) BUMP: naikkan trek sesaat ke resolusi foto maksimum → tunggu frame
   *      berukuran baru (maks 900 ms) → ambil → pulihkan pratinjau/torch/zoom.
 *      Jalur utama di WebView Capacitor (APK) tempat ImageCapture sering
   *      tak tersedia — akar "foto tidak se tajam kamera native";
   *  (c) frame pratinjau apa adanya (fallback terakhir — perilaku pra-R75).
   *  Saat merekam: hanya (c) — mengubah resolusi di tengah rekam merusaknya. */
  const stillCanvas = useCallback(async (t: MediaStreamTrack | undefined, v: HTMLVideoElement | null): Promise<HTMLCanvasElement | null> => {
    if (!t) return null;
    const IC = (window as any).ImageCapture;
    if (IC && !rec.current) {
      try {
        const ic = new IC(t);
        const pc = await ic.getPhotoCapabilities().catch(() => null);
        const mw = pc?.imageMaxWidth;
        if (typeof mw === 'number' && mw >= 3200) {
          const raw: Blob = await ic.takePhoto();
          const bmp = await createImageBitmap(raw);
          const c = document.createElement('canvas');
          c.width = bmp.width; c.height = bmp.height;
          c.getContext('2d')!.drawImage(bmp, 0, 0);
          bmp.close();
          if (c.width > 0) return c;
        }
      } catch { /* lanjut jalur bump */ }
    }
    if (!v || !v.videoWidth) return null;
    if (rec.current || capBusyRef.current) return plainFrame(v);
    // ---- jalur bump ----
    capBusyRef.current = true;
    try {
      const caps = (t.getCapabilities?.() ?? {}) as { width?: { max?: number }; height?: { max?: number } };
      const before = t.getSettings() as { width?: number; height?: number };
      const tgt = photoBumpTarget(caps.width?.max ?? null, caps.height?.max ?? null, v.videoWidth);
      if (tgt) {
        // torch/zoom ikut dibawa saat bump supaya jepretan tetap terang & ter-zoom
        const adv: Record<string, unknown>[] = [];
        if (torchOn) adv.push({ torch: true });
        const zr = zoomRangeRef.current;
        if (zr && Number.isFinite(zoom) && zoom > zr.min) adv.push({ zoom });
        const bumpC: MediaTrackConstraints = adv.length
          ? { width: { ideal: tgt.w }, height: { ideal: tgt.h }, advanced: adv as any }
          : { width: { ideal: tgt.w }, height: { ideal: tgt.h } };
        try { await t.applyConstraints(bumpC); } catch { return plainFrame(v); }
        const t0 = performance.now();
        while (performance.now() - t0 < 900 && v.videoWidth < Math.round(tgt.w * 0.9)) await sleep(60);
        if (v.videoWidth >= Math.round(tgt.w * 0.9)) {
          await sleep(130); // beri 1–2 frame agar exposure menyesuaikan ukuran baru
          const c = document.createElement('canvas');
          c.width = v.videoWidth; c.height = v.videoHeight;
          c.getContext('2d')!.drawImage(v, 0, 0);
          await restoreAfterBump(t, before);
          return c;
        }
        await restoreAfterBump(t, before);
      }
    } finally {
      capBusyRef.current = false;
    }
    return plainFrame(v);
  }, [videoRef, torchOn, zoom, restoreAfterBump]);

  const capture = useCallback(async (opts?: { aspect?: AspectOpt; watermark?: string }): Promise<Blob> => {
    const q = tierSpec().jpegQ; // kualitas mengikuti tingkat kompresi workspace
    const aspect = opts?.aspect ?? 'free';
    const watermark = opts?.watermark ?? '';
    // R76: jalur native — still JPEG sensor dibaca per-bongkah, lalu pasca-proses
    // (potong rasio + watermark) sama persis seperti web (satu sumber kebenaran).
    if (nat) {
      const p = nativeCamPlugin();
      if (!p) throw new Error('Kamera native tidak siap.');
      const shot = (await p.capturePhoto()) as NativeShot;
      if (!shot?.path) throw new Error('Jepretan gagal.');
      try {
        const raw = await nativeReadFile(shot.path, 'image/jpeg', shot.bytes);
        const bmp = await createImageBitmap(raw);
        const c = document.createElement('canvas');
        c.width = bmp.width; c.height = bmp.height;
        c.getContext('2d')!.drawImage(bmp, 0, 0);
        bmp.close();
        return await canvasBlob(finishCanvas(c, aspect, watermark), q);
      } finally {
        void p.release({ path: shot.path }).catch(() => {});
      }
    }
    const t = stream.current?.getVideoTracks()[0];
    const c = await stillCanvas(t, videoRef.current);
    if (!c) throw new Error('Kamera belum siap.');
    return canvasBlob(finishCanvas(c, aspect, watermark), q);
  }, [nat, videoRef, stillCanvas]);

  /** Ambil frame saat merekam — kualitas mengikuti tingkat kompresi workspace.
   *  R76 native: ImageCapture tetap boleh saat merekam (kombinasi CameraX) —
   *  jalur sama dengan capture(). */
  const grabFrame = useCallback(async (opts?: { aspect?: AspectOpt; watermark?: string }): Promise<Blob> => {
    if (nat) return capture(opts);
    const v = videoRef.current;
    if (!v || !v.videoWidth) throw new Error('Kamera belum siap.');
    const c = document.createElement('canvas');
    c.width = v.videoWidth; c.height = v.videoHeight;
    c.getContext('2d')!.drawImage(v, 0, 0);
    return canvasBlob(finishCanvas(c, opts?.aspect ?? 'free', opts?.watermark ?? ''), tierSpec().jpegQ);
  }, [nat, videoRef, capture]);

  const capturePoster = useCallback(async (): Promise<Blob | null> => {
    // R76 native: frame pratinjau kecil dari PreviewView (cukup utk thumbnail).
    if (nat) {
      const du = await nativeGrabDataUrl(720, 0.85);
      if (!du) return null;
      try { return await (await fetch(du)).blob(); } catch { return null; }
    }
    const v = videoRef.current;
    if (!v || !v.videoWidth) return null;
    try {
      const c = document.createElement('canvas');
      c.width = v.videoWidth; c.height = v.videoHeight;
      c.getContext('2d')!.drawImage(v, 0, 0);
      return await canvasBlob(c, 0.85);
    } catch { return null; }
  }, [nat, videoRef]);

  /** Mulai merekam (maks dinamis — profil video + tier workspace). Bitrate ladder profil A/B/C.
   *  R76: kini Promise<boolean> — jalur native membuka perekam secara async;
   *  jalur web tetap sinkron dan langsung resolve. Gagal native → throw dengan
   *  pesan perangkat (ditangkap startVideo di CameraScreen). */
  const startRec = useCallback(async (): Promise<boolean> => {
    if (nat) {
      const p = nativeCamPlugin();
      if (!p) return false;
      natUserStopRef.current = false;
      natFinishRef.current = null;
      natSeenStartRef.current = false; // R77a: grace — tunggu event Start CameraX
      natStartTsRef.current = Date.now(); // R77a: patokan grace 4 dtk
      natMaxMsRef.current = videoMaxRecMs();
      try {
        const r = await p.startRec({ audio: true, maxBytes: VIDEO_REC_SAFE_BYTES });
        // R77a (Bug 3): jujur bila rekaman berjalan TANPA suara (izin mikrofon
        // belum diberikan) — dulu pengguna baru tahu setelah melihat hasil bisu.
        if (r && (r as { audio?: boolean }).audio === false) optsRef.current?.onRecordingNoAudio?.();
      } catch (e: any) {
        throw new Error(typeof e?.message === 'string' && e.message ? e.message : 'Perekaman native gagal dimulai.');
      }
      setRecording(true);
      recStart.current = Date.now();
      recMsRef.current = 0;
      setRecMs(0);
      window.clearInterval(natPollRef.current);
      natPollRef.current = window.setInterval(() => { void pollNativeRec(); }, 250);
      return true;
    }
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
  }, [nat, stopRec, pollNativeRec]);

  // R40: batas rekam tampil di pil rekaman (03:00 / 02:32 / 02:02 … sesuai profil+tier)
  const maxRecMs = videoMaxRecMs();
  return {
    facing, switchFacing: () => setFacing((f) => (f === 'environment' ? 'user' : 'environment')),
    mode, setMode, status, info, torchOk, torchOn, toggleTorch, capture, capturePoster, grabFrame,
    recording, recMs, recMsRef, startRec, stopRec, maxRecMs,
    lastRecStop: () => natStopInfoRef.current, // R77i: alasan stopRec utk diagnosa lapangan
    videoOk, // R77a: false = perangkat tak mendukung rekam video native (jujur)
    zoom, zoomRange, applyZoom, focusOk, focusNow,
    caps, applyPro, resetPro, proActual,
    streamRef: stream, capBusyRef, suspend, unsuspend,
    retry: () => setNonce((n) => n + 1),
  };
}
