// R48: navigasi bawah 4 tombol untuk HP/tablet (PC tetap memakai Sidebar).
// Tombol: Kamera · Galeri · Daftar · Lainnya — PENGATURAN pindah ke urutan
// pertama di sheet "Lainnya" (menu setelah diatur sekali; permintaan staf
// titik-3: nav dirapikan, tombol harian lebih lebar & label lebih jelas).
// R65: tombol Galeri diberi lencana gembok kecil saat perangkat sentuh
// sedang mendatar — tetap bisa diketuk, galeri lalu menampilkan kartu
// "putar ke tegak" (kunci orientasi, lihat src/lib/orient.ts).
import { useEffect, useState, useSyncExternalStore } from 'react';
import { Camera, Download, Images, Info, ListTree, Lock, LogOut, Menu, RefreshCw, Settings, ShieldCheck, Smartphone, X } from 'lucide-react';
import type { Account } from '../lib/types';
import { APP_VERSION, loadDevice } from '../lib/settings';
import { useAppName } from '../lib/branding';
import { useGalleryLock } from '../lib/orient'; // R65: lencana gembok Galeri saat mendatar
import { checkUpdate, type UpdateResult } from '../lib/update'; // R46: cek pembaruan
import { toast } from '../lib/toast'; // R46
import { SystemInfoModal } from './SystemInfoModal';
import { appConfirm } from './Dialog';
import { dismissPwa, getPwaState, installApp, isPwaDismissed, subscribePwa } from '../lib/pwa';

type NScreen = 'camera' | 'gallery' | 'lists' | 'settings';
const ITEMS: Array<[NScreen, string, typeof Camera]> = [
  ['camera', 'Kamera', Camera],
  ['gallery', 'Galeri', Images],
  ['lists', 'Daftar', ListTree],
];

export function BottomNav({ active, go, account, logout, adminShortcut }: {
  active: string; go: (s: NScreen) => void; account: Account; logout: () => void; adminShortcut?: boolean;
}) {
  const pwa = useSyncExternalStore(subscribePwa, getPwaState);
  const [more, setMore] = useState(false);
  const [bannerOff, setBannerOff] = useState(() => isPwaDismissed());
  const appName = useAppName();
  const glock = useGalleryLock(); // R65
  const showBanner = !bannerOff && !more && !pwa.standalone && pwa.canInstall;
  return (
    <>
      {showBanner && (
        <div className="pwabanner" role="status">
          <Smartphone size={20} aria-hidden="true" />
          <span style={{ flex: 1, minWidth: 0 }}>
            <b>Pasang {appName} di layar utama</b>
            <span className="hint">Layar penuh, dibuka cepat, tetap bisa offline.</span>
          </span>
          <button className="btn primary" onClick={() => { void installApp(); }}>Pasang</button>
          <button className="icon-btn" aria-label="Tutup saran pasang" onClick={() => { dismissPwa(); setBannerOff(true); }}><X size={16} /></button>
        </div>
      )}
      <nav className="bnav" aria-label="Navigasi utama">
        {ITEMS.map(([k, label, Icon]) => (
          <button key={k} className={'bnav-item' + (active === k ? ' sel' : '')} onClick={() => go(k)}
            aria-current={active === k ? 'page' : undefined}>
            <span className="bnav-ic"><Icon size={22} />{k === 'gallery' && glock && (
              <span className="bnav-lock" aria-label="Galeri terkunci: butuh posisi tegak" title="Galeri butuh posisi tegak (portrait)"><Lock size={10} aria-hidden="true" /></span>
            )}</span>
            <span>{label}</span>
          </button>
        ))}
        <button className={'bnav-item' + (more ? ' sel' : '')} onClick={() => setMore(true)} aria-haspopup="dialog">
          <span className="bnav-ic"><Menu size={22} /></span>
          <span>Lainnya</span>
        </button>
      </nav>
      {more && <MoreSheet go={go} account={account} appName={appName} onClose={() => setMore(false)} logout={logout} adminShortcut={adminShortcut} />}
    </>
  );
}

