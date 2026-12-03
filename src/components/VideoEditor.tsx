// R41: modal editor video lengkap (WebCodecs) — dipasang dari panel Detail &
// menu konteks galeri (GalleryScreen). Semua proses di perangkat; hasil =
// SALINAN BARU MP4 (pola R19/R39) — video asli tidak pernah diubah.
// Pratinjau = elemen <video> LIVE dengan transform CSS yang komposisinya
// IDENTIK dengan render akhir (videoeditor.ts encodeVideoEdit):
//   S(keluaran)·T(-pangkas)·T(pusat)·R(luruskan)·R(putar90)·S(balik)
// — hanya beda faktor skala, jadi apa yang dilihat = apa yang disimpan.
// Perbaikan warna pratinjau = filter CSS pada video, render akhir =
// ctx.filter dengan string yang sama (enhanceFilter R39).
// Kelas pratinjau (pe-stage/pe-ov/pe-mask/pe-rect/pe-*) DIPAKAI ULANG dari
// editor foto R39 — nol CSS baru. Gerbang perangkat: WebCodecs (keputusan
// terkunci #4 R34) — perangkat lama ditolak dengan pesan jelas.
import { useEffect, useMemo, useRef, useState } from 'react';
import { Clapperboard, Eye, FlipHorizontal, FlipVertical, RotateCcw, RotateCw, Save, Undo2, Wand2 } from 'lucide-react';
import { InfoDot } from './InfoDot';
import { toast } from '../lib/toast';
import { getBlob } from '../lib/blobstore';
import { downloadFull } from '../lib/photos';
import { useObjectUrl } from '../lib/hooks';
import { videoSpec, videoProfileLabel, effectiveVideoProfile, getWorkspaceCompression } from '../lib/compression';
import {
  EDIT_ASPECTS, EDIT_MAX_ANGLE, EDIT_VIDEO_SIZES, aspectRatio, checkEncoderSupport, editChanged, editGeometry,
  encodeVideoEdit, encodeVideoEditRealtime, enhanceFilter, enhanceSupported, fitRectToAspect, initialPlan, inscribeRect, loadVideoMeta,
  moveRect, orientedSize, planVideoEdit, realtimeEngineSupported, resizeRectByHandle, saveEditedVideo, straightSize, videoSizeLabel,
  type EditAspect, type EditHandle, type EditPlan, type EditRect, type VideoMeta,
} from '../lib/videoeditor';
import { fmtDur } from '../lib/videostudio';
import type { PhotoRec } from '../lib/types';

const HANDLES: { h: EditHandle; fx: number; fy: number }[] = [
  { h: 'nw', fx: 0, fy: 0 }, { h: 'n', fx: 0.5, fy: 0 }, { h: 'ne', fx: 1, fy: 0 },
  { h: 'e', fx: 1, fy: 0.5 }, { h: 'se', fx: 1, fy: 1 }, { h: 's', fx: 0.5, fy: 1 },
  { h: 'sw', fx: 0, fy: 1 }, { h: 'w', fx: 0, fy: 0.5 },
];

