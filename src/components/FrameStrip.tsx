// Rilis 19 — Strip film video: barisan thumbnail berjarak + tombol langkah
// halus (±0.1 dtk) + tombol "jadikan foto di posisi ini".
// Dipakai di ReviewScreen (draft baru) dan modal Detail galeri.
import { useEffect, useRef, useState, type RefObject } from 'react';
import { Camera } from 'lucide-react';
import { buildFilmstrip, fmtDur, type StripThumb } from '../lib/videostudio';

interface P {
  blob: Blob;
  /** Elemen video yang sedang DITAMPILKAN (dipakai untuk seek & ambil waktu). */
  playerRef: RefObject<HTMLVideoElement | null>;
  /** Dipanggil saat tombol ambil frame ditekan (induk yang menyimpan fotonya). */
  onGrab: (t: number) => void;
  grabBusy?: boolean;
  grabLabel?: string;
  /** Laporan durasi (null bila tidak terbaca) — dipakai induk untuk UI potong. */
  onReady?: (duration: number | null) => void;
}

const THUMB_H_CSS = 84; // px — sinkron dengan lebar .fsthumb di app.css

export function FrameStrip({ blob, playerRef, onGrab, grabBusy, grabLabel, onReady }: P) {
  const [thumbs, setThumbs] = useState<StripThumb[]>([]);
  const [dur, setDur] = useState<number | null>(null);
  const [cur, setCur] = useState(0);
  const [ready, setReady] = useState(false);
  const urlsRef = useRef<string[]>([]);

  // Bangun strip saat blob berganti; batalkan & bersihkan saat lepas.
  useEffect(() => {
    const abort = { aborted: false };
    setThumbs([]);
    setDur(null);
    setCur(0);
    setReady(false);
    onReady?.(null);
    const count = 10;
    buildFilmstrip(blob, count, (th) => {
      if (abort.aborted) { URL.revokeObjectURL(th.url); return; }
      urlsRef.current.push(th.url);
      setThumbs((prev) => [...prev, th]);
    }, abort).then((r) => {
      if (abort.aborted) {
        for (const t of r.thumbs) URL.revokeObjectURL(t.url);
        return;
      }
      for (const t of r.thumbs) if (!urlsRef.current.includes(t.url)) urlsRef.current.push(t.url);
      setDur(r.duration);
      setReady(true);
      onReady?.(r.duration);
    }).catch(() => {
      if (abort.aborted) return;
      setReady(true);
      onReady?.(null);
    });
    return () => {
      abort.aborted = true;
      for (const u of urlsRef.current) URL.revokeObjectURL(u);
      urlsRef.current = [];
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [blob]);

  // Pantau posisi pemutar (untuk penanda & chip waktu).
  useEffect(() => {
    const v = playerRef.current;
    if (!v) return;
    const upd = () => setCur(v.currentTime || 0);
    v.addEventListener('timeupdate', upd);
    v.addEventListener('seeked', upd);
    upd();
    return () => { v.removeEventListener('timeupdate', upd); v.removeEventListener('seeked', upd); };
  }, [playerRef, blob]);

  const seek = (t: number) => {
    const v = playerRef.current;
    const max = dur != null ? Math.max(0, dur - 0.05) : Number.MAX_SAFE_INTEGER;
    const tt = Math.min(Math.max(0, t), max);
    if (v) { try { v.currentTime = tt; } catch { /* */ } }
    setCur(tt);
  };
  const step = (d: number) => seek((playerRef.current?.currentTime ?? cur) + d);

  // Thumbnail terdekat dengan posisi sekarang (disorot).
  let near = -1;
  if (thumbs.length) {
    let best = Infinity;
    thumbs.forEach((t, i) => { const d = Math.abs(t.t - cur); if (d < best) { best = d; near = i; } });
  }

  const grabNow = () => onGrab(playerRef.current?.currentTime ?? cur);

  return (
    <div className="fstrip" style={{ marginTop: 10 }}>
      <div className="fstrip-head">
        <b>Strip film</b>
        <span className="hint" style={{ margin: 0 }}>
          {dur != null ? `Durasi ${fmtDur(dur)} · ketuk gambar untuk melompat` : ready ? 'durasi tidak terbaca' : 'membuat strip…'}
        </span>
      </div>
      <div className="fstrip-row">
        <div className="fstrip-inner">
          {thumbs.map((t, i) => (
            <button key={t.t} className={`fsthumb ${i === near ? 'on' : ''}`} onClick={() => seek(t.t)}
              aria-label={`Lompat ke ${fmtDur(t.t)}`}>
              <img src={t.url} alt="" />
              <span>{fmtDur(t.t)}</span>
            </button>
          ))}
          {!ready && Array.from({ length: 6 }, (_, i) => <span key={i} className="fsskel" style={{ width: THUMB_H_CSS }} />)}
          {thumbs.length > 0 && dur != null && dur > 0 && (
            <span className="fsph" aria-hidden="true" style={{ left: `${(Math.min(cur / dur, 1) * 100).toFixed(2)}%` }} />
          )}
        </div>
      </div>
      {ready && thumbs.length === 0 && (
        <p className="hint">Strip film tidak dapat dibuat di browser ini — gunakan tombol langkah dan posisi pemutar di bawah.</p>
      )}
      <div className="fs-step">
        <button onClick={() => step(-1)} aria-label="Mundur 1 detik">−1 dtk</button>
        <button onClick={() => step(-0.1)} aria-label="Mundur 0,1 detik">−0.1</button>
        <span className="fscur">{fmtDur(cur)}{dur != null ? ` / ${fmtDur(dur)}` : ''}</span>
        <button onClick={() => step(0.1)} aria-label="Maju 0,1 detik">+0.1</button>
        <button onClick={() => step(1)} aria-label="Maju 1 detik">+1 dtk</button>
      </div>
      <button className="btn block" disabled={grabBusy} onClick={grabNow}>
        <Camera size={16} />{grabBusy ? 'Mengambil frame…' : grabLabel ?? 'Jadikan foto di posisi ini'}
      </button>
    </div>
  );
}
