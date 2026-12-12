import { useEffect, useRef, useState, useSyncExternalStore } from 'react';
import { Download, Share2, ShieldCheck, Smartphone } from 'lucide-react';
import { formatBytes } from '../../shared/quota';
import { collectSd, type SdReport } from '../lib/sstats';
import { Bar } from '../components/Bar';
import { api, ApiError, type GateInfo, type Storage } from '../lib/api';
import { listPhotos } from '../lib/db';
import { collectCaps, probeCamera, collectSysInfo, API_LEVEL_TEXT, type CapInfo, type SysInfo } from '../lib/deviceinfo';
import { useDb, useOnline } from '../lib/hooks';
import { downloadFull, exportAllZip } from '../lib/photos';
// R34: bersih salinan lokal — hanya media tersinkron; thumbnail tetap
import { cleanLocalBulk, localCleanBytes, localCleanCandidates } from '../lib/localclean';
import { AI_MODULE_META, APP_VERSION, loadDevice, saveDeviceLabel, UI_SCALES, UI_SCALE_META, type Settings, type Theme, type UiScale } from '../lib/settings';
// R43: kunci layar per perangkat — PIN 6 digit + sidik jari WebAuthn (fallback PIN)
import { AUTO_OPTS, clearCred, disableLock, loadLock, registerCred, registerFingerprint, setLockAuto, setLockOn, setLockPin, verifyPin, webauthnSupported } from '../lib/devicelock';
// R40: profil kompresi video per perangkat (dibatasi admin workspace)
import { VIDEO_PROFILES, VIDEO_PROFILE_RANK, effectiveVideoProfile, getWorkspaceCompression, getWorkspaceVideoProfile, videoMbPerMin, videoMaxRecMs, videoProfileLabel, videoSpec } from '../lib/compression';
import { getSyncStatus, kick, retryAll, subscribeSync } from '../lib/sync';
import { toast } from '../lib/toast';
import { checkUpdate, type UpdateResult } from '../lib/update'; // R103: periksa pembaruan (pindah dari sheet "Lainnya")
import { appConfirm } from '../components/Dialog';
// R36: ikon info — penjelasan panjang (>=2 kalimat) dipindah ke dialog info
import { InfoDot } from '../components/InfoDot';
import { getPwaState, installApp, subscribePwa } from '../lib/pwa';
import { gateHints, getGateSnap, refreshGate, reportGate, subscribeGate, type GateSnap } from '../lib/devicegate'; // R63: status gerbang perangkat
import { addWsByCode, forgetWs, listSavedWs, normWsCode, rememberWs, type SavedWs } from '../lib/workspaces'; // R95: ganti workspace tanpa keluar
import { SPEED_INFO, getSyncSpeed, setSyncSpeed, subscribeSpeed, type SyncSpeed } from '../lib/syncspeed'; // R95: rem sinkronisasi
import { isNativeApp } from '../lib/native'; // R95: pwaInstalled saat pindah workspace
import type { Account } from '../lib/types';
import { getParallelSaveMode, setParallelSaveMode, type ParallelSaveMode } from '../lib/parallelsave'; // R98: simpan paralel
import { readKbdPref, writeKbdPref, type KbdPref } from '../lib/kbd'; // R98: preferensi keyboard

interface P { account: Account; settings: Settings; setSettings: (p: Partial<Settings>) => void; back: () => void; logout: () => void; onSwitched?: (a: Account, g: GateInfo) => void }
type Tab = 'camera' | 'storage' | 'network' | 'device' | 'appearance' | 'account';
const TABS: [Tab, string][] = [['camera', 'Kamera'], ['storage', 'Penyimpanan'], ['network', 'Jaringan'], ['device', 'Perangkat'], ['appearance', 'Tampilan'], ['account', 'Akun']];

function Seg<T extends string>({ value, options, onChange }: { value: T; options: [T, string][]; onChange: (v: T) => void }) {
  return <div className="seg" role="radiogroup">{options.map(([v, l]) => <button key={v} role="radio" aria-checked={value === v} className={value === v ? 'sel' : ''} onClick={() => onChange(v)}>{l}</button>)}</div>;
}

function CapRow({ ok, label, okText, badText }: { ok: boolean; label: string; okText: string; badText: string }) {
  return (
    <div className="caprow">
      <span>{label}</span>
      <span className={`chip ${ok ? 'ok' : 'warn'}`}>{ok ? `✓ ${okText}` : `— ${badText}`}</span>
    </div>
  );
}

// ===== R98: kartu Pengaturan swasembada (localStorage sendiri, tanpa state React) =====
// R103: kartu kini PANEL SENDIRI dgn tombol .seg baku (senada sisa aplikasi);
// dulu terjebak DI DALAM .seg profil kompresi (section berjudul ikut masuk
// baris segmen = berantakan) + memakai outline inline (bukan gaya baku).
function ParallelSaveCard() {
  const mode = getParallelSaveMode();
  const pilih = (v: ParallelSaveMode) => (ev: any) => {
    setParallelSaveMode(v);
    const seg = ev && ev.currentTarget ? ev.currentTarget.closest('.seg') : null;
    if (seg && typeof seg.querySelectorAll === 'function') {
      seg.querySelectorAll('button').forEach((b: any) => {
        if (b && b.classList) b.classList.toggle('sel', b.dataset && b.dataset.psel === v);
      });
    }
  };
  return (
    <section className="panel" style={{ marginTop: 12 }}>
      <b>Simpan paralel</b>
      <p className="hint" style={{ margin: '4px 0 8px' }}>Hasil foto / video / suara tetap tersimpan ke internal Ocami dan bisa sekalian ter-unduh otomatis ke perangkat — siap langsung diedit di aplikasi lain, tanpa buka galeri lalu unduh manual.</p>
      <div className="seg" role="radiogroup" aria-label="Simpan paralel">
        <button type="button" role="radio" aria-checked={mode === 'internal'} className={mode === 'internal' ? 'sel' : ''} data-psel="internal" onClick={pilih('internal')}>Internal saja</button>
        <button type="button" role="radio" aria-checked={mode === 'both'} className={mode === 'both' ? 'sel' : ''} data-psel="both" onClick={pilih('both')}>Internal + unduh otomatis</button>
      </div>
    </section>
  );
}
function KbdPrefCard() {
  const pref = readKbdPref();
  const ubah = (p: Partial<KbdPref>, kunci: string) => (ev: any) => {
    writeKbdPref({ ...readKbdPref(), ...p });
    const seg = ev && ev.currentTarget ? ev.currentTarget.closest('.seg') : null;
    if (seg && typeof seg.querySelectorAll === 'function') {
      seg.querySelectorAll('button').forEach((b: any) => {
        if (b && b.classList) b.classList.toggle('sel', b.dataset && b.dataset.kpref === kunci);
      });
    }
  };
  const tinggi: [KbdPref['tinggi'], string][] = [['rendah', 'Rendah'], ['normal', 'Normal'], ['tinggi', 'Tinggi']];
  return (
    <section className="panel" style={{ marginTop: 12 }}>
      <b>Keyboard aplikasi</b>
      <p className="hint" style={{ margin: '4px 0 8px' }}>Tinggi tombol dan mode apung (berlaku juga untuk papan angka/PIN). Perubahan aktif saat kolom difokuskan berikutnya.</p>
      <div className="seg" role="radiogroup" aria-label="Tinggi keyboard aplikasi">
        {tinggi.map(([v, l]) => (
          <button key={v} type="button" role="radio" aria-checked={pref.tinggi === v} className={pref.tinggi === v ? 'sel' : ''} data-kpref={`t:${v}`} onClick={ubah({ tinggi: v }, `t:${v}`)}>{l}</button>
        ))}
      </div>
      <div className="seg" role="radiogroup" aria-label="Mode keyboard" style={{ marginTop: 8 }}>
        <button type="button" role="radio" aria-checked={pref.apung} className={pref.apung ? 'sel' : ''} data-kpref="a:ya" onClick={ubah({ apung: true }, 'a:ya')}>Melayang</button>
        <button type="button" role="radio" aria-checked={!pref.apung} className={!pref.apung ? 'sel' : ''} data-kpref="a:tidak" onClick={ubah({ apung: false }, 'a:tidak')}>Dock bawah</button>
      </div>
    </section>
  );
}

