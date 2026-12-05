-- R64: super admin lintas workspace — penanda SATU akun admin yang boleh
-- melihat media semua workspace + menyalin berkas lintas workspace.
-- Hanya MENAMBAH kolom; SEMUA admin lama otomatis menjadi admin biasa
-- (super = 0) — perilaku admin biasa tidak berubah sedikit pun sampai
-- dipromosikan lewat scripts/make-super-admin.mjs (yang juga memastikan
-- hanya ada SATU super: akun lain di-demote otomatis).
ALTER TABLE admins ADD COLUMN super INTEGER NOT NULL DEFAULT 0;
