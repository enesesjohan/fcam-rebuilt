// R39: modal editor foto lengkap — dipasang dari panel Detail & menu konteks
// galeri (GalleryScreen). Semua proses di perangkat lewat kanvas; hasil =
// SALINAN BARU (pola R24/R25) — foto asli tidak pernah berubah.
// Pratinjau memakai komposisi transform YANG SAMA dengan render akhir
// (photoeditor.ts straightCanvas): T(pusat) R(luruskan) R(putar90) S(balik)
// [sumber terpusat] — hanya berbeda faktor skala, jadi apa yang dilihat
// = apa yang disimpan. Perbaikan warna pratinjau = filter CSS pada kanvas,
// render akhir = ctx.filter dengan string identik.
import { useEffect, useMemo, useRef, useState } from 'react';
import { Crop, Eye, FlipHorizontal, FlipVertical, RotateCcw, RotateCw, Undo2 } from 'lucide-react';
import { InfoDot } from './InfoDot';
import { toast } from '../lib/toast';
import { getBlob } from '../lib/blobstore';
import { downloadFull } from '../lib/photos';
import {
  EDIT_ASPECTS, EDIT_MAX_ANGLE, EDIT_SIZES, aspectRatio, editChanged, enhanceFilter, enhanceSupported,
  fitRectToAspect, initialPlan, inscribeRect, moveRect, orientedSize, outMime, renderEdited,
  resizeDims, resizeRectByHandle, saveEditedPhoto, straightSize, type EditAspect, type EditHandle, type EditPlan, type EditRect,
} from '../lib/photoeditor';
import type { PhotoRec } from '../lib/types';

const HANDLES: { h: EditHandle; fx: number; fy: number }[] = [
  { h: 'nw', fx: 0, fy: 0 }, { h: 'n', fx: 0.5, fy: 0 }, { h: 'ne', fx: 1, fy: 0 },
  { h: 'e', fx: 1, fy: 0.5 }, { h: 'se', fx: 1, fy: 1 }, { h: 's', fx: 0.5, fy: 1 },
  { h: 'sw', fx: 0, fy: 1 }, { h: 'w', fx: 0, fy: 0.5 },
];
const deg2rad = (d: number): number => (d * Math.PI) / 180;

