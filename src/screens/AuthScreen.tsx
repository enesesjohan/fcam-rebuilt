import { useState } from 'react';
import { api, ApiError } from '../lib/api';
import { useAppName } from '../lib/branding';
import { loadDevice } from '../lib/settings'; // R42: label perangkat
import { setGate } from '../lib/devicegate'; // R63: status gerbang dari login/aktivasi
import { getPwaState } from '../lib/pwa'; // R63: laporkan app terpasang (standalone)
import { isNativeApp } from '../lib/native'; // R74: APK selalu terhitung aplikasi terpasang
import { rememberWs } from '../lib/workspaces'; // R95: daftar workspace per HP (ganti workspace tanpa keluar)
import type { Account } from '../lib/types';

const fmtCode = (c: string) => (c.length === 8 ? `${c.slice(0, 4)}-${c.slice(4)}` : c);

// R42: label perangkat utk daftar perangkat admin — nama pilihan staf
// (Pengaturan -> nama perangkat) atau label otomatis dari peramban.
function deviceLabel(): string {
  try {
    const named = loadDevice().label.trim();
    if (named) return named.slice(0, 60);
    const ua = navigator.userAgent;
    const plat = /Android/.test(ua) ? 'Android' : /iPhone|iPad|iPod/.test(ua) ? 'iOS' : /Windows/.test(ua) ? 'Windows' : /Mac/.test(ua) ? 'macOS' : /Linux/.test(ua) ? 'Linux' : 'Perangkat';
    const m = ua.match(/(Edg|CriOS|Firefox|Chrome|Safari)\/(\d+)/);
    if (!m) return plat;
    const br = m[1] === 'Edg' ? 'Edge' : m[1] === 'CriOS' ? 'Chrome iOS' : m[1];
    return `${plat} ${br} ${m[2]}`;
  } catch { return ''; }
}

