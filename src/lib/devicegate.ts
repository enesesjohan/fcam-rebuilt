// R63: GERBANG PERANGKAT (fitur 3/5) — status sisi klien.
// Perangkat baru yang belum selesai diatur (nama sah + PWA terpasang) masuk
// MODE TERBATAS: galeri hanya thumbnail kabur, unggah/ubah/hapus dimatikan
// server (403 device_gate), dan sesi berbatas waktu 3 menit (jawaban #2).
// Perangkat lama dikecualikan (legacy) — status tetap 'pass'.
// ATURAN NAMA DIRAHASIAKAN: teks di sini TIDAK PERNAH menyebut panjang
// minimum — hanya menyuruh "perjelas nama perangkat" (aturan asli hidup di
// worker/src/gate.ts dan tidak pernah dikirim ke klien).
// Pola store = devicelock.ts/pwa.ts (subscribe + snapshot utk useSyncExternalStore).
import { api, type GateInfo } from './api';
import { loadDevice } from './settings';
import { getPwaState } from './pwa';
import { isNativeApp } from './native'; // R74: APK = aplikasi terpasang (gerbang perangkat)

export type GateSnap = GateInfo;

let snap: GateSnap | null = null; // null = belum tahu (offline/boot) => diperlakukan lolos
const listeners = new Set<() => void>();

export function subscribeGate(fn: () => void): () => void { listeners.add(fn); return () => { listeners.delete(fn); }; }
export function getGateSnap(): GateSnap | null { return snap; }

function emit(): void { for (const l of listeners) l(); }

/** Pasang status baru (dari login/aktivasi/session/laporan). No-op bila identik. */
export function setGate(g: GateSnap | null | undefined): void {
  if (!g) return;
  if (snap && snap.pass === g.pass && snap.state === g.state && snap.nameOk === g.nameOk && snap.pwaOk === g.pwaOk && snap.deadline === g.deadline) return;
  snap = { pass: !!g.pass, state: g.state, nameOk: !!g.nameOk, pwaOk: !!g.pwaOk, deadline: g.deadline || 0 };
  emit();
}

/** Reset (keluar sesi / sesi berakhir). */
export function clearGate(): void { if (!snap) return; snap = null; emit(); }

/** Ambil status gerbang sesi ini (GET). Diam bila offline. */
export async function refreshGate(): Promise<GateSnap | null> {
  try { const r = await api.deviceGate(); setGate(r.gate); return r.gate; } catch { return null; }
}

/** Laporkan kemajuan: nama perangkat terbaru (Pengaturan) + status PWA.
 *  Dipanggil saat Simpan nama di Pengaturan, dan otomatis saat app berjalan
 *  terpasang (standalone) tapi gerbang belum lolos — menutup celah "sudah
 *  dipasang lalu kembali ke sesi lama yang masih terbatas". */
export async function reportGate(): Promise<GateSnap | null> {
  try {
    const r = await api.deviceGateReport({ deviceName: loadDevice().label, pwaInstalled: getPwaState().standalone || isNativeApp() }); // R74: APK = terpasang
    setGate(r.gate);
    return r.gate;
  } catch { return null; }
}

/** Langkah yang belum selesai — teks ramah TANPA membocorkan aturan (anti-leak). */
export function gateHints(g: GateSnap): { name: string; install: string } {
  return {
    name: g.nameOk
      ? 'Nama perangkat sudah sesuai.'
      : 'Beri nama perangkat yang jelas — buka Pengaturan, bagian Identitas perangkat, lalu tulis nama pemilik atau letak perangkatnya.',
    install: g.pwaOk
      ? 'Aplikasi sudah terpasang di perangkat ini.'
      : 'Pasang aplikasi ini ke layar utama perangkat: buka menu browser lalu pilih "Pasang aplikasi" / "Tambahkan ke layar utama".',
  };
}
