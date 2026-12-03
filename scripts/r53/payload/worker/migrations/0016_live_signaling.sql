-- R53: live view (remote viewfinder) — bus sinyal + snapshot fallback + precap.
-- Model: 1 workspace (account) = 1 sesi live. HP (penyiara) & laptop (pengendali)
-- keduanya masuk ke workspace yang sama — tanpa kode pairing (mengikuti pola Remote
-- shutter R14). WebRTC P2P: offer/answer/ICE ditukarkan lewat bus live_signals
-- (polling D1, isi cuma beberapa KB); media mengalir LANGSUNG antar perangkat
-- (LAN maupun internet), tidak melewati Cloudflare.
-- Fallback (jaringan lambat / NAT memblokir P2P): HP menyalurkan JPEG kecil
-- berkala ke live_state.snapshot; laptop mem-poll = "CCTV jadul".
-- Semua baris ber-FK cascade ke accounts: hapus workspace = bersih otomatis.

CREATE TABLE live_state (
  account_id TEXT PRIMARY KEY REFERENCES accounts(id) ON DELETE CASCADE,
  hp_seen INTEGER NOT NULL DEFAULT 0,      -- detak jantung HP (epoch ms)
  pc_seen INTEGER NOT NULL DEFAULT 0,      -- detak jantung laptop (epoch ms)
  snapshot TEXT NOT NULL DEFAULT '',       -- data URL JPEG kecil (mode fallback)
  snapshot_ts INTEGER NOT NULL DEFAULT 0,
  updated_at INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE live_signals (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  from_role TEXT NOT NULL,                 -- 'hp' (penyiara) | 'pc' (pengendali)
  kind TEXT NOT NULL,                      -- offer | answer | ice | rate | bye
  payload TEXT NOT NULL,                   -- JSON kecil (SDP/kandidat ICE/param)
  created_at INTEGER NOT NULL,
  consumed INTEGER NOT NULL DEFAULT 0      -- 1 = sudah dibaca peran tujuan
);
CREATE INDEX idx_live_signals ON live_signals(account_id, consumed, id);

-- Umpan balik jepret remote: HP menyimpan pratinjau kecil pada baris perintah
-- segera setelah memicu jepretan, sehingga laptop langsung tahu "apa yang terjepret"
-- tanpa menunggu unggahan penuh selesai & tersinkron ke galeri.
ALTER TABLE shutter_commands ADD COLUMN precap TEXT NOT NULL DEFAULT '';

-- Form Ruang Kendali (R55): laptop boleh melampirkan data anak + kelas + kegiatan
-- pada perintah jepret; HP memakainya untuk satu jepretan itu saja.
-- NULL = perintah dari jalur lama → preset pra-jepret di HP tidak tersentuh.
ALTER TABLE shutter_commands ADD COLUMN child_name TEXT;
ALTER TABLE shutter_commands ADD COLUMN child_class TEXT;
ALTER TABLE shutter_commands ADD COLUMN activity TEXT;
