-- R59: catatan folder — teks pengingat per folder (mis. "kelas 6A pakai
-- seragam pramuka — foto formal dulu") yang tampil di galeri staf di semua
-- perangkat. Additif & aman: kolom baru NOT NULL DEFAULT '' sehingga folder
-- lama berperilaku sama (tanpa catatan). String kosong = tanpa catatan.
-- Panjang divalidasi di worker (maks 280) dan dicerminkan di klien.
ALTER TABLE folders ADD COLUMN note TEXT NOT NULL DEFAULT '';
