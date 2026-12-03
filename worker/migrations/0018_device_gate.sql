-- R63: GERBANG PERANGKAT (fitur 3/5) — perangkat BARU wajib selesai diatur
-- (nama perangkat sah + aplikasi/PWA terpasang) sebelum boleh menulis
-- (unggah/ubah/hapus); selama belum, sesi berjalan dalam MODE TERBATAS:
-- galeri hanya thumbnail kabur + semua rute tulis 403 device_gate, dengan
-- batas waktu 3 menit (sessions.gate_deadline) — lewat waktu = dikeluarkan
-- (401 gate_expired). Berlaku ke SEMUA perangkat (HP/tablet/PC — jawaban #1).
--
-- device_gate: satu baris per device_id (UUID localStorage R44).
--   state 'legacy' = PENGECUALIAN PERMANEN (jawaban #4): perangkat yang sudah
--   dipakai sebelum R63 — di-backfill di bawah dari sesi yang ada. 'ok' =
--   lolos (nama + PWA), 'pending' = masih mode terbatas.
--   name_ok/pwa_ok = kemajuan dua syarat (pwa_ok LENGKET: pernah terpasang
--   tetap sah). label = nama tampilan terakhir (jejak audit).
--   ATURAN PANJANG NAMA (>= 5) HIDUP HANYA DI KODE WORKER (gate.ts, MIN_NAME)
--   — sengaja TIDAK PERNAH dibocorkan ke respons/teks UI (permintaan user:
--   aturan disembunyikan; pesan hanya menyuruh "perjelas nama perangkat").
--
-- sessions.gate_ok default 1 = SEMUA sesi lama dianggap lolos (perangkat
-- pra-R63 = pengecualian; deploy tanpa mengunci siapa pun yang sedang masuk).
-- Sesi baru ditulis eksplisit oleh worker (login/aktivasi). gate_deadline
-- 0 = tanpa batas (perilaku lama); > 0 = mode terbatas berakhir pada epoch ms.
CREATE TABLE device_gate (
  device_id TEXT NOT NULL PRIMARY KEY,
  state TEXT NOT NULL DEFAULT 'pending',
  name_ok INTEGER NOT NULL DEFAULT 0,
  pwa_ok INTEGER NOT NULL DEFAULT 0,
  label TEXT NOT NULL DEFAULT '',
  updated_at INTEGER NOT NULL
);

-- Pengecualian massal (jawaban #4): semua perangkat yang SUDAH punya sesi
-- pra-R63 -> legacy (nama & PWA dianggap sah, selamanya).
INSERT OR IGNORE INTO device_gate(device_id, state, name_ok, pwa_ok, label, updated_at)
  SELECT device_id, 'legacy', 1, 1, MAX(device), CAST(strftime('%s','now') AS INTEGER) * 1000
  FROM sessions WHERE device_id <> '' GROUP BY device_id;

ALTER TABLE sessions ADD COLUMN gate_ok INTEGER NOT NULL DEFAULT 1;
ALTER TABLE sessions ADD COLUMN gate_deadline INTEGER NOT NULL DEFAULT 0;
