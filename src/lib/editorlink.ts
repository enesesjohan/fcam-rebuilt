// R112 — EDITOR VIDEO OPENREEL: aplikasi editor terpisah (dist dibangun oleh
// workflow GitHub Actions `.github/workflows/editor-build.yml` dari repo
// Augani/openreel-video pada commit terpaku — lihat `editor-dist.sha`) yang
// dilayani di bawah path `/editor/` dan dibuka sebagai HALAMAN PENUH dari
// galeri (alat video, menu konteks) maupun dari pil navigasi bawah.
//
// Kenapa aplikasi terpisah, bukan komponen dalam galeri: OpenReel adalah editor
// utuh (linimasa multi-jalur, transisi, efek, keyframe, ekspor MP4/WebM) yang
// memproses SEMUANYA DI PERANGKAT pemakai lewat WebCodecs/WebGPU — tidak ada
// media yang pernah diunggah untuk diedit (sesuai UU PDP anak). Asetnya
// dibangun sekali oleh CI dan di-cache SW perangkat setelah kunjungan pertama.
//
// Syarat minimum perangkat: WebCodecs (Chrome/Edge 94+, Firefox 130+,
// Safari 16.4+). HP staf yang lebih tua tetap bisa memakai galeri biasa.

/** Apakah perangkat ini sanggup menjalankan OpenReel (butuh WebCodecs)? */
export function openreelSupported(): boolean {
  return typeof window !== 'undefined'
    && typeof (window as unknown as Record<string, unknown>).VideoEncoder !== 'undefined'
    && typeof (window as unknown as Record<string, unknown>).VideoFrame !== 'undefined';
}

/**
 * Buka editor video (halaman penuh `/editor/`). Mengembalikan false bila
 * perangkat belum didukung — pemanggil bertugas memberi tahu pemakainya
 * dengan pesan yang jujur (pemanggil menyiapkan toast).
 */
export function openVideoEditor(): boolean {
  if (!openreelSupported()) return false;
  window.location.href = '/editor/';
  return true;
}
