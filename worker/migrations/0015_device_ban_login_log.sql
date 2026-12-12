-- R51: blokir perangkat TOTAL + laporan percobaan masuk (fitur #3 mase).
-- device_bans: satu baris per perangkat = BLOKIR TOTAL lintas workspace.
-- Saat admin memasang blokir, SEMUA sesi perangkat itu langsung dihapus;
-- percobaan masuk berikutnya dari perangkat itu ditolak (403) SETELAH
-- rate-limit tapi SEBELUM kredensial diperiksa (tidak membakar bucket
-- rate-limit & tidak membocorkan benar/salahnya PIN). Perangkat ter-ban
-- juga tidak bisa mengaktifkan workspace baru.
-- device = label snapshot saat diblokir (diambil dari sesi terakhir sebelum
-- dihapus; kosong = label tidak diketahui). TANPA account_id: blokir berlaku
-- ke seluruh lembaga (skenario HP hilang/dicuri/dipakai orang luar).
-- Buka blokir = hapus baris; perangkat boleh masuk lagi dengan kredensial sah.
CREATE TABLE device_bans (
  device_id TEXT NOT NULL PRIMARY KEY,
  device TEXT NOT NULL DEFAULT '',
  reason TEXT NOT NULL DEFAULT '',
  created_at INTEGER NOT NULL,
  banned_by TEXT NOT NULL DEFAULT ''
);

-- login_log: SEMUA percobaan masuk (staf via kode+PIN, admin via nama+sandi),
-- berhasil maupun gagal, utk laporan admin (fitur #3). Riwayat otomatis
-- dipangkas ke 2000 baris terakhir oleh worker saat mencatat (bounded).
-- Tanpa FK ke accounts: usaha masuk dengan kode yang tidak dikenal tetap
-- tercatat (account_id NULL) - justru itu yang ingin dilihat admin.
-- code utk admin = '(admin) <nama>'; utk staf = kode workspace yang dicoba.
CREATE TABLE login_log (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  at INTEGER NOT NULL,
  code TEXT NOT NULL DEFAULT '',
  account_id TEXT,
  ok INTEGER NOT NULL DEFAULT 0,
  reason TEXT NOT NULL DEFAULT '',
  ip TEXT NOT NULL DEFAULT '',
  device TEXT NOT NULL DEFAULT '',
  device_id TEXT NOT NULL DEFAULT ''
);
CREATE INDEX idx_login_log_at ON login_log(at);
CREATE INDEX idx_login_log_ok_at ON login_log(ok, at);
