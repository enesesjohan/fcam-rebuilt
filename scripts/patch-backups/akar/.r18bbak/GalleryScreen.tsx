import { useDeferredValue, useEffect, useMemo, useRef, useState, useSyncExternalStore } from 'react';
import { ArrowDownUp, Camera, CheckSquare, Download, Eye, Info, LayoutGrid, List, Pencil, RefreshCw, Search, Share2, SlidersHorizontal, Trash2, Upload, X } from 'lucide-react';
import { Bar } from '../components/Bar';
import { ContextMenu, type CtxItem } from '../components/ContextMenu';
import { SystemInfoModal } from '../components/SystemInfoModal';
import { VirtualGrid } from '../components/VirtualGrid';
import { validateClass } from '../../shared/validation';
import { getBlob } from '../lib/blobstore';
import { listPhotos, listProjects, pruneThumbs } from '../lib/db';
import { useDb, useObjectUrl } from '../lib/hooks';
import { bulkEditMeta, bulkRemove, downloadFull, ensureThumb, exportAllZip, exportPhoto, exportVideoFrame, importMediaFile, prefetchExportBlob, removePhoto, sharePhoto, shareSelected } from '../lib/photos';
import { retryAll, getSyncStatus, subscribeSync } from '../lib/sync';
import { getWorkspaceCompression } from '../lib/compression';
import { NOPROJ, photoMatches, sortPhotos, tokenize, type Filters, type SortDir, type SortKey } from '../lib/search';
import { toast } from '../lib/toast';
import type { Account, PhotoRec } from '../lib/types';
import type { Settings } from '../lib/settings';
import { formatBytes } from '../../shared/quota';

type F = 'all' | 'review' | 'pending' | 'synced' | 'failed';
const FILTERS: [F, string][] = [['all', 'Semua'], ['review', 'Perlu nama'], ['pending', 'Menunggu'], ['synced', 'Tersinkron'], ['failed', 'Gagal']];
const matchS = (f: F, p: PhotoRec) => p.state !== 'delete_pending' && (
  f === 'all' || (f === 'review' && p.state === 'needs_review') || (f === 'pending' && (p.state === 'ready_to_upload' || p.state === 'uploading')) ||
  (f === 'synced' && p.state === 'synced') || (f === 'failed' && (p.state === 'upload_failed' || p.state === 'quota_blocked')));
const label = (p: PhotoRec) => (p.state === 'synced' && p.loc === 'none' ? 'Di cloud' : ({ needs_review: 'Perlu nama', ready_to_upload: 'Antre', uploading: 'Mengunggah', synced: 'Cloud ✓', upload_failed: 'Gagal', quota_blocked: 'Kuota penuh', delete_pending: 'Menghapus' }[p.state]));
const cls = (s: PhotoRec['state']) => (s === 'synced' ? 'synced' : s === 'upload_failed' || s === 'quota_blocked' ? 'failed' : 'pend');

type Preset = '' | 'today' | '7d' | '30d' | 'month';
const PRESETS: [Preset, string][] = [['', 'Semua waktu'], ['today', 'Hari ini'], ['7d', '7 hari'], ['30d', '30 hari'], ['month', 'Bulan ini']];
function presetRange(p: Preset): { from: number | null; to: number | null } {
  const n = new Date();
  const day = new Date(n.getFullYear(), n.getMonth(), n.getDate()).getTime();
  if (p === 'today') return { from: day, to: null };
  if (p === '7d') return { from: day - 6 * 86400000, to: null };
  if (p === '30d') return { from: day - 29 * 86400000, to: null };
  if (p === 'month') return { from: new Date(n.getFullYear(), n.getMonth(), 1).getTime(), to: null };
  return { from: null, to: null };
}
const SORTS: [SortKey, string][] = [
  ['captured', 'Waktu ambil'], ['name', 'Nama anak'], ['class', 'Kelas'],
  ['size', 'Ukuran berkas'], ['device', 'Perangkat'], ['status', 'Status'],
];

function shareToast(o: { result: string; error?: string }, okMsg?: string) {
  if (o.result === 'shared') { toast(okMsg || 'Dibagikan', 'ok'); return; }
  if (o.result === 'cancelled') { toast('Berbagi dibatalkan', 'info'); return; }
  if (o.result === 'unsupported') { toast('Perangkat ini tidak mendukung berbagi berkas', 'info', 4000); return; }
  if (o.error === 'no-blob') { toast('Berkas belum tersedia — periksa koneksi lalu coba lagi', 'err', 4500); return; }
  if (o.error === 'NotAllowedError' || o.error === 'InvalidStateError' || o.error === 'SecurityError') {
    toast('Berkas sudah disiapkan — tekan Bagikan sekali lagi', 'info', 4500); return;
  }
  toast(`Gagal berbagi (${o.error ?? 'tanpa keterangan'}) — coba lagi`, 'err', 4500);
}

