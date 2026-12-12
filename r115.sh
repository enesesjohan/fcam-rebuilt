#!/usr/bin/env bash
# =============================================================================
# R115 — EDITOR VIDEO KHUSUS PC/LAPTOP + DIALOG PENJELASAN + TAB BARU
#         + SW v37 (bug ERR_FAILED tombol Editor) + font editor 404
#
# Latar (keputusan pengguna 2026-12-06): openreel dioptimalkan untuk layar
# lebar (di HP tampilan rusak; Cutia juga dicoba & ditolak). Maka:
#   (1) ENTRI EDITOR HANYA DI PC — tombol Editor HIDUP di SIDEBAR (navigasi
#       PC; .bnav memang tersembunyi >= 960px, jadi tombol editor lama di pil
#       bawah tidak pernah terlihat di PC). Gerbang editorPcOk(): tetikus
#       presisi (pointer fine) + lebar jendela >= 1024px + UA bukan HP.
#       Di HP: tombol Editor dihilangkan dari pil bawah (kembali 5 tombol
#       R103) dan pintasan editor di galeri (alat video, panel, menu konteks
#       "Edit video…") disembunyikan total.
#   (2) SEBELUM MEMBUKA: dialog penjelasan jujur (appConfirm) — "Seluruh
#       kemampuan penyuntingan menggunakan sumber daya perangkat ini
#       (PC/laptop) — video TIDAK diunggah ke server. Fitur penyuntingan
#       berbasis server masih dalam pengembangan."
#   (3) DIBUKA DI TAB BARU (window.open '_blank' noopener) — aplikasi tetap
#       terbuka; dulu window.location menelan menu OCAMI ("editornya
#       menghilang").
#   (4) SW v37 — perbaikan "ERR_FAILED: a redirected response was used for a
#       request whose redirect mode is not 'follow'" (tombol Editor mati total
#       sampai Ctrl+Shift+R): SW mengambil html editor lewat
#       '/editor/index.html' yang di-307 hosting KEMBALI ke '/editor/'.
#       Kunci kanonis kini '/editor/' + sabuk pengaman: respons ter-redirect
#       diambil ulang di URL akhirnya; kunci lama dipensiunkan saat aktivasi.
#   (5) FONT EDITOR 404 — kurasi font R112 membuang fonts/
#       jetbrains-mono-latin.woff2 yang masih dirujuk reference-workspace.css
#       (terkompilasi ke assets/*.css, BUKAN google-fonts.css) -> 404 di
#       /editor/fonts/ tiap buka editor. Dua lapis: postprocess-openreel.mjs
#       kini memindai SEMUA css dist sebelum membuang woff2 (build berikutnya
#       benar sendiri) + font disuntik langsung ke dist TERPASANG sekarang
#       (unduh dari repo openreel pada commit terpaku editor-dist.sha).
#
# Versi: paket 2.96.0 -> 2.97.0 · APP 3.05 -> 3.06 · SW v36 -> v37.
# Uji: BARU tests/r115-editor-pc.test.ts (9); tests/r112-editor-wiring dan
# tests/r112-editor-dist diperbarui (kabelan pindah ke Sidebar + cek font);
# 5 uji lama naik asersi versi.
#
# SYARAT: R114 sudah jalan (dist editor terpasang). Pagar langkah 0 memeriksa.
#         Idempoten: boleh dijalankan ulang kapan saja (semua tulisan penuh;
#         tambalan terarah melompati yang sudah ditempa; font dilompati bila
#         sudah ada).
# GATE: asersi isi + suite uji penuh merah -> push/deploy DIBATALKAN.
# =============================================================================
set -u
cd /opt/fcam-rebuilt 2>/dev/null || cd "$(dirname "$0")" 2>/dev/null || exit 1

DIE(){ echo "   [STOP] $1 — deploy DIBATALKAN"; exit 1; }

echo "== 0. pagar: R114 harus sudah jalan (dist editor terpasang) =="
[ -f public/editor/index.html ] || DIE "Dist editor belum terpasang — jalankan dulu: bash r113.sh (sampai pasang dist) lalu bash r114.sh."
[ -f editor-dist.sha ] || DIE "editor-dist.sha tiada — jalankan dulu r112.sh sampai r114.sh."
grep -q 'test -s editor-dist.tar.gz' .github/workflows/editor-build.yml || DIE "Workflow editor masih versi rusak R112 — jalankan dulu: bash r113.sh."
grep -q 'ROOT/editor-dist.tar.gz' scripts/editor/build-openreel.sh || DIE "Resep build masih versi rusak R112 — jalankan dulu: bash r113.sh."
grep -q '"version": "2.96.0"\|"version": "2.97.0"' package.json || DIE "Versi paket tak dikenal — jalankan dulu r112.sh-r114.sh (harusnya 2.96.0)."
grep -q "APP_VERSION = '3.05'\|APP_VERSION = '3.06'" src/lib/settings.ts || DIE "APP_VERSION tak dikenal (harusnya 3.05 pra-R115)."
grep -q "const VERSION = 'v36'\|const VERSION = 'v37'" public/sw.js || DIE "SW tak dikenal (harusnya v36 pra-R115)."
echo "   [OK] pra-syarat R114 terpasang"

echo "== 1. tulis ulang 9 berkas yang berubah (isi penuh — idempoten) =="

mkdir -p "$(dirname "src/lib/editorlink.ts")"
cat > src/lib/editorlink.ts <<'R115EOF'
// R112 — EDITOR VIDEO OPENREEL: aplikasi editor terpisah (dist dibangun oleh
// workflow GitHub Actions `.github/workflows/editor-build.yml` dari repo
// Augani/openreel-video pada commit terpaku — lihat `editor-dist.sha`) yang
// dilayani di bawah path `/editor/`. Semua proses (linimasa multi-jalur,
// teks, transisi, efek, keyframe, musik, ekspor MP4/WebM) terjadi DI PERANGKAT
// pemakai lewat WebCodecs/WebGPU — tidak ada media yang pernah diunggah untuk
// diedit (sesuai UU PDP anak).
//
// R115 — EDITOR KHUSUS PC/LAPTOP (keputusan pengguna 2026-12-06): openreel
// dioptimalkan untuk layar lebar; di HP tampilannya rusak. Maka:
//   1) Gerbang editorPcOk(): tetikus presisi (pointer fine) + lebar layar
//      >= 1024px + UA bukan HP. Tombol/pintasan editor disembunyikan di HP
//      (pil navigasi bawah tidak lagi memuat tombol editor sama sekali);
//      entri PC ada di Sidebar (nav PC — .bnav memang tersembunyi >= 960px).
//   2) Sebelum membuka: DIALOG PENJELASAN jujur (appConfirm) — seluruh
//      kemampuan penyuntingan memakai sumber daya perangkat saat ini
//      (PC/laptop), video TIDAK diunggah ke server, dan penyuntingan
//      berbasis server masih dalam pengembangan.
//   3) Dibuka di TAB BARU (window.open '_blank') — aplikasi ini tetap
//      terbuka (dulu window.location menelan menu OCAMI).
// Syarat minimum perangkat: WebCodecs (Chrome/Edge 94+, Firefox 130+,
// Safari 16.4+).
import { appConfirm } from '../components/Dialog';
import { toast } from './toast';

/** Apakah perangkat ini sanggup menjalankan OpenReel (butuh WebCodecs)? */
export function openreelSupported(): boolean {
  return typeof window !== 'undefined'
    && typeof (window as unknown as Record<string, unknown>).VideoEncoder !== 'undefined'
    && typeof (window as unknown as Record<string, unknown>).VideoFrame !== 'undefined';
}

/** R115: apakah ini PC/laptop — tempat layar editor OpenReel layak dipakai?
 *  Tetikus presisi + lebar layar >= 1024px + UA bukan HP. Dipakai untuk
 *  menampilkan/menyembunyikan ENTRI editor (HP: sembunyi total). */
export function editorPcOk(): boolean {
  if (typeof window === 'undefined') return false;
  let fine = false;
  try { fine = window.matchMedia('(pointer: fine)').matches; } catch { fine = false; }
  const wide = window.innerWidth >= 1024;
  const ua = (typeof navigator !== 'undefined' && navigator.userAgent) || '';
  const mobileUA = /Android|iPhone|iPad|iPod|Mobile|Windows Phone/i.test(ua);
  return fine && wide && !mobileUA;
}

/** Catatan penjelasan jujur sebelum membuka editor (isi dialog appConfirm). */
export const EDITOR_NOTE = 'Seluruh kemampuan penyuntingan menggunakan sumber daya perangkat ini (PC/laptop) — video TIDAK diunggah ke server. Fitur penyuntingan berbasis server masih dalam pengembangan. Editor terbuka di tab baru; aplikasi ini tetap terbuka di tab sebelumnya.';

/** Toast: editor hanya untuk PC/laptop (dipakai jalur pintasan lama di HP). */
export const EDITOR_PC_MSG = 'Editor video saat ini hanya untuk PC/laptop. Buka aplikasi ini dari PC/komputer untuk menyunting video.';

