// R102 INSTAN-JEPRET: "upgrade diam-diam" draf.
// Rana ditekan → draf SEKETIKA dari frame pratinjau (geometri terjamin R88)
// → layar ulas/form langsung terbuka. Versi TAJAM (sensor penuh + NCC +
// encode) menyusul di belakang dan MENGGANTI isi draf: blob, ukuran,
// thumbnail (emitChange → layar yang terbuka menyegarkan sendiri).
// Jaminan: (1) unggahan/finalisasi menunggu versi tajam lewat awaitUpgrade
// (dipanggil sync.ts sebelum kirim; jalur remote/pra-jepret sebelum kirim;
// ReviewScreen sebelum finalisasi); (2) kegagalan pipeline tajam TIDAK
// PERNAH membatalkan draf — draf instan tetap; (3) satu rencana per id.
// Modul ini SENGAJA murni (tanpa impor IndexedDB) supaya teruji penuh.
const pending = new Map<string, Promise<unknown>>();

/** Daftarkan rencana: tunggu `sharp`; bila menghasilkan blob berisi,
 *  terapkan lewat `apply` (mis. upgradeDraft). Semua galat ditelan — draf
 *  sudah aman di tangan pemanggil sejak panggilan ini; ini hanya penyempurna. */
export function planUpgrade(id: string, sharp: Promise<Blob | null>, apply: (id: string, blob: Blob) => Promise<unknown>): void {
  if (pending.has(id)) return;
  const run = (async () => {
    let b: Blob | null = null;
    try { b = await sharp; } catch { b = null; }
    if (b && b.size > 0) { try { await apply(id, b); } catch { /* draf tetap */ } }
  })().catch(() => { /* draf tetap */ });
  pending.set(id, run);
  void run.finally(() => { if (pending.get(id) === run) pending.delete(id); });
}

/** Tunggu rencana (bila ada) selesai — dipakai sebelum unggah/finalisasi
 *  agar yang terkirim selalu versi tajam. Tanpa rencana → selesai seketika. */
export async function awaitUpgrade(id: string): Promise<void> {
  while (pending.has(id)) {
    const p = pending.get(id);
    if (!p) return;
    await p;
  }
}