export function AuthScreen({ initialCode, expired, onAuthed }: { initialCode: string; expired: boolean; onAuthed: (a: Account) => void }) {
  const appName = useAppName();
  const [mode, setMode] = useState<'login' | 'activate'>('login');
  const [code, setCode] = useState(initialCode);
  const [pin, setPin] = useState('');
  const [name, setName] = useState('');
  const [boot, setBoot] = useState('');
  const [pin2, setPin2] = useState('');
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');
  const [created, setCreated] = useState<Account | null>(null);
  const digits = (v: string) => v.replace(/\D/g, '').slice(0, 6);

  async function submit() {
    setErr('');
    if (mode === 'activate') {
      if (pin.length !== 6 || boot.length !== 6) return setErr('PIN harus 6 digit.');
      if (pin !== pin2) return setErr('Pengulangan PIN baru tidak cocok.');
      if (pin === boot) return setErr('PIN baru tidak boleh sama dengan PIN aktivasi.');
    } else if (pin.length !== 6) return setErr('PIN harus 6 digit.');
    setBusy(true);
    try {
      if (mode === 'activate') {
        const r = await api.activate({ name, bootstrapPin: boot, newPin: pin, device: deviceLabel(), deviceId: loadDevice().id, deviceName: loadDevice().label.trim(), pwaInstalled: getPwaState().standalone || isNativeApp() }); // R42: + device; R44: + deviceId; R63: + deviceName (nama pilihan staf, bisa kosong) + pwaInstalled
        setGate(r.gate); // R63: mode terbatas bila perangkat belum selesai diatur
        rememberWs(r.account.code, r.account.name); // R95: catat workspace baru di daftar perangkat ini
        setCreated(r.account);
      } else {
        const r = await api.login({ code, pin, device: deviceLabel(), deviceId: loadDevice().id, deviceName: loadDevice().label.trim(), pwaInstalled: getPwaState().standalone || isNativeApp() }); // R63: + deviceName/pwaInstalled
        setGate(r.gate); // R63: status gerbang sesi baru
        rememberWs(r.account.code, r.account.name); // R95: catat/segarkan workspace di daftar perangkat ini
        onAuthed(r.account); // R42: + device; R44: + deviceId
      }
    } catch (e) {
      const a = e as ApiError;
      setErr(a.status === 429 ? `Terlalu banyak percobaan. Coba lagi dalam ${Math.ceil((a.data?.retryAfter ?? 60) / 60)} menit.` : a.message);
    } finally { setBusy(false); }
  }

  if (created) {
    return (
      <div className="scroll"><div className="auth">
        <div className="brand"><i />{appName.toUpperCase()}</div>
        <h2>Workspace dibuat</h2>
        <p className="muted">Catat kode workspace ini. Anda memerlukannya bersama PIN setiap kali masuk di perangkat lain.</p>
        <div className="panel" style={{ textAlign: 'center', fontSize: 28, fontWeight: 800, letterSpacing: '.1em' }}>{fmtCode(created.code)}</div>
        <button className="btn primary block" onClick={() => onAuthed(created)}>Mulai memotret</button>
      </div></div>
    );
  }

  return (
    <div className="scroll"><div className="auth">
      <div className="brand"><i />{appName.toUpperCase()}</div>
      <h2 style={{ marginTop: 24 }}>{mode === 'login' ? 'Masuk' : 'Aktivasi workspace'}</h2>
      {expired && <p className="err-text">Sesi berakhir. Foto Anda tetap aman di perangkat. Masuk kembali untuk melanjutkan unggahan.</p>}
      {mode === 'login' ? (
        <>
          <div className="field"><label htmlFor="code">Kode workspace</label>
            <input id="code" className="input" value={code} autoCapitalize="characters" autoComplete="username" onChange={(e) => setCode(e.target.value.toUpperCase())} placeholder="XXXX-XXXX" /></div>
          <div className="field"><label htmlFor="pin">PIN (6 digit)</label>
            <input id="pin" className="input pin" type="password" inputMode="numeric" autoComplete="current-password" value={pin} onChange={(e) => setPin(digits(e.target.value))} onKeyDown={(e) => e.key === 'Enter' && submit()} /></div>
        </>
      ) : (
        <>
          <div className="field"><label htmlFor="n">Nama sekolah / workspace</label>
            <input id="n" className="input" value={name} onChange={(e) => setName(e.target.value)} /></div>
          <div className="field"><label htmlFor="b">PIN aktivasi</label>
            <input id="b" className="input pin" type="password" inputMode="numeric" value={boot} onChange={(e) => setBoot(digits(e.target.value))} />
            <p className="hint">PIN sementara dari administrator server. Hanya dipakai sekali untuk membuat workspace.</p></div>
          <div className="field"><label htmlFor="p1">PIN baru (6 digit)</label>
            <input id="p1" className="input pin" type="password" inputMode="numeric" autoComplete="new-password" value={pin} onChange={(e) => setPin(digits(e.target.value))} /></div>
          <div className="field"><label htmlFor="p2">Ulangi PIN baru</label>
            <input id="p2" className="input pin" type="password" inputMode="numeric" autoComplete="new-password" value={pin2} onChange={(e) => setPin2(digits(e.target.value))} /></div>
        </>
      )}
      {err && <p className="err-text" role="alert">{err}</p>}
      <button className="btn primary block" disabled={busy} onClick={submit}>{busy ? 'Memproses…' : mode === 'login' ? 'Masuk' : 'Aktifkan'}</button>
      <p style={{ textAlign: 'center' }}>
        <button className="btn" style={{ border: 0, background: 'none', color: 'var(--text-2)' }} onClick={() => { setErr(''); setPin(''); setMode(mode === 'login' ? 'activate' : 'login'); }}>
          {mode === 'login' ? 'Belum punya workspace? Aktivasi' : 'Sudah punya workspace? Masuk'}
        </button>
      </p>
    </div></div>
  );
}
