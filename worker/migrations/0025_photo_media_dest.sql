-- R103: lokasi blob foto di cloud — 'vps' (gudang lembaga, tujuan akhir) atau
-- 'emerg' (R2 darurat — dipakai saat gudang sedang perawatan/tumbang; cron
-- pemulihan harian memindahkan berkasnya ke gudang lalu mengubah kolom ini
-- menjadi 'vps', picu feed lintas perangkat). Dipakai ikon status galeri:
-- ✓✓ perangkat+cloud / awan R2 / server gudang-saja (src/lib/syncbadge.ts).
-- Baris lama dianggap 'vps' (gudang); bila ada berkas darurat terdampar,
-- cron pemulihan memperbaikinya dalam 24 jam (atau segera dari halaman admin).
ALTER TABLE photos ADD COLUMN media_dest TEXT NOT NULL DEFAULT 'vps' CHECK (media_dest IN ('vps','emerg'));
