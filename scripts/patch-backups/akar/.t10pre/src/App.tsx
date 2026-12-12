import { lazy, Suspense, useCallback, useEffect, useRef, useState, useSyncExternalStore } from 'react';
import { Smartphone } from 'lucide-react'; // R67: ikon kartu kunci portrait
import { Toaster } from './components/Toaster';
import { Sidebar } from './components/Sidebar';
import { BottomNav } from './components/BottomNav';
import { DialogHost } from './components/Dialog';
import { LockScreen } from './components/LockScreen'; // R43: kunci layar (overlay)
import { api, ApiError } from './lib/api';
import { initBranding } from './lib/branding';
import { setWorkspaceCompression, setWorkspaceVideoProfile, setDeviceVideoProfile, setDevicePhotoWebp } from './lib/compression';
import { applyTheme, cacheAccount, loadCachedAccount, loadSettings, saveSettings, uiScaleFactor, type Settings } from './lib/settings';
import { getLockSnap, initLockApp, resetLockAll, subscribeLock } from './lib/devicelock'; // R43: kunci layar per perangkat
import { checkUpdate } from './lib/update'; // R46: cek pembaruan otomatis
import { toast } from './lib/toast';
import { getSyncStatus, startSync, stopSync, subscribeSync, retryAll } from './lib/sync';
import { useOnline } from './lib/hooks'; // R70: banner offline global (satu sumber kebenaran: event online/offline)
import { clearGate, gateHints, getGateSnap, refreshGate, reportGate, setGate, subscribeGate, type GateSnap } from './lib/devicegate'; // R63: gerbang perangkat
import { getPwaState } from './lib/pwa'; // R63: deteksi terpasang (standalone)
import { landBlockActive, useTouchLandscape } from './lib/orient'; // R67 lanskap ringkas + R71 keputusan murni landBlockActive
import { useDualPane } from './lib/dualpane'; // R71: layar cukup lebar utk dual pane (>=800px, real-time)
import type { Account } from './lib/types';
import { AuthScreen } from './screens/AuthScreen';
import { CameraScreen } from './screens/CameraScreen';
// R78: code splitting — layar yang jarang/besar dimuat hanya saat dibuka.
// GalleryScreen membawa cutout/OCR/semantic/denoise/kolase/A4 (puluhan KB
// kode) walau pengguna cuma memotret; sekarang chunk-nya lazy.
const ControlRoomScreen = lazy(() => import('./screens/ControlRoomScreen').then((m) => ({ default: m.ControlRoomScreen }))); // R55: Ruang Kendali (laptop)
const GalleryScreen = lazy(() => import('./screens/GalleryScreen').then((m) => ({ default: m.GalleryScreen })));
const ListsScreen = lazy(() => import('./screens/ListsScreen').then((m) => ({ default: m.ListsScreen })));
const ReviewScreen = lazy(() => import('./screens/ReviewScreen').then((m) => ({ default: m.ReviewScreen })));
const SettingsScreen = lazy(() => import('./screens/SettingsScreen').then((m) => ({ default: m.SettingsScreen })));

type Screen = 'camera' | 'review' | 'gallery' | 'lists' | 'settings' | 'kendali'; // R55: + kendali
interface Nav { screen: Screen; id?: string }

