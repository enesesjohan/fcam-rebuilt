import { useCallback, useEffect, useRef, useState, useSyncExternalStore } from 'react';
import { Toaster } from './components/Toaster';
import { Sidebar } from './components/Sidebar';
import { BottomNav } from './components/BottomNav';
import { DialogHost } from './components/Dialog';
import { LockScreen } from './components/LockScreen'; // R43: kunci layar (overlay)
import { api, ApiError } from './lib/api';
import { initBranding } from './lib/branding';
import { setWorkspaceCompression, setWorkspaceVideoProfile, setDeviceVideoProfile } from './lib/compression';
import { applyTheme, cacheAccount, loadCachedAccount, loadSettings, saveSettings, uiScaleFactor, type Settings } from './lib/settings';
import { getLockSnap, initLockApp, resetLockAll, subscribeLock } from './lib/devicelock'; // R43: kunci layar per perangkat
import { checkUpdate } from './lib/update'; // R46: cek pembaruan otomatis
import { toast } from './lib/toast';
import { getSyncStatus, startSync, stopSync, subscribeSync } from './lib/sync';
import type { Account } from './lib/types';
import { AuthScreen } from './screens/AuthScreen';
import { CameraScreen } from './screens/CameraScreen';
import { GalleryScreen } from './screens/GalleryScreen';
import { ListsScreen } from './screens/ListsScreen';
import { ReviewScreen } from './screens/ReviewScreen';
import { SettingsScreen } from './screens/SettingsScreen';

type Screen = 'camera' | 'review' | 'gallery' | 'lists' | 'settings';
interface Nav { screen: Screen; id?: string }

