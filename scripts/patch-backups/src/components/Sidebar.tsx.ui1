// R48: sidebar laptop dikelompokkan ulang sesuai navigasi HP — item kerja
// harian (Kamera/Galeri/Daftar) di atas, PENGATURAN turun ke kelompok
// "Lainnya" di bawah dekat info akun (konsisten: satu bahasa di HP & laptop).
import { Camera, Images, ListTree, Settings } from 'lucide-react';
import type { Account } from '../lib/types';
import { loadDevice } from '../lib/settings';
import { useAppName } from '../lib/branding';

type Screen = 'camera' | 'gallery' | 'lists' | 'settings';
const WORK: Array<[Screen, string, typeof Camera]> = [
  ['camera', 'Kamera', Camera],
  ['gallery', 'Galeri', Images],
  ['lists', 'Daftar', ListTree],
];

/** Navigasi sisi kiri — hanya tampil di layar lebar (PC/laptop). HP memakai navigasi seperti sediakala. */
export function Sidebar({ active, go, account }: { active: string; go: (s: Screen) => void; account: Account }) {
  const dev = loadDevice();
  const appName = useAppName();
  return (
    <aside className="sidebar">
      <span className="brand" title={appName}><i /><span className="brand-t">{appName.toUpperCase()}</span></span>
      <nav>
        {WORK.map(([k, label, Icon]) => (
          <button key={k} className={`snav ${active === k ? 'sel' : ''}`} onClick={() => go(k)} title={label}>
            <Icon size={20} /><span className="snav-l">{label}</span>
          </button>
        ))}
      </nav>
      <div style={{ marginTop: 'auto', display: 'flex', flexDirection: 'column', gap: 4 }}>
        <div className="fs-section" style={{ margin: '0 12px 2px' }}>Lainnya</div>
        <button className={`snav ${active === 'settings' ? 'sel' : ''}`} onClick={() => go('settings')} title="Pengaturan">
          <Settings size={20} /><span className="snav-l">Pengaturan</span>
        </button>
        <div className="sfoot">
          <b className="sfname">{account.name}</b>
          <span className="hint sfcode">{account.code.slice(0, 4)}-{account.code.slice(4)}</span>
          {dev.label && <span className="hint">{dev.label}</span>}
        </div>
      </div>
    </aside>
  );
}