export default function App() {
  const [settings, setSettingsState] = useState<Settings>(loadSettings);
  const [account, setAccount] = useState<Account | null>(null);
  const [boot, setBoot] = useState<'loading' | 'auth' | 'ready'>('loading');
  const depth = useRef<number>(history.state?.d ?? 0);
  const [nav, setNav] = useState<Nav>(() => (history.state?.screen ? { screen: history.state.screen, id: history.state.id } : { screen: 'camera' }));
  const sync = useSyncExternalStore(subscribeSync, getSyncStatus);
  const online = useOnline(); // R70: status koneksi — pemandu banner offline global
  // R43: kunci layar per perangkat — overlay di atas aplikasi; isi di baliknya tetap hidup
  const lock = useSyncExternalStore(subscribeLock, getLockSnap);
  // R63: gerbang perangkat — null = belum tahu (offline) => diperlakukan lolos
  const gate = useSyncExternalStore(subscribeGate, getGateSnap);
  useEffect(() => { initLockApp(); }, []);

  const setSettings = useCallback((p: Partial<Settings>) => setSettingsState((s) => { const n = { ...s, ...p }; saveSettings(n); return n; }), []);
  // R40: pilihan profil video perangkat ini -> modul kompresi (dipatok batas admin saat dibaca)
  useEffect(() => { setDeviceVideoProfile(settings.videoProfile); }, [settings.videoProfile]);
  // R52: format foto hemat WebP — diterapkan ke mesin kompresi (foto baru saja, foto lama utuh)
  useEffect(() => { setDevicePhotoWebp(settings.photoWebp); }, [settings.photoWebp]);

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
  // R70: ketuk pintu service worker supaya app shell di cache disegarkan
  // (build yang barusan dibuka online = build yang tersedia offline nanti;
  // sw.js v17 yang mengerjakan, lengkap dengan pemangkasan aset lama).
  useEffect(() => {
    if (!import.meta.env.PROD) return;
    const sw = navigator.serviceWorker;
    if (!sw) return;
    const post = () => { try { sw.controller?.postMessage({ type: 'refresh-shell' }); } catch { /* belum ada controller */ } };
    const t = window.setTimeout(post, 3000);
    sw.addEventListener('controllerchange', post);
    return () => { window.clearTimeout(t); sw.removeEventListener('controllerchange', post); };
  }, []);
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

  // R51 #4: peringatan kuota - SEKALI per hari per perangkat, hanya jika >= 80%.
  // Penanda hari disimpan HANYA setelah angka kuota berhasil didapat (offline
  // hari ini = dicoba lagi saat aplikasi dibuka berikutnya). >= 95% = merah.
  useEffect(() => {
    if (!account) return;
    const today = new Date().toISOString().slice(0, 10);
    try { if (localStorage.getItem('sl.quota.warn.day') === today) return; } catch { /* lanjut tanpa penanda */ }
    if (!navigator.onLine) return;
    api.storage().then((s) => {
      try { localStorage.setItem('sl.quota.warn.day', today); } catch { /* penanda gagal - cek lagi nanti */ }
      const pct = s.quotaBytes > 0 ? Math.floor(((s.usedBytes + s.reservedBytes) / s.quotaBytes) * 100) : 0;
      if (pct >= 95) toast(`Kuota workspace hampir habis (${pct}% terpakai) - segera hubungi admin.`, 'err', 9000);
      else if (pct >= 80) toast(`Kuota workspace sudah ${pct}% terpakai - hubungi admin bila perlu tambahan.`, 'info', 9000);
    }).catch(() => { /* diam: dicoba lagi saat aplikasi dibuka */ });
  }, [account]);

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
        setGate(s.gate); // R63: status gerbang perangkat ini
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

  useEffect(() => { if (sync.sessionExpired && boot === 'ready') { stopSync(); clearGate(); setBoot('auth'); } }, [sync.sessionExpired, boot]);

  // R63: gerbang perangkat —
  // (a) hitung mundur mode terbatas; habis = keluar otomatis (server 401 gate_expired sebagai garis belakang)
  useEffect(() => {
    if (!account || boot !== 'ready' || !gate || gate.pass || !gate.deadline) return;
    const iv = setInterval(() => {
      if (Date.now() > gate.deadline) {
        clearInterval(iv);
        toast('Waktu pengaturan perangkat habis — silakan masuk kembali dan lengkapi pengaturannya.', 'err', 9000);
        void logout();
      }
    }, 1000);
    return () => clearInterval(iv);
  }, [account, boot, gate]);
  // (b) app berjalan TERPASANG (standalone) tapi gerbang belum lolos -> laporkan otomatis
  //     (menutup celah: pasang PWA saat sesi terbatas masih hidup, kembali ke app terpasang)
  useEffect(() => {
    if (!account || boot !== 'ready' || !gate || gate.pass) return;
    if (getPwaState().standalone) void reportGate();
  }, [account, boot, gate]);
  // (c) gerangan BARU SAJA lolos -> antrean unggahan yang tertahan dicoba ulang
  const prevPass = useRef<boolean | null>(null);
  useEffect(() => {
    const p = gate ? gate.pass : null;
    if (p === true && prevPass.current === false) void retryAll();
    prevPass.current = p;
  }, [gate]);

  const authed = (a: Account) => {
    cacheAccount(a); setWorkspaceCompression(a.compression); setWorkspaceVideoProfile(a.videoProfile);
    setAccount(a); setSettings({ lastCode: a.code }); setBoot('ready');
    history.replaceState(null, ''); depth.current = 0; setNav({ screen: 'camera' });
  };
  const logout = async (clearLock?: boolean) => {
    if (clearLock === true) resetLockAll(); // R43: jalur "Lupa PIN?" — hapus kunci perangkat ini
    await api.logout().catch(() => {}); stopSync(); clearGate(); cacheAccount(null); setAccount(null); setBoot('auth');
  };

  const lockGate = boot === 'ready' && !!account && lock.locked; // R43: kunci hanya saat sesi terbuka
  const gateRestricted = boot === 'ready' && !!account && !!gate && !gate.pass; // R63: mode terbatas
  // R67: mode lanskap ringkas — perangkat sentuh yang mendatar HANYA untuk
  // memotret. Layar Kamera menyusut jadi tombol penting (lihat CameraScreen:
  // rana + Foto/Video + grid + lampu + info); SEMUA layar lain (galeri, daftar,
  // pengaturan, ulas, ruang kendali) diganti kartu "putar kembali ke tegak".
  // Navigasi bawah & sidebar ikut disembunyikan supaya yang tersisa betul-betul
  // hanya kamera; tombol "Buka Kamera" di kartu jadi pintu keluar satu-satunya.
  // PC/laptop (pointer fine) & posisi tegak: aplikasi seperti sediakala.
  const land = useTouchLandscape();
  // R71 (OPSI B): kunci lanskap jadi fungsi murni landBlockActive (orient.ts,
  // diuji di tests/orient.test.ts) — GALERI dibebaskan saat layar cukup lebar
  // (>=800px dual pane); layar lain & HP kecil lanskap tetap R67 penuh.
  const dpWide = useDualPane();
  const landBlocked = boot === 'ready' && !!account && landBlockActive(nav.screen, land, dpWide);
  let body;
  if (boot === 'loading') body = <div className="empty" style={{ margin: 'auto' }}>Memuat…</div>;
  else if (boot === 'auth' || !account) body = <AuthScreen initialCode={settings.lastCode} expired={sync.sessionExpired} onAuthed={authed} />;
  else {
    const common = { account, settings, setSettings };
    body = nav.screen === 'review' && nav.id ? <ReviewScreen account={account} id={nav.id} back={back} toCamera={toCamera} settings={settings} setSettings={setSettings} />
      : nav.screen === 'gallery' ? <GalleryScreen account={account} settings={settings} back={back} go={go} />
      : nav.screen === 'lists' ? <ListsScreen {...common} back={back} />
      : nav.screen === 'kendali' ? <ControlRoomScreen account={account} back={back} /> // R55
      : nav.screen === 'settings' ? <SettingsScreen {...common} back={back} logout={logout} />
      : <CameraScreen {...common} go={go} />;
  }
  return (
    <div className="app">
      {account && boot === 'ready' && !lockGate && !land && <Sidebar active={nav.screen} go={go} account={account} adminShortcut={settings.adminShortcut} />}
      {/* UI1: pindah layar tanpa jejak riwayat maju/mundur — cukup ganti state */}
      <div key={`${nav.screen}:${nav.id ?? ''}`} className="screen scr-enter">
        {/* R63: banner mode terbatas — selalu terlihat di atas layar aktif (di atas Bar,
            mendorong konten turun; tak menutupi apa pun) sampai perangkat selesai diatur */}
        {gateRestricted && gate && <GateBanner g={gate} onCheck={() => void refreshGate()} />}
        {/* R70: banner offline global — satu baris konsisten di semua layar.
            Pil "Offline" di Kamera tetap (detail sinkron/antrean); banner ini
            menjelaskan ke semua layar bahwa tidak ada data yang hilang. */}
        {boot !== 'loading' && !online && !lockGate && (
          <div className="offban" role="status" aria-live="polite">
            <span className="offban-dot" aria-hidden="true" />
            Offline — foto &amp; data aman di perangkat. Unggahan &amp; sinkron lanjut otomatis saat tersambung.
          </div>
        )}
        {/* R67: lanskap sentuh — layar non-kamera diganti kartu (state layar di
            belakangnya TIDAK dibongkar; begitu diputar tegak, semuanya lanjut) */}
        {landBlocked ? <LandLockCard onCamera={toCamera} /> : (
          /* R78: Suspense — layar lazy tunggu chunk-nya; fallback ringan senada boot */
          <Suspense fallback={<div className="empty" style={{ margin: 'auto' }}>Memuat…</div>}>{body}</Suspense>
        )}
      </div>
      {/* R29: navigasi bawah 5 tombol (HP/tablet) + dialog aplikasi gaya asli.
          R67: disembunyikan saat lanskap sentuh — mode itu hanya untuk kamera. */}
      {account && boot === 'ready' && !lockGate && !land && <BottomNav active={nav.screen} go={go} account={account} logout={logout} adminShortcut={settings.adminShortcut} />}
      <DialogHost />
      <Toaster />
      {lockGate && <LockScreen onLogout={(cl) => { void logout(cl === true); }} />}
    </div>
  );
}

