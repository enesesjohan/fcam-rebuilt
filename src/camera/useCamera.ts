import { RefObject, useCallback, useEffect, useRef, useState } from 'react';
import { pickRecorderMime, mimeBase } from './recorder';
import { tierSpec, videoSpec, videoMaxRecMs, VIDEO_AUDIO_BPS, VIDEO_REC_LIMIT_MS, VIDEO_REC_SAFE_BYTES, getWorkspaceCompression, type CompressionTier } from '../lib/compression';
import { cropRect, drawWatermark, wysiwygCropRect } from './promode'; // R86 coverRect → R87 wysiwygCropRect (dua-tahap)
import { matchViewfinder, grayFromRgba, matchRectScaled, type GrayImg } from './wysiwyg'; // R88: WYSIWYG terjamin + R101: rumus bersama main/worker
import { workerStillMatch, workerEncodeBlob, type MatchReply } from './stillpipe'; // R101: NCC + JPEG di luar thread utama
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

// ---- R102 INSTAN-JEPRET: pipeline tajam lintas-layar ------------------------
// Rana ditekan → hasil SEKETIKA dari frame pratinjau (draf) → layar kamera
// boleh pindah ke form ulas; still resolusi penuh dikerjakan DI BELAKANG dan
// hasilnya menggantikan isi draf (upgradeDraft). Untuk itu trek & elemen video
// harus tetap hidup sesaat PASCA-unmount layar kamera — dijaga penghitung &
// video bayangan di bawah.
let sharpRun = 0; // pipeline tajam aktif (lintas instance hook / navigasi)
const sharpWaiters: (() => void)[] = [];
function sharpEnter() { sharpRun += 1; }
function sharpLeave() {
  sharpRun = Math.max(0, sharpRun - 1);
  if (sharpRun === 0) sharpWaiters.splice(0).forEach((f) => f());
}
/** R102: pipeline tajam sedang berjalan? (dibaca layar kamera SAAT rana —
 *  instance hook yang baru terpasang belum punya state; ini sumber
 *  kebenaran tunggal lintas navigasi.) */
export function shotPipelineBusy(): boolean { return sharpRun > 0; }
/** R102: tunggu pipeline tajam sepi — jalur capture() lama tak boleh
 *  menabrak bump yang sedang berjalan di belakang layar. */
export function shotPipelineIdle(): Promise<void> {
  if (sharpRun === 0) return Promise.resolve();
  return new Promise<void>((res) => sharpWaiters.push(res));
}
/** Generasi stop — pemati yang DITUNDA batal bila trek dibuka/dimatikan
 *  ulang di antaranya (jangan bunuh stream baru karena tunda yang basi). */
let stopGen = 0;
/** R102: video bayangan — elemen video 2px di luar pohon layar yang tetap
 *  memutar trek kamera selama pipeline tajam berjalan pasca-unmount. Tanpa
 *  elemen yang masih memutar, drawImage membeku/gagal di belakang layar. */
let shadowV: HTMLVideoElement | null = null;
function shadowVideo(s: MediaStream): HTMLVideoElement | null {
  try {
    if (!shadowV) {
      shadowV = document.createElement('video');
      shadowV.playsInline = true;
      shadowV.muted = true;
      shadowV.autoplay = true;
      shadowV.setAttribute('aria-hidden', 'true');
      shadowV.style.cssText = 'position:fixed;left:-4px;top:-4px;width:2px;height:2px;opacity:.002;pointer-events:none;z-index:-1';
      document.body.appendChild(shadowV);
    }
    if (shadowV.srcObject !== s) shadowV.srcObject = s;
    void shadowV.play().catch(() => { /* best-effort */ });
    return shadowV;
  } catch { return null; }
}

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
 *  R85: bila rasio pratinjau diketahui (curH > 0), target MENJAGA RASIO itu.
 *  Pemulihan pasca-bump di sebagian perangkat memotong (crop) trek resolusi
 *  tinggi ke rasio pratinjau; bila rasio target = rasio pratinjau, potongan
 *  itu jatuh tepat di area yang sama → bidangan (FOV) tidak bergeser —
 *  akar bug "kamera zoom sendiri setelah foto di project autosave" dicabut.
 *  curH tak diketahui → perilaku lama (target dari kemampuan, 4:3).
 *  Murni — diuji di tests/camera-quality.test.ts + tests/r85-procam.test.ts. */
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
 *  lebih besar dari sebelum bump → perangkat gagal memulihkan resolusi
 *  pratinjau → sesi perlu dibuka ulang). Murni — diuji r85-procam. */
