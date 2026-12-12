// R95: GANTI WORKSPACE TANPA KELUAR (permintaan staf lapangan 2026-11-23:
// "misal kita kerja di UNIT SDIT dan Pondok... bisa switch workspace TKIT,
// lalu ke SDIT lalu ke PONDOK — tak perlu log out dulu"). Daftar workspace
// yang pernah dipakai DI PERANGKAT INI (localStorage 'sl.wslist'):
// kode + nama saja, PIN TIDAK PERNAH disimpan. Pindah = login senyap ke
// workspace tujuan (PIN tujuan ditanya sekali saat pindah) → server
// menerbitkan sesi baru; gerbang perangkat R63 TETAP lolos (registrasi
// melekat pada device_id, bukan akun). localStorage dibaca saat DIPANGGIL
// (bukan saat modul dimuat) supaya murni & mudah diuji.
export interface SavedWs { code: string; name: string; at: number }

const KEY = 'sl.wslist';
const MAX = 10;

export function normWsCode(s: unknown): string {
  return typeof s === 'string' ? s.toUpperCase().replace(/[^A-Z0-9]/g, '').slice(0, 16) : '';
}

function read(): SavedWs[] {
  try {
    const v = JSON.parse(localStorage.getItem(KEY) ?? '[]');
    if (!Array.isArray(v)) return [];
    return v
      .filter((w): w is SavedWs => !!w && typeof w === 'object' && typeof (w as SavedWs).code === 'string')
      .map((w) => ({ code: normWsCode(w.code), name: typeof w.name === 'string' ? w.name.slice(0, 60) : '', at: Number(w.at) || 0 }))
      .filter((w) => w.code);
  } catch { return []; }
}

function write(list: SavedWs[]) {
  try { localStorage.setItem(KEY, JSON.stringify(list.slice(0, MAX))); } catch { /* */ }
}

export function listSavedWs(): SavedWs[] { return read(); }

/** Catat/segarkan workspace yang baru dipakai (dipanggil setelah login sukses).
 *  Nama kosong tidak menghapus nama lama (workspace ditambah manual duluan). */
export function rememberWs(code: unknown, name: unknown): SavedWs[] {
  const c = normWsCode(code);
  if (!c) return read();
  const n = typeof name === 'string' ? name.replace(/\s+/g, ' ').trim().slice(0, 60) : '';
  const prev = read().find((w) => w.code === c);
  const out = [{ code: c, name: n || prev?.name || '', at: Date.now() }, ...read().filter((w) => w.code !== c)];
  write(out);
  return out;
}

/** Tambahkan workspace ke daftar lewat kodenya saja (nama terisi setelah
 *  pindah/login pertama yang berhasil). Idempoten. */
export function addWsByCode(code: unknown): SavedWs[] {
  const c = normWsCode(code);
  const cur = read();
  if (!c || cur.some((w) => w.code === c)) return cur;
  const out = [...cur, { code: c, name: '', at: Date.now() }];
  write(out);
  return out;
}

export function forgetWs(code: unknown): SavedWs[] {
  const c = normWsCode(code);
  write(read().filter((w) => w.code !== c));
  return read();
}