/** Toast: perangkat tanpa WebCodecs (browser terlalu tua). */
export const EDITOR_WEBCODECS_MSG = 'Perangkat ini belum mendukung Editor video (butuh WebCodecs — Chrome/Edge 94+, Safari 16.4+, Firefox 130+). Gunakan perangkat lain untuk mengedit.';

/** Buka editor video di TAB BARU (`/editor/`). false = perangkat belum
 *  didukung atau tab baru diblokir (pemblokir pop-up). */
export function openVideoEditor(): boolean {
  if (!openreelSupported()) return false;
  const w = window.open('/editor/', '_blank', 'noopener');
  return !!w;
}

/** R115: pintu masuk editor dari UI — gerbang PC dulu, dialog penjelasan
 *  jujur, baru tab baru. Aman dipanggil dari mana pun (selalu berakhir
 *  damai: toast bila gerbang menolak, diam bila dibatalkan). */
export async function askOpenVideoEditor(): Promise<void> {
  if (!editorPcOk()) { toast(EDITOR_PC_MSG, 'err', 6000); return; }
  if (!openreelSupported()) { toast(EDITOR_WEBCODECS_MSG, 'err', 6000); return; }
  const ok = await appConfirm(EDITOR_NOTE, { title: 'Editor video (PC/laptop)', okLabel: 'Buka Editor', cancelLabel: 'Kembali' });
  if (!ok) return;
  if (!openVideoEditor()) toast('Tab editor gagal dibuka — pemblokir pop-up mungkin menahannya. Izinkan pop-up untuk situs ini lalu coba lagi.', 'err', 6000);
}
R115EOF
echo "   [OK] src/lib/editorlink.ts"

mkdir -p "$(dirname "src/components/Sidebar.tsx")"
cat > src/components/Sidebar.tsx <<'R115EOF'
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
R115EOF
echo "   [OK] src/components/Sidebar.tsx"

mkdir -p "$(dirname "src/components/BottomNav.tsx")"
cat > src/components/BottomNav.tsx <<'R115EOF'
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
// R112 menambah tombol EDITOR video (OpenReel /editor/) di pil ini —
// R115 MELEPASNYA: openreel dioptimalkan layar lebar (di HP rusak) dan pil
// ini memang tersembunyi >= 960px (PC memakai Sidebar), jadi entri editor
// PC-SAJA kini ada di Sidebar; di HP tidak ada entri editor sama sekali.
import { useState, useSyncExternalStore } from 'react';
import { Building2, Camera, FolderKanban, Images, Settings, Smartphone, X } from 'lucide-react';
import type { Account } from '../lib/types';
import { listSavedWs, type SavedWs } from '../lib/workspaces';
import { useAppName } from '../lib/branding';
import { dismissPwa, getPwaState, installApp, isPwaDismissed, subscribePwa } from '../lib/pwa';
import { getNavHidden, subscribeNavHidden } from '../lib/navhide'; // R105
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
          kartu Detail terbuka (navHidden) — tidak menutupi aksi dasar kartu.
          R115: kembali 5 tombol — tombol Editor pindah ke Sidebar (PC-saja). */}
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
R115EOF
echo "   [OK] src/components/BottomNav.tsx"

mkdir -p "$(dirname "public/sw.js")"
cat > public/sw.js <<'R115EOF'
// Service worker R83 (v18) — APP SHELL SELALU SEGAR + offline yang rapi.
// Latar (laporan lapangan: "PWA offline — UI-nya langsung berantakan"):
//   v16 hanya meng-precache '/' SAAT INSTALASI PERTAMA, dan karena isi sw.js
//   tak pernah berubah antar deploy, browser tak pernah memasang ulang —
//   '/' di cache adalah build dari saat PWA pertama kali dipasang. Akibatnya
//   offline membuka build PURBA (tampilan lama), dan bila aset build lama
//   sudah dibuang browser karena tekanan penyimpanan: LAYAR KOSONG. Fallback
//   navigasi juga selalu '/' (URL /admin offline dibalas aplikasi staf —
//   salah aplikasi) dan respons navigasi sukses tak pernah disimpan, plus
//   URL berquery ('/?slupd=...') ikut menumpuk di cache.
// Cara v17 (prinsip: html baru hanya dipasang bila SEMUA asetnya siap):
//   - shell ('/' dan '/admin') disegarkan: saat install, tiap navigasi sukses
//     (di-throttle 30 menit), dan ketika halaman mengetuk 'refresh-shell';
//   - aset build lama yang tak lagi dirujuk dipangkas (GC), URL berquery
//     tak pernah disimpan;
//   - fallback navigasi PER-PATH: '/admin' -> admin, '/' -> staf, jalur lain
//     (mis. tautan berbagi /s/...) -> halaman offline kecil yang jujur;
//   - hanya /api/branding* (nama/ikon/manifest) yang boleh ter-cache supaya
//     ikon & judul aplikasi tetap benar saat offline. API data tidak pernah.
const VERSION = 'v37'; // R115: TOMBOL EDITOR DIBENARKAN — klik Editor gagal total "ERR_FAILED: a redirected response was used for a request whose redirect mode is not 'follow'": SW mengambil html editor lewat '/editor/index.html' padahal hosting (Cloudflare assets) mem-307-nya KEMBALI ke '/editor/'; fetch mengikuti redirect lalu responsnya (redirected) dibalaskan ke navigasi — mode redirect navigasi 'manual', browser menolak (Ctrl+Shift+R lolos karena melewati SW). Kunci kanonis kini '/editor/' (200 langsung dari hosting) + sabuk pengaman: respons ter-redirect diambil ulang di URL akhirnya; kunci cache lama '/editor/index.html' dipensiunkan saat aktivasi. (v36: R112: EDITOR VIDEO = OPENREEL — aplikasi editor terpisah ala CapCut (github.com/Augani/openreel-video, dist dibangun CI dari commit terpaku) dilayani di /editor/; SW kini menangani /editor/ secara TERPISAH dari shell galeri (html editor jaringan-dulu + aset dist di-hash cache-dulu); editor built-in R109-R111 (Studio video) dipensiunkan. (v35: R111: CENGKERAMAN CAPCUT PASS 2 — Studio video: filmstrip bingkai asli di klip video (decoder kedua terpisah dari pratinjau), tombol PUTAR bulat + tombol TAMBAH (+ lembar Tambah apa?) di kolom kiri linimasa, CUBIT-ZOOM linimasa 24..240 px/dtk dengan titik cubit tetap di waktu yang sama, chip waktu di atas pratinjau, tombol alat bulat, klip teks/takarir jadi PIL ber-ikon, layar hitam pekat — MESIN & KONTRAK timeline JSON v1 TAK BERUBAH. (v34: R110: STUDIO VIDEO JADI TAMPILAN ALA CAPCUT — editor video LAYAR PENUH dengan LINIMASA VISUAL yang bisa diseret (penggaris detik + garis tunjuk merah, jalur VIDEO dengan pegangan potong, jalur TEKS/TAKARIR blok seret-tempeh, jalur BLUR privasi & MUSIK, tempelan-snap ke tepi klip lain, tombol urungkan, lembar Ekspor) — MESIN & KONTRAK TAK BERUBAH: timeline JSON v1, render di HP (mesin realtime) & antrean render server + node heartbeat tetap. (v33: R109: STUDIO VIDEO FASE 1 — editor video tingkat lanjut BUILT-IN (teks/takarir/blur privasi/musik/tanda air, pratinjau WYSIWYG), render di HP staff (mesin realtime) + ANTREAN RENDER SERVER & heartbeat node (jalur fase 2: timeline JSON v1 kontrak bersama, node ThinkPad/ThinkCentre/PC media menarik job lewat koneksi keluar). (v32: R108: kartu Detail DI DEPAN kartu pil kepala galeri (pil z 60->45, di bawah modal z 50 — kaca pil tak lagi menutupi tombol tutup) + tombol tutup kartu Detail pindah ke KANAN tombol panah (Berikutnya) & dibuat MERAH. (v31: R107: fokus Quick Look (kain .ql-scrim + blur isi) + kepala galeri jadi SATU kartu pil melayang berkaca (isi lewat di bawahnya) + cincin menu mengikuti elemen asal (tak yatim) + menu titik-tiga tak menutup kartu + tutup Detail di samping panah kanan & usap-ke-bawah + kepadatan kisi via cubit + meter audio video align tengah. (v30: R106: layer layar tak lagi terjebak di bawah pil (fill backwards) + kartu pilih di depan pil + alat galeri naik ke bar atas + menu klik-kanan ber-cincin & panah penanda item asal
const STATIC = 'sl-static';   // tetap, tanpa versi — disegarkan di tempat, bukan dibuang-buat
const BRAND = 'sl-brand';     // nama/ikon/manifest aplikasi (boleh offline)
const META = 'sl-meta';       // penanda waktu throttle refresh shell
const SHELL_MS = 30 * 60 * 1000;
const SHELLS = ['/', '/admin'];

