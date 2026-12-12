-- R50: bintang favorit — sinkron antar perangkat (ditandai staf di galeri,
-- terlihat di semua perangkat lewat feed perubahan; siap dipakai dasbor
-- admin R51). Kolom additive kecil; baris lama otomatis bernilai 0 (bukan
-- favorit) sehingga perilaku pra-R50 tidak berubah sama sekali.
ALTER TABLE photos ADD COLUMN starred INTEGER NOT NULL DEFAULT 0;
