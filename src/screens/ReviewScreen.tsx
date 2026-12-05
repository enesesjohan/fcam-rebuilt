import { Suspense, lazy, useEffect, useRef, useState } from 'react';
import { Trash2 } from 'lucide-react';
import { appConfirm } from '../components/Dialog';
import { nameKey } from '../../shared/validation';
import { Bar } from '../components/Bar';
// R79: FrameStrip lazy — kode strip film + lib videostudio ikut chunk tersendiri
const FrameStrip = lazy(() => import('../components/FrameStrip').then((m) => ({ default: m.FrameStrip })));
import { PreCapForm, type PreCapValue } from '../components/PreCapForm';
import { getBlob } from '../lib/blobstore';
import { getPhoto, listChildren, listPhotos, listProjects } from '../lib/db';
import { useDb, useObjectUrl } from '../lib/hooks';
import { discardDraft, ensureThumb, exportVideoFrame, finalizeDraft, updateMeta } from '../lib/photos';
import { awaitUpgrade } from '../lib/photoupgrade'; // R102: pastikan versi tajam sebelum finalisasi
import { nextChild } from '../lib/seq';
import { isProjectLimited } from '../lib/sync'; // R44: pembatasan project per perangkat
import { toast } from '../lib/toast';
import { photoNames, type Account, type PhotoRec } from '../lib/types';
import type { Settings } from '../lib/settings';

interface P { account: Account; id: string; back: () => void; toCamera: () => void; settings: Settings; setSettings: (p: Partial<Settings>) => void }

/**
 * R47: layar ulas/edit kini SATU HALAMAN tanpa tab — memakai PreCapForm yang sama
 * dengan layar kamera (formulir baru "Data anak / Judul kegiatan"). Dipakai untuk:
 * (a) memberi nama draf (hasil tanpa persenjataan pra-jepret), dan
 * (b) mengubah info foto/video/audio yang sudah tersimpan. Foto bersama (banyak
 * nama) ikut bisa disunting di sini.
 */
