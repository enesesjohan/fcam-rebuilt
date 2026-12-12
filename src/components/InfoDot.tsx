// R36: ikon info — penjelasan panjang (>= 2 kalimat) dipindah ke balik ikon
// ini agar layar tidak sesak (masukan tim lapangan). Ketuk untuk membuka
// dialog penjelasan; teksnya tetap utuh, hanya disembunyikan dari tampilan.
import { Info } from 'lucide-react';
import { appAlert } from './Dialog';

export function InfoDot({ title, text, label }: { title: string; text: string; label?: string }) {
  return (
    <button type="button" className="idot" aria-label={label ?? `Penjelasan: ${title}`} title={`Penjelasan: ${title}`}
      onClick={() => { void appAlert(text, { title }); }}>
      <Info size={13} aria-hidden="true" />
    </button>
  );
}