function Cell({ p, onOpen, syncTick, selMode, selected, onToggle, onCtx }: {
  p: PhotoRec; onOpen: () => void; syncTick: number | null;
  selMode: boolean; selected: boolean; onToggle: () => void; onCtx: (p: PhotoRec, x: number, y: number) => void;
}) {
  const [t, setT] = useState<Blob | null>(null);
  useEffect(() => {
    if (t) return;
    let ok = true;
    ensureThumb(p.id, false).then((b) => ok && setT(b));
    return () => { ok = false; };
  }, [p.id, p.loc, syncTick, t]);
  const url = useObjectUrl(t);
  return (
    <button className="cell" style={url ? { width: '100%', height: '100%', backgroundImage: `url(${url})` } : { width: '100%', height: '100%' }}
      onClick={selMode ? onToggle : onOpen}
      onContextMenu={(e) => { e.preventDefault(); onCtx(p, e.clientX, e.clientY); }}
      aria-label={p.childName || 'Media'} aria-pressed={selMode ? selected : undefined}>
      {selMode && <span className={`selcheck ${selected ? 'on' : ''}`}>{selected ? '✓' : ''}</span>}
      {p.kind === 'video' && <span className="vidmark">▶</span>}
      <span className={`st ${cls(p.state)}`}>{label(p)}</span>
    </button>
  );
}

function Row({ p, onOpen, syncTick, selMode, selected, onToggle, onCtx }: {
  p: PhotoRec; onOpen: () => void; syncTick: number | null;
  selMode: boolean; selected: boolean; onToggle: () => void; onCtx: (p: PhotoRec, x: number, y: number) => void;
}) {
  const [t, setT] = useState<Blob | null>(null);
  useEffect(() => {
    if (t) return;
    let ok = true;
    ensureThumb(p.id, false).then((b) => ok && setT(b));
    return () => { ok = false; };
  }, [p.id, p.loc, syncTick, t]);
  const url = useObjectUrl(t);
  return (
    <tr className={selected ? 'trsel' : ''} onClick={selMode ? onToggle : onOpen}
      onContextMenu={(e) => { e.preventDefault(); onCtx(p, e.clientX, e.clientY); }}>
      {selMode && <td className="tchk"><input type="checkbox" checked={selected} readOnly aria-label={`Pilih ${p.childName || 'media'}`} /></td>}
      <td className="tthumb">{url ? <img src={url} alt="" /> : <span className="tthumb-ph" />}</td>
      <td className="tfile">{p.kind === 'video' && <span className="tvid">▶ </span>}{p.filename || '—'}</td>
      <td>{p.childName || '—'}</td>
      <td>{p.className || '—'}</td>
      <td className="tfile">{p.activityName || '—'}</td>
      <td className="tnote">{p.note || ''}</td>
      <td>{p.deviceLabel || p.deviceId.slice(0, 8)}</td>
      <td className="twhen">{new Date(p.capturedAt).toLocaleDateString('id-ID')}</td>
      <td><span className={`tchip ${cls(p.state)}`}>{label(p)}</span></td>
    </tr>
  );
}

