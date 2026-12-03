import { useMemo, useState } from 'react';
import { Camera, Download, Pencil, Plus, Trash2, Upload } from 'lucide-react';
import { nameKey, validateClass, validateName, validateActivity, type ProjectType } from '../../shared/validation';
import { parseChildLines } from '../../shared/childlist';
import { Bar } from '../components/Bar';
import { api } from '../lib/api';
import { deleteChild, listChildren, listPhotos, listProjects, putChild, putProject, deleteProject } from '../lib/db';
import { useDb } from '../lib/hooks';
import { exportAllZip } from '../lib/photos';
import { isProjectLimited } from '../lib/sync'; // R44: pembatasan project per perangkat
import { toast } from '../lib/toast';
import { appConfirm } from '../components/Dialog';
import type { Settings } from '../lib/settings';
import type { Account, ChildRec, ProjectRec } from '../lib/types';

interface P { account: Account; settings: Settings; setSettings: (p: Partial<Settings>) => void; back: () => void }
type Tab = 'anak' | 'project' | 'checklist';

const TYPE_LABEL: Record<ProjectType, string> = {
  per_anak: 'Per anak — nama & kelas',
  per_anak_catatan: 'Per anak + catatan',
  umum: 'Dokumentasi umum',
};
const TYPE_DESC: Record<ProjectType, string> = {
  per_anak: 'Pembaruan data & dokumentasi kelas: tiap foto diberi nama anak.',
  per_anak_catatan: 'Seperti per anak, plus catatan bebas per foto (cita-cita, alamat, dll).',
  umum: 'Tanpa nama anak — cukup judul/keterangan (acara, kegiatan).',
};

