// R103: NAV PILL 5 TOMBOL (permintaan pengguna 2026-12-01): Galeri · Project
// (dulu "Daftar") · KAMERA (tengah, menonjol ke atas) · Pengaturan · WorkSpace.
// Menu "Lainnya" DIHAPUS — isinya pindah: Pengaturan & WorkSpace jadi tombol
// sendiri; "Periksa pembaruan" + "Buka Halaman Admin" pindah ke layar
// Pengaturan. Nav kini PILL MENGAMBANG (app.css .bnav).
// R104 (permintaan pengguna 2026-12-01): .bnav-space DIHAPUS — dulu ia jadi
// "layer kotak hitam" permanen di bawah pil. Kini konten layar mengalir sampai
// tepi bawah layar (foto TERLIHAT di balik pil transparan); jarak agar konten
// terakhir tak tertutup pil diberikan lewat padding-bottom pada kontainer gulir
// tiap layar (app.css @media HP) — area gelap itu baru TERLIHAT saat gulir
// paling bawah (mentok), persis seperti yang diminta.
// Default aplikasi = Galeri (bukan Kamera) — diatur di App.tsx.
// R105 (permintaan staf 2026-12-02): pil bisa DISEMBUNYIKAN lewat toko kecil
// lib/navhide.ts — selama kartu Detail foto/video/audio terbuka, pil (dan
// banner PWA) tidak dirender supaya tidak menutupi baris aksi kartu; begitu
// kartu ditutup, pil muncul kembali otomatis.
// Tombol WorkSpace membuka sheet pindah-workspace cepat (pola R100[2] WsQuick:
// PIN ditanya, login senyap via event 'sl-ws-switch' — PIN tidak pernah
// disimpan).
// R112: tombol EDITOR — aplikasi editor video OpenReel (ala CapCut) di /editor/:
// editor penuh dengan linimasa multi-jalur, teks, efek, musik, ekspor MP4 —
// semua diproses di perangkat (WebCodecs/WebGPU), media tidak pernah diunggah.
// Dist editor dibangun CI (.github/workflows/editor-build.yml) dan dilayani
// sebagai halaman penuh; tombol kembali Android mengembalikan ke galeri.
import { useState, useSyncExternalStore } from 'react';
import { Building2, Camera, Clapperboard, FolderKanban, Images, Settings, Smartphone, X } from 'lucide-react';
import type { Account } from '../lib/types';
import { listSavedWs, type SavedWs } from '../lib/workspaces';
import { useAppName } from '../lib/branding';
import { dismissPwa, getPwaState, installApp, isPwaDismissed, subscribePwa } from '../lib/pwa';
import { getNavHidden, subscribeNavHidden } from '../lib/navhide'; // R105
import { openVideoEditor, openreelSupported } from '../lib/editorlink'; // R112
import { toast } from '../lib/toast'; // R112
import { WsQuick } from './WsQuick';

type NScreen = 'camera' | 'gallery' | 'lists' | 'settings';

