// R48: sidebar laptop dikelompokkan ulang sesuai navigasi HP — item kerja
// harian (Kamera/Galeri/Daftar) di atas, PENGATURAN turun ke kelompok
// "Lainnya" di bawah dekat info akun (konsisten: satu bahasa di HP & laptop).
// UI1: pintasan "Admin" muncul di kelompok Lainnya bila saklar dinyalakan
// (Pengaturan → Tampilan) — khusus perangkat admin, staf tidak melihatnya.
// R65: item Galeri diberi lencana gembok saat perangkat sentuh mendatar —
// tablet landscape lebar memakai sidebar ini (bukan navigasi bawah).
import { Camera, Cctv, Images, ListTree, Lock, Settings, ShieldCheck } from 'lucide-react';
import type { Account } from '../lib/types';
import { loadDevice } from '../lib/settings';
import { useAppName } from '../lib/branding';
import { useGalleryLock } from '../lib/orient'; // R65: lencana gembok Galeri saat mendatar

type Screen = 'camera' | 'gallery' | 'lists' | 'settings' | 'kendali';
const WORK: Array<[Screen, string, typeof Camera]> = [
  ['camera', 'Kamera', Camera],
  ['gallery', 'Galeri', Images],
  ['lists', 'Daftar', ListTree],
  ['kendali', 'Ruang Kendali', Cctv], // R55: live view + jepret remote dari laptop
];

/** Navigasi sisi kiri — hanya tampil di layar lebar (PC/laptop). HP memakai navigasi seperti sediakala. */
export function Sidebar({ active, go, account, adminShortcut }: { active: string; go: (s: Screen) => void; account: Account; adminShortcut?: boolean }) {
  const dev = loadDevice();
  const appName = useAppName();
  const glock = useGalleryLock(); // R65
  return (
    <aside className="sidebar">
      <span className="brand" title={appName}><i /><span className="brand-t">{appName.toUpperCase()}</span></span>
      <nav>
        {WORK.map(([k, label, Icon]) => (
          <button key={k} className={`snav ${active === k ? 'sel' : ''}`} onClick={() => go(k)} title={label}>
            <span className="snav-ic"><Icon size={20} />{k === 'gallery' && glock && (
              <span className="snav-lock" aria-label="Galeri terkunci: butuh posisi tegak"><Lock size={10} aria-hidden="true" /></span>
            )}</span>
            <span className="snav-l">{label}</span>
          </button>
        ))}
      </nav>
      <div style={{ marginTop: 'auto', display: 'flex', flexDirection: 'column', gap: 4 }}>
        <div className="fs-section" style={{ margin: '0 12px 2px' }}>Lainnya</div>
        <button className={`snav ${active === 'settings' ? 'sel' : ''}`} onClick={() => go('settings')} title="Pengaturan">
          <Settings size={20} /><span className="snav-l">Pengaturan</span>
        </button>
        {adminShortcut && (
          <button className="snav snav-admin" onClick={() => window.open('/admin', '_blank', 'noopener')} title="Halaman admin lembaga (tab baru)">
            <ShieldCheck size={20} /><span className="snav-l">Admin</span>
          </button>
        )}
        <div className="sfoot">
          <b className="sfname">{account.name}</b>
          <span className="hint sfcode">{account.code.slice(0, 4)}-{account.code.slice(4)}</span>
          {dev.label && <span className="hint">{dev.label}</span>}
        </div>
      </div>
    </aside>
  );
}
