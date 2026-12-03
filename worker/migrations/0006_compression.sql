-- Tingkat kompresi media per workspace (diatur admin; dipakai klien saat memotret/mengimpor).
ALTER TABLE accounts ADD COLUMN compression_level TEXT NOT NULL DEFAULT 'medium'
  CHECK (compression_level IN ('original','low','medium','high','extreme'));