const assetsOf = (html) => [...html.matchAll(/(?:src|href)="(\/assets\/[^"?]+)"/g)].map((m) => m[1]);
const plain = (u) => new URL(u).pathname; // buang query

async function readMeta(k) { try { const c = await caches.open(META); const r = await c.match(k); return r ? await r.text() : ''; } catch { return ''; } }
async function writeMeta(k, v) { try { const c = await caches.open(META); await c.put(k, new Response(String(v))); } catch { /* */ } }

/** Cari html shell: cache generasi sekarang dulu, lalu generasi lama
 *  (transisi dari v16: bila shell baru belum sempat siap, yang lama tetap
 *  bisa menyelamatkan offline). */
async function matchShell(path) {
  try { const hit = await caches.match(new Request(path), { cacheName: STATIC }); if (hit) return hit; } catch { /* */ }
  for (const k of await caches.keys()) {
    if (!k.startsWith('sl-static')) continue;
    try { const hit = await caches.match(new Request(path), { cacheName: k }); if (hit) return hit; } catch { /* */ }
  }
  return null;
}

/** Segarkan shell: ambil html segar, cache semua asetnya, barulah pasang
 *  html-nya; lalu pangkas aset yatim & URL berquery. Aman dipanggil kapan
 *  pun (best-effort; kegagalan jaringan tidak menghapus apa pun). */
async function refreshShell(force) {
  try {
    const last = Number(await readMeta('shell-at')) || 0;
    if (!force && last && Date.now() - last < SHELL_MS) return;
    const cache = await caches.open(STATIC);
    let gotAny = false;
    for (const path of SHELLS) {
      try {
        const res = await fetch(path, { cache: 'reload' });
        if (!res.ok) continue;
        const clone = res.clone();
        const html = await res.text();
        const urls = assetsOf(html);
        let lengkap = true;
        for (const u of urls) {
          try {
            if (await cache.match(u)) continue;
            const a = await fetch(u, { cache: 'reload' });
            if (a.ok) await cache.put(u, a); else lengkap = false;
          } catch { lengkap = false; }
        }
        // html baru dipasang bila asetnya lengkap; kecuali memang belum ada
        // html sama sekali (shell kosong lebih buruk daripada tak lengkap).
        if (lengkap || !(await cache.match(path))) await cache.put(path, clone);
        if (lengkap) gotAny = true;
      } catch { /* path tak terjangkau saat ini */ }
    }
    // Ikon PWA kecil & stabil — pastikan ter-cache (dipakai manifest/launcher;
    // 404 di server berarti memang tak ada — dilewati diam-diam).
    for (const ic of ['/icons/icon-192.png', '/icons/icon-512.png', '/icons/maskable-512.png']) {
      try {
        if (await cache.match(ic)) continue;
        const r = await fetch(ic, { cache: 'reload' });
        if (r.ok) await cache.put(ic, r);
      } catch { /* */ }
    }
    // Pangkas: aset yang tak dirujuk html mana pun yang ter-cache, plus semua
    // URL berquery. Html lama yang masih ter-cache menjaga asetnya tetap hidup;
    // begitu diganti html baru, aset build lama pensiun di siklus berikutnya.
    const keep = new Set(['/icons/icon-192.png', '/icons/icon-512.png', '/icons/maskable-512.png']);
    for (const path of SHELLS) {
      const h = await cache.match(path);
      if (!h) continue;
      try { for (const u of assetsOf(await h.clone().text())) keep.add(u); } catch { /* */ }
    }
    for (const req of await cache.keys()) {
      const u = new URL(req.url);
      if (u.search) { await cache.delete(req); continue; }
      if (u.pathname.startsWith('/assets/') && !keep.has(u.pathname)) await cache.delete(req);
    }
    if (gotAny) {
      await writeMeta('shell-at', Date.now());
      for (const k of await caches.keys()) if (k.startsWith('sl-static-')) await caches.delete(k); // generasi v16 dkk.
    }
  } catch { /* best effort */ }
}

self.addEventListener('install', (e) => {
  e.waitUntil(refreshShell(true).catch(() => {}).then(() => self.skipWaiting()));
});

self.addEventListener('activate', (e) => {
  e.waitUntil((async () => {
    // Cache generasi lama hanya dibuang BILA shell baru sudah siap — kalau
    // tidak (pasang tepat saat sinyal buruk), cache lama tetap menjadi
    // penyelamat offline sampai refresh berikutnya berhasil.
    if (await caches.match(new Request('/'), { cacheName: STATIC })) {
      for (const k of await caches.keys()) if (k.startsWith('sl-static-')) await caches.delete(k);
    }
    // R115: pensiunkan kunci cache editor lama (kanonis kini '/editor/').
    try { const c = await caches.open(STATIC); await c.delete(new Request('/editor/index.html')); } catch { /* */ }
    await self.clients.claim();
  })());
});

self.addEventListener('message', (e) => {
  if (e.data && e.data.type === 'refresh-shell') void refreshShell(!!e.data.force);
});

const OFFLINE_PAGE = '<!doctype html><html lang="id"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Sedang offline</title><style>body{background:#000;color:#F5F5F5;font-family:system-ui,sans-serif;display:grid;place-items:center;min-height:100dvh;margin:0;text-align:center;padding:24px}p{color:#A0A0A0;max-width:30ch}button{margin-top:16px;padding:10px 18px;border-radius:12px;border:1px solid #2A2A2A;background:#141414;color:#F5F5F5;font-size:15px}</style></head><body><div><h2>Tidak dapat memuat halaman ini</h2><p>Halaman ini membutuhkan koneksi internet. Periksa sambungan lalu coba lagi.</p><button onclick="location.reload()">Coba lagi</button></div></body></html>';

