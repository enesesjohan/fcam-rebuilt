-- R17: Album Berbagi (tautan publik berdurasi / PIN untuk wali murid)
CREATE TABLE IF NOT EXISTS share_albums (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  workspace_id TEXT NOT NULL,
  pin_hash TEXT,
  pin_attempts INTEGER NOT NULL DEFAULT 0,
  pin_locked_until INTEGER,
  expires_at INTEGER,
  created_by TEXT NOT NULL DEFAULT '',
  created_at INTEGER NOT NULL,
  revoked INTEGER NOT NULL DEFAULT 0
);
CREATE TABLE IF NOT EXISTS share_items (
  album_id TEXT NOT NULL,
  photo_id TEXT NOT NULL,
  pos INTEGER NOT NULL DEFAULT 0,
  added_at INTEGER NOT NULL,
  PRIMARY KEY (album_id, photo_id)
);
CREATE INDEX IF NOT EXISTS idx_share_albums_ws ON share_albums (workspace_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_share_items_album ON share_items (album_id, pos);
