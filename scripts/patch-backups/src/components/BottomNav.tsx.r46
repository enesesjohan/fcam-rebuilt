// R29: navigasi bawah 5 tombol untuk HP/tablet (PC tetap memakai Sidebar).
// Tombol: Kamera · Galeri · Daftar · Pengaturan · Lainnya (sheet tambahan).
import { useState, useSyncExternalStore } from 'react';
import { Camera, Download, Images, Info, ListTree, LogOut, Menu, Settings, Smartphone, X } from 'lucide-react';
import type { Account } from '../lib/types';
import { loadDevice } from '../lib/settings';
import { useAppName } from '../lib/branding';
import { SystemInfoModal } from './SystemInfoModal';
import { appConfirm } from './Dialog';
import { dismissPwa, getPwaState, installApp, isPwaDismissed, subscribePwa } from '../lib/pwa';

type NScreen = 'camera' | 'gallery' | 'lists' | 'settings';
const ITEMS: Array<[NScreen, string, typeof Camera]> = [
  ['camera', 'Kamera', Camera],
  ['gallery', 'Galeri', Images],
  ['lists', 'Daftar', ListTree],
  ['settings', 'Pengaturan', Settings],
];

export function BottomNav({ active, go, account, logout }: {
  active: string; go: (s: NScreen) => void; account: Account; logout: () => void;
}) {
  const pwa = useSyncExternalStore(subscribePwa, getPwaState);
  const [more, setMore] = useState(false);
  const [bannerOff, setBannerOff] = useState(() => isPwaDismissed());
  const appName = useAppName();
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
            <span className="bnav-ic"><Icon size={21} /></span>
            <span>{label}</span>
          </button>
        ))}
        <button className={'bnav-item' + (more ? ' sel' : '')} onClick={() => setMore(true)} aria-haspopup="dialog">
          <span className="bnav-ic"><Menu size={21} /></span>
          <span>Lainnya</span>
        </button>
      </nav>
      {more && <MoreSheet account={account} appName={appName} onClose={() => setMore(false)} logout={logout} />}
    </>
  );
}

function MoreSheet({ account, appName, onClose, logout }: {
  account: Account; appName: string; onClose: () => void; logout: () => void;
}) {
  const pwa = useSyncExternalStore(subscribePwa, getPwaState);
  const [sys, setSys] = useState(false);
  const dev = loadDevice();
  return (
    <>
      <div className="modal" onClick={onClose}>
        <div className="sheet" onClick={(e) => e.stopPropagation()}>
          <b>{appName} — lainnya</b>
          <div className="kv"><span>Workspace</span><b>{account.name}</b></div>
          <div className="kv"><span>Kode</span><b>{account.code.slice(0, 4)}-{account.code.slice(4)}</b></div>
          {!pwa.standalone && pwa.canInstall && (
            <button className="btn block" style={{ marginTop: 10 }} onClick={() => { void installApp(); }}>
              <Download size={16} />Pasang sebagai aplikasi
            </button>
          )}
          {!pwa.standalone && pwa.ios && (
            <p className="hint">Pasang sebagai aplikasi: buka lewat Safari → tombol Bagikan → "Tambah ke Layar Utama".</p>
          )}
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
