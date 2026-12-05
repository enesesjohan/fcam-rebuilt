// Rilis 20 — Modal perekam audio (R56: dipanggil dari ikon mic di halaman KAMERA;
// kamera dimatikan selama modal terbuka demi baterai — lihat CameraScreen).
// Jujur soal perilaku: jeda tetap satu rekaman (bukan berkas terpisah); berhenti
// otomatis di MAX_REC_SEC; format mengikuti kemampuan browser (webm/opus atau mp4);
// hasil masuk alur biasa: draft "Beri nama" → antre unggah.
// R56: wave form real-time (WaveMeter) — ringan: analyser 512, ±30fps.
import { useEffect, useRef, useState } from 'react';
import { Mic, Pause, Play, Square, Trash2 } from 'lucide-react';
import { saveDraft } from '../lib/photos';
import { toast } from '../lib/toast';
import { fmtRecDur, MAX_REC_SEC, pickAudioMime } from '../lib/audiostudio';
import { WaveMeter } from '../lib/waveform';
import { mimeBase } from '../camera/recorder';
import { isNativeApp } from '../lib/native';
import { nativeEnsureMic } from '../lib/nativecam';
import type { Account, PhotoRec } from '../lib/types';

interface P { account: Account; activityName: string; onClose: () => void; onSaved: (rec: PhotoRec) => void }

type Phase = 'idle' | 'rec' | 'paused' | 'done';

