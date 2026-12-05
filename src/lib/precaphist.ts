// R50: riwayat isian form "Data anak / Judul kegiatan" — tombol "Pakai lagi"
// satu ketuk mengisi ulang seluruh form (nama anak + kelas + kegiatan +
// catatan). Keputusan lapangan: tersimpan PER PERANGKAT (localStorage) —
// ringan, jalan offline, tanpa server, tanpa unggahan tambahan. Hanya 20
// isian terbaru; yang lama terdorong keluar otomatis. Entri dengan kegiatan
// kosong tidak pernah disimpan (kegiatan wajib sejak R49).
export interface PreCapHist { names: string[]; className: string; activityName: string; note: string; at: number }

const KEY = 'sl.precap.hist.v1';
export const PRECAP_HIST_MAX = 20;

/** Kunci dedup entri: nama (urut asli) + kelas + kegiatan (semua trim +
 *  lowercase). Catatan TIDAK ikut kunci — isian ulang entri lama cukup
 *  memperbarui catatan & waktunya, tidak membuat entri kembar. */
export function histKey(v: Pick<PreCapHist, 'names' | 'className' | 'activityName'>): string {
  return [v.names.filter(Boolean).map((s) => s.trim()).join('|'), v.className.trim(), v.activityName.trim()]
    .map((s) => s.toLowerCase()).join('::');
}

const isHist = (x: unknown): x is PreCapHist => {
  if (!x || typeof x !== 'object') return false;
  const h = x as Record<string, unknown>;
  return Array.isArray(h.names) && h.names.every((n) => typeof n === 'string')
    && typeof h.className === 'string' && typeof h.activityName === 'string'
    && typeof h.note === 'string' && typeof h.at === 'number'
    && h.activityName.trim().length > 0;
};

export function loadPreCapHist(): PreCapHist[] {
  try {
    const raw: unknown = JSON.parse(localStorage.getItem(KEY) ?? '[]');
    if (!Array.isArray(raw)) return [];
    return raw.filter(isHist).slice(0, PRECAP_HIST_MAX);
  } catch { return []; }
}

export function savePreCapHist(list: PreCapHist[]): void {
  try { localStorage.setItem(KEY, JSON.stringify(list.slice(0, PRECAP_HIST_MAX))); } catch { /* penuh / mode privat: abaikan */ }
}

/** Tambah satu isian ke daftar (MURNI — unit test memakai ini langsung).
 *  Entri yang sama naik ke depan dengan waktu diperbarui; panjang dibatasi
 *  PRECAP_HIST_MAX. Kegiatan kosong diabaikan (tidak masuk riwayat). */
export function pushPreCapHist(list: PreCapHist[], v: { names: string[]; className: string; activityName: string; note: string }, now = Date.now()): PreCapHist[] {
  const act = (v.activityName ?? '').trim();
  if (!act) return list;
  const entry: PreCapHist = {
    names: (v.names ?? []).filter(Boolean),
    className: (v.className ?? '').trim(),
    activityName: act,
    note: v.note ?? '',
    at: now,
  };
  const k = histKey(entry);
  const rest = list.filter((h) => histKey(h) !== k);
  return [entry, ...rest].slice(0, PRECAP_HIST_MAX);
}

/** Muat + tambah + simpan sekaligus (dipanggil form saat submit).
 *  Mengembalikan daftar baru supaya komponen bisa langsung memakainya. */
export function rememberPreCap(v: { names: string[]; className: string; activityName: string; note: string }, now = Date.now()): PreCapHist[] {
  const next = pushPreCapHist(loadPreCapHist(), v, now);
  savePreCapHist(next);
  return next;
}
