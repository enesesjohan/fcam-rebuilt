import { useEffect, useLayoutEffect, useRef, useState, useSyncExternalStore, type MouseEvent as ReactMouseEvent, type TouchEvent as ReactTouchEvent } from 'react';
import { Aperture, BarChart3, Camera, ChevronUp, Cloud, CloudOff, Crosshair, Crop, Focus, Grid3x3, Image as ImageIcon, Info, MapPin, Mic, Palette, Radio, RefreshCw, RotateCcw, Ruler, Settings as Cog, SlidersHorizontal, Sparkles, Stamp, Sun, SwitchCamera, Thermometer, Timer, WifiOff, X, Zap, ZapOff } from 'lucide-react';
import { useCamera, nativeVideoQuality, quickZoomSteps, shotPipelineBusy, zoomStepActive, type ApplyResult, type ProKey } from '../camera/useCamera';
// R76: kamera full native di APK — overlay pratinjau + grab snapshot LiveCast.
import { nativeCamOk, nativeCamPlugin, nativeFullCapture, nativeReadFile, nativeSetFrame, nativeGrabDataUrl } from '../lib/nativecam';
import { aspectGuideRect, ASPECT_LABEL, expoVerdict, GRID_LABEL, levelColor, processFrame, PRO_PRESETS, TIMER_OPTS, verdictToast, type FrameStats } from '../camera/promode'; // R87: +aspectGuideRect
import { getThumb, listChildren, listPhotos, listProjects, putPhoto } from '../lib/db';
import { useDb, useObjectUrl, useOnline } from '../lib/hooks';
import { finalizeDraft, saveDraft, upgradeDraft } from '../lib/photos';
import { awaitUpgrade, planUpgrade } from '../lib/photoupgrade'; // R102: draf instan → versi tajam menyusul
import { getSyncStatus, getCapPolicy, isProjectLimited, subscribeSync, setCameraSyncBusy } from '../lib/sync';
import { toast } from '../lib/toast';
import { api, ApiError } from '../lib/api';
import { loadDevice } from '../lib/settings';
import { useAppName } from '../lib/branding';
import { useTouchLandscape } from '../lib/orient'; // R67: mode lanskap ringkas (hanya memotret)
import { nextChild } from '../lib/seq';
import { nameKey } from '../../shared/validation';
import { PreCapForm } from '../components/PreCapForm';
import { InfoDot } from '../components/InfoDot';
import { AudioRecorder } from '../components/AudioRecorder';
import { LiveCast, castLabel, type LiveCastStatus } from '../lib/livecast';
import { PeakMeter } from '../lib/waveform';
import { analysisIntervalMs, isLowEndDevice, nextPerfLevel, tiltShouldUpdate } from '../lib/perf'; // R69: gubernur performa + R80-apk: lowEnd utk kualitas native
import type { Account, GpsFix, PhotoRec } from '../lib/types';
import type { AspectOpt, CamTheme, GridOpt, ProPresetValues, Settings } from '../lib/settings';
import { CAM_THEMES, CAM_THEME_LABEL } from '../lib/settings';
import { getWorkspaceCompression, videoSpec } from '../lib/compression'; // R80-apk: kualitas video native full-mode

interface P { account: Account; settings: Settings; setSettings: (p: Partial<Settings>) => void; go: (s: any, id?: string) => void }

const MSG: Record<string, [string, string]> = {
  paused: ['Kamera dijeda — mode rekam suara', 'Kamera dimatikan sementara selama merekam suara demi hemat baterai; hidup otomatis setelah selesai.'],
  denied: ['Izin kamera ditolak', 'Buka pengaturan situs di Chrome (ikon gembok di address bar) → Izin → Kamera → Izinkan, lalu coba lagi.'],
  unavailable: ['Kamera tidak ditemukan', 'Perangkat ini tidak memiliki kamera yang dapat diakses oleh browser.'],
  busy: ['Kamera sedang dipakai', 'Tutup aplikasi lain yang memakai kamera, lalu coba lagi.'],
  unsupported: ['Browser tidak mendukung kamera', 'Kamera memerlukan koneksi HTTPS dan browser modern seperti Chrome terbaru.'],
  error: ['Kamera gagal dimulai', 'Coba muat ulang aplikasi atau mulai ulang browser.'],
};

const fmtMs = (ms: number) => {
  const s = Math.floor(ms / 1000);
  return `${String(Math.floor(s / 60)).padStart(2, '0')}:${String(s % 60).padStart(2, '0')}`;
};

/**
 * R69: jam perekaman TANPA re-render — menulis textContent langsung dari ref
 * (sebelumnya setState 250ms me-render ulang seluruh layar kamera 4x/dtk
 * tepat saat perekaman paling berat: encode + preview + meter bersamaan).
 */
function RecClock({ msRef }: { msRef: { current: number } }) {
  const spanRef = useRef<HTMLSpanElement | null>(null);
  useEffect(() => {
    const t = window.setInterval(() => {
      if (spanRef.current) spanRef.current.textContent = fmtMs(msRef.current);
    }, 250);
    return () => window.clearInterval(t);
  }, [msRef]);
  return <span ref={spanRef}>{fmtMs(0)}</span>;
}

const GRID_CYCLE: GridOpt[] = ['off', 'thirds', 'golden', 'center', 'level'];
// R85: lencana pendek utk ikon grid di dock PRO (label penuh ada di aria-label).
const GRID_SHORT: Record<GridOpt, string> = { off: '', thirds: '3×3', golden: 'φ', center: '+', level: 'L' };
const RESULT_LABEL: Record<ApplyResult, string> = {
  applied: 'diterapkan',
  rejected: 'DITOLAK perangkat',
  unsupported: 'tidak didukung',
};