export function BottomNav({ active, go, account }: {
  active: string; go: (s: NScreen) => void; account: Account;
}) {
  const pwa = useSyncExternalStore(subscribePwa, getPwaState);
  const navHidden = useSyncExternalStore(subscribeNavHidden, getNavHidden); // R105: kartu Detail terbuka?
  const [wsOpen, setWsOpen] = useState(false);
  const [bannerOff, setBannerOff] = useState(() => isPwaDismissed());
  const appName = useAppName();
  const showBanner = !bannerOff && !wsOpen && !pwa.standalone && pwa.canInstall;
  const lain = listSavedWs().filter((w) => w.code !== account.code);
  return (
    <>
      {showBanner && !navHidden && (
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
      {/* R104: penahan ruang .bnav-space DIHAPUS — konten mengalir ke tepi bawah
          layar (foto terlihat di balik pil); jarak mentok-bawah via padding
          kontainer gulir tiap layar (app.css). R105: pil TIDAK DIRENDER saat
          kartu Detail terbuka (navHidden) — tidak menutupi aksi dasar kartu. */}
      {!navHidden && (
        <nav className="bnav" aria-label="Navigasi utama">
        <button className={'bnav-item' + (active === 'gallery' ? ' sel' : '')} onClick={() => go('gallery')}
          aria-current={active === 'gallery' ? 'page' : undefined}>
          <span className="bnav-ic"><Images size={21} /></span>
          <span>Galeri</span>
        </button>
        <button className={'bnav-item' + (active === 'lists' ? ' sel' : '')} onClick={() => go('lists')}
          aria-current={active === 'lists' ? 'page' : undefined}>
          <span className="bnav-ic"><FolderKanban size={21} /></span>
          <span>Project</span>
        </button>
        <button className={'bnav-item cam' + (active === 'camera' ? ' sel' : '')} onClick={() => go('camera')}
          aria-current={active === 'camera' ? 'page' : undefined} aria-label="Kamera — ambil foto & rekam video">
          <span className="bnav-ic"><Camera size={24} /></span>
          <span>Kamera</span>
        </button>
        {/* R112: EDITOR VIDEO — OpenReel (/editor/). Bukan layar SPA: navigasi
            halaman penuh; kembali lewat tombol balik Android. */}
        <button className={'bnav-item' + (openreelSupported() ? '' : ' dim')} onClick={() => {
          if (!openVideoEditor()) toast('Perangkat ini belum mendukung Editor video (butuh WebCodecs — Chrome/Edge 94+, Safari 16.4+, Firefox 130+). Gunakan HP/PC lain untuk mengedit.', 'err', 6000);
        }} aria-label="Editor video — linimasa ala CapCut, semua diproses di perangkat ini" title="Editor video (ala CapCut)">
          <span className="bnav-ic"><Clapperboard size={21} /></span>
          <span>Editor</span>
        </button>
        <button className={'bnav-item' + (active === 'settings' ? ' sel' : '')} onClick={() => go('settings')}
          aria-current={active === 'settings' ? 'page' : undefined}>
          <span className="bnav-ic"><Settings size={21} /></span>
          <span>Pengaturan</span>
        </button>
        <button className={'bnav-item' + (wsOpen ? ' sel' : '')} onClick={() => setWsOpen(true)} aria-haspopup="dialog"
          aria-expanded={wsOpen} title={'Workspace: ' + account.name}>
          <span className="bnav-ic"><Building2 size={21} /></span>
          <span>WorkSpace</span>
        </button>
        </nav>
      )}
      {wsOpen && <WsSheet account={account} lain={lain} onClose={() => setWsOpen(false)} onSettings={() => { setWsOpen(false); go('settings'); }} />}
    </>
  );
}

/** R103: sheet pindah workspace — pintasan cepat dari pil navigasi.
 *  Daftar + PIN dari WsQuick (R100[2]); tombol "Kelola" membuka Pengaturan → Akun. */
function WsSheet({ account, lain, onClose, onSettings }: {
  account: Account; lain: SavedWs[]; onClose: () => void; onSettings: () => void;
}) {
  return (
    <div className="modal" onClick={onClose}>
      <div className="sheet" onClick={(e) => e.stopPropagation()}>
        <b>Pindah workspace</b>
        <div className="kv"><span>Sekarang</span><b>{account.name}</b></div>
        <div className="kv"><span>Kode</span><b>{account.code.slice(0, 4)}-{account.code.slice(4)}</b></div>
        <p className="fs-section">Workspace lain di perangkat ini</p>
        {lain.length > 0 ? (
          <WsQuick current={account.code} />
        ) : (
          <p className="hint">Belum ada workspace lain yang pernah dipakai di perangkat ini. Tambahkan lewat Pengaturan → Akun → Workspace lain.</p>
        )}
        <p className="hint">PIN workspace tujuan ditanya saat pindah dan tidak pernah disimpan. Foto workspace lama tetap aman di perangkat dan terunggah lagi setelah kembali.</p>
        <button className="btn block" style={{ marginTop: 8 }} onClick={onSettings}><Settings size={16} />Kelola daftar workspace</button>
        <button className="btn primary block" style={{ marginTop: 8 }} onClick={onClose}>Tutup</button>
      </div>
    </div>
  );
}
