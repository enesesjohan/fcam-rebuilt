// R52: KolaseMaker — modal pembuat kolase 1:1 dari foto terpilih (mode Pilih).
// Pratinjau KANVAS LANGSUNG memakai matematika kisi yang sama dengan hasil
// akhir (kolase.ts), hanya beda skala. Kelas CSS dipakai ulang (nol CSS baru).
import { useEffect, useRef, useState } from 'react';
import { LayoutGrid } from 'lucide-react';
import { InfoDot } from './InfoDot';
import { toast } from '../lib/toast';
import { ensureThumb } from '../lib/photos';
import { createKolasePhoto, KOLASE_SIZES, kolaseCells, kolaseRows, drawCover, type KolaseSize } from '../lib/kolase';
import type { PhotoRec } from '../lib/types';

type Bg = '#ffffff' | '#000000';

/** Pratinjau mini kolase (persegi, kisi = matematika hasil akhir). */
function KolasePreview({ items, gap, bg, px = 288 }: { items: PhotoRec[]; gap: number; bg: Bg; px?: number }) {
  const ref = useRef<HTMLCanvasElement | null>(null);
  useEffect(() => {
    let dead = false;
    (async () => {
      const c = ref.current;
      if (!c || !items.length) return;
      c.width = px; c.height = px;
      const ctx = c.getContext('2d')!;
      ctx.fillStyle = bg;
      ctx.fillRect(0, 0, px, px);
      const cells = kolaseCells(kolaseRows(items.length), px, px, Math.max(1, (gap / 2000) * px));
      for (let i = 0; i < items.length; i++) {
        const th = await ensureThumb(items[i].id).catch(() => null);
        if (dead || !th) continue;
        try {
          const bmp = await createImageBitmap(th);
          if (dead) { bmp.close(); return; }
          drawCover(ctx, bmp, bmp.width, bmp.height, cells[i] ?? cells[cells.length - 1]);
          bmp.close();
        } catch { /* lewati sel gagal */ }
      }
    })();
    return () => { dead = true; };
  }, [items, gap, bg, px]);
  return <canvas ref={ref} width={px} height={px} style={{ width: '100%', maxWidth: px, aspectRatio: '1 / 1', borderRadius: 10, border: '1px solid var(--line)', display: 'block', margin: '10px auto' }} aria-label="Pratinjau kolase 1:1" />;
}

export function KolaseMaker({ accountId, list, onClose, onFinished }: { accountId: string; list: PhotoRec[]; onClose: () => void; onFinished: () => void }) {
  const items = list.filter((p) => p.kind === 'photo' && p.state !== 'delete_pending');
  const skipped = list.length - items.length;
  const [size, setSize] = useState<KolaseSize>(2048);
  const [gap, setGap] = useState(10);
  const [bg, setBg] = useState<Bg>('#ffffff');
  const [busy, setBusy] = useState(false);
  const [stage, setStage] = useState<{ pct: number; label: string } | null>(null);
  const [done, setDone] = useState<{ name: string } | null>(null);

  async function run() {
    if (busy || !items.length) return;
    setBusy(true);
    try {
      const r = await createKolasePhoto(accountId, items, {
        size, gap, bg,
        onProgress: (pct, label) => setStage({ pct, label }),
      });
      setDone({ name: r.rec.filename });
    } catch (e: any) {
      toast(e?.message ?? 'Gagal membuat kolase.', 'err', 5000);
    } finally {
      setBusy(false);
      setStage(null);
    }
  }

  if (done) {
    return (
      <div className="modal" onClick={onFinished}>
        <div className="sheet" onClick={(e) => e.stopPropagation()}>
          <b>Kolase tersimpan</b>
          <p className="hint">Kolase 1:1 tersimpan sebagai foto baru "{done.name}" — muncul di galeri akar lalu ikut antre unggah seperti media baru. Foto asli tidak berubah.</p>
          <button className="btn primary block" style={{ marginTop: 10 }} onClick={onFinished}>Selesai</button>
        </div>
      </div>
    );
  }

  return (
    <div className="modal" onClick={busy ? undefined : onClose}>
      <div className="sheet" onClick={(e) => e.stopPropagation()}>
        <b><LayoutGrid size={16} /> Kolase 1:1 — {items.length} foto<InfoDot title="Kolase 1:1" text={'Gabungkan foto terpilih menjadi SATU foto baru persegi (1:1) dengan kisi seimbang — diproses sepenuhnya DI PERANGKAT ini, lalu langsung ikut antre unggah. Foto asli tidak pernah diubah. Hasil rapi untuk media sosial / laporan kegiatan.'} /></b>
        {skipped > 0 && <p className="hint">{skipped} item dilewati (bukan foto) — kolase hanya bisa dari foto.</p>}
        <KolasePreview items={items} gap={gap} bg={bg} />
        <p className="fs-section">Ukuran hasil</p>
        <div className="row wrap">
          {KOLASE_SIZES.map((s) => (
            <button key={s} className={`chip ${size === s ? 'sel' : ''}`} disabled={busy} onClick={() => setSize(s)}>
              {s} × {s}px{s === 2048 ? ' (rekomendasi)' : ''}
            </button>
          ))}
        </div>
        <p className="fs-section">Jarak antar foto</p>
        <div className="row wrap">
          {[0, 10, 24].map((g) => (
            <button key={g} className={`chip ${gap === g ? 'sel' : ''}`} disabled={busy} onClick={() => setGap(g)}>
              {g === 0 ? 'Tanpa jarak' : `${g}px`}
            </button>
          ))}
        </div>
        <p className="fs-section">Latar</p>
        <div className="row wrap">
          <button className={`chip ${bg === '#ffffff' ? 'sel' : ''}`} disabled={busy} onClick={() => setBg('#ffffff')}>Putih</button>
          <button className={`chip ${bg === '#000000' ? 'sel' : ''}`} disabled={busy} onClick={() => setBg('#000000')}>Hitam</button>
        </div>
        {stage && (
          <div style={{ marginTop: 10 }}>
            <div className="meter" role="progressbar" aria-valuenow={stage.pct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres kolase">
              <div style={{ width: `${stage.pct}%` }} />
            </div>
            <p className="hint" style={{ margin: 0 }}>{stage.label}… {stage.pct}%</p>
          </div>
        )}
        <button className="btn primary block" style={{ marginTop: 12 }} disabled={busy || !items.length} onClick={run}>
          {busy ? 'Menyusun kolase…' : `Buat kolase (${items.length} foto)`}
        </button>
        <button className="btn block" style={{ marginTop: 8 }} disabled={busy} onClick={onClose}>Batal</button>
        <p className="hint">Butuh {items.length} foto tersedia (lokal atau Cloud). Proses berjalan di perangkat — layar tetap menyala.</p>
      </div>
    </div>
  );
}
