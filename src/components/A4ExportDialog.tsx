// R52: A4ExportDialog — ekspor foto terpilih jadi lembar A4 300 DPI (2480×3508)
// siap cetak. Mode FIT (seluruh foto tampil, tidak ada yang terpotong) +
// penanda 300 DPI di header JPEG (JFIF) supaya percetakan langsung mengerti.
// Kelas CSS dipakai ulang (nol CSS baru).
import { useMemo, useState } from 'react';
import { Printer } from 'lucide-react';
import { InfoDot } from './InfoDot';
import { toast } from '../lib/toast';
import { A4_LAYOUTS, a4Layout, exportA4, planA4Sheets, type A4LayoutKey } from '../lib/a4export';
import type { PhotoRec } from '../lib/types';

export function A4ExportDialog({ list, onClose, onFinished }: { list: PhotoRec[]; onClose: () => void; onFinished: () => void }) {
  const items = useMemo(() => list.filter((p) => p.kind === 'photo' && p.state !== 'delete_pending'), [list]);
  const skipped = list.length - items.length;
  const [layout, setLayout] = useState<A4LayoutKey>('4');
  const [deliver, setDeliver] = useState<'download' | 'share'>('download');
  const [busy, setBusy] = useState(false);
  const [stage, setStage] = useState<{ done: number; total: number; label: string } | null>(null);
  const [done, setDone] = useState<{ sheets: number; files: number; mb: string; share?: string } | null>(null);

  const def = a4Layout(layout);
  const sheets = planA4Sheets(items, def.per).length;

  async function run() {
    if (busy || !items.length) return;
    setBusy(true);
    try {
      const r = await exportA4(items, {
        layout, deliver,
        onProgress: (done, total, label) => setStage({ done, total, label }),
      });
      setDone({ sheets: r.sheets, files: r.files, mb: (r.bytes / 1_000_000).toFixed(1), share: r.share });
    } catch (e: any) {
      toast(e?.message ?? 'Gagal mengekspor A4.', 'err', 5000);
    } finally {
      setBusy(false);
      setStage(null);
    }
  }

  if (done) {
    return (
      <div className="modal" onClick={onFinished}>
        <div className="sheet" onClick={(e) => e.stopPropagation()}>
          <b>Ekspor A4 selesai</b>
          <p className="hint">
            {done.sheets} lembar A4 300 DPI ({done.files} berkas JPEG, ±{done.mb} MB){done.share === 'shared' ? ' dikirim lewat panel berbagi' : ' diunduh ke folder Unduhan'}.
            {' '}Setiap berkas berukuran 2480×3508 piksel dengan penanda 300 DPI — siap dikirim ke percetakan/toko foto apa saja.
          </p>
          <button className="btn primary block" style={{ marginTop: 10 }} onClick={onFinished}>Selesai</button>
        </div>
      </div>
    );
  }

  return (
    <div className="modal" onClick={busy ? undefined : onClose}>
      <div className="sheet" onClick={(e) => e.stopPropagation()}>
        <b><Printer size={16} /> Ekspor A4 300 DPI — {items.length} foto<InfoDot title="Ekspor A4 300 DPI" text={'Menyusun foto terpilih menjadi lembar cetak A4 (210×297 mm) pada 300 DPI = 2480×3508 piksel. Setiap foto tampil UTUH (mode fit — tidak ada yang terpotong) di kotaknya, latar putih. Hasil = berkas JPEG unduhan dengan penanda 300 DPI di header — bukan item galeri. Foto asli tidak berubah.'} /></b>
        {skipped > 0 && <p className="hint">{skipped} item dilewati (bukan foto) — lembar A4 hanya bisa berisi foto.</p>}
        <p className="fs-section">Tata letak</p>
        <div className="row wrap">
          {A4_LAYOUTS.map((l) => (
            <button key={l.key} className={`chip ${layout === l.key ? 'sel' : ''}`} disabled={busy} onClick={() => setLayout(l.key)}>{l.label}</button>
          ))}
        </div>
        <p className="hint">{items.length} foto → <b>{sheets} lembar</b> · ukuran tiap lembar 2480×3508px (A4 @ 300 DPI) · JPEG kualitas tinggi.</p>
        <p className="fs-section">Kirim hasil ke</p>
        <div className="row wrap">
          <button className={`chip ${deliver === 'download' ? 'sel' : ''}`} disabled={busy} onClick={() => setDeliver('download')}>Unduh (ZIP / JPEG)</button>
          <button className={`chip ${deliver === 'share' ? 'sel' : ''}`} disabled={busy} onClick={() => setDeliver('share')}>Bagikan (WhatsApp dsb.)</button>
        </div>
        {stage && (
          <div style={{ marginTop: 10 }}>
            <div className="meter" role="progressbar" aria-valuenow={stage.done} aria-valuemin={0} aria-valuemax={stage.total} aria-label="Progres ekspor A4">
              <div style={{ width: `${Math.round((stage.done / Math.max(1, stage.total)) * 100)}%` }} />
            </div>
            <p className="hint" style={{ margin: 0 }}>{stage.label}… ({stage.done}/{stage.total})</p>
          </div>
        )}
        <button className="btn primary block" style={{ marginTop: 12 }} disabled={busy || !items.length} onClick={run}>
          {busy ? 'Menyusun lembar A4…' : `Buat ${sheets} lembar A4`}
        </button>
        <button className="btn block" style={{ marginTop: 8 }} disabled={busy} onClick={onClose}>Batal</button>
        <p className="hint">Butuh foto tersedia (lokal atau Cloud). Proses berjalan di perangkat — layar tetap menyala.</p>
      </div>
    </div>
  );
}
