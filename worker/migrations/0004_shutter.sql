-- Perintah jepret jarak jauh: dikirim dari perangkat lain dalam workspace yang sama,
-- dikonsumsi oleh HP yang sedang dalam mode Remote (sekali baca = sekali jepret).
CREATE TABLE shutter_commands (
  id TEXT PRIMARY KEY,
  account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  created_at INTEGER NOT NULL,
  expires_at INTEGER NOT NULL,
  taken INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX idx_shutter_account ON shutter_commands(account_id, taken, expires_at);