export function PhotoEditor({ p, onClose, onSaved }: { p: PhotoRec; onClose: () => void; onSaved: (rec: PhotoRec) => void }) {
  const [src, setSrc] = useState<Blob | null>(null);
  const [bmp, setBmp] = useState<ImageBitmap | null>(null);
  const [loadErr, setLoadErr] = useState('');
  const [plan, setPlan] = useState<EditPlan | null>(null);
  const [saving, setSaving] = useState(false);
  const [stage, setStage] = useState('');
  const [saveErr, setSaveErr] = useState('');
  const [compare, setCompare] = useState(false);
  const [vp, setVp] = useState({ w: 0, h: 0 });
  const cvRef = useRef<HTMLCanvasElement>(null);
  const stageRef = useRef<HTMLDivElement>(null);
  const dragRef = useRef<{ mode: 'move' | 'handle'; handle?: EditHandle; px: number; py: number; rect0: EditRect } | null>(null);
  const canEnhance = useMemo(enhanceSupported, []);

  // muat sumber: salinan lokal dulu, foto tersinkron diunduh cloud (pola R24)
  useEffect(() => {
    let ok = true;
    setLoadErr(''); setSrc(null); setBmp(null); setPlan(null);
    (async () => {
      let b = await getBlob(p.id, p.loc);
      if (!b) b = await downloadFull(p);
      if (!b) throw new Error('Berkas tidak tersedia — periksa koneksi lalu coba lagi.');
      const bm = await createImageBitmap(b, { imageOrientation: 'from-image' });
      if (!ok) { bm.close(); return; }
      setSrc(b); setBmp(bm); setPlan(initialPlan(bm.width, bm.height));
    })().catch((e: unknown) => { if (ok) setLoadErr(e instanceof Error ? e.message : 'Gagal memuat foto.'); });
    return () => { ok = false; };
  }, [p.id, p.loc]);

  // lepaskan bitmap saat berganti / bongkar
  useEffect(() => () => { bmp?.close(); }, [bmp]);

  // ukuran panggung pratinjau (responsif).
  // R55-UI FIX: dulu efek ini hanya jalan sekali saat modal terbuka — saat itu
  // foto belum termuat, panggung (pe-stage) belum dirender, stageRef masih
  // null -> vp.w = 0 -> fit = null -> pratinjau + kotak + PEGANGAN pangkas tak
  // pernah muncul sampai jendela di-resize (mis. buka/tutup DevTools).
  // Perbaikan: (1) efek ikut berjalan ulang saat bitmap siap (deps [bmp]),
  // (2) ResizeObserver memantau panggung sendiri (orientasi, layout, animasi
  // sheet), (3) listener resize jendela tetap sebagai cadangan.
  useEffect(() => {
    const upd = () => setVp({ w: stageRef.current?.clientWidth ?? 0, h: window.innerHeight });
    upd();
    window.addEventListener('resize', upd);
    let ro: ResizeObserver | undefined;
    if (typeof ResizeObserver !== 'undefined') {
      ro = new ResizeObserver(upd);
      if (stageRef.current) ro.observe(stageRef.current);
    }
    return () => { window.removeEventListener('resize', upd); ro?.disconnect(); };
  }, [bmp]);

  const o = useMemo(() => (bmp ? orientedSize(bmp.width, bmp.height, plan?.quarterTurns ?? 0) : { w: 0, h: 0 }), [bmp, plan?.quarterTurns]);
  const s = useMemo(() => straightSize(o.w, o.h, plan?.angleDeg ?? 0), [o, plan?.angleDeg]);
  const ratio = aspectRatio(plan?.aspect ?? 'free');
  const fit = useMemo(() => {
    if (!s.w || !s.h || !vp.w) return null;
    const maxH = Math.min(Math.round(vp.h * 0.46), 540);
    const k = Math.min(vp.w / s.w, maxH / s.h, 3);
    return { k, w: Math.max(1, Math.round(s.w * k)), h: Math.max(1, Math.round(s.h * k)) };
  }, [s, vp]);
  const cd = useMemo(() => {
    if (!fit || !plan) return null;
    return { x: plan.crop.x * fit.k, y: plan.crop.y * fit.k, w: plan.crop.w * fit.k, h: plan.crop.h * fit.k };
  }, [fit, plan]);
  const est = useMemo(() => (plan ? resizeDims(plan.crop.w, plan.crop.h, plan.longest) : null), [plan]);
  const changed = !!bmp && !!plan && editChanged(plan, bmp.width, bmp.height);
  const outType = src ? (outMime(src.type) === 'image/png' ? 'PNG' : 'JPEG') : 'JPEG';

  // gambar ulang pratinjau tiap perubahan (komposisi identik dgn render akhir)
  useEffect(() => {
    const cv = cvRef.current;
    if (!cv || !bmp || !fit || !plan) return;
    const x = cv.getContext('2d')!;
    if (compare) {
      x.fillStyle = '#000'; x.fillRect(0, 0, cv.width, cv.height);
      const k = Math.min(cv.width / bmp.width, cv.height / bmp.height);
      x.drawImage(bmp, (cv.width - bmp.width * k) / 2, (cv.height - bmp.height * k) / 2, bmp.width * k, bmp.height * k);
      cv.style.filter = 'none';
      return;
    }
    x.clearRect(0, 0, cv.width, cv.height);
    x.save();
    x.translate(cv.width / 2, cv.height / 2);
    if (plan.angleDeg) x.rotate(deg2rad(plan.angleDeg));
    if (plan.quarterTurns) x.rotate(deg2rad(plan.quarterTurns * 90));
    x.scale(plan.flipH ? -1 : 1, plan.flipV ? -1 : 1);
    x.drawImage(bmp, (-bmp.width * fit.k) / 2, (-bmp.height * fit.k) / 2, bmp.width * fit.k, bmp.height * fit.k);
    x.restore();
    cv.style.filter = canEnhance ? enhanceFilter(plan.enhance) : 'none';
  }, [bmp, fit, plan, compare, canEnhance]);

  // ---- aksi alat (semua mengembalikan crop ke kotak valid di ruang baru) ----
  function patch(pp: Partial<EditPlan>) { setPlan((pl) => (pl ? { ...pl, ...pp } : pl)); }
  function turn(dir: 1 | 3) {
    setPlan((pl) => {
      if (!pl) return pl;
      const q = ((pl.quarterTurns + dir) % 4) as EditPlan['quarterTurns'];
      const no = orientedSize(o.w, o.h, 1); // sisi bertukar
      const ns = straightSize(no.w, no.h, pl.angleDeg);
      return { ...pl, quarterTurns: q, crop: inscribeRect(ns.w, ns.h, ratio) };
    });
  }
  function setAngle(a: number) {
    setPlan((pl) => {
      if (!pl) return pl;
      const ns = straightSize(o.w, o.h, a);
      // rasio terkunci pakai preset; bebas pakai rasio orientasi asli (buang sudut kosong)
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
    if (!src || !bmp || !plan || saving || !changed) return;
    setSaving(true); setSaveErr(''); setStage('menyiapkan…');
    try {
      const r = await renderEdited(src, plan, setStage);
      const rec = await saveEditedPhoto(p, r.blob, r.mime);
      toast(`Suntingan tersimpan: ${rec.filename} — ikut antre unggah.`, 'ok', 5000);
      onSaved(rec);
    } catch (e: unknown) {
      setSaveErr(e instanceof Error ? e.message : 'Gagal menyimpan suntingan.');
    } finally {
      setSaving(false); setStage('');
    }
  }

  return (
    <div className="modal" onClick={(e) => { e.stopPropagation(); if (!saving) onClose(); }}>
      <button type="button" className="mx" onClick={(e) => { e.stopPropagation(); if (!saving) onClose(); }} aria-label="Tutup suntingan" title="Tutup (Esc)">×</button>
      <div className="sheet" onClick={(e) => e.stopPropagation()}>
        <b><Crop size={16} /> Sunting foto<InfoDot title="Sunting foto" text={'Semua proses berjalan DI PERANGKAT ini — putar, balik, luruskan, pangkas (bebas atau rasio 1:1/4:3/16:9), perbaiki cerah/kontras/warna, ubah ukuran. Foto asli TIDAK berubah: hasilnya SALINAN BARU (nama berakhiran _sunting) yang langsung ikut antre unggah seperti foto baru. Geser kotak di gambar untuk memangkas; pegangan sudut/sisi mengubah ukurannya; tahan tombol "lihat asli" untuk membandingkan.'} /></b>
        {loadErr ? <p className="err-text" role="alert">{loadErr}</p> : !bmp || !plan ? (
          <p className="hint" style={{ marginTop: 10 }}>{p.state === 'synced' ? 'Mengunduh foto dari cloud…' : 'Memuat foto…'}</p>
        ) : (
          <>
            <div className="pe-stage" ref={stageRef}>
              {fit && (
                <>
                  <canvas ref={cvRef} width={fit.w} height={fit.h} style={{ width: fit.w, height: fit.h }} aria-label="Pratinjau suntingan" />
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
                </>
              )}
            </div>
            <p className="fs-section" style={{ marginTop: 12 }}>Putar &amp; balik</p>
            <div className="row wrap">
              <button className="btn" disabled={saving} onClick={() => turn(3)}><RotateCcw size={16} />Kiri 90°</button>
              <button className="btn" disabled={saving} onClick={() => turn(1)}><RotateCw size={16} />Kanan 90°</button>
              <button className={`btn ${plan.flipH ? 'sel' : ''}`} disabled={saving} onClick={() => patch({ flipH: !plan.flipH })} aria-pressed={plan.flipH}><FlipHorizontal size={16} />Balik mendatar</button>
              <button className={`btn ${plan.flipV ? 'sel' : ''}`} disabled={saving} onClick={() => patch({ flipV: !plan.flipV })} aria-pressed={plan.flipV}><FlipVertical size={16} />Balik tegak</button>
            </div>
            {/* R55-UI: slider ringkas 2 kolom (Luruskan + Cerah/Kontras/Warna) */}
            <div className="pe-grid2">
              <div>
                <div className="pe-lab"><span>Luruskan</span><b>{plan.angleDeg > 0 ? `+${plan.angleDeg}` : plan.angleDeg}°</b></div>
                <input className="pe-rng" type="range" min={-EDIT_MAX_ANGLE} max={EDIT_MAX_ANGLE} step={0.5} value={plan.angleDeg}
                  disabled={saving} aria-label="Luruskan (derajat)" onChange={(e) => setAngle(+e.currentTarget.value)} />
              </div>
              {canEnhance && ([['bright', 'Cerah'], ['contrast', 'Kontras'], ['saturate', 'Warna']] as const).map(([kk, lab]) => (
                <div key={kk}>
                  <div className="pe-lab"><span>{lab}</span><b>{plan.enhance[kk] > 0 ? `+${plan.enhance[kk]}` : plan.enhance[kk]}</b></div>
                  <input className="pe-rng" type="range" min={-50} max={50} step={1} value={plan.enhance[kk]}
                    disabled={saving} aria-label={`${lab} (${plan.enhance[kk]})`}
                    onChange={(e) => patch({ enhance: { ...plan.enhance, [kk]: +e.currentTarget.value } })} />
                </div>
              ))}
            </div>
            {!canEnhance && <p className="hint" style={{ marginTop: 10 }}>Peramban ini tidak mendukung penyaring warna kanvas — slider perbaikan disembunyikan. (Chrome/Edge terbaru mendukung.)</p>}
            <p className="fs-section" style={{ marginTop: 10 }}>Rasio pangkas</p>
            <div className="row wrap">
              {EDIT_ASPECTS.map((a) => (
                <button key={a.id} className={`chip ${plan.aspect === a.id ? 'sel' : ''}`} disabled={saving} onClick={() => setAspect(a.id)}>{a.label}</button>
              ))}
            </div>
            <p className="fs-section" style={{ marginTop: 10 }}>Ukuran hasil</p>
            <div className="row wrap">
              {EDIT_SIZES.map((n) => (
                <button key={n} className={`chip ${plan.longest === n ? 'sel' : ''}`} disabled={saving} onClick={() => patch({ longest: n })}>{n === 0 ? 'Asli' : `${n} px`}</button>
              ))}
            </div>
            {est && <p className="hint">Hasil pangkas: {Math.round(plan.crop.w)} × {Math.round(plan.crop.h)} px → disimpan {est.w} × {est.h} px ({outType}){plan.longest === 0 ? '' : ' — sisi terpanjang dibatasi, tak pernah diperbesar'}.</p>}
            {saveErr && <p className="err-text" role="alert">{saveErr}</p>}
            {saving ? (
              <p className="hint" role="status" style={{ marginTop: 10 }}>{stage} — jangan tutup layar ini.</p>
            ) : (
              <div className="row wrap" style={{ marginTop: 12 }}>
                <button className="btn primary" disabled={!changed} onClick={() => void doSave()}><Crop size={16} />Simpan salinan suntingan</button>
                <button className="btn" onPointerDown={() => setCompare(true)} onPointerUp={() => setCompare(false)} onPointerLeave={() => setCompare(false)} onPointerCancel={() => setCompare(false)} aria-label="Tahan untuk melihat foto asli"><Eye size={16} />Tahan: lihat asli</button>
                <button className="btn" disabled={!changed} onClick={() => setPlan(initialPlan(bmp.width, bmp.height))}><Undo2 size={16} />Setel ulang</button>
              </div>
            )}
          </>
        )}
      </div>
    </div>
  );
}
