import { useCallback, useEffect, useState } from 'react';
import { formatBytes } from '../../shared/quota';
import { useAppName } from '../lib/branding';
import { TIER_INFO, VIDEO_PROFILES, VIDEO_PROFILE_INFO, type VideoProfile } from '../lib/compression';
// R40: estimasi MB/menit ladder video per profil+tier (tabel admin)
import { videoMbPerMin, videoSpec, COMPRESSION_TIERS } from '../lib/compression';
// R51: ekspor CSV laporan (workspace + percobaan masuk)
import { workspaceCsvRows, loginCsvRows, downloadCsv, csvFilename, type CsvLoginRow } from '../lib/csv';
// R90: ekspor XLSX asli (berdampingan dengan CSV) — pembangun murni di lib/xlsx
import { downloadXlsx, xlsxFilename } from '../lib/xlsx';
// UI1: ikon lucide untuk tab navigasi & kartu dasbor admin
// R93: +GraduationCap untuk tab SMART (integrasi data sekolah per workspace)
import { Briefcase, GraduationCap, HardDrive, Images, KeyRound, LayoutDashboard, Palette, School, ShieldCheck, Smartphone } from 'lucide-react';
// R64: super admin — media lintas workspace (tab Media; hanya akun super)
import { adminContentUrl, adminThumbUrl, crossCopySummary, folderPathLabel, mediaKindLabel, parseSuperSession, selectedBytes, type AdminFolder, type AdminPhoto } from '../lib/superadmin';

interface Ws {
  id: string; code: string; name: string; status: 'active' | 'locked';
  quotaBytes: number; usedBytes: number; reservedBytes: number; photoCount: number; starredCount: number; createdAt: number; // R51: + starredCount utk dasbor/CSV
  compression: string;
  videoProfile: VideoProfile; // R40: batas atas profil video utk perangkat staf workspace ini
}

// R42: label ramah utk jenis peristiwa audit (jenis tak dikenal ditampilkan apa adanya)
const AUDIT_LABEL: Record<string, string> = {
  login: 'Masuk staf', login_fail: 'Gagal masuk staf', activate: 'Aktivasi workspace', activate_fail: 'Gagal aktivasi',
  change_pin: 'Ganti PIN', photo_delete: 'Hapus foto', folder_create: 'Buat folder', folder_delete: 'Hapus folder',
  folder_rename: 'Ubah nama folder', folder_note: 'Ubah catatan folder', // R59 (folder_rename ikut dilengkapi — sudah ada sejak R22)
  photos_move: 'Pindahkan foto', photos_copy: 'Salin foto', admin_login: 'Masuk admin', admin_login_fail: 'Gagal masuk admin',
  admin_create_workspace: 'Buat workspace', admin_lock: 'Kunci workspace', admin_unlock: 'Buka kunci workspace',
  admin_quota: 'Ubah kuota', admin_compression: 'Ubah kompresi media', admin_video_profile: 'Ubah profil video',
  admin_reset_pin: 'Reset PIN', admin_maintenance: 'Pemeliharaan penyimpanan', admin_branding_name: 'Ubah nama aplikasi',
  admin_branding_icon: 'Ganti ikon aplikasi', admin_kick_device: 'Keluarkan perangkat', admin_kick_all: 'Keluarkan semua perangkat',
  admin_device_projects: 'Atur project perangkat', // R44
  admin_capture_policy: 'Atur delegasi capture', // R49
  admin_ban_device: 'Blokir perangkat total', admin_unban_device: 'Buka blokir perangkat', // R51 #3
  login_banned: 'Masuk ditolak (perangkat diblokir)', activate_banned: 'Aktivasi ditolak (perangkat diblokir)', // R51 #3
  admin_cross_copy: 'Salin lintas workspace (super admin)', // R64
};

interface DevRow { sid: string; device: string; deviceId: string; lastSeen: number; createdAt: number; expiresAt: number; limited: number; policy: string } // R42 + R44 (deviceId & jumlah penetapan project; -1 = perangkat lama tanpa id) + R49 (delegasi capture ''|foto|video|blokir)

interface BanRow { deviceId: string; device: string; reason: string; createdAt: number; bannedBy: string } // R51 #3: perangkat diblokir total
interface LlRow extends CsvLoginRow { id: number; deviceId: string } // R51 #3: barisan laporan percobaan masuk
interface Dash { workspaces: { total: number; active: number; locked: number }; storage: { quotaBytes: number; usedBytes: number; reservedBytes: number }; photos: { total: number; starred: number }; devices24h: number; logins24h: { total: number; failed: number } } // R51 #2: dasbor lembaga

// R49: label ramah delegasi capture utk panel perangkat
const POLICY_LABEL: Record<string, string> = { '': 'Bebas (foto + video)', foto: 'Foto saja', video: 'Video saja', blokir: 'Blokir capture' };
interface EvtRow { id: number; type: string; at: number; detail: string | null; code: string | null; name: string | null } // R42
interface ProjRow { id: string; name: string; type: string } // R44: project workspace utk panel penetapan per perangkat
const DP_TYPE_LABEL: Record<string, string> = { per_anak: 'Per anak', per_anak_catatan: 'Per anak + catatan', umum: 'Umum' }; // R44

async function call(method: string, path: string, body?: unknown) {
  const res = await fetch(path, {
    method,
    headers: body !== undefined ? { 'content-type': 'application/json' } : undefined,
    body: body !== undefined ? JSON.stringify(body) : undefined,
    credentials: 'same-origin',
  });
  const data = await res.json().catch(() => null);
  if (!res.ok) {
    const e: any = new Error(data?.error?.message ?? `Gagal (${res.status})`);
    e.status = res.status;
    throw e;
  }
  return data;
}

// UI1: halaman admin ber-TAB — dulu satu kolom panjang tak berujung (semua panel
// menumpuk). Kini 4 kelompok: Ringkasan / Workspace / Keamanan / Tampilan & Sistem.
// Tab aktif diingat di sessionStorage (refresh tetap di tab itu); pembungkus fragmen
// per-tab dipasang TANPA memindahkan isi panel — urutan fisik kode tetap.
type AdmTab = 'ringkasan' | 'workspace' | 'smart' | 'keamanan' | 'tampilan' | 'media'; // R64: +media (super admin); R93: +smart (integrasi SMART per workspace)
const ADM_TABS: Array<[AdmTab, string, typeof LayoutDashboard]> = [
  ['ringkasan', 'Ringkasan', LayoutDashboard],
  ['workspace', 'Workspace', Briefcase],
  ['smart', 'SMART', GraduationCap], // R93: tautkan workspace ke API SMART (semua admin)
  ['keamanan', 'Keamanan', ShieldCheck],
  ['tampilan', 'Tampilan & Sistem', Palette],
  ['media', 'Media', Images], // R64: hanya super admin (disaring saat render)
];
function loadAdmTab(): AdmTab {
  // R93: /smart lama kini dialihkan ke /admin#smart — buka tab itu langsung
  try { if (typeof location !== 'undefined' && location.hash === '#smart') return 'smart'; } catch { /* abaikan */ }
  try {
    const v = sessionStorage.getItem('sl.adm.tab');
    if (v === 'ringkasan' || v === 'workspace' || v === 'smart' || v === 'keamanan' || v === 'tampilan' || v === 'media') return v;
  } catch { /* sessionStorage tak tersedia — bawaan */ }
  return 'ringkasan';
}

