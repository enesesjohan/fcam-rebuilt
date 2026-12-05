import { useEffect, useRef, useState, useSyncExternalStore, type MouseEvent as ReactMouseEvent, type TouchEvent as ReactTouchEvent } from 'react';
import { Camera, Cloud, CloudOff, Grid3x3, Image as ImageIcon, Radio, Settings as Cog, SwitchCamera, Users, Zap, ZapOff, RefreshCw } from 'lucide-react';
import { useCamera } from '../camera/useCamera';
import { getThumb, listPhotos } from '../lib/db';
import { useDb, useObjectUrl, useOnline } from '../lib/hooks';
import { saveDraft } from '../lib/photos';
import { getSyncStatus, subscribeSync } from '../lib/sync';
import { toast } from '../lib/toast';
import { api, ApiError } from '../lib/api';
import { loadDevice } from '../lib/settings';
import { useAppName } from '../lib/branding';
import type { Account } from '../lib/types';
import type { Settings } from '../lib/settings';

interface P { account: Account; settings: Settings; setSettings: (p: Partial<Settings>) => void; go: (s: any, id?: string) => void }

const MSG: Record<string, [string, string]> = {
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

export function CameraScreen({ account, settings, setSettings, go }: P) {
  const appName = useAppName();
  const videoRef = useRef<HTMLVideoElement>(null);
  const cam = useCamera(videoRef, settings.facing);
  const [flash, setFlash] = useState(0);
  const [busy, setBusy] = useState(false);
  const posterRef = useRef<Blob | null>(null);
  const [remoteOn, setRemoteOn] = useState(false);
  const online = useOnline();
  const sync = useSyncExternalStore(subscribeSync, getSyncStatus);
  const dev = loadDevice();

  const pinchRef = useRef<{ baseDist: number; baseZoom: number } | null>(null);
  const lastZoomApply = useRef(0);
  const [focusRing, setFocusRing] = useState<{ x: number; y: number; id: number } | null>(null);
  const lastTap = useRef(0);

  const photos = useDb(() => listPhotos(account.id), [account.id], []);
  const last = photos.find((p) => p.state !== 'delete_pending');
  const drafts = photos.filter((p) => p.state === 'needs_review');
  const pending = photos.filter((p) => ['ready_to_upload', 'uploading', 'upload_failed', 'quota_blocked'].includes(p.state)).length;
  const failed = photos.some((p) => p.state === 'upload_failed' || p.state === 'quota_blocked');
  const thumb = useDb(async () => (last ? (await getThumb(last.id)) ?? null : null), [last?.id], null as Blob | null);
  const thumbUrl = useObjectUrl(thumb);
  const lastNamed = photos.find((p) => p.childName);

  const upPct = sync.upload && sync.upload.total > 0 ? Math.min(100, Math.floor((sync.upload.loaded / sync.upload.total) * 100)) : 0;

  async function warnStorage() {
    try {
      const est = await navigator.storage?.estimate?.();
      if (est?.usage != null && est.quota != null && est.quota > 0 && est.usage / est.quota > 0.9) {
        toast('Penyimpanan perangkat hampir penuh — hasil berikutnya berisiko gagal tersimpan.', 'err', 5000);
      }
    } catch { /* abaikan */ }
  }

  async function shoot() {
    if (busy || cam.status !== 'live') return;
    await warnStorage();
    setBusy(true);
    try {
      const blob = await cam.capture();
      const rec = await saveDraft(account.id, blob, settings.activityName);
      setFlash((n) => n + 1);
      navigator.vibrate?.(15);
      toast('Foto diamankan di perangkat', 'ok', 1200);
      go('review', rec.id);
    } catch (e: any) {
      toast(`Foto TIDAK tersimpan. ${e?.message ?? ''}`, 'err', 6000);
    } finally { setBusy(false); }
  }

  async function startVideo() {
    if (busy || cam.status !== 'live' || cam.recording) return;
    await warnStorage();
    setBusy(true);
    try {
      const poster = await cam.capturePoster();
      if (!cam.startRec()) throw new Error('Perekaman tidak dapat dimulai di browser ini.');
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
      if (!blob.size) { toast('Rekaman kosong — tidak disimpan.', 'err'); return; }
      const rec = await saveDraft(account.id, blob, settings.activityName, 'video', posterRef.current ?? undefined);
      setFlash((n) => n + 1);
      toast('Video diamankan di perangkat', 'ok', 1200);
      go('review', rec.id);
    } catch (e: any) {
      toast(`Video TIDAK tersimpan. ${e?.message ?? ''}`, 'err', 6000);
    } finally { setBusy(false); }
  }

  /** AMBIL FRAME SAAT MEREKAM: momen tertangkap sebagai foto, diberi nama setelahnya. */
  async function grabNow() {
    if (busy || !cam.recording) return;
    try {
      const blob = await cam.grabFrame();
      await saveDraft(account.id, blob, settings.activityName, 'photo');
      navigator.vibrate?.(15);
      toast('Frame momen tersimpan sebagai foto — beri nama setelah selesai merekam', 'ok', 2600);
    } catch (e: any) {
      toast(`Frame gagal diambil. ${e?.message ?? ''}`, 'err', 4000);
    }
  }

  // ---- Mode Remote ----
  const busyRef = useRef(false); busyRef.current = busy;
  const recRef = useRef(false); recRef.current = cam.recording;
  const liveRef = useRef(false); liveRef.current = cam.status === 'live';
  const shootRef = useRef(shoot); shootRef.current = shoot;

  useEffect(() => {
    if (!remoteOn || !online) return;
    let alive = true;
    const tick = async () => {
      if (!alive || busyRef.current || recRef.current || document.hidden || !liveRef.current) return;
      try {
        const r = await api.shutterPending();
        if (alive && r.pending && !busyRef.current && !recRef.current) {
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

  async function fireRemote() {
    try { await api.shutter(); toast('Perintah jepret terkirim — HP dalam mode Remote akan memotret.', 'ok', 2500); }
    catch (e: any) { toast(e?.message ?? 'Gagal mengirim perintah.', 'err'); }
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
    if (e.target !== videoRef.current) return;
    const nowT = Date.now();
    const dbl = nowT - lastTap.current < 300;
    lastTap.current = nowT;
    if (dbl && cam.zoomRange) { void cam.applyZoom(cam.zoomRange.min); return; }
    if (!cam.focusOk) return;
    const rect = e.currentTarget.getBoundingClientRect();
    setFocusRing({ x: e.clientX - rect.left, y: e.clientY - rect.top, id: nowT });
    void cam.focusNow();
  }

  const SyncIcon = !online ? CloudOff : Cloud;
  const m = MSG[cam.status];
  const chipText = !online ? 'Offline' : sync.upload ? `Mengunggah ${upPct}%` : sync.running ? 'Sinkron…' : pending ? `${pending} antre` : 'Aman';
  const chipCls = !online ? 'warn' : sync.upload || sync.running ? 'sel' : failed ? 'err' : 'ok';
  const onShutter = cam.mode === 'video' ? (cam.recording ? stopVideo : startVideo) : shoot;
  const zoomLabel = cam.zoomRange && cam.zoom > cam.zoomRange.min + cam.zoomRange.step / 2
    ? `${(cam.zoom / cam.zoomRange.min).toFixed(1)}×` : null;

  return (
    <div className="cam">
      <div className="bar">
        <span className="brand"><i />{appName.toUpperCase()}</span>
        <span className="spacer" />
        {settings.activityName && <button className="chip sel" onClick={() => go('lists')} title="Project aktif">{settings.activityName}</button>}
        <span className={`chip ${chipCls}`} aria-label="Status sinkronisasi">
          <SyncIcon size={14} />{chipText}
        </span>
        <button className="icon-btn" onClick={() => go('settings')} aria-label="Pengaturan"><Cog size={22} /></button>
      </div>

      <div className="preview" onClick={onPreviewTap} onTouchStart={onPinchStart} onTouchMove={onPinchMove} onTouchEnd={onPinchEnd} onTouchCancel={onPinchEnd}>
        <video ref={videoRef} playsInline muted autoPlay className={cam.facing === 'user' ? 'mirror' : ''} />
        {sync.upload && (
          <div className="upbar-wrap" role="progressbar" aria-valuenow={upPct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres unggah">
            <div className="upbar" style={{ width: `${upPct}%` }} />
          </div>
        )}
        {settings.grid && cam.status === 'live' && <div className="grid-ov" />}
        <div key={flash} className={`flash ${flash ? 'go' : ''}`} />

        {zoomLabel && <div className="zoomchip" role="status">{zoomLabel}</div>}
        {focusRing && <div key={focusRing.id} className="focusring" style={{ left: focusRing.x - 28, top: focusRing.y - 28 }} onAnimationEnd={() => setFocusRing(null)} />}

        {cam.status === 'live' && !cam.recording && (
          <div className="modepill" role="radiogroup" aria-label="Mode kamera">
            <button className={cam.mode === 'photo' ? 'sel' : ''} role="radio" aria-checked={cam.mode === 'photo'} onClick={() => cam.setMode('photo')}>FOTO</button>
            <button className={cam.mode === 'video' ? 'sel' : ''} role="radio" aria-checked={cam.mode === 'video'} onClick={() => cam.setMode('video')}>VIDEO</button>
          </div>
        )}
        {cam.recording && (
          <div className="recpill" role="status">
            <span className="recdot" />{fmtMs(cam.recMs)} / 03:00
          </div>
        )}
        {remoteOn && (
          <div className="remotepill" role="status"><span className="livedot" />REMOTE AKTIF</div>
        )}

        <button className="btn primary remotebtn desktop-only" onClick={fireRemote}>
          <Radio size={18} />Jepret Remote
        </button>

        {drafts.length > 0 && cam.status === 'live' && (
          <div className="draft-banner"><button onClick={() => go('review', drafts[drafts.length - 1].id)}>{drafts.length} hasil menunggu diberi nama — lanjutkan</button></div>
        )}
        {settings.pendingChild && cam.status === 'live' && (
          <div className="next-banner">
            <span style={{ flex: 1 }}>Foto berikutnya: <b>{settings.pendingChild.name}</b>{settings.pendingChild.className ? ` · ${settings.pendingChild.className}` : ''}</span>
            <button onClick={() => setSettings({ pendingChild: null })} aria-label="Batalkan pilihan">✕</button>
          </div>
        )}
        {m && (
          <div className="cam-msg"><h3 style={{ margin: 0 }}>{m[0]}</h3><p>{m[1]}</p>
            <button className="btn primary" style={{ justifySelf: 'center' }} onClick={cam.retry}><RefreshCw size={18} />Coba lagi</button></div>
        )}
      </div>

      <div className="controls">
        <div className="side">
          <button className="thumb-btn" style={thumbUrl ? { backgroundImage: `url(${thumbUrl})` } : undefined} onClick={() => go('gallery')} aria-label="Hasil terakhir dan galeri">
            {!thumbUrl && <ImageIcon size={20} />}
          </button>
          <button className="icon-btn" onClick={() => go('lists')} aria-label="Daftar nama anak"><Users size={22} /></button>
          {/* Remote dipindah ke KIRI (saran staf) — tombol rana kini benar-benar di tengah */}
          <button className={`icon-btn ${remoteOn ? 'on' : ''}`} onClick={() => { const v = !remoteOn; setRemoteOn(v); toast(v ? 'Mode Remote AKTIF — perangkat lain di workspace ini dapat memicu jepretan.' : 'Mode Remote dimatikan.', v ? 'ok' : 'info', 2600); }} aria-label="Mode remote (izinkan jepret dari perangkat lain)" aria-pressed={remoteOn}><Radio size={22} /></button>
        </div>
        <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 8 }}>
          {cam.recording && (
            <button className="btn grabframe" onClick={grabNow} aria-label="Ambil foto frame saat merekam">
              <Camera size={18} />Frame
            </button>
          )}
          <button
            className={`shutter ${cam.mode === 'video' ? 'vid' : ''} ${cam.recording ? 'rec' : ''}`}
            onClick={onShutter}
            disabled={cam.status !== 'live' || busy}
            aria-label={cam.recording ? 'Hentikan perekaman' : cam.mode === 'video' ? 'Mulai merekam video (maks 3 menit)' : 'Ambil foto'}
          />
        </div>
        <div className="side r">
          {cam.torchOk && <button className={`icon-btn ${cam.torchOn ? 'on' : ''}`} onClick={cam.toggleTorch} aria-label="Lampu">{cam.torchOn ? <Zap size={22} /> : <ZapOff size={22} />}</button>}
          <button className={`icon-btn ${settings.grid ? 'on' : ''}`} onClick={() => setSettings({ grid: !settings.grid })} aria-label="Grid"><Grid3x3 size={22} /></button>
          <button className="icon-btn" onClick={cam.switchFacing} disabled={cam.recording} aria-label="Ganti kamera"><SwitchCamera size={22} /></button>
        </div>
      </div>

      <div className="infobar">
        <span>{lastNamed ? <>Terakhir: <b>{lastNamed.childName}</b></> : 'Ambil foto, lalu beri nama anak'}</span>
        <span className="spacer" />
        <span>{cam.status === 'live' ? `Kamera ${cam.facing === 'user' ? 'depan' : 'belakang'}${cam.info ? ` · ${cam.info}` : ''}${cam.mode === 'video' ? ' · VIDEO' : ''}${remoteOn ? ' · REMOTE' : ''}${dev.label ? ` · ${dev.label}` : ''}` : cam.status === 'starting' ? 'Memulai kamera…' : 'Kamera nonaktif'}</span>
      </div>
    </div>
  );
}