export function bumpRestoreStuck(beforeW: number, afterW: number): boolean {
  return beforeW > 0 && afterW > 0 && afterW > beforeW * 1.25;
}

/** R87: apakah bump resolusi membalik orientasi frame? (potret↔melintang —
 *  sebagian perangkat mengganti mode resolusi-tinggi TANPA rotasi → still
 *  berisi adegan terputar). Bump seperti itu wajib dibatalkan. Murni — diuji. */
export function bumpFlippedOrientation(beforeW: number, beforeH: number, nowW: number, nowH: number): boolean {
  if (beforeW <= 0 || beforeH <= 0 || nowW <= 0 || nowH <= 0) return false;
  return (beforeW > beforeH) !== (nowW > nowH);
}

/** R85: pil zoom cepat dari rentang zoom perangkat — dinormalisasi ke
 *  zr.min. Sebagian perangkat melaporkan rentang PERSEN (100–400), bukan
 *  1–4; pil lama membandingkan zoom dgn literal 1/2 sehingga di rentang
 *  persen tak pernah ada pil terpilih & tombol 2× diklem ke minimum.
 *  Murni — diuji r85-procam. */
export function quickZoomSteps(zr: { min: number; max: number } | null | undefined): { label: string; value: number }[] {
  if (!zr || !(zr.max > zr.min)) return [];
  const base = zr.min;
  const out = [{ label: '1×', value: base }];
  const dua = base * 2;
  if (dua <= zr.max + 0.05) out.push({ label: '2×', value: Math.min(dua, zr.max) });
  return out;
}

/** R85: apakah pil faktor ini yang sedang aktif? (relatif thd zr.min —
 *  konsisten dgn label zoom di CameraScreen yang memakai zoom/zr.min). */