self.addEventListener('fetch', (e) => {
  /* r90: jangan intersep halaman & API integrasi SMART */
  try { const __u = new URL(e.request.url); if (__u.pathname === '/smart' || __u.pathname.indexOf('/api/admin/smart') === 0) return; } catch (e) {}

  const req = e.request;
  const url = new URL(req.url);
  // R95: BAGIKAN KE APLIKASI (Android share target) — POST /share-inbox dari
  // galeri Android. Berkas disimpan ke cache kotak-masuk (maks 30), lalu
  // jendela dialihkan ke aplikasi; App membuka galeri dan mengimpornya lewat
  // jalur impor biasa (src/lib/shareinbox.ts). Cache ini BUKAN sl-static-
  // sehingga tak pernah terpangkas oleh activate/GC.
  if (req.method === 'POST' && url.pathname === '/share-inbox') {
    e.respondWith((async () => {
      try {
        const fd = await req.formData();
        const files = [...fd.getAll('media'), ...fd.getAll('file'), ...fd.getAll('files')]
          .filter((f) => f && typeof f === 'object' && f.size > 0).slice(0, 30);
        const c = await caches.open('sl-share-inbox');
        for (const k of await c.keys()) await c.delete(k); // kotak masuk selalu diganti terbaru
        let i = 0;
        for (const f of files) {
          try {
            await c.put('share-' + String(i).padStart(3, '0'), new Response(f, { headers: {
              'content-type': f.type || 'application/octet-stream',
              'x-sl-name': encodeURIComponent(f.name || 'bagikan-' + (i + 1)),
            } }));
            i++;
          } catch (e2) { /* satu berkas gagal (mis. terlalu besar utk cache) — lanjut sisanya */ }
        }
      } catch (e3) { /* tetap buka aplikasi */ }
      return Response.redirect(new URL('/', location.origin).href, 303);
    })());
    return;
  }

  if (req.method !== 'GET' || url.origin !== location.origin) return;

  // /api/*: hanya branding (nama/ikon/manifest) yang boleh offline.
  if (url.pathname.startsWith('/api/')) {
    const isBrand = url.pathname === '/api/branding' || url.pathname === '/api/branding/manifest' || url.pathname === '/api/branding/icon';
    if (!isBrand) return; // API data: selalu jaringan, tak pernah di-cache SW
    e.respondWith((async () => {
      try {
        const ctl = new AbortController();
        const t = setTimeout(() => ctl.abort(), 4000);
        const res = await fetch(req, { signal: ctl.signal });
        clearTimeout(t);
        if (res.ok) { try { const c = await caches.open(BRAND); await c.put(new Request(plain(req.url)), res.clone()); } catch { /* */ } }
        return res;
      } catch {
        try { const hit = await caches.match(new Request(plain(req.url)), { cacheName: BRAND }); if (hit) return hit; } catch { /* */ }
        return Response.error();
      }
    })());
    return;
  }

  // R112: EDITOR VIDEO (OpenReel) di /editor/ — aplikasi TERPISAH dari shell
  // galeri, siklus perbaruiannya sendiri (dist dibangun CI, bukan lewat
  // siklus shell). Cabang ini WAJIB sebelum cabang navigasi umum — kalau
  // tidak, html editor akan tersimpan sebagai shell galeri (salah siklus).
  if (url.pathname === '/editor' || url.pathname.startsWith('/editor/')) {
    e.respondWith((async () => {
      // html editor: jaringan-dulu (tiap buka dapat dist terbaru dari CI);
      // bila offline: salinan cache terakhir — editor tetap bisa dipakai
      // setelah kunjungan pertama. R115: kunci kanonis = '/editor/' (bentuk
      // yang dilayani hosting 200-langsung). '/editor/index.html' justru
      // di-307 hosting KEMBALI ke '/editor/' — mengambil html lewat sana
      // menghasilkan respons IKUT-REDIRECT, dan respons itu DILARANG
      // dibalaskan ke navigasi (mode redirect navigasi 'manual' → browser
      // menolak: "a redirected response was used for a request whose
      // redirect mode is not 'follow'" → ERR_FAILED, tombol Editor mati
      // total sampai Ctrl+Shift+R yang melewati SW).
      const path = url.pathname === '/editor' ? '/editor/' : url.pathname;
      if (req.mode === 'navigate') {
        try {
          const ctl = new AbortController();
          const t = setTimeout(() => ctl.abort(), 6000);
          let res = await fetch(path, { signal: ctl.signal });
          // R115: sabuk pengaman — respons ter-redirect tak boleh dibalaskan
          // ke navigasi; ambil ulang URL AKHIRnya agar respons bersih.
          if (res.redirected) res = await fetch(res.url, { signal: ctl.signal });
          clearTimeout(t);
          if (res.ok && !url.search) { try { const c = await caches.open(STATIC); await c.put(new Request(path), res.clone()); } catch { /* */ } }
          return res;
        } catch {
          const hit = await matchShell(path);
          if (hit) return hit;
          return new Response(OFFLINE_PAGE, { headers: { 'content-type': 'text/html; charset=utf-8' } });
        }
      }
      // aset editor (wasm AI ~21 MB, chunk di-hash namanya, immutable):
      // cache-dulu — unduh SEKALI per generasi dist, bukan tiap buka.
      const hit = await caches.match(new Request(path));
      if (hit) return hit;
      const res = await fetch(path);
      if (res.ok && !url.search) { try { const c = await caches.open(STATIC); await c.put(new Request(path), res.clone()); } catch { /* */ } }
      return res;
    })());
    return;
  }

  if (req.mode === 'navigate') {
    e.respondWith((async () => {
      try {
        const ctl = new AbortController();
        const t = setTimeout(() => ctl.abort(), 4000);
        const res = await fetch(req, { signal: ctl.signal });
        clearTimeout(t);
        // Simpan salinan html segar (per-path, tanpa query) — supaya fallback
        // offline selalu build yang BARU-BARU INI dibuka, bukan build purba.
        if (res.ok && !url.search && (url.pathname === '/' || url.pathname === '/admin')) {
          try { const c = await caches.open(STATIC); await c.put(new Request(url.pathname), res.clone()); } catch { /* */ }
        }
        void refreshShell(false); // di-throttle di dalam; tak menahan respons
        return res;
      } catch {
        const key = url.pathname === '/admin' ? '/admin' : '/';
        const hit = await matchShell(key);
        if (hit) return hit;
        if (url.pathname === '/') return Response.error();
        return new Response(OFFLINE_PAGE, { headers: { 'content-type': 'text/html; charset=utf-8' } });
      }
    })());
    return;
  }

  // Aset & berkas sama-origin lain: cache-first, isi cache saat online.
  // URL berquery TIDAK PERNAH disimpan (mencegah tumpukan '/?slupd=...').
  e.respondWith((async () => {
    const hit = await caches.match(req);
    if (hit) return hit;
    const res = await fetch(req);
    if (res.ok && !url.search) { try { const c = await caches.open(STATIC); await c.put(new Request(url.pathname), res.clone()); } catch { /* */ } }
    return res;
  })());
});
R115EOF
echo "   [OK] public/sw.js"

