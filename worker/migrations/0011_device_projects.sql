-- R44: project per perangkat - penetapan project yang boleh dipakai tiap perangkat
-- (diatur admin; skenario beberapa HP masuk satu workspace sekaligus).
-- device_projects: TANPA baris = perangkat bebas memakai semua project (bawaan,
-- perilaku lama tetap); ADA baris = perangkat hanya boleh project yang ditetapkan.
-- project_id sengaja TANPA foreign key (gagal-tutup): bila project dihapus staf
-- lain, baris penetapan TETAP ada sehingga perangkat tidak mendadak bebas -
-- ia justru jadi dibatasi ketat sampai admin menetapkan ulang.
-- account_id ber-FK cascade: menghapus workspace ikut membersihkan penetapan.
CREATE TABLE device_projects (
  device_id TEXT NOT NULL,
  account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  project_id TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  PRIMARY KEY (device_id, account_id, project_id)
);
CREATE INDEX idx_device_projects_acc ON device_projects(account_id, device_id);

-- sessions.device_id: identitas perangkat (UUID lokal peramban, dikirim staf
-- saat masuk/aktivasi). Sesi lama (masuk sebelum R44) bernilai kosong = bebas
-- memakai semua project sampai perangkat itu masuk ulang.
ALTER TABLE sessions ADD COLUMN device_id TEXT NOT NULL DEFAULT '';