function Detail({ p, onClose, onEdit }: { p: PhotoRec; onClose: () => void; onEdit: () => void }) {
  const [blob, setBlob] = useState<Blob | null>(null);
  const [thumb, setThumb] = useState<Blob | null>(null);
  const [dl, setDl] = useState(false);
  const [sh, setSh] = useState(false);
  const [loaded, setLoaded] = useState(false);
  const vidRef = useRef<HTMLVideoElement>(null);
  const [frameBusy, setFrameBusy] = useState(false);
  const isVideo = p.kind === 'video';
  useEffect(() => { setLoaded(false); setBlob(null); getBlob(p.id, p.loc).then((b) => { setBlob(b); setLoaded(true); }); }, [p.id, p.loc]);
  useEffect(() => { if (!blob && !isVideo) ensureThumb(p.id, true).then(setThumb); }, [p.id, blob, isVideo]);
  useEffect(() => { prefetchExportBlob(p); }, [p.id, p.loc, p.size]);
  const url = useObjectUrl(isVideo ? blob : blob ?? thumb);
  const missingLocal = loaded && !blob && p.loc !== 'none';
  const remoteOnly = p.loc === 'none' || missingLocal;
  const when = new Date(p.capturedAt).toLocaleString('id-ID');
  return (
    <div className="modal" onClick={onClose}>
      <div className="sheet" onClick={(e) => e.stopPropagation()}>
        {isVideo ? (
          <video ref={vidRef} src={blob ? (url ?? undefined) : `/api/photos/${p.id}/content`} controls playsInline preload="metadata" />
        ) : url ? <img src={url} alt={p.childName} /> : <p className="empty">{remoteOnly ? 'Foto ada di cloud. Unduh untuk melihatnya.' : 'Berkas lokal tidak ditemukan.'}</p>}
        {isVideo && (
          <button className="btn block" style={{ marginTop: 8 }} disabled={frameBusy} onClick={async () => {
            setFrameBusy(true);
            try {
              const r = await exportVideoFrame(p, vidRef.current?.currentTime ?? 0, vidRef.current);
              toast(`Frame tersimpan sebagai foto: ${r.filename}`, 'ok', 4500);
            } catch (e: any) { toast(e?.message ?? 'Gagal mengambil frame.', 'err', 4500); }
            finally { setFrameBusy(false); }
          }}><Camera size={16} />{frameBusy ? 'Mengambil frame… (video besar bisa lama)' : 'Jadikan foto frame saat ini (posisi pemutar)'}</button>
        )}
        {!isVideo && remoteOnly && (
          <button className="btn primary block" style={{ marginTop: 8 }} disabled={dl} onClick={async () => {
            setDl(true);
            try { setBlob(await downloadFull(p)); }
            catch (e: any) { toast(e?.status === 0 ? 'Tidak ada koneksi.' : e?.message || 'Gagal mengunduh foto.', 'err'); }
            finally { setDl(false); }
          }}><Download size={18} />{dl ? 'Mengunduh…' : 'Unduh foto asli ke perangkat ini'}</button>
        )}
        {isVideo && !blob && (
          <button className="btn block" style={{ marginTop: 8 }} disabled={dl} onClick={async () => {
            setDl(true);
            try { setBlob(await downloadFull(p)); }
            catch (e: any) { toast(e?.status === 0 ? 'Tidak ada koneksi.' : e?.message || 'Gagal mengunduh video.', 'err'); }
            finally { setDl(false); }
          }}><Download size={18} />{dl ? 'Menyimpan…' : 'Simpan salinan di perangkat ini (untuk offline)'}</button>
        )}
        <h2>{p.filename || 'Draft belum diberi nama'}</h2>
        <div className="kv"><span>Jenis</span><b>{isVideo ? 'Video' : 'Foto'}</b></div>
        <div className="kv"><span>Nama</span><b>{p.childName || '—'}</b></div>
        <div className="kv"><span>Kelas / Project</span><b>{[p.className, p.activityName].filter(Boolean).join(' · ') || '—'}</b></div>
        {p.note && <div className="kv"><span>Catatan</span><b>{p.note}</b></div>}
        <div className="kv"><span>Diambil</span><b>{when}</b></div>
        <div className="kv"><span>Ukuran</span><b>{formatBytes(p.size)}</b></div>
        <div className="kv"><span>Perangkat</span><b>{p.deviceLabel || p.deviceId.slice(0, 8)}</b></div>
        <div className="kv"><span>Status</span><b>{label(p)}</b></div>
        {p.lastError && <p className="err-text">{p.lastError}</p>}
        <div className="row wrap" style={{ marginTop: 12 }}>
          <button className="btn" onClick={onEdit}><Pencil size={18} />{p.state === 'needs_review' ? 'Beri nama' : 'Ubah'}</button>
          {(p.state === 'upload_failed' || p.state === 'quota_blocked') && <button className="btn" onClick={() => { retryAll(); onClose(); }}><RefreshCw size={18} />Coba lagi</button>}
          <button className="btn" disabled={sh} onClick={async () => {
            setSh(true);
            try { shareToast(await sharePhoto(p)); }
            finally { setSh(false); }
          }}><Share2 size={18} />{sh ? 'Menyiapkan…' : 'Bagikan'}</button>
          <button className="btn" onClick={async () => { const ok = await exportPhoto(p); toast(ok ? 'Diunduh' : 'Gagal mengekspor', ok ? 'ok' : 'err'); }}><Download size={18} />Ekspor</button>
          <button className="btn danger" onClick={async () => {
            const msg = p.state === 'synced' ? 'Hapus item ini dari perangkat DAN dari cloud? Tindakan ini tidak dapat dibatalkan.' : 'Hapus item ini dari perangkat? Tindakan ini tidak dapat dibatalkan.';
            if (!confirm(msg)) return;
            try { await removePhoto(p.id); onClose(); } catch (e: any) { toast(e.message, 'err'); }
          }}><Trash2 size={18} />Hapus</button>
        </div>
      </div>
    </div>
  );
}

