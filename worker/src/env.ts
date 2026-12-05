export interface Env {
  DB: D1Database;
  PHOTOS: R2Bucket;
  ASSETS: Fetcher;
  BOOTSTRAP_PIN?: string;
  PIN_PEPPER?: string;
  ALLOWED_HOSTS?: string;
  MEDIA_TOKEN?: string;    // kunci gudang media (dipasang di VPS & worker Cloudflare)
  MEDIA_SERVER?: string;   // '1' = VPS (gerbang /media/* hidup); tidak dipasang di worker → 404
  MEDIA_BASE_URL?: string; // alamat terowongan gudang (dipakai worker Cloudflare)
  EMERGENCY_BASE_URL?: string; // R2 PUBLIC base — dipasang nanti lewat secret (Rilis C)
  RENDER_NODE_KEYS?: string;  // R109: daftar kunci node render (koma) — dipasang lewat secret; agen node fase 2 (ThinkPad/ThinkCentre/PC media) memakainya utk heartbeat/claim/result (header x-node-key). Tidak dipasang = jalur node tertutup, jalur staff tetap hidup.
}