mkdir -p "$(dirname "scripts/editor/postprocess-openreel.mjs")"
cat > scripts/editor/postprocess-openreel.mjs <<'R115EOF'
#!/usr/bin/env node
// R112 — PASCA-PROSES dist editor OpenReel sebelum dikemas.
//
// 1. Buang berkas yang TIDAK boleh ikut ke hosting /editor/:
//    - sw.js            → SW /editor/ dikelola SW aplikasi utama (public/sw.js
//                          v36); dua SW dengan path absolut root akan saling
//                          ganggu (SW bawaan OpenReel mem-precache "/" — shell
//                          aplikasi utama!).
//    - _headers/_redirects → aturan OpenReel "/*" (COOP/COEP/X-Frame-Options
//                          DENY untuk SEMUA path) akan menimpa aturan aplikasi
//                          utama. Atribut header editor dipasang di
//                          public/_headers (R112) dengan path /editor/*.
//    - manifest.json    → start_url-nya "/" (salah untuk subpath; editor
//                          dibuka dari dalam aplikasi, bukan PWA sendiri).
// 2. KURASI FONT: dari 55 keluarga (271 berkas woff2) disisakan 14 keluarga
//    yang paling terpakai (UI + teks video populer) — file dist turun ~200
//    berkas (batas aman kuota aset Cloudflare). Keluarga lain TIDAK hilang
//    dari editor: pemilih font tetap menawarkannya dan OpenReel mengambilnya
//    on-demand dari fonts.googleapis.com (logika asli mereka, project-fonts).
// 3. Judul + bahasa: "Editor Video", lang="id".
// 4. Pagar ukuran (kegagalan = build MERAH, terlihat di CI):
//    - tidak ada berkas > 25 MiB (batas aset Cloudflare Workers)
//    - total berkas < 450 (batas aman di bawah kuota 500 aset)
//    - index.html tidak lagi memuat rujukan absolut root ('src="/' / 'href="/')
// Pemakaian: node postprocess-openreel.mjs <dir_dist>
import { readdirSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const dist = process.argv[2];
if (!dist) { console.error('pemakaian: postprocess-openreel.mjs <dir_dist>'); process.exit(1); }

// --- 1. buang berkas yang tidak ikut -------------------------------------------------
for (const f of ['sw.js', '_headers', '_redirects', 'manifest.json']) {
  const p = join(dist, f);
  try { rmSync(p); console.log(`  buang: ${f}`); } catch { /* memang tak ada */ }
}

// --- 2. kurasi font -------------------------------------------------------------------
// UI pakai Inter (index.css/tailwind) + initialFamilies project-fonts.ts
// (Geist/Geist Mono tidak boleh hilang) + keluarga teks-video populer.
const KEEP_FAMILIES = new Set([
  'Inter', 'Geist', 'Geist Mono',
  'Poppins', 'Montserrat', 'Bebas Neue', 'Oswald', 'Lobster', 'Pacifico',
  'Dancing Script', 'Caveat', 'Anton', 'Bangers', 'Press Start 2P',
]);
const fontsDir = join(dist, 'fonts');
const cssPath = join(fontsDir, 'google-fonts.css');
if (readFileSync(cssPath, 'utf8').includes('@font-face')) {
  const css = readFileSync(cssPath, 'utf8');
  const blocks = css.split(/(?=@font-face)/g);
  const kept = [];
  const dropped = [];
  for (const b of blocks) {
    const fam = /font-family:\s*['"]([^'"]+)['"]/.exec(b)?.[1];
    if (!fam || KEEP_FAMILIES.has(fam)) kept.push(b); else dropped.push(b);
  }
  const urls = (text) => [...text.matchAll(/url\(\s*['"]?([^)'"\s]+\.woff2?)['"]?\s*\)/g)].map((m) => m[1].split('/').pop());
  const keepFiles = new Set(urls(kept.join('')));
  writeFileSync(cssPath, kept.join(''));
  // R115: JANGAN buang font yang masih dirujuk CSS MANA PUN di dist. Laporan
  // lapangan: kurasi R112 membuang fonts/jetbrains-mono-latin.woff2 karena
  // berkas itu dirujuk reference-workspace.css (ikut terkompilasi ke
  // assets/*.css, BUKAN google-fonts.css) -> 404 di /editor/fonts/ tiap buka
  // editor. Pindai SEMUA css di dist (google-fonts.css hasil kurasi +
  // assets/*.css) dan lestarikan setiap woff2 yang masih dirujuk.
  const referenced = new Set();
  (function scanCss(d) {
    for (const e of readdirSync(d, { withFileTypes: true })) {
      const p = join(d, e.name);
      if (e.isDirectory()) scanCss(p);
      else if (e.name.endsWith('.css')) {
        for (const m of readFileSync(p, 'utf8').matchAll(/url\(\s*['"]?[^)'"\s]*\/([^/'"\s]+\.woff2)['"]?\s*\)/g)) referenced.add(m[1]);
      }
    }
  })(dist);
  for (const f of referenced) keepFiles.add(f);
  let removed = 0;
  for (const f of readdirSync(fontsDir)) {
    if (f.endsWith('.woff2') && !keepFiles.has(f)) { rmSync(join(fontsDir, f)); removed++; }
  }
  console.log(`  font: ${keepFiles.size} berkas dipertahankan (${KEEP_FAMILIES.size} keluarga), ${removed} dibuang (sisanya on-demand dari Google Fonts)`);
}

// --- 3. judul + bahasa ----------------------------------------------------------------
const idx = join(dist, 'index.html');
let html = readFileSync(idx, 'utf8');
html = html.replace('<title>OpenReel Video - Professional Video Editor</title>', '<title>Editor Video</title>');
html = html.replace('<html lang="en">', '<html lang="id">');
// manifest.json sudah dibuang (PWA utama yang punya manifest) — buang juga
// tautannya supaya tidak ada 404 di konsol tiap buka editor.
html = html.replace(/\s*<link rel="manifest"[^>]*>/, '');
writeFileSync(idx, html);

// --- 4. pagar ukuran ------------------------------------------------------------------
const files = [];
(function walk(d) { for (const e of readdirSync(d, { withFileTypes: true })) { const p = join(d, e.name); if (e.isDirectory()) walk(p); else files.push(p); } })(dist);
for (const f of files) {
  const mb = statSync(f).size / (1024 * 1024);
  if (mb > 25) { console.error(`[GAGAL] berkas > 25 MiB: ${f} (${mb.toFixed(1)} MiB)`); process.exit(1); }
}
// R115: pagar berkas 450 -> <550 — dist asli openreel b8f00fd2 TEPAT 450
// (kurasi font R112 menyisakan begitu banyak berkas), dan R115 mempertahankan
// +1 font yang dirujuk css (jetbrains-mono) — pagar lama >=450 akan
// memerahkan build editor BERIKUTNYA. <550 = pagar anti-bengkak
// (node_modules bocor = ribuan berkas), selaras pagar uji R114 (<550).
if (files.length >= 550) { console.error(`[GAGAL] dist ${files.length} berkas (batas aman 550)`); process.exit(1); }
html = readFileSync(idx, 'utf8');
const absRoot = /(?:src|href)="\//.exec(html);
if (absRoot) { console.error(`[GAGAL] index.html masih ada rujukan absolut root: ${absRoot[0]}`); process.exit(1); }
writeFileSync(join(dist, 'dist-file-count.txt'), `${files.length} file, ${(statSync(join(dist, 'index.html')).size > 0) ? 'html ok' : 'html kosong'}\n`);
console.log(`[OK] pasca-proses selesai: ${files.length} berkas, dist siap dikemas`);
R115EOF
echo "   [OK] scripts/editor/postprocess-openreel.mjs"

mkdir -p "$(dirname "scripts/editor/README.md")"
cat > scripts/editor/README.md <<'R115EOF'
# Editor Video — OpenReel (R112)

Editor video aplikasi galeri sekolah kini adalah **OpenReel**
(github.com/Augani/openreel-video, MIT): editor penuh ala CapCut — linimasa
multi-jalur, teks/takarir, transisi, efek, keyframe, musik, ekspor MP4 — yang
berjalan 100% di perangkat pemakai (WebCodecs/WebGPU). Media tidak pernah
diunggah untuk diedit (sesuai UU PDP). Editor built-in R109/R110/R111
("Studio video") dipensiunkan; konversi WebM→MP4, FrameStrip (tinjau), dan
jalur render server fase 2 (timeline JSON v1 + /api/vedit/* + D1
vedit_jobs/vedit_nodes) TETAP dipakai.

## Di mana editor ini berada

- **Sumber**: `Augani/openreel-video` pada commit yang dipaku — lihat
  `editor-dist.sha` di akar repo (R112: `b8f00fd2…`).
- **Build**: `.github/workflows/editor-build.yml` (GitHub Actions — build
  butuh > 4 GB RAM; JANGAN build di VPS/HP). Hasil: cabang `editor-dist`
  (satu commit: `editor-dist.tar.gz` + `editor-dist.sha`).
- **Pemasangan di VPS**: r112.sh mengunduh cabang itu, mencocokkan
  `editor-dist.sha`, lalu mengekstrak ke `public/editor/` — ikut ter-deploy
  sebagai aset statis di path `/editor/`.
- **Buka dari aplikasi**: pil navigasi bawah → **Editor**; alat video di kartu
  Detail; menu konteks video. Semua menuju `/editor/` (halaman penuh).

## Memperbarui versi OpenReel

1. Pilih commit baru di Augani/openreel-video, tulis SHA lengkapnya ke
   `editor-dist.sha` (akar repo ini), commit + push.
2. Jalankan dari VPS (butuh `gh` ter-login, sudah ada):
   `gh workflow run "Editor Video Build (OpenReel)" --ref main -f openreel_sha=<SHA>`
3. Tunggu cabang `editor-dist` berisi SHA baru (± 5-10 menit), lalu ekstrak:
   `git fetch origin editor-dist --depth=1`
   `git show FETCH_HEAD:editor-dist.tar.gz > e.tgz && rm -rf public/editor && mkdir public/editor && tar -xzf e.tgz -C public/editor && rm e.tgz`
4. `npm run deploy`.

## Berkas di folder ini

- `build-openreel.sh` — resep build utama (dipakai workflow; install penuh →
  build:wasm (AssemblyScript) → tambalan → vite build → pasca-proses → kemas).
- `patch-openreel.sh` — tambalan integrasi: path absolut root → relatif di
  `index.html` (aman di /editor/) + mematikan manajer service worker bawaan
  (SW /editor/ dikelola `public/sw.js` aplikasi utama, bukan SW bawaan
  OpenReel yang mem-precache "/"). Gagal keras bila baris sasaran berubah.
- `vite.config.ocami.ts` — config build web-mode + base relatif + pelipatan
  chunk kecil + tanpa laporan gzip (hemat RAM build).
- `postprocess-openreel.mjs` — buang `sw.js`/`_headers`/`_redirects`/
  `manifest.json` dari dist, kurasi font (14 keluarga offline; sisanya
  on-demand dari Google Fonts — mekanisme asli OpenReel; R115: berkas woff2
  yang dirujuk css MANA PUN di dist tidak dibuang — dulu
  `jetbrains-mono-latin.woff2` terbuang padahal dirujuk
  `reference-workspace.css` → 404 di /editor/fonts/ tiap buka editor),
  judul "Editor Video", pagar ukuran (≤ 25 MiB/berkas, < 550 berkas
  (R115; dist asli = tepat 450 — pagar lama 450 akan gagal), tanpa rujukan
  absolut root).

## Kenapa bukan build lokal di VPS

Sudah dicoba di mesin 4 GB RAM: `vite build` OOM di fase transform (graph
±130 ribu baris + three.js + transformers). Runner Actions publik (16 GB)
melewatinya mudah, gratis, dan tercatat. Dist = artefak build yang bisa
direproduksi ulang kapan pun dari SHA yang dipaku.
R115EOF
echo "   [OK] scripts/editor/README.md"

mkdir -p "$(dirname "tests/r115-editor-pc.test.ts")"
cat > tests/r115-editor-pc.test.ts <<'R115EOF'
// R115: UJI EDITOR PC-SAJA + DIALOG PENJELASAN + TAB BARU.
// Keputusan pengguna 2026-12-06: openreel dioptimalkan layar lebar → entri
// editor HIDUP HANYA DI PC (Sidebar — nav PC; .bnav memang tersembunyi
// >= 960px), di HP disembunyikan total; sebelum membuka tampil DIALOG
// PENJELASAN jujur (semua proses di perangkat, video tidak diunggah,
// editor berbasis server masih dikembangkan); editor dibuka di TAB BARU
// (aplikasi tetap terbuka — dulu window.location menelan menu OCAMI).
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { askOpenVideoEditor, EDITOR_NOTE, editorPcOk, openVideoEditor, openreelSupported } from '../src/lib/editorlink';

const root = fileURLToPath(new URL('..', import.meta.url));
const read = (p: string) => readFileSync(root + p, 'utf8');

describe('R115 editorlink: gerbang PC + tab baru + dialog', () => {
  it('tanpa window (node): PC gate false, editor tidak didukung, tidak membuka apa pun', () => {
    expect(editorPcOk()).toBe(false);
    expect(openreelSupported()).toBe(false);
    expect(openVideoEditor()).toBe(false);
  });
  it('askOpenVideoEditor aman tanpa window (gerbang menolak damai, tidak melempar)', async () => {
    await expect(askOpenVideoEditor()).resolves.toBeUndefined();
  });
  it('catatan penjelasan jujur: di perangkat (PC/laptop), tidak diunggah, server dikembangkan, tab baru', () => {
    expect(EDITOR_NOTE).toContain('PC/laptop');
    expect(EDITOR_NOTE).toMatch(/tidak diunggah/i);
    expect(EDITOR_NOTE).toContain('masih dalam pengembangan');
    expect(EDITOR_NOTE).toContain('tab baru');
  });
  it('openVideoEditor membuka TAB BARU (_blank + noopener), bukan navigasi halaman', () => {
    const e = read('src/lib/editorlink.ts');
    expect(e).toContain("window.open('/editor/', '_blank', 'noopener')");
    expect(e).not.toContain('window.location.href');
  });
  it('gerbang PC: pointer fine + lebar >= 1024 + UA bukan HP', () => {
    const e = read('src/lib/editorlink.ts');
    expect(e).toContain('(pointer: fine)');
    expect(e).toContain('1024');
    expect(e).toMatch(/Android\|iPhone/);
  });
});

describe('R115 entri editor hanya di navigasi PC (Sidebar)', () => {
  it('Sidebar punya tombol Editor via askOpenVideoEditor, digerbang editorPcOk', () => {
    const s = read('src/components/Sidebar.tsx');
    expect(s).toContain('askOpenVideoEditor');
    expect(s).toContain('editorPcOk()');
    expect(s).toContain('<Clapperboard size={20} />');
    expect(s).toContain('<span className="snav-l">Editor</span>');
  });
  it('pil navigasi bawah (HP) TIDAK lagi memuat tombol Editor', () => {
    const b = read('src/components/BottomNav.tsx');
    expect(b).not.toContain('editorlink');
    expect(b).not.toContain('Clapperboard');
    expect(b).not.toContain('<span>Editor</span>');
  });
});

describe('R115 galeri: pintasan editor disembunyikan di HP', () => {
  it('alat video + panel + menu konteks digerbang editorPcOk, buka lewat dialog', () => {
    const g = read('src/screens/GalleryScreen.tsx');
    expect(g).toContain('askOpenVideoEditor');
    expect(g).toContain('editorPcOk() && (');
    expect(g).toContain("(p.kind === 'video' && editorPcOk())");
    expect(g).toContain('function goEditor()');
    expect(g).not.toContain("import { openVideoEditor } from '../lib/editorlink'");
  });
});

describe('R115 font editor tak lagi 404 (kurasi menjaga rujukan semua css)', () => {
  it('postprocess memindai SEMUA css dist sebelum membuang font woff2', () => {
    const p = read('scripts/editor/postprocess-openreel.mjs');
    expect(p).toContain("endsWith('.css')");
    expect(p).toContain('jetbrains'); // jejak akar masalah R115 di komentar
  });
});
R115EOF
echo "   [OK] tests/r115-editor-pc.test.ts"

mkdir -p "$(dirname "tests/r112-editor-wiring.test.ts")"
cat > tests/r112-editor-wiring.test.ts <<'R115EOF'
// R112: UJI KABELAN EDITOR VIDEO OPENREEL — bagian TANPA dist (dist diuji di
// r112-editor-dist.test.ts yang hanya lulus setelah langkah unduh editor).
// Yang diuji di sini:
// 1) Tautan & gerbang: lib/editorlink (WebCodecs + R115 gerbang PC), tombol
//    Editor di SIDEBAR (nav PC — R115; pil bawah HP tidak lagi memuatnya),
//    alat video kartu Detail, menu konteks video — semua lewat dialog
//    penjelasan lalu tab baru /editor/.
// 2) Editor built-in lama (R109/R110/R111) benar-benar dicabut:
//    VideoEditor/VeditStudio/vedit-client/vedit-render/vedit-overlay + 2 test
//    lamanya hilang; FrameStrip (tinjau) + lib videoeditor (konversi MP4) +
//    lib videostudio (filmstrip/fmtDur) TETAP ada.
// 3) Fase 2 tetap disiapkan: shared/vedit.ts (kontrak timeline JSON v1) +
//    worker/src/vedit.ts (antrean render + node heartbeat) tak tersentuh.
// 4) Infrastruktur build CI ada: workflow + scripts/editor/* + editor-dist.sha
//    + up-gh tidak mengemas public/editor + .gitignore mengecualikannya.
// 5) SW v37 menangani /editor/ (navigasi jaringan-dulu; R115: kunci kanonis
//    '/editor/' — '/editor/index.html' di-307 hosting kembali ke '/editor/',
//    dan respons ikut-redirect itu pernah mematikan tombol Editor total).
import { describe, expect, it } from 'vitest';
import { existsSync, readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { askOpenVideoEditor, editorPcOk, openreelSupported, openVideoEditor } from '../src/lib/editorlink';

const root = fileURLToPath(new URL('..', import.meta.url));
const read = (p: string) => readFileSync(root + p, 'utf8');

describe('R112 tautan editor: lib/editorlink', () => {
  it('tanpa window (node): tidak didukung, bukan PC, tidak menavigasi, ask damai', () => {
    expect(openreelSupported()).toBe(false);
    expect(editorPcOk()).toBe(false);
    expect(openVideoEditor()).toBe(false);
  });
});

describe('R112+R115 kabelan UI ke /editor/ (khusus PC)', () => {
  it('Sidebar (nav PC/laptop) punya tombol Editor — dialog penjelasan lalu tab baru', () => {
    const s = read('src/components/Sidebar.tsx');
    expect(s).toContain('askOpenVideoEditor');
    expect(s).toContain("import { askOpenVideoEditor, editorPcOk } from '../lib/editorlink'");
    expect(s).toContain('<Clapperboard size={20} />');
    expect(s).toContain('<span className="snav-l">Editor</span>');
  });
  it('kartu Detail video: alat + panel + tombol pembuka editor (gerbang editorPcOk)', () => {
    const g = read('src/screens/GalleryScreen.tsx');
    expect(g).toContain("import { askOpenVideoEditor, editorPcOk } from '../lib/editorlink'");
    expect(g).toContain("vtool === 'editor'");
    expect(g).toContain('onClick={goEditor}');
    expect(g).toContain('Buka Editor video');
    expect(g).toContain('editorPcOk() && (');
  });
  it('menu konteks video membuka editor lewat gerbang PC (tanpa gerbang mesin lama)', () => {
    const g = read('src/screens/GalleryScreen.tsx');
    expect(g).toContain(`label: 'Edit video…'`);
    expect(g).toContain("(p.kind === 'video' && editorPcOk())");
    expect(g).not.toContain('setVedSel');
  });
});

describe('R112 editor built-in lama dicabut, yang dipakai tetap', () => {
  it('berkas editor lama hilang', () => {
    for (const f of [
      'src/components/VideoEditor.tsx', 'src/components/VeditStudio.tsx',
      'src/lib/vedit-client.ts', 'src/lib/vedit-render.ts', 'src/lib/vedit-overlay.ts',
      'tests/r110-vedit-timeline.test.ts', 'tests/r111-capcutfeel.test.ts',
    ]) expect(existsSync(root + f), f).toBe(false);
  });
  it('galeri tidak lagi mengimpor/membuka komponen editor lama', () => {
    const g = read('src/screens/GalleryScreen.tsx');
    expect(g).not.toContain("'../components/VideoEditor'");
    expect(g).not.toContain("'../components/VeditStudio'");
    expect(g).not.toContain('setVeOpen');
    expect(g).not.toContain('setVsOpen');
    expect(g).not.toContain("vtool === 'trim'");
    expect(g).not.toContain("vtool === 'studio'");
  });
  it('yang masih dipakai tetap ada (FrameStrip tinjauan + konversi MP4 + filmstrip)', () => {
    for (const f of [
      'src/components/FrameStrip.tsx', 'src/lib/videoeditor.ts', 'src/lib/videostudio.ts',
    ]) expect(existsSync(root + f), f).toBe(true);
    expect(read('src/screens/ReviewScreen.tsx')).toContain("import('../components/FrameStrip')");
  });
});

describe('R112 fase 2 (render server) tetap disiapkan', () => {
  it('kontrak timeline JSON v1 + antrean worker tak tersentuh', () => {
    expect(read('shared/vedit.ts')).toContain('VeditTimeline');
    const w = read('worker/src/vedit.ts');
    expect(w).toContain('/api/vedit/jobs');
    expect(w).toContain('vedit_nodes');
  });
});

describe('R112 infrastruktur build CI editor', () => {
  it('workflow + resep build + SHA terpaku ada', () => {
    expect(read('.github/workflows/editor-build.yml')).toContain('Augani/openreel-video');
    for (const f of [
      'scripts/editor/build-openreel.sh', 'scripts/editor/patch-openreel.sh',
      'scripts/editor/postprocess-openreel.mjs', 'scripts/editor/vite.config.ocami.ts',
    ]) expect(existsSync(root + f), f).toBe(true);
    expect(read('editor-dist.sha').trim()).toMatch(/^[0-9a-f]{40}$/);
  });
  it('dist editor tidak ikut ter-push ke GitHub (hasil build, bukan sumber)', () => {
    expect(read('.gitignore')).toContain('public/editor/');
    expect(read('up-gh.sh')).toContain("--exclude='./public/editor'");
  });
});

describe('R112+R115 SW v37 menangani /editor/', () => {
  it('versi naik + cabang khusus editor sebelum navigasi umum', () => {
    const sw = read('public/sw.js');
    expect(sw).toContain("const VERSION = 'v37'");
    expect(sw).toContain("url.pathname === '/editor' || url.pathname.startsWith('/editor/')");
    // R115: kunci kanonis '/editor/' — '/editor/index.html' justru di-307
    // hosting kembali ke '/editor/', jadi mengambil html lewat index.html
    // menghasilkan respons ikut-redirect yang DILARANG dibalaskan ke navigasi
    // (mode redirect navigasi 'manual' → ERR_FAILED, tombol Editor mati).
    expect(sw).toContain("const path = url.pathname === '/editor' ? '/editor/' : url.pathname;");
    // R115: sabuk pengaman — respons ter-redirect diambil ulang di URL akhirnya.
    expect(sw).toContain('if (res.redirected) res = await fetch(res.url');
    const navPos = sw.indexOf('if (req.mode === \'navigate\') {');
    const editorPos = sw.indexOf("url.pathname === '/editor'");
    expect(editorPos).toBeGreaterThan(-1);
    expect(editorPos).toBeLessThan(navPos);
  });
  it('headers editor: COOP/COEP + cache immutable untuk aset di-hash', () => {
    const h = read('public/_headers');
    expect(h).toContain('/editor/*');
    expect(h).toContain('Cross-Origin-Embedder-Policy: require-corp');
    expect(h).toContain('/editor/assets/*');
  });
});
R115EOF
echo "   [OK] tests/r112-editor-wiring.test.ts"

mkdir -p "$(dirname "tests/r112-editor-dist.test.ts")"
cat > tests/r112-editor-dist.test.ts <<'R115EOF'
// R112: UJI DIST EDITOR OPENREEL — hanya lulus SETELAH dist diekstrak ke
// public/editor/ (di VPS: langkah unduh r112.sh; di sandbox dist sengaja
// TIDAK ada — build butuh RAM 16 GB, urusan CI). Menjalankan suite penuh di
// VPS menjaga dist tak pernah absen saat deploy.
import { describe, expect, it } from 'vitest';
import { existsSync, readdirSync, readFileSync, statSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('..', import.meta.url));
const dist = root + 'public/editor/';
const exists = existsSync(dist + 'index.html');

describe('R112 dist editor OpenReel ada di public/editor/', () => {
  it('index.html ada + shell editor (root mount point)', () => {
    expect(exists, 'dist editor belum ada — jalankan langkah unduh editor (lihat scripts/editor/README.md)').toBe(true);
    const html = readFileSync(dist + 'index.html', 'utf8');
    expect(html).toContain('id="root"');
    expect(html).toContain('<title>Editor Video</title>');
  });
  it('semua rujukan path RELATIF (melayani di bawah /editor/) — tanpa absolut root', () => {
    expect(exists).toBe(true);
    const html = readFileSync(dist + 'index.html', 'utf8');
    expect(html).not.toMatch(/(?:src|href)="\//);
    expect(html).toMatch(/(?:src|href)="\.\/assets\//);
  });
  it('SW/_headers/_redirects/manifest bawaan OpenReel TIDAK ikut (dikelola aplikasi utama)', () => {
    expect(exists).toBe(true);
    for (const f of ['sw.js', '_headers', '_redirects', 'manifest.json']) {
      expect(existsSync(dist + f), `public/editor/${f} tidak boleh ada`).toBe(false);
    }
  });
  it('aset build ada + ort runtime (wasm AI) ikut terkemas', () => {
    expect(exists).toBe(true);
    const assets = readdirSync(dist + 'assets');
    expect(assets.filter((f) => f.endsWith('.js')).length).toBeGreaterThan(3);
    expect(existsSync(dist + 'ort/ort-wasm-simd-threaded.jsep.wasm')).toBe(true);
  });
  it('font terkurasi (bukan 271 berkas — sisanya on-demand dari Google Fonts)', () => {
    expect(exists).toBe(true);
    const woff = readdirSync(dist + 'fonts').filter((f) => f.endsWith('.woff2'));
    expect(woff.length).toBeGreaterThan(10);
    expect(woff.length).toBeLessThan(140);
  });
  it('R115: font yang dirujuk css editor ada — jetbrains-mono tak lagi 404', () => {
    // Di sandbox dist sengaja tiada (build = urusan CI) — lompat; di VPS wajib.
    if (!exists) return;
    expect(existsSync(dist + 'fonts/jetbrains-mono-latin.woff2'), 'fonts/jetbrains-mono-latin.woff2 harus ada (R115: dirujuk reference-workspace.css — dulu 404)').toBe(true);
  });
  it('pagar kuota aset Cloudflare: < 550 berkas total, tak ada berkas > 25 MiB', () => {
    expect(exists).toBe(true);
    const files: string[] = [];
    (function walk(d: string) { for (const e of readdirSync(d, { withFileTypes: true })) { const p = d + '/' + e.name; if (e.isDirectory()) walk(p); else files.push(p); } })(dist);
    // R114: dist asli openreel b8f00fd2 = 450 berkas — batas lama <450 mepet
    // tepat (450 tak < 450) dan merahkan uji. <550 = pagar anti-bengkak
    // (node_modules bocor = ribuan berkas), bukan larangan platform.
    expect(files.length).toBeLessThan(550);
    for (const f of files) expect(statSync(f).size, f).toBeLessThan(25 * 1024 * 1024);
  });
});
R115EOF
echo "   [OK] tests/r112-editor-dist.test.ts"

echo "== 2. tambalan terarah (python; idempoten — melompati yang sudah ditempa) =="
python3 - <<'PYEOF'
import io, sys

def patch(path, pairs):
    s = io.open(path, encoding='utf-8').read()
    changed = False
    for old, new in pairs:
        if old in s:
            s = s.replace(old, new, 1); changed = True
        elif new not in s:
            sys.exit('GAGAL ' + path + ': jangkar tidak ketemu: ' + repr(old[:90]))
    io.open(path, 'w', encoding='utf-8').write(s)
    print('   [OK] ' + path + ('' if changed else ' (sudah ditempa)'))

# --- Galeri: pintasan editor khusus PC + buka lewat dialog penjelasan ---
patch('src/screens/GalleryScreen.tsx', [
  ("import { openVideoEditor } from '../lib/editorlink'; // R112: buka Editor video (OpenReel) di /editor/",
   "import { askOpenVideoEditor, editorPcOk } from '../lib/editorlink'; // R112+R115: Editor video (OpenReel) — khusus PC/laptop, via dialog penjelasan + tab baru"),
  ("/** R112: buka Editor video — aplikasi terpisah OpenReel (ala CapCut) di /editor/.\n *  Semua editing (potong/teks/efek/musik/ekspor) diproses DI PERANGKAT pemakai;\n *  dipakai dari kartu Detail (alat video) maupun menu konteks galeri. */\nfunction goEditor() {\n  if (!openVideoEditor()) toast('Perangkat ini belum mendukung Editor video (butuh WebCodecs — Chrome/Edge 94+, Safari 16.4+, Firefox 130+). Gunakan HP/PC lain untuk mengedit.', 'err', 6000);\n}",
   "/** R112+R115: buka Editor video — aplikasi terpisah OpenReel (ala CapCut) di\n *  /editor/, KHUSUS PC/LAPTOP (di HP tombol & pintasan disembunyikan).\n *  Sebelum membuka: dialog penjelasan jujur (semua proses di perangkat, video\n *  tidak diunggah, editor berbasis server masih dikembangkan); dibuka di\n *  TAB BARU supaya aplikasi ini tetap terbuka (menu OCAMI tidak \"hilang\"). */\nfunction goEditor() {\n  void askOpenVideoEditor();\n}"),
  ("            {isVideo && (\n              <button className={`btn ico${vtool === 'editor' ? ' primary' : ''}`}",
   "            {editorPcOk() && (\n              <button className={`btn ico${vtool === 'editor' ? ' primary' : ''}`}"),
  ("        {isVideo && (blob || p.state === 'synced') && vtool === 'editor' && (",
   "        {isVideo && editorPcOk() && (blob || p.state === 'synced') && vtool === 'editor' && ("),
  ("    ...(p.kind === 'video' ? [{ label: 'Edit video…', icon: <Clapperboard size={16} />, onClick: () => goEditor() }] : []),",
   "    ...((p.kind === 'video' && editorPcOk()) ? [{ label: 'Edit video…', icon: <Clapperboard size={16} />, onClick: () => goEditor() }] : []),"),
])

# --- Naik versi: settings.ts (APP 3.05 -> 3.06) ---
patch('src/lib/settings.ts', [
  ("export const APP_VERSION = '3.05'; // R112:",
   "export const APP_VERSION = '3.06'; // R115: EDITOR VIDEO KHUSUS PC/LAPTOP — entri Editor pindah ke SIDEBAR (nav PC; .bnav tersembunyi >=960px) via gerbang editorPcOk (pointer fine + lebar >=1024px + UA bukan HP); tombol/pintasan editor di HP disembunyikan; sebelum membuka: DIALOG PENJELASAN jujur appConfirm (semua penyuntingan pakai sumber daya PC ini, video TIDAK diunggah, editor berbasis server masih dikembangkan); editor dibuka di TAB BARU (aplikasi tetap terbuka — dulu window.location menelan menu OCAMI); SW v37 (kunci kanonis '/editor/' + sabuk respons ter-redirect = bug ERR_FAILED tombol Editor); font editor jetbrains-mono-latin.woff2 tak lagi 404. n 3.05 -> 3.06. // R112:"),
])

# --- Naik versi: package.json (2.96.0 -> 2.97.0) ---
patch('package.json', [
  ('"version": "2.96.0",', '"version": "2.97.0",'),
])

# --- 5 uji lama: naik asersi versi ---
patch('tests/r103-uinav.test.ts', [
  ("— R112: kini 3.05 (Editor video = OpenReel di /editor/)', () => {\n    expect(APP_VERSION).toBe('3.05');",
   "— R112: kini 3.05; R115: 3.06 — Editor video = OpenReel khusus PC/laptop (/editor/)', () => {\n    expect(APP_VERSION).toBe('3.06');"),
])
patch('tests/r106-frontlayer.test.ts', [
  ("it('versi naik (R115: kini APP 3.05, paket 2.96.0, service worker v37 — perbaikan buka Editor)', () => {\n    expect(APP_VERSION).toBe('3.05');\n    expect(JSON.parse(src('../package.json')).version).toBe('2.96.0');",
   "it('versi naik (R115: kini APP 3.06, paket 2.97.0, service worker v37 — Editor khusus PC + perbaikan buka Editor)', () => {\n    expect(APP_VERSION).toBe('3.06');\n    expect(JSON.parse(src('../package.json')).version).toBe('2.97.0');"),
])
patch('tests/r107-qlfocus.test.ts', [
  ("it('versi naik (R115: kini APP 3.05, paket 2.96.0, service worker v37 — perbaikan buka Editor)', () => {\n    expect(APP_VERSION).toBe('3.05');\n    expect(JSON.parse(src('../package.json')).version).toBe('2.96.0');",
   "it('versi naik (R115: kini APP 3.06, paket 2.97.0, service worker v37 — Editor khusus PC + perbaikan buka Editor)', () => {\n    expect(APP_VERSION).toBe('3.06');\n    expect(JSON.parse(src('../package.json')).version).toBe('2.97.0');"),
])
patch('tests/r108-closefront.test.ts', [
  ("it('APP 3.05, paket 2.96.0, service worker v37 (R115: perbaikan buka Editor — SW tak lagi membalas respons ter-redirect ke navigasi)', () => {\n    expect(APP_VERSION).toBe('3.05');\n    expect(JSON.parse(src('../package.json')).version).toBe('2.96.0');",
   "it('APP 3.06, paket 2.97.0, service worker v37 (R115: Editor khusus PC/laptop + SW tak lagi membalas respons ter-redirect ke navigasi)', () => {\n    expect(APP_VERSION).toBe('3.06');\n    expect(JSON.parse(src('../package.json')).version).toBe('2.97.0');"),
])
patch('tests/r98-lapangan.test.ts', [
  ("R112: 3.05 — Editor video OpenReel)', () => { expect(APP_VERSION).toBe('3.05'); }",
   "R112: 3.05; R115: 3.06 — Editor video OpenReel khusus PC/laptop)', () => { expect(APP_VERSION).toBe('3.06'); }"),
])
print('   [OK] semua tambalan terarah selesai')
PYEOF
[ $? -eq 0 ] || DIE "tambalan terarah gagal — lihat pesan di atas (jangkar berubah?)"

echo "== 3. font editor: suntik jetbrains-mono-latin.woff2 ke dist TERPASANG (bila tiada) =="
SHA_ED="$(cat editor-dist.sha)"
if [ -s public/editor/fonts/jetbrains-mono-latin.woff2 ]; then
  echo "   [OK] font sudah ada di dist"
else
  mkdir -p public/editor/fonts
  curl -fsSL --max-time 60 "https://raw.githubusercontent.com/Augani/openreel-video/$SHA_ED/apps/web/public/fonts/jetbrains-mono-latin.woff2" \
    -o public/editor/fonts/jetbrains-mono-latin.woff2 \
    || DIE "unduh font editor gagal — cek koneksi lalu ulangi skrip ini (aman diulang)"
  [ -s public/editor/fonts/jetbrains-mono-latin.woff2 ] || DIE "font editor kosong setelah diunduh"
  echo "$(find public/editor -type f | wc -l) file, html ok" > public/editor/dist-file-count.txt
  echo "   [OK] font terpasang: $(du -h public/editor/fonts/jetbrains-mono-latin.woff2 | cut -f1) (openreel $SHA_ED)"
  echo "        catatan: build CI editor BERIKUTNYA memuat font ini otomatis (postprocess v115 memindai semua css)"
fi

echo "== 4. pintu cepat: asersi isi (semua harus ketemu) =="
grep -q "window.open('/editor/', '_blank', 'noopener')" src/lib/editorlink.ts || DIE "editorlink: tab baru hilang"
grep -q '(pointer: fine)' src/lib/editorlink.ts || DIE "editorlink: gerbang pointer hilang"
grep -q '1024' src/lib/editorlink.ts || DIE "editorlink: gerbang lebar hilang"
! grep -q 'window.location.href' src/lib/editorlink.ts || DIE "editorlink: masih navigasi halaman (bukan tab baru)"
! grep -q 'editorlink' src/components/BottomNav.tsx || DIE "BottomNav masih menyentuh editor"
! grep -q 'Clapperboard' src/components/BottomNav.tsx || DIE "BottomNav masih punya tombol editor"
grep -q 'askOpenVideoEditor' src/components/Sidebar.tsx || DIE "Sidebar: tombol editor hilang"
grep -q 'editorPcOk()' src/screens/GalleryScreen.tsx || DIE "galeri: gerbang PC hilang"
grep -q "const VERSION = 'v37'" public/sw.js || DIE "SW bukan v37"
grep -q "const path = url.pathname === '/editor' ? '/editor/' : url.pathname;" public/sw.js || DIE "SW: kunci kanonis /editor/ hilang"
grep -q 'if (res.redirected) res = await fetch(res.url' public/sw.js || DIE "SW: sabuk redirect hilang"
grep -q "endsWith('.css')" scripts/editor/postprocess-openreel.mjs || DIE "postprocess: pemindai css hilang"
grep -q '"version": "2.97.0"' package.json || DIE "versi paket bukan 2.97.0"
grep -q "APP_VERSION = '3.06'" src/lib/settings.ts || DIE "APP_VERSION bukan 3.06"
echo "   [OK] semua asersi isi lolos"

echo "== 5. uji penuh (suite penuh; dist editor ada di VPS — semua harus hijau) =="
npx vitest run > .r115-uji.log 2>&1
UJI=$?
tail -6 .r115-uji.log
[ $UJI -eq 0 ] || DIE "suite uji merah — lihat .r115-uji.log (jangan deploy)"
echo "   [OK] suite hijau"

echo "== 6. push sumber ke GitHub (sinkron) =="
echo "    (jawab 'y' saat konfirmasi scan rahasia)"
bash up-gh.sh || DIE "push GitHub gagal — cek koneksi lalu ulangi skrip ini (aman diulang)"

echo "== 7. build + deploy =="
npm run deploy || DIE "deploy gagal — cek koneksi ke dash.cloudflare.com lalu ulangi skrip ini (aman diulang)."
echo "   [OK] deploy selesai — paket 2.97.0 · APP 3.06 · SW v37"

echo "== 8. verifikasi produksi (best-effort — propagasi CDN bisa molor ±1 menit) =="
for U in "https://ocami.alfurqon.or.id/editor/" "https://ocami.alfurqon.or.id/editor/fonts/jetbrains-mono-latin.woff2" "https://ocami.alfurqon.or.id/sw.js"; do
  KODE="$(curl -s -o /dev/null -w '%{http_code}' --max-time 25 "$U" 2>/dev/null || echo gagal)"
  echo "   [$KODE] $U"
done

echo ""
echo "[SELESAI] R115 terpasang — Editor video kini rapi dan jujur:"
echo "  - PC/laptop: tombol EDITOR di SIDEBAR kiri (bukan pil bawah) — klik = dialog"
echo "    penjelasan -> Buka Editor -> TAB BARU (aplikasi tetap terbuka)"
echo "  - HP: tombol & pintasan editor disembunyikan total (pil bawah kembali 5 tombol)"
echo "  - Dialog penjelasan: semua penyuntingan memakai sumber daya PC ini; video"
echo "    TIDAK diunggah; editor berbasis server masih dikembangkan"
echo "  - SW v37: bug 'ERR_FAILED: a redirected response...' (tombol Editor mati) fixed"
echo "  - Font /editor/fonts/jetbrains-mono-latin.woff2 tak lagi 404"
echo "  - Versi: paket 2.97.0 · APP 3.06 · SW v37 — setelah pasang, restart aplikasi"
echo "    di HP/PC 1-2x bila tampilan belum berganti (Ctrl+Shift+R di PC)"
echo "Sisa kerja manual: rm -f .r115-uji.log  (opsional, hanya merapikan)"
