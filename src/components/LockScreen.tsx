// R43: layar kunci — overlay penuh DI ATAS aplikasi (div terakhir .app, z-index
// tertinggi). Isi aplikasi di baliknya TETAP hidup: rekaman video & unggahan
// latar tidak terputus selama terkunci. Buka = PIN 6 digit (lokal) atau sidik
// jari WebAuthn bila terdaftar. "Lupa PIN?" mengakhiri sesi + menghapus kunci
// perangkat — proteksi berlanjut di layar masuk (kode workspace + PIN).
import { useEffect, useMemo, useRef, useState, useSyncExternalStore } from 'react';
import { Delete, Fingerprint, LockKeyhole } from 'lucide-react';
import { getLockSnap, noteFail, subscribeLock, unlockApp, verifyFingerprint, verifyPin, webauthnSupported, type LockSnap } from '../lib/devicelock';
import { useAppName } from '../lib/branding';

export function LockScreen({ onLogout }: { onLogout: (clearLock: boolean) => void }) {
  const appName = useAppName();
  const snap = useSnap();
  const [pin, setPin] = useState('');
  const [err, setErr] = useState('');
  const [busy, setBusy] = useState(false);
  const [fpBusy, setFpBusy] = useState(false);
  const [waOk, setWaOk] = useState<boolean | null>(null);
  const [out, setOut] = useState(false); // konfirmasi "Lupa PIN?" inline
  const [now, setNow] = useState(() => Date.now());
  const busyRef = useRef(false);

  // deteksi dukungan sidik jari sekali saat layar terbuka
  useEffect(() => { let ok = true; webauthnSupported().then((v) => ok && setWaOk(v)).catch(() => ok && setWaOk(false)); return () => { ok = false; }; }, []);

  // pewaktu detik: hitung mundur jeda hukuman PIN salah
  useEffect(() => {
    if (!snap.lockUntil) return;
    const t = setInterval(() => setNow(Date.now()), 1000);
    return () => clearInterval(t);
  }, [snap.lockUntil]);

  const cool = Math.max(0, Math.ceil((snap.lockUntil - now) / 1000));

  const tryFp = async () => {
    if (busyRef.current || fpBusy || cool > 0) return;
    setFpBusy(true); setErr('');
    try {
      const ok = await verifyFingerprint(snap.credId);
      if (ok) { unlockApp(); return; }
      setErr('Sidik jari tidak dikenali atau dibatalkan — pakai PIN.');
    } finally { setFpBusy(false); }
  };

  const verify = async (p: string) => {
    if (busyRef.current || p.length !== 6) return;
    busyRef.current = true; setBusy(true); setErr('');
    try {
      if (await verifyPin(snap, p)) { unlockApp(); return; }
      noteFail();
      setPin('');
      setErr('PIN salah. Coba lagi.');
    } finally { busyRef.current = false; setBusy(false); }
  };

  const push = (d: number) => {
    if (busy || cool > 0) return;
    setErr('');
    const next = (pin + String(d)).slice(0, 6);
    setPin(next);
    if (next.length === 6) void verify(next);
  };
  const wipe = () => { if (!busy) { setPin((p) => p.slice(0, -1)); } };

  // papan ketik fisik: digit, Backspace, Enter
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (out || busy || cool > 0) return;
      if (/^[0-9]$/.test(e.key)) push(Number(e.key));
      else if (e.key === 'Backspace') wipe();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  });

  // coba sidik jari otomatis sekali saat layar muncul (bila terdaftar & didukung)
  const fpTried = useRef(false);
  useEffect(() => {
    if (fpTried.current || waOk !== true || !snap.credId) return;
    fpTried.current = true;
    void tryFp();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [waOk]);

  const sisa = useMemo(() => Math.max(0, 5 - snap.fails), [snap.fails]);

  return (
    <div className="cam-msg" style={{ zIndex: 90, padding: '24px 16px calc(24px + var(--safe-b))', gap: 10 }} role="dialog" aria-modal="true" aria-label="Layar kunci">
      <div className="auth" style={{ width: '100%', maxWidth: 340, textAlign: 'center' }}>
        <div className="brand" style={{ justifyContent: 'center' }}><i />{appName.toUpperCase()}</div>
        <h2 style={{ marginTop: 18, display: 'flex', alignItems: 'center', justifyContent: 'center', gap: 8 }}>
          <LockKeyhole size={20} /> Terkunci
        </h2>
        <p className="hint" style={{ color: '#A0A0A0' }}>
          Sesi & unggahan latar tetap berjalan. Masukkan PIN kunci layar perangkat ini.
        </p>
        <div className="pin" style={{ margin: '14px 0 6px', color: busy ? 'var(--text-2)' : '#fff' }}>
          {pin ? '•'.repeat(pin.length) : '······'}
        </div>
        {err && <p className="err-text" role="alert">{err}</p>}
        {!err && cool > 0 && <p className="err-text">Terlalu banyak percobaan. Coba lagi dalam {cool} dtk.</p>}
        {!err && !cool && snap.fails > 0 && <p className="hint" style={{ color: '#A0A0A0' }}>Sisa {sisa} percobaan sebelum jeda {30} dtk.</p>}

        {out ? (
          <div className="panel" style={{ textAlign: 'left', marginTop: 10 }}>
            <b>Keluar & hapus kunci layar?</b>
            <p className="hint" style={{ margin: '8px 0' }}>
              Sesi ditutup dan kunci layar perangkat ini dihapus. Proteksi berlanjut di layar masuk
              (kode workspace + PIN workspace). Foto draf di perangkat tetap aman.
            </p>
            <div className="row">
              <button className="btn danger" style={{ flex: 1 }} onClick={() => onLogout(true)}>Ya, keluar</button>
              <button className="btn" style={{ flex: 1 }} onClick={() => setOut(false)}>Batal</button>
            </div>
          </div>
        ) : (
          <div className="grid" style={{ maxWidth: 280, margin: '12px auto 0', gap: 8 }}>
            {[1, 2, 3, 4, 5, 6, 7, 8, 9].map((d) => (
              <button key={d} className="btn" style={{ minHeight: 56, fontSize: 20 }} disabled={busy || cool > 0} onClick={() => push(d)}>{d}</button>
            ))}
            <button className="btn" style={{ minHeight: 56, fontSize: 20 }} aria-label="Hapus" disabled={busy || cool > 0} onClick={wipe}><Delete size={20} /></button>
            <button className="btn" style={{ minHeight: 56, fontSize: 20 }} disabled={busy || cool > 0} onClick={() => push(0)}>0</button>
            <button className="btn primary" style={{ minHeight: 56, fontSize: 16 }} disabled={busy || pin.length !== 6} onClick={() => void verify(pin)}>Buka</button>
          </div>
        )}

        {waOk === true && snap.credId && !out && (
          <button className="btn block" style={{ marginTop: 10 }} disabled={fpBusy || busy || cool > 0} onClick={() => void tryFp()}>
            <Fingerprint size={18} /> {fpBusy ? 'Menunggu sidik jari…' : 'Buka dengan sidik jari'}
          </button>
        )}
        {waOk === false && !out && (
          <p className="hint" style={{ color: '#A0A0A0' }}>Sidik jari tidak didukung perangkat ini — PIN tetap melindungi.</p>
        )}

        {!out && (
          <p style={{ marginTop: 12 }}>
            <button className="btn" style={{ border: 0, background: 'none', color: '#A0A0A0' }} onClick={() => { setErr(''); setOut(true); }}>
              Lupa PIN?
            </button>
          </p>
        )}
      </div>
    </div>
  );
}

/** Langganan snapshot kunci (pola useSyncExternalStore lokal). */
function useSnap(): LockSnap {
  return useSyncExternalStore(subscribeLock, getLockSnap);
}