export function ListsScreen({ account, settings, setSettings, back }: P) {
  // R104: tab PROJECT paling kiri (tab awal), lalu Daftar Nama Anak, lalu Checklist
  // (permintaan pengguna 2026-12-01: "yang paling kiri itu Project, lalu yang
  // sampingnya itu adalah Daftar Nama Anak").
  const [tab, setTab] = useState<Tab>('project');
  const [q, setQ] = useState('');
  const [cls, setCls] = useState('');
  const [err, setErr] = useState('');
  const children = useDb(() => listChildren(account.id), [account.id], []);
  const projects = useDb(() => listProjects(account.id), [account.id], []);
  const photos = useDb(() => listPhotos(account.id), [account.id], []);
  const key = nameKey(q);

  const [showImport, setShowImport] = useState(false);
  const [importText, setImportText] = useState('');
  const [importErr, setImportErr] = useState('');
  const [importing, setImporting] = useState(false);

  const [pName, setPName] = useState('');
  const [pType, setPType] = useState<ProjectType>('per_anak');
  const [pErr, setPErr] = useState('');

  const [expProj, setExpProj] = useState<string | null>(null);
  const [expInfo, setExpInfo] = useState('');

  const [clsFilter, setClsFilter] = useState('');

  // R29: sunting nama & kelas anak yang sudah ada (dulu hanya tambah/hapus).
  const [editChild, setEditChild] = useState<ChildRec | null>(null);
  const [editName, setEditName] = useState('');
  const [editCls, setEditCls] = useState('');
  const [editErr, setEditErr] = useState('');

  const activeProject = settings.activityName;
  const activeType = projects.find((p) => p.name === activeProject)?.type;
  const checklistOff = !!activeProject && activeType === 'umum';
  const seqOn = settings.seq !== false;

  const shotMap = useMemo(() => {
    const m = new Map<string, { count: number; lastAt: number }>();
    for (const p of photos) {
      if (p.state === 'delete_pending' || !p.childName) continue;
      if (activeProject && p.activityName !== activeProject) continue;
      const k = nameKey(p.childName);
      const cur = m.get(k) ?? { count: 0, lastAt: 0 };
      cur.count++;
      cur.lastAt = Math.max(cur.lastAt, p.capturedAt);
      m.set(k, cur);
    }
    return m;
  }, [photos, activeProject]);

  const classes = useMemo(() => Array.from(new Set(children.map((c) => c.className).filter(Boolean))).sort((a, b) => a.localeCompare(b)), [children]);
  const checkList = useMemo(() => children.filter((c) => !clsFilter || c.className === clsFilter).sort((a, b) => a.name.localeCompare(b.name)), [children, clsFilter]);
  const doneCount = useMemo(() => checkList.filter((c) => (shotMap.get(nameKey(c.name))?.count ?? 0) > 0).length, [checkList, shotMap]);

  async function add() {
    setErr('');
    const t = Date.now();
    const n = validateName(q); const k = validateClass(cls);
    if (!n.ok) return setErr(n.error);
    if (!k.ok) return setErr(k.error);
    if (children.some((c) => nameKey(c.name) === nameKey(n.value))) return setErr('Nama sudah ada di daftar.');
    const c: ChildRec = { id: crypto.randomUUID(), accountId: account.id, name: n.value, className: k.value, createdAt: t, lastUsedAt: 0 };
    await putChild(c); api.addChild({ id: c.id, name: c.name, className: c.className }).catch(() => {});
    setQ(''); setCls('');
  }

  // R29: simpan suntingan nama/kelas. Foto lama TETAP memakai nama semula
  // (konsisten dengan perilaku hapus); daftar & foto berikutnya memakai nama baru.
  async function saveEdit() {
    if (!editChild) return;
    setEditErr('');
    const n = validateName(editName);
    const k = validateClass(editCls);
    if (!n.ok) return setEditErr(n.error);
    if (!k.ok) return setEditErr(k.error);
    if (children.some((c) => c.id !== editChild.id && nameKey(c.name) === nameKey(n.value)))
      return setEditErr('Nama itu sudah dipakai anak lain di daftar.');
    const nameChanged = nameKey(n.value) !== nameKey(editChild.name);
    await putChild({ ...editChild, name: n.value, className: k.value });
    // Daftar nama di server per workspace: kelas = pembaruan; ganti nama = baris baru + hapus lama.
    if (nameChanged) {
      api.addChild({ id: crypto.randomUUID(), name: n.value, className: k.value }).catch(() => {});
      api.delChild(editChild.id).catch(() => {});
    } else {
      api.addChild({ id: editChild.id, name: n.value, className: k.value }).catch(() => {});
    }
    toast(`Tersimpan: ${n.value}${k.value ? ` · ${k.value}` : ''}`, 'ok');
    setEditChild(null);
  }

  async function doImport() {
    setImporting(true); setImportErr('');
    try {
      const rep = parseChildLines(importText);
      const existingKeys = new Set(children.map((c) => nameKey(c.name)));
      const fresh = rep.added.filter((a) => !existingKeys.has(nameKey(a.name)));
      const skippedExisting = rep.added.length - fresh.length;
      const t = Date.now();
      for (const a of fresh) {
        const c: ChildRec = { id: crypto.randomUUID(), accountId: account.id, name: a.name, className: a.className, createdAt: t, lastUsedAt: 0 };
        await putChild(c);
        api.addChild({ id: c.id, name: c.name, className: c.className }).catch(() => {});
      }
      const parts = [`${fresh.length} nama ditambahkan`];
      if (skippedExisting) parts.push(`${skippedExisting} sudah ada`);
      if (rep.duplicates.length) parts.push(`${rep.duplicates.length} dobel dalam tempelan`);
      if (rep.invalid.length) parts.push(`${rep.invalid.length} baris tidak valid`);
      toast(parts.join(' · '), fresh.length ? 'ok' : 'info', 5000);
      if (rep.invalid.length) {
        setImportErr(rep.invalid.slice(0, 3).map((v) => `Baris ${v.line}: ${v.reason}`).join(' · ') + (rep.invalid.length > 3 ? ` (+${rep.invalid.length - 3} lagi)` : ''));
      } else { setShowImport(false); setImportText(''); }
    } finally { setImporting(false); }
  }

  async function createProject() {
    setPErr('');
    const n = validateActivity(pName);
    if (!n.ok || !n.value) return setPErr(n.ok ? 'Nama project wajib diisi.' : n.error);
    if (projects.some((p) => nameKey(p.name) === nameKey(n.value!))) return setPErr('Sudah ada project dengan nama itu.');
    const rec: ProjectRec = { id: crypto.randomUUID(), accountId: account.id, name: n.value!, type: pType, createdAt: Date.now() };
    await putProject(rec);
    api.addProject({ id: rec.id, name: rec.name, type: rec.type }).catch(() => {});
    setSettings({ activityName: rec.name });
    toast(`Project "${rec.name}" dibuat & diaktifkan`, 'ok');
    setPName('');
  }

  async function exportProject(p: ProjectRec) {
    if (expProj) return;
    setExpProj(p.name); setExpInfo(`Menyiapkan ZIP project "${p.name}"… 0`);
    try {
      const r = await exportAllZip(account.id, (d, t) => setExpInfo(`Menyiapkan ZIP project "${p.name}"… ${d}/${t}`), { project: p.name, folders: true });
      toast(r.failed ? `${r.ok} foto masuk ZIP, ${r.failed} gagal (cek koneksi lalu ulangi)` : `${r.ok} foto project "${p.name}" diekspor (folder per kelas + CSV)`, r.failed ? 'err' : 'ok', 5000);
    } catch { toast('Ekspor gagal. Coba lagi.', 'err'); }
    finally { setExpProj(null); setExpInfo(''); }
  }

  function pickNext(c: { name: string; className: string }) {
    setSettings({ pendingChild: { name: c.name, className: c.className } });
    toast(`Berikutnya: ${c.name} — silakan motret`, 'ok', 2000);
    back();
  }

  const cl = children.filter((c) => !key || nameKey(c.name).includes(key)).sort((a, b) => a.name.localeCompare(b.name));

  return (
    <div className="screen">
      <Bar title="Project" onBack={back} /> {/* R103: "Daftar" berganti nama "Project" (senada pil navigasi) */}
      <div className="tabs">
        {/* R104: urutan baru — Project · Nama anak · Checklist */}
        <button className={tab === 'project' ? 'sel' : ''} onClick={() => setTab('project')}>Project ({projects.length})</button>
        <button className={tab === 'anak' ? 'sel' : ''} onClick={() => setTab('anak')}>Nama anak ({children.length})</button>
        <button className={tab === 'checklist' ? 'sel' : ''} onClick={() => setTab('checklist')}>Checklist</button>
      </div>

      {tab === 'anak' && !showImport && (
        <div className="scroll nopad"> {/* R105: dulu style={{padding:0}} inline menimpa padding-bottom pil R104 — baris terakhir tertutup pil; kini kelas khusus */}
          <div style={{ padding: 12 }}>
            <div className="row">
              <input className="input" style={{ flex: 1 }} value={q} onChange={(e) => setQ(e.target.value)} placeholder="Cari atau tambah nama anak" onKeyDown={(e) => e.key === 'Enter' && add()} />
              <input className="input" style={{ width: 80 }} value={cls} onChange={(e) => setCls(e.target.value)} placeholder="Kelas" />
              <button className="btn primary" onClick={add} aria-label="Tambah"><Plus size={20} /></button>
            </div>
            {err && <p className="err-text">{err}</p>}
            <button className="btn block" style={{ marginTop: 8 }} onClick={() => { setShowImport(true); setErr(''); }}><Upload size={18} />Impor banyak nama (tempel dari Excel/WhatsApp)</button>
          </div>
          {cl.length === 0 ? <p className="empty">Belum ada nama. Nama juga otomatis tersimpan saat Anda memberi nama foto.</p> :
            cl.map((c) => (
              <div key={c.id} className="list-item"><span style={{ flex: 1 }}>{c.name} <span className="dim">{c.className}</span></span>
                <button className="icon-btn" aria-label={`Sunting ${c.name}`} title="Sunting nama / kelas" onClick={() => { setEditChild(c); setEditName(c.name); setEditCls(c.className); setEditErr(''); }}><Pencil size={20} /></button>
                <button className="icon-btn" aria-label={`Hapus ${c.name}`} onClick={async () => {
                  if (await appConfirm(`Hapus "${c.name}" dari daftar? Foto yang sudah ada tetap memakai nama ini.`, { title: 'Hapus nama', danger: true, okLabel: 'Hapus' })) { await deleteChild(c.id); api.delChild(c.id).catch(() => {}); }
                }}><Trash2 size={20} /></button></div>
            ))}
        </div>
      )}

      {tab === 'anak' && showImport && (
        <div className="scroll">
          <div className="field">
            <label>Tempel daftar nama — satu anak per baris, kelas opsional setelah koma</label>
            <textarea className="input" style={{ height: 180, paddingTop: 10, fontFamily: 'inherit' }} value={importText}
              onChange={(e) => setImportText(e.target.value)}
              placeholder={'Ahmad Fauzan, 6A\nBudi Santoso, 6A\nSiti Aminah'} />
          </div>
          {importErr && <p className="err-text">{importErr}</p>}
          <div className="row">
            <button className="btn primary" style={{ flex: 1 }} disabled={importing || !importText.trim()} onClick={doImport}>{importing ? 'Menambahkan…' : 'Tambahkan ke daftar'}</button>
            <button className="btn" onClick={() => { setShowImport(false); setImportText(''); setImportErr(''); }}>Tutup</button>
          </div>
          <p className="hint">Bisa ditempel langsung dari Excel (dua kolom: Nama, Kelas) atau salinan daftar WhatsApp. Penomoran (1. 2. dst.) otomatis dibuang, nama dobel otomatis dilewati. Bisa dijalankan walau offline — tersinkron otomatis saat online.</p>
        </div>
      )}

      {tab === 'project' && (
        <div className="scroll nopad"> {/* R105: padding bawah pil kembali — baris project paling bawah bisa naik di atas pil saat mentok */}
          <div style={{ padding: 12 }}>
            {isProjectLimited() ? ( // R44: perangkat dibatasi admin — buat/hapus project dimatikan
              <div className="panel" style={{ marginBottom: 0 }}>
                <b>Project perangkat ini dibatasi admin</b>
                <p className="hint" style={{ marginBottom: 0 }}>Hanya project yang ditetapkan admin (daftar di bawah) yang bisa dipakai perangkat ini. Membuat &amp; menghapus project dimatikan di sini — hubungi admin bila butuh project baru. Foto lama dengan project lain tetap aman dan tetap tersimpan.</p>
              </div>
            ) : (<>
              <b>Buat project baru (pendahuluan sebelum memotret)</b>
              <div className="field" style={{ marginTop: 8 }}><label htmlFor="pn">Nama project</label>
                <input id="pn" className="input" value={pName} onChange={(e) => setPName(e.target.value)} placeholder="cth: Pembaruan Data Semester 1" onKeyDown={(e) => e.key === 'Enter' && createProject()} /></div>
              <div className="field"><label>Jenis project</label>
                <div className="ptype">
                  {(Object.keys(TYPE_LABEL) as ProjectType[]).map((t) => (
                    <button key={t} className={pType === t ? 'sel' : ''} onClick={() => setPType(t)}>
                      {TYPE_LABEL[t]}<span className="d">{TYPE_DESC[t]}</span>
                    </button>
                  ))}
                </div>
                {pErr && <p className="err-text">{pErr}</p>}
              </div>
              <button className="btn primary block" disabled={pName.trim().length < 2} onClick={createProject}><Plus size={18} />Buat & aktifkan project</button>
            </>)}
            {expInfo && <p className="hint" style={{ marginTop: 8 }}>{expInfo}</p>}
          </div>
          <button className={`list-item ${!settings.activityName ? 'sel' : ''}`} onClick={() => setSettings({ activityName: '' })}>
            <span style={{ flex: 1 }}>Tanpa project</span>{!settings.activityName && <span className="chip sel">Aktif</span>}
          </button>
          {projects.length === 0 ? <p className="empty">Belum ada project. Kegiatan lama otomatis menjadi project saat aplikasi tersinkron.</p> :
            projects.map((p) => (
              <div key={p.id} className="list-item">
                <button style={{ flex: 1, textAlign: 'left', minHeight: 44 }} onClick={() => { setSettings({ activityName: p.name }); toast(`Project aktif: ${p.name}`, 'ok', 1500); }}>
                  {p.name} <span className="dim">· {TYPE_LABEL[p.type]}</span>
                  <span className="hint" style={{ display: 'block' }}>{photos.filter((x) => x.activityName === p.name && x.state !== 'delete_pending').length} foto</span>
                </button>
                {settings.activityName === p.name && <span className="chip sel">Aktif</span>}
                <button className="icon-btn" aria-label={`Ekspor project ${p.name} sebagai ZIP`} disabled={expProj !== null}
                  onClick={() => exportProject(p)}><Download size={20} /></button>
                {!isProjectLimited() && ( // R44: perangkat dibatasi tak boleh menghapus project
                  <button className="icon-btn" aria-label={`Hapus project ${p.name}`} onClick={async () => {
                    if (await appConfirm(`Hapus project "${p.name}" dari daftar?\nFoto yang sudah ada TIDAK ikut terhapus dan tetap menyimpan nama project ini.`, { title: 'Hapus project', danger: true, okLabel: 'Hapus' })) {
                      await deleteProject(p.id);
                      api.delProject(p.id).catch(() => {});
                      if (settings.activityName === p.name) setSettings({ activityName: '' });
                    }
                  }}><Trash2 size={20} /></button>
                )}
              </div>
            ))}
        </div>
      )}

      {tab === 'checklist' && (
        <div className="scroll nopad"> {/* R105: sama — baris terakhir checklist tak tertutup pil */}
          <div style={{ padding: '12px 12px 4px' }}>
            <div className="row wrap" style={{ gap: 6 }}>
              <button className={`chip ${!clsFilter ? 'sel' : ''}`} onClick={() => setClsFilter('')}>Semua kelas</button>
              {classes.map((c) => <button key={c} className={`chip ${clsFilter === c ? 'sel' : ''}`} onClick={() => setClsFilter(c)}>{c}</button>)}
              <button className={`chip ${seqOn ? 'ok' : 'warn'}`} onClick={() => { setSettings({ seq: !seqOn }); toast(seqOn ? 'Mode berurutan MATI — pilih anak manual setiap foto' : 'Mode berurutan AKTIF — setelah simpan, anak berikutnya otomatis siap', 'info', 2500); }}>
                Berurutan: {seqOn ? 'AKTIF ✓' : 'MATI'}
              </button>
            </div>
            {checklistOff ? (
              <p className="empty">Project aktif bertipe dokumentasi umum (tanpa nama anak) — checklist tidak berlaku. Nonaktifkan project di tab Project untuk melihat progres semua anak.</p>
            ) : checkList.length > 0 ? (
              <div style={{ marginTop: 10 }}>
                <div className="meter"><div style={{ width: `${Math.round((doneCount / checkList.length) * 100)}%` }} /></div>
                <p className="hint">{doneCount} dari {checkList.length} anak sudah difoto{activeProject ? ` dalam project "${activeProject}"` : ' (semua foto)'} — ketuk nama untuk memotret anak tersebut.</p>
              </div>
            ) : null}
          </div>
          {!checklistOff && (checkList.length === 0 ? <p className="empty">Belum ada nama anak{clsFilter ? ` di kelas ${clsFilter}` : ''}. Tambahkan lewat tab Nama anak atau tombol impor.</p> :
            checkList.map((c) => {
              const s = shotMap.get(nameKey(c.name));
              const done = (s?.count ?? 0) > 0;
              return (
                <button key={c.id} className="list-item" onClick={() => pickNext(c)}>
                  <span className={`chip ${done ? 'ok' : 'warn'}`} style={{ minWidth: 28, justifyContent: 'center' }}>{done ? '✓' : '—'}</span>
                  <span style={{ flex: 1, textAlign: 'left' }}>
                    {c.name} <span className="dim">{c.className}</span>
                    {s && <span className="hint" style={{ display: 'block' }}>{s.count} foto · terakhir {new Date(s.lastAt).toLocaleDateString('id-ID')}</span>}
                  </span>
                  <Camera size={20} />
                </button>
              );
            }))}
        </div>
      )}

      {editChild && (
        <div className="modal dlg-modal" onClick={() => setEditChild(null)}>
          <div className="sheet dlg" onClick={(e) => e.stopPropagation()}>
            <b>Sunting nama &amp; kelas</b>
            <div className="field" style={{ marginTop: 10 }}>
              <label htmlFor="r29edn">Nama anak</label>
              <input id="r29edn" className="input" value={editName} autoFocus maxLength={60}
                onChange={(e) => setEditName(e.target.value)}
                onKeyDown={(e) => { if (e.key === 'Enter') void saveEdit(); }} />
            </div>
            <div className="field">
              <label htmlFor="r29edc">Kelas</label>
              <input id="r29edc" className="input" value={editCls} maxLength={20} placeholder="cth: 6A"
                onChange={(e) => setEditCls(e.target.value)}
                onKeyDown={(e) => { if (e.key === 'Enter') void saveEdit(); }} />
            </div>
            {editErr && <p className="err-text">{editErr}</p>}
            <p className="hint">Foto yang sudah ada TIDAK ikut berganti nama — hanya daftar dan foto berikutnya yang memakai nama baru.</p>
            <div className="row">
              <button className="btn primary" style={{ flex: 1 }} onClick={() => void saveEdit()}>Simpan</button>
              <button className="btn" onClick={() => setEditChild(null)}>Batal</button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