export default function App() {
  const [settings, setSettingsState] = useState<Settings>(loadSettings);
  const [account, setAccount] = useState<Account | null>(null);
  const [boot, setBoot] = useState<'loading' | 'auth' | 'ready'>('loading');
  const depth = useRef<number>(history.state?.d ?? 0);
  const [nav, setNav] = useState<Nav>(() => (history.state?.screen ? { screen: history.state.screen, id: history.state.id } : { screen: 'camera' }));
  const sync = useSyncExternalStore(subscribeSync, getSyncStatus);
  // R43: kunci layar per perangkat — overlay di atas aplikasi; isi di baliknya tetap hidup
  const lock = useSyncExternalStore(subscribeLock, getLockSnap);
  useEffect(() => { initLockApp(); }, []);

  const setSettings = useCallback((p: Partial<Settings>) => setSettingsState((s) => { const n = { ...s, ...p }; saveSettings(n); return n; }), []);
  // R40: pilihan profil video perangkat ini -> modul kompresi (dipatok batas admin saat dibaca)
  useEffect(() => { setDeviceVideoProfile(settings.videoProfile); }, [settings.videoProfile]);

  useEffect(() => applyTheme(settings.theme), [settings.theme]);
  // R48: skala tampilan — var CSS --ui-k mengatur besar teks/tombol/jarak di
  // seluruh aplikasi (tokens.css). Nilai awal dipasang di main.tsx (tanpa
  // kedip); efek ini menjaga perubahan langsung saat staf mengganti tingkat.
  useEffect(() => {
    const k = uiScaleFactor(settings.uiScale);
    document.documentElement.style.setProperty('--ui-k', String(k));
    return () => { document.documentElement.style.removeProperty('--ui-k'); };
  }, [settings.uiScale]);
  useEffect(() => { void initBranding(); }, []);
  // R46: cek pembaruan otomatis (4 dtk setelah dibuka, tiap 6 jam, saat kembali aktif
  // min. 1 jam sejak cek terakhir). Toast SEKALI per build baru (penanda di
  // sessionStorage) supaya tidak berulang; /sw.js v16 tak menghalangi (query unik).
  useEffect(() => {
    if (!import.meta.env.PROD) return;
    let seen = '';
    try { seen = sessionStorage.getItem('sl.upd.seen') || ''; } catch { /* */ }
    const notify = (sig: string) => {
      if (!sig || sig === seen) return;
      seen = sig;
      try { sessionStorage.setItem('sl.upd.seen', sig); } catch { /* */ }
      toast('Pembaruan aplikasi tersedia — buka menu Lainnya > Periksa pembaruan (HP) atau muat ulang halaman.', 'info', 7000);
    };
    let last = 0;
    const run = async (force: boolean) => {
      const now = Date.now();
      if (!force && now - last < 3600000) return;
      last = now;
      if (!navigator.onLine) return;
      try { const r = await checkUpdate(); if (r.status === 'update') notify(r.signature); } catch { /* diam: cek berikutnya */ }
    };
    const t = setTimeout(() => { void run(true); }, 4000);
    const iv = setInterval(() => { void run(false); }, 21600000);
    const vis = () => { if (document.visibilityState === 'visible') void run(false); };
    document.addEventListener('visibilitychange', vis);
    return () => { clearTimeout(t); clearInterval(iv); document.removeEventListener('visibilitychange', vis); };
  }, []);

  // Rasa aplikasi asli di PC: menu klik kanan BROWSER dimatikan di seluruh aplikasi.
  // Pengecualian: kolom isian (salin/tempel tetap jalan) dan area yang memang boleh
  // disalin (panel/modal informasi sistem). Menu aplikasi sendiri dipasang per layar.
  useEffect(() => {
    const on = (e: MouseEvent) => {
      const el = e.target instanceof HTMLElement ? e.target : null;
      if (!el) return;
      if (el.closest('input, textarea, [contenteditable], .sysinfo, .allow-ctx')) return;
      e.preventDefault();
    };
    document.addEventListener('contextmenu', on);
    return () => document.removeEventListener('contextmenu', on);
  }, []);

  const go = useCallback((screen: Screen, id?: string) => {
    depth.current += 1;
    history.pushState({ screen, id, d: depth.current }, '');
    setNav({ screen, id });
  }, []);
  const back = useCallback(() => { if (depth.current > 0) history.back(); else setNav({ screen: 'camera' }); }, []);
  const toCamera = useCallback(() => { if (depth.current > 0) history.go(-depth.current); else setNav({ screen: 'camera' }); }, []);
  useEffect(() => {
    const on = (e: PopStateEvent) => {
      const s = e.state;
      if (s?.screen) { depth.current = s.d; setNav({ screen: s.screen, id: s.id }); }
      else { depth.current = 0; setNav({ screen: 'camera' }); }
    };
    addEventListener('popstate', on);
    return () => removeEventListener('popstate', on);
  }, []);

  useEffect(() => {
    (async () => {
      try {
        const s = await api.session();
        cacheAccount(s.account);
        setWorkspaceCompression(s.account.compression); // tingkat kompresi workspace ini
        setWorkspaceVideoProfile(s.account.videoProfile); // R40: batas atas profil video dari admin
        setAccount(s.account); setBoot('ready');
      } catch (e) {
        if (e instanceof ApiError && e.status === 401) { setBoot('auth'); return; }
        const c = loadCachedAccount();
        if (c) { setWorkspaceCompression(c.compression); setWorkspaceVideoProfile(c.videoProfile); setAccount(c); setBoot('ready'); } else setBoot('auth');
      }
    })();
  }, []);

  useEffect(() => {
    if (boot === 'ready' && account) {
      void startSync(account.id);
      navigator.storage?.persist?.().catch(() => {});
    }
  }, [boot, account]);

  useEffect(() => { if (sync.sessionExpired && boot === 'ready') { stopSync(); setBoot('auth'); } }, [sync.sessionExpired, boot]);

  const authed = (a: Account) => {
    cacheAccount(a); setWorkspaceCompression(a.compression); setWorkspaceVideoProfile(a.videoProfile);
    setAccount(a); setSettings({ lastCode: a.code }); setBoot('ready');
    history.replaceState(null, ''); depth.current = 0; setNav({ screen: 'camera' });
  };
  const logout = async (clearLock?: boolean) => {
    if (clearLock === true) resetLockAll(); // R43: jalur "Lupa PIN?" — hapus kunci perangkat ini
    await api.logout().catch(() => {}); stopSync(); cacheAccount(null); setAccount(null); setBoot('auth');
  };

  const lockGate = boot === 'ready' && !!account && lock.locked; // R43: kunci hanya saat sesi terbuka
  let body;
  if (boot === 'loading') body = <div className="empty" style={{ margin: 'auto' }}>Memuat…</div>;
  else if (boot === 'auth' || !account) body = <AuthScreen initialCode={settings.lastCode} expired={sync.sessionExpired} onAuthed={authed} />;
  else {
    const common = { account, settings, setSettings };
    body = nav.screen === 'review' && nav.id ? <ReviewScreen account={account} id={nav.id} back={back} toCamera={toCamera} settings={settings} setSettings={setSettings} />
      : nav.screen === 'gallery' ? <GalleryScreen account={account} settings={settings} back={back} go={go} />
      : nav.screen === 'lists' ? <ListsScreen {...common} back={back} />
      : nav.screen === 'settings' ? <SettingsScreen {...common} back={back} logout={logout} />
      : <CameraScreen {...common} go={go} />;
  }
  return (
    <div className="app">
      {account && boot === 'ready' && !lockGate && <Sidebar active={nav.screen} go={go} account={account} />}
      <div key={`${nav.screen}:${nav.id ?? ''}`} className="screen scr-enter">{body}</div>
      {/* R29: navigasi bawah 5 tombol (HP/tablet) + dialog aplikasi gaya asli */}
      {account && boot === 'ready' && !lockGate && <BottomNav active={nav.screen} go={go} account={account} logout={logout} />}
      <DialogHost />
      <Toaster />
      {lockGate && <LockScreen onLogout={(cl) => { void logout(cl === true); }} />}
    </div>
  );
}