export function AdminApp() {
  const appName = useAppName();
  const [tab, setTab] = useState<AdmTab>(loadAdmTab);
  const goTab = (t: AdmTab) => { setTab(t); try { sessionStorage.setItem('sl.adm.tab', t); } catch { /* simpan gagal — abaikan */ } };
  const [admin, setAdmin] = useState<string | null>(null);
  const [booting, setBooting] = useState(true);
  const [wss, setWss] = useState<Ws[]>([]);
  const [err, setErr] = useState('');
  const [ok, setOk] = useState('');
  const [busy, setBusy] = useState(false);

  const [u, setU] = useState('');
  const [p, setP] = useState('');

  const [nName, setNName] = useState('');
  const [nPin, setNPin] = useState('');
  const [nGb, setNGb] = useState('40');
  const [created, setCreated] = useState<{ code: string; pin: string; name: string } | null>(null);

  const [edit, setEdit] = useState<{ id: string; kind: 'pin' | 'quota'; value: string } | null>(null);

  // R42: proteksi perangkat - daftar perangkat masuk (sesi aktif) + keluarkan
  const [devWs, setDevWs] = useState<Ws | null>(null);
  const [devs, setDevs] = useState<DevRow[]>([]);
  const [devBusy, setDevBusy] = useState(false);
  // R44: project per perangkat - panel penetapan
  const [devProj, setDevProj] = useState<{ ws: Ws; dev: DevRow } | null>(null);
  const [dpProjects, setDpProjects] = useState<ProjRow[]>([]);
  const [dpAssigned, setDpAssigned] = useState<Set<string>>(new Set());
  const [dpBusy, setDpBusy] = useState(false);
  // R49: delegasi capture per perangkat - panel pilihan
  const [devPol, setDevPol] = useState<{ ws: Ws; dev: DevRow } | null>(null);
  const [polBusy, setPolBusy] = useState(false);
  // R42: penampil log aktivitas (audit)
  const [evts, setEvts] = useState<EvtRow[]>([]);
  const [evMore, setEvMore] = useState(false);
  const [evBusy, setEvBusy] = useState(false);
  // R51 #2: dasbor lembaga + R51 #3: blokir total + laporan percobaan masuk
  const [dash, setDash] = useState<Dash | null>(null);
  const [bans, setBans] = useState<BanRow[]>([]);
  const [banBusy, setBanBusy] = useState(false);
  const [lls, setLls] = useState<LlRow[]>([]);
  const [llMore, setLlMore] = useState(false);
  const [llFailOnly, setLlFailOnly] = useState(false);
  const [llBusy, setLlBusy] = useState(false);
  const [ll24h, setLl24h] = useState<{ total: number; failed: number } | null>(null);

  const [maintBusy, setMaintBusy] = useState(false);
  const [maint, setMaint] = useState<any>(null);

  // branding (nama & ikon aplikasi)
  const [bName, setBName] = useState('');
  const [bBusy, setBBusy] = useState(false);
  const [iconV, setIconV] = useState(1);

  // status sistem & pemulihan (Rilis D)
  const [sys, setSys] = useState<any>(null);
  const [sysBusy, setSysBusy] = useState(false);

  // R64: super admin — media lintas workspace (hanya akun super)
  const [isSuper, setIsSuper] = useState(false);
  const [mWsId, setMWsId] = useState(''); // workspace sumber yang dibuka
  const [mFolder, setMFolder] = useState(''); // '' semua · 'root' akar · uuid folder
  const [mFolders, setMFolders] = useState<AdminFolder[]>([]); // folder sumber (filter)
  const [mPhotos, setMPhotos] = useState<AdminPhoto[]>([]);
  const [mMore, setMMore] = useState(false);
  const [mBusy, setMBusy] = useState(false);
  const [mSel, setMSel] = useState<Set<string>>(new Set());
  const [mDetail, setMDetail] = useState<AdminPhoto | null>(null);
  const [copyOpen, setCopyOpen] = useState(false);
  const [copyDst, setCopyDst] = useState('');
  const [copyFolders, setCopyFolders] = useState<AdminFolder[]>([]); // folder workspace TUJUAN
  const [copyFolder, setCopyFolder] = useState('');
  const [copyBusy, setCopyBusy] = useState(false);

  useEffect(() => {
    call('GET', '/api/admin/session')
      .then((r) => { const s = parseSuperSession(r); setAdmin(s.username || null); setIsSuper(s.superAdmin); }) // R64: +super (tab Media)
      .catch(() => { setAdmin(null); setIsSuper(false); })
      .finally(() => setBooting(false));
  }, []);

  useEffect(() => {
    if (admin) call('GET', '/api/branding').then((b) => { setBName(b.appName); setIconV(Number(b.version) || 1); }).catch(() => {});
  }, [admin]);

  const refresh = useCallback(async () => {
    try { setWss((await call('GET', '/api/admin/workspaces')).workspaces); }
    catch (e: any) { setErr(e.message); }
  }, []);
  useEffect(() => { if (admin) void refresh(); }, [admin, refresh]);

  // Status sistem: dimuat saat login + segar tiap 30 detik.
  const loadSys = useCallback(async () => {
    try { setSys(await call('GET', '/api/admin/system')); } catch { /* diam */ }
  }, []);
  useEffect(() => {
    if (!admin) return;
    void loadSys();
    const t = setInterval(() => void loadSys(), 30_000);
    return () => clearInterval(t);
  }, [admin, loadSys]);

  // R42: muat halaman pertama log aktivitas saat admin masuk
  useEffect(() => { if (admin) void loadAudit(false); }, [admin]);

  // R51 #2: dasbor lembaga
  const loadDash = useCallback(async () => {
    try { setDash(await call('GET', '/api/admin/dashboard')); } catch { /* diam - kartu tetap kosong */ }
  }, []);
  // R51 #3: daftar perangkat diblokir total
  const loadBans = useCallback(async () => {
    try { setBans((await call('GET', '/api/admin/device-bans')).bans ?? []); } catch { /* diam */ }
  }, []);
  // R51 #3: laporan percobaan masuk (kursor; filter gagal eksplisit supaya toggle tidak balapan dgn state)
  const loadLogins = useCallback(async (more: boolean, failOnly?: boolean) => {
    const fo = failOnly ?? llFailOnly;
    setLlBusy(true);
    try {
      const q = new URLSearchParams();
      if (more && lls.length) q.set('before', String(lls[lls.length - 1].id));
      if (fo) q.set('fail', '1');
      const qs = q.toString();
      const r = await call('GET', '/api/admin/login-log' + (qs ? `?${qs}` : ''));
      setLls((prev) => (more ? [...prev, ...(r.logins ?? [])] : (r.logins ?? [])));
      setLlMore(!!r.hasMore);
      setLl24h(r.last24h ?? null);
    } catch (e: any) { setErr(e?.message ?? 'Gagal.'); if (e?.status === 401) setAdmin(null); }
    finally { setLlBusy(false); }
  }, [lls, llFailOnly]);
  // R51: muat dasbor + blokir + laporan masuk saat admin masuk
  useEffect(() => { if (admin) { void loadDash(); void loadBans(); void loadLogins(false); } }, [admin]); // eslint-disable-line react-hooks/exhaustive-deps

  const fail = (e: any) => { setErr(e?.message ?? 'Gagal.'); if (e?.status === 401) setAdmin(null); };
  const done = (msg: string) => { setErr(''); setOk(msg); };

  async function login() {
    setErr(''); setBusy(true);
    try { const r = await call('POST', '/api/admin/login', { username: u, password: p }); setAdmin(r.admin.username); setIsSuper(parseSuperSession(r).superAdmin); setP(''); } // R64: +super
    catch (e: any) { setErr(e.message); }
    finally { setBusy(false); }
  }
  async function logout() {
    await call('POST', '/api/admin/logout', {}).catch(() => {});
    setAdmin(null); setWss([]); setIsSuper(false); setMWsId(''); setMPhotos([]); setMSel(new Set()); setMDetail(null); setCopyOpen(false); // R64: bersihkan state media
  }
  async function createWs() {
    setErr(''); setOk(''); setBusy(true);
    try {
      const gb = Number(nGb) || 1;
      const r = await call('POST', '/api/admin/workspaces', {
        name: nName.trim(),
        ...(nPin.length === 6 ? { pin: nPin } : {}),
        quotaBytes: Math.round(gb * 1_000_000_000),
      });
      setCreated({ code: r.workspace.code, pin: r.workspace.pin, name: r.workspace.name });
      setNName(''); setNPin('');
      await refresh();
    } catch (e: any) { fail(e); }
    finally { setBusy(false); }
  }
  async function toggleLock(w: Ws) {
    const lock = w.status === 'active';
    if (!confirm(lock
      ? `Kunci workspace "${w.name}"?\nSemua perangkat staf langsung dikeluarkan dan tidak bisa masuk sampai dibuka.`
      : `Buka kunci workspace "${w.name}"?`)) return;
    setErr(''); setOk(''); setBusy(true);
    try {
      await call('PATCH', `/api/admin/workspaces/${w.id}`, { status: lock ? 'locked' : 'active' });
      done(lock ? `Workspace "${w.name}" dikunci.` : `Workspace "${w.name}" dibuka kembali.`);
      await refresh();
    } catch (e: any) { fail(e); }
    finally { setBusy(false); }
  }
  async function resetPin() {
    if (!edit) return;
    setErr(''); setOk(''); setBusy(true);
    try {
      await call('POST', `/api/admin/workspaces/${edit.id}/reset-pin`, { newPin: edit.value });
      done('PIN baru tersimpan. Semua perangkat staf harus masuk ulang.');
      setEdit(null);
      await refresh();
    } catch (e: any) { fail(e); }
    finally { setBusy(false); }
  }
  async function saveQuota() {
    if (!edit) return;
    setErr(''); setOk(''); setBusy(true);
    try {
      await call('PATCH', `/api/admin/workspaces/${edit.id}`, { quotaBytes: Math.round(Number(edit.value) * 1_000_000_000) });
      done('Kuota diubah.');
      setEdit(null);
      await refresh();
    } catch (e: any) { fail(e); }
    finally { setBusy(false); }
  }
  async function runMaintenance() {
    if (!confirm('Jalankan pemeliharaan penyimpanan?\nBerkas yang masih terpakai tidak akan disentuh — hanya berkas yatim (lebih dari 1 jam tanpa catatan) yang dihapus.')) return;
    setErr(''); setOk(''); setMaintBusy(true); setMaint(null);
    try {
      const r = await call('POST', '/api/admin/maintenance');
      setMaint(r);
      done(`Pemeliharaan selesai: ${r.orphanPhotosDeleted} berkas yatim & ${r.orphanThumbsDeleted} thumbnail yatim dihapus.`);
      await refresh();
    } catch (e: any) { fail(e); }
    finally { setMaintBusy(false); }
  }

  // ---- Rilis D: pulihkan berkas darurat sekarang ----
  async function saveCompression(id: string, v: string) {
    setErr(''); setOk(''); setBusy(true);
    try {
      await call('PATCH', `/api/admin/workspaces/${id}`, { compressionLevel: v });
      done('Tingkat kompresi disimpan — berlaku di perangkat staf setelah aplikasi dibuka ulang.');
      await refresh();
    } catch (e: any) { fail(e); }
    finally { setBusy(false); }
  }

  // R40: profil kompresi video (batas atas perangkat staf) per workspace
  async function saveVideoProfile(id: string, v: string) {
    setErr(''); setOk(''); setBusy(true);
    try {
      await call('PATCH', `/api/admin/workspaces/${id}`, { videoProfile: v });
      done(`Profil video disimpan (${v.toUpperCase()}) — perangkat staf workspace ini tidak dapat memilih profil di atasnya. Berlaku setelah aplikasi dibuka ulang.`);
      await refresh();
    } catch (e: any) { fail(e); }
    finally { setBusy(false); }
  }
  async function runRecoveryAdmin() {
    setSysBusy(true); setErr(''); setOk('');
    try {
      const r = await call('POST', '/api/admin/recovery');
      if (r.note) {
        const notes: Record<string, string> = {
          'sudah berjalan': 'Pemulihan sedang berjalan di latar.',
          'gudang belum sehat': 'Server lembaga belum terjangkau — pemulihan menunggu server hidup.',
          'jeda 5 menit': 'Baru saja dijalankan — tunggu sebentar.',
        };
        setOk(notes[r.note] ?? r.note);
      } else {
        setOk(`Pemulihan selesai: ${r.done} berkas pulang ke server lembaga${r.failed ? `, ${r.failed} gagal (akan dicoba lagi)` : ''}${r.remaining > 0 ? `, tersisa ${r.remaining}` : ''}.`);
      }
      await loadSys();
    } catch (e: any) { fail(e); }
    finally { setSysBusy(false); }
  }

  // ---- R64: media lintas workspace (super admin) ----
  const M_LIMIT = 60;
  async function queryMedia(wsId: string, folder: string, replace: boolean) {
    setMBusy(true); setErr('');
    try {
      const q = new URLSearchParams({ limit: String(M_LIMIT), offset: String(replace ? 0 : mPhotos.length) });
      if (folder) q.set('folder', folder);
      const r = await call('GET', `/api/admin/workspaces/${wsId}/photos?${q.toString()}`);
      setMPhotos((prev) => (replace ? (r.photos ?? []) : [...prev, ...(r.photos ?? [])]));
      setMMore(!!r.hasMore);
    } catch (e: any) { fail(e); }
    finally { setMBusy(false); }
  }
  async function loadMediaFolders(id: string, forCopy: boolean) {
    try {
      const r = await call('GET', `/api/admin/workspaces/${id}/folders`);
      if (forCopy) setCopyFolders(r.folders ?? []); else setMFolders(r.folders ?? []);
    } catch { /* diam — daftar folder opsional */ }
  }
  function openMediaWs(id: string) {
    setMWsId(id); setMFolder(''); setMFolders([]); setMPhotos([]); setMMore(false); setMSel(new Set()); setMDetail(null); setCopyOpen(false);
    if (id) { void queryMedia(id, '', true); void loadMediaFolders(id, false); }
  }
  function changeMediaFolder(f: string) {
    setMFolder(f); setMSel(new Set()); setMDetail(null);
    if (mWsId) void queryMedia(mWsId, f, true);
  }
  function toggleMSel(id: string) {
    setMSel((s) => { const n = new Set(s); if (n.has(id)) n.delete(id); else n.add(id); return n; });
  }
  async function changeCopyDst(id: string) {
    setCopyDst(id); setCopyFolder(''); setCopyFolders([]);
    if (id) void loadMediaFolders(id, true);
  }
  async function doCrossCopy() {
    if (!mWsId || !copyDst || mSel.size === 0) return;
    const dst = wss.find((w) => w.id === copyDst);
    if (!confirm(`Salin ${mSel.size} berkas ke workspace "${dst?.name ?? 'tujuan'}"?\n\nBerkas FISIK baru dibuat di workspace tujuan (kuota tujuan yang terpakai) — sumber tidak berubah. Semua metadata ikut.`)) return;
    setErr(''); setOk(''); setCopyBusy(true);
    try {
      const r = await call('POST', '/api/admin/cross-copy', {
        sourceWorkspaceId: mWsId,
        photoIds: [...mSel],
        targetWorkspaceId: copyDst,
        ...(copyFolder ? { targetFolderId: copyFolder } : {}),
      });
      done(crossCopySummary(r, dst?.name ?? 'workspace tujuan'));
      setCopyOpen(false); setMSel(new Set()); setMDetail(null);
      await refresh(); // usedBytes workspace tujuan berubah
      if (copyDst === mWsId) void queryMedia(mWsId, mFolder, true); // salin ke ws yang sedang dibuka
    } catch (e: any) { fail(e); }
    finally { setCopyBusy(false); }
  }

  // ---- R42: perangkat masuk (sesi aktif) + keluarkan ----
  async function loadDevices(w: Ws) {
    goTab('workspace'); setDevWs(w); setDevs([]); setDevBusy(true);
    try { setDevs((await call('GET', `/api/admin/workspaces/${w.id}/devices`)).devices); }
    catch (e: any) { fail(e); }
    finally { setDevBusy(false); }
  }
  async function kickDevice(w: Ws, d: DevRow) {
    const lbl = d.device || 'perangkat tanpa nama';
    if (!confirm(`Keluarkan perangkat "${lbl}" dari workspace "${w.name}"?\nSesi di perangkat itu langsung berakhir; staf di sana harus masuk ulang.`)) return;
    setErr(''); setOk(''); setDevBusy(true);
    try {
      await call('DELETE', `/api/admin/workspaces/${w.id}/devices/${d.sid}`);
      done('Perangkat dikeluarkan. Sesi di perangkat itu sudah berakhir.');
      await loadDevices(w);
    } catch (e: any) { fail(e); }
    finally { setDevBusy(false); }
  }
  async function kickAllDevices(w: Ws) {
    if (!confirm(`Keluarkan SEMUA perangkat workspace "${w.name}"?\nSemua staf harus masuk ulang (workspace TIDAK dikunci).`)) return;
    setErr(''); setOk(''); setDevBusy(true);
    try {
      const r = await call('DELETE', `/api/admin/workspaces/${w.id}/devices`);
      done(`Semua perangkat dikeluarkan (${r.kicked ?? 0} sesi). Staf harus masuk ulang.`);
      await loadDevices(w);
    } catch (e: any) { fail(e); }
    finally { setDevBusy(false); }
  }

  // ---- R51 #3: blokir perangkat TOTAL (lintas workspace) + buka blokir ----
  async function banDevice(w: Ws, d: DevRow) {
    const lbl = d.device || 'perangkat tanpa nama';
    const reason = prompt(`BLOKIR TOTAL perangkat "${lbl}" (#${d.deviceId.slice(0, 8)})?\n\nPerangkat ini tidak bisa masuk workspace mana pun di lembaga ini sampai blokir dibuka.\nSesi perangkat ini langsung diakhiri (semua workspace).\n\nAlasan (opsional, tercatat di log aktivitas):`, '');
    if (reason === null) return; // batal - jangan pasang blokir
    setErr(''); setOk(''); setBanBusy(true);
    try {
      const r = await call('PUT', `/api/admin/device-bans/${d.deviceId}`, { reason: reason.trim() });
      done(`Perangkat "${lbl}" diblokir TOTAL (${r.kicked ?? 0} sesi diakhiri). Ia tidak bisa masuk workspace mana pun sampai blokir dibuka.`);
      await loadDevices(w);
      await loadBans();
      await loadDash();
    } catch (e: any) { fail(e); }
    finally { setBanBusy(false); }
  }
  async function unbanDevice(b: BanRow) {
    const lbl = b.device || `perangkat #${b.deviceId.slice(0, 8)}`;
    if (!confirm(`Buka blokir perangkat "${lbl}"?\nPerangkat boleh masuk lagi dengan kode workspace + PIN yang sah.`)) return;
    setErr(''); setOk(''); setBanBusy(true);
    try {
      await call('DELETE', `/api/admin/device-bans/${b.deviceId}`);
      done(`Blokir dibuka - perangkat "${lbl}" boleh masuk lagi.`);
      await loadBans();
    } catch (e: any) { fail(e); }
    finally { setBanBusy(false); }
  }

  // ---- R44: project per perangkat (penetapan oleh admin) ----
  async function openDevProjects(w: Ws, d: DevRow) {
    setDevProj({ ws: w, dev: d }); setDpProjects([]); setDpAssigned(new Set()); setDpBusy(true); setErr(''); setOk('');
    try {
      const r = await call('GET', `/api/admin/workspaces/${w.id}/device-projects/${d.deviceId}`);
      setDpProjects(r.projects ?? []);
      setDpAssigned(new Set(r.assigned ?? []));
    } catch (e: any) { fail(e); setDevProj(null); }
    finally { setDpBusy(false); }
  }
  function toggleDp(pid: string) {
    setDpAssigned((s) => { const n = new Set(s); if (n.has(pid)) n.delete(pid); else n.add(pid); return n; });
  }
  async function saveDevProjects() {
    if (!devProj) return;
    setErr(''); setOk(''); setDpBusy(true);
    try {
      await call('PUT', `/api/admin/workspaces/${devProj.ws.id}/device-projects/${devProj.dev.deviceId}`, { projectIds: [...dpAssigned] });
      done(dpAssigned.size
        ? `Pembatasan disimpan: perangkat "${devProj.dev.device || 'tanpa nama'}" hanya boleh ${dpAssigned.size} project. Berlaku di perangkat itu setelah tersinkron (±30 detik saat aplikasi terbuka, atau saat dibuka ulang).`
        : `Pembatasan dihapus — perangkat "${devProj.dev.device || 'tanpa nama'}" kini bebas memakai semua project.`);
      setDevProj(null);
      await loadDevices(devProj.ws);
    } catch (e: any) { fail(e); }
    finally { setDpBusy(false); }
  }

  // ---- R49: delegasi capture per perangkat (bebas / foto saja / video saja / blokir) ----
  async function setCapPolicy(ws: Ws, d: DevRow, policy: string) {
    if (!d.deviceId) { setErr('Perangkat lama tanpa ID — minta staf masuk ulang dulu supaya perangkatnya terdaftar.'); return; }
    setErr(''); setOk(''); setPolBusy(true);
    try {
      await call('PUT', `/api/admin/workspaces/${ws.id}/device-policy/${d.deviceId}`, { policy });
      done(policy === 'foto' ? `Delegasi disimpan: perangkat "${d.device || 'tanpa nama'}" kini FOTO saja — video dimatikan.`
        : policy === 'video' ? `Delegasi disimpan: perangkat "${d.device || 'tanpa nama'}" kini VIDEO saja — jepret foto dimatikan.`
        : policy === 'blokir' ? `Delegasi disimpan: capture DIMATIKAN di perangkat "${d.device || 'tanpa nama'}".`
        : `Delegasi dihapus — perangkat "${d.device || 'tanpa nama'}" kembali bebas memotret & merekam.`);
      setDevPol(null);
      await loadDevices(ws);
    } catch (e: any) { fail(e); }
    finally { setPolBusy(false); }
  }

  // ---- R42: log aktivitas (audit) ----
  async function loadAudit(more: boolean) {
    setEvBusy(true);
    try {
      const r = await call('GET', `/api/admin/audit${more && evts.length ? `?before=${evts[evts.length - 1].id}` : ''}`);
      setEvts((prev) => (more ? [...prev, ...(r.events ?? [])] : (r.events ?? [])));
      setEvMore(!!r.hasMore);
    } catch (e: any) { fail(e); }
    finally { setEvBusy(false); }
  }

  // ---- Branding: nama & ikon ----
  async function putIcon(size: '192' | '512', blob: Blob) {
    const res = await fetch(`/api/admin/branding/icon?size=${size}`, { method: 'PUT', body: blob, credentials: 'same-origin' });
    if (!res.ok) {
      const d = await res.json().catch(() => null);
      throw new Error(d?.error?.message ?? `Gagal mengunggah ikon (${res.status}).`);
    }
  }
  async function pngAt(file: File, size: number): Promise<Blob> {
    const bmp = await createImageBitmap(file);
    const cv = document.createElement('canvas');
    cv.width = size; cv.height = size;
    const ctx = cv.getContext('2d')!;
    const s = Math.min(bmp.width, bmp.height);
    ctx.drawImage(bmp, (bmp.width - s) / 2, (bmp.height - s) / 2, s, s, 0, 0, size, size);
    bmp.close();
    return await new Promise<Blob>((res, rej) => cv.toBlob((b) => (b ? res(b) : rej(new Error('Gagal memproses gambar.'))), 'image/png'));
  }
  async function saveBrandName() {
    setErr(''); setOk(''); setBBusy(true);
    try {
      await call('PUT', '/api/admin/branding', { appName: bName.trim() });
      done('Nama aplikasi disimpan. Terlihat di perangkat staf setelah aplikasi dibuka ulang.');
    } catch (e: any) { fail(e); }
    finally { setBBusy(false); }
  }
  async function onIcon(e: any) {
    const f: File | undefined = e.target?.files?.[0];
    e.target.value = '';
    if (!f) return;
    setErr(''); setOk(''); setBBusy(true);
    try {
      await putIcon('512', await pngAt(f, 512));
      await putIcon('192', await pngAt(f, 192));
      setIconV(Date.now());
      done('Ikon aplikasi diperbarui (192 & 512 px). Catatan: ikon di layar utama Android kadang butuh beberapa kali pembaruan aplikasi — atau pasang ulang PWA — untuk ikut berubah.');
    } catch (e: any) { fail(e); }
    finally { setBBusy(false); }
  }

  if (booting) return <div className="adm"><p className="empty">Memuat…</p></div>;

  if (!admin) {
    return (
      <div className="adm adm-login">
        <div className="adm-login-card">
          <div className="adm-login-brand">
            <span className="brand" style={{ fontSize: 18 }}><i />{appName.toUpperCase()}</span>
            <span className="adm-login-sub">Halaman admin lembaga</span>
          </div>
          <div className="field"><label htmlFor="au">Nama pengguna</label>
            <input id="au" className="input big" value={u} onChange={(e) => setU(e.target.value)} autoComplete="username" placeholder="nama pengguna admin" autoFocus /></div>
          <div className="field"><label htmlFor="ap">Kata sandi</label>
            <input id="ap" className="input big" type="password" value={p} onChange={(e) => setP(e.target.value)} autoComplete="current-password" placeholder="kata sandi"
              onKeyDown={(e) => e.key === 'Enter' && login()} /></div>
          {err && <p className="err-text" role="alert">{err}</p>}
          <button className="btn primary block" disabled={busy || !u || !p} onClick={login}>{busy ? 'Memeriksa…' : 'Masuk'}</button>
          <p className="hint adm-login-help">Lupa kata sandi admin? Jalankan di server:<br /><code>node scripts/make-admin.mjs admin SANDIBARU --remote</code></p>
        </div>
      </div>
    );
  }

  const totalPhotos = wss.reduce((s, w) => s + w.photoCount, 0);
  const totalUsed = wss.reduce((s, w) => s + w.usedBytes, 0);
  // R51 #4: persen kuota per workspace (dipakai banner + meter + CSV)
  const pctOf = (w: Ws) => w.quotaBytes > 0 ? Math.min(999, Math.floor(((w.usedBytes + w.reservedBytes) / w.quotaBytes) * 100)) : 0;
  const warnWs = wss.filter((w) => pctOf(w) >= 80 && pctOf(w) < 95);
  const critWs = wss.filter((w) => pctOf(w) >= 95);
  const dashPct = dash && dash.storage.quotaBytes > 0 ? Math.min(100, Math.floor(((dash.storage.usedBytes + dash.storage.reservedBytes) / dash.storage.quotaBytes) * 100)) : 0;

  return (
    <div className="adm">
      <div className="adm-head">
        <span className="brand"><i />{appName.toUpperCase()} — ADMIN</span>
        <span className="spacer" />
        <span className="chip adm-user">{admin}</span>
        <button className="btn" onClick={logout}>Keluar</button>
      </div>
      {/* UI1: navigasi tab — panel dikelompokkan agar tak lagi satu kolom panjang;
          tab aktif diingat di sessionStorage; titik merah di Keamanan = ada
          percobaan masuk yang gagal dalam 24 jam terakhir */}
      <nav className="adm-tabs" aria-label="Bagian halaman admin">
        {ADM_TABS.filter(([k]) => k !== 'media' || isSuper).map(([k, label, Icon]) => ( // R64: tab Media hanya utk super admin
          <button key={k} className={tab === k ? 'sel' : ''} onClick={() => goTab(k)} aria-current={tab === k ? 'page' : undefined}>
            <Icon size={15} aria-hidden="true" />{label}
            {k === 'keamanan' && dash && dash.logins24h.failed > 0 && <i className="admtab-dot" aria-label={`${dash.logins24h.failed} percobaan masuk gagal (24 jam)`} />}
          </button>
        ))}
      </nav>
      {err && <p className="err-text" role="alert">{err}</p>}
      {ok && <p className="adm-ok" role="status">{ok}</p>}

      {/* UI1: dasbor jadi KARTU ANGKA besar (dulu baris kv panjang) — tab Ringkasan.
          Angka dimuat ulang tiap halaman dibuka / setelah aksi admin. */}
      {tab === 'ringkasan' && (
        <section className="adm-stats" aria-label="Dasbor lembaga">
          {!dash ? <p className="muted" style={{ gridColumn: '1 / -1' }}>Memuat dasbor…</p> : (<>
            <div className="stat">
              <span className="stat-ic"><School size={18} aria-hidden="true" /></span>
              <b className="stat-n">{dash.workspaces.active}<span className="stat-d"> / {dash.workspaces.total}</span></b>
              <span className="stat-l">Workspace aktif{dash.workspaces.locked > 0 ? ` · ${dash.workspaces.locked} dikunci` : ''}</span>
            </div>
            <div className="stat">
              <span className="stat-ic"><Images size={18} aria-hidden="true" /></span>
              <b className="stat-n">{dash.photos.total.toLocaleString('id-ID')}</b>
              <span className="stat-l">Foto tersimpan · {dash.photos.starred.toLocaleString('id-ID')} favorit</span>
            </div>
            <div className="stat">
              <span className="stat-ic"><HardDrive size={18} aria-hidden="true" /></span>
              <b className="stat-n">{formatBytes(dash.storage.usedBytes)}</b>
              <span className="stat-l">dari {formatBytes(dash.storage.quotaBytes)} · {dashPct}% terpakai</span>
              <div className={dashPct >= 95 ? 'meter err' : dashPct >= 80 ? 'meter warn' : 'meter'} style={{ marginTop: 8 }}><div style={{ width: `${dashPct}%` }} /></div>
            </div>
            <div className="stat">
              <span className="stat-ic"><Smartphone size={18} aria-hidden="true" /></span>
              <b className="stat-n">{dash.devices24h}</b>
              <span className="stat-l">Perangkat aktif (24 jam)</span>
            </div>
            <div className="stat">
              <span className="stat-ic"><KeyRound size={18} aria-hidden="true" /></span>
              <b className="stat-n">{dash.logins24h.total}</b>
              <span className="stat-l">Percobaan masuk (24 jam){dash.logins24h.failed > 0 ? ` · ${dash.logins24h.failed} gagal` : ' — semua berhasil'}</span>
            </div>
          </>)}
        </section>
      )}

      {/* R51 #4: banner peringatan kuota (80% kuning / 95% merah) — tab Ringkasan (UI1) */}
      {tab === 'ringkasan' && (critWs.length > 0 || warnWs.length > 0) && (
        <div className="panel" style={{ borderColor: critWs.length ? 'var(--err)' : 'var(--warn)' }}>
          <b style={{ color: critWs.length ? 'var(--err)' : 'var(--warn)' }}>
            {critWs.length ? 'KRITIS — kuota workspace hampir habis (≥ 95%)' : 'Perhatian — kuota workspace mendekati batas (≥ 80%)'}
          </b>
          {critWs.map((w) => (
            <div className="kv" key={w.id}><span>{w.name} <span className="dim">({w.code.slice(0, 4)}-{w.code.slice(4)})</span></span>
              <b className="err-text">{pctOf(w)}% — sisa {formatBytes(Math.max(0, w.quotaBytes - w.usedBytes - w.reservedBytes))}</b></div>
          ))}
          {warnWs.map((w) => (
            <div className="kv" key={w.id}><span>{w.name} <span className="dim">({w.code.slice(0, 4)}-{w.code.slice(4)})</span></span>
              <b style={{ color: 'var(--warn)' }}>{pctOf(w)}% — sisa {formatBytes(Math.max(0, w.quotaBytes - w.usedBytes - w.reservedBytes))}</b></div>
          ))}
          <p className="hint">Naikkan kuota lewat tombol "Ubah kuota" di tabel workspace, atau minta staf merapikan galeri. Staf juga otomatis melihat peringatan ini di aplikasinya (toast sekali per hari mulai 80%).</p>
        </div>
      )}

      {/* UI1: tab Workspace (bagian 1) — buat & hasil */}
      {tab === 'workspace' && (<>
      <div className="panel">
        <b>Buat workspace (satu per unit sekolah)</b>
        <div className="row wrap" style={{ marginTop: 10, alignItems: 'flex-end' }}>
          <div className="field" style={{ flex: 2, minWidth: 200, marginBottom: 0 }}><label>Nama workspace</label>
            <input className="input" value={nName} onChange={(e) => setNName(e.target.value)} placeholder="cth: TK Al Furqon" /></div>
          <div className="field" style={{ width: 140, marginBottom: 0 }}><label>PIN awal</label>
            <input className="input" value={nPin} onChange={(e) => setNPin(e.target.value.replace(/\D/g, '').slice(0, 6))} placeholder="otomatis" inputMode="numeric" /></div>
          <div className="field" style={{ width: 110, marginBottom: 0 }}><label>Kuota (GB)</label>
            <input className="input" value={nGb} onChange={(e) => setNGb(e.target.value.replace(/[^\d]/g, ''))} inputMode="numeric" /></div>
          <button className="btn primary" disabled={busy || nName.trim().length < 2} onClick={createWs}>Buat workspace</button>
        </div>
      </div>

      {created && (
        <div className="panel" style={{ borderColor: 'var(--ok)' }}>
          <b>Workspace "{created.name}" dibuat — catat & bagikan ke staf unit ini:</b>
          <div className="kv"><span>Kode workspace</span><b style={{ fontSize: 18, letterSpacing: '.08em' }}>{created.code.slice(0, 4)}-{created.code.slice(4)}</b></div>
          <div className="kv"><span>PIN awal</span><b style={{ fontSize: 18 }}>{created.pin}</b></div>
          <p className="hint">PIN hanya ditampilkan sekali ini. Staf disarankan mengganti PIN sendiri di Pengaturan. Lupa PIN tinggal reset dari tabel di bawah.</p>
          <button className="btn" onClick={() => setCreated(null)}>Tutup</button>
        </div>
      )}
      </>)}

      {/* UI1: status sistem & pemulihan — tab Ringkasan (fragmen terpisah; urutan
          tampilan di layar tetap: kartu dasbor - banner - status) */}
      {tab === 'ringkasan' && (
      <div className="panel">
        <b>Status sistem &amp; pemulihan</b>
        {!sys ? <p className="muted">Memuat…</p> : (<>
          <div className="kv">
            <span>Server lembaga (gudang media)</span>
            <b style={{ color: sys.warehouse === 'ok' ? 'var(--ok)' : sys.warehouse === 'down' ? 'var(--err)' : 'var(--text-2)' }}>
              {sys.warehouse === 'ok' ? 'Terjangkau ✓' : sys.warehouse === 'down' ? 'TIDAK terjangkau — mode darurat aktif' : 'tidak diketahui'}
            </b>
          </div>
          <div className="kv">
            <span>Berkas di cadangan darurat (R2)</span>
            <b>{sys.emergencyCount}{sys.emergencyMore ? '+' : ''}</b>
          </div>
          <div className="kv">
            <span>Pemulihan terakhir</span>
            <b>{sys.recovery?.lastRunAt ? new Date(sys.recovery.lastRunAt).toLocaleString('id-ID') : '—'}</b>
          </div>
          {sys.warehouse === 'down' && (
            <p className="err-text">Server lembaga sedang tidak terjangkau. Unggahan staf otomatis masuk ke cadangan darurat dan akan dipulihkan begitu server kembali hidup.</p>
          )}
          {sys.emergencyCount > 0 && (
            <div className="panel" style={{ borderColor: 'var(--warn)', marginBottom: 0 }}>
              <b>{sys.emergencyCount}{sys.emergencyMore ? '+' : ''} berkas menunggu pulang ke server lembaga</b>
              <p className="hint">Pemulihan berjalan otomatis (saat aplikasi dibuka staf, dan tiap hari 03:43). Tombol di bawah untuk memicunya sekarang.</p>
              <button className="btn primary block" disabled={sysBusy} onClick={runRecoveryAdmin}>
                {sysBusy ? 'Memulihkan…' : 'Pulihkan sekarang'}
              </button>
            </div>
          )}
        </>)}
        <button className="btn block" style={{ marginTop: 10 }} onClick={() => void loadSys()}>Muat ulang status</button>
      </div>
      )}

      {/* UI1: tab Tampilan & Sistem — branding, kompresi, profil video, pemeliharaan */}
      {tab === 'tampilan' && (<>
      <div className="panel">
        <b>Tampilan aplikasi — nama &amp; ikon</b>
        <p className="hint">Dipakai di layar masuk, bilah atas aplikasi, judul tab browser, dan PWA saat dipasang di layar utama. Berlaku untuk seluruh workspace. Ikon diolah di browser Anda (dipotong persegi, dikonversi ke 192 &amp; 512 px) — server hanya menyimpan hasilnya.</p>
        <div className="row wrap" style={{ marginTop: 10, alignItems: 'center' }}>
          <img src={`/api/branding/icon?v=${iconV}`} alt="Ikon aplikasi" width={56} height={56}
            style={{ borderRadius: 12, border: '1px solid var(--line)', background: '#000', flex: 'none' }} />
          <input className="input" style={{ flex: 1, minWidth: 200 }} value={bName} onChange={(e) => setBName(e.target.value)} placeholder="cth: Kamera Al Furqon" maxLength={40} />
          <button className="btn primary" disabled={bBusy || bName.trim().length < 2} onClick={saveBrandName}>Simpan nama</button>
        </div>
        <div className="row wrap" style={{ marginTop: 10 }}>
          <label className="btn" style={{ cursor: bBusy ? 'wait' : 'pointer' }}>
            Ganti ikon (PNG/JPG — otomatis dipotong &amp; diubah ukurannya)
            <input type="file" accept="image/png,image/jpeg" style={{ display: 'none' }} onChange={onIcon} disabled={bBusy} />
          </label>
          {bBusy && <span className="hint">Menyimpan…</span>}
        </div>
      </div>

      <div className="panel">
        <b>Kompresi media (per workspace)</b>
        <p className="hint">Semua foto &amp; video dikompres DI PERANGKAT staf sesuai tingkat workspace-nya — server tidak memikul beban. Berlaku untuk hasil kamera, frame video, dan impor manual. Video impor bersifat opsional (waktu proses ± durasi video). Unduhan memberikan berkas persis seperti yang tersimpan.</p>
        <div style={{ marginTop: 8 }}>
          {TIER_INFO.map((t) => (
            <div className="kv" key={t.value}><span>{t.label}</span><b style={{ fontWeight: 400 }}>{t.desc}</b></div>
          ))}
        </div>
        <p className="hint">Atur per workspace pada kolom “Kompresi media” di tabel bawah.</p>
      </div>

      <div className="panel">
        <b>Profil kompresi video A/B/C (batas atas per perangkat — R40)</b>
        <p className="hint">Selain tingkat kompresi di atas, VIDEO punya profil A/B/C yang menentukan bitrate &amp; batas resolusi. Anda menetapkan BATAS ATAS per workspace; perangkat staf boleh memilih profil yang sama atau lebih rendah — tidak bisa lebih tinggi (contoh: batas B → perangkat hanya bisa B atau C). Berlaku untuk rekaman kamera, kompresi impor, dan potong video. Kamera kini merekam 30fps (kualitas per frame 2× lebih baik) dan batas durasi rekam menyesuaikan otomatis agar hasil selalu lolos batas unggah 80 MB.</p>
        <div style={{ marginTop: 8 }}>
          {VIDEO_PROFILE_INFO.map((p) => (
            <div className="kv" key={p.value}><span>{p.label}</span><b style={{ fontWeight: 400 }}>{p.desc}</b></div>
          ))}
        </div>
        <div style={{ overflowX: 'auto', marginTop: 10 }}>
          <table className="wsp">
            <thead><tr><th>Estimasi video (MB/menit)</th>{VIDEO_PROFILES.map((p) => <th key={p}>&nbsp;Profil {p.toUpperCase()}</th>)}</tr></thead>
            <tbody>{COMPRESSION_TIERS.map((t) => (
              <tr key={t}><td><b>{TIER_INFO.find((x) => x.value === t)?.label}</b></td>
                {VIDEO_PROFILES.map((p) => <td key={p} className="num">±{videoMbPerMin(videoSpec(t, p)).toFixed(1)}</td>)}
              </tr>
            ))}</tbody>
          </table>
        </div>
        <p className="hint">Atur per workspace pada kolom “Profil video” di tabel bawah. Angka perkiraan (±) — hasil nyata bergantung isi video.</p>
      </div>

      <div className="panel">
        <b>Pemeliharaan penyimpanan</b>
        <p className="hint">Mencari berkas yatim (terunggah tetapi tidak tercatat), melepas kuota reservasi kedaluwarsa, dan merapikan log sinkronisasi. Aman dijalankan kapan saja. Perawatan ringan juga berjalan otomatis tiap hari pukul 03:43.</p>
        <button className="btn block" disabled={maintBusy} onClick={runMaintenance}>{maintBusy ? 'Menjalankan… (bisa beberapa saat)' : 'Jalankan pemeliharaan sekarang'}</button>
        {maint && (
          <div style={{ marginTop: 10 }}>
            <div className="kv"><span>Berkas foto diperiksa</span><b>{maint.photoObjects}</b></div>
            <div className="kv"><span>Berkas yatim dihapus</span><b>{maint.orphanPhotosDeleted}</b></div>
            <div className="kv"><span>Thumbnail diperiksa</span><b>{maint.thumbObjects}</b></div>
            <div className="kv"><span>Thumbnail yatim dihapus</span><b>{maint.orphanThumbsDeleted}</b></div>
            {maint.releasedExpired && <p className="hint">Kuota reservasi kedaluwarsa juga ikut dilepas.</p>}
            {maint.more && <p className="err-text">Masih ada berkas lain — jalankan pemeliharaan sekali lagi.</p>}
          </div>
        )}
      </div>
      </>)}

      {/* R64: tab Media — super admin saja: lihat & salin media lintas workspace */}
      {tab === 'media' && isSuper && (<>
      <div className="panel">
        <div className="row wrap" style={{ alignItems: 'center', gap: 10 }}>
          <b style={{ flex: 1 }}>Media lintas workspace</b>
          <select className="input" style={{ width: 280 }} value={mWsId} onChange={(e) => openMediaWs(e.target.value)} aria-label="Workspace sumber" disabled={mBusy}>
            <option value="">— pilih workspace —</option>
            {wss.map((w) => <option key={w.id} value={w.id}>{w.name} · {w.photoCount} berkas</option>)}
          </select>
          {mWsId && (
            <select className="input" style={{ width: 230 }} value={mFolder} onChange={(e) => changeMediaFolder(e.target.value)} aria-label="Filter folder" disabled={mBusy}>
              <option value="">Semua folder</option>
              <option value="root">Akar galeri (tanpa folder)</option>
              {mFolders.map((f) => <option key={f.id} value={f.id}>{folderPathLabel(mFolders, f.id)}</option>)}
            </select>
          )}
        </div>
        <p className="hint">Hanya akun super admin yang dapat membuka halaman ini — admin biasa tetap tidak dapat melihat foto anak. Menyalin membuat berkas fisik BARU di workspace tujuan (kuota tujuan yang terpakai); semua metadata ikut dan sumber tidak berubah. Setiap penyalinan tercatat di log aktivitas. Maksimal 10 berkas / 250 MB per salinan.</p>
        {!mWsId ? <p className="empty">Pilih workspace untuk melihat medianya.</p>
          : mBusy && mPhotos.length === 0 ? <p className="muted">Memuat…</p>
          : mPhotos.length === 0 ? <p className="empty">Tidak ada media{mFolder ? ' di sini' : ''}.</p> : (<>
          <div className="amedia-bar row wrap">
            <button className="btn" disabled={mBusy} onClick={() => setMSel(new Set(mPhotos.map((p) => p.id)))}>Pilih semua yang tampil</button>
            <button className="btn" disabled={mBusy || mSel.size === 0} onClick={() => setMSel(new Set())}>Kosongkan pilihan</button>
            <span className="hint" style={{ flex: 1 }}>{mSel.size > 0 ? `${mSel.size} dipilih · ${formatBytes(selectedBytes(mPhotos, mSel))}` : 'Centang berkas untuk menyalin; klik gambar/nama untuk membuka.'}</span>
            <button className="btn primary" disabled={mBusy || mSel.size === 0} onClick={() => { setCopyOpen(true); setCopyDst(''); setCopyFolder(''); setCopyFolders([]); }}>Salin ke workspace lain…</button>
          </div>
          <div className="amedia-grid">
            {mPhotos.map((p) => (
              <div key={p.id} className={'amedia-cell' + (mSel.has(p.id) ? ' sel' : '')}>
                <input type="checkbox" checked={mSel.has(p.id)} onChange={() => toggleMSel(p.id)} aria-label={'Pilih ' + p.filename} />
                {p.kind === 'photo' || p.kind === 'video' ? (
                  <img loading="lazy" src={adminThumbUrl(mWsId, p.id)} alt={p.filename} onClick={() => setMDetail(p)} />
                ) : (
                  <span className="amedia-audio" onClick={() => setMDetail(p)} aria-hidden="true">♪</span>
                )}
                <span className="amedia-name" onClick={() => setMDetail(p)} title={p.filename}>{p.filename}</span>
              </div>
            ))}
          </div>
          {mMore && <button className="btn" style={{ marginTop: 10 }} disabled={mBusy} onClick={() => void queryMedia(mWsId, mFolder, false)}>Muat lagi</button>}
        </>)}
      </div>

      {copyOpen && mSel.size > 0 && (
        <div className="panel" style={{ borderColor: 'var(--accent)' }}>
          <b>Salin {mSel.size} berkas ({formatBytes(selectedBytes(mPhotos, mSel))})</b>
          <p className="hint">Workspace tujuan yang membayar kuota. Folder tujuan opsional — tanpa pilihan, salinan mendarat di akar galeri tujuan. Menyalin ke workspace yang sedang dibuka juga bisa.</p>
          <div className="row wrap" style={{ marginTop: 10, alignItems: 'flex-end' }}>
            <div className="field" style={{ minWidth: 250, marginBottom: 0 }}><label>Workspace tujuan</label>
              <select className="input" value={copyDst} onChange={(e) => void changeCopyDst(e.target.value)} disabled={copyBusy} aria-label="Workspace tujuan">
                <option value="">— pilih tujuan —</option>
                {wss.map((w) => <option key={w.id} value={w.id}>{w.name} · sisa {formatBytes(Math.max(0, w.quotaBytes - w.usedBytes - w.reservedBytes))}</option>)}
              </select></div>
            <div className="field" style={{ minWidth: 230, marginBottom: 0 }}><label>Folder tujuan</label>
              <select className="input" value={copyFolder} onChange={(e) => setCopyFolder(e.target.value)} disabled={copyBusy || !copyDst} aria-label="Folder tujuan">
                <option value="">Akar galeri</option>
                {copyFolders.map((f) => <option key={f.id} value={f.id}>{folderPathLabel(copyFolders, f.id)}</option>)}
              </select></div>
            <button className="btn primary" disabled={copyBusy || !copyDst} onClick={doCrossCopy}>{copyBusy ? 'Menyalin…' : 'Salin sekarang'}</button>
            <button className="btn" disabled={copyBusy} onClick={() => setCopyOpen(false)}>Batal</button>
          </div>
        </div>
      )}

      {mDetail && mWsId && (
        <div className="panel amedia-view">
          <div className="row wrap" style={{ alignItems: 'center', gap: 10 }}>
            <b style={{ flex: 1, wordBreak: 'break-all' }}>{mDetail.filename}</b>
            <span className="chip">{mediaKindLabel(mDetail.kind)}</span>
            <button className="btn" onClick={() => setMDetail(null)}>Tutup</button>
          </div>
          {mDetail.kind === 'photo' ? <img src={adminContentUrl(mWsId, mDetail.id)} alt={mDetail.filename} /> :
           mDetail.kind === 'video' ? <video controls preload="metadata" src={adminContentUrl(mWsId, mDetail.id)} /> :
           <audio controls src={adminContentUrl(mWsId, mDetail.id)} />}
          <div style={{ marginTop: 10 }}>
            <div className="kv"><span>Anak</span><b>{mDetail.childName || '—'}</b></div>
            <div className="kv"><span>Kelas</span><b>{mDetail.className || '—'}</b></div>
            <div className="kv"><span>Project</span><b>{mDetail.activityName || '—'}</b></div>
            <div className="kv"><span>Catatan</span><b style={{ wordBreak: 'break-word' }}>{mDetail.note || '—'}</b></div>
            {mDetail.extraNames.length > 0 && <div className="kv"><span>Nama bersama</span><b>{mDetail.extraNames.join(', ')}</b></div>}
            <div className="kv"><span>Diambil</span><b>{new Date(mDetail.capturedAt).toLocaleString('id-ID')}</b></div>
            <div className="kv"><span>Ukuran</span><b>{formatBytes(mDetail.size)}</b></div>
            <div className="kv"><span>Perangkat asal</span><b>{mDetail.deviceLabel || '—'}</b></div>
            <div className="kv"><span>Folder</span><b>{mDetail.folderId ? folderPathLabel(mFolders, mDetail.folderId) : 'Akar galeri'}</b></div>
          </div>
          <div className="row" style={{ marginTop: 10 }}>
            <a className="btn" href={adminContentUrl(mWsId, mDetail.id)} target="_blank" rel="noreferrer">Buka di tab baru</a>
            <button className="btn" onClick={() => setMDetail(null)}>Tutup</button>
          </div>
        </div>
      )}
      </>)}

      {/* UI1: tab Workspace (bagian 2) — tabel kelola + panel perangkat terkait */}
      {tab === 'workspace' && (<>
      <div className="panel">
        <div className="row wrap" style={{ alignItems: 'center', gap: 10 }}>
          <b style={{ flex: 1 }}>Workspace ({wss.length}) — {totalPhotos} foto — {formatBytes(totalUsed)} terpakai</b>
          {/* R51 #2: ekspor CSV laporan workspace (Excel Indonesia: pemisah ; + BOM) */}
          <button className="btn" disabled={wss.length === 0} onClick={() => downloadCsv(csvFilename('fcam-workspace'), workspaceCsvRows(wss))}>Ekspor CSV</button>
          {/* R90: ekspor XLSX asli — kepala tebal, lebar kolom, angka bisa dijumlah (baris sama dengan CSV) */}
          <button className="btn" disabled={wss.length === 0} onClick={() => { void downloadXlsx(xlsxFilename('fcam-workspace'), workspaceCsvRows(wss), { sheetName: 'Workspace' }); }}>Ekspor XLSX</button>
        </div>
        {wss.length === 0 ? <p className="empty">Belum ada workspace.</p> : (
          <div style={{ overflowX: 'auto' }}>
            <table className="wsp">
              <thead><tr>
                <th>Workspace</th><th>Status</th><th className="num">Foto</th><th>Kuota</th><th>Kompresi media</th><th>Profil video</th><th>Dibuat</th><th>Aksi</th>
              </tr></thead>
              <tbody>
                {wss.map((w) => {
                  const pct = pctOf(w); // R51 #4: satukan sumber persen (banner + meter + CSV)
                  return (
                    <tr key={w.id}>
                      <td><b>{w.name}</b><br /><span className="dim">{w.code.slice(0, 4)}-{w.code.slice(4)}</span></td>
                      <td>{w.status === 'locked'
                        ? <span className="chip err">Dikunci</span>
                        : <span className="chip ok">Aktif</span>}</td>
                      <td className="num">{w.photoCount}<br /><span className="dim" title="Foto favorit (bintang)">★ {w.starredCount}</span></td>
                      <td>
                        <div className={pct >= 95 ? 'meter err' : pct >= 80 ? 'meter warn' : 'meter'}><div style={{ width: `${pct}%` }} /></div>
                        <span className="hint">{formatBytes(w.usedBytes)} / {formatBytes(w.quotaBytes)}{pct >= 95 ? ' — KRITIS, hampir penuh!' : pct >= 80 ? ' — mendekati batas' : ''}</span>
                      </td>
                      <td>
                        <select className="input" style={{ width: 190, minHeight: 40 }} value={w.compression} disabled={busy} onChange={(e) => saveCompression(w.id, e.target.value)} aria-label={`Kompresi ${w.name}`}>
                          {TIER_INFO.map((t) => <option key={t.value} value={t.value}>{t.label}</option>)}
                        </select>
                      </td>
                      <td>
                        <select className="input" style={{ width: 120, minHeight: 40 }} value={w.videoProfile} disabled={busy} onChange={(e) => saveVideoProfile(w.id, e.target.value)} aria-label={`Profil video ${w.name}`}>
                          {VIDEO_PROFILES.map((p) => <option key={p} value={p}>{p.toUpperCase()} — batas atas</option>)}
                        </select>
                      </td>
                      <td className="hint">{new Date(w.createdAt).toLocaleDateString('id-ID')}</td>
                      <td>
                        <div className="row wrap" style={{ gap: 6 }}>
                          <button className="btn" disabled={busy} onClick={() => toggleLock(w)}>{w.status === 'locked' ? 'Buka' : 'Kunci'}</button>
                          <button className="btn" disabled={busy} onClick={() => setEdit({ id: w.id, kind: 'pin', value: '' })}>Reset PIN</button>
                          <button className="btn" disabled={busy} onClick={() => setEdit({ id: w.id, kind: 'quota', value: String(Math.ceil(w.quotaBytes / 1e9)) })}>Ubah kuota</button>
                          <button className="btn" disabled={busy} onClick={() => loadDevices(w)}>Perangkat</button>
                        </div>
                        {edit && edit.id === w.id && edit.kind === 'pin' && (
                          <div className="row" style={{ marginTop: 8 }}>
                            <input className="input" style={{ width: 160 }} inputMode="numeric" placeholder="PIN baru (6 digit)"
                              value={edit.value} onChange={(e) => setEdit({ id: w.id, kind: 'pin', value: e.target.value.replace(/\D/g, '').slice(0, 6) })} />
                            <button className="btn primary" disabled={busy || edit.value.length !== 6} onClick={resetPin}>Simpan PIN</button>
                            <button className="btn" onClick={() => setEdit(null)}>Batal</button>
                          </div>
                        )}
                        {edit && edit.id === w.id && edit.kind === 'quota' && (
                          <div className="row" style={{ marginTop: 8 }}>
                            <input className="input" style={{ width: 160 }} inputMode="numeric" placeholder="Kuota baru (GB)"
                              value={edit.value} onChange={(e) => setEdit({ id: w.id, kind: 'quota', value: e.target.value.replace(/[^\d]/g, '').slice(0, 4) })} />
                            <button className="btn primary" disabled={busy || !Number(edit.value)} onClick={saveQuota}>Simpan kuota</button>
                            <button className="btn" onClick={() => setEdit(null)}>Batal</button>
                          </div>
                        )}
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
      </div>
      {devWs && (
        <div className="panel">
          <b>Perangkat masuk — {devWs.name}</b>
          <p className="hint">Semua perangkat yang sedang masuk ke workspace ini. Keluarkan perangkat yang tidak dikenal, hilang, atau dipinjam — sesinya langsung berakhir dan staf di perangkat itu harus masuk ulang. Label perangkat diambil dari nama yang dipilih staf (Pengaturan) atau nama perambannya.</p>
          {devBusy && devs.length === 0 ? <p className="muted">Memuat…</p> : devs.length === 0 ? (
            <p className="empty">Tidak ada perangkat yang sedang masuk.</p>
          ) : (
            <div style={{ overflowX: 'auto' }}>
              <table className="wsp">
                <thead><tr><th>Perangkat</th><th>Terakhir aktif</th><th>Masuk</th><th>Sesi berakhir</th><th>Aksi</th></tr></thead>
                <tbody>{devs.map((d) => (
                  <tr key={d.sid}>
                    <td><b>{d.device || 'Tidak dikenal'}</b><br /><span className="dim">sesi {d.sid.slice(0, 12)}…{d.deviceId ? <> · perangkat #{d.deviceId.slice(0, 8)}</> : <> · perangkat lama (tanpa id)</>}</span>
                      {d.limited > 0 && <><br /><span className="chip warn">Dibatasi {d.limited} project</span></>}
                      {d.deviceId && d.limited === 0 && <><br /><span className="chip ok">Semua project</span></>}
                      {d.deviceId && d.policy !== '' && <><br /><span className={`chip ${d.policy === 'blokir' ? 'err' : 'warn'}`}>Delegasi: {d.policy === 'foto' ? 'Foto saja' : d.policy === 'video' ? 'Video saja' : 'Blokir'}</span></>}
                    </td>
                    <td className="hint">{new Date(d.lastSeen).toLocaleString('id-ID')}</td>
                    <td className="hint">{new Date(d.createdAt).toLocaleString('id-ID')}</td>
                    <td className="hint">{new Date(d.expiresAt).toLocaleString('id-ID')}</td>
                    <td><div className="row wrap" style={{ gap: 6 }}>
                      {d.deviceId && <button className="btn" disabled={devBusy} onClick={() => openDevProjects(devWs, d)}>Project…</button>}
                      {d.deviceId && <button className="btn" disabled={devBusy} onClick={() => { setErr(''); setOk(''); setDevPol({ ws: devWs, dev: d }); }}>Delegasi…</button>}
                      <button className="btn" disabled={devBusy} onClick={() => kickDevice(devWs, d)}>Keluarkan</button>
                      {d.deviceId && <button className="btn danger" disabled={banBusy} onClick={() => banDevice(devWs, d)}>Ban total…</button>}
                    </div></td>
                  </tr>
                ))}</tbody>
              </table>
            </div>
          )}
          <div className="row wrap" style={{ marginTop: 10 }}>
            <button className="btn" disabled={devBusy} onClick={() => kickAllDevices(devWs)}>Keluarkan semua perangkat</button>
            <button className="btn" disabled={devBusy} onClick={() => loadDevices(devWs)}>Muat ulang</button>
            <button className="btn" onClick={() => { setDevWs(null); setDevs([]); setDevProj(null); setDevPol(null); }}>Tutup</button>
          </div>
        </div>
      )}

      {devPol && (
        <div className="panel">
          <b>Delegasi capture — {devPol.dev.device || 'perangkat tanpa nama'} (#{devPol.dev.deviceId.slice(0, 8)})</b>
          <p className="hint">Pilih apa yang <b>BOLEH</b> dilakukan perangkat ini di layar Kamera: <b>Bebas</b> (foto + video — bawaan, perilaku lama), <b>Foto saja</b>, <b>Video saja</b>, atau <b>Blokir capture</b> (kamera dimatikan sama sekali). Pesan "Perangkat Anda didelegasikan Untuk Foto/Video" muncul di layar kamera perangkat itu saat mencoba yang dilarang. Server juga menolak unggahan di luar delegasi — berkas lama tetap aman. Rekaman audio tidak terpengaruh. Berlaku setelah perangkat tersinkron (±30 detik saat aplikasi terbuka, atau saat dibuka ulang).</p>
          <div className="row wrap" style={{ gap: 6 }}>
            {['', 'foto', 'video', 'blokir'].map((p) => (
              <button key={p || 'bebas'} className={`btn ${devPol.dev.policy === p ? 'primary' : ''}`} disabled={polBusy}
                onClick={() => setCapPolicy(devPol.ws, devPol.dev, p)}>{POLICY_LABEL[p]}</button>
            ))}
          </div>
          <div className="row wrap" style={{ marginTop: 10 }}>
            <button className="btn" disabled={polBusy} onClick={() => setDevPol(null)}>Tutup</button>
          </div>
        </div>
      )}

      {devProj && (
        <div className="panel">
          <b>Project per perangkat — {devProj.dev.device || 'perangkat tanpa nama'} (#{devProj.dev.deviceId.slice(0, 8)})</b>
          <p className="hint">Centang project yang <b>BOLEH</b> dipakai perangkat ini saat memotret &amp; memberi nama foto (skenario: beberapa HP dalam satu workspace, tiap HP mengerjakan project sendiri). Tanpa centang sama sekali = perangkat bebas memakai semua project (bawaan). Perangkat yang dibatasi tidak bisa membuat/menghapus project, dan server menolak foto dengan project di luar penetapan. Berlaku setelah perangkat itu tersinkron (±30 detik saat aplikasi terbuka, atau saat dibuka ulang).</p>
          {dpBusy && dpProjects.length === 0 ? <p className="muted">Memuat…</p> : dpProjects.length === 0 ? (
            <p className="empty">Workspace ini belum punya project — buat dulu dari perangkat staf (tab Daftar → Project).</p>
          ) : (
            <div>
              {dpProjects.map((p) => (
                <label key={p.id} className="list-item" style={{ cursor: dpBusy ? 'wait' : 'pointer', display: 'flex', alignItems: 'center', gap: 10 }}>
                  <input type="checkbox" checked={dpAssigned.has(p.id)} disabled={dpBusy} onChange={() => toggleDp(p.id)} />
                  <span style={{ flex: 1 }}>{p.name} <span className="dim">· {DP_TYPE_LABEL[p.type] || p.type}</span></span>
                </label>
              ))}
            </div>
          )}
          <div className="row wrap" style={{ marginTop: 10 }}>
            <button className="btn primary" disabled={dpBusy} onClick={saveDevProjects}>Simpan pembatasan</button>
            <button className="btn" disabled={dpBusy} onClick={() => setDevProj(null)}>Tutup</button>
          </div>
        </div>
      )}
      </>)}

      {/* R93: tab SMART — integrasi per-workspace. Halaman /smart lama kini
          menjadi panel sembunyi (iframe /smart?embed=1, sesi admin sama via
          cookie sl_admin): pilih workspace → atur API SMART sekolahnya, tarik
          data, dan siswa aktif otomatis masuk Daftar Anak workspace itu. */}
      {tab === 'smart' && (
        <section className="adm-smart" aria-label="Integrasi SMART">
          <iframe src="/smart?embed=1" title="Integrasi SMART" className="adm-smart-frame" />
        </section>
      )}

      {/* UI1: tab Keamanan — blokir total, laporan percobaan masuk, log aktivitas */}
      {tab === 'keamanan' && (<>
      {/* R51 #3: daftar perangkat diblokir total */}
      <div className="panel">
        <div className="row wrap" style={{ alignItems: 'center', gap: 10 }}>
          <b style={{ flex: 1 }}>Perangkat diblokir total ({bans.length})</b>
          <button className="btn" disabled={banBusy} onClick={() => void loadBans()}>Muat ulang</button>
        </div>
        <p className="hint">Perangkat di daftar ini ditolak di SEMUA workspace — layar masuknya menampilkan pesan bahwa perangkat diblokir, dan ia juga tidak bisa mengaktifkan workspace baru. Cocok untuk HP hilang, dicuri, atau dipakai orang luar. Membuka blokir mengizinkan perangkat masuk lagi (tetap butuh kode workspace + PIN yang sah). Pasang blokir lewat tombol "Ban total…" di panel Perangkat masuk.</p>
        {bans.length === 0 ? <p className="empty">Tidak ada perangkat yang diblokir.</p> : (
          <div style={{ overflowX: 'auto' }}>
            <table className="wsp">
              <thead><tr><th>Perangkat</th><th>Alasan</th><th>Diblokir</th><th>Oleh</th><th>Aksi</th></tr></thead>
              <tbody>{bans.map((b) => (
                <tr key={b.deviceId}>
                  <td><b>{b.device || 'Tidak dikenal'}</b><br /><span className="dim">perangkat #{b.deviceId.slice(0, 8)}</span></td>
                  <td className="hint">{b.reason || '—'}</td>
                  <td className="hint">{new Date(b.createdAt).toLocaleString('id-ID')}</td>
                  <td className="hint">{b.bannedBy || '—'}</td>
                  <td><button className="btn" disabled={banBusy} onClick={() => unbanDevice(b)}>Buka blokir</button></td>
                </tr>
              ))}</tbody>
            </table>
          </div>
        )}
      </div>

      {/* R51 #3: laporan percobaan masuk (staf + admin) */}
      <div className="panel">
        <div className="row wrap" style={{ alignItems: 'center', gap: 10 }}>
          <b style={{ flex: 1 }}>Laporan percobaan masuk (staf &amp; admin)</b>
          {/* R51 #2: ekspor CSV laporan percobaan masuk */}
          <button className="btn" disabled={lls.length === 0} onClick={() => downloadCsv(csvFilename('fcam-masuk'), loginCsvRows(lls))}>Ekspor CSV</button>
          {/* R90: ekspor XLSX asli (baris sama dengan CSV) */}
          <button className="btn" disabled={lls.length === 0} onClick={() => { void downloadXlsx(xlsxFilename('fcam-masuk'), loginCsvRows(lls), { sheetName: 'Percobaan Masuk' }); }}>Ekspor XLSX</button>
        </div>
        <p className="hint">Semua percobaan masuk tercatat — berhasil maupun gagal: kode/pengguna yang dicoba, label perangkat, IP, dan alasannya (kode/PIN salah, workspace dikunci, perangkat diblokir). Riwayat otomatis dipangkas ke 2000 peristiwa terakhir. Gunakan untuk memeriksa aktivitas mencurigakan (PIN dicoba-coba atau perangkat asing); tindak lanjutnya: "Ban total…" atau reset PIN.</p>
        {ll24h && (
          <p className="hint" style={{ marginTop: 6 }}>24 jam terakhir: <b>{ll24h.total}</b> percobaan{ll24h.failed > 0 ? <> — <span className="err-text"><b>{ll24h.failed}</b> gagal</span></> : ' — semua berhasil'}.</p>
        )}
        <label className="list-item" style={{ display: 'flex', alignItems: 'center', gap: 10, cursor: 'pointer', margin: '6px 0' }}>
          <input type="checkbox" checked={llFailOnly} disabled={llBusy} onChange={(e) => { const v = e.target.checked; setLlFailOnly(v); void loadLogins(false, v); }} />
          <span>Hanya yang gagal</span>
        </label>
        {lls.length === 0 ? <p className="empty">{llBusy ? 'Memuat…' : 'Belum ada percobaan masuk tercatat.'}</p> : (
          <div style={{ overflowX: 'auto' }}>
            <table className="wsp">
              <thead><tr><th>Waktu</th><th>Hasil</th><th>Kode / Pengguna</th><th>Perangkat</th><th>IP</th><th>Alasan</th></tr></thead>
              <tbody>{lls.map((l) => (
                <tr key={l.id}>
                  <td className="hint">{new Date(l.at).toLocaleString('id-ID')}</td>
                  <td>{l.ok ? <span className="chip ok">Berhasil</span> : <span className="chip err">Gagal</span>}</td>
                  <td><b>{l.code}</b>{l.deviceId && <><br /><span className="dim">perangkat #{l.deviceId.slice(0, 8)}</span></>}</td>
                  <td className="hint">{l.device || '—'}</td>
                  <td className="hint">{l.ip || '—'}</td>
                  <td className="hint">{l.reason || '—'}</td>
                </tr>
              ))}</tbody>
            </table>
          </div>
        )}
        <div className="row wrap" style={{ marginTop: 10 }}>
          {llMore && <button className="btn" disabled={llBusy} onClick={() => void loadLogins(true)}>Muat lagi</button>}
          <button className="btn" disabled={llBusy} onClick={() => void loadLogins(false)}>Muat ulang</button>
        </div>
      </div>

      <div className="panel">
        <b>Log aktivitas (audit)</b>
        <p className="hint">Rekaman peristiwa penting di server: masuk &amp; gagal masuk, aktivasi workspace, ganti/reset PIN, tindakan admin (kuota, kunci, kompresi, profil video, keluarkan perangkat, pemeliharaan), dan aktivitas staf seperti menghapus foto. Terbaru di atas — klik "Muat lagi" untuk sejarah lebih tua. Isi foto anak tidak dicatat di sini.</p>
        {evts.length === 0 ? <p className="empty">{evBusy ? 'Memuat…' : 'Belum ada aktivitas tercatat.'}</p> : (
          <div style={{ overflowX: 'auto' }}>
            <table className="wsp">
              <thead><tr><th>Waktu</th><th>Peristiwa</th><th>Workspace</th><th>Rincian</th></tr></thead>
              <tbody>{evts.map((e) => (
                <tr key={e.id}>
                  <td className="hint">{new Date(e.at).toLocaleString('id-ID')}</td>
                  <td><b>{AUDIT_LABEL[e.type] || e.type}</b></td>
                  <td className="hint">{e.code ? `${e.code.slice(0, 4)}-${e.code.slice(4)} — ${e.name}` : '—'}</td>
                  <td className="hint">{e.detail || '—'}</td>
                </tr>
              ))}</tbody>
            </table>
          </div>
        )}
        <div className="row wrap" style={{ marginTop: 10 }}>
          {evMore && <button className="btn" disabled={evBusy} onClick={() => loadAudit(true)}>Muat lagi</button>}
          <button className="btn" disabled={evBusy} onClick={() => loadAudit(false)}>Muat ulang</button>
        </div>
      </div>
      </>)}
      <p className="hint adm-foot" style={{ textAlign: 'center' }}>Halaman ini untuk admin lembaga. Admin biasa tidak dapat melihat foto anak — hanya SATU akun super admin yang dapat membuka &amp; menyalin media lintas workspace; setiap penyalinan tercatat di log aktivitas.</p>
    </div>
  );
}