export function SettingsScreen({ account, settings, setSettings, back, logout, onSwitched }: P) {
  const [tab, setTab] = useState<Tab>('camera');
  const online = useOnline();
  const sync = useSyncExternalStore(subscribeSync, getSyncStatus);
  const photos = useDb(() => listPhotos(account.id), [account.id], []);
  const [cloud, setCloud] = useState<Storage | null>(null);
  const [cloudErr, setCloudErr] = useState('');
  const [local, setLocal] = useState<{ usage?: number; quota?: number; persisted?: boolean | null }>({});
  const [pins, setPins] = useState({ cur: '', next: '', msg: '' });
  const [exp, setExp] = useState<string | null>(null);
  const [dev, setDev] = useState(() => loadDevice());
  const [devName, setDevName] = useState(dev.label);
  const [devBusy, setDevBusy] = useState(false); // R63: sedang melaporkan nama ke server
  const gate = useSyncExternalStore(subscribeGate, getGateSnap); // R63: status gerbang (null = belum tahu/offline)
  const [caps, setCaps] = useState<CapInfo | null>(null);
  const [camTest, setCamTest] = useState<{ running: boolean; width?: number; height?: number; torch?: boolean; facing?: string | null; error?: string }>({ running: false });
  const [sys, setSys] = useState<SysInfo | null>(null);
  const [sysBusy, setSysBusy] = useState(false);
  const [dlAll, setDlAll] = useState<string | null>(null);
  const pwa = useSyncExternalStore(subscribePwa, getPwaState);
  // R95: rem sinkronisasi (reaktif) + daftar workspace tersimpan di HP ini
  const speed = useSyncExternalStore(subscribeSpeed, getSyncSpeed);
  const [wsList, setWsList] = useState<SavedWs[]>(listSavedWs);
  const [wsAdd, setWsAdd] = useState('');
  const [wsPick, setWsPick] = useState<SavedWs | null>(null);
  const [wsPin, setWsPin] = useState('');
  const [wsBusy, setWsBusy] = useState(false);
  const [wsErr, setWsErr] = useState('');
  // R29: unduh massal dikunci dua langkah — tak mungkin tersentuh tanpa sengaja.
  const [dlArmed, setDlArmed] = useState(false);
  // R33: dasbor penyimpanan — dihitung saat diminta saja, murni membaca.
  const [sd, setSd] = useState<SdReport | null>(null);
  const [sdBusy, setSdBusy] = useState(false);
  const [sdErr, setSdErr] = useState('');
  // R103: periksa pembaruan (pindah dari sheet "Lainnya" yang dihapus)
  const [upd, setUpd] = useState<UpdateResult | null>(null);
  const [updBusy, setUpdBusy] = useState(false);
  const doCheckUpdate = async () => {
    if (updBusy) return;
    setUpdBusy(true);
    try {
      const r = await checkUpdate();
      if (r.status === 'update') setUpd(r);
      else toast(r.detail, r.status === 'latest' ? 'ok' : r.status === 'dev' ? 'info' : 'err', 4500);
    } catch (e: any) {
      toast(e?.message ?? 'Gagal memeriksa pembaruan.', 'err', 4500);
    } finally { setUpdBusy(false); }
  };

  // R34: bersih salinan lokal — massal dgn progres + Hentikan (per foto: panel Detail di galeri)
  const [cl, setCl] = useState<{ done: number; total: number; freed: number } | null>(null);
  const clStop = useRef(false);
  const clCand = localCleanCandidates(photos);
  const clBytes = localCleanBytes(clCand);

  useEffect(() => {
    api.storage().then((s) => { setCloud(s); setCloudErr(''); }).catch((e: ApiError) => setCloudErr(e.status === 0 ? 'Offline — angka kuota cloud tidak tersedia.' : e.message));
    (async () => {
      const est = await navigator.storage?.estimate?.();
      const persisted = (await navigator.storage?.persisted?.()) ?? null;
      setLocal({ usage: est?.usage, quota: est?.quota, persisted });
    })();
  }, [sync.lastSyncAt, tab]);

  useEffect(() => { if (tab === 'device' && !caps) void collectCaps().then(setCaps).catch(() => setCaps(null)); }, [tab, caps]);

  const count = (...s: string[]) => photos.filter((p) => s.includes(p.state)).length;
  const queue = count('ready_to_upload', 'uploading', 'upload_failed', 'quota_blocked');
  const pct = cloud ? Math.min(100, ((cloud.usedBytes + cloud.reservedBytes) / cloud.quotaBytes) * 100) : 0;
  const digits = (v: string) => v.replace(/\D/g, '').slice(0, 6);
  const total = photos.filter((p) => p.state !== 'delete_pending').length;
  const syncedCount = photos.filter((p) => p.state === 'synced').length;
  const cloudPct = total ? Math.round((syncedCount / total) * 100) : 0;
  const upPct = sync.upload && sync.upload.total > 0 ? Math.min(100, Math.floor((sync.upload.loaded / sync.upload.total) * 100)) : 0;

  async function collectSys() {
    setSysBusy(true);
    try { setSys(await collectSysInfo()); }
    catch { toast('Tidak dapat mengumpulkan informasi perangkat', 'err'); }
    finally { setSysBusy(false); }
  }

  // R95: label perangkat utk login senyap saat pindah workspace (sama dengan
  // AuthScreen — nama pilihan staf bila ada, kalau tidak label otomatis UA).
  function wsDeviceLabel(): string {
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

  // R95: pindah workspace — login senyap ke workspace tujuan (PIN tujuan
  // ditanya sekali), lalu status aplikasi menyusul via onSwitched (App.tsx).
  async function doSwitchWs() {
    if (!wsPick || wsBusy) return;
    if (wsPin.length !== 6) { setWsErr('PIN workspace tujuan harus 6 digit.'); return; }
    setWsBusy(true); setWsErr('');
    try {
      const r = await api.login({ code: wsPick.code, pin: wsPin, device: wsDeviceLabel(), deviceId: loadDevice().id, deviceName: loadDevice().label.trim(), pwaInstalled: getPwaState().standalone || isNativeApp() });
      rememberWs(r.account.code, r.account.name);
      setWsPick(null); setWsPin('');
      toast(`Sekarang bekerja di workspace ${r.account.name}.`, 'ok', 4000);
      onSwitched?.(r.account, r.gate);
    } catch (e: any) {
      const a = e as ApiError;
      setWsErr(a.status === 429 ? `Terlalu banyak percobaan. Coba lagi dalam ${Math.ceil((a.data?.retryAfter ?? 60) / 60)} menit.` : a.message);
    } finally { setWsBusy(false); }
  }
  async function testCamera() {
    setCamTest({ running: true });
    try { setCamTest({ running: false, ...(await probeCamera('environment')) }); }
    catch (e: any) { setCamTest({ running: false, error: e?.message || 'Kamera tidak dapat dibuka. Periksa izin kamera di browser.' }); }
  }

  async function downloadAllCloud() {
    if (dlAll !== null) return;
    const list = photos.filter((p) => p.state === 'synced' && p.loc === 'none' && !p.metaDirty);
    if (!list.length) { toast('Tidak ada foto cloud yang belum tersimpan di perangkat ini.', 'info'); return; }
    const totalBytes = list.reduce((s, p) => s + p.size, 0);
    // R29: konfirmasi serius — unduhan massal bisa SANGAT besar (kuota & ruang).
    if (!(await appConfirm(
      `Unduh ${list.length} foto (${formatBytes(totalBytes)}) ke penyimpanan perangkat ini?\n\n` +
      'Dilakukan SATU PER SATU dan butuh waktu lama — biarkan aplikasi tetap terbuka sampai selesai. ' +
      'Pastikan terhubung Wi-Fi dan ruang perangkat cukup.',
      { title: 'Unduh massal — perhatikan kuota', danger: true, okLabel: 'Ya, unduh semua' },
    ))) return;
    setDlAll('0/' + list.length);
    let ok = 0, fail = 0;
    for (let i = 0; i < list.length; i++) {
      try { await downloadFull(list[i]); ok++; } catch { fail++; }
      setDlAll(`${ok + fail}/${list.length}`);
      if ((i + 1) % 10 === 0) await new Promise((r) => setTimeout(r, 300));
    }
    toast(`${ok} foto tersimpan di perangkat${fail ? `, ${fail} gagal (cek koneksi lalu ulangi)` : ''}`, fail ? 'err' : 'ok', 5000);
    setDlAll(null);
  }

  // R33: hitung rincian penyimpanan (murni baca — tak mengubah apa pun).
  async function runSd() {
    if (sdBusy) return;
    setSdBusy(true);
    setSdErr('');
    try { setSd(await collectSd(photos)); }
    catch { setSdErr('Tidak dapat menghitung rincian. Coba lagi.'); }
    finally { setSdBusy(false); }
  }

  return (
    <div className="screen">
      <Bar title="Pengaturan" onBack={back} />
      <div className="tabs">{TABS.map(([k, l]) => <button key={k} className={tab === k ? 'sel' : ''} onClick={() => setTab(k)}>{l}</button>)}</div>
      <div className="scroll">
        {tab === 'camera' && (<>
          <div className="panel"><b>Identitas perangkat ini</b>
            <p className="hint">Tercatat pada metadata setiap foto (siapa/HP mana yang memotret) untuk keperluan administratif dan penyaringan.</p>
            <div className="row" style={{ marginTop: 8 }}>
              <input className="input" style={{ flex: 1 }} value={devName} onChange={(e) => setDevName(e.target.value)} placeholder="cth: HP Ustaz Ahmad — SMP" />
              <button className="btn primary" disabled={devBusy} onClick={async () => {
                // R63: simpan lokal + LAPORKAN ke server (nama ikut status gerbang);
                // pesan sukses mengikuti hasil gerbang, tetap tanpa membocorkan aturan.
                setDevBusy(true);
                try {
                  setDev(saveDeviceLabel(devName));
                  const g = await reportGate();
                  if (g) toast(g.pass ? 'Nama perangkat disimpan — perangkat siap dipakai penuh.' : 'Nama perangkat disimpan.', 'ok');
                  else toast('Nama perangkat disimpan (offline — status diperbarui saat online).', 'ok');
                } finally { setDevBusy(false); }
              }}>{devBusy ? 'Menyimpan…' : 'Simpan'}</button>
            </div>
            {/* R63: status gerbang — mode terbatas utk perangkat baru yang belum selesai diatur */}
            {gate && !gate.pass && (
              <div className="panel gpanel">
                <b>Status perangkat: mode terbatas</b>
                <p className="hint">{gateHints(gate).name}</p>
                <p className="hint">{gateHints(gate).install}</p>
                <p className="hint">Sampai selesai: galeri hanya tampilan kabur dan unggah/ubah/hapus dimatikan.</p>
                <button className="btn" onClick={() => { void refreshGate(); toast('Status perangkat diperiksa ulang.', 'info', 3000); }}>Periksa ulang status</button>
              </div>
            )}
            {gate?.state === 'legacy' && <p className="hint">Perangkat ini terdaftar sebelum aturan baru — akses penuh tanpa pemeriksaan tambahan.</p>}
            <p className="hint">ID perangkat: {dev.id.slice(0, 13)}… — beri nama sekarang agar foto lama tidak ikut berubah nama perangkatnya.</p>
          </div>
          <div className="field"><label>Kamera default<InfoDot title="Perilaku kamera" text={'Zoom (cubit layar) dan fokus (ketuk layar) muncul otomatis hanya bila perangkat mendukung. Gaya grid, timer, dan rasio foto kini diatur dari panel PRO di layar kamera. Video direkam sebagai MP4 bila didukung (diputar di iPhone) — WebM untuk perangkat lama. Aplikasi web tidak dapat mengatur ISO, rana, atau diafragma.'} /></label>
            <Seg value={settings.facing} options={[['environment', 'Belakang'], ['user', 'Depan']]} onChange={(facing) => setSettings({ facing })} /></div>
          <div className="panel">
            <b>Kompresi video (per perangkat ini)<InfoDot title="Kompresi video per perangkat" text={'Profil kompresi video untuk perangkat ini: A seimbang (rekomendasi — kualitas naik 2× pada ukuran berkas sama), B kualitas (berkas lebih besar), C hemat kuota (berkas lebih kecil). Berlaku untuk rekaman kamera, kompresi video impor, dan potong video. Admin workspace menetapkan BATAS ATAS — pilihan di sini tidak boleh melebihi batas itu. Batas durasi rekam menyesuaikan otomatis agar hasil selalu lolos batas unggah 80 MB.'} /></b>
            <div className="seg" role="radiogroup" aria-label="Profil kompresi video perangkat ini" style={{ marginTop: 8 }}>
              {VIDEO_PROFILES.map((p) => {
                const eff = effectiveVideoProfile();
                const blocked = VIDEO_PROFILE_RANK[p] > VIDEO_PROFILE_RANK[getWorkspaceVideoProfile()];
                return (
                  <button key={p} role="radio" aria-checked={eff === p} disabled={blocked}
                    className={eff === p ? 'sel' : ''}
                    onClick={() => { if (!blocked) setSettings({ videoProfile: p }); }}>
                    {p.toUpperCase()}{blocked ? ' (kunci admin)' : ''}
                  </button>
                );
              })}
            </div>
            <p className="hint" style={{ marginTop: 8 }}>
              Profil aktif: <b>{videoProfileLabel(effectiveVideoProfile())}</b> · batas admin workspace: <b>{videoProfileLabel(getWorkspaceVideoProfile())}</b> · tingkat workspace: <b>{getWorkspaceCompression()}</b>.<br />
              Estimasi hasil video di perangkat ini: ±{videoMbPerMin(videoSpec()).toFixed(1)} MB/menit; rekaman berhenti otomatis maks {Math.floor(videoMaxRecMs() / 60000)} menit {Math.round((videoMaxRecMs() % 60000) / 1000)} detik.
            </p>
            <p className="hint">Saklar berlaku HANYA untuk perangkat ini. Pilihan di atas batas admin dikunci otomatis. Perkiraan berkas mengikuti tingkat kompresi workspace yang diatur admin (Asli/Rendah/Sedang/Tinggi/Ekstrem).</p>
          </div>
          {/* R103: Simpan paralel & Keyboard aplikasi kini PANEL SENDIRI di bawah kartu
              Kompresi video — dulu terjebak DI DALAM .seg profil A/B/C (section berjudul
              ikut masuk baris segmen = kartu berantakan). Tombol memakai .seg baku. */}
          <ParallelSaveCard />
          <KbdPrefCard />
          {/* R52: format foto hemat WebP — pilihan per perangkat, default mati */}
          <div className="panel">
            <b>Format foto hemat — WebP (per perangkat ini)<InfoDot title="Format foto hemat (WebP)" text={'Bila aktif, foto baru yang dikompres di perangkat ini disimpan sebagai WebP: ±12-30% lebih kecil dari JPEG pada kualitas setara (di tingkat Ekstrem bisa jauh lebih kecil lagi). Server dan galeri kami mendukung WebP penuh, WhatsApp juga bisa membukanya. Foto LAMA tidak diubah — hanya foto baru setelah saklar ini aktif. Bila hasil kurang cocok untuk percetakan/toko foto, matikan saja: foto berikutnya kembali JPEG.'} /></b>
            <label className="row" style={{ marginTop: 8, gap: 8, alignItems: 'center', cursor: 'pointer' }}>
              <input type="checkbox" checked={settings.photoWebp} onChange={(e) => setSettings({ photoWebp: e.target.checked })} aria-label="Aktifkan format foto hemat WebP" />
              <span>Simpan foto baru sebagai WebP (±12-30% lebih kecil)</span>
            </label>
            <p className="hint" style={{ marginTop: 8 }}>
              Berlaku hanya untuk perangkat ini, mengikuti tingkat kompresi workspace: <b>{getWorkspaceCompression()}</b>.
              Transparan PNG tetap terjaga pada WebP; kualitas foto tetap diatur tingkat kompresi admin.
            </p>
          </div>
        </>)}

        {tab === 'storage' && (<>
          <div className="panel">
            <b>Cloud (kuota workspace)</b>
            {cloud ? (<>
              <div className="meter"><div style={{ width: `${pct}%` }} /></div>
              <div className="kv"><span>Terpakai</span><b>{formatBytes(cloud.usedBytes)}</b></div>
              <div className="kv"><span>Direservasi (upload berjalan)</span><b>{formatBytes(cloud.reservedBytes)}</b></div>
              <div className="kv"><span>Tersedia</span><b>{formatBytes(cloud.availableBytes)}</b></div>
              <div className="kv"><span>Total kuota</span><b>{formatBytes(cloud.quotaBytes)}</b></div>
              {pct >= 90 && <p className="err-text">Kuota hampir/sudah penuh. Hapus foto cloud yang tidak diperlukan.</p>}
            </>) : <p className="muted">{cloudErr || 'Memuat…'}</p>}
          </div>
          <div className="panel">
            <b>Perangkat ini<InfoDot title="Penyimpanan perangkat ini" text={'Ini penyimpanan browser, bukan galeri Android, dan dapat dihapus browser/OS. Gunakan Ekspor untuk salinan permanen.'} /></b>
            <div className="kv"><span>Foto tersimpan di perangkat ini</span><b>{photos.filter((p) => p.state !== 'delete_pending' && p.loc !== 'none').length}</b></div>
            <div className="kv"><span>Foto hanya di cloud (belum diunduh)</span><b>{photos.filter((p) => p.state !== 'delete_pending' && p.loc === 'none').length}</b></div>
            <div className="kv"><span>Antrean unggah</span><b>{queue}</b></div>
            <div className="kv"><span>Ruang browser terpakai</span><b>{local.usage != null ? formatBytes(local.usage) : 'tidak diketahui'}</b></div>
            <div className="kv"><span>Perkiraan batas browser</span><b>{local.quota != null ? formatBytes(local.quota) : 'tidak diketahui'}</b></div>
            <div className="kv"><span>Penyimpanan persisten</span><b>{local.persisted == null ? 'tidak didukung' : local.persisted ? 'Ya' : 'Belum'}</b></div>
            {local.persisted === false && <button className="btn block" style={{ marginTop: 8 }} onClick={async () => { const ok = await navigator.storage.persist(); setLocal({ ...local, persisted: ok }); toast(ok ? 'Penyimpanan persisten aktif' : 'Browser belum memberi izin persisten', ok ? 'ok' : 'info'); }}>Minta penyimpanan persisten</button>}
          </div>
          <div className="panel">
          <b>Rincian penyimpanan (dasbor R33)<InfoDot title="Rincian penyimpanan" text={'Ke mana ruang perangkat ini dipakai: foto penuh, thumbnail, mesin AI, korpus teks, indeks. MURNI MENGHITUNG — tidak mengubah/menghapus apa pun. Angka perkiraan (±); cache HTTP (mis. mesin OCR) memang tak terpetakan browser mana pun.'} /></b>
          {!sd && !sdBusy && sdErr === '' && <button className="btn block" onClick={() => void runSd()}>Hitung rincian penyimpanan</button>}
          {sdBusy && <p className="muted">Menghitung… (menelusuri penyimpanan — bisa beberapa detik)</p>}
          {sdErr && !sdBusy && <p className="err-text">{sdErr}</p>}
          {sd && !sdBusy && (<>
            <div className="sd-list">
              {sd.buckets.map((b) => (
                <div key={b.key} className="sd-row">
                  <span className="sd-l">{b.label}</span>
                  <span className="sd-n">{b.n}×</span>
                  <b className="sd-b">{formatBytes(b.bytes)}</b>
                  <div className="sd-bar"><i style={{ width: `${sd.mapped ? Math.max(1, Math.round((b.bytes / sd.mapped) * 100)) : 0}%` }} /></div>
                </div>
              ))}
            </div>
            <div className="kv"><span>Terpetakan (jumlah rincian di atas)</span><b>{formatBytes(sd.mapped)}</b></div>
            <div className="kv"><span>Terpakai menurut browser</span><b>{sd.est.usage != null ? formatBytes(sd.est.usage) : 'tidak diketahui'}</b></div>
            <div className="kv"><span>Tak terpetakan (cache HTTP, indeks internal)</span><b>{formatBytes(sd.other)}</b></div>
            {sd.est.usage != null && sd.other > sd.est.usage * 0.5 && (
              <p className="err-text">Porsi tak terpetakan besar — biasanya cache HTTP (mesin OCR tesseract, unduhan sementara). Akan terpakai ulang sendiri; aman diabaikan.</p>
            )}
            <p className="fs-section">Cloud (komposisi data foto)</p>
            <div className="kv"><span>Tersinkron di cloud</span><b>{sd.cloud.synced.n} foto · {formatBytes(sd.cloud.synced.bytes)}</b></div>
            <div className="kv"><span>Menunggu/gagal unggah</span><b>{sd.cloud.pending.n} foto · {formatBytes(sd.cloud.pending.bytes)}</b></div>
            <div className="kv"><span>Menunggu penghapusan</span><b>{sd.cloud.deletePending}</b></div>
            <div className="kv"><span>Hanya di cloud (belum diunduh)</span><b>{sd.cloud.cloudOnly}</b></div>
            <div className="kv"><span>Salinan di perangkat ini</span><b>{sd.cloud.localCopy.n} foto · {formatBytes(sd.cloud.localCopy.bytes)}</b></div>
            <p className="hint">Menghapus salinan lokal (tombol di bawah) membebaskan ±{formatBytes(sd.cloud.localCopy.bytes)} — foto tetap aman di cloud dan bisa diunduh lagi. Mesin AI terunduh hanya saat fiturnya pertama dipakai.</p>
            <button className="btn block" onClick={() => void runSd()}>Hitung ulang</button>
          </>)}
        </div>
        <div className="panel">
          <b>Modul AI (per perangkat ini)</b>
          <p className="hint">Semua AI di aplikasi ini bekerja DI PERANGKAT — teks nama/kelas/catatan tidak diunggah. Matikan modul yang tidak dipakai: tombol &amp; panelnya hilang dari galeri dan mesinnya tidak diunduh ke perangkat ini. Mesin yang dulu sudah terunduh tetap tersimpan (lihat Rincian penyimpanan di atas) dan langsung terpakai lagi begitu modul dinyalakan.</p>
          <div className="ai-list">
            {AI_MODULE_META.map((m) => (
              <label key={m.key} className="ai-row">
                <span className="ai-txt"><b>{m.label}</b><span className="ai-desc">{m.desc}</span></span>
                <input type="checkbox" checked={settings.ai[m.key]} onChange={(e) => setSettings({ ai: { ...settings.ai, [m.key]: e.target.checked } })} aria-label={`Aktifkan ${m.label}`} />
              </label>
            ))}
          </div>
          <p className="hint">Saklar berlaku HANYA untuk perangkat ini (tidak ikut workspace). Mematikan modul TIDAK menghapus data yang sudah dibuat — label, indeks teks, tanda kembar, dan salinan hasil AI tetap tampil di galeri.</p>
        </div>
        <div className="row wrap">
            <button className="btn" onClick={retryAll}>Coba ulang upload</button>
            <button className="btn" disabled={exp !== null} onClick={async () => {
              setExp('0');
              try {
                const r = await exportAllZip(account.id, (d, t) => setExp(`${d}/${t}`));
                toast(r.failed ? `${r.ok} foto masuk ZIP, ${r.failed} gagal (cek koneksi lalu ulangi)` : `${r.ok} foto diekspor sebagai ZIP + daftar CSV`, r.failed ? 'err' : 'ok', 5000);
              } catch { toast('Ekspor gagal. Coba lagi.', 'err'); } finally { setExp(null); }
            }}>{exp !== null ? `Menyiapkan ZIP… ${exp}` : 'Ekspor semua (ZIP + CSV)'}</button>
            <button className="btn" disabled={exp !== null} onClick={async () => {
              setExp('0');
              try {
                const r = await exportAllZip(account.id, (d, t) => setExp(`${d}/${t}`), { deliver: 'share' });
                if (r.share === 'shared') toast(`${r.ok} foto dibagikan sebagai ZIP`, 'ok', 5000);
                else if (r.share === 'cancelled') toast('Berbagi dibatalkan.', 'info');
                else if (r.share === 'unsupported') toast('Perangkat ini tidak mendukung berbagi berkas — ZIP diunduh sebagai cadangan.', 'info', 5000);
                else toast('Berbagi gagal — ZIP diunduh sebagai cadangan.', 'info', 5000);
              } catch { toast('Gagal. Coba lagi.', 'err'); } finally { setExp(null); }
            }}><Share2 size={16} />{exp !== null ? `Menyiapkan… ${exp}` : 'Bagikan semua (ZIP → WhatsApp)'}</button>
            {cl ? (
              <button className="btn danger" onClick={() => { clStop.current = true; }}>Hentikan pembersihan</button>
            ) : (
              <button className="btn danger" disabled={clCand.length === 0} onClick={async () => {
                if (!(await appConfirm(`Hapus ${clCand.length} salinan media dari perangkat ini (±${formatBytes(clBytes)})? Semuanya tetap aman di cloud dan galeri tetap menampilkan semuanya — bisa disimpan lagi kapan saja. Thumbnail kecil tetap tersimpan supaya galeri tetap cepat.`, { title: 'Bersihkan salinan lokal', danger: true, okLabel: 'Hapus salinan' }))) return;
                clStop.current = false;
                setCl({ done: 0, total: clCand.length, freed: 0 });
                try {
                  const r = await cleanLocalBulk(account.id, (pr) => setCl({ ...pr }), () => clStop.current);
                  toast(r.stopped
                    ? `Dihentikan — ${r.cleaned} salinan dihapus (±${formatBytes(r.freed)} terbebaskan)`
                    : `${r.cleaned} salinan lokal dihapus (±${formatBytes(r.freed)} terbebaskan)`, 'ok', 5000);
                } catch { toast('Gagal membersihkan salinan lokal. Coba lagi.', 'err'); }
                finally { setCl(null); }
              }}>Bersihkan salinan tersinkron{clCand.length > 0 ? ` (${clCand.length} · ±${formatBytes(clBytes)})` : ' (tidak ada)'}</button>
            )}
            {cl && <p className="hint" style={{ flexBasis: '100%' }}>Membersihkan salinan lokal… {cl.done}/{cl.total} (±{formatBytes(cl.freed)} terbebaskan) — aman dihentikan kapan saja; yang sudah bersih tetap bersih.</p>}
          </div>
          <div className="panel">
            <b>Unduh massal ke perangkat — hati-hati</b>
            <p className="hint">Mengunduh SEMUA foto yang ada di cloud tetapi belum tersimpan di perangkat ini, satu per satu. Bisa mencapai puluhan GB dan menghabiskan kuota internet — hanya untuk perangkat penyimpanan cadangan.</p>
            {!dlArmed ? (
              <button className="btn block" disabled={dlAll !== null || !online} onClick={() => setDlArmed(true)}>Tampilkan opsi unduh massal</button>
            ) : dlAll !== null ? (
              <button className="btn danger block" disabled><Download size={16} />Mengunduh… {dlAll}</button>
            ) : (
              <button className="btn danger block" disabled={!online} onClick={downloadAllCloud}>
                <Download size={16} />Unduh semua foto cloud sekarang
              </button>
            )}
          </div>
        </>)}

        {tab === 'network' && (<div className="panel">
          <div className="kv"><span>Koneksi</span><b style={{ color: online ? 'var(--ok)' : 'var(--warn)' }}>{online ? 'Online' : 'Offline'}</b></div>
          <div className="kv"><span>Sesi cloud</span><b>{sync.sessionExpired ? 'Berakhir' : 'Aktif'}</b></div>
          <div className="kv"><span>Sinkronisasi</span><b>{sync.running ? 'Berjalan' : 'Idle'}</b></div>
          <div className="kv"><span>Sinkron terakhir</span><b>{sync.lastSyncAt ? new Date(sync.lastSyncAt).toLocaleTimeString('id-ID') : '—'}</b></div>
          <div className="kv"><span>Foto di cloud</span><b>{syncedCount} dari {total}{total ? ` (${cloudPct}%)` : ''}</b></div>
          {total > 0 && <div className="meter"><div style={{ width: `${cloudPct}%` }} /></div>}
          <div className="kv"><span>Upload tertunda</span><b>{queue}</b></div>
          {sync.upload && (
            <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
              <b>Mengunggah: {sync.upload.filename}</b>
              <div className="meter"><div style={{ width: `${upPct}%` }} /></div>
              <p className="hint">{formatBytes(sync.upload.loaded)} dari {formatBytes(sync.upload.total)}</p>
            </div>
          )}
          {sync.lastError && <p className="err-text">{sync.lastError}</p>}
          {photos.filter((p) => p.lastError && p.state !== 'synced').slice(0, 3).map((p) => <p key={p.id} className="hint">{p.filename || 'Draft'}: {p.lastError}</p>)}
          <button className="btn block" style={{ marginTop: 8 }} onClick={() => { retryAll(); kick(); }}>Sinkronkan sekarang</button>
          <p className="hint">Unggah berjalan saat aplikasi terbuka. Jika aplikasi ditutup, antrean tersimpan dan dilanjutkan saat dibuka lagi.</p>
          {/* R95: REM SINKRONISASI — permintaan staf: stop/perlambat sinkron meski
              online (kuota tipis). Berhenti = nol trafik; antrean aman & lanjut otomatis. */}
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b>Rem sinkronisasi (hemat kuota)<InfoDot title="Rem sinkronisasi" text={'Penuh: perilaku biasa. Sedang: unggahan dibatasi ±96 KB/s — HP tetap lancar dipakai sambil menunggu. Lambat: ±24 KB/s, paling hemat kuota untuk sinyal/kuota tipis. Berhenti: SEMUA unggahan dan tarik data ditahan sampai rem dilepas — foto dan antrean tetap aman di perangkat, tidak ada yang hilang. Pengaturan ini hanya untuk perangkat ini dan langsung berlaku.'} /></b>
            <div className="seg" role="radiogroup" aria-label="Rem sinkronisasi" style={{ marginTop: 8 }}>
              {(Object.keys(SPEED_INFO) as SyncSpeed[]).map((k) => (
                <button key={k} role="radio" aria-checked={speed === k} className={speed === k ? 'sel' : ''}
                  onClick={() => { setSyncSpeed(k); toast(`Rem sinkronisasi: ${SPEED_INFO[k].label}.`, 'info', 3000); }}>{SPEED_INFO[k].label}</button>
              ))}
            </div>
            <p className="hint" style={{ marginTop: 8 }}>{SPEED_INFO[speed].desc}</p>
            {speed === 'berhenti' && queue > 0 && <p className="hint" style={{ color: 'var(--warn)' }}>Antrean {queue} item ditahan — aman di perangkat, lanjut otomatis begitu rem dilepas.</p>}
          </div>
        </div>)}

        {tab === 'device' && (<>
          <div className="panel">
            <b>Kemampuan perangkat ini</b>
            {caps ? (<>
              <CapRow ok={caps.secure} label="HTTPS (diperlukan kamera)" okText="Aktif" badText="Tidak aktif — kamera tak bisa dipakai" />
              <CapRow ok={caps.swActive} label="Mode offline (service worker)" okText="Siap" badText="Belum — buka ulang aplikasi sekali" />
              <CapRow ok={caps.standalone} label="Terpasang di layar utama (PWA)" okText="Sudah" badText="Belum — menu ⋮ → Instal aplikasi" />
              <CapRow ok={caps.opfs} label="Penyimpanan cepat (OPFS)" okText="Didukung" badText="Tidak — memakai cadangan lebih lambat" />
              <CapRow ok={caps.persisted === true} label="Penyimpanan persisten" okText="Aktif" badText={caps.persisted === false ? 'Belum — bisa diminta di tab Penyimpanan' : 'Tidak diketahui'} />
              {caps.usage != null && caps.quota != null && (
                <div className="kv"><span>Ruang browser</span><b>{formatBytes(caps.usage)} / {formatBytes(caps.quota)}</b></div>
              )}
            </>) : <p className="muted">Memeriksa…</p>}
          </div>
          <div className="panel sysinfo">
            <b>Informasi sistem (untuk laporan kendala)<InfoDot title="Informasi sistem" text={'Tekan tombol, lalu tahan & salin hasilnya saat melapor kendala. Uji kamera meminta izin sebentar. Hanya data nyata — chipset & RAM pasti memang tidak dibocorkan browser mana pun (demi keamanan); aplikasi tidak mengarang data.'} /></b>
            <button className="btn block" disabled={sysBusy} onClick={collectSys}>{sysBusy ? 'Mengumpulkan…' : 'Kumpulkan informasi perangkat'}</button>
            {sys && (<>
              <div className="kv"><span>Platform</span><b>{sys.osVersion || sys.platform}</b></div>
              <div className="kv"><span>Peramban</span><b>{sys.browser}</b></div>
              <div className="kv"><span>Merek &amp; model</span><b>{sys.model}</b></div>
              <div className="kv"><span>Arsitektur CPU</span><b>{sys.architecture}</b></div>
              <div className="kv"><span>Chipset</span><b>tidak dapat dibaca dari browser</b></div>
              <div className="kv"><span>Inti CPU (logis)</span><b>{sys.cpuCores ?? 'tidak diketahui'}</b></div>
              <div className="kv"><span>RAM fisik</span><b>{sys.ramGB ? `±${sys.ramGB} GB (perkiraan, dibulatkan browser)` : 'tidak dibocorkan browser'}</b></div>
              <div className="kv"><span>Layar</span><b>{sys.screenLogical} logis · {sys.screenPhysical} fisik · {sys.dpr}×</b></div>
              <div className="kv"><span>Kedalaman kemampuan</span><b>{API_LEVEL_TEXT[sys.apiLevel]}</b></div>
              <p className="fs-section">Kamera</p>
              {sys.cameras.map((c, i) => (
                <div key={i} className="panel" style={{ marginBottom: 8 }}>
                  <b>{c.label}{c.error ? ` — ${c.error}` : ''}</b>
                  {!c.error && (<>
                    <div className="kv"><span>Resolusi dilaporkan</span><b>{c.resolution}</b></div>
                    <div className="kv"><span>Lampu (torch)</span><b>{c.torch ? 'didukung' : 'tidak didukung'}</b></div>
                    <div className="kv"><span>Zoom</span><b>{c.zoom}</b></div>
                    <div className="kv"><span>Fokus</span><b>{c.focus}</b></div>
                    <div className="kv"><span>Frame rate</span><b>{c.fps}</b></div>
                  </>)}
                </div>
              ))}
            </>)}
            <details className="cmp-details">
              <summary>Browser vs aplikasi kamera asli (mengapa fitur bergantung HP)</summary>
              <div style={{ overflowX: 'auto' }}>
                <table className="tbl">
                  <thead><tr><th>Kemampuan</th><th>Aplikasi ini (web)</th><th>Aplikasi asli Android</th></tr></thead>
                  <tbody>
                    <tr><td>Pratinjau kamera langsung</td><td>Bisa</td><td>Bisa</td></tr>
                    <tr><td>Ganti kamera depan/belakang</td><td>Bisa</td><td>Bisa</td></tr>
                    <tr><td>Minta resolusi tinggi</td><td>Bergantung perangkat &amp; browser</td><td>Kontrol lebih rinci</td></tr>
                    <tr><td>Foto resolusi tinggi</td><td>Bisa (ImageCapture)</td><td>Bisa</td></tr>
                    <tr><td>Lampu (torch)</td><td>Perangkat yang mendukung</td><td>Kontrol lebih lengkap</td></tr>
                    <tr><td>Zoom</td><td>Bila API mendukung</td><td>Langsung</td></tr>
                    <tr><td>Autofokus</td><td>Ditangani sistem</td><td>Bisa dikontrol mendalam</td></tr>
                    <tr><td>ISO &amp; kecepatan rana manual</td><td>Tidak tersedia</td><td>Kamera yang mendukung</td></tr>
                    <tr><td>White balance &amp; fokus manual</td><td>Sangat terbatas</td><td>Bila didukung</td></tr>
                    <tr><td>RAW/DNG</td><td>Tidak dapat diandalkan</td><td>Perangkat yang mendukung</td></tr>
                    <tr><td>HDR / mode khusus vendor</td><td>Tidak dijamin</td><td>Bergantung vendor</td></tr>
                  </tbody>
                </table>
              </div>
              <p className="hint">Karena itu tombol seperti lampu/zoom hanya muncul di sebagian HP — aplikasi tidak pernah memunculkan tombol palsu.</p>
            </details>
          </div>
          <div className="panel">
            <b>Uji kamera</b>
            <p className="hint">Menyalakan kamera sebentar untuk membaca kemampuan aslinya (resolusi &amp; lampu), lalu langsung dimatikan.</p>
            <button className="btn block" disabled={camTest.running} onClick={testCamera}>{camTest.running ? 'Menguji…' : 'Uji kamera sekarang'}</button>
            {camTest.error && <p className="err-text">{camTest.error}</p>}
            {!!camTest.width && (<>
              <div className="kv"><span>Resolusi dilaporkan kamera</span><b>{camTest.width}×{camTest.height}</b></div>
              <div className="kv"><span>Lampu (torch)</span><b>{camTest.torch ? 'Didukung' : 'Tidak didukung'}</b></div>
              <div className="kv"><span>Kamera</span><b>{camTest.facing === 'user' ? 'depan' : camTest.facing === 'environment' ? 'belakang' : 'tidak dilaporkan'}</b></div>
            </>)}
          </div>
          <LockPanel />
          <div className="panel">
            <b>Informasi aplikasi</b>
            <div className="kv"><span>Versi aplikasi</span><b>{APP_VERSION}</b></div>
            <div className="kv"><span>Nama perangkat</span><b>{dev.label || '(belum diberi nama)'}</b></div>
            <p className="hint">Saat melapor kendala ke pengelola, cukup kirim tangkapan layar halaman ini.</p>
            {/* R103: "Periksa pembaruan" pindah dari sheet "Lainnya" (menu itu sudah dihapus — pil navigasi 5 tombol). */}
            {upd ? (
              <button className="btn primary block" style={{ marginTop: 8 }} onClick={() => location.reload()}>Muat ulang — pembaruan siap</button>
            ) : (
              <button className="btn block" style={{ marginTop: 8 }} disabled={updBusy} onClick={() => { void doCheckUpdate(); }}>{updBusy ? 'Memeriksa…' : 'Periksa pembaruan'}</button>
            )}
          </div>
        </>)}

        {tab === 'appearance' && (<>
          <div className="field"><label>Tema</label>
            <Seg<Theme> value={settings.theme} options={[['dark', 'Gelap'], ['light', 'Terang'], ['auto', 'Otomatis']]} onChange={(theme) => setSettings({ theme })} />
            <p className="hint">Otomatis mengikuti pengaturan sistem perangkat. Perubahan tema tidak mengganggu foto, nama, atau antrean Anda.</p></div>
          {/* R48: skala tampilan — permintaan staf lapangan titik-2 (huruf & tombol diperbesar) */}
          <div className="panel"><b>Skala tampilan (besar teks &amp; tombol)<InfoDot title="Skala tampilan" text={'Memperbesar atau memperkecil huruf, tombol, dan jarak di seluruh aplikasi sekaligus. Normal = tampilan seperti biasa. Besar cocok untuk mata yang kurang nyaman atau layar kecil di luar ruangan; XL paling besar untuk penyajian/verifikasi di meja. Pilihan tersimpan hanya untuk perangkat ini dan langsung berlaku tanpa perlu memuat ulang.'} /></b>
            <div className="seg" role="radiogroup" aria-label="Skala tampilan" style={{ marginTop: 8 }}>
              {UI_SCALES.map((s) => (
                <button key={s} role="radio" aria-checked={settings.uiScale === s}
                  className={settings.uiScale === s ? 'sel' : ''}
                  onClick={() => setSettings({ uiScale: s })}>
                  {UI_SCALE_META[s].label}
                </button>
              ))}
            </div>
            <p className="hint" style={{ marginTop: 8 }}>
              Aktif: <b>{UI_SCALE_META[settings.uiScale].label}</b> ({Math.round(UI_SCALE_META[settings.uiScale].k * 100)}% dari ukuran normal).
              Berlaku hanya untuk perangkat ini dan langsung terasa di seluruh layar — kamera, galeri, daftar, dan pengaturan.
            </p>
          </div>
          {/* UI1: pintasan halaman admin — khusus perangkat admin (default nonaktif) */}
          <div className="panel"><b>Pintasan halaman Admin</b>
            <p className="hint">Saklar ini menampilkan tombol "Buka Halaman Admin" di bawah (HP/tablet) dan di sidebar (PC) — membuka halaman kelola lembaga di tab terpisah. Perlu nama pengguna &amp; kata sandi admin; staf biasa tidak perlu menyalakan ini. Pilihan tersimpan hanya untuk perangkat ini.</p>
            <label className="list-item" style={{ cursor: 'pointer', marginTop: 6, paddingLeft: 0 }}>
              <input type="checkbox" checked={settings.adminShortcut} onChange={(e) => setSettings({ adminShortcut: e.target.checked })} />
              <span style={{ flex: 1 }}>Tampilkan pintasan Admin</span>
            </label>
            {settings.adminShortcut && <button className="btn block" style={{ marginTop: 8 }} onClick={() => { window.open('/admin', '_blank', 'noopener'); }}><ShieldCheck size={16} />Buka Halaman Admin</button>}
          </div>
          <div className="panel"><b><Smartphone size={15} /> Pasang sebagai aplikasi</b>
            {pwa.standalone ? (
              <p className="hint" style={{ color: 'var(--ok)' }}>Sudah terpasang di layar utama ✓ — aplikasi berjalan layar penuh tanpa bilah browser.</p>
            ) : pwa.ios ? (
              <p className="hint">Di iPhone/iPad: buka lewat Safari → tombol Bagikan → "Tambah ke Layar Utama". Aplikasi lalu terbuka layar penuh seperti aplikasi biasa.</p>
            ) : pwa.canInstall ? (
              <>
                <p className="hint">Pasang di layar utama: dibuka layar penuh, cepat diakses, dan galeri tetap bisa dilihat offline.</p>
                <button className="btn primary" onClick={() => { void installApp(); }}>Pasang sekarang</button>
              </>
            ) : (
              <p className="hint">Buka aplikasi di Chrome/Edge (Android) lalu pilih menu ⋮ → "Instal aplikasi". Di iPhone/iPad: Safari → Bagikan → "Tambah ke Layar Utama".</p>
            )}
          </div>
        </>)}

        {tab === 'account' && (<>
          <div className="panel">
            <div className="kv"><span>Workspace</span><b>{account.name}</b></div>
            <div className="kv"><span>Kode</span><b>{account.code.slice(0, 4)}-{account.code.slice(4)}</b></div>
            <div className="kv"><span>Sesi</span><b>{sync.sessionExpired ? 'Berakhir' : 'Aktif'}</b></div>
          </div>
          {/* R95: GANTI WORKSPACE CEPAT — permintaan staf: kerja di beberapa unit
              (TKIT/SDIT/Pondok) tanpa logout-login. PIN TIDAK PERNAH disimpan —
              hanya kode+nama; PIN workspace tujuan ditanya tiap kali pindah. */}
          <div className="panel"><b>Ganti workspace cepat</b>
            <p className="hint">Pindah ke workspace lain tanpa keluar — cukup masukkan PIN workspace tujuan sekali. Antrean unggahan workspace ini aman dan otomatis lanjut saat Anda kembali.</p>
            {(() => {
              const others = wsList.filter((w) => w.code !== account.code);
              if (!others.length) return <p className="hint">Belum ada workspace lain terdaftar di HP ini. Tambahkan kodenya di bawah — atau masuk sekali dari halaman login agar tercatat otomatis.</p>;
              return (<>
                {others.map((w) => (
                  <div className="kv" key={w.code} style={{ alignItems: 'center', padding: '6px 0' }}>
                    <span>{w.name || 'Workspace'} <span className="muted">· {w.code.slice(0, 4)}-{w.code.slice(4)}</span></span>
                    <span className="row" style={{ gap: 6, flex: 'none' }}>
                      <button className="btn" disabled={!!sync.upload} onClick={() => { setWsPick(w); setWsPin(''); setWsErr(''); }}>Pindah</button>
                      <button className="btn" aria-label={'Hapus ' + w.code + ' dari daftar'} onClick={() => { forgetWs(w.code); setWsList(listSavedWs()); }}>✕</button>
                    </span>
                  </div>
                ))}
              </>);
            })()}
            {sync.upload && <p className="hint" style={{ color: 'var(--warn)' }}>Sedang mengunggah {sync.upload.filename} — tunggu selesai (atau rem Berhenti dulu di tab Jaringan) sebelum pindah, supaya berkas workspace ini tidak tertahan.</p>}
            <div className="row" style={{ marginTop: 8 }}>
              <input className="input" style={{ flex: 1 }} value={wsAdd} autoCapitalize="characters" onChange={(e) => setWsAdd(e.target.value.toUpperCase())} placeholder="Kode workspace lain (cth: ABCD1234)" />
              <button className="btn" onClick={() => { if (!normWsCode(wsAdd)) { toast('Kode workspace tidak valid.', 'err'); return; } addWsByCode(wsAdd); setWsList(listSavedWs()); setWsAdd(''); toast('Workspace ditambahkan ke daftar.', 'ok', 3000); }}>Tambah</button>
            </div>
            {wsPick && (
              <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
                <b>Pindah ke {wsPick.name || wsPick.code}</b>
                <div className="field" style={{ marginTop: 8 }}><label>PIN workspace {wsPick.code.slice(0, 4)}-{wsPick.code.slice(4)}</label>
                  <input className="input pin" type="password" inputMode="numeric" value={wsPin} autoFocus onChange={(e) => setWsPin(digits(e.target.value))} onKeyDown={(e) => e.key === 'Enter' && void doSwitchWs()} /></div>
                {wsErr && <p className="err-text" role="alert">{wsErr}</p>}
                <div className="row">
                  <button className="btn primary" style={{ flex: 1 }} disabled={wsBusy || wsPin.length !== 6} onClick={() => { void doSwitchWs(); }}>{wsBusy ? 'Memproses…' : 'Pindah sekarang'}</button>
                  <button className="btn" style={{ flex: 1 }} disabled={wsBusy} onClick={() => { setWsPick(null); setWsPin(''); setWsErr(''); }}>Batal</button>
                </div>
                <p className="hint">Foto workspace lama tetap tersimpan di HP ini dan terlihat lagi saat Anda kembali.</p>
              </div>
            )}
          </div>
          <div className="panel"><b>Ubah PIN</b>
            <div className="field" style={{ marginTop: 8 }}><label>PIN saat ini</label><input className="input pin" type="password" inputMode="numeric" value={pins.cur} onChange={(e) => setPins({ ...pins, cur: digits(e.target.value) })} /></div>
            <div className="field"><label>PIN baru</label><input className="input pin" type="password" inputMode="numeric" value={pins.next} onChange={(e) => setPins({ ...pins, next: digits(e.target.value) })} /></div>
            {pins.msg && <p className="hint">{pins.msg}</p>}
            <button className="btn block" disabled={pins.cur.length !== 6 || pins.next.length !== 6} onClick={async () => {
              try { await api.changePin({ currentPin: pins.cur, newPin: pins.next }); setPins({ cur: '', next: '', msg: 'PIN diubah. Sesi di perangkat lain dikeluarkan.' }); }
              catch (e: any) { setPins({ ...pins, msg: e.message }); }
            }}>Simpan PIN baru</button>
          </div>
          <div className="panel"><b>Privasi &amp; penyimpanan<InfoDot title="Privasi & penyimpanan" text={'Foto disimpan di perangkat ini (penyimpanan browser) dan dicadangkan ke server lembaga melalui HTTPS. Foto tidak publik, tidak ada pengenalan wajah, tidak ada analitik pihak ketiga. Data tidak dienkripsi end-to-end: operator server dapat mengakses data. Lokasi (GPS/EXIF) tidak disertakan. Setiap foto mencatat identitas perangkat pengambil (untuk administrasi internal). Penghapusan foto dari aplikasi menghapus objek cloud dan mengembalikan kuota.'} /></b>
            <p className="hint">Foto tidak publik, tanpa pengenalan wajah, tanpa analitik pihak ketiga — rincian lengkap di balik ikon i.</p>
          </div>
          <button className="btn danger block" onClick={() => { void (async () => { if (await appConfirm('Keluar? Foto yang belum terunggah tetap tersimpan di perangkat dan akan terlihat lagi setelah Anda masuk ke workspace yang sama.', { title: 'Keluar', okLabel: 'Keluar' })) logout(); })(); }}>Keluar</button>
        </>)}
      </div>
    </div>
  );
}

// R43: panel kunci layar (tab Perangkat) — PIN 6 digit per perangkat + sidik
// jari WebAuthn (fallback PIN). Berbeda dari PIN workspace: kunci ini lokal,
// melindungi sesi terbuka saat HP hilang/dipinjam; server tetap dilindungi
// PIN workspace + keluarkan perangkat (R42).
function LockPanel() {
  const [cfg, setCfg] = useState(loadLock);
  const refresh = () => setCfg(loadLock());
  const [waOk, setWaOk] = useState<boolean | null>(null);
  useEffect(() => {
    let ok = true;
    webauthnSupported().then((v) => { if (ok) setWaOk(v); }).catch(() => { if (ok) setWaOk(false); });
    return () => { ok = false; };
  }, []);
  const [flow, setFlow] = useState<null | { kind: 'on' | 'change' | 'off'; cur: string; p1: string; p2: string }>(null);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');
  const digits = (v: string) => v.replace(/\D/g, '').slice(0, 6);
  const setF = (p: Partial<{ cur: string; p1: string; p2: string }>) => setFlow((f) => (f ? { ...f, ...p } : f));

  async function submitFlow() {
    if (!flow || busy) return;
    setErr('');
    const { kind, cur, p1, p2 } = flow;
    if (kind === 'on') {
      if (p1.length !== 6 || p2.length !== 6) return setErr('PIN harus 6 digit.');
      if (p1 !== p2) return setErr('Ulangi PIN tidak cocok.');
      setBusy(true);
      await setLockPin(p1);
      setLockOn(true);
      setBusy(false); setFlow(null); refresh();
      toast('Kunci layar aktif untuk perangkat ini.', 'ok');
    } else if (kind === 'change') {
      if (cur.length !== 6 || p1.length !== 6 || p2.length !== 6) return setErr('PIN harus 6 digit.');
      if (p1 !== p2) return setErr('PIN baru dan ulanginya tidak cocok.');
      if (p1 === cur) return setErr('PIN baru tidak boleh sama dengan PIN lama.');
      setBusy(true);
      if (!(await verifyPin(cfg, cur))) { setBusy(false); return setErr('PIN lama salah — kunci tetap PIN lama.'); }
      await setLockPin(p1);
      setBusy(false); setFlow(null); refresh();
      toast('PIN kunci layar diganti.', 'ok');
    } else {
      if (cur.length !== 6) return setErr('Masukkan PIN kunci layar saat ini.');
      setBusy(true);
      const off = await disableLock(cur);
      setBusy(false);
      if (!off) return setErr('PIN salah — kunci tetap aktif.');
      setFlow(null); refresh();
      toast('Kunci layar dimatikan.', 'info');
    }
  }

  async function regFp() {
    setErr('');
    try {
      const id = await registerFingerprint();
      registerCred(id); refresh();
      toast('Sidik jari terdaftar untuk kunci layar perangkat ini.', 'ok');
    } catch (e) {
      toast(e instanceof Error ? e.message : 'Pendaftaran sidik jari gagal.', 'err');
    }
  }

  return (
    <div className="panel">
      <b>Kunci layar (proteksi perangkat)<InfoDot title="Kunci layar" text={'PIN khusus perangkat ini di atas sesi yang sedang terbuka — berguna saat HP hilang atau dipinjam orang. Bisa juga dibuka dengan sidik jari (WebAuthn) bila didukung. Berbeda dari PIN workspace dan tidak diketahui server; kombinasi dengan tombol Perangkat milik admin (keluarkan sesi jarak jauh) membuat HP hilang tetap aman.'} /></b>
      <div className="kv"><span>Status</span><b>{cfg.on ? 'Aktif' : 'Tidak aktif'}</b></div>
      {!cfg.on && !flow && (<>
        <p className="hint">Lindungi sesi terbuka di HP ini: terkunci saat aplikasi dibuka kembali atau dibiarkan sesuai aturan, dibuka dengan PIN atau sidik jari.</p>
        <button className="btn block" onClick={() => { setErr(''); setFlow({ kind: 'on', cur: '', p1: '', p2: '' }); }}>Aktifkan kunci layar</button>
      </>)}
      {cfg.on && !flow && (<>
        <div className="kv"><span>PIN kunci layar</span><b>6 digit (hash di perangkat ini)</b></div>
        <div className="kv"><span>Sidik jari</span><b>{waOk === null ? 'Memeriksa…' : waOk ? (cfg.credId ? 'Terdaftar' : 'Didukung — belum terdaftar') : 'Tidak didukung perangkat ini'}</b></div>
        {waOk === true && !cfg.credId && <button className="btn block" onClick={() => { void regFp(); }}>Daftarkan sidik jari</button>}
        {waOk === true && !!cfg.credId && <button className="btn block" onClick={() => { clearCred(); refresh(); toast('Sidik jari dihapus dari kunci layar.', 'info'); }}>Hapus sidik jari</button>}
        {waOk === false && <p className="hint">Sidik jari tidak didukung peramban/perangkat ini — PIN tetap melindungi.</p>}
        <div className="row wrap" style={{ marginTop: 8 }}>
          <button className="btn" onClick={() => { setErr(''); setFlow({ kind: 'change', cur: '', p1: '', p2: '' }); }}>Ganti PIN</button>
          <button className="btn danger" onClick={() => { setErr(''); setFlow({ kind: 'off', cur: '', p1: '', p2: '' }); }}>Matikan kunci layar</button>
        </div>
        <div style={{ marginTop: 10 }}>
          <label className="hint" style={{ display: 'block', marginBottom: 6 }}>Otomatis terkunci setelah:</label>
          <div className="seg">
            {AUTO_OPTS.map(([ms, lab]) => (
              <button key={ms} className={cfg.autoMs === ms ? 'sel' : ''} onClick={() => { setLockAuto(ms); refresh(); }}>{lab}</button>
            ))}
          </div>
          <p className="hint">"Saat dibuka" = setiap aplikasi dibuka lagi langsung terkunci; tidak terkunci sendiri saat dipakai terus.</p>
        </div>
      </>)}
      {flow && (<>
        {flow.kind !== 'on' && (
          <div className="field" style={{ marginTop: 8 }}><label>{flow.kind === 'change' ? 'PIN lama' : 'PIN kunci layar saat ini'}</label>
            <input className="input pin" type="password" inputMode="numeric" value={flow.cur} onChange={(e) => setF({ cur: digits(e.target.value) })} /></div>
        )}
        {flow.kind !== 'off' && (<>
          <div className="field"><label>{flow.kind === 'on' ? 'PIN kunci layar (6 digit)' : 'PIN baru (6 digit)'}</label>
            <input className="input pin" type="password" inputMode="numeric" autoComplete="new-password" value={flow.p1} onChange={(e) => setF({ p1: digits(e.target.value) })} /></div>
          <div className="field"><label>Ulangi PIN</label>
            <input className="input pin" type="password" inputMode="numeric" autoComplete="new-password" value={flow.p2} onChange={(e) => setF({ p2: digits(e.target.value) })} /></div>
        </>)}
        {err && <p className="err-text" role="alert">{err}</p>}
        <div className="row">
          <button className="btn primary" style={{ flex: 1 }} disabled={busy} onClick={() => { void submitFlow(); }}>{busy ? 'Memproses…' : flow.kind === 'on' ? 'Aktifkan' : flow.kind === 'change' ? 'Simpan PIN baru' : 'Matikan'}</button>
          <button className="btn" style={{ flex: 1 }} disabled={busy} onClick={() => { setFlow(null); setErr(''); }}>Batal</button>
        </div>
        {flow.kind === 'on' && <p className="hint">Setelah aktif, atur "Otomatis terkunci" sesuai kebiasaan kerja (pilih 1 menit bila HP sering ditinggal sebentar).</p>}
      </>)}
    </div>
  );
}
