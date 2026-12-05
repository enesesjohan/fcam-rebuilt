-- R49: delegasi capture per perangkat (diatur admin; permintaan staf titik-5).
-- device_capture_policy: TANPA baris = perangkat bebas memotret & merekam
-- (bawaan, perilaku lama tetap). ADA baris = policy 'foto' (hanya boleh jepret
-- foto), 'video' (hanya boleh merekam video), atau 'blokir' (kamera dimatikan
-- sama sekali). Kebijakan TIDAK menyentuh audio (R20 — bukan hasil kamera) dan
-- TIDAK menghapus/menahan unggahan yang sudah sah sebelum kebijakan berubah:
-- berkas lama tetap aman dan bisa masuk antrean ulang bila admin membuka lagi.
-- account_id ber-FK cascade: menghapus workspace ikut membersihkan kebijakan.
CREATE TABLE device_capture_policy (
  device_id TEXT NOT NULL,
  account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  policy TEXT NOT NULL DEFAULT '',
  updated_at INTEGER NOT NULL,
  PRIMARY KEY (device_id, account_id)
);
CREATE INDEX idx_device_policy_acc ON device_capture_policy(account_id, device_id);