export function zoomStepActive(zoom: number, zr: { min: number } | null | undefined, value: number): boolean {
  if (!zr || !(zr.min > 0)) return Math.abs(zoom - value) < 0.05;
  return Math.abs(zoom / zr.min - value / zr.min) <= 0.06;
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
  /** R80-apk Tahap 2: true = JANGAN buka sesi kamera di WebView (native);
   *  layar kamera full native (NativeCamActivity) yang dipakai. */
  fullMode?: boolean;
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
  // R85: waktu penyelamatan terakhir (buka-ulang sesi bila trek gagal pulih
  // pasca-bump) — dijeda 10 dtk agar tidak berulang tanpa henti.
  const bumpRescueRef = useRef(0);
  // R102 INSTAN-JEPRET: frame beku (overlay) + status pipeline tajam.
  // Setelah layar kamera unmount, instance hook ini mati — kebenaran
  // lintas-navigasi ada di penghitung modul (shotPipelineBusy); state ini
  // hanya relevan selama layar kamera terpasang.
  const [shotOverlay, setShotOverlay] = useState<HTMLCanvasElement | null>(null);
  const [shotBusy, setShotBusy] = useState(false);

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
    stopGen += 1; // R102: pemati-ditunda yang lebih lama batal otomatis
    stream.current?.getTracks().forEach((t) => t.stop());
    stream.current = null;
    if (videoRef.current) videoRef.current.srcObject = null;
    try { if (shadowV) shadowV.srcObject = null; } catch { /* bayangan ikut lepas */ } // R102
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
    return () => {
      cancelled = true; document.removeEventListener('visibilitychange', vis); discardRec();
      // R102: TUNDA pematian trek selama pipeline tajam belakang-layar masih
      // berjalan (layar ulas sudah terbuka; still resolusi penuh masih butuh
      // trek ±2–5 dtk). Pembukaan/pematian trek lain membatalkan tunda ini
      // (stopGen) supaya stream BARU tidak ikut dibunuh.
      const gen = ++stopGen;
      (async () => {
        const dl = Date.now() + 12000;
        while (sharpRun > 0 && Date.now() < dl) await sleep(150);
        if (gen === stopGen) stop();
      })();
    };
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
    if (opts?.fullMode) return; // R80-apk Tahap 2: layar full native — sesi WebView tak dibuka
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
      // R80-apk: bitrate native khusus APK. Dulu pakai ladder profil web
      // (6–8 Mbps FHD) — kualitas jauh di bawah kamera native HP (20–50 Mbps).
      // "Asli"→12 Mbps & "low"→8 Mbps; tier lain tetap ladder web. Konsekuensi
      // jujur: di bawah watchdog 78 MB (batas unggah Worker 100 MB), klip
      // "Asli" berhenti otomatis ±51 dtk (12 Mbps ≈ 1,5 MB/s) — toast
      // auto-stop yang sudah ada tetap berlaku.
      const nativeBps = tier === 'original' ? 12_000_000 : tier === 'low' ? 8_000_000 : videoSpec(tier).bps;
      try {
        const r = await natSessionQ(() => p.open({
          facing: facing === 'user' ? 'front' : 'back',
          quality: kualitas,
          bps: nativeBps,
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
  }, [nat, facing, nonce, opts?.fullMode]); // R80-apk: pindah fullMode ↔ mode lama membuka/menutup sesi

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

  /** R86: WYSIWYG — potong kanvas hasil jepret ke bidangan yang TERLIHAT
   *  pengguna di pratinjau (object-fit: cover). Akar bug "foto posisi tegak,
   *  hasilnya melintang": still sensor penuh (ImageCapture / bump resolusi)
   *  berorientasi melintang walau pratinjau tegak; tanpa potong ini foto =
   *  sensor penuh (melintang, FOV jauh lebih lebar dari pratinjau). Memakai
   *  coverRect (promode, sejak R57 dipakai peaking) — matematika sama,
   *  tinggal diterapkan ke hasil jepret. Jalur native APK TIDAK memakai ini
   *  (rotasi sudah diterapkan Java di still sensor). */
  const coverCrop = (c: HTMLCanvasElement, v: HTMLVideoElement | null, streamW = 0, streamH = 0): HTMLCanvasElement => {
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
  };

  /** R88: kanvas → citra abu-abu (maks dimensi maxDim) — adaptor DOM untuk
   *  pencocokan ISI (matchViewfinder, modul murni). null bila kanvas bocor. */
  const canvasGray = (c: HTMLCanvasElement, maxDim: number): GrayImg | null => {
    try {
      const k = Math.min(1, maxDim / Math.max(c.width, c.height));
      const w = Math.max(1, Math.round(c.width * k));
      const h = Math.max(1, Math.round(c.height * k));
      const t = document.createElement('canvas');
      t.width = w; t.height = h;
      const ctx = t.getContext('2d', { willReadFrequently: true });
      if (!ctx) return null;
      ctx.drawImage(c, 0, 0, w, h);
      const d = ctx.getImageData(0, 0, w, h).data;
      return { data: grayFromRgba(d, w, h), w, h }; // R101: rumus bersama main/worker (paritas NCC)
    } catch { return null; }
  };

  /** R88: putar kanvas k×90° searah jarum jam — cermin kanvas dari rot90 (wysiwyg.ts). */
  const rotateCanvasCW = (c: HTMLCanvasElement, k: number): HTMLCanvasElement => {
    const kk = ((k % 4) + 4) % 4;
    if (kk === 0) return c;
    const c2 = document.createElement('canvas');
    if (kk % 2 === 1) { c2.width = c.height; c2.height = c.width; }
    else { c2.width = c.width; c2.height = c.height; }
    const ctx = c2.getContext('2d')!;
    if (kk === 1) { ctx.translate(c2.width, 0); ctx.rotate(Math.PI / 2); }
    else if (kk === 2) { ctx.translate(c2.width, c2.height); ctx.rotate(Math.PI); }
    else { ctx.translate(0, c2.height); ctx.rotate(-Math.PI / 2); }
    ctx.drawImage(c, 0, 0);
    return c2;
  };

  /** R88: konten bidangan pratinjau PERSIS — frame stream dipotong object-fit: cover
   *  (matematika sama dgn yang dilihat pengguna; geometri TERJAMIN by construction). */
  const viewfinderCanvas = (v: HTMLVideoElement): HTMLCanvasElement | null => {
    const f = plainFrame(v);
    return f ? coverCrop(f, v, f.width, f.height) : null;
  };

  /** R88: apakah still TERBUKTI memuat seluruh bidangan pratinjau? Cari ISI base
   *  di dalam still (NCC — tahan rotasi 90°, skala, perubahan terang; verifikasi
   *  per-sel 3×3 + kekhasan puncak; modul murni wysiwyg.ts, diuji 11 uji).
   *  Terbukti → potongan still resolusi-tinggi dgn geometri pratinjau PERSIS
   *  (crop rect terverifikasi + putar). Tak terbukti → null — pemanggil memakai
   *  base: hasil TIDAK PERNAH lebih sempit dari pratinjau (akar keluhan ke-3:
   *  HAL sebagain perangkat memberi FOV lebih sempit ke jalur still — tak
   *  terdeteksi dari dimensi; R86/R87 memotong still tanpa verifikasi). */
  const nccMainThread = (baseC: HTMLCanvasElement, stillC: HTMLCanvasElement): MatchReply | null => {
    // R101: jalur NCC thread-utama — HANYA utk lingkungan tanpa worker (WebView
    // tua). Matematika identik dgn worker (grayFromRgba bersama + matchViewfinder).
    try {
      const gB = canvasGray(baseC, 128);
      const gS = canvasGray(stillC, 512);
      if (!gB || !gS) return null;
      const m = matchViewfinder(gB, gS);
      return { ok: m.ok, score: m.score, rot: m.rot, x: m.x, y: m.y, w: m.w, h: m.h, gw: gS.w, gh: gS.h };
    } catch { return null; }
  };

  const stillViaMatch = async (baseC: HTMLCanvasElement, stillC: HTMLCanvasElement): Promise<HTMLCanvasElement | null> => {
    try {
      // R101: NCC jalan di worker (bila ada) — thread utama bebas menampilkan
      // freeze-shot & menyiapkan form. 'unavailable' → jalur lama di thread
      // utama; 'timeout'/tak-ok → base menang (hasil TIDAK PERNAH lebih sempit
      // dari pratinjau — jaminan R88 tetap berlaku).
      const w = await workerStillMatch(baseC, stillC);
      const m: MatchReply | null = w === 'unavailable' || w === 'timeout' ? nccMainThread(baseC, stillC) : w; // R102: worker macet → NCC thread-utama (distrust dipasang — tak macet dua kali)
      if (!m || !m.ok) return null;
      const r = matchRectScaled(m.x, m.y, m.w, m.h, m.gw, m.gh, stillC.width, stillC.height);
      const rx = r.x, ry = r.y, rw = r.w, rh = r.h;
      if (rw < baseC.width * 0.98 || rh < baseC.height * 0.98) return null; // still tak menambah resolusi → base menang
      if (rx < -1 || ry < -1 || rw > stillC.width + 2 || rh > stillC.height + 2) return null;
      const c1 = document.createElement('canvas');
      c1.width = Math.max(1, Math.round(rw));
      c1.height = Math.max(1, Math.round(rh));
      c1.getContext('2d')!.drawImage(stillC, rx, ry, rw, rh, 0, 0, c1.width, c1.height);
      return rotateCanvasCW(c1, m.rot);
    } catch { return null; }
  };


  /** Pulihkan trek pasca-bump R75 (best-effort): resolusi semula + torch +
   *  zoom — kendali advanced bisa ter-reset oleh applyConstraints resolusi.
   *  R85: (1) fallback ukuran dari elemen video bila getSettings tak
   *  melaporkan width/height (dulu pemulihan resolusi dilonggarki total);
   *  (2) VERIFIKASI hasil — bila trek masih ter-bump, sesi dibuka ulang
   *  (nonce++, rate-limit 10 dtk). Di alur autosave project pengguna TETAP
   *  di layar kamera (tidak ada remount alami seperti buka Galeri/Daftar),
   *  jadi pemulihan ini wajib dijamin — akar "kamera zoom sendiri setelah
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
            setNonce((n) => n + 1); // buka ulang sesi — pemulihan terjamin
          }
        }
      } catch { /* abaikan */ }
    }
  }, [torchOn, zoom, refreshProActual, nat]);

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
          // R88: hormati EXIF rotasi bila didukung (sisa rotasi tetap ditangani
          // pencocokan ISI — matchViewfinder mencari rotasi 90/180/270 juga).
          let bmp: ImageBitmap;
          try { bmp = await createImageBitmap(raw, { imageOrientation: 'from-image' } as ImageBitmapOptions); }
          catch { bmp = await createImageBitmap(raw); }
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
      // R85: rasio pratinjau dibawa ke target bump (bidangan tak bergeser
      // pasca-pulih) + fallback ukuran bila getSettings kosong.
      const fb = { w: v.videoWidth, h: v.videoHeight };
      const tgt = photoBumpTarget(caps.width?.max ?? null, caps.height?.max ?? null, v.videoWidth, v.videoHeight);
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
        if (v.videoWidth >= Math.round(tgt.w * 0.9)) {
          await sleep(130); // beri 1–2 frame agar exposure menyesuaikan ukuran baru
          const c = document.createElement('canvas');
          c.width = v.videoWidth; c.height = v.videoHeight;
          c.getContext('2d')!.drawImage(v, 0, 0);
          await restoreAfterBump(t, before, fb);
          return c;
        }
        await restoreAfterBump(t, before, fb);
      }
    } finally {
      capBusyRef.current = false;
    }
    return plainFrame(v);
  }, [videoRef, torchOn, zoom, restoreAfterBump]);

  const capture = useCallback(async (opts?: { aspect?: AspectOpt; watermark?: string; onFreeze?: (c: HTMLCanvasElement) => void }): Promise<Blob> => {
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
        // R80-apk: fast-path — tanpa potong rasio & watermark, JPEG sensor
        // (q95, ≤4096px, rotasi sudah diterapkan Java) DILEWATKAN apa adanya:
        // tidak ada decode/canvas/encode-ulang = jepret jauh lebih cepat +
        // tanpa generasi-loss kualitas (dulu: bitmap→canvas→JPEG tierSpec).
        if (aspect === 'free' && !watermark) return raw;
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
    await shotPipelineIdle(); // R102: jangan menabrak bump tajam yang sedang berjalan di belakang layar
    const t = stream.current?.getVideoTracks()[0];
    const v = videoRef.current;
    // R87: aspek stream dicatat SEBELUM stillCanvas (bump bisa mengubah
    // dimensi trek sementara; pemulihan async — jangan percaya dimensi pasca).
    const preW = v?.videoWidth ?? 0;
    const preH = v?.videoHeight ?? 0;
    // R88: BASE DULU — konten bidangan persis seperti layar, diambil SEBELUM
    // still (takePhoto makan waktu; bump mengubah trek — base wajib dari momen
    // tombol rana ditekan). Geometri TERJAMIN by construction.
    const baseC = v && v.videoWidth ? viewfinderCanvas(v) : null;
    // R101 FREEZE-SHOT: frame beku diserahkan ke layar SEBELUM sensor
    // direkonfigurasi (takePhoto/bump) — lompatan FOV yang terlihat seperti
    // "zoom sendiri" tak pernah sampai ke mata pengguna. baseC adalah
    // satu-satunya frame yang geometrinya dijamin (dipakai juga utk WYSIWYG).
    if (baseC && opts?.onFreeze) opts.onFreeze(baseC);
    const c = await stillCanvas(t, v);
    if (!c) throw new Error('Kamera belum siap.');
    // R88: WYSIWYG TERJAMIN — still (takePhoto/bump) HANYA dipakai bila ISInya
    // TERBUKTI memuat seluruh bidangan pratinjau. Jalan potong dua-tahap R87
    // tetap dipakai HANYA bila still = frame stream itu sendiri (dimensi
    // identik — pixel sama, potongan pasti benar). Tak ada base (video belum
    // siap) → jalan R87 (upaya terbaik terakhir).
    let geo: HTMLCanvasElement;
    if (baseC && c.width === preW && c.height === preH) {
      geo = coverCrop(c, v, preW, preH);
    } else if (baseC) {
      geo = (await stillViaMatch(baseC, c)) ?? baseC; // R101: await — pencocokan kini di worker
    } else {
      geo = coverCrop(c, v, preW, preH);
    }
    // R86: WYSIWYG — hasil = bidangan yang TERLIHAT di pratinjau, bukan
    // sensor penuh. (Jalur native di atas tidak lewat sini.)
    const fin = finishCanvas(geo, aspect, watermark);
    // R101: JPEG di-encode di worker (UI tetap responsif); gagal → toBlob seperti dulu.
    return (await workerEncodeBlob(fin, q)) ?? canvasBlob(fin, q);
  }, [nat, videoRef, stillCanvas]);

  /** R102 INSTAN-JEPRET — jantung alur baru. Rana → DUA hasil:
   *  quick  : blob SEKETIKA dari frame pratinjau (±100–300 ms; geometri
   *           pratinjau TERJAMIN by construction — R88). Ini yang disimpan
   *           sebagai draf & membuka form ulas TANPA menunggu sensor/encode.
   *  sharp  : blob TAJAM (sensor penuh + NCC WYSIWYG + encode) yang selesai
   *           belakangan; null bila tak terbukti menambah — draf instan
   *           menang. Pemanggil mendaftarkannya ke planUpgrade (photoupgrade).
   *  Selama pipeline berjalan: frame beku menutupi pratinjau (lompatan
   *  bump/takePhoto — akar "zoom sendiri" — tak pernah terlihat) dan baru
   *  diangkat SETELAH pipeline benar-benar selesai + 500 ms ekor pemulihan
   *  HAL (bukan 420 ms seperti R101 — itulah "zoom masih kembali").
   *  Jalur native / video-belum-siap: quick = jalur lama (tanpa upgrade). */
  const captureTwo = useCallback((opts?: { aspect?: AspectOpt; watermark?: string }): { quick: Promise<Blob>; sharp: Promise<Blob | null> } => {
    const q = tierSpec().jpegQ;
    const aspect = opts?.aspect ?? 'free';
    const watermark = opts?.watermark ?? '';
    if (nat) { const p = capture({ aspect, watermark }); return { quick: p, sharp: Promise.resolve(null) }; }
    const s = stream.current;
    const v = videoRef.current;
    const baseC = v && v.videoWidth ? viewfinderCanvas(v) : null;
    if (!baseC) { const p = capture({ aspect, watermark }); return { quick: p, sharp: Promise.resolve(null) }; }
    setShotOverlay(baseC);
    setShotBusy(true);
    const quick = canvasBlob(finishCanvas(baseC, aspect, watermark), q);
    const sharp = (async () => {
      sharpEnter();
      try {
        const t = s?.getVideoTracks()[0];
        const sv = t && s ? shadowVideo(s) : null;
        if (!t || !sv || !sv.videoWidth) return null;
        const c = await stillCanvas(t, sv);
        if (!c) return null;
        // R102: pipeline ini berjalan LEPAS dari layar kamera — asumsi lama
        // "still = frame stream ini (dimensi sama)" TAK berlaku; SELALU
        // verifikasi ISI terhadap baseC (NCC). Tak terbukti → null → draf
        // instan menang (hasil tidak pernah lebih sempit dari pratinjau).
        const geo = await stillViaMatch(baseC, c);
        if (!geo || geo === baseC) return null;
        const fin = finishCanvas(geo, aspect, watermark);
        return (await workerEncodeBlob(fin, q)) ?? canvasBlob(fin, q);
      } catch { return null; }
      finally { sharpLeave(); }
    })();
    void sharp.finally(() => { window.setTimeout(() => { setShotBusy(false); setShotOverlay(null); }, 500); });
    return { quick, sharp };
  }, [nat, videoRef, capture, stillCanvas]);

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
    // R86: WYSIWYG — frame saat merekam pun dipotong ke bidangan pratinjau.
    // R87: dua-tahap (frame = dimensi stream → tahap-1 otomatis no-op).
    return canvasBlob(finishCanvas(coverCrop(c, v, v.videoWidth, v.videoHeight), opts?.aspect ?? 'free', opts?.watermark ?? ''), tierSpec().jpegQ);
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
    mode, setMode, status, info, torchOk, torchOn, toggleTorch, capture, captureTwo, capturePoster, grabFrame,
    shotOverlay, shotBusy, // R102: frame beku + status pipeline tajam (lihat captureTwo)
    recording, recMs, recMsRef, startRec, stopRec, maxRecMs,
    lastRecStop: () => natStopInfoRef.current, // R77i: alasan stopRec utk diagnosa lapangan
    videoOk, // R77a: false = perangkat tak mendukung rekam video native (jujur)
    zoom, zoomRange, applyZoom, focusOk, focusNow,
    caps, applyPro, resetPro, proActual,
    streamRef: stream, capBusyRef, suspend, unsuspend,
    retry: () => setNonce((n) => n + 1),
  };
}