function MoreSheet({ go, account, appName, onClose, logout, adminShortcut }: {
  go: (s: NScreen) => void; account: Account; appName: string; onClose: () => void; logout: () => void; adminShortcut?: boolean;
}) {
  const pwa = useSyncExternalStore(subscribePwa, getPwaState);
  const [sys, setSys] = useState(false);
  const dev = loadDevice();
  // R46: cek pembaruan — cek senyap saat sheet dibuka (sorot bila ada), tombol utk cek ulang + muat ulang.
  const [upd, setUpd] = useState<UpdateResult | null>(null);
  const [updBusy, setUpdBusy] = useState(false);
  useEffect(() => {
    let live = true;
    void checkUpdate().then((r) => { if (live && r.status === 'update') setUpd(r); }).catch(() => { /* senyap */ });
    return () => { live = false; };
  }, []);
  const doCheck = async () => {
    if (updBusy) return;
    setUpdBusy(true);
    try {
      const r = await checkUpdate();
      setUpd(r.status === 'update' ? r : null);
      if (r.status === 'update') {
        if (await appConfirm(r.detail, { title: 'Pembaruan siap', okLabel: 'Muat ulang' })) location.reload();
      } else {
        toast(r.detail, r.status === 'latest' ? 'ok' : r.status === 'dev' ? 'info' : 'err', 4500);
      }
    } catch (e: any) {
      toast(e?.message ?? 'Gagal memeriksa pembaruan.', 'err', 4500);
    } finally { setUpdBusy(false); }
  };
  return (
    <>
      <div className="modal" onClick={onClose}>
        <div className="sheet" onClick={(e) => e.stopPropagation()}>
          <b>{appName} — lainnya</b>
          <div className="kv"><span>Workspace</span><b>{account.name}</b></div>
          <div className="kv"><span>Kode</span><b>{account.code.slice(0, 4)}-{account.code.slice(4)}</b></div>
          {/* R48: Pengaturan kini dibuka dari sini (nav bawah 4 tombol) */}
          <button className="btn primary block" style={{ marginTop: 10 }} onClick={() => { onClose(); go('settings'); }}>
            <Settings size={16} />Pengaturan
          </button>
          {/* UI1: pintasan halaman admin — hanya di perangkat yang menyalakan saklarnya */}
          {adminShortcut && (
            <button className="btn block" style={{ marginTop: 8 }} onClick={() => { window.open('/admin', '_blank', 'noopener'); }}>
              <ShieldCheck size={16} />Halaman Admin
            </button>
          )}
          {!pwa.standalone && pwa.canInstall && (
            <button className="btn block" style={{ marginTop: 8 }} onClick={() => { void installApp(); }}>
              <Download size={16} />Pasang sebagai aplikasi
            </button>
          )}
          {!pwa.standalone && pwa.ios && (
            <p className="hint">Pasang sebagai aplikasi: buka lewat Safari → tombol Bagikan → "Tambah ke Layar Utama".</p>
          )}
          <button className={upd ? 'btn primary block' : 'btn block'} style={{ marginTop: 8 }} disabled={updBusy} onClick={() => { void doCheck(); }}>
            <RefreshCw size={16} />{updBusy ? 'Memeriksa…' : upd ? 'Pembaruan tersedia' : 'Periksa pembaruan'}
          </button>
          <p className="hint" style={{ marginTop: 6 }}>Versi aplikasi {APP_VERSION}{upd ? ' — pembaruan siap dipasang.' : ''}</p>
          <button className="btn block" style={{ marginTop: 8 }} onClick={() => setSys(true)}><Info size={16} />Informasi sistem</button>
          <button className="btn danger block" style={{ marginTop: 8 }} onClick={() => {
            void (async () => {
              if (await appConfirm('Keluar? Foto yang belum terunggah tetap tersimpan di perangkat dan akan terlihat lagi setelah Anda masuk ke workspace yang sama.', { title: 'Keluar', okLabel: 'Keluar' })) { onClose(); logout(); }
            })();
          }}><LogOut size={16} />Keluar</button>
          {dev.label && <p className="hint" style={{ marginTop: 10 }}>Perangkat ini: {dev.label}</p>}
          <button className="btn primary block" style={{ marginTop: 10 }} onClick={onClose}>Tutup</button>
        </div>
      </div>
      {sys && <SystemInfoModal onClose={() => setSys(false)} />}
    </>
  );
}
