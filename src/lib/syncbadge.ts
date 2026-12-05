// R103: IKON STATUS SIMPAN (permintaan pengguna 2026-12-01: "gaya WhatsApp") —
// murni, tanpa React/DOM, supaya bisa diuji (tests/r103-uinav.test.ts) dan
// dipakai semua tampilan galeri (kisi / tabel / rincian) dari satu sumber:
//   double  ✓✓ dua centang  — tersimpan di perangkat + cloud (gudang lembaga)
//   cloud   awan outline    — tersimpan di R2 (cadangan darurat; belum di gudang)
//   server  ikon server     — hanya di gudang lembaga (cloud), salinan perangkat sudah dibersihkan
//   up      panah naik      — sedang mengunggah
//   queue   antre           — menunggu giliran unggah (aman di perangkat)
//   warn    seru            — unggah gagal (dicoba ulang otomatis)
//   text    label teks      — status lain yang perlu kata-kata (Perlu nama / Kuota penuh / Menghapus)
import type { PhotoRec } from './types';

export type SyncBadgeKind = 'double' | 'cloud' | 'server' | 'up' | 'queue' | 'warn' | 'text';
export interface SyncBadgeInfo { kind: SyncBadgeKind; text?: string }

export function syncBadge(p: Pick<PhotoRec, 'state' | 'loc' | 'mediaDest'>): SyncBadgeInfo {
  if (p.state === 'synced') {
    if (p.mediaDest === 'emerg') return { kind: 'cloud' }; // R2 darurat menang atas segalanya — blob belum di gudang
    if (p.loc === 'none') return { kind: 'server' }; // hanya gudang, tidak di perangkat
    return { kind: 'double' }; // perangkat + cloud — lengkap
  }
  if (p.state === 'uploading') return { kind: 'up' };
  if (p.state === 'ready_to_upload') return { kind: 'queue' };
  if (p.state === 'upload_failed') return { kind: 'warn' };
  if (p.state === 'needs_review') return { kind: 'text', text: 'Perlu nama' };
  if (p.state === 'quota_blocked') return { kind: 'text', text: 'Kuota penuh' };
  return { kind: 'text', text: 'Menghapus' }; // delete_pending
}

/** Keterangan panjang (tooltip/aria) untuk ikon status — satu bahasa di semua tampilan. */
export function syncBadgeTitle(p: Pick<PhotoRec, 'state' | 'loc' | 'mediaDest'>): string {
  const b = syncBadge(p);
  switch (b.kind) {
    case 'double': return 'Tersimpan di perangkat + cloud (gudang lembaga)';
    case 'cloud': return 'Tersimpan di R2 (cadangan cloud) — otomatis pindah ke gudang lembaga saat gudang sehat';
    case 'server': return 'Hanya di gudang lembaga (cloud) — salinan perangkat ini sudah dibersihkan';
    case 'up': return 'Sedang mengunggah…';
    case 'queue': return 'Antre unggah — aman di perangkat';
    case 'warn': return 'Unggah gagal — dicoba ulang otomatis';
    default: return b.text ?? '';
  }
}