export function VideoEditor({ p, onClose, onSaved }: { p: PhotoRec; onClose: () => void; onSaved: (rec: PhotoRec) => void }) {
  const [src, setSrc] = useState<Blob | null>(null);
  const [meta, setMeta] = useState<VideoMeta | null>(null);
  const [loadErr, setLoadErr] = useState('');
  const [sup, setSup] = useState<'cek' | 'ok' | 'tidak'>('cek');
  const [supErr, setSupErr] = useState('');
  const [eng, setEng] = useState<'webcodecs' | 'realtime' | null>(null); // R89: mesin encode (webcodecs cepat / realtime universal)
  const [plan, setPlan] = useState<EditPlan | null>(null);
  const [saving, setSaving] = useState(false);
  const [stage, setStage] = useState('');
  const [pct, setPct] = useState<number | null>(null);
  const [saveErr, setSaveErr] = useState('');
  const [compare, setCompare] = useState(false);
  const [vp, setVp] = useState({ w: 0, h: 0 });
  const stageRef = useRef<HTMLDivElement>(null);
  const dragRef = useRef<{ mode: 'move' | 'handle'; handle?: EditHandle; px: number; py: number; rect0: EditRect } | null>(null);
  const ctrlRef = useRef<AbortController | null>(null); // R89: pembatal proses (tombol BATAL)
  const canEnhance = useMemo(enhanceSupported, []);
  const url = useObjectUrl(src);

  // muat sumber: salinan lokal dulu, video tersinkron diunduh cloud (pola R39)
  useEffect(() => {
    let ok = true;
    setLoadErr(''); setSrc(null); setMeta(null); setPlan(null); setSup('cek'); setSupErr(''); setEng(null);
    (async () => {
      let b = await getBlob(p.id, p.loc);
      if (!b) b = await downloadFull(p);
      if (!b) throw new Error('Berkas tidak tersedia — periksa koneksi lalu coba lagi.');
      const m = await loadVideoMeta(b);
      if (!ok) return;
      setSrc(b); setMeta(m); setPlan(initialPlan(m.w, m.h));
      const s = await checkEncoderSupport(m.w, m.h, videoSpec().bps);
      if (!ok) return;
      if (s.ok) { setSup('ok'); setEng('webcodecs'); }
      else if (realtimeEngineSupported()) { setSup('ok'); setEng('realtime'); } // R89: mesin realtime — tetap bisa menyunting di perangkat tanpa WebCodecs
      else { setSup('tidak'); setSupErr(s.error); }
    })().catch((e: unknown) => { if (ok) setLoadErr(e instanceof Error ? e.message : 'Gagal memuat video.'); });
    return () => { ok = false; };
  }, [p.id, p.loc]);

  // ukuran panggung pratinjau (responsif)
  useEffect(() => {
    const upd = () => setVp({ w: stageRef.current?.clientWidth ?? 0, h: window.innerHeight });
    upd();
    window.addEventListener('resize', upd);
    return () => window.removeEventListener('resize', upd);
  }, []);

  const o = useMemo(() => (meta ? orientedSize(meta.w, meta.h, plan?.quarterTurns ?? 0) : { w: 0, h: 0 }), [meta, plan?.quarterTurns]);
  const s = useMemo(() => straightSize(o.w, o.h, plan?.angleDeg ?? 0), [o, plan?.angleDeg]);
  const ratio = aspectRatio(plan?.aspect ?? 'free');
  const fit = useMemo(() => {
    if (!s.w || !s.h || !vp.w) return null;
    const maxH = Math.min(Math.round(vp.h * 0.42), 480);
    const k = Math.min(vp.w / s.w, maxH / s.h, 3);
    return { k, w: Math.max(1, Math.round(s.w * k)), h: Math.max(1, Math.round(s.h * k)) };
  }, [s, vp]);
  const cd = useMemo(() => {
    if (!fit || !plan) return null;
    return { x: plan.crop.x * fit.k, y: plan.crop.y * fit.k, w: plan.crop.w * fit.k, h: plan.crop.h * fit.k };
  }, [fit, plan]);
  const geo = useMemo(() => (meta && plan ? editGeometry(meta.w, meta.h, plan, videoSpec().maxDim) : null), [meta, plan]);
  const guard = useMemo(() => (meta ? planVideoEdit(meta.duration, videoSpec()) : null), [meta]);
  const changed = !!meta && !!plan && editChanged(plan, meta.w, meta.h);

  // ---- aksi alat (semua mengembalikan crop ke kotak valid di ruang baru) ----
  function patch(pp: Partial<EditPlan>) { setPlan((pl) => (pl ? { ...pl, ...pp } : pl)); }
  function turn(dir: 1 | 3) {
    setPlan((pl) => {
      if (!pl) return pl;
      const q = ((pl.quarterTurns + dir) % 4) as EditPlan['quarterTurns'];
      const no = orientedSize(o.w, o.h, 1);
      const ns = straightSize(no.w, no.h, pl.angleDeg);
      return { ...pl, quarterTurns: q, crop: inscribeRect(ns.w, ns.h, ratio) };
    });
  }
  function setAngle(a: number) {
    setPlan((pl) => {
      if (!pl) return pl;
      const ns = straightSize(o.w, o.h, a);
      return { ...pl, angleDeg: a, crop: inscribeRect(ns.w, ns.h, ratio ?? o.w / o.h) };
    });
  }
  function setAspect(a: EditAspect) {
    setPlan((pl) => (pl ? { ...pl, aspect: a, crop: fitRectToAspect(pl.crop, aspectRatio(a), { w: s.w, h: s.h }) } : pl));
  }

  // ---- seret kotak pangkas (pointer = mouse & sentuh) ----
  function ovDown(e: React.PointerEvent<HTMLDivElement>) {
    if (!fit || !plan || saving || !cd) return;
    const r = e.currentTarget.getBoundingClientRect();
    const x = e.clientX - r.left; const y = e.clientY - r.top;
    let handle: EditHandle | null = null;
    for (const hh of HANDLES) {
      const hx = cd.x + cd.w * hh.fx; const hy = cd.y + cd.h * hh.fy;
      if (Math.hypot(x - hx, y - hy) <= 22) { handle = hh.h; break; }
    }
    if (handle) dragRef.current = { mode: 'handle', handle, px: e.clientX, py: e.clientY, rect0: plan.crop };
    else if (x >= cd.x && x <= cd.x + cd.w && y >= cd.y && y <= cd.y + cd.h) dragRef.current = { mode: 'move', px: e.clientX, py: e.clientY, rect0: plan.crop };
    else return;
    e.currentTarget.setPointerCapture(e.pointerId);
  }
  function ovMove(e: React.PointerEvent<HTMLDivElement>) {
    const d = dragRef.current;
    if (!d || !fit || !plan) return;
    const dx = (e.clientX - d.px) / fit.k; const dy = (e.clientY - d.py) / fit.k;
    const bounds = { w: s.w, h: s.h };
    if (d.mode === 'move') setPlan((pl) => (pl ? { ...pl, crop: moveRect(d.rect0, dx, dy, bounds) } : pl));
    else setPlan((pl) => (pl ? { ...pl, crop: resizeRectByHandle(d.rect0, d.handle!, dx, dy, bounds, ratio) } : pl));
  }
  function ovUp() { dragRef.current = null; }

  async function doSave() {
    if (!src || !meta || !plan || saving || !changed || !guard || guard.ok !== true) return;
    setSaving(true); setSaveErr(''); setPct(0); setStage('menyiapkan…');
    const ctrl = new AbortController(); // R89: proses bisa dibatalkan dari tombol BATAL
    ctrlRef.current = ctrl;
    try {
      const prog = (pc: number, st: string) => { setPct(pc); setStage(st); };
      const r = eng === 'realtime'
        ? await encodeVideoEditRealtime(src, plan, { onProgress: prog, signal: ctrl.signal })
        : await encodeVideoEdit(src, plan, prog, ctrl.signal);
      const rec = await saveEditedVideo(p, r.blob, '_sunting', r.mime);
      const note = r.mime === 'video/webm'
        ? ' (format WebM — perangkat ini tidak bisa membuat MP4; bisa diputar di Android/PC)'
        : r.audioKept ? '' : ' (tanpa suara — perangkat ini tidak bisa menyandikan AAC)';
      toast(`Suntingan video tersimpan: ${rec.filename}${note} — ikut antre unggah.`, 'ok', 7000);
      onSaved(rec);
    } catch (e: unknown) {
      setSaveErr(e instanceof Error ? e.message : 'Gagal menyimpan suntingan video.');
    } finally {
      setSaving(false); setStage(''); setPct(null); ctrlRef.current = null;
    }
  }

  return (
    <div className="modal" onClick={(e) => { e.stopPropagation(); if (!saving) onClose(); }}>
      <button type="button" className="mx" onClick={(e) => { e.stopPropagation(); if (!saving) onClose(); }} aria-label="Tutup suntingan" title="Tutup (Esc)">×</button>
      <div className="sheet" onClick={(e) => e.stopPropagation()}>
        <b><Clapperboard size={16} /> Sunting video<InfoDot title="Sunting video" text={'Semua proses berjalan DI PERANGKAT ini — putar, balik, luruskan, pangkas (bebas atau rasio 1:1/4:3/16:9), perbaiki cerah/kontras/warna, lalu ubah ukuran. Mesin otomatis mengikuti kemampuan perangkat: WebCodecs (cepat, per frame) bila sanggup; kalau tidak, mesin realtime MediaRecorder — proses berjalan ± selama durasi video (30 dtk ≈ 30 dtk) dan hasil bisa WebM bila perangkat tak sanggup MP4. Video asli TIDAK berubah: hasilnya SALINAN BARU (nama berakhiran _sunting) yang langsung ikut antre unggah seperti media baru. Kualitas & ukuran mengikuti profil kompresi video workspace (R40). Geser kotak di video untuk memangkas; pegangan sudut/sisi mengubah ukurannya; tahan tombol "lihat asli" untuk membandingkan.'} /></b>
        {loadErr ? <p className="err-text" role="alert">{loadErr}</p> : !meta || !plan ? (
          <p className="hint" style={{ marginTop: 10 }}>{p.state === 'synced' ? 'Mengunduh video dari cloud…' : 'Memuat video…'}</p>
        ) : sup === 'tidak' ? (
          <div style={{ marginTop: 10 }}>
            <p className="err-text" role="alert">{supErr}</p>
            <p className="hint">Fitur Potong video tetap tersedia di semua peramban — buka panelnya di bawah pemutar video ini.</p>
          </div>
        ) : (
          <>
            <div className="pe-stage" ref={stageRef}>
              {fit && (
                <>
                  <div style={{ position: 'relative', width: fit.w, height: fit.h, overflow: 'hidden', borderRadius: 'var(--r-s)' }}>
                    <video src={url ?? undefined} muted loop playsInline autoPlay preload="auto" aria-label="Pratinjau suntingan video"
                      style={{
                        position: 'absolute', left: (fit.w - meta.w * fit.k) / 2, top: (fit.h - meta.h * fit.k) / 2,
                        width: meta.w * fit.k, height: meta.h * fit.k, transformOrigin: '50% 50%', objectFit: 'fill',
                        transform: compare ? 'none' : `rotate(${plan.angleDeg}rad) rotate(${plan.quarterTurns * 90}deg) scale(${plan.flipH ? -1 : 1}, ${plan.flipV ? -1 : 1})`,
                        filter: compare || !canEnhance ? 'none' : enhanceFilter(plan.enhance),
                      }} />
                    {compare && <span className="pe-tag">ASLI</span>}
                    {!compare && cd && (
                      <div className="pe-ov" style={{ width: fit.w, height: fit.h }}
                        onPointerDown={ovDown} onPointerMove={ovMove} onPointerUp={ovUp} onPointerCancel={ovUp}>
                        <div className="pe-mask" style={{ left: cd.x, top: cd.y, width: cd.w, height: cd.h }} />
                        <div className="pe-rect" style={{ left: cd.x, top: cd.y, width: cd.w, height: cd.h }}>
                          <span className="pe-gv" style={{ left: '33.33%' }} /><span className="pe-gv" style={{ left: '66.66%' }} />
                          <span className="pe-gh" style={{ top: '33.33%' }} /><span className="pe-gh" style={{ top: '66.66%' }} />
                        </div>
                        {HANDLES.map((hh) => (
                          <span key={hh.h} className={`pe-h ${hh.h}`} style={{ left: cd.x + cd.w * hh.fx - 7, top: cd.y + cd.h * hh.fy - 7 }} />
                        ))}
                      </div>
                    )}
                  </div>
                </>
              )}
            </div>
            <p className="fs-section" style={{ marginTop: 12 }}>Putar &amp; balik</p>
            <div className="row wrap">
              <button className="btn ico" disabled={saving} onClick={() => turn(3)} title="Kiri 90°" aria-label="Kiri 90°"><RotateCcw size={16} /></button>
              <button className="btn ico" disabled={saving} onClick={() => turn(1)} title="Kanan 90°" aria-label="Kanan 90°"><RotateCw size={16} /></button>
              <button className={`btn ico ${plan.flipH ? 'sel' : ''}`} disabled={saving} onClick={() => patch({ flipH: !plan.flipH })} aria-pressed={plan.flipH} title="Balik mendatar" aria-label="Balik mendatar"><FlipHorizontal size={16} /></button>
              <button className={`btn ico ${plan.flipV ? 'sel' : ''}`} disabled={saving} onClick={() => patch({ flipV: !plan.flipV })} aria-pressed={plan.flipV} title="Balik tegak" aria-label="Balik tegak"><FlipVertical size={16} /></button>
            </div>
            <div className="pe-lab"><span>Luruskan</span><b>{plan.angleDeg > 0 ? `+${plan.angleDeg}` : plan.angleDeg}°</b></div>
            <input className="pe-rng" type="range" min={-EDIT_MAX_ANGLE} max={EDIT_MAX_ANGLE} step={0.5} value={plan.angleDeg}
              disabled={saving} aria-label="Luruskan (derajat)" onChange={(e) => setAngle(+e.currentTarget.value)} />
            {canEnhance ? (
              <>
                <p className="fs-section" style={{ marginTop: 10 }}>Perbaikan warna<Wand2 size={13} style={{ verticalAlign: -2, marginLeft: 4 }} /></p>
                {([['bright', 'Cerah'], ['contrast', 'Kontras'], ['saturate', 'Warna']] as const).map(([kk, lab]) => (
                  <div key={kk}>
                    <div className="pe-lab"><span>{lab}</span><b>{plan.enhance[kk] > 0 ? `+${plan.enhance[kk]}` : plan.enhance[kk]}</b></div>
                    <input className="pe-rng" type="range" min={-50} max={50} step={1} value={plan.enhance[kk]}
                      disabled={saving} aria-label={`${lab} (${plan.enhance[kk]})`}
                      onChange={(e) => patch({ enhance: { ...plan.enhance, [kk]: +e.currentTarget.value } })} />
                  </div>
                ))}
              </>
            ) : <p className="hint" style={{ marginTop: 10 }}>Peramban ini tidak mendukung penyaring warna kanvas — slider perbaikan disembunyikan.</p>}
            <p className="fs-section" style={{ marginTop: 10 }}>Rasio pangkas</p>
            <div className="row wrap">
              {EDIT_ASPECTS.map((a) => (
                <button key={a.id} className={`chip ${plan.aspect === a.id ? 'sel' : ''}`} disabled={saving} onClick={() => setAspect(a.id)}>{a.label}</button>
              ))}
            </div>
            <p className="fs-section" style={{ marginTop: 10 }}>Ukuran hasil</p>
            <div className="row wrap">
              {EDIT_VIDEO_SIZES.map((n) => (
                <button key={n} className={`chip ${plan.longest === n ? 'sel' : ''}`} disabled={saving} onClick={() => patch({ longest: n })}>{videoSizeLabel(n)}</button>
              ))}
            </div>
            {geo && (
              <p className="hint">
                Hasil: {geo.w} × {geo.h} px • {fmtDur(meta.duration)} • perkiraan ±{(guard && guard.ok ? guard.estBytes / 1e6 : 0).toFixed(1)} MB
                {' '}— mengikuti profil {videoProfileLabel(effectiveVideoProfile())}, tingkat {getWorkspaceCompression()}.
              </p>
            )}
            <p className="hint" style={{ marginTop: 4 }}>
              Mesin: {eng === 'realtime'
                ? 'realtime MediaRecorder — proses ± selama durasi video (30 dtk ≈ 30 dtk), layar harus tetap menyala; hasil WebM bila perangkat tidak sanggup MP4.'
                : 'WebCodecs — cepat, memproses per frame (video panjang butuh beberapa menit).'}
            </p>
            {guard && guard.ok === false && <p className="err-text" role="alert">{guard.error}</p>}
            {saveErr && <p className="err-text" role="alert">{saveErr}</p>}
            {saving ? (
              <div style={{ marginTop: 10 }}>
                {pct != null && (
                  <>
                    <div className="meter" role="progressbar" aria-valuenow={pct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres penyandian video"><div style={{ width: `${pct}%` }} /></div>
                    <p className="hint">{stage} {pct}% — {eng === 'realtime' ? 'diproses selama durasi video; jangan tutup layar ini & biarkan menyala.' : 'jangan tutup layar ini; video panjang butuh beberapa menit.'}</p>
                  </>
                )}
                <button className="btn" style={{ marginTop: 8 }} onClick={() => ctrlRef.current?.abort()} aria-label="Batalkan proses" title="Batalkan proses (hasil dibuang, video asli aman)">Batalkan</button>
              </div>
            ) : (
              <div className="row wrap" style={{ marginTop: 12 }}>{/* R57: baris aksi IKON-SAJA — selaras dengan editor foto */}
                <button className="btn primary ico" disabled={!changed || !guard || guard.ok !== true} onClick={() => void doSave()} aria-label="Simpan salinan suntingan" title="Simpan salinan suntingan"><Save size={18} /></button>
                <button className="btn ico" onPointerDown={() => setCompare(true)} onPointerUp={() => setCompare(false)} onPointerLeave={() => setCompare(false)} onPointerCancel={() => setCompare(false)} aria-label="Tahan untuk melihat video asli" title="Tahan: lihat asli"><Eye size={18} /></button>
                <button className="btn ico" disabled={!changed} onClick={() => setPlan(initialPlan(meta.w, meta.h))} aria-label="Setel ulang suntingan" title="Setel ulang"><Undo2 size={18} /></button>
              </div>
            )}
          </>
        )}
      </div>
    </div>
  );
}
