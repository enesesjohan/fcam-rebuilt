-- R22: Folder galeri — tabel folders (diterapkan idempoten oleh scripts/r22/r22_patch.mjs
-- lewat: npx wrangler d1 execute <db> --remote --file <berkas ini>).
-- Konvensi: parent_id '' = folder akar (bukan NULL, agar UNIQUE 3 kolom bekerja
-- konsisten di SQLite yang menganggap NULL berbeda-beda). photos.folder_id NULL =
-- foto di galeri akar; kolom tsb ditambahkan patcher via ALTER TABLE terpisah
-- (SQLite tidak punya ADD COLUMN IF NOT EXISTS).
-- UNIQUE(account_id, parent_id, name_key): tidak ada nama kembar seinduk.
CREATE TABLE IF NOT EXISTS folders (
  id TEXT PRIMARY KEY,
  account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  name_key TEXT NOT NULL,
  parent_id TEXT NOT NULL DEFAULT '',
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  UNIQUE (account_id, parent_id, name_key)
);
