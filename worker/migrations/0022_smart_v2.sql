-- r91: skema final integrasi SMART — menggantikan tabel r90 (masih kosong).
-- Token & konfigurasi koneksi tersimpan di smart_config; hasil tarik di
-- smart_rombel/smart_siswa; jejak tiap sinkronisasi di smart_sync_log.
DROP TABLE IF EXISTS smart_sync_log;
DROP TABLE IF EXISTS smart_siswa;
DROP TABLE IF EXISTS smart_rombel;
DROP TABLE IF EXISTS smart_config;

CREATE TABLE smart_config (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  base_url TEXT NOT NULL DEFAULT '',
  token TEXT NOT NULL DEFAULT '',
  auth_style TEXT NOT NULL DEFAULT 'bearer',
  auth_header_name TEXT NOT NULL DEFAULT 'X-Auth-Token',
  auth_query_name TEXT NOT NULL DEFAULT 'token',
  rombel_path TEXT NOT NULL DEFAULT '/api/rombel',
  siswa_path TEXT NOT NULL DEFAULT '/api/siswa',
  rombel_envelope TEXT NOT NULL DEFAULT '',
  siswa_envelope TEXT NOT NULL DEFAULT '',
  page_param TEXT NOT NULL DEFAULT 'page',
  page_size INTEGER NOT NULL DEFAULT 200,
  page_size_param TEXT NOT NULL DEFAULT 'limit',
  map_rombel TEXT NOT NULL DEFAULT '{}',
  map_siswa TEXT NOT NULL DEFAULT '{}',
  updated_at INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE smart_rombel (
  id TEXT PRIMARY KEY,
  nama TEXT NOT NULL DEFAULT '',
  tingkat TEXT NOT NULL DEFAULT '',
  tahun TEXT NOT NULL DEFAULT '',
  wali TEXT NOT NULL DEFAULT '',
  raw TEXT NOT NULL DEFAULT '{}',
  synced_at INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS idx_smart_rombel_nama ON smart_rombel(nama);

CREATE TABLE smart_siswa (
  id TEXT PRIMARY KEY,
  nama TEXT NOT NULL DEFAULT '',
  nis TEXT NOT NULL DEFAULT '',
  nisn TEXT NOT NULL DEFAULT '',
  rombel_id TEXT NOT NULL DEFAULT '',
  rombel_nama TEXT NOT NULL DEFAULT '',
  jenis_kelamin TEXT NOT NULL DEFAULT '',
  aktif INTEGER NOT NULL DEFAULT 1,
  raw TEXT NOT NULL DEFAULT '{}',
  synced_at INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS idx_smart_siswa_rombel ON smart_siswa(rombel_id);
CREATE INDEX IF NOT EXISTS idx_smart_siswa_nama ON smart_siswa(nama);

CREATE TABLE smart_sync_log (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  mode TEXT NOT NULL DEFAULT '',
  status TEXT NOT NULL DEFAULT '',
  rombel_count INTEGER NOT NULL DEFAULT 0,
  siswa_count INTEGER NOT NULL DEFAULT 0,
  detail TEXT NOT NULL DEFAULT '',
  created_at INTEGER NOT NULL DEFAULT 0
);
