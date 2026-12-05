-- R109 — STUDIO VIDEO: antrean render server (FASE 2 — jalannya disiapkan,
-- jalan dari fase 1 "render di HP" tinggal menyalakannya) + daftar node
-- render yayasan (ThinkPad Proxmox / ThinkCentre / PC media) + heartbeat.
-- Prinsip analisa 2026-12-03:
--   * timeline JSON v1 = KONTRAK BERSAMA renderer-HPer & renderer-server
--     (shared/vedit.ts — satu format, dua tempat render);
--   * HP staff TIDAK pernah bicara langsung ke sekolah — job masuk antrean
--     di sini, node menariknya dengan koneksi KELUAR (pola unggahan);
--   * status node disimpulkan dari HEARTBEAT (node diam > 3 menit = offline,
--     karena listrik padam tidak sempat pamit);
--   * klaim node yang basi (> 30 menit tanpa hasil) direset ke antrean —
--     "setengah masakan dibuang, order diulang dari awal".
CREATE TABLE IF NOT EXISTS vedit_jobs (
  id TEXT PRIMARY KEY,
  account_id TEXT NOT NULL,           -- pemilik job (staff yang mengantre)
  photo_id TEXT NOT NULL,             -- media sumber (asli TIDAK PERNAH diubah)
  device_id TEXT,                     -- perangkat pengantre (jejak audit)
  timeline TEXT NOT NULL,            -- JSON VeditTimeline v1 (kontrak bersama)
  format TEXT NOT NULL DEFAULT 'mp4',
  status TEXT NOT NULL DEFAULT 'queued'
    CHECK (status IN ('queued','claimed','running','done','failed','cancelled')),
  node_id TEXT,                       -- node yang menarik job
  result_photo_id TEXT,               -- media hasil (PhotoRec baru lewat alur unggah)
  error TEXT,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_vedit_jobs_owner ON vedit_jobs(account_id, created_at);
CREATE INDEX IF NOT EXISTS idx_vedit_jobs_queue ON vedit_jobs(status, created_at);

CREATE TABLE IF NOT EXISTS vedit_nodes (
  node_id TEXT PRIMARY KEY,           -- mis. 'thinkpad-proxmox', 'pc-media'
  label TEXT NOT NULL,
  caps TEXT NOT NULL DEFAULT '[]',    -- JSON: ['ffmpeg','remotion',...] (rute kemampuan)
  last_seen INTEGER NOT NULL
);
