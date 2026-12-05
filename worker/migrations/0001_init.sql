CREATE TABLE accounts (
  id TEXT PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  pin_hash TEXT NOT NULL,
  pin_salt TEXT NOT NULL,
  pin_iterations INTEGER NOT NULL,
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active','locked')),
  quota_bytes INTEGER NOT NULL DEFAULT 1000000000,
  used_bytes INTEGER NOT NULL DEFAULT 0 CHECK (used_bytes >= 0),
  reserved_bytes INTEGER NOT NULL DEFAULT 0 CHECK (reserved_bytes >= 0),
  created_at INTEGER NOT NULL,
  CHECK (used_bytes + reserved_bytes <= quota_bytes)
);

CREATE TABLE sessions (
  id TEXT PRIMARY KEY,
  account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  created_at INTEGER NOT NULL,
  expires_at INTEGER NOT NULL
);
CREATE INDEX idx_sessions_account ON sessions(account_id);

CREATE TABLE children (
  id TEXT PRIMARY KEY,
  account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  name_key TEXT NOT NULL,
  class_name TEXT NOT NULL DEFAULT '',
  created_at INTEGER NOT NULL,
  UNIQUE (account_id, name_key)
);

CREATE TABLE activities (
  id TEXT PRIMARY KEY,
  account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  name_key TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  UNIQUE (account_id, name_key)
);

CREATE TABLE photos (
  account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  id TEXT NOT NULL,
  kind TEXT NOT NULL DEFAULT 'photo' CHECK (kind IN ('photo','video')),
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
  version INTEGER NOT NULL DEFAULT 1,
  PRIMARY KEY (account_id, id)
);
CREATE INDEX idx_photos_captured ON photos(account_id, captured_at DESC);

CREATE TABLE upload_reservations (
  id TEXT PRIMARY KEY,
  account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  photo_id TEXT NOT NULL,
  r2_key TEXT NOT NULL,
  reserved_size INTEGER NOT NULL CHECK (reserved_size > 0),
  actual_size INTEGER,
  status TEXT NOT NULL CHECK (status IN ('pending','uploaded','committed','released','expired')),
  meta_json TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  expires_at INTEGER NOT NULL
);
CREATE UNIQUE INDEX idx_reservations_active ON upload_reservations(account_id, photo_id) WHERE status IN ('pending','uploaded');
CREATE INDEX idx_reservations_expiry ON upload_reservations(account_id, status, expires_at);

CREATE TABLE login_attempts (
  key TEXT NOT NULL,
  at INTEGER NOT NULL
);
CREATE INDEX idx_login_attempts ON login_attempts(key, at);

CREATE TABLE audit_events (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  account_id TEXT,
  type TEXT NOT NULL,
  at INTEGER NOT NULL,
  detail TEXT
);
CREATE INDEX idx_audit_account ON audit_events(account_id, at);

-- Log perubahan foto untuk sinkronisasi lintas perangkat (diisi trigger).
CREATE TABLE photo_changes (
  seq INTEGER PRIMARY KEY AUTOINCREMENT,
  account_id TEXT NOT NULL,
  photo_id TEXT NOT NULL,
  at INTEGER NOT NULL
);
CREATE INDEX idx_photo_changes_account ON photo_changes(account_id, seq);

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