export function AudioRecorder({ account, activityName, onClose, onSaved }: P) {
  const supported = typeof MediaRecorder !== 'undefined' && !!navigator.mediaDevices?.getUserMedia;
  const [phase, setPhase] = useState<Phase>('idle');
  const [sec, setSec] = useState(0);
  const [err, setErr] = useState('');
  const [busy, setBusy] = useState(false);
  const [url, setUrl] = useState<string | null>(null);

  const recRef = useRef<MediaRecorder | null>(null);
  const streamRef = useRef<MediaStream | null>(null);
  const chunksRef = useRef<Blob[]>([]);
  const mimeRef = useRef<string>('');
  const tickRef = useRef<number | null>(null);
  const aliveRef = useRef(true);
  const blobRef = useRef<Blob | null>(null);
  const secRef = useRef(0);
  // R56: wave form real-time
  const waveRef = useRef<HTMLCanvasElement | null>(null);
  const wmRef = useRef<WaveMeter | null>(null);
  if (!wmRef.current) wmRef.current = new WaveMeter();

  function cleanup() {
    if (tickRef.current != null) { clearInterval(tickRef.current); tickRef.current = null; }
    try { recRef.current?.state !== 'inactive' && recRef.current?.stop(); } catch { /* */ }
    recRef.current = null;
    streamRef.current?.getTracks().forEach((t) => t.stop());
    streamRef.current = null;
  }
  useEffect(() => {
    aliveRef.current = true;
    return () => { aliveRef.current = false; cleanup(); wmRef.current?.detach(); };
  }, []);

  // R56: nyalakan wave form saat merekam; bekukan gambar saat jeda.
  const meterOn = phase === 'rec' || phase === 'paused';
  useEffect(() => {
    const wm = wmRef.current;
    if (!wm || !meterOn || !streamRef.current || !waveRef.current) return;
    wm.attach(streamRef.current, waveRef.current);
    return () => wm.detach();
  }, [meterOn]);
  useEffect(() => { wmRef.current?.setPaused(phase === 'paused'); }, [phase]);

  async function start() {
    setErr('');
    try {
      // R77a (Bug 3 mikrofon): di dalam APK, izin mikrofon adalah izin APLIKASI
      // (bukan izin situs browser). Minta lewat plugin native SEBELUM
      // getUserMedia — dialog izin Android muncul di momen yang tepat.
      // false = dialog baru dimunculkan: minta pengguna izinkan lalu tekan rekam
      // lagi (pesan menunjukkan jalurnya, dulu menyesatkan ke pengaturan Chrome).
      if (isNativeApp()) {
        const granted = await nativeEnsureMic();
        if (!granted) {
          setErr('Izin mikrofon belum diberikan. Buka Pengaturan HP → Aplikasi → Sekolah Lens → Izin → Mikrofon → Izinkan, lalu tekan rekam lagi.');
          return;
        }
      }
      const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      if (!aliveRef.current) { stream.getTracks().forEach((t) => t.stop()); return; }
      const mime = pickAudioMime((m) => { try { return MediaRecorder.isTypeSupported(m); } catch { return false; } });
      if (!mime) {
        stream.getTracks().forEach((t) => t.stop());
        setErr('Browser ini tidak mendukung perekaman audio yang bisa disimpan.');
        return;
      }
      streamRef.current = stream;
      mimeRef.current = mime;
      chunksRef.current = [];
      blobRef.current = null;
      secRef.current = 0;
      setSec(0);
      const rec = new MediaRecorder(stream, { mimeType: mime, audioBitsPerSecond: 96_000 });
      recRef.current = rec;
      rec.ondataavailable = (e) => { if (e.data && e.data.size) chunksRef.current.push(e.data); };
      rec.onstop = () => {
        if (!aliveRef.current) return;
        const type = mimeBase(rec.mimeType || mime);
        const blob = new Blob(chunksRef.current, { type });
        if (!blob.size || secRef.current < 1) {
          setPhase('idle'); setSec(0);
          setErr('Rekaman terlalu pendek — tahan tombol rekam sedikit lebih lama.');
          return;
        }
        blobRef.current = blob;
        setUrl((old) => { if (old) URL.revokeObjectURL(old); return URL.createObjectURL(blob); });
        setPhase('done');
      };
      rec.start(500);
      setPhase('rec');
      tickRef.current = window.setInterval(() => {
        secRef.current += 0.5;
        setSec(secRef.current);
        if (secRef.current >= MAX_REC_SEC) {
          toast(`Batas ${MAX_REC_SEC / 60} menit tercapai — rekaman dihentikan otomatis.`, 'info', 5000);
          stop();
        }
      }, 500);
    } catch (e: any) {
      if (e?.name === 'NotAllowedError' || e?.name === 'SecurityError') {
        // R77a: pesan berbeda di APK (izin aplikasi) vs browser (izin situs).
        setErr(isNativeApp()
          ? 'Izin mikrofon ditolak. Buka Pengaturan HP → Aplikasi → Sekolah Lens → Izin → Mikrofon → Izinkan, lalu coba lagi.'
          : 'Izin mikrofon ditolak. Izinkan mikrofon untuk situs ini di pengaturan browser, lalu coba lagi.');
      } else if (e?.name === 'NotFoundError') {
        setErr('Mikrofon tidak ditemukan di perangkat ini.');
      } else {
        setErr(e?.message ?? 'Tidak dapat memulai perekaman.');
      }
    }
  }

  function pause() { try { recRef.current?.pause(); setPhase('paused'); } catch { /* */ } }
  function resume() { try { recRef.current?.resume(); setPhase('rec'); } catch { /* */ } }
  function stop() {
    if (tickRef.current != null) { clearInterval(tickRef.current); tickRef.current = null; }
    try { recRef.current?.stop(); } catch { /* */ }
    streamRef.current?.getTracks().forEach((t) => t.stop());
  }

  function reset() {
    setUrl((old) => { if (old) URL.revokeObjectURL(old); return null; });
    blobRef.current = null;
    chunksRef.current = [];
    secRef.current = 0;
    setSec(0);
    setPhase('idle');
  }

  async function save() {
    const blob = blobRef.current;
    if (!blob || busy) return;
    setBusy(true);
    try {
      const rec = await saveDraft(account.id, blob, activityName, 'audio');
      onSaved(rec);
    } catch (e: any) {
      toast(e?.message ?? 'Gagal menyimpan rekaman.', 'err');
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="modal" onClick={onClose}>
      {/* R36: tombol tutup eksplisit — klik backdrop & Esc tetap bisa */}
      <button type="button" className="mx" onClick={onClose} aria-label="Tutup" title="Tutup (Esc)">×</button>
      <div className="sheet" onClick={(e) => e.stopPropagation()}>
        <b><Mic size={16} /> Rekam audio</b>
        <p className="hint">Catatan suara untuk arsip (cth: sambutan, lagu, instruksi guru). Hasilnya menjadi media biasa: diberi nama dulu, lalu ikut antre unggah seperti foto/video.</p>
        {!supported ? (
          <>
            <p className="err-text">Browser ini tidak mendukung perekaman audio.</p>
            <button className="btn primary block" style={{ marginTop: 8 }} onClick={onClose}>Tutup</button>
          </>
        ) : err ? (
          <>
            <p className="err-text" role="alert" style={{ marginTop: 10 }}>{err}</p>
            <div className="row" style={{ marginTop: 8 }}>
              <button className="btn" onClick={() => { setErr(''); reset(); }}>Coba lagi</button>
              <button className="btn" onClick={onClose}>Tutup</button>
            </div>
          </>
        ) : (
          <div className="arec">
            <div className="arec-time" role="timer">
              {phase === 'rec' && <span className="arec-dot" aria-hidden="true" />}
              {fmtRecDur(sec)}
            </div>
            {meterOn && <canvas ref={waveRef} className="arec-wave" aria-hidden="true" />}
            {phase === 'idle' && (
              <button className="arec-btn" onClick={start} aria-label="Mulai merekam"><Mic size={30} /></button>
            )}
            {(phase === 'rec' || phase === 'paused') && (
              <div className="row" style={{ justifyContent: 'center', flexWrap: 'wrap' }}>
                {phase === 'rec'
                  ? <button className="btn" onClick={pause}><Pause size={18} />Jeda</button>
                  : <button className="btn" onClick={resume}><Play size={18} />Lanjut</button>}
                <button className="arec-btn stop" onClick={stop} aria-label="Berhenti merekam dan dengarkan"><Square size={22} /></button>
              </div>
            )}
            {phase === 'done' && url && (
              <>
                <audio className="arec-prev" controls src={url} preload="metadata" />
                <div className="row" style={{ width: '100%' }}>
                  <button className="btn primary" style={{ flex: 1 }} disabled={busy} onClick={save}>Simpan &amp; beri nama</button>
                  <button className="btn" disabled={busy} onClick={reset} aria-label="Buang dan rekam ulang"><Trash2 size={16} />Ulangi</button>
                </div>
              </>
            )}
            <p className="hint" style={{ textAlign: 'center' }}>
              {phase === 'rec' || phase === 'paused'
                ? `Merekam… berhenti otomatis di ${MAX_REC_SEC / 60} menit. Jeda tidak memutus rekaman — lanjutkan kapan saja.`
                : 'Format mengikuti kemampuan browser (webm/opus atau mp4) — hemat kuota, ±1 MB per 2–3 menit suara.'}
            </p>
          </div>
        )}
      </div>
    </div>
  );
}