/** R67: kartu kunci portrait — tampil MENGGANTIKAN layar non-kamera saat
 *  perangkat sentuh diputar mendatar. Mode lanskap memang sengaja dibuat
 *  "hanya memotret" (rana + Foto/Video + grid + lampu + info di CameraScreen);
 *  semua menu lain menunggu perangkat diputar tegak kembali. Kartu ini
 *  mengambil alih seluruh layar (fixed, z di bawah toast) dan menyediakan
 *  satu pintu: tombol Buka Kamera — satu-satunya layar yang hidup saat
 *  mendatar. Layar yang tertukar TIDAK dibongkar: memutar balik HP
 *  mengembalikan posisi (folder, gulir, pilihan) seperti semula. */
function LandLockCard({ onCamera }: { onCamera: () => void }) {
  return (
    <div className="landlock" role="status" aria-live="polite">
      <span className="landlock-ic" aria-hidden="true"><Smartphone size={30} /></span>
      <h2>Putar HP ke posisi tegak</h2>
      <p>Galeri, daftar, pengaturan, dan menu lainnya hanya bisa dibuka dalam posisi tegak. Mode mendatar hanya untuk memotret.</p>
      <button className="btn primary" onClick={onCamera}>Buka Kamera</button>
      <span className="landlock-hint">Foto &amp; video yang sudah diambil aman — tidak ada yang hilang.</span>
    </div>
  );
}