export function GalleryScreen({ account, settings, back, go }: { account: Account; settings: Settings; back: () => void; go: (s: any, id?: string) => void }) {
  const [f, setF] = useState<F>('all');
  const [q, setQ] = useState('');
  const dq = useDeferredValue(q);
  const [proj, setProj] = useState('');
  const [clsF, setClsF] = useState('');
  const [dev, setDev] = useState('');
  const [preset, setPreset] = useState<Preset>('');
  const [sortKey, setSortKey] = useState<SortKey>('captured');
  const [sortDir, setSortDir] = useState<SortDir>('desc');
  const [showFilters, setShowFilters] = useState(false);
  const [showSort, setShowSort] = useState(false);
  const [open, setOpen] = useState<string | null>(null);
  const [exp, setExp] = useState<string | null>(null);

  const [selMode, setSelMode] = useState(false);
  const [selIds, setSelIds] = useState<Set<string>>(new Set());
  const [bulkProject, setBulkProject] = useState(false);
  const [bulkClass, setBulkClass] = useState(false);
  const [bulkClassName, setBulkClassName] = useState('');
  const [bulkBusy, setBulkBusy] = useState(false);

  const [view, setView] = useState<'grid' | 'tabel'>('grid');
  const [rows, setRows] = useState(200);

  // impor manual (keluhan lapangan: foto dari guru/staf lain)
  const fileRef = useRef<HTMLInputElement>(null);
  const [upl, setUpl] = useState<string | null>(null);

  // klik kanan (PC) & modal informasi sistem
  const [ctx, setCtx] = useState<{ p: PhotoRec; x: number; y: number } | null>(null);
  const [showSys, setShowSys] = useState(false);

  const photos = useDb(() => listPhotos(account.id), [account.id], []);
  const projects = useDb(() => listProjects(account.id), [account.id], []);
  const syncTick = useSyncExternalStore(subscribeSync, getSyncStatus).lastSyncAt;

  useEffect(() => { void pruneThumbs(3000); }, []);
  useEffect(() => { setRows(200); }, [dq, f, proj, clsF, dev, preset, sortKey, sortDir]);

  const tokens = useMemo(() => tokenize(dq), [dq]);
  const range = useMemo(() => presetRange(preset), [preset]);
  const filters = useMemo<Filters>(() => ({ tokens, className: clsF, project: proj, device: dev, from: range.from, to: range.to }), [tokens, clsF, proj, dev, range.from, range.to]);

  const matched = useMemo(() => photos.filter((p) => photoMatches(p, filters)), [photos, filters]);
  const counts = useMemo(() => {
    const c = { all: 0, review: 0, pending: 0, synced: 0, failed: 0 } as Record<F, number>;
    for (const p of matched) {
      if (p.state === 'delete_pending') continue;
      c.all++;
      if (p.state === 'needs_review') c.review++;
      else if (p.state === 'ready_to_upload' || p.state === 'uploading') c.pending++;
      else if (p.state === 'synced') c.synced++;
      else c.failed++;
    }
    return c;
  }, [matched]);
  const filtered = useMemo(() => matched.filter((p) => matchS(f, p)), [matched, f]);
  const sorted = useMemo(() => sortPhotos(filtered, sortKey, sortDir), [filtered, sortKey, sortDir]);

  const classes = useMemo(() => Array.from(new Set(photos.map((p) => p.className).filter(Boolean))).sort((a, b) => a.localeCompare(b)), [photos]);
  const devices = useMemo(() => {
    const m = new Map<string, string>();
    for (const p of photos) if (!m.has(p.deviceId)) m.set(p.deviceId, p.deviceLabel || p.deviceId.slice(0, 8));
    return [...m.entries()].map(([id, l]) => ({ id, label: l })).sort((a, b) => a.label.localeCompare(b.label));
  }, [photos]);
  const hasNoProject = photos.some((p) => !p.activityName && p.state !== 'delete_pending');

  const activeFilters = (clsF ? 1 : 0) + (proj ? 1 : 0) + (dev ? 1 : 0) + (preset ? 1 : 0) + (tokens.length ? 1 : 0);
  const sortLabel = SORTS.find(([k]) => k === sortKey)?.[1] ?? 'Waktu ambil';
  const sel = photos.find((p) => p.id === open);

  function toggleSel(id: string) {
    setSelIds((prev) => { const n = new Set(prev); if (n.has(id)) n.delete(id); else n.add(id); return n; });
  }
  function exitSel() { setSelMode(false); setSelIds(new Set()); }

  const onCtx = (p: PhotoRec, x: number, y: number) => setCtx({ p, x, y });

  const ctxItems = (p: PhotoRec): CtxItem[] => [
    { label: 'Buka', icon: <Eye size={16} />, onClick: () => setOpen(p.id) },
    { label: p.state === 'needs_review' ? 'Beri nama…' : 'Ubah nama / project…', icon: <Pencil size={16} />, onClick: () => go('review', p.id) },
    { label: 'Bagikan', icon: <Share2 size={16} />, onClick: () => { void sharePhoto(p).then(shareToast); } },
    { label: 'Ekspor (unduh)', icon: <Download size={16} />, onClick: () => { void exportPhoto(p).then((ok) => toast(ok ? 'Diunduh' : 'Gagal mengekspor', ok ? 'ok' : 'err')); } },
    {
      label: 'Hapus', icon: <Trash2 size={16} />, danger: true,
      onClick: () => {
        const msg = p.state === 'synced' ? 'Hapus item ini dari perangkat DAN dari cloud? Tindakan ini tidak dapat dibatalkan.' : 'Hapus item ini dari perangkat? Tindakan ini tidak dapat dibatalkan.';
        if (!confirm(msg)) return;
        void removePhoto(p.id).catch((e: any) => toast(e?.message ?? 'Gagal menghapus', 'err'));
      },
    },
  ];

  async function onUpload(e: React.ChangeEvent<HTMLInputElement>) {
    const files = Array.from(e.target.files ?? []);
    e.target.value = '';
    if (!files.length || upl !== null) return;
    const tier = getWorkspaceCompression();
    const videos = files.filter((x) => x.type.startsWith('video/'));
    let compressVideos = false;
    if (videos.length && tier !== 'original') {
      compressVideos = confirm(
        `Kompres ${videos.length} video sesuai pengaturan workspace?\n\n` +
        'Proses berjalan SEBANDING DURASI VIDEO (video 2 menit ± perlu 2 menit) dan layar harus tetap menyala.\n\n' +
        'OK = kompres (hemat kuota) · Batal = simpan apa adanya.',
      );
    }
    let ok = 0;
    const errs: string[] = [];
    const notes: string[] = [];
    let first: PhotoRec | null = null;
    for (let i = 0; i < files.length; i++) {
      const file = files[i];
      const label = file.name || `berkas ${i + 1}`;
      try {
        setUpl(`${i + 1}/${files.length}`);
        const r = await importMediaFile(account.id, file, settings.activityName, {
          compressVideo: compressVideos,
          onProgress: (pct, msg) => setUpl(`${i + 1}/${files.length} · ${msg} ${pct}%`),
        });
        if (!first) first = r.rec;
        ok++;
        for (const n of r.notes) if (!notes.includes(n)) notes.push(n);
      } catch (err: any) {
        errs.push(`${label}: ${err?.message ?? 'gagal'}`);
      }
    }
    setUpl(null);
    if (ok) toast(`${ok} berkas diimpor — menunggu diberi nama${errs.length ? `, ${errs.length} gagal` : ''}`, errs.length ? 'info' : 'ok', 4500);
    if (notes.length) toast(notes[0], 'info', 5000);
    if (errs.length) toast(errs[0], 'err', 5000);
    if (first) go('review', first.id);
  }

  async function exportCurrent() {
    if (exp !== null || sorted.length === 0) return;
    setExp('0');
    try {
      const ids = new Set(sorted.map((p) => p.id));
      const r = await exportAllZip(account.id, (d, t) => setExp(`${d}/${t}`), { where: (p) => ids.has(p.id), folders: true });
      toast(r.failed ? `${r.ok} item masuk ZIP, ${r.failed} gagal` : `${r.ok} item diekspor sesuai tampilan (folder per kelas + CSV)`, r.failed ? 'err' : 'ok', 5000);
    } catch { toast('Ekspor gagal. Coba lagi.', 'err'); }
    finally { setExp(null); }
  }

  async function doExportSel() {
    if (exp !== null || selIds.size === 0) return;
    setExp('0');
    try {
      const ids = new Set(selIds);
      const r = await exportAllZip(account.id, (d, t) => setExp(`${d}/${t}`), { where: (p) => ids.has(p.id), folders: true });
      toast(r.failed ? `${r.ok} item masuk ZIP, ${r.failed} gagal` : `${r.ok} item terpilih diekspor (folder per kelas + CSV)`, r.failed ? 'err' : 'ok', 5000);
      exitSel();
    } catch { toast('Ekspor gagal. Coba lagi.', 'err'); }
    finally { setExp(null); }
  }

  async function doShareSel() {
    if (!selIds.size || bulkBusy) return;
    if (selIds.size > 10) { toast('Maksimal 10 berkas sekali berbagi — pilih lebih sedikit, atau pakai Ekspor ZIP.', 'info', 4500); return; }
    setBulkBusy(true);
    try {
      const list = [...selIds].map((id) => photos.find((p) => p.id === id)).filter((p): p is PhotoRec => !!p);
      const r = await shareSelected(list);
      shareToast(r.outcome, `${r.ok} berkas dibagikan`);
      if (r.outcome.result === 'shared') exitSel();
    } finally { setBulkBusy(false); }
  }

  async function applyBulkProject(project: string) {
    setBulkProject(false);
    setBulkBusy(true);
    try {
      const r = await bulkEditMeta(account.id, [...selIds], { project });
      toast(r.skipped ? `${r.changed} item dipindahkan, ${r.skipped} dilewati (sedang mengunggah)` : `${r.changed} item dipindahkan ke ${project || 'tanpa project'}`, 'ok', 4000);
      exitSel();
    } catch (e: any) { toast(e?.message ?? 'Gagal memindahkan.', 'err'); }
    finally { setBulkBusy(false); }
  }

  async function applyBulkClass() {
    const v = validateClass(bulkClassName);
    if (!v.ok) { toast(v.error, 'err'); return; }
    setBulkClass(false);
    setBulkBusy(true);
    try {
      const r = await bulkEditMeta(account.id, [...selIds], { className: v.value });
      toast(r.skipped ? `${r.changed} item diperbarui, ${r.skipped} dilewati (sedang mengunggah)` : `${r.changed} item diperbarui`, 'ok', 4000);
      exitSel();
    } catch (e: any) { toast(e?.message ?? 'Gagal memperbarui.', 'err'); }
    finally { setBulkBusy(false); }
  }

  async function doBulkRemove() {
    const list = [...selIds].map((id) => photos.find((p) => p.id === id)).filter((p): p is PhotoRec => !!p);
    if (!list.length) return;
    const nCloud = list.filter((p) => p.state === 'synced').length;
    const nLocal = list.length - nCloud;
    const msg = `Hapus ${list.length} item terpilih?\n` +
      (nCloud ? `${nCloud} di antaranya juga dihapus dari CLOUD (seluruh perangkat).\n` : '') +
      (nLocal ? `${nLocal} hanya ada di perangkat ini dan TIDAK bisa dikembalikan.` : 'Tindakan ini tidak dapat dibatalkan.');
    if (!confirm(msg)) return;
    setBulkBusy(true);
    try {
      const r = await bulkRemove(account.id, [...selIds]);
      toast(`${r.removed} item dihapus${r.skipped ? `, ${r.skipped} dilewati (sedang mengunggah)` : ''}`, 'ok', 4000);
      exitSel();
    } finally { setBulkBusy(false); }
  }

  return (
    <div className="screen">
      <Bar title="Galeri" onBack={back}
        right={!selMode ? (<>
          <button className="icon-btn" onClick={() => setShowSys(true)} aria-label="Informasi sistem" title="Informasi sistem &amp; kemampuan kamera"><Info size={20} /></button>
          {sorted.length > 0 && <button className="icon-btn" onClick={exportCurrent} disabled={exp !== null} aria-label="Ekspor yang tampil (ZIP + CSV)" title="Ekspor ZIP"><Download size={20} /></button>}
        </>) : undefined} />

      <div className="gsearch">
        <Search size={18} />
        <input className="input" style={{ flex: 1, minWidth: 0 }} value={q} onChange={(e) => setQ(e.target.value)}
          placeholder="Cari: nama, kelas, project, catatan…" enterKeyHint="search" aria-label="Pencarian" />
        {q && <button className="icon-btn" onClick={() => setQ('')} aria-label="Hapus pencarian">✕</button>}
      </div>

      <div className="tabs">{FILTERS.map(([k, l]) => <button key={k} className={f === k ? 'sel' : ''} onClick={() => setF(k)}>{l} ({counts[k]})</button>)}</div>

      {projects.length > 0 && (
        <div className="chips-row">
          <button className={`chip ${proj === '' ? 'sel' : ''}`} onClick={() => setProj('')}>Semua project</button>
          {projects.map((p) => <button key={p.id} className={`chip ${proj === p.name ? 'sel' : ''}`} onClick={() => setProj(p.name)}>{p.name}</button>)}
          {hasNoProject && <button className={`chip ${proj === NOPROJ ? 'sel' : ''}`} onClick={() => setProj(NOPROJ)}>— tanpa project</button>}
        </div>
      )}

      <div className="fbar">
        <button className="btn" onClick={() => setShowFilters(true)}><SlidersHorizontal size={16} />Saring{activeFilters ? ` (${activeFilters})` : ''}</button>
        <button className="btn sortbtn" onClick={() => setShowSort(true)} title={`Urutkan: ${sortLabel}`} aria-label="Urutkan">
          <ArrowDownUp size={16} /><span className="sortlbl">{sortLabel} {sortDir === 'asc' ? '↑' : '↓'}</span>
        </button>
        <span className="spacer" />
        <button className="btn" onClick={() => setSelMode(true)} disabled={sorted.length === 0}><CheckSquare size={16} />Pilih</button>
        <button className="btn" onClick={() => fileRef.current?.click()} disabled={upl !== null}><Upload size={16} />Impor</button>
      </div>
      <div className="fbar">
        <span className="hint">{sorted.length} item</span>
        <span className="spacer" />
        <button className={`btn ${view === 'grid' ? 'primary' : ''}`} onClick={() => setView('grid')} aria-label="Tampilan kisi" aria-pressed={view === 'grid'} title="Tampilan kisi"><LayoutGrid size={16} /></button>
        <button className={`btn ${view === 'tabel' ? 'primary' : ''}`} onClick={() => setView('tabel')} aria-label="Tampilan tabel" aria-pressed={view === 'tabel'} title="Tampilan tabel"><List size={16} /></button>
      </div>
      <input ref={fileRef} type="file" accept="image/*,video/*" multiple style={{ display: 'none' }} onChange={onUpload} />
      {(exp !== null || upl !== null) && <p className="hint" style={{ padding: '6px 12px', margin: 0 }}>{upl !== null ? `Mengimpor… ${upl}` : `Menyiapkan ZIP… ${exp}`}</p>}

      {photos.length === 0 ? (
        <div style={{ padding: 16 }}>
          <p className="empty">Belum ada foto. Motret dari kamera, atau impor foto/video dari perangkat.</p>
          <button className="btn block" onClick={() => fileRef.current?.click()} disabled={upl !== null}><Upload size={18} />Impor foto / video dari perangkat</button>
        </div>
      ) : sorted.length === 0 ? (
        <p className="empty">Tidak ada yang cocok. Coba ubah pencarian atau saringan.</p>
      ) : view === 'tabel' ? (
        <div className="tscroll">
          <table className="tbl">
            <thead>
              <tr>
                {selMode && <th />}
                <th />
                <th>Nama file</th><th>Anak</th><th>Kelas</th><th>Project</th><th>Catatan</th><th>Perangkat</th><th>Tanggal</th><th>Status</th>
              </tr>
            </thead>
            <tbody>
              {sorted.slice(0, rows).map((p) => (
                <Row key={p.id} p={p} syncTick={syncTick} selMode={selMode} selected={selIds.has(p.id)}
                  onToggle={() => toggleSel(p.id)} onOpen={() => setOpen(p.id)} onCtx={onCtx} />
              ))}
            </tbody>
          </table>
          {sorted.length > rows && (
            <button className="btn tmore" onClick={() => setRows((r) => r + 200)}>
              Tampilkan {Math.min(200, sorted.length - rows)} baris lagi ({rows} dari {sorted.length})
            </button>
          )}
        </div>
      ) : (
        <VirtualGrid items={sorted} keyOf={(p) => p.id} ariaLabel="Galeri"
          render={(p) => <Cell p={p} syncTick={syncTick} selMode={selMode} selected={selIds.has(p.id)}
            onToggle={() => toggleSel(p.id)} onOpen={() => setOpen(p.id)} onCtx={onCtx} />} />
      )}

      {selMode && (
        <div className="selbar">
          <div className="row" style={{ marginBottom: 6 }}>
            <button className="btn" onClick={exitSel}><X size={16} />Batal</button>
            <span className="hint" style={{ flex: 1, textAlign: 'center' }}><b>{selIds.size}</b> dipilih</span>
            <button className="btn" onClick={() => setSelIds(new Set(sorted.map((p) => p.id)))}>Pilih semua ({sorted.length})</button>
          </div>
          <div className="row wrap">
            <button className="btn" disabled={!selIds.size || bulkBusy} onClick={doShareSel}><Share2 size={16} />Bagikan</button>
            <button className="btn" disabled={!selIds.size || bulkBusy} onClick={doExportSel}><Download size={16} />Ekspor</button>
            <button className="btn" disabled={!selIds.size || bulkBusy} onClick={() => setBulkProject(true)}>Project…</button>
            <button className="btn" disabled={!selIds.size || bulkBusy} onClick={() => { setBulkClassName(''); setBulkClass(true); }}>Kelas…</button>
            <button className="btn danger" disabled={!selIds.size || bulkBusy} onClick={doBulkRemove}><Trash2 size={16} />Hapus</button>
          </div>
        </div>
      )}

      {showFilters && (
        <div className="modal" onClick={() => setShowFilters(false)}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b>Saring galeri</b>
            <p className="fs-section">Kelas</p>
            <div className="row wrap">
              <button className={`chip ${!clsF ? 'sel' : ''}`} onClick={() => setClsF('')}>Semua</button>
              {classes.map((c) => <button key={c} className={`chip ${clsF === c ? 'sel' : ''}`} onClick={() => setClsF(c)}>{c}</button>)}
            </div>
            <p className="fs-section">Perangkat pengambil</p>
            <div className="row wrap">
              <button className={`chip ${!dev ? 'sel' : ''}`} onClick={() => setDev('')}>Semua</button>
              {devices.map((d) => <button key={d.id} className={`chip ${dev === d.id ? 'sel' : ''}`} onClick={() => setDev(d.id)}>{d.label}</button>)}
            </div>
            <p className="fs-section">Periode</p>
            <div className="row wrap">
              {PRESETS.map(([p, l]) => <button key={p} className={`chip ${preset === p ? 'sel' : ''}`} onClick={() => setPreset(p)}>{l}</button>)}
            </div>
            <p className="hint">Nama anak spesifik tinggal diketik di kotak pencarian.</p>
            <button className="btn block" style={{ marginTop: 10 }} onClick={() => { setClsF(''); setDev(''); setPreset(''); }}>Reset saringan</button>
            <button className="btn primary block" style={{ marginTop: 8 }} onClick={() => setShowFilters(false)}>Selesai ({sorted.length} item)</button>
          </div>
        </div>
      )}

      {showSort && (
        <div className="modal" onClick={() => setShowSort(false)}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b>Urutkan</b>
            {SORTS.map(([k, l]) => (
              <button key={k} className="list-item" onClick={() => setSortKey(k)}>
                <span style={{ flex: 1 }}>{l}</span>
                {sortKey === k && <span className="chip sel">{sortDir === 'asc' ? '↑ naik' : '↓ turun'}</span>}
              </button>
            ))}
            <button className="btn block" style={{ marginTop: 8 }} onClick={() => setSortDir((d) => (d === 'asc' ? 'desc' : 'asc'))}>
              Balik arah: {sortDir === 'asc' ? 'naik → turun' : 'turun → naik'}
            </button>
          </div>
        </div>
      )}

      {bulkProject && (
        <div className="modal" onClick={() => setBulkProject(false)}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b>Pindahkan {selIds.size} item ke project:</b>
            <button className="list-item" onClick={() => applyBulkProject('')}><span style={{ flex: 1 }}>Tanpa project</span></button>
            {projects.map((p) => (
              <button key={p.id} className="list-item" onClick={() => applyBulkProject(p.name)}>
                <span style={{ flex: 1 }}>{p.name}</span>
              </button>
            ))}
            <button className="btn block" style={{ marginTop: 10 }} onClick={() => setBulkProject(false)}>Batal</button>
          </div>
        </div>
      )}

      {bulkClass && (
        <div className="modal" onClick={() => setBulkClass(false)}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b>Ubah kelas {selIds.size} item</b>
            <div className="field" style={{ marginTop: 10 }}>
              <label htmlFor="bcls">Kelas baru (kosongkan untuk menghapus kelas)</label>
              <input id="bcls" className="input" value={bulkClassName} onChange={(e) => setBulkClassName(e.target.value)} placeholder="cth: 6B" />
              <div className="row wrap" style={{ marginTop: 6 }}>
                {classes.map((c) => <button key={c} className={`chip ${bulkClassName === c ? 'sel' : ''}`} onClick={() => setBulkClassName(c)}>{c}</button>)}
              </div>
            </div>
            <div className="row">
              <button className="btn primary" style={{ flex: 1 }} disabled={bulkBusy} onClick={applyBulkClass}>Terapkan</button>
              <button className="btn" onClick={() => setBulkClass(false)}>Batal</button>
            </div>
          </div>
        </div>
      )}

      {ctx && <ContextMenu x={ctx.x} y={ctx.y} items={ctxItems(ctx.p)} onClose={() => setCtx(null)} />}
      {showSys && <SystemInfoModal onClose={() => setShowSys(false)} />}
      {sel && <Detail p={sel} onClose={() => setOpen(null)} onEdit={() => { setOpen(null); go('review', sel.id); }} />}
    </div>
  );
}
