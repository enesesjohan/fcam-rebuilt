import { useEffect, useMemo, useRef, useState } from 'react';
import { Trash2 } from 'lucide-react';
import { appConfirm } from '../components/Dialog';
import { editDistance, nameKey, validateName, type ProjectType } from '../../shared/validation';
import { Bar } from '../components/Bar';
import { FrameStrip } from '../components/FrameStrip';
import { getBlob } from '../lib/blobstore';
import { getPhoto, listChildren, listPhotos, listProjects } from '../lib/db';
import { useDb, useObjectUrl } from '../lib/hooks';
import { discardDraft, ensureThumb, exportVideoFrame, finalizeDraft, updateMeta } from '../lib/photos';
import { nextChild } from '../lib/seq';
import { isProjectLimited } from '../lib/sync'; // R44: pembatasan project per perangkat
import { toast } from '../lib/toast';
import type { Account, PhotoRec } from '../lib/types';
import type { Settings } from '../lib/settings';

interface P { account: Account; id: string; back: () => void; toCamera: () => void; settings: Settings; setSettings: (p: Partial<Settings>) => void }

export function ReviewScreen({ account, id, back, toCamera, settings, setSettings }: P) {
  const rec = useDb(() => getPhoto(id), [id], undefined as PhotoRec | undefined);
  const children = useDb(() => listChildren(account.id), [account.id], []);
  const projects = useDb(() => listProjects(account.id), [account.id], []);
  const [blob, setBlob] = useState<Blob | null>(null);
  const url = useObjectUrl(blob);
  const [name, setName] = useState('');
  const [cls, setCls] = useState('');
  const [act, setAct] = useState('');
  const [note, setNote] = useState('');
  const [init, setInit] = useState(false);
  const [fromChecklist, setFromChecklist] = useState(false);
  const [focus, setFocus] = useState(false);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');
  const vidRef = useRef<HTMLVideoElement>(null);
  const [frameBusy, setFrameBusy] = useState(false);
  // R38: dua tab pasca-jepret — Data anak / Judul kegiatan.
  // null = belum dipilih user; turunannya: project umum langsung ke tab Judul kegiatan.
  const [tab, setTab] = useState<'anak' | 'judul' | null>(null);

  const isVideo = rec?.kind === 'video';
  const isAudio = !!rec && (rec.kind === 'audio' || rec.mime.startsWith('audio/')); // Rilis 20

  useEffect(() => { if (rec) getBlob(rec.id, rec.loc).then((b) => (b ? setBlob(b) : ensureThumb(rec.id).then(setBlob))); }, [rec?.id]); // eslint-disable-line
  useEffect(() => {
    if (rec && !init) {
      if (!rec.childName && rec.state === 'needs_review' && settings.pendingChild) {
        setName(settings.pendingChild.name);
        setCls(settings.pendingChild.className);
        setAct(rec.activityName);
        setFromChecklist(true);
        setSettings({ pendingChild: null });
      } else {
        setName(rec.childName); setCls(rec.className); setAct(rec.activityName);
      }
      setNote(rec.note ?? '');
      setInit(true);
    }
  }, [rec, init, settings.pendingChild, setSettings]);

  const editing = !!rec && rec.state !== 'needs_review';
  const ptype: ProjectType = (rec && projects.find((p) => p.name === rec.activityName)?.type) || 'per_anak';
  const isUmum = ptype === 'umum';
  const showNote = ptype === 'per_anak_catatan' || isUmum;
  const curTab = tab ?? (isUmum ? 'judul' : 'anak');

  const q = nameKey(name);
  const suggestions = useMemo(() => {
    const list = [...children].sort((a, b) => b.lastUsedAt - a.lastUsedAt);
    const f = q ? list.filter((c) => nameKey(c.name).includes(q)) : list;
    return f.slice(0, 6);
  }, [children, q]);
  const exact = children.find((c) => nameKey(c.name) === q);
  const similar = !exact && q.length >= 3 ? children.find((c) => editDistance(nameKey(c.name), q) <= 1) : undefined;
  const vname = validateName(name);
  const valid = isUmum ? true : vname.ok;

  async function save() {
    setBusy(true); setErr('');
    try {
      // R44: perangkat dibatasi admin — project bebas-teks harus termasuk penetapan
      // (mencegah foto terjebak gagal unggah karena project tak diizinkan).
      if (isProjectLimited() && act && !projects.some((p) => nameKey(p.name) === nameKey(act))) {
        setErr('Project itu tidak diizinkan untuk perangkat ini. Pilih dari daftar yang tersedia atau kosongkan.');
        return;
      }
      const meta = { childName: isUmum ? '' : name, className: isUmum ? '' : cls, activityName: act, note };
      if (editing) { await updateMeta(id, meta, !isUmum); toast('Perubahan disimpan', 'ok'); back(); return; }
      await finalizeDraft(id, meta, !isUmum);
      toast(isUmum ? 'Tersimpan' : `Tersimpan: ${name}`, 'ok', 1500);
      if (fromChecklist && settings.seq !== false && !isUmum && name) {
        const kids = await listChildren(account.id);
        const justKey = nameKey(name);
        const justRec = kids.find((k) => nameKey(k.name) === justKey);
        const all = await listPhotos(account.id);
        const shot = new Set(
          all.filter((p) => p.state !== 'delete_pending' && p.childName && (!act || p.activityName === act))
            .map((p) => nameKey(p.childName)),
        );
        const nxt = nextChild(kids, shot, justKey, justRec?.className);
        if (nxt) { setSettings({ pendingChild: { name: nxt.name, className: nxt.className } }); toast(`Berikutnya: ${nxt.name}`, 'info', 1800); }
        else { setSettings({ pendingChild: null }); toast('Semua anak dalam project ini sudah difoto 🎉', 'ok', 2600); }
      } else {
        setSettings({ pendingChild: null });
      }
      toCamera();
    } catch (e: any) { setErr(e?.message ?? 'Gagal menyimpan.'); } finally { setBusy(false); }
  }
  async function retake() { await discardDraft(id); if (isAudio) back(); else toCamera(); }
  async function discard() {
    if (await appConfirm(`Buang ${isVideo ? 'video' : isAudio ? 'rekaman audio' : 'foto'} ini? Akan dihapus dari perangkat dan tidak bisa dikembalikan.`, { title: 'Buang hasil', danger: true, okLabel: 'Buang' })) await retake();
  }
  async function grabFrame() {
    if (!rec) return;
    setFrameBusy(true);
    try {
      const r = await exportVideoFrame(rec, vidRef.current?.currentTime ?? 0, vidRef.current);
      toast(`Frame tersimpan sebagai foto: ${r.filename}`, 'ok', 4000);
    } catch (e: any) { toast(e?.message ?? 'Gagal mengambil frame.', 'err', 4000); }
    finally { setFrameBusy(false); }
  }

  if (!rec) return <div className="screen"><Bar title="Foto" onBack={back} /><p className="empty">Tidak ditemukan.</p></div>;

  return (
    <div className="screen">
      <Bar title={editing ? 'Ubah info' : isAudio ? 'Beri nama audio' : isVideo ? 'Beri nama video' : 'Beri nama foto'} onBack={back}
        right={!editing ? <button className="icon-btn" onClick={discard} aria-label="Buang"><Trash2 size={22} /></button> : undefined} />

      {/* Semua isi dalam SATU area gulir; tombol simpan menempel di dasar layar — tak mungkin tertutup. */}
      <div className="scroll">
        <div className="rev-media">
          {isAudio
            ? <audio controls preload="metadata" src={url ?? `/api/photos/${id}/content`} />
            : url && (isVideo
              ? <video ref={vidRef} src={url} controls playsInline preload="metadata" />
              : <img src={url} alt="Hasil foto" />)}
        </div>
        {isVideo && (blob
          ? <FrameStrip blob={blob} playerRef={vidRef} onGrab={grabFrame} grabBusy={frameBusy} />
          : <p className="hint" style={{ marginTop: 10, marginBottom: 0 }}>Memuat video untuk strip film…</p>
        )}

        <div className="panel" style={{ marginTop: 12 }}>
          {/* R38: dua tab pasca-jepret. Tab 1 = identitas anak; tab 2 = judul kegiatan. */}
          <div className="seg" role="tablist" aria-label="Info hasil" style={{ marginBottom: 12 }}>
            <button role="tab" aria-selected={curTab === 'anak'} className={curTab === 'anak' ? 'sel' : ''} onClick={() => setTab('anak')}>Data anak</button>
            <button role="tab" aria-selected={curTab === 'judul'} className={curTab === 'judul' ? 'sel' : ''} onClick={() => setTab('judul')}>Judul kegiatan</button>
          </div>

          {curTab === 'anak' ? (<>
            {!isUmum && (
              <div className="field">
                <label htmlFor="name">Nama anak</label>
                <input id="name" className="input big" value={name} autoComplete="off" enterKeyHint="done"
                  onChange={(e) => setName(e.target.value)} onFocus={() => setFocus(true)} onBlur={() => setTimeout(() => setFocus(false), 150)} placeholder="Ketik atau pilih nama" />
                {focus && suggestions.length > 0 && !exact && (
                  <div className="suggest">
                    {suggestions.map((c) => (
                      <button key={c.id} onMouseDown={(e) => e.preventDefault()} onClick={() => { setName(c.name); if (c.className) setCls(c.className); }}>
                        <span>{c.name}</span><span className="dim">{c.className}</span>
                      </button>
                    ))}
                  </div>
                )}
                {fromChecklist && !editing && <p className="hint" style={{ color: 'var(--ok)' }}>Nama terisi otomatis dari checklist.</p>}
                {similar && <p className="hint">Mirip dengan <button className="chip" onClick={() => { setName(similar.name); if (similar.className) setCls(similar.className); }}>{similar.name}</button> — pakai nama ini?</p>}
                {name && !valid && <p className="err-text">{vname.ok ? '' : vname.error}</p>}
                {valid && !exact && <p className="hint">Nama baru akan ditambahkan ke daftar.</p>}
              </div>
            )}
            {isUmum && <p className="hint" style={{ marginBottom: 12 }}>Project dokumentasi umum — tanpa nama anak.</p>}
            {!isUmum && (
              <div className="field"><label htmlFor="cls">Kelas (opsional)</label>
                <input id="cls" className="input" value={cls} onChange={(e) => setCls(e.target.value)} placeholder="6A" /></div>
            )}
          </>) : (<>
            <div className="field"><label htmlFor="act">Project (opsional)</label>
              <input id="act" className="input" list="acts" value={act} onChange={(e) => setAct(e.target.value)} />
              <datalist id="acts">{projects.map((p) => <option key={p.id} value={p.name} />)}</datalist>
              {isProjectLimited() && <p className="hint">Perangkat ini dibatasi admin — hanya project yang diizinkan yang bisa dipakai.</p>}</div>
            {showNote && (
              <div className="field"><label htmlFor="note">{isUmum ? 'Judul / keterangan (opsional)' : 'Catatan (mis. cita-cita)'}</label>
                <input id="note" className="input" value={note} maxLength={200} onChange={(e) => setNote(e.target.value)}
                  placeholder={isUmum ? 'cth: Upacara 17 Agustus' : 'cth: Ingin jadi pilot'} /></div>
            )}
            {!isUmum && !valid && <p className="err-text">Nama anak belum valid — isi dulu di tab <b>Data anak</b>.</p>}
          </>)}
          {err && <p className="err-text" role="alert">{err}</p>}
          {rec.filename && <p className="hint">Nama file saat ini: {rec.filename}</p>}
          <p className="hint">Perangkat: {rec.deviceLabel || rec.deviceId.slice(0, 8)} (tercatat di metadata)</p>
        </div>
      </div>

      <div className="footer">
        {!editing && <button className="btn" onClick={retake}>{isAudio ? 'Buang & ulangi' : isVideo ? 'Rekam ulang' : 'Ambil ulang'}</button>}
        <button className="btn primary" disabled={!valid || busy} onClick={save}>{editing ? 'Simpan perubahan' : 'Simpan & berikutnya'}</button>
      </div>
    </div>
  );
}
