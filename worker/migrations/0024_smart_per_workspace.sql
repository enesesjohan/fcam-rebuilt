-- r93: tabel SMART jadi PER-WORKSPACE (account_id): smart_config ber-PK
-- account_id; smart_siswa/smart_rombel ber-PK (account_id,id); pemetaan hasil
-- tarik ke Daftar Anak ada di smart_ws_children; baris warisan (account_id='')
-- dipindahkan ke workspace pertama (UPDATE di bawah).
--
-- REPARASI R103.1 (2026-12-01): versi pertama berkas ini mengasumsikan kolom
-- r92 (secret, school_id, tahun_ajaran, semester, mode) sudah ditambahkan ke
-- smart_config oleh r92.sh DI LUAR jalur migrasi (berkas 0023 hanya komentar,
-- tanpa satu pun pernyataan). Ketika 0021-0023 pertama kali dijalankan lewat
-- `wrangler d1 migrations apply`, 0022 membuat ulang smart_config dalam
-- bentuk 0022 yang TIDAK punya kolom itu, sehingga INSERT..SELECT lama gagal
-- ("no such column: secret"). Perbaikan: kolom r92 diisi nilai baku ('' dan
-- mode='djn' — sama persis dengan default r92/r93). smart_ws_children dibuat
-- IF NOT EXISTS karena tabelnya dibuat r93.sh di luar jalur migrasi dan data
-- pemetaannya dipertahankan. Konfigurasi SMART yang terhapus oleh 0022 cukup
-- diisi ulang sekali dari dasbor admin, lalu "Tarik Data" — data foto, akun,
-- dan Daftar Anak (children) tidak tersentuh.
CREATE TABLE smart_config_r93 (account_id TEXT PRIMARY KEY, base_url TEXT NOT NULL DEFAULT '', token TEXT NOT NULL DEFAULT '', secret TEXT NOT NULL DEFAULT '', school_id TEXT NOT NULL DEFAULT '', tahun_ajaran TEXT NOT NULL DEFAULT '', semester TEXT NOT NULL DEFAULT '', mode TEXT NOT NULL DEFAULT 'djn', auth_style TEXT NOT NULL DEFAULT 'bearer', auth_header_name TEXT NOT NULL DEFAULT 'X-Auth-Token', auth_query_name TEXT NOT NULL DEFAULT 'token', rombel_path TEXT NOT NULL DEFAULT '/api/rombel', siswa_path TEXT NOT NULL DEFAULT '/api/siswa', rombel_envelope TEXT NOT NULL DEFAULT '', siswa_envelope TEXT NOT NULL DEFAULT '', page_param TEXT NOT NULL DEFAULT 'page', page_size INTEGER NOT NULL DEFAULT 200, page_size_param TEXT NOT NULL DEFAULT 'limit', map_rombel TEXT NOT NULL DEFAULT '{}', map_siswa TEXT NOT NULL DEFAULT '{}', updated_at INTEGER NOT NULL DEFAULT 0);
INSERT INTO smart_config_r93 (account_id, base_url, token, secret, school_id, tahun_ajaran, semester, mode, auth_style, auth_header_name, auth_query_name, rombel_path, siswa_path, rombel_envelope, siswa_envelope, page_param, page_size, page_size_param, map_rombel, map_siswa, updated_at) SELECT '', base_url, token, '', '', '', '', 'djn', auth_style, auth_header_name, auth_query_name, rombel_path, siswa_path, rombel_envelope, siswa_envelope, page_param, page_size, page_size_param, map_rombel, map_siswa, updated_at FROM smart_config;
DROP TABLE smart_config;
ALTER TABLE smart_config_r93 RENAME TO smart_config;
CREATE TABLE smart_rombel_r93 (account_id TEXT NOT NULL DEFAULT '', id TEXT NOT NULL, nama TEXT NOT NULL DEFAULT '', tingkat TEXT NOT NULL DEFAULT '', tahun TEXT NOT NULL DEFAULT '', wali TEXT NOT NULL DEFAULT '', raw TEXT NOT NULL DEFAULT '{}', synced_at INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (account_id, id));
INSERT INTO smart_rombel_r93 (account_id, id, nama, tingkat, tahun, wali, raw, synced_at) SELECT '', id, nama, tingkat, tahun, wali, raw, synced_at FROM smart_rombel;
DROP TABLE smart_rombel;
ALTER TABLE smart_rombel_r93 RENAME TO smart_rombel;
CREATE TABLE smart_siswa_r93 (account_id TEXT NOT NULL DEFAULT '', id TEXT NOT NULL, nama TEXT NOT NULL DEFAULT '', nis TEXT NOT NULL DEFAULT '', nisn TEXT NOT NULL DEFAULT '', rombel_id TEXT NOT NULL DEFAULT '', rombel_nama TEXT NOT NULL DEFAULT '', jenis_kelamin TEXT NOT NULL DEFAULT '', aktif INTEGER NOT NULL DEFAULT 1, raw TEXT NOT NULL DEFAULT '{}', synced_at INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (account_id, id));
INSERT INTO smart_siswa_r93 (account_id, id, nama, nis, nisn, rombel_id, rombel_nama, jenis_kelamin, aktif, raw, synced_at) SELECT '', id, nama, nis, nisn, rombel_id, rombel_nama, jenis_kelamin, aktif, raw, synced_at FROM smart_siswa;
DROP TABLE smart_siswa;
ALTER TABLE smart_siswa_r93 RENAME TO smart_siswa;
ALTER TABLE smart_sync_log ADD COLUMN account_id TEXT NOT NULL DEFAULT '';
CREATE TABLE IF NOT EXISTS smart_ws_children (account_id TEXT NOT NULL, child_id TEXT NOT NULL, siswa_id TEXT NOT NULL DEFAULT '', updated_at INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (account_id, child_id));
CREATE INDEX IF NOT EXISTS idx_smart_siswa_ws ON smart_siswa(account_id);
CREATE INDEX IF NOT EXISTS idx_smart_rombel_ws ON smart_rombel(account_id);
CREATE INDEX IF NOT EXISTS idx_smart_siswa_nama ON smart_siswa(nama);
CREATE INDEX IF NOT EXISTS idx_smart_rombel_nama ON smart_rombel(nama);
CREATE INDEX IF NOT EXISTS idx_smart_log_ws ON smart_sync_log(account_id);
UPDATE smart_config SET account_id = 'd34f6abe-03be-45c1-8362-b1ca2783d282' WHERE account_id = '' AND NOT EXISTS (SELECT 1 FROM smart_config c2 WHERE c2.account_id = 'd34f6abe-03be-45c1-8362-b1ca2783d282');
UPDATE smart_siswa SET account_id = 'd34f6abe-03be-45c1-8362-b1ca2783d282' WHERE account_id = '';
UPDATE smart_rombel SET account_id = 'd34f6abe-03be-45c1-8362-b1ca2783d282' WHERE account_id = '';
UPDATE smart_sync_log SET account_id = 'd34f6abe-03be-45c1-8362-b1ca2783d282' WHERE account_id = '';
