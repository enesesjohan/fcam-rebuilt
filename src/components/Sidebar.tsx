// R48: sidebar laptop dikelompokkan ulang sesuai navigasi HP — item kerja
// harian (Kamera/Galeri/Daftar) di atas, PENGATURAN turun ke kelompok
// "Lainnya" di bawah dekat info akun (konsisten: satu bahasa di HP & laptop).
// UI1: pintasan "Admin" muncul di kelompok Lainnya bila saklar dinyalakan
// (Pengaturan → Tampilan) — khusus perangkat admin, staf tidak melihatnya.
// R115: tombol EDITOR VIDEO — openreel (/editor/) dioptimalkan untuk layar
// lebar, jadi entri editor hidup DI SINI (nav PC; pil navigasi bawah HP
// tersembunyi >= 960px dan tidak lagi memuat tombol editor). Klik = dialog
// penjelasan jujur (semua proses di perangkat ini, video tidak diunggah,
// editor berbasis server masih dikembangkan) lalu TAB BARU — aplikasi ini
// tetap terbuka. Gerbang editorPcOk(): tetikus + lebar >= 1024px + UA PC.
import { useEffect, useState } from 'react';
import { Camera, Cctv, Clapperboard, Images, ListTree, Settings, ShieldCheck } from 'lucide-react';
import type { Account } from '../lib/types';
import { loadDevice } from '../lib/settings';
import { useAppName } from '../lib/branding';
import { askOpenVideoEditor, editorPcOk } from '../lib/editorlink'; // R115

type Screen = 'camera' | 'gallery' | 'lists' | 'settings' | 'kendali';
const WORK: Array<[Screen, string, typeof Camera]> = [
  ['camera', 'Kamera', Camera],
  ['gallery', 'Galeri', Images],
  ['lists', 'Project', ListTree], // R103: "Daftar" berganti nama "Project" (sama dgn pil navigasi HP)
  ['kendali', 'Ruang Kendali', Cctv], // R55: live view + jepret remote dari laptop
];

/** Navigasi sisi kiri — hanya tampil di layar lebar (PC/laptop). HP memakai navigasi seperti sediakala. */
export function Sidebar({ active, go, account, adminShortcut }: { active: string; go: (s: Screen) => void; account: Account; adminShortcut?: boolean }) {
  const dev = loadDevice();
  const appName = useAppName();
  // R115: entri editor hidup-mati mengikuti ukuran jendela (batas 1024px).
  const [edPc, setEdPc] = useState(editorPcOk);
  useEffect(() => {
    const on = () => setEdPc(editorPcOk());
    window.addEventListener('resize', on);
    return () => window.removeEventListener('resize', on);
  }, []);
  return (
    <aside className="sidebar">
      <span className="brand" title={appName}><i /><span className="brand-t">{appName.toUpperCase()}</span></span>
      <nav>
        {WORK.map(([k, label, Icon]) => (
          <button key={k} className={`snav ${active === k ? 'sel' : ''}`} onClick={() => go(k)} title={label}>
            <Icon size={20} /><span className="snav-l">{label}</span>
          </button>
        ))}
        {/* R115: EDITOR VIDEO (PC/laptop) — dialog penjelasan lalu tab baru /editor/. */}
        {edPc && (
          <button className="snav" onClick={() => void askOpenVideoEditor()}
            title="Editor video (ala CapCut) — linimasa multi-jalur, teks, efek, musik, ekspor MP4; diproses di PC ini (tab baru)">
            <Clapperboard size={20} /><span className="snav-l">Editor</span>
          </button>
        )}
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