export function ReviewScreen({ account, id, back, toCamera, settings, setSettings }: P) {
  const rec = useDb(() => getPhoto(id), [id], undefined as PhotoRec | undefined);
  const children = useDb(() => listChildren(account.id), [account.id], []);
  const projects = useDb(() => listProjects(account.id), [account.id], []);
  const [blob, setBlob] = useState<Blob | null>(null);
  const url = useObjectUrl(blob);
  const [init, setInit] = useState(false);
  const [formInit, setFormInit] = useState<PreCapValue | null>(null);
  const [fromChecklist, setFromChecklist] = useState(false);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');
  const vidRef = useRef<HTMLVideoElement>(null);
  const [frameBusy, setFrameBusy] = useState(false);

  const isVideo = rec?.kind === 'video';
  const isAudio = !!rec && (rec.kind === 'audio' || rec.mime.startsWith('audio/')); // Rilis 20

  useEffect(() => { if (rec) getBlob(rec.id, rec.loc).then((b) => (b ? setBlob(b) : ensureThumb(rec.id).then(setBlob))); }, [rec?.id, rec?.size, rec?.loc]); // R102: size/loc berubah = versi tajam masuk — segarkan gambar // eslint-disable-line
  useEffect(() => {
    if (rec && !init) {
      if (!rec.childName && rec.state === 'needs_review' && settings.pendingChild) {
        setFormInit({ names: [settings.pendingChild.name], className: settings.pendingChild.className, activityName: rec.activityName, note: rec.note ?? '' });
        setFromChecklist(true);
        setSettings({ pendingChild: null });
      } else {
        setFormInit({ names: photoNames(rec), className: rec.className, activityName: rec.activityName, note: rec.note ?? '' });
      }
      setInit(true);
    }
  }, [rec, init, settings.pendingChild, setSettings]);

  const editing = !!rec && rec.state !== 'needs_review';

  async function save(v: PreCapValue) {
    setBusy(true); setErr('');
    try {
      // R44: perangkat dibatasi admin — project bebas-teks harus termasuk penetapan
      // (mencegah foto terjebak gagal unggah karena project tak diizinkan).
      if (isProjectLimited() && v.activityName && !projects.some((p) => nameKey(p.name) === nameKey(v.activityName))) {
        setErr('Project itu tidak diizinkan untuk perangkat ini. Pilih dari daftar yang tersedia atau kosongkan.');
        return;
      }
      const nameRequired = v.names.length > 0; // umum = tanpa nama (form sudah menjamin)
      const meta = { childName: v.names[0] ?? '', className: v.className, activityName: v.activityName, note: v.note, extraNames: v.names.slice(1) };
      if (editing) { await updateMeta(id, meta, nameRequired); toast('Perubahan disimpan', 'ok'); back(); return; }
      await awaitUpgrade(id); // R102: jangan finalkan versi pratinjau bila versi tajam masih diproses
      await finalizeDraft(id, meta, nameRequired);
      toast(v.names.length ? `Tersimpan: ${v.names.join(', ')}` : 'Tersimpan', 'ok', 1500);
      if (fromChecklist && settings.seq !== false && v.names.length) {
        const kids = await listChildren(account.id);
        const justKey = nameKey(v.names[0]);
        const justRec = kids.find((k) => nameKey(k.name) === justKey);
        const all = await listPhotos(account.id);
        const act = v.activityName;
        const shot = new Set(
          all.filter((p) => p.state !== 'delete_pending' && p.childName && (!act || p.activityName === act))
            .map((p) => nameKey(p.childName)),
        );
        const nxt = nextChild(kids, shot, justKey, justRec?.className);
        // R47: anak berikutnya langsung DIPERSENJATAI di kamera (pra-jepret).
        if (nxt) {
          setSettings({ pendingChild: { name: nxt.name, className: nxt.className }, preCap: { names: [nxt.name], className: nxt.className, note: '' } });
          toast(`Berikutnya: ${nxt.name}`, 'info', 1800);
        } else {
          setSettings({ pendingChild: null, preCap: null });
          toast('Semua anak dalam project ini sudah difoto 🎉', 'ok', 2600);
        }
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

      {/* Semua isi dalam SATU area gulir. R47: form satu halaman (tanpa tab) —
          semua isian Data anak + Judul kegiatan tampil sekaligus. */}
      <div className="scroll">
        <div className="rev-media">
          {isAudio
            ? <audio controls preload="metadata" src={url ?? `/api/photos/${id}/content`} />
            : url && (isVideo
              ? <video ref={vidRef} src={url} controls playsInline preload="metadata" />
              : <img src={url} alt="Hasil foto" />)}
        </div>
        {isVideo && (blob
          ? <Suspense fallback={<div className="hint" style={{ marginTop: 10 }}>Menyiapkan strip video…</div>}>
              <FrameStrip blob={blob} playerRef={vidRef} onGrab={grabFrame} grabBusy={frameBusy} />
            </Suspense>
          : <p className="hint" style={{ marginTop: 10, marginBottom: 0 }}>Memuat video untuk strip film…</p>
        )}

        {fromChecklist && !editing && <p className="hint" style={{ color: 'var(--ok)', margin: '10px 0 0' }}>Nama terisi otomatis dari checklist.</p>}
        {formInit && (
          <PreCapForm
            key={rec.id}
            roster={children}
            projects={projects}
            projectLimited={isProjectLimited()}
            initial={formInit}
            submitLabel={editing ? 'Simpan perubahan' : 'Simpan & berikutnya'}
            cancelLabel={isAudio ? 'Buang & ulangi' : isVideo ? 'Rekam ulang' : 'Ambil ulang'}
            onCancel={!editing ? retake : undefined}
            busy={busy}
            err={err}
            onSubmit={save}
          />
        )}
        {rec.filename && <p className="hint">Nama file saat ini: {rec.filename}</p>}
        <p className="hint">Perangkat: {rec.deviceLabel || rec.deviceId.slice(0, 8)} (tercatat di metadata)</p>
      </div>
    </div>
  );
}