/** R63: banner gerbang perangkat — mode terbatas (galeri kabur, tulis dimatikan).
 *  Menampilkan dua langkah yang belum selesai + hitung mundur sesi tamu.
 *  Teks TIDAK menyebut aturan panjang nama (aturan dirahasiakan). */
function GateBanner({ g, onCheck }: { g: GateSnap; onCheck: () => void }) {
  const [left, setLeft] = useState(() => Math.max(0, g.deadline - Date.now()));
  useEffect(() => {
    const iv = setInterval(() => setLeft(Math.max(0, g.deadline - Date.now())), 500);
    return () => clearInterval(iv);
  }, [g.deadline]);
  const mm = Math.floor(left / 60000);
  const ss = Math.floor((left % 60000) / 1000);
  const h = gateHints(g);
  return (
    <div className="gban" role="status" aria-live="polite">
      <b className="gban-t">Mode terbatas — perangkat belum selesai diatur</b>
      <ul>
        <li className={g.nameOk ? 'ok' : ''}><i aria-hidden="true">{g.nameOk ? '✓' : '•'}</i>{h.name}</li>
        <li className={g.pwaOk ? 'ok' : ''}><i aria-hidden="true">{g.pwaOk ? '✓' : '•'}</i>{h.install}</li>
      </ul>
      <div className="gban-foot">
        <span className="gban-time">Sesi tamu berakhir {left > 0 ? `dalam ${mm}:${String(ss).padStart(2, '0')}` : 'sekarang'}</span>
        <button className="btn" onClick={onCheck}>Periksa ulang</button>
      </div>
    </div>
  );
}
