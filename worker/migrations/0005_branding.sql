-- Branding aplikasi (nama & ikon) — diatur super admin, dipakai seluruh perangkat.
-- Hanya MENAMBAH tabel baru; tabel lama tidak disentuh.
CREATE TABLE branding (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  app_name TEXT NOT NULL DEFAULT 'Sekolah Lens',
  updated_at INTEGER NOT NULL DEFAULT 1
);
INSERT INTO branding(id, app_name, updated_at) VALUES (1, 'Sekolah Lens', 1);
