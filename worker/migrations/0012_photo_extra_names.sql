-- ====================================================================
-- R47 FORM PRA-JEPRET + FOTO BERSAMA — 0012_photo_extra_names.sql
-- Foto bersama: satu foto boleh memuat BANYAK anak (semua nama setara).
-- child_name tetap memuat nama PERTAMA (kolom lama dipertahankan supaya
-- perangkat lama & semua query lama tetap jalan); nama lainnya disimpan
-- di kolom baru extra_names sebagai array JSON ('["Budi","Cita"]', kosong ''
-- untuk foto satu anak / warisan pra-R47).
-- Additive & aman: ALTER tambah kolom — TANPA bangun-ulang tabel, tanpa
-- menyentuh CHECK/indeks/trigger (pola 0003_projects).
-- ====================================================================

ALTER TABLE photos ADD COLUMN extra_names TEXT NOT NULL DEFAULT '';
