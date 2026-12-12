-- R42: proteksi perangkat - label perangkat & aktivitas terakhir pada sesi masuk.
-- device: nama yang dipilih staf (Pengaturan -> nama perangkat) atau label
-- otomatis dari peramban, dikirim saat masuk/aktivasi (kosong bila tidak ada).
-- last_seen: diperbarui hemat (maksimum sekali per 10 menit per sesi) agar
-- admin dapat melihat perangkat yang benar-benar aktif dan mengeluarkannya.
ALTER TABLE sessions ADD COLUMN device TEXT NOT NULL DEFAULT '';
ALTER TABLE sessions ADD COLUMN last_seen INTEGER NOT NULL DEFAULT 0;
