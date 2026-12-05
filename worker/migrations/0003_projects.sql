-- Project (pendahuluan): sesi foto bertipe, dibuat sebelum memotret.
CREATE TABLE projects (
  id TEXT PRIMARY KEY,
  account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  name_key TEXT NOT NULL,
  type TEXT NOT NULL DEFAULT 'per_anak' CHECK (type IN ('per_anak','per_anak_catatan','umum')),
  created_at INTEGER NOT NULL,
  UNIQUE (account_id, name_key)
);

-- Catatan per foto (mis. isi cita-cita). Kolom baru di tabel photos (aman: additive).
ALTER TABLE photos ADD COLUMN note TEXT NOT NULL DEFAULT '';
