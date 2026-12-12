// R112 — EDITOR VIDEO OPENREEL: aplikasi editor terpisah (dist dibangun oleh
// workflow GitHub Actions `.github/workflows/editor-build.yml` dari repo
// Augani/openreel-video pada commit terpaku — lihat `editor-dist.sha`) yang
// dilayani di bawah path `/editor/`. Semua proses (linimasa multi-jalur,
// teks, transisi, efek, keyframe, musik, ekspor MP4/WebM) terjadi DI PERANGKAT
// pemakai lewat WebCodecs/WebGPU — tidak ada media yang pernah diunggah untuk
// diedit (sesuai UU PDP anak).
//
// R115 — EDITOR KHUSUS PC/LAPTOP (keputusan pengguna 2026-12-06): openreel
// dioptimalkan untuk layar lebar; di HP tampilannya rusak. Maka:
//   1) Gerbang editorPcOk(): tetikus presisi (pointer fine) + lebar layar
//      >= 1024px + UA bukan HP. Tombol/pintasan editor disembunyikan di HP
//      (pil navigasi bawah tidak lagi memuat tombol editor sama sekali);
//      entri PC ada di Sidebar (nav PC — .bnav memang tersembunyi >= 960px).
//   2) Sebelum membuka: DIALOG PENJELASAN jujur (appConfirm) — seluruh
//      kemampuan penyuntingan memakai sumber daya perangkat saat ini
//      (PC/laptop), video TIDAK diunggah ke server, dan penyuntingan
//      berbasis server masih dalam pengembangan.
//   3) Dibuka di TAB BARU (window.open '_blank') — aplikasi ini tetap
//      terbuka (dulu window.location menelan menu OCAMI).
// Syarat minimum perangkat: WebCodecs (Chrome/Edge 94+, Firefox 130+,
// Safari 16.4+).
import { appConfirm } from '../components/Dialog';
import { toast } from './toast';

/** Apakah perangkat ini sanggup menjalankan OpenReel (butuh WebCodecs)? */
export function openreelSupported(): boolean {
  return typeof window !== 'undefined'
    && typeof (window as unknown as Record<string, unknown>).VideoEncoder !== 'undefined'
    && typeof (window as unknown as Record<string, unknown>).VideoFrame !== 'undefined';
}

/** R115: apakah ini PC/laptop — tempat layar editor OpenReel layak dipakai?
 *  Tetikus presisi + lebar layar >= 1024px + UA bukan HP. Dipakai untuk
 *  menampilkan/menyembunyikan ENTRI editor (HP: sembunyi total). */
export function editorPcOk(): boolean {
  if (typeof window === 'undefined') return false;
  let fine = false;
  try { fine = window.matchMedia('(pointer: fine)').matches; } catch { fine = false; }
  const wide = window.innerWidth >= 1024;
  const ua = (typeof navigator !== 'undefined' && navigator.userAgent) || '';
  const mobileUA = /Android|iPhone|iPad|iPod|Mobile|Windows Phone/i.test(ua);
  return fine && wide && !mobileUA;
}

/** Catatan penjelasan jujur sebelum membuka editor (isi dialog appConfirm). */
export const EDITOR_NOTE = 'Seluruh kemampuan penyuntingan menggunakan sumber daya perangkat ini (PC/laptop) — video TIDAK diunggah ke server. Fitur penyuntingan berbasis server masih dalam pengembangan. Editor terbuka di tab baru; aplikasi ini tetap terbuka di tab sebelumnya.';

/** Toast: editor hanya untuk PC/laptop (dipakai jalur pintasan lama di HP). */
export const EDITOR_PC_MSG = 'Editor video saat ini hanya untuk PC/laptop. Buka aplikasi ini dari PC/komputer untuk menyunting video.';

/** Toast: perangkat tanpa WebCodecs (browser terlalu tua). */
export const EDITOR_WEBCODECS_MSG = 'Perangkat ini belum mendukung Editor video (butuh WebCodecs — Chrome/Edge 94+, Safari 16.4+, Firefox 130+). Gunakan perangkat lain untuk mengedit.';

/** Buka editor video di TAB BARU (`/editor/`). false = perangkat belum
 *  didukung atau tab baru diblokir (pemblokir pop-up). */
export function openVideoEditor(): boolean {
  if (!openreelSupported()) return false;
  const w = window.open('/editor/', '_blank', 'noopener');
  return !!w;
}

/** R115: pintu masuk editor dari UI — gerbang PC dulu, dialog penjelasan
 *  jujur, baru tab baru. Aman dipanggil dari mana pun (selalu berakhir
 *  damai: toast bila gerbang menolak, diam bila dibatalkan). */
export async function askOpenVideoEditor(): Promise<void> {
  if (!editorPcOk()) { toast(EDITOR_PC_MSG, 'err', 6000); return; }
  if (!openreelSupported()) { toast(EDITOR_WEBCODECS_MSG, 'err', 6000); return; }
  const ok = await appConfirm(EDITOR_NOTE, { title: 'Editor video (PC/laptop)', okLabel: 'Buka Editor', cancelLabel: 'Kembali' });
  if (!ok) return;
  if (!openVideoEditor()) toast('Tab editor gagal dibuka — pemblokir pop-up mungkin menahannya. Izinkan pop-up untuk situs ini lalu coba lagi.', 'err', 6000);
}
