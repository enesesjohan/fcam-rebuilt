-- ====================================================================
-- R20 SUARA & AUDIO — 0008_photos_kind_audio.sql
-- Perluas CHECK kolom kind pada tabel photos agar menerima 'audio'
-- (SQLite tidak bisa mengubah CHECK lama -> tabel dibangun ulang:
--  salinan struktur+data -> DROP -> RENAME; indeks/trigger dibuat ulang).
-- Dibuat otomatis oleh scripts/r20/r20_migrate.mjs pada 2026-10-18T22:36:45.510Z
-- ====================================================================

-- (tidak ada FK yang melibatkan photos — pragma defer tidak diperlukan)

CREATE TABLE photos_r20audio (
  account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  id TEXT NOT NULL,
  kind TEXT NOT NULL DEFAULT 'photo' CHECK (kind IN ('photo','video','audio')),
  filename TEXT NOT NULL,
  child_name TEXT NOT NULL,
  class_name TEXT NOT NULL DEFAULT '',
  activity_name TEXT NOT NULL DEFAULT '',
  captured_at INTEGER NOT NULL,
  saved_at INTEGER NOT NULL,
  mime TEXT NOT NULL,
  size_bytes INTEGER NOT NULL CHECK (size_bytes > 0),
  sha256 TEXT,
  device_id TEXT NOT NULL DEFAULT '',
  device_label TEXT NOT NULL DEFAULT '',
  r2_key TEXT NOT NULL UNIQUE,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  version INTEGER NOT NULL DEFAULT 1, note TEXT NOT NULL DEFAULT '',
  PRIMARY KEY (account_id, id)
);

-- salin seluruh data (kolom eksplisit, urutan aman)
INSERT INTO photos_r20audio (account_id, id, kind, filename, child_name, class_name, activity_name, captured_at, saved_at, mime, size_bytes, sha256, device_id, device_label, r2_key, created_at, updated_at, version, note)
SELECT account_id, id, kind, filename, child_name, class_name, activity_name, captured_at, saved_at, mime, size_bytes, sha256, device_id, device_label, r2_key, created_at, updated_at, version, note FROM photos;

-- hapus tabel lama, lalu ambil alih namanya
DROP TABLE photos;
ALTER TABLE photos_r20audio RENAME TO photos;

-- indeks asli dibuat ulang (ikut terhapus bersama tabel lama)
CREATE INDEX idx_photos_captured ON photos(account_id, captured_at DESC);

-- trigger asli dibuat ulang
CREATE TRIGGER trg_photos_ins AFTER INSERT ON photos
BEGIN
  INSERT INTO photo_changes(account_id, photo_id, at) VALUES (NEW.account_id, NEW.id, NEW.updated_at);
END;
CREATE TRIGGER trg_photos_upd AFTER UPDATE ON photos
BEGIN
  INSERT INTO photo_changes(account_id, photo_id, at) VALUES (NEW.account_id, NEW.id, NEW.updated_at);
END;
CREATE TRIGGER trg_photos_del AFTER DELETE ON photos
BEGIN
  INSERT INTO photo_changes(account_id, photo_id, at) VALUES (OLD.account_id, OLD.id, CAST(strftime('%s','now') AS INTEGER) * 1000);
END;