export function CameraScreen({ account, settings, setSettings, go }: P) {
  const appName = useAppName();
  // R67: mode lanskap ringkas — perangkat sentuh yang mendatar memotret dengan
  // tombol penting saja: rana + pilihan Foto/Video (modepill) + grid + lampu +
  // tombol info. Semua layar lain dikunci portrait oleh App.tsx; kamera satu-
  // satunya yang tetap hidup mendatar. Tata letak lanskap lengkap ditunda
  // "kapan-kapan" — permintaan pengguna (biar tidak ada habisnya).
  const land = useTouchLandscape();
  const [landInfo, setLandInfo] = useState(false); // dialog penjelas mode lanskap
  const videoRef = useRef<HTMLVideoElement>(null);
  // R87: ukuran kotak pratinjau — untuk PANDUAN RASIO (WYSIWYG jujur).
  const prevRef = useRef<HTMLDivElement>(null);
  const [prect, setPrect] = useState<{ w: number; h: number } | null>(null);
  // R76: di dalam APK, seluruh jalur kamera (pratinjau/jepret/rekam/lampu/zoom/
  // fokus/EV) berpindah ke plugin native CameraX — UI ini tetap mengendalikan.
  // Rekaman yang berhenti OTOMATIS (batas 3 menit / 78 MB) kini DISIMPAN
  // (di jalur web lama hasilnya hilang diam-diam — prilaku web tak diubah
  // sesi ini, hanya jalur native yang jujur menyimpan).
  const nat = nativeCamOk();
  // R80-apk TAHAP 2: default = layar kamera full native (Activity Android —
  // pratinjau SurfaceView langsung, tombol di Java, tanpa sesi WebView).
  // "Mode pratinjau lama" bisa dipilih dari sheet bila diperlukan.
  const [fullMode, setFullMode] = useState(true);
  const [fullFacing, setFullFacing] = useState<'environment' | 'user'>(settings.facing);
  const cam = useCamera(videoRef, settings.facing, nat ? {
    fullMode,
    onRecordingAutoFinished: (blob) => {
      void (async () => {
        try { await simpanVideo(blob, true); }
        catch (e: any) { toast(`Video otomatis TIDAK tersimpan. ${e?.message ?? ''}`, 'err', 6000); }
      })();
    },
    // R77a (Bug 3): rekaman native jalan TANPA suara → beri tahu jujur saat
    // merekam juga, bukan setelah lihat hasil bisu.
    onRecordingNoAudio: () => {
      toast('Merekam TANPA suara — izin mikrofon belum diberikan. Buka Pengaturan HP → Aplikasi → izin Mikrofon untuk rekaman bersuara.', 'info', 6500);
    },
  } : undefined);
  const [flash, setFlash] = useState(0);
  // R101→R102: pemanasan worker + chunk layar ulas tetap (biaya muat pertama
  // jangan kena di momen rana). Frame beku & chip proses kini datang dari
  // useCamera (shotOverlay/shotBusy) — bertahan sampai pipeline tajam
  // BENAR-BENAR selesai + ekor pemulihan HAL, bukan sekadar 420 ms.
  useEffect(() => {
    void import('../camera/stillpipe').then((m) => m.prewarmWorker()).catch(() => { /* abaikan */ });
    void import('./ReviewScreen').catch(() => { /* abaikan */ });
  }, []);
  const [busy, setBusy] = useState(false);
  const posterRef = useRef<Blob | null>(null);
  const [remoteOn, setRemoteOn] = useState(false);
  // R54: siar live view — status siaran + form perintah remote (satu jepretan).
  const [cast, setCast] = useState<LiveCastStatus>({ pcAlive: false, p2p: 'idle', fallback: false });
  const castRef = useRef<LiveCast | null>(null);
  const remoteFormRef = useRef<{ id: string; childName: string | null; childClass: string | null; activity: string | null } | null>(null);
  const online = useOnline();
  const sync = useSyncExternalStore(subscribeSync, getSyncStatus);
  const dev = loadDevice();
  const pro = settings.pro;

  // R49: delegasi capture per perangkat (diatur admin, ikut sinkronisasi).
  // '' = bebas; 'foto' = hanya foto; 'video' = hanya video; 'blokir' = kamera mati.
  const policy = getCapPolicy();
  const vidBlocked = policy === 'foto' || policy === 'blokir'; // masuk mode video / merekam
  const fotoBlocked = policy === 'video' || policy === 'blokir'; // jepret foto / ambil frame
  const BLOKIR_MSG = 'Perangkat ini tidak didelegasikan untuk capture — hubungi admin.';

  const proRef = useRef(pro); proRef.current = pro;

  const pinchRef = useRef<{ baseDist: number; baseZoom: number } | null>(null);
  const lastZoomApply = useRef(0);
  const [focusRing, setFocusRing] = useState<{ x: number; y: number; id: number } | null>(null);
  const lastTap = useRef(0);

  // ---- Rilis 18: Mode PRO ----
  const [proOpen, setProOpen] = useState(false);
  // R85: sub-menu PRO yang terbuka dari dock ikon (null = tertutup).
  // Mengganti sheet besar: dock = kumpulan ikon; ikon ber-slider/preset/
  // watermark/kemampuan membuka modal kecil ini — tinggal klik-klik.
  const [proSub, setProSub] = useState<null | 'preset' | 'ev' | 'iso' | 'wb' | 'focus' | 'wm' | 'caps'>(null);
  const [countdown, setCountdown] = useState<number | null>(null);
  const cdRef = useRef(0);
  const cdTimer = useRef(0);
  const [proResult, setProResult] = useState<Partial<Record<ProKey, ApplyResult>>>({});
  const [proSlide, setProSlide] = useState<{ ev: number | null; iso: number | null; wbK: number | null; focusDist: number | null }>({ ev: null, iso: null, wbK: null, focusDist: null });
  const slideTimers = useRef<Record<string, number>>({});
  const [tilt, setTilt] = useState<number | null>(null);
  const [tiltKnown, setTiltKnown] = useState(false);
  const [geoState, setGeoState] = useState<'off' | 'seek' | 'ok' | 'denied' | 'error'>('off');
  const geoRef = useRef<GpsFix | null>(null);
  const histRef = useRef<HTMLCanvasElement | null>(null);
  const peakRef = useRef<HTMLCanvasElement | null>(null);
  const statsRef = useRef<FrameStats | null>(null);
  const appliedRef = useRef(false);

  const photos = useDb(() => listPhotos(account.id), [account.id], []);
  const last = photos.find((p) => p.state !== 'delete_pending');
  const drafts = photos.filter((p) => p.state === 'needs_review');
  const pending = photos.filter((p) => ['ready_to_upload', 'uploading', 'upload_failed', 'quota_blocked'].includes(p.state)).length;
  const failed = photos.some((p) => p.state === 'upload_failed' || p.state === 'quota_blocked');
  const thumb = useDb(async () => (last ? (await getThumb(last.id)) ?? null : null), [last?.id], null as Blob | null);
  const thumbUrl = useObjectUrl(thumb);
  const lastNamed = photos.find((p) => p.childName);
  // R47: pra-jepret — daftar anak & project utk form, panel persenjataan di pratinjau.
  const children = useDb(() => listChildren(account.id), [account.id], []);
  const projects = useDb(() => listProjects(account.id), [account.id], []);
  const [preCapOpen, setPreCapOpen] = useState(false);
  // R82-apk Tahap 11: keterangan project (next-banner) bisa disembunyikan —
  // digantikan tombol info transparan; status disimpan per perangkat.
  const [preHide, setPreHide] = useState(() => {
    try { return localStorage.getItem('ncam.preCapHide') === '1'; } catch { return false; }
  });
  const togglePreHide = (hide: boolean) => {
    setPreHide(hide);
    try { localStorage.setItem('ncam.preCapHide', hide ? '1' : '0'); } catch { /* sesaat gagal */ }
  };
  // R56: mode rekam suara — mic di samping thumbnail; kamera mati selama modal mic terbuka.
  const [recOpen, setRecOpen] = useState(false);
  const waveRef = useRef<HTMLCanvasElement | null>(null);

  const upPct = sync.upload && sync.upload.total > 0 ? Math.min(100, Math.floor((sync.upload.loaded / sync.upload.total) * 100)) : 0;

  const setPro = (p: Partial<typeof pro>) => setSettings({ pro: { ...proRef.current, ...p } });

  // ---- R47: persenjataan pra-jepret ----
  const pre = settings.preCap;
  const activeType = projects.find((p) => p.name === settings.activityName)?.type || 'per_anak';
  const isUmumActive = activeType === 'umum';
  const armedNames = isUmumActive ? [] : (pre?.names ?? []);
  const armed = isUmumActive || armedNames.length > 0;

  // Sesi lama (pra-R47) masih punya pendingChild tanpa preCap -> konversi sekali.
  useEffect(() => {
    if (!settings.preCap && settings.pendingChild) {
      setSettings({ preCap: { names: [settings.pendingChild.name], className: settings.pendingChild.className, note: '' } });
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  /** Boleh finalisasi otomatis? (umum: tanpa nama; lain: wajib ada nama + project diizinkan R44) */
  function armedFinalizable(): boolean {
    if (isProjectLimited() && settings.activityName && !projects.some((p) => nameKey(p.name) === nameKey(settings.activityName))) return false;
    if (isUmumActive) return true;
    return armedNames.length > 0;
  }

  async function finalizeArmed(rec: PhotoRec): Promise<boolean> {
    if (!armedFinalizable()) return false;
    try {
      await finalizeDraft(rec.id, {
        childName: armedNames[0] ?? '', className: isUmumActive ? '' : (pre?.className ?? ''),
        activityName: settings.activityName, note: pre?.note ?? '', extraNames: armedNames.slice(1),
      }, !isUmumActive);
      return true;
    } catch (e: any) {
      toast(`Gagal memberi nama otomatis — masuk draf ulas. ${e?.message ?? ''}`, 'err', 5000);
      return false;
    }
  }

  /** R47: anak berikutnya (checklist berurutan). Foto bersama hanya menandai anak PERTAMA. */
  async function advanceChecklist(name: string) {
    if (settings.seq === false || !name) return;
    const kids = await listChildren(account.id);
    const key = nameKey(name);
    const justRec = kids.find((k) => nameKey(k.name) === key);
    const all = await listPhotos(account.id);
    const act = settings.activityName;
    const shot = new Set(
      all.filter((p) => p.state !== 'delete_pending' && p.childName && (!act || p.activityName === act))
        .map((p) => nameKey(p.childName)),
    );
    const nxt = nextChild(kids, shot, key, justRec?.className);
    if (nxt) {
      setSettings({ pendingChild: { name: nxt.name, className: nxt.className }, preCap: { names: [nxt.name], className: nxt.className, note: pre?.note ?? '' } });
      toast(`Berikutnya: ${nxt.name}`, 'info', 1800);
    } else {
      setSettings({ pendingChild: null, preCap: null });
      toast('Semua anak dalam project ini sudah difoto 🎉', 'ok', 2600);
    }
  }

  async function warnStorage() {
    try {
      const est = await navigator.storage?.estimate?.();
      if (est?.usage != null && est.quota != null && est.quota > 0 && est.usage / est.quota > 0.9) {
        toast('Penyimpanan perangkat hampir penuh — hasil berikutnya berisiko gagal tersimpan.', 'err', 5000);
      }
    } catch { /* abaikan */ }
  }

  /** R80-apk: inti penyimpanan foto — dipakai doShoot (jalur biasa) DAN layar
   *  kamera full native. Melempar galat; pemanggil yang menata toast + busy. */
  async function simpanShot(blob: Blob, sharp?: Promise<Blob | null>): Promise<void> {
    const rf = remoteFormRef.current; // R54: form perintah remote (bila ada)
    const rec = await saveDraft(account.id, blob, rf?.activity || settings.activityName);
    // Tanda lokasi (khusus perangkat ini, tidak diunggah ke cloud).
    const fix = geoRef.current;
    if (proRef.current.geo && fix && Date.now() - fix.at < 120_000) {
      await putPhoto({ ...rec, gps: { lat: fix.lat, lon: fix.lon, acc: fix.acc, at: fix.at } }).catch(() => {});
    }
    setFlash((n) => n + 1);
    navigator.vibrate?.(15);
    // R102: daftarkan upgrade diam-diam — versi tajam menyusul menggantikan
    // isi draf (blob, ukuran, thumbnail) saat siap; layar ulas menyegarkan
    // sendiri lewat emitChange. Jalur REMOTE & pra-jepret MENUNGGU versi
    // tajam (hasil yang terkirim/terunggah harus final); jalur biasa
    // langsung ke form — itulah "instan".
    if (sharp) planUpgrade(rec.id, sharp, upgradeDraft);
    if (sharp && (rf || armed)) await awaitUpgrade(rec.id);
    // R54: jepretan remote — form Ruang Kendali menang utk jepretan ini,
    // pratinjau SELALU dikirim (jalur lama tanpa form pun), checklist lokal tak digeser.
    if (rf) {
      if (rf.childName || rf.childClass || rf.activity) {
        try {
          await finalizeDraft(rec.id, {
            childName: rf.childName ?? '', className: rf.childClass ?? '',
            activityName: rf.activity || settings.activityName, note: '', extraNames: [],
          }, !!rf.childName);
          toast(`Tersimpan (remote): ${rf.childName || 'dokumentasi umum'}`, 'ok', 1800);
          void sendPrecap(rf.id, rec.id);
          return;
        } catch (e: any) {
          toast(`Form remote gagal diterapkan — masuk draf ulas. ${e?.message ?? ''}`, 'err', 5000);
        }
      }
      void sendPrecap(rf.id, rec.id);
      // tanpa form / form gagal → lanjut alur lokal (persenjataan HP / draf ulas).
    }
    // R47: pra-jepret — bila dipersenjatai, langsung bernama & masuk antrean unggah.
    if (await finalizeArmed(rec)) {
      const warn = proRef.current.expo ? verdictToast(expoVerdict(statsRef.current)) : undefined;
      toast(warn ?? (armedNames.length ? `Tersimpan: ${armedNames.join(', ')}` : 'Tersimpan (dokumentasi umum)'), warn ? 'info' : 'ok', warn ? 4600 : 1500);
      await advanceChecklist(armedNames[0] ?? '');
      return;
    }
    if (proRef.current.expo) {
      const warn = verdictToast(expoVerdict(statsRef.current));
      toast(warn ?? 'Foto diamankan di perangkat', warn ? 'info' : 'ok', warn ? 4600 : 1200);
    } else {
      toast('Foto diamankan di perangkat', 'ok', 1200);
    }
    go('review', rec.id);
  }

  async function doShoot() {
    if (busy || cam.status !== 'live') return;
    // R102: pipeline tajam jepretan sebelumnya masih berjalan di belakang
    // (mis. pengguna kembali ke kamera <2–4 dtk)? Larang menabrak — sensor
    // tak boleh di-bump dua kali sekaligus.
    if (cam.shotBusy || shotPipelineBusy()) {
      toast('Foto sebelumnya masih difinalisasi — sesaat lagi…', 'info', 1600);
      return;
    }
    await warnStorage();
    setBusy(true);
    try {
      // R102 INSTAN-JEPRET: quick = frame pratinjau → JPEG (±100–300 ms) →
      // draf + form ulas TERBUKA SEKETIKA. sharp = still sensor penuh +
      // pencocokan ISI + encode, dikerjakan di belakang; hasilnya menyusul
      // menggantikan isi draf (planUpgrade di simpanShot). Lompatan sensor
      // ("zoom sendiri") tak terlihat: layar kamera sudah pindah ke form —
      // dan frame beku menutupinya bila pengguna balik lebih cepat.
      const two = cam.captureTwo({
        aspect: proRef.current.aspect,
        watermark: proRef.current.wmOn ? proRef.current.watermark : '',
      });
      const blob = await two.quick;
      await simpanShot(blob, two.sharp);
    } catch (e: any) {
      remoteFormRef.current = null;
      toast(`Foto TIDAK tersimpan. ${e?.message ?? ''}`, 'err', 6000);
    } finally { setBusy(false); }
  }

  function cancelCountdown() {
    window.clearInterval(cdTimer.current);
    cdRef.current = 0;
    setCountdown(null);
  }

  function beginCountdown(n: number) {
    cancelCountdown();
    cdRef.current = n;
    setCountdown(n);
    navigator.vibrate?.(25);
    cdTimer.current = window.setInterval(() => {
      cdRef.current -= 1;
      if (cdRef.current <= 0) {
        window.clearInterval(cdTimer.current);
        setCountdown(null);
        void doShoot();
      } else {
        setCountdown(cdRef.current);
        navigator.vibrate?.(15);
      }
    }, 1000);
  }

  function fireShutter() {
    if (fotoBlocked) { toast(policy === 'blokir' ? BLOKIR_MSG : 'Perangkat Anda didelegasikan Untuk Video', 'info', 4200); return; } // R49
    if (cam.mode === 'video') return; // diatur tombol rana video
    if (proRef.current.timer > 0 && countdown == null) { beginCountdown(proRef.current.timer); return; }
    void doShoot();
  }

  /** R76: inti penyimpanan video — dipakai tombol berhenti DAN berhenti-otomatis
   *  (batas 3 menit / 78 MB di jalur native; hasil take tidak hilang diam-diam). */
  /** R82-apk: + posterOverride — poster video dari layar kamera full native
   *  (undefined = pakai posterRef seperti jalur lama; null = tanpa poster). */
  async function simpanVideo(blob: Blob, auto: boolean, posterOverride?: Blob | null) {
    if (!blob.size) {
      // R77i: sebut ALASANNYA — diagnosa lapangan jadi punya data nyata,
      // bukan sekadar "kosong" (none = perekam tak pernah aktif; error = galat
      // Finalize; 0 byte = take benar-benar tanpa data).
      const si = cam.lastRecStop();
      const kenapa = si?.none ? 'perekam tidak pernah aktif' : si?.error ? si.error : '0 byte';
      const dur = typeof si?.ms === 'number' && si.ms > 0 ? ` · ${Math.round(si.ms / 1000)} dtk` : '';
      toast(`Rekaman kosong — tidak disimpan (${kenapa}${dur}).`, 'err', 6500);
      return;
    }
    const poster = posterOverride !== undefined ? posterOverride : posterRef.current;
    const rec = await saveDraft(account.id, blob, settings.activityName, 'video', poster ?? undefined);
    setFlash((n) => n + 1);
    if (await finalizeArmed(rec)) {
      toast(armedNames.length ? `Video tersimpan: ${armedNames.join(', ')}` : 'Video tersimpan (dokumentasi umum)', 'ok', auto ? 3200 : 1500);
      await advanceChecklist(armedNames[0] ?? '');
      return;
    }
    toast(auto ? 'Rekaman berhenti otomatis (batas durasi/ukuran) & tersimpan.' : 'Video diamankan di perangkat', 'ok', auto ? 3200 : 1200);
    if (!auto) go('review', rec.id);
  }

  async function startVideo() {
    if (busy || cam.status !== 'live' || cam.recording) return;
    if (vidBlocked) { toast(policy === 'blokir' ? BLOKIR_MSG : 'Perangkat Anda didelegasikan Untuk Foto', 'info', 4200); return; } // R49
    // R77a: perangkat ini menolak kombinasi use-case rekam (dilaporkan jujur
    // oleh open sejak R77a — dulu hanya ditolak samar saat menekan rekam).
    if (nat && cam.videoOk === false) {
      toast('Perekaman video tidak didukung perangkat ini — mode FOTO tetap berfungsi normal.', 'err', 5200);
      return;
    }
    await warnStorage();
    setBusy(true);
    try {
      const poster = await cam.capturePoster();
      if (!(await cam.startRec())) throw new Error('Perekaman tidak dapat dimulai di perangkat ini.'); // R76: kini async (native)
      posterRef.current = poster;
      navigator.vibrate?.(10);
    } catch (e: any) {
      toast(`Video TIDAK merekam. ${e?.message ?? ''}`, 'err', 6000);
    } finally { setBusy(false); }
  }

  async function stopVideo() {
    if (busy || !cam.recording) return;
    setBusy(true);
    try {
      const blob = await cam.stopRec();
      await simpanVideo(blob, false);
    } catch (e: any) {
      toast(`Video TIDAK tersimpan. ${e?.message ?? ''}`, 'err', 6000);
    } finally { setBusy(false); }
  }

  // ---- R80-apk TAHAP 2: layar kamera full native (Activity Android) ----
  // Jalur jepret/rekam paling cepat: pratinjau SurfaceView langsung + tombol
  // di Java. Hasil berkas dibaca per-bongkah (nativeReadFile) lalu masuk alur
  // simpan yang SAMA (simpanShot/simpanVideo) — nama, checklist, unggahan.
  async function bukaFull(kind: 'photo' | 'video') {
    if (busy) return;
    if (kind === 'photo' && fotoBlocked) { toast(policy === 'blokir' ? BLOKIR_MSG : 'Perangkat Anda didelegasikan Untuk Video', 'info', 4200); return; } // R49
    if (kind === 'video' && vidBlocked) { toast(policy === 'blokir' ? BLOKIR_MSG : 'Perangkat Anda didelegasikan Untuk Foto', 'info', 4200); return; } // R49
    setBusy(true);
    try {
      await warnStorage();
      const tier = getWorkspaceCompression();
      const lowEnd = isLowEndDevice((navigator as any).deviceMemory, navigator.hardwareConcurrency);
      const pro = proRef.current;
      const r = await nativeFullCapture({
        kind,
        facing: fullFacing === 'user' ? 'front' : 'back',
        quality: nativeVideoQuality(lowEnd, tier),
        bps: tier === 'original' ? 12_000_000 : tier === 'low' ? 8_000_000 : videoSpec(tier).bps,
        // R82-apk Tahap 4: pengaturan Pro kini dihormati di layar native
        aspect: pro.aspect,
        wm: pro.wmOn ? pro.watermark : '',
        timer: pro.timer,
        grid: pro.grid,
        // R82-apk Tahap 5: alat bantu lanjutan + EV tersimpan (stop)
        histogram: pro.histogram,
        peaking: pro.peaking,
        expo: pro.expo,
        ev: pro.ev ?? null,
      });
      if (r?.denied) { toast('Izin kamera belum diberikan — buka Pengaturan HP → Aplikasi → aplikasi ini → Izin → Kamera.', 'err', 5200); return; }
      if (!r || r.none) { toast(`${kind === 'video' ? 'Rekaman' : 'Jepretan'} gagal — kamera native tidak menghasilkan berkas.`, 'err', 5200); return; }
      if (!r.path) return; // layar ditutup tanpa mengambil — biasa
      // R82-apk Tahap 9: pengguna boleh ganti FOTO/VIDEO di layar native —
      // ikuti kind HASIL, bukan kind tombol yang dipakai membuka.
      const k: 'photo' | 'video' = r.kind === 'video' ? 'video' : 'photo';
      const blob = await nativeReadFile(r.path, k === 'video' ? 'video/mp4' : 'image/jpeg', r.bytes || undefined);
      const pl = nativeCamPlugin();
      if (pl) void pl.release({ path: r.path }).catch(() => {});
      if (k === 'photo') {
        // R82-apk Tahap 5: stats bingkai native → vonis eksposur yang sama dgn
        // web (simpanShot membaca statsRef). Usia ≤4 dtk = segar (expoVerdict).
        if (r.stMean != null && (r.stAgeMs ?? 1e9) < 4000) {
          statsRef.current = {
            mean: r.stMean, clipLow: 0, clipHigh: 0, sharp: r.stSharp ?? 0,
            bins: new Uint32Array(64), at: Date.now() - (r.stAgeMs ?? 0),
          };
        }
        await simpanShot(blob);
      } else {
        // R82-apk: poster video dari Java (bingkai @0,1 dtk) — bila ada;
        // null = tanpa poster (agar poster lama sisa sesi sebelumnya tak nyangkut).
        let poster: Blob | null | undefined = undefined;
        if (r.posterPath) {
          try {
            poster = await nativeReadFile(r.posterPath, 'image/jpeg', r.posterBytes || undefined);
          } catch { poster = null; } // poster gagal — video tetap disimpan
          if (pl) void pl.release({ path: r.posterPath }).catch(() => {});
        } else {
          poster = null;
        }
        await simpanVideo(blob, false, poster);
      }
    } catch (e: any) {
      remoteFormRef.current = null;
      toast(`${kind === 'video' ? 'Video' : 'Foto'} TIDAK tersimpan. ${e?.message ?? ''}`, 'err', 6000);
    } finally { setBusy(false); }
  }

  /** AMBIL FRAME SAAT MEREKAM: momen tertangkap sebagai foto, diberi nama setelahnya. */
  async function grabNow() {
    if (busy || !cam.recording) return;
    if (fotoBlocked) { toast(policy === 'blokir' ? BLOKIR_MSG : 'Perangkat Anda didelegasikan Untuk Video', 'info', 4200); return; } // R49: frame = foto
    try {
      const blob = await cam.grabFrame({ aspect: proRef.current.aspect, watermark: proRef.current.wmOn ? proRef.current.watermark : '' });
      const rec = await saveDraft(account.id, blob, settings.activityName, 'photo');
      navigator.vibrate?.(15);
      // R47: frame ikut persenjataan pra-jepret (tanpa menggeser checklist —
      // beberapa frame per anak wajar saat merekam).
      if (await finalizeArmed(rec)) toast(`Frame momen tersimpan: ${armedNames.join(', ') || 'dokumentasi umum'}`, 'ok', 2600);
      else toast('Frame momen tersimpan sebagai foto — beri nama setelah selesai merekam', 'ok', 2600);
    } catch (e: any) {
      toast(`Frame gagal diambil. ${e?.message ?? ''}`, 'err', 4000);
    }
  }

  // ---- Mode Remote ----
  const busyRef = useRef(false); busyRef.current = busy;
  const recRef = useRef(false); recRef.current = cam.recording;
  const liveRef = useRef(false); liveRef.current = cam.status === 'live';
  const shootRef = useRef(fireShutter); shootRef.current = fireShutter;

  useEffect(() => {
    if (!remoteOn || !online) return;
    let alive = true;
    const tick = async () => {
      if (!alive || busyRef.current || recRef.current || document.hidden || !liveRef.current) return;
      try {
        const r = await api.shutterPending();
        if (alive && r.pending && !busyRef.current && !recRef.current) {
          // R54: simpan id + form Ruang Kendali utk jepretan ini (null = jalur lama).
          remoteFormRef.current = { id: r.id ?? '', childName: r.childName ?? null, childClass: r.childClass ?? null, activity: r.activity ?? null };
          navigator.vibrate?.(30);
          void shootRef.current();
        }
      } catch (e: any) {
        if (e instanceof ApiError && e.status === 401) {
          setRemoteOn(false);
          toast('Sesi berakhir — mode Remote dimatikan.', 'err');
        }
      }
    };
    void tick();
    const t = setInterval(tick, 1200);
    return () => { alive = false; clearInterval(t); };
  }, [remoteOn, online]);

  // R54: mode siar — berjalan bersama Mode Remote (poll perintah tetap di effect atas).
  // WebRTC answerer + fallback snapshot + wake lock; matikan otomatis saat bye/401.
  // R76: di jalur native TIDAK ada MediaStream utk diklon ke WebRTC — getVideo
  // balik null sehingga P2P tidak pernah dijawab & laptop otomatis beralih ke
  // mode snapshot (CCTV); snapshot native disuplai lewat grab (PreviewView).
  useEffect(() => {
    if (!remoteOn || !online) return;
    const lc = new LiveCast(() => (nat ? null : videoRef.current), {
      onStatus: setCast,
      onPcSeen: () => toast('Laptop masuk sesi — siaran bidangan aktif.', 'ok', 2400),
      onP2pConnected: () => toast('Siaran P2P tersambung — video mengalir langsung.', 'ok', 2400),
      onFallback: () => toast('P2P tidak lancar — mode snapshot (CCTV) aktif.', 'info', 3200),
      onBye: () => { toast('Laptop menutup sesi live.', 'info', 2600); setRemoteOn(false); },
      onAuthError: () => { toast('Sesi berakhir — mode Remote dimatikan.', 'err'); setRemoteOn(false); },
    }, nat ? () => nativeGrabDataUrl(480, 0.55) : undefined);
    castRef.current = lc;
    void lc.start();
    return () => { lc.stop(true); castRef.current = null; };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [remoteOn, online]);

  // R56: mode rekam suara — kamera dimatikan selama modal mic terbuka (hemat baterai,
  // sumber daya dialihkan ke perekaman suara); hidup lagi otomatis saat ditutup.
  useEffect(() => {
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
  }, []);

  // R57: meter puncak L/R (hijau→kuning→merah, peak-hold) saat merekam video —
  // menggantikan gelombang R56 yang menutupi tombol Frame. Ringan (analyser
  // 1024 tanpa destination, ±30fps), semi-transparan di pojok kiri bawah;
  // hanya bila video punya trek audio (tanpa mikrofon: rekaman tetap jalan).
  useEffect(() => {
    const cv = waveRef.current;
    const st = cam.streamRef.current;
    if (!cam.recording || !cv || !st || !st.getAudioTracks().length) return;
    const pm = new PeakMeter();
    const ok = pm.attach(st, cv);
    return () => { if (ok) pm.detach(); };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [cam.recording]);

  /** R54: kirim pratinjau kecil hasil jepretan remote ke Ruang Kendali (laptop). */
  async function sendPrecap(id: string, recId: string) {
    try {
      if (!id) return;
      const t = await getThumb(recId);
      if (!t) return;
      const data = await new Promise<string>((res, rej) => {
        const fr = new FileReader();
        fr.onload = () => res(String(fr.result));
        fr.onerror = () => rej(fr.error);
        fr.readAsDataURL(t);
      });
      if (!data.startsWith('data:image/') || data.length > 180_000) return;
      await api.shutterPrecap(id, data);
    } catch { /* pratinjau opsional — jangan ganggu alur utama */ }
  }

  async function fireRemote() {
    try { await api.shutter(); toast('Perintah jepret terkirim — HP dalam mode Remote akan memotret.', 'ok', 2500); }
    catch (e: any) { toast(e?.message ?? 'Gagal mengirim perintah.', 'err'); }
  }

  // ---- R76: LAPORKAN POSISI AREA PRATINJAU ke overlay native (PreviewView) ----
  // Overlay mengikuti elemen <video>: ResizeObserver menangkap perubahan tata
  // letak (mode lanskap R67, banner draf, dsb) tanpa re-render. Ketukan tetap
  // tembus ke WebView (overlay tidak clickable) — semua kontrol web hidup.
  // R77i: jawaban {above} ditangani — fallback Java memindahkan pratinjau KE
  // DEPAN WebView (di belakang tak pernah mengalir di perangkat itu) → kelas
  // html.natcam dilepas agar DOM kembali normal (tak perlu jendela transparan).
  useEffect(() => {
    if (!nat) return;
    const v = videoRef.current;
    if (!v) return;
    const kirim = () => {
      const r = v.getBoundingClientRect();
      if (r.width > 0 && r.height > 0) {
        void nativeSetFrame({ x: r.left, y: r.top, w: r.width, h: r.height }).then((above) => {
          if (above) document.documentElement.classList.remove('natcam'); // R77i fallback
        });
      }
    };
    kirim();
    const ro = new ResizeObserver(kirim);
    ro.observe(v);
    window.addEventListener('resize', kirim);
    return () => {
      ro.disconnect();
      window.removeEventListener('resize', kirim);
      void nativeSetFrame(null); // sembunyikan overlay saat layar kamera ditutup
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [nat]);

  // ---- R77i (akar "viewfinder abu-abu" vc5): kirim ulang rect SETELAH open
  // selesai. Dulu rect pertama tiba SEBELUM PreviewView dibuat Java (dibuang)
  // dan ResizeObserver tak pernah memicu lagi (ukuran <video> tak berubah) —
  // overlay menggantung 0×0 selamanya. Kirim ulang saat status menjadi 'live'
  // menjamin applyFrameInternal berjalan pada tampilan yang sudah ada.
  // Kirim ulang kedua (+4,2 dtk) mengambil sinyal {above} bila fallback Java
  // (cek stream 3 dtk) baru saja memindahkan pratinjau ke depan WebView. ----
  useEffect(() => {
    if (!nat || cam.status !== 'live') return;
    const v = videoRef.current;
    if (!v) return;
    const kirim = () => {
      const r = v.getBoundingClientRect();
      if (r.width > 0 && r.height > 0) {
        void nativeSetFrame({ x: r.left, y: r.top, w: r.width, h: r.height }).then((above) => {
          if (above) document.documentElement.classList.remove('natcam'); // R77i fallback
        });
      }
    };
    kirim();
    const t = window.setTimeout(kirim, 4200); // R77i: ambil sinyal above pasca-cek-3-dtk Java
    return () => { window.clearTimeout(t); };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [nat, cam.status]);

  // ---- R77a (Bug 1 "UI tertutup pratinjau"): pratinjau native kini DI BELAKANG
  // WebView. Saat kamera native HIDUP, rantai latar DOM (body → .app → .cam →
  // .preview) dibikin transparan lewat kelas html.natcam — PreviewView
  // terlihat menembus "jendela" itu dan SEMUA kontrol web melapis di atasnya.
  // Di luar momen itu (PWA, kamera jeda/awal) tampilan biasa — nol perubahan. ----
  useEffect(() => {
    document.documentElement.classList.toggle('natcam', nat && cam.status === 'live');
    return () => { document.documentElement.classList.remove('natcam'); };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [nat, cam.status]);

  // ---- Loop histogram + focus peaking (menggambar langsung ke kanvas, tanpa re-render) ----
  // R69: jarak antar putaran kini ADAPTIF dari gubernur performa (260ms normal,
  // 520ms saat HP kewalahan) — dibaca ulang tiap putaran, bukan dikunci saat mount.
  // R76: jalur native tak punya <video> berframe — analisis dilewati (jujur).
  const anaMsRef = useRef(260);
  useEffect(() => {
    if (nat) return;
    let id = 0;
    const step = () => {
      id = window.setTimeout(step, anaMsRef.current);
      const v = videoRef.current;
      if (!v || document.hidden) return;
      const p = proRef.current;
      const wantHist = p.histogram;
      const wantPeak = p.peaking && !recRef.current; // berhenti saat merekam demi kelancaran video
      if (!wantHist && !wantPeak && !p.expo) return;
      const stats = processFrame(v, wantHist ? histRef.current : null, wantPeak ? peakRef.current : null);
      if (stats) statsRef.current = stats;
    };
    id = window.setTimeout(step, anaMsRef.current);
    return () => window.clearTimeout(id);
  }, []);

  // ---- R69: GUBERNUR PERFORMA pratinjau ----
  // Ukur fps pratinjau tiap detik (getVideoPlaybackQuality; perangkat tanpa
  // API ini → gubernur nonaktif, jujur, tanpa data palsu). Eskalasi bertingkat:
  //   level 1 -> analisis bingkai dilambatkan (260->520ms);
  //   level 2 -> pratinjau diturunkan ke 720p lewat applyConstraints.
  // DIJEDA selama merekam (mengubah resolusi di tengah rekam berisiko merusak
  // perekaman) dan saat tab tersembunyi. Pemulihan hanya melonggarkan kadens
  // analisis; resolusi kembali penuh saat stream hidup ulang (ganti kamera/
  // mode) — tanpa flip-flop. Logika keputusan ada di lib/perf.ts (teruji).
  const perfLvRef = useRef(0);
  const perfDownedRef = useRef(false);
  useEffect(() => {
    if (nat) return; // R76: gubernur fps web tak relevan di jalur native
    if (cam.status !== 'live') return;
    const v = videoRef.current;
    if (!v || typeof (v as any).getVideoPlaybackQuality !== 'function') return;
    perfLvRef.current = 0;      // stream baru = kesempatan baru (resolusi awal segar)
    anaMsRef.current = 260;
    perfDownedRef.current = false;
    let frames0 = -1;
    let t0 = 0;
    const samples: number[] = [];
    let hidup = true;
    const turunkan = async () => {
      if (perfDownedRef.current) return;
      const trk = cam.streamRef.current?.getVideoTracks()[0];
      if (!trk) return;
      try {
        await trk.applyConstraints({ width: { ideal: 1280 }, height: { ideal: 720 } });
        const st = trk.getSettings();
        if ((st.width ?? 1e9) <= 1300) {
          perfDownedRef.current = true;
          toast('Mode hemat performa aktif — pratinjau diturunkan ke 720p supaya mulus. Foto tetap disimpan dari kualitas terbaik yang didukung browser ini.', 'info', 5200);
        }
      } catch { /* perangkat menolak — gubernur diam saja */ }
    };
    const ukur = () => {
      if (!hidup) return;
      // R75: bump momen-jepret sedang aktif — frame bisa sesaat beku/berubah
      // ukuran; jangan sampel & reset jangkar supaya gubernur tidak salah baca
      // (penurunan 720p permanen karena satu jepretan = bug, bukan hemat).
      if (cam.capBusyRef.current) { frames0 = -1; t0 = 0; return; }
      const nowP = performance.now();
      let q: { totalVideoFrames?: number } | null = null;
      try { q = (v as any).getVideoPlaybackQuality() as { totalVideoFrames?: number }; } catch { q = null; }
      if (q && typeof q.totalVideoFrames === 'number') {
        if (frames0 >= 0 && t0 > 0 && nowP > t0) {
          const fps = ((q.totalVideoFrames - frames0) * 1000) / (nowP - t0);
          if (fps > 0 && fps < 120) samples.push(fps);
        }
        frames0 = q.totalVideoFrames;
        t0 = nowP;
      }
      if (samples.length > 16) samples.shift();
      if (recRef.current || document.hidden || samples.length < 3) return;
      const putusan = nextPerfLevel(perfLvRef.current, samples);
      if (putusan.action === 'tetap') return;
      perfLvRef.current = putusan.level;
      anaMsRef.current = analysisIntervalMs(putusan.level);
      if (putusan.action === 'perketat') toast('Pratinjau terasa berat — analisis bingkai dilambatkan otomatis biar tetap mulus.', 'info', 3000);
      else if (putusan.action === 'turunkan-resolusi') void turunkan();
      // 'longgarkan': pemulihan senyap, tanpa gebyur
    };
    const t = window.setInterval(ukur, 1000);
    return () => { hidup = false; window.clearInterval(t); };
  }, [cam.status]);

  // R69: gerbang pembaruan waterpass (tiltShouldUpdate — lihat lib/perf.ts).
  const tiltGateRef = useRef<{ v: number | null; at: number }>({ v: null, at: 0 });
  // ---- Waterpas: sensor kemiringan (best-effort; iPhone butuh izin) ----
  useEffect(() => {
    if (pro.grid !== 'level') return;
    let got = false;
    const h = (e: DeviceOrientationEvent) => {
      if (e.beta == null && e.gamma == null) return;
      got = true;
      setTiltKnown(true);
      const landscape = !matchMedia('(orientation: portrait)').matches;
      let t = landscape ? (e.beta ?? 0) : (e.gamma ?? 0);
      if (t > 90) t = 180 - t;
      if (t < -90) t = -180 - t;
      // R69: sensor datang +-60Hz — tanpa gerbang ini setTilt me-render ulang
      // SELURUH layar kamera 60x/dtk saat waterpass aktif. Kini: >=100ms DAN
      // geser >=0,5 derajat (atau barusan lewat titik datar). Lihat lib/perf.ts.
      const nowP = performance.now();
      if (!tiltShouldUpdate(tiltGateRef.current.v, t, tiltGateRef.current.at, nowP)) return;
      tiltGateRef.current = { v: t, at: nowP };
      setTilt(t);
    };
    addEventListener('deviceorientation', h);
    const to = window.setTimeout(() => { if (!got) setTiltKnown(false); }, 1600);
    return () => { removeEventListener('deviceorientation', h); window.clearTimeout(to); };
  }, [pro.grid]);

  // ---- Tanda lokasi (GPS) ----
  useEffect(() => {
    if (!pro.geo) { geoRef.current = null; setGeoState('off'); return; }
    if (!('geolocation' in navigator)) {
      setGeoState('error');
      toast('Perangkat ini tidak mendukung pembacaan lokasi.', 'err', 4000);
      setSettings({ pro: { ...proRef.current, geo: false } });
      return;
    }
    setGeoState('seek');
    const w = navigator.geolocation.watchPosition(
      (p) => {
        geoRef.current = { lat: p.coords.latitude, lon: p.coords.longitude, acc: p.coords.accuracy, at: p.timestamp };
        setGeoState('ok');
      },
      (e) => {
        if (e.code === e.PERMISSION_DENIED) {
          setGeoState('denied');
          toast('Izin lokasi ditolak — tanda lokasi dimatikan. Aktifkan izin lokasi untuk situs ini bila ingin memakainya.', 'err', 5200);
          setSettings({ pro: { ...proRef.current, geo: false } });
        } else {
          setGeoState('error');
          toast('Lokasi belum terbaca (dalam ruangan sering begini) — foto tetap bisa diambil tanpa tanda lokasi.', 'info', 4600);
        }
      },
      { enableHighAccuracy: true, maximumAge: 5000, timeout: 20000 },
    );
    return () => navigator.geolocation.clearWatch(w);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [pro.geo]);

  // ---- Terapkan ulang EV/ISO/WB tersimpan setiap kali kamera (re)dimulai ----
  useEffect(() => {
    if (cam.status !== 'live' || !cam.caps) { appliedRef.current = false; return; }
    if (appliedRef.current) return;
    appliedRef.current = true;
    const p = proRef.current;
    if (p.ev != null) void cam.applyPro('ev', p.ev);
    if (p.iso != null) void cam.applyPro('iso', p.iso);
    if (p.wbK != null) void cam.applyPro('wb', p.wbK);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [cam.status, cam.caps]);

  useEffect(() => () => { window.clearInterval(cdTimer.current); }, []);

  // ---- Kendali PRO ----
  async function applyProCtl(key: ProKey, value: number | null) {
    const r = await cam.applyPro(key, value);
    setProResult((s) => ({ ...s, [key]: r }));
    if (r === 'unsupported' && value != null) {
      toast('Perangkat ini tidak mendukung kendali tersebut (umum di iPhone/iOS) — dipulihkan ke otomatis.', 'info', 3600);
    }
    // Bila perangkat MENOLAK nilai manual, pulihkan ke otomatis agar label tidak berbohong.
    if (r === 'rejected' && value != null) void cam.applyPro(key, null);
    if (key === 'ev') setPro({ ev: r === 'applied' ? value : null });
    if (key === 'iso') setPro({ iso: r === 'applied' ? value : null });
    if (key === 'wb') setPro({ wbK: r === 'applied' ? value : null });
  }

  function slidePro(key: 'ev' | 'iso' | 'wbK' | 'focusDist', v: number) {
    setProSlide((s) => ({ ...s, [key]: v }));
    window.clearTimeout(slideTimers.current[key]);
    slideTimers.current[key] = window.setTimeout(() => {
      if (key === 'focusDist') void applyProCtl('focus', v);
      else void applyProCtl(key === 'wbK' ? 'wb' : key, v);
    }, 420);
  }

  async function resetProAll() {
    await cam.resetPro();
    setPro({ ev: null, iso: null, wbK: null });
    setProResult({});
    setProSlide((s) => ({ ...s, focusDist: null }));
    toast('EV/ISO/WB/Fokus dikembalikan ke otomatis (best-effort perangkat).', 'ok', 2600);
  }

  async function selectGrid(g: GridOpt) {
    if (g === 'level' && !tiltKnown) {
      try {
        const DOE = DeviceOrientationEvent as unknown as { requestPermission?: () => Promise<string> };
        if (typeof DOE?.requestPermission === 'function') {
          const r = await DOE.requestPermission();
          if (r !== 'granted') toast('Izin sensor kemiringan tidak diberikan — waterpas tampil tanpa data kemiringan.', 'info', 3200);
        }
      } catch { /* abaikan */ }
    }
    setPro({ grid: g });
  }

  function applyPresetValues(id: string, v: ProPresetValues) {
    const cur = proRef.current;
    setPro({ ...v, preset: id });
    // Kendali yang tidak dipakai preset → kembalikan ke otomatis (jujur, terverifikasi).
    if (v.ev == null && cur.ev != null) void applyProCtl('ev', null);
    if (v.iso == null && cur.iso != null) void applyProCtl('iso', null);
    if (v.wbK == null && cur.wbK != null) void applyProCtl('wb', null);
  }

  function saveCustomPreset() {
    const { grid, timer, aspect, histogram, peaking, expo, ev, iso, wbK } = proRef.current;
    setPro({ custom: { grid, timer, aspect, histogram, peaking, expo, ev, iso, wbK }, preset: 'kustom' });
    toast('Pengaturan saat ini disimpan sebagai preset Kustom.', 'ok', 2200);
  }

  // ---- Zoom (cubit) & fokus (ketuk) ----
  const pinchDist = (e: ReactTouchEvent<HTMLDivElement>): number => {
    if (e.touches.length < 2) return 0;
    const a = e.touches[0], b = e.touches[1];
    return Math.hypot(a.clientX - b.clientX, a.clientY - b.clientY);
  };

  function onPinchStart(e: ReactTouchEvent<HTMLDivElement>) {
    if (e.touches.length === 2 && cam.zoomRange) {
      pinchRef.current = { baseDist: pinchDist(e) || 1, baseZoom: cam.zoom };
    }
  }
  function onPinchMove(e: ReactTouchEvent<HTMLDivElement>) {
    const p = pinchRef.current;
    if (!p || !cam.zoomRange || e.touches.length < 2) return;
    const d = pinchDist(e);
    if (!d) return;
    const target = Math.min(cam.zoomRange.max, Math.max(cam.zoomRange.min, p.baseZoom * (d / p.baseDist)));
    const now = performance.now();
    if (now - lastZoomApply.current > 90) {
      lastZoomApply.current = now;
      void cam.applyZoom(target);
    }
  }
  function onPinchEnd(e: ReactTouchEvent<HTMLDivElement>) {
    if (e.touches.length < 2) pinchRef.current = null;
  }

  function onPreviewTap(e: ReactMouseEvent<HTMLDivElement>) {
    if (countdown != null) { cancelCountdown(); return; }
    if (e.target !== videoRef.current) return;
    const nowT = Date.now();
    const dbl = nowT - lastTap.current < 300;
    lastTap.current = nowT;
    if (dbl && cam.zoomRange) { void cam.applyZoom(cam.zoomRange.min); return; }
    if (!cam.focusOk) return;
    const rect = e.currentTarget.getBoundingClientRect();
    const px = e.clientX - rect.left;
    const py = e.clientY - rect.top;
    setFocusRing({ x: px, y: py, id: nowT });
    void cam.focusNow({ x: px, y: py }); // R76: titik ketuk diteruskan ke fokus native
  }

  const SyncIcon = !online ? CloudOff : Cloud;
  // R76: pesan izin kamera ditolak di APK mengarah ke pengaturan APLIKASI
  // (bukan pengaturan situs Chrome yang tak ada di WebView).
  const MSG_DENIED_NATIVE: [string, string] = ['Izin kamera ditolak', 'Buka Pengaturan HP → Aplikasi → aplikasi ini → Izin → Kamera → Izinkan, lalu buka lagi layar kamera.'];
  const m = cam.status === 'denied' && nat ? MSG_DENIED_NATIVE : MSG[cam.status];
  const chipText = !online ? 'Offline' : sync.upload ? `Mengunggah ${upPct}%` : sync.running ? 'Sinkron…' : pending ? `${pending} antre` : 'Aman';
  const chipCls = !online ? 'warn' : sync.upload || sync.running ? 'sel' : failed ? 'err' : 'ok';
  const zoomLabel = cam.zoomRange && cam.zoom > cam.zoomRange.min + cam.zoomRange.step / 2
    ? `${(cam.zoom / cam.zoomRange.min).toFixed(1)}×` : null;
  const caps = cam.caps;
  const activePreset = PRO_PRESETS.find((p) => p.id === pro.preset);
  const geoLabel = !pro.geo ? '' : geoState === 'ok' ? 'GPS ok' : geoState === 'seek' ? 'GPS mencari…' : geoState === 'denied' ? 'GPS ditolak' : 'GPS gagal';

  const capRow = (ok: boolean | undefined, label: string) => (
    <span className={`chip ${ok ? 'ok' : ''}`} title={ok ? 'Didukung perangkat ini' : 'Tidak didukung / tidak dilaporkan perangkat'}>{label} {ok ? '✓' : '✗'}</span>
  );

  function openProPanel() {
    cancelCountdown();
    setProSlide({
      ev: pro.ev ?? (caps?.ev ? (cam.proActual?.ev ?? caps.ev.min) : null),
      iso: pro.iso ?? (caps?.iso ? (cam.proActual?.iso ?? caps.iso.min) : null),
      wbK: pro.wbK ?? (caps?.wbK ? (cam.proActual?.wbK ?? caps.wbK.min) : null),
      focusDist: cam.proActual?.focusDist ?? (caps?.focusDistance ? caps.focusDistance.min : null),
    });
    setProResult({});
    setProOpen(true);
  }

  const shutterPress = () => {
    if (cam.mode === 'video') {
      if (vidBlocked) { toast(policy === 'blokir' ? BLOKIR_MSG : 'Perangkat Anda didelegasikan Untuk Foto', 'info', 4200); return; } // R49
      (cam.recording ? stopVideo : startVideo)();
      return;
    }
    fireShutter();
  };

  // ---- R80-apk TAHAP 2: RENDER layar kamera full native ----
  // Bypass total sesi kamera WebView: tidak ada pratinjau TextureView di balik
  // WebView transparan, tidak ada bridge per frame — semuanya di Activity.
  if (nat && fullMode) {
    return (
      <div className="cam" data-camtheme={pro.camTheme}>
        <div className="bar">
          <span className="brand"><i />{appName.toUpperCase()}</span>
          <span className="spacer" />
          <span className={`chip ${chipCls}`} aria-label="Status sinkronisasi">
            <SyncIcon size={14} />{chipText}
          </span>
          {policy !== '' && (
            <span className={`chip ${policy === 'blokir' ? 'err' : 'warn'}`} title="Delegasi capture perangkat ini — diatur admin">
              Delegasi: {policy === 'foto' ? 'Foto' : policy === 'video' ? 'Video' : 'Blokir'}
            </span>
          )}
          <button className="icon-btn" onClick={() => go('settings')} aria-label="Pengaturan"><Cog size={22} /></button>
        </div>
        {/* R82-apk Tahap 10: gear melayang — saat bar disembunyikan (fullscreen
            HP), ini satu-satunya jalan ke Pengaturan dari tab kamera */}
        <button className="icon-btn cam-gear" onClick={() => go('settings')} aria-label="Pengaturan"><Cog size={20} /></button>
        <div style={{ flex: 1, display: 'flex', flexDirection: 'column', gap: 12, alignItems: 'center', justifyContent: 'center', padding: 24, textAlign: 'center' }}>
          <Camera size={44} aria-hidden="true" />
          <p className="muted" style={{ maxWidth: 360 }}>
            Layar kamera <b>full native</b> — pratinjau langsung dari sensor,
            jepret &amp; rekam tanpa jeda. Hasil masuk alur simpan/nama yang sama
            seperti biasa.
          </p>
          {/* R82-apk: ringkasan pengaturan Pro yang dihormati layar native */}
          <p className="hint" style={{ margin: 0 }}>
            Pro: rasio {ASPECT_LABEL[pro.aspect]} · grid {GRID_LABEL[pro.grid]}
            {pro.timer > 0 ? ` · timer ${pro.timer} dtk` : ''}{pro.wmOn ? ' · watermark' : ''}
            {pro.ev != null ? ` · EV ${pro.ev}` : ''}
            {pro.histogram ? ' · histogram' : ''}{pro.peaking ? ' · peaking' : ''}{pro.expo ? ' · verif. eksposur' : ''}
          </p>
          <button className="btn block sel" style={{ maxWidth: 320 }} disabled={busy} onClick={() => void bukaFull('photo')}>
            <Camera size={18} /> JEPRET FOTO (native)
          </button>
          <button className="btn block" style={{ maxWidth: 320 }} disabled={busy || vidBlocked}
            title={vidBlocked ? 'Perangkat ini didelegasikan Untuk Foto' : undefined}
            onClick={() => void bukaFull('video')}>
            <Radio size={18} /> REKAM VIDEO (native)
          </button>
          <button className="btn" disabled={busy} onClick={() => setFullFacing((f) => (f === 'environment' ? 'user' : 'environment'))}>
            <SwitchCamera size={18} /> Kamera: {fullFacing === 'user' ? 'depan' : 'belakang'}
          </button>
          <button className="btn" disabled={busy} onClick={() => setFullMode(false)} title="Kembali ke kamera pratinjau di layar ini (jalur lama R76)">
            Mode pratinjau lama (di layar ini)
          </button>
          {busy && <p className="hint">Kamera native terbuka… hasil akan masuk otomatis.</p>}
        </div>
      </div>
    );
  }

  return (
    <div className={land ? 'cam cam-land' : 'cam'} data-camtheme={pro.camTheme}>
      {/* R67: bilah atas disembunyikan saat lanskap ringkas */}
      {!land && <div className="bar">
        <span className="brand"><i />{appName.toUpperCase()}</span>
        <span className="spacer" />
        {settings.activityName && <button className="chip sel" onClick={() => go('lists')} title="Project aktif">{settings.activityName}</button>}
        <span className={`chip ${chipCls}`} aria-label="Status sinkronisasi">
          <SyncIcon size={14} />{chipText}
        </span>
        {policy !== '' && (
          <span className={`chip ${policy === 'blokir' ? 'err' : 'warn'}`} title="Delegasi capture perangkat ini — diatur admin">
            Delegasi: {policy === 'foto' ? 'Foto' : policy === 'video' ? 'Video' : 'Blokir'}
          </span>
        )}
        <button className="icon-btn" onClick={() => go('settings')} aria-label="Pengaturan"><Cog size={22} /></button>
      </div>}
      {/* R82-apk Tahap 10: gear melayang fullscreen — bar atas disembunyikan di
          mode fullscreen HP, gear ini menggantikan pintu ke Pengaturan.
          Hanya portrait; lanskap ringkas memang tanpa chrome. */}
      {!land && (
        <button className="icon-btn cam-gear" onClick={() => go('settings')} aria-label="Pengaturan"><Cog size={20} /></button>
      )}

      <div ref={prevRef} className={`preview ${pro.histogram ? 'with-hist' : ''}`} onClick={onPreviewTap} onTouchStart={onPinchStart} onTouchMove={onPinchMove} onTouchEnd={onPinchEnd} onTouchCancel={onPinchEnd}>
        <video ref={videoRef} playsInline muted autoPlay className={cam.facing === 'user' ? 'mirror' : ''} />
        {/* R101 FREEZE-SHOT: foto beku menutupi pratinjau hidup selama memproses
            — sensor boleh lompat/bump di baliknya tanpa terlihat; chip proses
            menandakan aplikasi sedang bekerja, bukan lag. */}
        {cam.shotOverlay && <FreezeShot canvas={cam.shotOverlay} mirror={cam.facing === 'user'} />}
        {cam.shotBusy && cam.shotOverlay && <div className="procchip" role="status">Memproses…</div>}
        {sync.upload && (
          <div className="upbar-wrap" role="progressbar" aria-valuenow={upPct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres unggah">
            <div className="upbar" style={{ width: `${upPct}%` }} />
          </div>
        )}

        {cam.status === 'live' && pro.grid !== 'off' && (pro.grid === 'level' ? (
          <div className="levelov" aria-hidden="true">
            <div className="levelline" style={{ transform: `rotate(${(tilt ?? 0) * -1}deg)`, borderColor: levelColor(tilt ?? 90) }} />
            <span className="lvlbadge" style={{ color: levelColor(tilt ?? 90) }}>{tiltKnown && tilt != null ? `${Math.round(Math.abs(tilt))}°` : '--'}</span>
            {!tiltKnown && <span className="lvlhint">data kemiringan tidak tersedia di perangkat ini</span>}
          </div>
        ) : (
          <div className={`grid-ov ${pro.grid === 'golden' ? 'golden' : pro.grid === 'center' ? 'center' : ''}`} aria-hidden="true" />
        ))}

        {cam.status === 'live' && pro.aspect !== 'free' && !cam.recording && (
          <div className="aspectov" aria-hidden="true"><div className={`aframe a${pro.aspect.replace(':', '')}`} /></div>
        )}

        <canvas ref={peakRef} className={`peakov ${pro.peaking && !cam.recording && cam.status === 'live' ? 'on' : ''}`} aria-hidden="true" />
        {!land && pro.histogram && cam.status === 'live' && (
          <canvas ref={histRef} className="histchip" width={216} height={88} aria-label="Histogram luminansi langsung" />
        )}

        <div key={flash} className={`flash ${flash ? 'go' : ''}`} />

        {countdown != null && (
          <div className="cdov" role="status">
            <span key={countdown} className="cdnum">{countdown}</span>
            <span className="cdhint">ketuk layar untuk membatalkan</span>
          </div>
        )}

        {zoomLabel && <div className="zoomchip" role="status">{zoomLabel}</div>}
        {focusRing && <div key={focusRing.id} className="focusring" style={{ left: focusRing.x - 28, top: focusRing.y - 28 }} onAnimationEnd={() => setFocusRing(null)} />}

        {!land && cam.status === 'live' && (
          <div className="chips-topleft">
            <button className="prochip" onClick={(e) => { e.stopPropagation(); openProPanel(); }} aria-label="Buka panel Mode PRO" aria-expanded={proOpen}>
              <SlidersHorizontal size={14} />PRO
            </button>
            {/* R103: OFFLINE — ikon kuning berdenyut semi-transparan DI SAMPING tombol PRO
                (pengganti banner global yang panjang — biar bersih). Ketuk = keterangan. */}
            {!online && (
              <button className="offchip" onClick={(e) => { e.stopPropagation(); toast('Offline — foto & data aman di perangkat. Unggahan & sinkron lanjut otomatis saat tersambung.', 'info', 5200); }} aria-label="Offline — foto & data aman di perangkat. Ketuk untuk keterangan." title="Offline — foto & data aman di perangkat">
                <WifiOff size={13} />
              </button>
            )}
          </div>
        )}

        {/* R87: PANDUAN RASIO — area di luar bingkai jepret digelapkan supaya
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
            modepill — dulu menumpuk di kolom rana & menimpa FOTO/VIDEO. */}
        {!land && cam.zoomRange && cam.status === 'live' && !cam.recording && quickZoomSteps(cam.zoomRange).length > 1 && (
          <div className="zoompills" role="group" aria-label="Zoom cepat">
            {quickZoomSteps(cam.zoomRange).map((s) => (
              <button key={s.label} className={zoomStepActive(cam.zoom, cam.zoomRange, s.value) ? 'sel' : ''} onClick={() => void cam.applyZoom(s.value)} aria-pressed={zoomStepActive(cam.zoom, cam.zoomRange, s.value)}>{s.label}</button>
            ))}
          </div>
        )}
        {/* R86: FOTO & VIDEO DIPISAH (coretan merah pengguna — "rawan salah
            pencet"): dua pil TERPISAH kiri & kanan, tidak pernah bersebelahan.
            Posisi & gaya diatur .moderow/.modebtn (app.css), berlaku semua tema. */}
        {cam.status === 'live' && !cam.recording && (
          <div className="moderow" role="radiogroup" aria-label="Mode kamera">
            <button className={'modebtn mb-foto' + (cam.mode === 'photo' ? ' sel' : '')} role="radio" aria-checked={cam.mode === 'photo'} onClick={() => { cancelCountdown(); if (fotoBlocked) { toast(policy === 'blokir' ? BLOKIR_MSG : 'Perangkat Anda didelegasikan Untuk Video', 'info', 4200); return; } cam.setMode('photo'); }}>FOTO</button>
            <button className={'modebtn mb-vid' + (cam.mode === 'video' ? ' sel' : '')} role="radio" aria-checked={cam.mode === 'video'} disabled={nat && cam.videoOk === false} title={nat && cam.videoOk === false ? 'Perekaman video tidak didukung perangkat ini' : undefined} onClick={() => { cancelCountdown(); if (vidBlocked) { toast(policy === 'blokir' ? BLOKIR_MSG : 'Perangkat Anda didelegasikan Untuk Foto', 'info', 4200); return; } cam.setMode('video'); }}>VIDEO</button>
          </div>
        )}
        {cam.recording && (
          <div className="recpill" role="status">
            <span className="recdot" /><RecClock msRef={cam.recMsRef} /> / {fmtMs(cam.maxRecMs)}
          </div>
        )}
        {remoteOn && (
          <div className="remotepill" role="status"><span className="livedot" />{castLabel(cast)}</div>
        )}
        {cam.recording && (
          <canvas ref={waveRef} className="peakmet" aria-hidden="true" />
        )}

        <button className="btn primary remotebtn desktop-only" onClick={fireRemote}>
          <Radio size={18} />Jepret Remote
        </button>

        {!land && drafts.length > 0 && cam.status === 'live' && (
          <div className="draft-banner"><button onClick={() => go('review', drafts[drafts.length - 1].id)}>{drafts.length} hasil menunggu diberi nama — lanjutkan</button></div>
        )}
        {/* R47: panel pra-jepret — persenjataan anak & kegiatan SEBELUM memotret.
            R67: disembunyikan saat lanskap ringkas (persenjataan dari posisi tegak
            tetap berlaku untuk jepretan lanskap — hasil tetap bernama). */}
        {/* R82-apk Tahap 11: keterangan project PINDAH KE ATAS pratinjau —
            tidak lagi menimpa FOTO/VIDEO & pil zoom di bawah. Bisa
            disembunyikan (chevron) → tombol info transparan mengembalikannya. */}
        {!land && cam.status === 'live' && !cam.recording && preHide && (
          <button className="icon-btn preinfo" onClick={() => togglePreHide(false)}
            aria-label="Tampilkan keterangan project"><Info size={18} /></button>
        )}
        {!land && cam.status === 'live' && !cam.recording && !preHide && (
          <div className="next-banner" style={{ cursor: 'pointer' }} onClick={() => setPreCapOpen(true)} role="button" tabIndex={0}
            onKeyDown={(e) => { if (e.key === 'Enter' || e.key === ' ') setPreCapOpen(true); }}
            aria-label={armed ? 'Ubah pilihan data anak dan judul kegiatan' : 'Pilih data anak dan judul kegiatan sebelum memotret'}>
            <span style={{ flex: 1, opacity: armed ? 1 : 0.85 }}>
              {isUmumActive ? (
                <>Dokumentasi umum{settings.activityName ? <> · <b>{settings.activityName}</b></> : ''} — hasil langsung tersimpan</>
              ) : armed ? (
                <>Jepretan berikutnya: <b>{armedNames.join(', ')}</b>{pre?.className ? ` · ${pre.className}` : ''}{settings.activityName ? ` · ${settings.activityName}` : ''}</>
              ) : (
                <>Pilih <b>data anak & judul kegiatan</b> sebelum memotret — hasil langsung bernama, tanpa form ulas</>
              )}
            </span>
            {armed && (
              <button onClick={(e) => { e.stopPropagation(); setSettings({ preCap: null, pendingChild: null }); }}
                aria-label="Lepas pilihan (hasil berikutnya masuk draf ulas)">✕</button>
            )}
            <button onClick={(e) => { e.stopPropagation(); togglePreHide(true); }}
              aria-label="Sembunyikan keterangan project"><ChevronUp size={16} /></button>
          </div>
        )}
        {m && (
          <div className="cam-msg"><h3 style={{ margin: 0 }}>{m[0]}</h3><p>{m[1]}</p>
            <button className="btn primary" style={{ justifySelf: 'center' }} onClick={cam.retry}><RefreshCw size={18} />Coba lagi</button></div>
        )}
      </div>

      {/* R68: kontrol lanskap ringkas, tata letak ala kamera bawaan — alat
          (lampu/grid/info + ikon PRO) jadi REL VERTIKAL di POJOK KIRI ATAS
          (permintaan pengguna: "geser ke pojok kiri atas biar enak lihatnya"),
          rana bulat besar tetap di kanan-bawah, pil Foto/Video tetap atas-tengah.
          Ikon PRO membuka menu ringkas HANYA IKON 3×3 TANPA TEKS (nilai = lencana
          kecil; teks penuh menunggu posisi tegak) supaya tak mengganggu UI
          lanskap yang kecil. Tata letak lanskap lengkap tetap ditunda. */}
      {land ? (
        <div className="land-ui">
          {!proOpen && (
            <div className="land-rail">
              {cam.torchOk && <button className={`icon-btn ${cam.torchOn ? 'on' : ''}`} onClick={cam.toggleTorch} aria-label={`Lampu ${cam.torchOn ? 'menyala — ketuk untuk mematikan' : 'mati — ketuk untuk menyalakan'}`} title="Lampu">{cam.torchOn ? <Zap size={22} /> : <ZapOff size={22} />}</button>}
              <button className={`icon-btn ${pro.grid !== 'off' ? 'on' : ''}`} onClick={() => { const i = GRID_CYCLE.indexOf(pro.grid); void selectGrid(GRID_CYCLE[(i + 1) % GRID_CYCLE.length]); }} aria-label={`Gaya grid: ${GRID_LABEL[pro.grid]} (ketuk untuk ganti)`} title={`Grid: ${GRID_LABEL[pro.grid]}`}><Grid3x3 size={22} /></button>
              <button className="icon-btn" onClick={() => setLandInfo(true)} aria-label="Info mode lanskap" title="Mode lanskap ringkas"><Info size={22} /></button>
              {!online && <button className="icon-btn offrail" onClick={() => toast('Offline — foto & data aman di perangkat. Unggahan & sinkron lanjut otomatis saat tersambung.', 'info', 5200)} aria-label="Offline — ketuk untuk keterangan" title="Offline — foto & data aman di perangkat"><WifiOff size={22} /></button>}
              <button className="icon-btn" onClick={() => openProPanel()} aria-label="Buka menu Mode PRO ringkas (ikon saja)" title="Mode PRO ringkas (ikon saja — pengaturan ber-teks penuh ada di posisi tegak)"><SlidersHorizontal size={22} /></button>
            </div>
          )}
          {proOpen && (
            <div className="landpro" role="dialog" aria-label="Menu Mode PRO ringkas — ikon saja">
              <button className="icon-btn" onClick={() => setProOpen(false)} aria-label="Tutup menu PRO" title="Tutup"><X size={22} /></button>
              <button className={`icon-btn ${pro.timer > 0 ? 'on' : ''}`} onClick={() => { const i = TIMER_OPTS.indexOf(pro.timer); setPro({ timer: TIMER_OPTS[(i + 1) % TIMER_OPTS.length] }); }} aria-label={`Timer: ${pro.timer > 0 ? pro.timer + ' detik' : 'mati'} (ketuk untuk ganti)`} title={`Timer: ${pro.timer > 0 ? pro.timer + ' dtk' : 'mati'}`}><Timer size={22} />{pro.timer > 0 && <span className="lpbadge">{pro.timer}</span>}</button>
              <button className={`icon-btn ${pro.aspect !== 'free' ? 'on' : ''}`} onClick={() => { const list: AspectOpt[] = ['free', '4:3', '16:9', '1:1']; const i = list.indexOf(pro.aspect); setPro({ aspect: list[(i + 1) % list.length] }); }} aria-label={`Rasio foto: ${ASPECT_LABEL[pro.aspect]} (ketuk untuk ganti)`} title={`Rasio foto: ${ASPECT_LABEL[pro.aspect]}`}><Crop size={22} />{pro.aspect !== 'free' && <span className="lpbadge">{pro.aspect}</span>}</button>
              <button className={`icon-btn ${pro.histogram ? 'on' : ''}`} onClick={() => setPro({ histogram: !pro.histogram })} aria-pressed={pro.histogram} aria-label={`Histogram langsung: ${pro.histogram ? 'nyala' : 'mati'} (grafiknya tampil di posisi tegak)`} title="Histogram langsung — grafiknya tampil di posisi tegak"><BarChart3 size={22} /></button>
              <button className={`icon-btn ${pro.peaking ? 'on' : ''}`} onClick={() => setPro({ peaking: !pro.peaking })} aria-pressed={pro.peaking} aria-label={`Focus peaking: ${pro.peaking ? 'nyala' : 'mati'}`} title="Focus peaking — sorot area tajam"><Focus size={22} /></button>
              <button className={`icon-btn ${pro.expo ? 'on' : ''}`} onClick={() => setPro({ expo: !pro.expo })} aria-pressed={pro.expo} aria-label={`Verifikasi eksposur: ${pro.expo ? 'nyala' : 'mati'}`} title="Verifikasi eksposur setelah jepret"><Ruler size={22} /></button>
              <button className={`icon-btn ${pro.geo ? 'on' : ''}`} onClick={() => setPro({ geo: !pro.geo })} aria-pressed={pro.geo} aria-label={`Tanda lokasi GPS: ${pro.geo ? 'nyala' : 'mati'}`} title="Tanda lokasi (GPS) pada foto"><MapPin size={22} /></button>
              <button className={`icon-btn ${pro.wmOn ? 'on' : ''}`} onClick={() => setPro({ wmOn: !pro.wmOn })} aria-pressed={pro.wmOn} aria-label={`Watermark: ${pro.wmOn ? 'nyala' : 'mati'} (teks watermark diatur di posisi tegak)`} title="Watermark pada foto — teksnya diatur di posisi tegak"><Stamp size={22} /></button>
              <button className="icon-btn on" onClick={() => { const i = CAM_THEMES.indexOf(pro.camTheme); setPro({ camTheme: CAM_THEMES[(i + 1) % CAM_THEMES.length] }); }} aria-label={`Tema tampilan kamera: ${CAM_THEME_LABEL[pro.camTheme]} (ketuk untuk ganti)`} title={`Tema tampilan: ${CAM_THEME_LABEL[pro.camTheme]} — ketuk untuk ganti (efeknya langsung terlihat)`}><Palette size={22} /></button>
            </div>
          )}
          <div className="shutter-wrap">
            {/* R82-apk Tahap 9: pil zoom cepat ala One UI — R85: sadar rentang */}
            {cam.zoomRange && quickZoomSteps(cam.zoomRange).length > 1 && cam.status === 'live' && !cam.recording && (
              <div className="zoompills" role="group" aria-label="Zoom cepat">
                {quickZoomSteps(cam.zoomRange).map((s) => (
                  <button key={s.label} className={zoomStepActive(cam.zoom, cam.zoomRange, s.value) ? 'sel' : ''} onClick={() => void cam.applyZoom(s.value)} aria-pressed={zoomStepActive(cam.zoom, cam.zoomRange, s.value)}>{s.label}</button>
                ))}
              </div>
            )}
            <button
              className={`shutter ${cam.mode === 'video' ? 'vid' : ''} ${cam.recording ? 'rec' : ''}`}
              onClick={shutterPress}
              disabled={cam.status !== 'live' || busy || countdown != null}
              aria-label={cam.recording ? 'Hentikan perekaman' : cam.mode === 'video' ? `Mulai merekam video (maks ${fmtMs(cam.maxRecMs)})` : 'Ambil foto'}
            />
          </div>
        </div>
      ) : (
      <div className="controls">
        {/* R29: rana diposisikan TEPAT di tengah layar (absolut) — tidak tergesar
            lebar tombol samping; thumbnail galeri dibuat lebih kecil (40px). */}
        <div className="side">
          <button className="thumb-btn" style={thumbUrl ? { backgroundImage: `url(${thumbUrl})` } : undefined} onClick={() => go('gallery')} aria-label="Hasil terakhir dan galeri">
            {!thumbUrl && <ImageIcon size={18} />}
          </button>
          {/* R56: mic — rekam suara; kamera dimatikan sementara demi baterai. */}
          <button className={`icon-btn ${recOpen ? 'on' : ''}`} onClick={() => setRecOpen(true)} aria-label="Rekam audio — kamera berhenti sementara" aria-pressed={recOpen} title="Rekam audio — kamera berhenti sementara demi baterai"><Mic size={22} /></button>
          <button className={`icon-btn ${remoteOn ? 'on' : ''}`} onClick={() => { const v = !remoteOn; setRemoteOn(v); toast(v ? 'Mode Remote AKTIF — laptop dapat melihat bidangan & memicu jepretan.' : 'Mode Remote dimatikan.', v ? 'ok' : 'info', 2600); }} aria-label="Mode remote (izinkan jepret dari perangkat lain)" aria-pressed={remoteOn}><Radio size={22} /></button>
        </div>
        <div className="shutter-wrap">
          {/* R85: pil zoom cepat pindah ke pratinjau (di atas modepill) —
              kolom rana kini hanya rana + cip timer/tombol frame. */}
          {pro.timer > 0 && cam.mode === 'photo' && cam.status === 'live' && !cam.recording && (
            <span className="timerchip" title="Timer aktif — ketuk untuk mematikan" onClick={() => { cancelCountdown(); setPro({ timer: 0 }); }}><Timer size={13} />{pro.timer}s</span>
          )}
          {/* R87: chip rasio — rasio aktif selalu terlihat & bisa diganti cepat
              (Bebas → 4:3 → 16:9 → 1:1) tanpa buka menu PRO. Hasil mengikuti
              bingkai panduan di pratinjau. */}
          {pro.aspect !== 'free' && cam.status === 'live' && (
            <span className="aspectchip" title="Rasio foto aktif — ketuk untuk ganti (Bebas = seluas pratinjau)" onClick={() => { const list: AspectOpt[] = ['free', '4:3', '16:9', '1:1']; const i = list.indexOf(pro.aspect); setPro({ aspect: list[(i + 1) % list.length] }); }}><Crop size={13} />{pro.aspect}</span>
          )}
          {cam.recording && (
            <button className="btn grabframe" onClick={grabNow} aria-label="Ambil foto frame saat merekam">
              <Camera size={18} />Frame
            </button>
          )}
          <button
            className={`shutter ${cam.mode === 'video' ? 'vid' : ''} ${cam.recording ? 'rec' : ''}`}
            onClick={shutterPress}
            disabled={cam.status !== 'live' || busy || countdown != null}
            aria-label={cam.recording ? 'Hentikan perekaman' : cam.mode === 'video' ? `Mulai merekam video (maks ${fmtMs(cam.maxRecMs)})` : pro.timer > 0 ? `Ambil foto dengan timer ${pro.timer} detik` : 'Ambil foto'}
          />
        </div>
        <div className="side r">
          {cam.torchOk && <button className={`icon-btn ${cam.torchOn ? 'on' : ''}`} onClick={cam.toggleTorch} aria-label="Lampu">{cam.torchOn ? <Zap size={22} /> : <ZapOff size={22} />}</button>}
          <button className={`icon-btn ${pro.grid !== 'off' ? 'on' : ''}`} onClick={() => { const i = GRID_CYCLE.indexOf(pro.grid); void selectGrid(GRID_CYCLE[(i + 1) % GRID_CYCLE.length]); }} aria-label={`Gaya grid: ${GRID_LABEL[pro.grid]} (ketuk untuk ganti)`} title={`Grid: ${GRID_LABEL[pro.grid]}`}><Grid3x3 size={22} /></button>
          <button className="icon-btn" onClick={cam.switchFacing} disabled={cam.recording} aria-label="Ganti kamera"><SwitchCamera size={22} /></button>
        </div>
      </div>
      )}

      {/* R67: bilah info disembunyikan saat lanskap ringkas */}
      {!land && (
      <div className="infobar">
        <span>{lastNamed ? <>Terakhir: <b>{lastNamed.childName}</b></> : 'Ambil foto, lalu beri nama anak'}</span>
        <span className="spacer" />
        <span>{cam.status === 'live'
          ? `Kamera ${cam.facing === 'user' ? 'depan' : 'belakang'}${cam.info ? ` · ${cam.info}` : ''}${cam.mode === 'video' ? ' · VIDEO' : ''}${remoteOn ? ' · REMOTE' : ''}${geoLabel ? ` · ${geoLabel}` : ''}${dev.label ? ` · ${dev.label}` : ''}`
          : cam.status === 'starting' ? 'Memulai kamera…' : 'Kamera nonaktif'}</span>
      </div>
      )}

      {/* R85: panel PRO dirombak — sheet besar (menutupi layar) diganti
          DOCK IKON kompak: ketuk ikon = nilai langsung berganti (siklus /
          nyala-mati), ikon ber-slider (EV/ISO/WB/fokus) + preset/watermark/
          kemampuan membuka modal kecil fokus — tinggal klik-klik. Pola yang
          sama dgn menu PRO lanskap (.landpro). State & verifikasi perangkat
          tidak berubah (setPro/applyProCtl/slidePro dipakai apa adanya). */}
      {proOpen && !land && (
        <div className="prodim" onClick={(e) => { if (e.target === e.currentTarget) { setProOpen(false); setProSub(null); } }}>
          <div className="prodock" role="dialog" aria-label="Menu Mode PRO — kumpulan ikon">
            <div className="prodock-head">
              <b><SlidersHorizontal size={14} />MODE PRO</b>
              <button className="icon-btn" onClick={() => { setProOpen(false); setProSub(null); }} aria-label="Tutup menu PRO"><X size={18} /></button>
            </div>
            <div className="prodock-grid">
              <button className="pdico" onClick={() => setProSub('preset')} aria-label={'Preset adegan: ' + (activePreset ? activePreset.name : 'standar') + ' — ketuk untuk memilih'} title="Preset adegan"><Sparkles size={20} /><span className="pdbadge">{activePreset ? activePreset.name : 'Standar'}</span></button>
              <button className={'pdico' + (pro.grid !== 'off' ? ' on' : '')} onClick={() => { const i = GRID_CYCLE.indexOf(pro.grid); void selectGrid(GRID_CYCLE[(i + 1) % GRID_CYCLE.length]); }} aria-label={'Gaya grid: ' + GRID_LABEL[pro.grid] + ' — ketuk untuk ganti'} title={'Grid: ' + GRID_LABEL[pro.grid]}><Grid3x3 size={20} />{pro.grid !== 'off' && <span className="pdbadge">{GRID_SHORT[pro.grid]}</span>}</button>
              <button className={'pdico' + (pro.timer > 0 ? ' on' : '')} onClick={() => { const i = TIMER_OPTS.indexOf(pro.timer); setPro({ timer: TIMER_OPTS[(i + 1) % TIMER_OPTS.length] }); }} aria-label={'Timer: ' + (pro.timer > 0 ? pro.timer + ' detik' : 'mati') + ' — ketuk untuk ganti'} title="Timer"><Timer size={20} />{pro.timer > 0 && <span className="pdbadge">{pro.timer}s</span>}</button>
              <button className={'pdico' + (pro.aspect !== 'free' ? ' on' : '')} onClick={() => { const list: AspectOpt[] = ['free', '4:3', '16:9', '1:1']; const i = list.indexOf(pro.aspect); setPro({ aspect: list[(i + 1) % list.length] }); }} aria-label={'Rasio foto: ' + ASPECT_LABEL[pro.aspect] + ' — ketuk untuk ganti'} title="Rasio foto"><Crop size={20} />{pro.aspect !== 'free' && <span className="pdbadge">{pro.aspect}</span>}</button>
              <button className={'pdico' + (pro.histogram ? ' on' : '')} onClick={() => setPro({ histogram: !pro.histogram })} aria-pressed={pro.histogram} aria-label={'Histogram langsung: ' + (pro.histogram ? 'nyala' : 'mati')} title="Histogram langsung"><BarChart3 size={20} /></button>
              <button className={'pdico' + (pro.peaking ? ' on' : '')} onClick={() => setPro({ peaking: !pro.peaking })} aria-pressed={pro.peaking} aria-label={'Focus peaking: ' + (pro.peaking ? 'nyala' : 'mati')} title="Focus peaking"><Focus size={20} /></button>
              <button className={'pdico' + (pro.expo ? ' on' : '')} onClick={() => setPro({ expo: !pro.expo })} aria-pressed={pro.expo} aria-label={'Verifikasi eksposur: ' + (pro.expo ? 'nyala' : 'mati')} title="Verifikasi eksposur setelah jepret"><Ruler size={20} /></button>
              <button className={'pdico' + (pro.geo ? ' on' : '')} onClick={() => setPro({ geo: !pro.geo })} aria-pressed={pro.geo} aria-label={'Tanda lokasi GPS: ' + (pro.geo ? 'nyala' : 'mati')} title="Tanda lokasi (GPS) pada foto"><MapPin size={20} /></button>
              <button className={'pdico' + (pro.wmOn ? ' on' : '')} onClick={() => { if (pro.wmOn) setPro({ wmOn: false }); else { setPro({ wmOn: true }); setProSub('wm'); } }} aria-pressed={pro.wmOn} aria-label={'Watermark: ' + (pro.wmOn ? 'nyala — ketuk untuk matikan' : 'mati — ketuk untuk nyalakan & atur teks')} title="Watermark pada foto"><Stamp size={20} />{pro.wmOn && <span className="pdbadge">T</span>}</button>
              <button className="pdico on" onClick={() => { const i = CAM_THEMES.indexOf(pro.camTheme); setPro({ camTheme: CAM_THEMES[(i + 1) % CAM_THEMES.length] }); }} aria-label={'Tema tampilan kamera: ' + CAM_THEME_LABEL[pro.camTheme] + ' — ketuk untuk ganti'} title={'Tema tampilan: ' + CAM_THEME_LABEL[pro.camTheme]}><Palette size={20} /><span className="pdbadge">{CAM_THEME_LABEL[pro.camTheme].slice(0, 5)}</span></button>
              {!!caps?.ev && <button className="pdico" onClick={() => setProSub('ev')} aria-label={'Eksposur EV — ' + (pro.ev == null ? 'otomatis' : 'tersimpan ' + pro.ev) + ' — ketuk untuk atur'} title="Eksposur (EV)"><Sun size={20} /><span className="pdbadge">{pro.ev == null ? 'A' : String(pro.ev)}</span></button>}
              {!!caps?.iso && <button className="pdico" onClick={() => setProSub('iso')} aria-label={'ISO — ' + (pro.iso == null ? 'otomatis' : 'tersimpan ' + pro.iso) + ' — ketuk untuk atur'} title="ISO"><Aperture size={20} /><span className="pdbadge">{pro.iso == null ? 'A' : 'ISO'}</span></button>}
              {!!caps?.wbK && <button className="pdico" onClick={() => setProSub('wb')} aria-label={'White balance — ' + (pro.wbK == null ? 'otomatis' : 'tersimpan ' + pro.wbK + 'K') + ' — ketuk untuk atur'} title="White balance (Kelvin)"><Thermometer size={20} /><span className="pdbadge">{pro.wbK == null ? 'A' : pro.wbK + 'K'}</span></button>}
              {caps?.focusDistance != null && caps.focusModes.includes('manual') && <button className="pdico" onClick={() => setProSub('focus')} aria-label="Jarak fokus manual — ketuk untuk atur" title="Fokus manual"><Crosshair size={20} /></button>}
              <button className="pdico" onClick={() => setProSub('caps')} aria-label="Kemampuan perangkat ini" title="Kemampuan perangkat"><Info size={20} /></button>
              <button className="pdico" onClick={() => void resetProAll()} aria-label="Kembalikan EV/ISO/WB/fokus ke otomatis" title="Kembalikan EV/ISO/WB/Fokus ke otomatis"><RotateCcw size={20} /></button>
            </div>
          </div>
        </div>
      )}

      {/* R85: modal kecil fokus PRO — dibuka dari dock ikon. */}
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
              <p className="hint">Setiap perubahan diverifikasi ulang dari perangkat. Bila label menulis "DITOLAK", perangkat menolak nilainya dan kembali ke otomatis — kejujuran perangkat, bukan galat aplikasi.</p>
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
                <input className="input" value={pro.watermark} maxLength={40} placeholder="mis. Sekolah Lensa · PA 2026" onChange={(e) => setPro({ watermark: e.target.value })} />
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
                </>) : <span className="hint">Membaca kemampuan perangkat…</span>}
              </div>
              <p className="hint">Perangkat yang tidak melaporkan kendali lanjutan (umum di iPhone/iOS) tetap bisa memakai fitur bingkai — grid, timer, rasio, histogram, peaking.</p>
              <button className="btn primary block" style={{ marginTop: 10 }} onClick={() => setProSub(null)}>Tutup</button>
            </>)}
          </div>
        </div>
      )}

      {/* R47: formulir baru pra-jepret "Data anak / Judul kegiatan" — dipakai SEBELUM memotret. */}
      {preCapOpen && (
        <div style={{ position: 'fixed', inset: 0, zIndex: 80, background: 'rgba(0,0,0,.55)', overflow: 'auto' }} role="dialog" aria-modal="true" aria-label="Data anak dan judul kegiatan pra-jepret">
          <div style={{ maxWidth: 520, margin: '20px auto', padding: '0 12px 24px' }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: 8, margin: '4px 0 10px' }}>
              <b style={{ color: '#fff', flex: 1, fontSize: 'var(--fs-l)' }}>Sebelum memotret</b>
              <button className="icon-btn" onClick={() => setPreCapOpen(false)} aria-label="Tutup"><X size={20} /></button>
            </div>
            <PreCapForm
              roster={children}
              projects={projects}
              projectLimited={isProjectLimited()}
              initial={{ names: pre?.names ?? [], className: pre?.className ?? '', activityName: settings.activityName, note: pre?.note ?? '' }}
              submitLabel="Pasang & jepret"
              onCancel={() => setPreCapOpen(false)}
              onSubmit={(v) => {
                setSettings({
                  activityName: v.activityName,
                  preCap: { names: v.names, className: v.className, note: v.note },
                  pendingChild: v.names.length ? { name: v.names[0], className: v.className } : null,
                });
                setPreCapOpen(false);
                toast(v.names.length ? `Siap jepret: ${v.names.join(', ')}` : 'Siap jepret — dokumentasi umum', 'ok', 1800);
              }}
            />
          </div>
        </div>
      )}

      {/* R56: modal rekam suara — kamera dijeda selama terbuka (suspend), lanjut otomatis. */}
      {recOpen && (
        <AudioRecorder account={account} activityName={settings.activityName}
          onClose={() => setRecOpen(false)}
          onSaved={(r) => { setRecOpen(false); go('review', r.id); }} />
      )}

      {/* R67: dialog info mode lanskap — jawaban atas "kenapa tombolnya tinggal
          sedikit": mode mendatar memang sengaja hanya untuk memotret. Foto &
          video tetap tersimpan normal; semua menu menunggu posisi tegak. */}
      {landInfo && (
        <div className="modal" onClick={(e) => { if (e.target === e.currentTarget) setLandInfo(false); }}>
          <div className="sheet" role="dialog" aria-modal="true" aria-label="Mode lanskap ringkas">
            <b>Mode lanskap ringkas</b>
            <p className="hint" style={{ marginTop: 8 }}>Saat HP mendatar, kamera hanya menampilkan tombol penting: rana, pilihan Foto/Video, grid, dan lampu. Foto &amp; video yang diambil tetap tersimpan seperti biasa.</p>
            <p className="hint">Untuk membuka galeri, pengaturan, daftar, dan menu lainnya, putar kembali HP ke posisi tegak.</p>
            <button className="btn primary block" style={{ marginTop: 10 }} onClick={() => setLandInfo(false)}><Info size={16} />Oke, mengerti</button>
          </div>
        </div>
      )}
    </div>
  );
}

/** R101 FREEZE-SHOT — kanvas frame bekuan dipasang imperatif (elemen kanvas
 *  hasil viewfinder dipindah ke DOM, bukan digambar ulang React) supaya tampil
 *  di frame yang sama dengan tekanan rana. useLayoutEffect = terpasang SEBELUM
 *  cat layar — tak ada kilat pratinjau hidup di antaranya. */
function FreezeShot({ canvas, mirror }: { canvas: HTMLCanvasElement; mirror: boolean }) {
  const hostRef = useRef<HTMLDivElement | null>(null);
  useLayoutEffect(() => {
    const host = hostRef.current;
    if (!host) return;
    host.replaceChildren(canvas);
    return () => { if (canvas.parentNode === host) canvas.remove(); };
  }, [canvas]);
  return <div ref={hostRef} className={'freezeov' + (mirror ? ' mirror' : '')} aria-hidden="true" />;
}
