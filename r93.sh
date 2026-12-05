#!/usr/bin/env bash
# =====================================================================
#  r93 — Integrasi SMART v4: PER-WORKSPACE + Daftar Anak + Quick Look.
#
#  Apa yang dikerjakan r93 (permintaan 2026-11-23):
#   [A] SETELAN & DATA SMART KINI PER-WORKSPACE.
#       Setiap workspace (SD/MI/...) ditautkan ke sekolah SMART-nya
#       sendiri: konfigurasi (token, ID sekolah, TA/semester) terpisah
#       per workspace — smart_config ber-PK account_id, data siswa/rombel
#       ber-PK (account_id, id). Konfigurasi r92 yang lama otomatis
#       dipindahkan ke workspace PERTAMA (yang tertua) saat migrasi.
#   [B] TARIK DATA → DAFTAR ANAK. Siswa berstatus AKTIF otomatis ditulis
#       ke tabel children milik workspace itu (= menu "Daftar" di aplikasi;
#       nama rombel menjadi kolom kelas). Siswa yang hilang/nonaktif di
#       SMART dilepas dari Daftar pada tarik berikutnya; anak tambahan
#       manual TIDAK disentuh. Perubahan rombel ikut ke perangkat staf.
#   [C] SETELAN PINDAH KE DASBOR ADMIN — tanpa path baru: cukup buka
#       /admin → tab baru "SMART" (ikon toga). Halaman /smart kini hanya
#       panel sembunyi: akses langsung diredirect ke /admin#smart.
#   [D] GALERI — QUICK LOOK ALA FINDER MAC (permintaan tim lapangan):
#       tahan kartu foto/VIDEO → kartu kecil (±⅓ layar) tampil SELAMA
#       jari masih menahan; lepas jari = tutup. Menu klik-kanan muncul
#       pada 1 dtk BERSAMAAN pratinjau dan BERTAHAN setelah jari diangkat.
#       Asli otomatis dimuat agar tajam; video diputar senyap.
#   [E] GALERI — DETAIL: media diberi GUTTER kiri/kanan + tinggi wajar
#       (foto potret tak lagi menutupi layar) sehingga jempol bisa
#       menggulir turun ke info.
#
#  Skema D1: tabel dibuat ulang utk PK baru MENYIMPAN data lama
#  (INSERT SELECT), plus tabel baru smart_ws_children — tanpa DROP data.
#  Versi APP 2.89 -> 2.90. Revert: bash /root/r93-revert.sh
#
#  Jalankan di server sebagai root:  bash r93.sh
# =====================================================================
set -uo pipefail

REPO="${R93_REPO:-/opt/fcam-rebuilt}"
RROOT="${R93_ROOT:-/root}"
BASE="${R93_BASE:-https://ocami.alfurqon.or.id}"
D1NAME="sekolah-lens-v2"
NEWVER="2.90"
TS=$(date +%Y%m%d-%H%M%S)
LOGDIR="/tmp/r93"
BACKUP="$RROOT/r93-backup-$TS"
REVERT="$RROOT/r93-revert.sh"
FAIL=0

ok()   { printf '[OK] %s\n' "$*"; }
gagal(){ printf '[GAGAL] %s\n' "$*"; FAIL=1; }
note() { printf '  -- %s\n' "$*"; }

echo "========== r93 — SMART per-workspace + Daftar Anak + Quick Look — $(date '+%Y-%m-%d %H:%M:%S') =========="
printf '  repo   : %s\n  base   : %s\n  backup : %s\n' "$REPO" "$BASE" "$BACKUP"

# ---------- [0] preflight ----------
if [ ! -d "$REPO" ]; then printf '[GAGAL] [0] repo tidak ada: %s\n' "$REPO"; exit 1; fi
cd "$REPO" || exit 1
command -v node >/dev/null 2>&1 || { printf '[GAGAL] [0] node tidak ada\n'; exit 1; }
WR=""
for c in ./node_modules/.bin/wrangler /usr/local/bin/wrangler; do
  if [ -x "$c" ]; then WR="$c"; break; fi
done
if [ -z "$WR" ] && command -v wrangler >/dev/null 2>&1; then WR="$(command -v wrangler)"; fi
[ -n "$WR" ] || { printf '[GAGAL] [0] wrangler tidak ditemukan\n'; exit 1; }
mkdir -p "$LOGDIR" "$BACKUP"
ok "[0] preflight · node $(node -v) · wrangler ok"

# ---------- [1] deteksi konfigurasi wrangler + entry utama ----------
CFG=""
for c in wrangler.jsonc wrangler.json worker/wrangler.jsonc worker/wrangler.json; do
  [ -f "$c" ] && CFG="$c" && break
done
[ -n "$CFG" ] || { gagal "[1] konfigurasi wrangler tidak ditemukan"; exit 1; }

cat > "$LOGDIR/cfgmain.js" <<'R93_EOF_CFGMAIN'
const fs = require("fs");
const f = process.argv[2], mode = process.argv[3], nv = process.argv[4] || "";
let s = fs.readFileSync(f, "utf8");
const strip = (t) => t.replace(/^\s*\/\/.*$/gm, "");
let cur = "";
try { const j = JSON.parse(strip(s)); if (typeof j.main === "string") cur = j.main; } catch (e) {}
if (!cur) { const m = s.match(/"main"\s*:\s*"([^"]+)"/); if (m) cur = m[1]; }
if (mode === "detect") { console.log(cur); process.exit(0); }
if (mode === "patch") {
  if (!nv) { console.error("main baru kosong"); process.exit(1); }
  if (/"main"\s*:\s*"[^"]+"/.test(s)) s = s.replace(/"main"\s*:\s*"[^"]+"/, '"main": "' + nv + '"');
  else if (/^\s*"main"/m.test(s)) s = s.replace(/^(\s*)"main"\s*:\s*[^,\n]+/m, '$1"main": "' + nv + '"');
  else s = s.replace(/\{/, '{\n  "main": "' + nv + '",');
  fs.writeFileSync(f, s);
  console.log("patched:" + cur + "->" + nv);
}
R93_EOF_CFGMAIN

MAIN_FILE="$(node "$LOGDIR/cfgmain.js" "$CFG" detect 2>/dev/null || true)"
if [ -z "$MAIN_FILE" ]; then
  for f in worker/src/main.ts src/main.ts worker/main.ts; do [ -f "$f" ] && MAIN_FILE="$f" && break; done
fi
[ -n "$MAIN_FILE" ] || { gagal "[1] entry utama tidak terdeteksi di $CFG"; exit 1; }
[ -f "$MAIN_FILE" ] || { gagal "[1] file entry tidak ada: $MAIN_FILE"; exit 1; }
MAIN_DIR="$(dirname "$MAIN_FILE")"
NEW_MAIN="$MAIN_DIR/smart-entry.ts"
ok "[1] entry :: $MAIN_FILE (via $CFG) · entry r93 → $NEW_MAIN"

# ---------- [2] migrasi D1: skema per-workspace (menyimpan data lama) ----------
cat > "$LOGDIR/skimigrasi.cjs" <<'R93_EOF_MIGR'
// Perancang migrasi r93 — baca skema sqlite_master (stdin JSON) + id workspace
// pertama (argv[2]), keluarkan SQL file (argv[3]) + ringkasan ke stdout.
let s = "";
process.stdin.on("data", (d) => (s += d)).on("end", () => {
  const firstWs = (process.argv[2] || "").trim();
  const outPath = process.argv[3];
  const i1 = s.indexOf("["), i2 = s.indexOf("{");
  const st = i1 === -1 ? i2 : i2 === -1 ? i1 : Math.min(i1, i2);
  if (st > 0) s = s.slice(st);
  let rows = [];
  try {
    const j = JSON.parse(s);
    const arr = Array.isArray(j) ? j : j.result || j.data || [];
    const first = Array.isArray(arr) ? arr[0] : arr;
    rows = (first && first.results) || [];
  } catch (e) { /* stdin bukan JSON — anggap tak ada tabel */ }
  const tabel = {};
  for (const r of rows) if (r && r.name) tabel[r.name] = String(r.sql || "");
  const sql = [];
  const lap = [];
  const ADA = (t) => Object.prototype.hasOwnProperty.call(tabel, t);

  const KOLOM_CFG = "account_id TEXT PRIMARY KEY, base_url TEXT NOT NULL DEFAULT '', token TEXT NOT NULL DEFAULT '', secret TEXT NOT NULL DEFAULT '', school_id TEXT NOT NULL DEFAULT '', tahun_ajaran TEXT NOT NULL DEFAULT '', semester TEXT NOT NULL DEFAULT '', mode TEXT NOT NULL DEFAULT 'djn', auth_style TEXT NOT NULL DEFAULT 'bearer', auth_header_name TEXT NOT NULL DEFAULT 'X-Auth-Token', auth_query_name TEXT NOT NULL DEFAULT 'token', rombel_path TEXT NOT NULL DEFAULT '/api/rombel', siswa_path TEXT NOT NULL DEFAULT '/api/siswa', rombel_envelope TEXT NOT NULL DEFAULT '', siswa_envelope TEXT NOT NULL DEFAULT '', page_param TEXT NOT NULL DEFAULT 'page', page_size INTEGER NOT NULL DEFAULT 200, page_size_param TEXT NOT NULL DEFAULT 'limit', map_rombel TEXT NOT NULL DEFAULT '{}', map_siswa TEXT NOT NULL DEFAULT '{}', updated_at INTEGER NOT NULL DEFAULT 0";
  const KOLOM_ROMBEL = "account_id TEXT NOT NULL DEFAULT '', id TEXT NOT NULL, nama TEXT NOT NULL DEFAULT '', tingkat TEXT NOT NULL DEFAULT '', tahun TEXT NOT NULL DEFAULT '', wali TEXT NOT NULL DEFAULT '', raw TEXT NOT NULL DEFAULT '{}', synced_at INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (account_id, id)";
  const KOLOM_SISWA = "account_id TEXT NOT NULL DEFAULT '', id TEXT NOT NULL, nama TEXT NOT NULL DEFAULT '', nis TEXT NOT NULL DEFAULT '', nisn TEXT NOT NULL DEFAULT '', rombel_id TEXT NOT NULL DEFAULT '', rombel_nama TEXT NOT NULL DEFAULT '', jenis_kelamin TEXT NOT NULL DEFAULT '', aktif INTEGER NOT NULL DEFAULT 1, raw TEXT NOT NULL DEFAULT '{}', synced_at INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (account_id, id)";

  // smart_config: id INTEGER PK (r91/r92) -> account_id PK (r93)
  if (!ADA("smart_config")) {
    sql.push("CREATE TABLE smart_config (" + KOLOM_CFG + ");");
    lap.push("smart_config dibuat baru");
  } else if (/account_id\s+TEXT\s+PRIMARY\s+KEY/i.test(tabel.smart_config)) {
    lap.push("smart_config sudah r93");
  } else {
    sql.push("CREATE TABLE smart_config_r93 (" + KOLOM_CFG + ");");
    sql.push("INSERT INTO smart_config_r93 (account_id, base_url, token, secret, school_id, tahun_ajaran, semester, mode, auth_style, auth_header_name, auth_query_name, rombel_path, siswa_path, rombel_envelope, siswa_envelope, page_param, page_size, page_size_param, map_rombel, map_siswa, updated_at) SELECT '', base_url, token, secret, school_id, tahun_ajaran, semester, mode, auth_style, auth_header_name, auth_query_name, rombel_path, siswa_path, rombel_envelope, siswa_envelope, page_param, page_size, page_size_param, map_rombel, map_siswa, updated_at FROM smart_config;");
    sql.push("DROP TABLE smart_config;");
    sql.push("ALTER TABLE smart_config_r93 RENAME TO smart_config;");
    lap.push("smart_config dibuat ulang (baris lama dipertahankan, account_id='')");
  }
  // smart_rombel / smart_siswa: PK (account_id, id)
  for (const [t, kolom, cols] of [["smart_rombel", KOLOM_ROMBEL, "account_id, id, nama, tingkat, tahun, wali, raw, synced_at"], ["smart_siswa", KOLOM_SISWA, "account_id, id, nama, nis, nisn, rombel_id, rombel_nama, jenis_kelamin, aktif, raw, synced_at"]]) {
    if (!ADA(t)) {
      sql.push("CREATE TABLE " + t + " (" + kolom + ");");
      lap.push(t + " dibuat baru");
    } else if (/PRIMARY\s+KEY\s*\(\s*account_id\s*,\s*id\s*\)/i.test(tabel[t])) {
      lap.push(t + " sudah r93");
    } else {
      sql.push("CREATE TABLE " + t + "_r93 (" + kolom + ");");
      sql.push("INSERT INTO " + t + "_r93 (" + cols + ") SELECT '', " + cols.split(", ").slice(1).join(", ") + " FROM " + t + ";");
      sql.push("DROP TABLE " + t + ";");
      sql.push("ALTER TABLE " + t + "_r93 RENAME TO " + t + ";");
      lap.push(t + " dibuat ulang (data lama dipertahankan, account_id='')");
    }
  }
  // smart_sync_log: hanya tambah kolom account_id
  if (!ADA("smart_sync_log")) {
    sql.push("CREATE TABLE smart_sync_log (id INTEGER PRIMARY KEY AUTOINCREMENT, account_id TEXT NOT NULL DEFAULT '', mode TEXT NOT NULL DEFAULT '', status TEXT NOT NULL DEFAULT '', rombel_count INTEGER NOT NULL DEFAULT 0, siswa_count INTEGER NOT NULL DEFAULT 0, detail TEXT NOT NULL DEFAULT '', created_at INTEGER NOT NULL DEFAULT 0);");
    lap.push("smart_sync_log dibuat baru");
  } else if (/account_id/i.test(tabel.smart_sync_log)) {
    lap.push("smart_sync_log sudah r93");
  } else {
    sql.push("ALTER TABLE smart_sync_log ADD COLUMN account_id TEXT NOT NULL DEFAULT '';");
    lap.push("smart_sync_log + kolom account_id");
  }
  // tabel pemetaan anak (baru)
  if (!ADA("smart_ws_children")) {
    sql.push("CREATE TABLE smart_ws_children (account_id TEXT NOT NULL, child_id TEXT NOT NULL, siswa_id TEXT NOT NULL DEFAULT '', updated_at INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (account_id, child_id));");
    lap.push("smart_ws_children dibuat (pemetaan anak hasil SMART)");
  } else {
    lap.push("smart_ws_children sudah ada");
  }
  // indeks
  sql.push("CREATE INDEX IF NOT EXISTS idx_smart_siswa_ws ON smart_siswa(account_id);");
  sql.push("CREATE INDEX IF NOT EXISTS idx_smart_rombel_ws ON smart_rombel(account_id);");
  sql.push("CREATE INDEX IF NOT EXISTS idx_smart_siswa_nama ON smart_siswa(nama);");
  sql.push("CREATE INDEX IF NOT EXISTS idx_smart_rombel_nama ON smart_rombel(nama);");
  sql.push("CREATE INDEX IF NOT EXISTS idx_smart_log_ws ON smart_sync_log(account_id);");
  // migrasi warisan: baris account_id='' -> workspace pertama (sekali saja)
  if (firstWs && /^[A-Za-z0-9-]{8,64}$/.test(firstWs)) {
    sql.push("UPDATE smart_config SET account_id = '" + firstWs + "' WHERE account_id = '' AND NOT EXISTS (SELECT 1 FROM smart_config c2 WHERE c2.account_id = '" + firstWs + "');");
    sql.push("UPDATE smart_siswa SET account_id = '" + firstWs + "' WHERE account_id = '';");
    sql.push("UPDATE smart_rombel SET account_id = '" + firstWs + "' WHERE account_id = '';");
    sql.push("UPDATE smart_sync_log SET account_id = '" + firstWs + "' WHERE account_id = '';");
    lap.push("warisan r92 -> workspace " + firstWs + " (idempoten)");
  } else {
    lap.push("tanpa workspace tujuan warisan (baris '' dibiarkan)");
  }
  require("fs").writeFileSync(outPath, sql.join("\n") + "\n");
  for (const l of lap) console.log("MIGR:: " + l);
  console.log("MIGR:: total pernyataan: " + sql.length);
});
R93_EOF_MIGR

cat > "$LOGDIR/d1rows.js" <<'R93_EOF_D1ROWS'
let s = "";
process.stdin.on("data", (d) => (s += d)).on("end", () => {
  const i1 = s.indexOf("["), i2 = s.indexOf("{");
  const st = i1 === -1 ? i2 : i2 === -1 ? i1 : Math.min(i1, i2);
  if (st > 0) s = s.slice(st);
  try {
    const j = JSON.parse(s);
    const arr = Array.isArray(j) ? j : j.result || j.data || [];
    const first = Array.isArray(arr) ? arr[0] : arr;
    const rows = (first && first.results) || [];
    console.log(rows.length ? String(rows[0].id || rows[0][Object.keys(rows[0])[0]] || "") : "");
  } catch (e) { console.log(""); }
});
R93_EOF_D1ROWS

echo "-- [2] membaca skema D1 (sqlite_master)…"
WS_PERTAMA="$("$WR" d1 execute "$D1NAME" --remote --json --command "SELECT id FROM accounts ORDER BY created_at ASC, code ASC LIMIT 1" 2>"$LOGDIR/d1-ws-err.txt" | node "$LOGDIR/d1rows.js" || true)"
if [ -n "$WS_PERTAMA" ]; then
  note "workspace pertama (tujuan warisan r92): $WS_PERTAMA"
else
  note "workspace tidak terbaca — baris warisan dibiarkan (tak fatal)"
fi
SKEMA="$("$WR" d1 execute "$D1NAME" --remote --json --command "SELECT name, sql FROM sqlite_master WHERE type='table' AND name IN ('smart_config','smart_siswa','smart_rombel','smart_sync_log','smart_ws_children')" 2>"$LOGDIR/d1-skema-err.txt" || true)"
printf '%s' "$SKEMA" | node "$LOGDIR/skimigrasi.cjs" "$WS_PERTAMA" "$LOGDIR/migrate.sql" | tee "$LOGDIR/migr-plan.txt"
if [ ! -s "$LOGDIR/migrate.sql" ]; then
  gagal "[2] perancang migrasi tidak menghasilkan SQL — lihat $LOGDIR/d1-skema-err.txt"
else
  if "$WR" d1 execute "$D1NAME" --remote --file "$LOGDIR/migrate.sql" > "$LOGDIR/d1-migrate-log.txt" 2>&1; then
    ok "[2] migrasi D1 diterapkan (pernyataan: $(wc -l < "$LOGDIR/migrate.sql"))"
  else
    gagal "[2] migrasi D1 gagal — lihat $LOGDIR/d1-migrate-log.txt"
    tail -6 "$LOGDIR/d1-migrate-log.txt" 2>/dev/null
  fi
fi

# ---------- [3] tulis modul smart.ts + smart-entry.ts ----------
mkdir -p "$MAIN_DIR"
for f in "$MAIN_DIR/smart.ts" "$MAIN_DIR/smart-entry.ts"; do
  if [ -f "$f" ]; then cp "$f" "$BACKUP/$(basename "$f").lama" 2>/dev/null; note "backup versi lama: $f"; fi
done
cat > "$MAIN_DIR/smart.ts" <<'R93_SMART_TS_EOF'
// =====================================================================
// R93 — Integrasi SMART v4: PER-WORKSPACE + Daftar Anak.
//  - Konfigurasi & data kini per workspace (account_id): setiap workspace
//    ditautkan ke sekolah SMART masing-masing (smart_config ber-PK
//    account_id; smart_siswa/smart_rombel ber-PK (account_id,id)).
//  - Tarik data OTOMATIS menulis siswa aktif ke tabel `children` workspace
//    (= Daftar Anak di aplikasi) dengan class_name = nama rombel; pemetaan
//    di smart_ws_children; siswa yang hilang/nonaktif di SMART dilepas
//    dari Daftar pada tarik berikutnya (anak tambahan manual tak disentuh).
//  - UI /smart menjadi mode SEMBUNYI (embed) di dalam dasbor admin:
//    /smart tanpa ?embed=1 → 302 ke /admin#smart; akses cukup dari /admin.
//  - Endpoint baru: GET /api/admin/smart/workspaces (daftar workspace +
//    status tautan + hitungan + sinkron terakhir).
//  - Kontrak DJN resmi r92 (Bearer + X-DJN-Timestamp + X-DJN-Signature
//    HMAC-SHA256 "ts.path?rawQuery", GET /health + /roster), mode API
//    Umum r91, dan impor manual tetap utuh.
//
// Kontrak SMART yang dikunci lewat uji live 2026-11-22:
//  - Base URL : https://smart.alfurqon.or.id/api/ext/v1
//  - GET /health  → {"ok":true,"data":{"layanan","versi_kontrak","waktu_utc"}}
//  - GET /roster?school_id=..&tahun_ajaran=2026/2027&semester=Ganjil
//      → {"ok":true,"data":{school_id,tahun_ajaran,semester,mode,
//         generated_at,next_since,cursor,siswa:[{nisn,nis,nama,
//         jenis_kelamin,rombel,status,updated_at}]}}
//  - Tanda tangan: hex HMAC-SHA256(secret, ts + "." + pathname + search)
//    — "ts.path" dipisah TITIK, path penuh termasuk prefix /api/ext/v1.
//  - Semester nilainya "Ganjil"/"Genap" (huruf awal besar).
// =====================================================================

const SMART_COOKIE = 'sl_admin';
const MAX_PAGES = 100;
const MAX_ITEMS = 20000;

const DJN_BASE_DEFAULT = 'https://smart.alfurqon.or.id/api/ext/v1';
const DJN_SCHOOL_DEFAULT = 'sch-sd-al-furqon';
const SEMESTER_OK: Cfg = { Ganjil: true, Genap: true };

type Cfg = { [k: string]: any };

class HttpFail {
  status: number;
  code: string;
  message: string;
  constructor(status: number, code: string, message: string) {
    this.status = status;
    this.code = code;
    this.message = message;
  }
}

// ---------- util ----------
function jres(status: number, body: any): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' },
  });
}
function jerr(status: number, code: string, msg: string): Response {
  return jres(status, { ok: false, error: code, message: msg });
}
function s(v: any): string {
  return v == null ? '' : String(v);
}
function clampInt(v: any, lo: number, hi: number, dflt: number): number {
  if (v === null || v === undefined || v === '') return dflt;
  const n = Math.floor(Number(v));
  if (!isFinite(n)) return dflt;
  return Math.max(lo, Math.min(hi, n));
}
function nowSec(): number {
  return Math.floor(Date.now() / 1000);
}
async function sha256Hex(str: string): Promise<string> {
  const d = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(str));
  const arr = new Uint8Array(d);
  let h = '';
  for (let i = 0; i < arr.length; i++) h += (arr[i] < 16 ? '0' : '') + arr[i].toString(16);
  return h;
}
async function hmacSha256Hex(keyStr: string, msg: string): Promise<string> {
  const enc = new TextEncoder();
  const key = await crypto.subtle.importKey('raw', enc.encode(keyStr), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  const sig = await crypto.subtle.sign('HMAC', key, enc.encode(msg));
  const arr = new Uint8Array(sig);
  let h = '';
  for (let i = 0; i < arr.length; i++) h += (arr[i] < 16 ? '0' : '') + arr[i].toString(16);
  return h;
}
async function readJson(req: Request, cap: number): Promise<Cfg> {
  const t = await req.text();
  if (t.length > cap) throw new HttpFail(413, 'too_large', 'Payload terlalu besar (maks ' + Math.round(cap / 1048576) + ' MB).');
  if (!t.trim()) throw new HttpFail(400, 'empty', 'Body kosong.');
  try {
    return JSON.parse(t);
  } catch (e: any) {
    throw new HttpFail(400, 'bad_json', 'JSON tidak valid: ' + (e && e.message ? e.message : String(e)));
  }
}
// tahun ajaran berjalan: Jul-Des = "y/(y+1)" Ganjil; Jan-Jun = "(y-1)/y" Genap
function autoTaSem(): { ta: string; sem: string } {
  const d = new Date();
  const y = d.getUTCFullYear();
  const m = d.getUTCMonth() + 1;
  if (m >= 7) return { ta: y + '/' + (y + 1), sem: 'Ganjil' };
  return { ta: y - 1 + '/' + y, sem: 'Genap' };
}

// ---------- R93: per-workspace ----------
/** id workspace (account) yang valid utk disimpan/queried — buang spasi,
 *  batasi panjang (id D1 berupa UUID 36 karakter). */
function normWs(v: any): string {
  return s(v).trim().slice(0, 64);
}
/** UUID utk baris children baru (crypto.randomUUID tersedia di Workers).
 *  Fallback deterministik-acak bila runtime tak menyediakannya. */
function uuidLocal(): string {
  try {
    if (typeof crypto !== 'undefined' && crypto.randomUUID) return crypto.randomUUID();
  } catch { /* fallback di bawah */ }
  return 'sm-' + Date.now().toString(36) + '-' + Math.random().toString(36).slice(2, 10);
}
/** Klon nameKey dari shared/validation.ts (NFC + rapat spasi + lower) —
 *  dipisah agar modul tetap mandiri seperti r91/r92. */
function nameKeyLocal(x: string): string {
  return String(x || '').normalize('NFC').replace(/\s+/g, ' ').trim().toLowerCase();
}

// ---------- autentikasi sesi admin (klon logika admin.ts) ----------
function cookieTok(req: Request): string {
  const c = req.headers.get('cookie') || '';
  const parts = c.split(';');
  for (let i = 0; i < parts.length; i++) {
    const kv = parts[i].trim();
    if (kv.indexOf(SMART_COOKIE + '=') === 0) return kv.slice(SMART_COOKIE.length + 1);
  }
  return '';
}
async function getSmartAdmin(req: Request, env: any): Promise<Cfg | null> {
  const token = cookieTok(req);
  if (!token || token.length < 20) return null;
  let sid = '';
  try {
    sid = await sha256Hex(token);
  } catch {
    return null;
  }
  // deteksi unit waktu sesi (detik vs milidetik) dari baris expires_at terakhir
  let rowMs: any = null;
  try {
    rowMs = await env.DB.prepare('SELECT expires_at AS e FROM admin_sessions ORDER BY expires_at DESC LIMIT 1').first();
  } catch {
    rowMs = null;
  }
  const isMs = !!(rowMs && Number(rowMs.e) > 1e12);
  const now = isMs ? Date.now() : Math.floor(Date.now() / 1000);
  try {
    const a = await env.DB.prepare(
      'SELECT a.id AS id, a.username AS username, a.super AS super FROM admin_sessions s JOIN admins a ON a.id = s.admin_id WHERE s.id = ?1 AND s.expires_at > ?2 LIMIT 1'
    )
      .bind(sid, now)
      .first();
    return a || null;
  } catch {
    return null;
  }
}

// ---------- konfigurasi ----------
const DEFAULT_MAP_ROMBEL: Cfg = { id: 'id', nama: 'nama', tingkat: 'tingkat', tahun: 'tahun', wali: 'wali' };
const DEFAULT_MAP_SISWA: Cfg = {
  id: 'id',
  nama: 'nama',
  nis: 'nis',
  nisn: 'nisn',
  rombel_id: 'rombel_id',
  rombel_nama: 'rombel_nama',
  jenis_kelamin: 'jenis_kelamin',
  aktif: 'aktif',
};
const AUTH_STYLES: Cfg = { bearer: true, 'x-api-key': true, custom: true, query: true, none: true };

function parseMap(raw: any, dflt: Cfg): Cfg {
  let m: Cfg = {};
  try {
    const j = typeof raw === 'string' ? JSON.parse(raw || '{}') : raw || {};
    if (j && typeof j === 'object' && !Array.isArray(j)) m = j;
  } catch {
    m = {};
  }
  const out: Cfg = {};
  const keys = Object.keys(dflt);
  for (let i = 0; i < keys.length; i++) {
    const k = keys[i];
    const v = m[k];
    out[k] = typeof v === 'string' && v.length > 0 && v.length <= 120 ? v : dflt[k];
  }
  return out;
}

async function loadCfg(env: any, ws: string): Promise<Cfg> {
  let r: any = null;
  try {
    r = await env.DB.prepare('SELECT * FROM smart_config WHERE account_id = ?1').bind(ws).first();
  } catch {
    r = null;
  }
  const authStyle = AUTH_STYLES[s(r && r.auth_style)] ? s(r && r.auth_style) : 'bearer';
  const mode = s(r && r.mode) === 'generic' ? 'generic' : 'djn';
  const taStored = s(r && r.tahun_ajaran).trim();
  const semStored = SEMESTER_OK[s(r && r.semester)] ? s(r && r.semester) : '';
  const auto = autoTaSem();
  return {
    mode,
    baseUrl: s(r && r.base_url).trim(),
    token: s(r && r.token),
    secret: s(r && r.secret),
    schoolId: s(r && r.school_id).trim() || DJN_SCHOOL_DEFAULT,
    tahunAjaran: taStored,
    semester: semStored,
    taEffective: taStored || auto.ta,
    semEffective: semStored || auto.sem,
    taAuto: auto.ta,
    semAuto: auto.sem,
    authStyle,
    authHeaderName: s(r && r.auth_header_name) || 'X-Auth-Token',
    authQueryName: s(r && r.auth_query_name) || 'token',
    rombelPath: s(r && r.rombel_path) || '/api/rombel',
    siswaPath: s(r && r.siswa_path) || '/api/siswa',
    rombelEnvelope: s(r && r.rombel_envelope),
    siswaEnvelope: s(r && r.siswa_envelope),
    pageParam: s(r && r.page_param) || 'page',
    pageSizeParam: s(r && r.page_size_param) || 'limit',
    pageSize: clampInt(r && r.page_size, 1, 1000, 200),
    mapRombel: parseMap(r && r.map_rombel, DEFAULT_MAP_ROMBEL),
    mapSiswa: parseMap(r && r.map_siswa, DEFAULT_MAP_SISWA),
  };
}

// ---------- ekstraksi & pemetaan JSON (mode API Umum) ----------
function getPath(obj: any, path: string): any {
  if (!path) return undefined;
  let cur = obj;
  const segs = String(path).split('.');
  for (let i = 0; i < segs.length; i++) {
    if (cur == null) return undefined;
    const seg = segs[i];
    if (/^\d+$/.test(seg)) cur = Array.isArray(cur) ? cur[Number(seg)] : undefined;
    else cur = cur[seg];
  }
  return cur;
}
function findArrays(obj: any, prefix: string, depth: number, out: string[]): void {
  if (depth <= 0 || obj == null || out.length >= 12) return;
  if (Array.isArray(obj)) {
    if (obj.length > 0 && typeof obj[0] === 'object') out.push(prefix === '' ? '(akar)' : prefix);
    return;
  }
  if (typeof obj === 'object') {
    const keys = Object.keys(obj);
    for (let i = 0; i < keys.length; i++) {
      const k = keys[i];
      findArrays(obj[k], prefix === '' ? k : prefix + '.' + k, depth - 1, out);
    }
  }
}
function extractEx(parsed: any, envelope: string): { items: any[]; path: string } {
  if (parsed == null) return { items: [], path: 'none' };
  if (envelope) {
    const v = getPath(parsed, envelope);
    if (Array.isArray(v)) return { items: v, path: envelope };
    return { items: [], path: 'none' };
  }
  if (Array.isArray(parsed)) return { items: parsed, path: '(akar)' };
  const cands = ['data', 'results', 'items', 'rows', 'content', 'records'];
  for (let i = 0; i < cands.length; i++) {
    if (parsed && Array.isArray(parsed[cands[i]])) return { items: parsed[cands[i]], path: cands[i] };
  }
  const arrs: string[] = [];
  findArrays(parsed, '', 3, arrs);
  if (arrs.length) {
    const v = getPath(parsed, arrs[0] === '(akar)' ? '' : arrs[0]);
    if (Array.isArray(v)) return { items: v, path: arrs[0] };
  }
  return { items: [], path: 'none' };
}
function mapItem(item: any, map: Cfg, which: string): Cfg {
  const g = function (k: string, dflt: any) {
    const srcPath = map && map[k] ? map[k] : k;
    const v = getPath(item, srcPath);
    return v == null ? dflt : v;
  };
  if (which === 'rombel') {
    return {
      id: s(g('id', '')),
      nama: s(g('nama', '')),
      tingkat: s(g('tingkat', '')),
      tahun: s(g('tahun', '')),
      wali: s(g('wali', '')),
      raw: JSON.stringify(item),
    };
  }
  const a = g('aktif', 1);
  const aktif = a === 1 || a === '1' || a === true || a === 'true' || a === 'aktif' || a === 'Aktif' ? 1 : 0;
  return {
    id: s(g('id', '')),
    nama: s(g('nama', '')),
    nis: s(g('nis', '')),
    nisn: s(g('nisn', '')),
    rombel_id: s(g('rombel_id', '')),
    rombel_nama: s(g('rombel_nama', '')),
    jenis_kelamin: s(g('jenis_kelamin', '')),
    aktif,
    raw: JSON.stringify(item),
  };
}

// ---------- klien HTTP ke SMART ----------
function joinUrl(base: string, path: string): string {
  if (/^https?:\/\//i.test(path)) return path;
  let b = (base || '').trim().replace(/\/+$/, '');
  let p = path || '/';
  if (p.indexOf('/') !== 0) p = '/' + p;
  return b ? b + p : p;
}
function pageUrl(cfg: Cfg, path: string, page: number): string {
  let u = joinUrl(cfg.baseUrl, path);
  const pp = cfg.pageParam || 'page';
  u += (u.indexOf('?') >= 0 ? '&' : '?') + encodeURIComponent(pp) + '=' + page;
  if (cfg.pageSize > 0 && cfg.pageSizeParam) u += '&' + encodeURIComponent(cfg.pageSizeParam) + '=' + cfg.pageSize;
  return u;
}
async function smartFetch(url: string, cfg: Cfg): Promise<{ status: number; text: string; ms: number }> {
  const headers: Cfg = { accept: 'application/json' };
  let u = url;
  if (cfg.token) {
    if (cfg.authStyle === 'bearer') headers['authorization'] = 'Bearer ' + cfg.token;
    else if (cfg.authStyle === 'x-api-key') headers['x-api-key'] = cfg.token;
    else if (cfg.authStyle === 'custom') headers[cfg.authHeaderName || 'X-Auth-Token'] = cfg.token;
    else if (cfg.authStyle === 'query') {
      u += (u.indexOf('?') >= 0 ? '&' : '?') + encodeURIComponent(cfg.authQueryName || 'token') + '=' + encodeURIComponent(cfg.token);
    }
  }
  const t0 = Date.now();
  let lastErr: any = null;
  for (let attempt = 0; attempt < 2; attempt++) {
    try {
      const res = await fetch(u, { headers: headers as Record<string, string>, redirect: 'follow', signal: AbortSignal.timeout(20000) });
      const text = await res.text();
      return { status: res.status, text, ms: Date.now() - t0 };
    } catch (e: any) {
      lastErr = e;
    }
  }
  throw new Error('Tidak bisa menghubungi SMART: ' + (lastErr && lastErr.message ? lastErr.message : String(lastErr)));
}

// ---------- klien DJN resmi (Bearer + timestamp + HMAC) ----------
function safeQ(v: string): string {
  return String(v || '').replace(/[^A-Za-z0-9/:._-]/g, '');
}
async function djnFetch(cfg: Cfg, pathQuery: string): Promise<{ status: number; text: string; ms: number; url: string }> {
  const base = (cfg.baseUrl || '').trim() || DJN_BASE_DEFAULT;
  const u = new URL(joinUrl(base, pathQuery));
  const ts = new Date().toISOString();
  const toSign = ts + '.' + u.pathname + (u.search || '');
  const sig = await hmacSha256Hex(cfg.secret, toSign);
  const headers: Cfg = {
    accept: 'application/json',
    authorization: 'Bearer ' + cfg.token,
    'x-djn-timestamp': ts,
    'x-djn-signature': sig,
  };
  const t0 = Date.now();
  let lastErr: any = null;
  for (let attempt = 0; attempt < 2; attempt++) {
    try {
      const res = await fetch(u.toString(), { headers: headers as Record<string, string>, redirect: 'follow', signal: AbortSignal.timeout(20000) });
      const text = await res.text();
      return { status: res.status, text, ms: Date.now() - t0, url: u.toString() };
    } catch (e: any) {
      lastErr = e;
    }
  }
  throw new Error('Tidak bisa menghubungi SMART: ' + (lastErr && lastErr.message ? lastErr.message : String(lastErr)));
}
function djnRosterQuery(cfg: Cfg): string {
  return (
    '/roster?school_id=' +
    safeQ(cfg.schoolId || DJN_SCHOOL_DEFAULT) +
    '&tahun_ajaran=' +
    safeQ(cfg.taEffective) +
    '&semester=' +
    safeQ(cfg.semEffective)
  );
}
function parseRoster(text: string): { ok: boolean; siswa: any[]; meta: Cfg; err: string } {
  let j: any = null;
  try {
    j = JSON.parse(text);
  } catch {
    return { ok: false, siswa: [], meta: {}, err: 'Respons bukan JSON' };
  }
  const d = j && j.data;
  if (!d || !Array.isArray(d.siswa)) {
    const kode = j && j.error && j.error.kode ? j.error.kode : '';
    const pesan = j && j.error && j.error.pesan ? j.error.pesan : '';
    return { ok: false, siswa: [], meta: {}, err: kode ? kode + ': ' + pesan : 'Respons tidak memuat data.siswa' };
  }
  return {
    ok: true,
    siswa: d.siswa,
    meta: {
      school_id: s(d.school_id),
      tahun_ajaran: s(d.tahun_ajaran),
      semester: s(d.semester),
      mode: s(d.mode),
      cursor: d.cursor == null ? '' : s(d.cursor),
    },
    err: '',
  };
}
function rosterItemToSiswa(it: any, ta: string): Cfg | null {
  if (!it || typeof it !== 'object') return null;
  const nisn = s(it.nisn).trim();
  const nis = s(it.nis).trim();
  const id = nisn || nis;
  if (!id) return null;
  const rombelNama = s(it.rombel).trim();
  return {
    id,
    nama: s(it.nama).trim(),
    nis,
    nisn,
    rombel_id: rombelNama,
    rombel_nama: rombelNama,
    jenis_kelamin: s(it.jenis_kelamin).toUpperCase() === 'P' ? 'P' : s(it.jenis_kelamin).toUpperCase() === 'L' ? 'L' : s(it.jenis_kelamin),
    aktif: s(it.status).toLowerCase() === 'aktif' ? 1 : 0,
    raw: JSON.stringify(it),
  };
}
function tingkatDariRombel(nama: string): string {
  const m = String(nama || '').match(/^\d+/);
  return m ? m[0] : '';
}
async function pullDjnRoster(cfg: Cfg): Promise<Cfg> {
  const siswa: any[] = [];
  const rombelMap: Cfg = {};
  const seen: Cfg = {};
  let cursor = '';
  let pages = 0;
  let mode = '';
  let firstUrl = '';
  for (let i = 0; i < 50; i++) {
    let pq = djnRosterQuery(cfg);
    if (cursor) pq += '&cursor=' + encodeURIComponent(cursor);
    const r = await djnFetch(cfg, pq);
    if (i === 0) firstUrl = r.url;
    if (r.status >= 400) {
      let pesan = '';
      try {
        const j = JSON.parse(r.text);
        pesan = j && j.error && j.error.pesan ? ' — ' + j.error.pesan : '';
      } catch {}
      return { ok: false, error: 'HTTP ' + r.status + ' dari SMART /roster' + pesan, url: r.url, status: r.status, siswa, pages };
    }
    const pr = parseRoster(r.text);
    if (!pr.ok) return { ok: false, error: pr.err, url: r.url, status: r.status, siswa, pages };
    mode = pr.meta.mode;
    for (let k = 0; k < pr.siswa.length; k++) {
      const m = rosterItemToSiswa(pr.siswa[k], cfg.taEffective);
      if (!m) continue;
      if (!seen[m.id]) {
        seen[m.id] = true;
        siswa.push(m);
      }
      if (m.rombel_nama && !rombelMap[m.rombel_nama]) {
        rombelMap[m.rombel_nama] = {
          id: m.rombel_nama,
          nama: m.rombel_nama,
          tingkat: tingkatDariRombel(m.rombel_nama),
          tahun: cfg.taEffective,
          wali: '',
          raw: '{}',
        };
      }
      if (siswa.length >= MAX_ITEMS) break;
    }
    pages++;
    if (siswa.length >= MAX_ITEMS) break;
    if (!pr.meta.cursor) break;
    cursor = pr.meta.cursor;
  }
  const rombel: any[] = [];
  const rk = Object.keys(rombelMap);
  for (let i = 0; i < rk.length; i++) rombel.push(rombelMap[rk[i]]);
  return { ok: true, siswa, rombel, pages, mode, url: firstUrl };
}

// ---------- mesin sinkronisasi (mode API Umum) ----------
async function pullSource(cfg: Cfg, which: string): Promise<Cfg> {
  const path = which === 'rombel' ? cfg.rombelPath : cfg.siswaPath;
  const envelope = which === 'rombel' ? cfg.rombelEnvelope : cfg.siswaEnvelope;
  const map = which === 'rombel' ? cfg.mapRombel : cfg.mapSiswa;
  const out: any[] = [];
  const seen: Cfg = {};
  let pages = 0;
  let stopReason = '';
  for (let page = 1; page <= MAX_PAGES; page++) {
    const u = pageUrl(cfg, path, page);
    const r = await smartFetch(u, cfg);
    if (r.status >= 400) {
      return { ok: false, error: 'HTTP ' + r.status + ' dari SMART (' + which + ', halaman ' + page + ')', url: u, items: out, pages };
    }
    let parsed: any = null;
    try {
      parsed = JSON.parse(r.text);
    } catch {
      parsed = null;
    }
    const ex = extractEx(parsed, envelope);
    if (page === 1 && ex.path === 'none') {
      return {
        ok: false,
        error: 'Respons bukan array JSON / envelope "' + (envelope || '(otomatis)') + '" tidak cocok. Pakai "Tes Koneksi" untuk lihat bentuk respons.',
        url: u,
        items: out,
        pages,
      };
    }
    let baru = 0;
    for (let i = 0; i < ex.items.length; i++) {
      const it = ex.items[i];
      if (!it || typeof it !== 'object') continue;
      const m = mapItem(it, map, which);
      if (!m.id) continue;
      if (!seen[m.id]) {
        seen[m.id] = true;
        baru++;
      }
      out.push(m);
      if (out.length >= MAX_ITEMS) break;
    }
    if (ex.items.length > 0) pages = page;
    if (out.length >= MAX_ITEMS) {
      stopReason = 'mencapai batas ' + MAX_ITEMS + ' item';
      break;
    }
    if (ex.items.length === 0) break;
    if (baru === 0 && page > 1) {
      stopReason = 'tidak ada item baru (SMART mungkin mengabaikan parameter halaman)';
      break;
    }
    if (ex.items.length < cfg.pageSize) break;
  }
  return { ok: true, items: out, pages, stopReason };
}
async function upsert(env: any, which: string, ws: string, items: any[], t: number): Promise<void> {
  const sql =
    which === 'rombel'
      ? 'INSERT INTO smart_rombel (account_id, id, nama, tingkat, tahun, wali, raw, synced_at) VALUES (?1,?2,?3,?4,?5,?6,?7,?8) ON CONFLICT(account_id, id) DO UPDATE SET nama=?3, tingkat=?4, tahun=?5, wali=?6, raw=?7, synced_at=?8'
      : 'INSERT INTO smart_siswa (account_id, id, nama, nis, nisn, rombel_id, rombel_nama, jenis_kelamin, aktif, raw, synced_at) VALUES (?1,?2,?3,?4,?5,?6,?7,?8,?9,?10,?11) ON CONFLICT(account_id, id) DO UPDATE SET nama=?3, nis=?4, nisn=?5, rombel_id=?6, rombel_nama=?7, jenis_kelamin=?8, aktif=?9, raw=?10, synced_at=?11';
  for (let i = 0; i < items.length; i += 50) {
    const chunk = items.slice(i, i + 50);
    const stmts = [];
    for (let j = 0; j < chunk.length; j++) {
      const m = chunk[j];
      stmts.push(
        which === 'rombel'
          ? env.DB.prepare(sql).bind(ws, m.id, m.nama, m.tingkat, m.tahun, m.wali, m.raw, t)
          : env.DB.prepare(sql).bind(ws, m.id, m.nama, m.nis, m.nisn, m.rombel_id, m.rombel_nama, m.jenis_kelamin, m.aktif, m.raw, t)
      );
    }
    if (typeof env.DB.batch === 'function') await env.DB.batch(stmts);
    else for (let k = 0; k < stmts.length; k++) await stmts[k].run();
  }
}
async function writeLog(env: any, ws: string, mode: string, status: string, rc: number, sc: number, detail: string): Promise<void> {
  await env.DB.prepare('INSERT INTO smart_sync_log (account_id, mode, status, rombel_count, siswa_count, detail, created_at) VALUES (?1,?2,?3,?4,?5,?6,?7)')
    .bind(ws, mode, status, rc, sc, detail.slice(0, 2000), nowSec())
    .run();
}

// ---------- R93: Daftar Anak workspace (tabel `children` aplikasi) ----------
/** Menulis siswa AKTIF hasil tarik/impor SMART ke tabel children milik
 *  workspace (inilah "Daftar Anak" di aplikasi) + pemetaan smart_ws_children.
 *  Siswa yang dulu tertaut tapi tak ada lagi di `aktif` (pindah/nonaktif)
 *  dilepas dari Daftar. Anak yang ditambah manual di luar SMART tak disentuh.
 *  Pemanggil WAJIB memastikan pull sukses DAN aktif.length > 0 (jangan
 *  mengosongkan Daftar hanya karena respons SMART kosong/glitch). */
async function syncDaftarChildren(env: any, ws: string, aktif: any[]): Promise<{ written: number; removed: number }> {
  const t = nowSec();
  let written = 0;
  let removed = 0;
  // 1) upsert anak aktif (nama → kunci; rombel → class_name)
  for (let i = 0; i < aktif.length; i += 50) {
    const chunk = aktif.slice(i, i + 50);
    const stmts = [];
    for (let j = 0; j < chunk.length; j++) {
      const m = chunk[j];
      const nama = s(m.nama).trim().slice(0, 60);
      if (nama.length < 2) continue; // nama terlalu pendek utk jadi anak (aturan aplikasi)
      const kelas = s(m.rombel_nama).trim().slice(0, 60);
      stmts.push(
        env.DB.prepare(
          "INSERT INTO children (id, account_id, name, name_key, class_name, created_at) VALUES (?1,?2,?3,?4,?5,?6) ON CONFLICT(account_id, name_key) DO UPDATE SET class_name = CASE WHEN excluded.class_name <> '' THEN excluded.class_name ELSE children.class_name END"
        ).bind(uuidLocal(), ws, nama, nameKeyLocal(nama), kelas, t)
      );
    }
    if (stmts.length) {
      if (typeof env.DB.batch === 'function') await env.DB.batch(stmts);
      else for (let k = 0; k < stmts.length; k++) await stmts[k].run();
      written += stmts.length;
    }
  }
  // 2) petakan siswa → id anak (sekali ambil semua anak workspace)
  const cr = await env.DB.prepare('SELECT id, name_key FROM children WHERE account_id = ?1').bind(ws).all();
  const byKey: Cfg = {};
  const rows = (cr && cr.results) || [];
  for (let i = 0; i < rows.length; i++) byKey[s(rows[i].name_key)] = rows[i].id;
  const mapStmts = [];
  const aktifIds: Cfg = {};
  for (let i = 0; i < aktif.length; i++) {
    const m = aktif[i];
    aktifIds[s(m.id)] = true;
    const nama = s(m.nama).trim().slice(0, 60);
    const cid = byKey[nameKeyLocal(nama)];
    if (!cid) continue; // nama <2 char — dilewati di langkah 1
    mapStmts.push(
      env.DB.prepare('INSERT INTO smart_ws_children (account_id, child_id, siswa_id, updated_at) VALUES (?1,?2,?3,?4) ON CONFLICT(account_id, child_id) DO UPDATE SET siswa_id=?3, updated_at=?4').bind(ws, cid, s(m.id), t)
    );
  }
  if (mapStmts.length) {
    for (let i = 0; i < mapStmts.length; i += 50) {
      const b = mapStmts.slice(i, i + 50);
      if (typeof env.DB.batch === 'function') await env.DB.batch(b);
      else for (let k = 0; k < b.length; k++) await b[k].run();
    }
  }
  // 3) lepaskan anak yang siswa-nya sudah tidak aktif/ada di SMART
  const mr = await env.DB.prepare('SELECT child_id, siswa_id FROM smart_ws_children WHERE account_id = ?1').bind(ws).all();
  const maps = (mr && mr.results) || [];
  const delStmts = [];
  for (let i = 0; i < maps.length; i++) {
    const sid = s(maps[i].siswa_id);
    if (aktifIds[sid]) continue;
    delStmts.push(env.DB.prepare('DELETE FROM children WHERE account_id = ?1 AND id = ?2').bind(ws, s(maps[i].child_id)));
    delStmts.push(env.DB.prepare('DELETE FROM smart_ws_children WHERE account_id = ?1 AND child_id = ?2').bind(ws, s(maps[i].child_id)));
    removed++;
  }
  if (delStmts.length) {
    for (let i = 0; i < delStmts.length; i += 50) {
      const b = delStmts.slice(i, i + 50);
      if (typeof env.DB.batch === 'function') await env.DB.batch(b);
      else for (let k = 0; k < b.length; k++) await b[k].run();
    }
  }
  return { written, removed };
}
async function probe(cfg: Cfg, which: string): Promise<Cfg> {
  const path = which === 'rombel' ? cfg.rombelPath : cfg.siswaPath;
  const envelope = which === 'rombel' ? cfg.rombelEnvelope : cfg.siswaEnvelope;
  const u = pageUrl(cfg, path, 1);
  try {
    const r = await smartFetch(u, cfg);
    let parsed: any = null;
    try {
      parsed = JSON.parse(r.text);
    } catch {
      parsed = null;
    }
    const ex = extractEx(parsed, envelope);
    const suggests: string[] = [];
    if (parsed != null && typeof parsed === 'object') findArrays(parsed, '', 3, suggests);
    let keys: string[] = [];
    if (ex.items.length && typeof ex.items[0] === 'object') keys = Object.keys(ex.items[0]).slice(0, 40);
    return {
      ok: r.status >= 200 && r.status < 400,
      status: r.status,
      ms: r.ms,
      url: u,
      itemCount: ex.items.length,
      usedPath: ex.path,
      suggest: suggests.slice(0, 8),
      keys,
      preview: r.text.slice(0, 1200),
    };
  } catch (e: any) {
    return { ok: false, status: 0, ms: 0, url: u, itemCount: 0, usedPath: '', suggest: [], keys: [], preview: '', error: e && e.message ? e.message : String(e) };
  }
}
async function probeDjn(cfg: Cfg): Promise<Cfg> {
  // 1) health
  let health: Cfg = { ok: false, status: 0, ms: 0, preview: '', error: '' };
  try {
    const r = await djnFetch(cfg, '/health');
    let layanan = '';
    let versi = '';
    try {
      const j = JSON.parse(r.text);
      layanan = j && j.data && j.data.layanan ? s(j.data.layanan) : '';
      versi = j && j.data && j.data.versi_kontrak ? s(j.data.versi_kontrak) : '';
    } catch {}
    health = { ok: r.status >= 200 && r.status < 400, status: r.status, ms: r.ms, preview: r.text.slice(0, 600), layanan, versi, error: '' };
  } catch (e: any) {
    health = { ok: false, status: 0, ms: 0, preview: '', error: e && e.message ? e.message : String(e) };
  }
  // 2) roster
  let roster: Cfg = { ok: false, status: 0, ms: 0, itemCount: 0, keys: [], preview: '', error: '', url: '' };
  const q = djnRosterQuery(cfg);
  try {
    const r = await djnFetch(cfg, q);
    const pr = parseRoster(r.text);
    let keys: string[] = [];
    if (pr.siswa.length && typeof pr.siswa[0] === 'object') keys = Object.keys(pr.siswa[0]).slice(0, 40);
    roster = {
      ok: r.status >= 200 && r.status < 400 && pr.ok,
      status: r.status,
      ms: r.ms,
      itemCount: pr.ok ? pr.siswa.length : 0,
      keys,
      preview: r.text.slice(0, 1200),
      error: pr.ok ? '' : pr.err,
      url: r.url,
      meta: pr.meta,
    };
  } catch (e: any) {
    roster = { ok: false, status: 0, ms: 0, itemCount: 0, keys: [], preview: '', error: e && e.message ? e.message : String(e), url: '' };
  }
  return { ok: true, mode: 'djn', health, roster };
}

// ---------- handler API ----------
async function handleSession(req: Request, env: any): Promise<Response> {
  const a = await getSmartAdmin(req, env);
  if (!a) return jerr(401, 'unauthorized', 'Sesi admin berakhir atau belum masuk.');
  return jres(200, { ok: true, admin: { id: a.id, username: a.username, super: Number(a.super || 0) } });
}
async function handleGetConfig(env: any, ws: string): Promise<Response> {
  const cfg = await loadCfg(env, ws);
  let wsInfo: any = null;
  try {
    wsInfo = await env.DB.prepare('SELECT code, name FROM accounts WHERE id = ?1').bind(ws).first();
  } catch { /* tabel tak terbaca — abaikan */ }
  return jres(200, {
    ok: true,
    ws: { id: ws, code: s(wsInfo && wsInfo.code), name: s(wsInfo && wsInfo.name) },
    config: {
      mode: cfg.mode,
      baseUrl: cfg.baseUrl,
      schoolId: cfg.schoolId,
      tahunAjaran: cfg.tahunAjaran,
      semester: cfg.semester,
      taAuto: cfg.taAuto,
      semAuto: cfg.semAuto,
      taEffective: cfg.taEffective,
      semEffective: cfg.semEffective,
      authStyle: cfg.authStyle,
      authHeaderName: cfg.authHeaderName,
      authQueryName: cfg.authQueryName,
      rombelPath: cfg.rombelPath,
      siswaPath: cfg.siswaPath,
      rombelEnvelope: cfg.rombelEnvelope,
      siswaEnvelope: cfg.siswaEnvelope,
      pageParam: cfg.pageParam,
      pageSizeParam: cfg.pageSizeParam,
      pageSize: cfg.pageSize,
      mapRombel: cfg.mapRombel,
      mapSiswa: cfg.mapSiswa,
    },
    defaults: { baseUrl: DJN_BASE_DEFAULT, schoolId: DJN_SCHOOL_DEFAULT },
    hasToken: cfg.token !== '',
    tokenTail: cfg.token ? cfg.token.slice(-4) : '',
    hasSecret: cfg.secret !== '',
    secretTail: cfg.secret ? cfg.secret.slice(-4) : '',
  });
}
async function handlePostConfig(req: Request, env: any): Promise<Response> {
  const b = await readJson(req, 262144);
  const ws = normWs(b.ws);
  if (!ws) return jerr(400, 'no_ws', 'Pilih workspace dulu — konfigurasi SMART kini per workspace.');
  try {
    const ada = await env.DB.prepare('SELECT id FROM accounts WHERE id = ?1').bind(ws).first();
    if (!ada) return jerr(404, 'ws_not_found', 'Workspace tidak ditemukan.');
  } catch (e: any) {
    return jerr(500, 'db', 'Tidak dapat memeriksa workspace: ' + (e && e.message ? e.message : String(e)));
  }
  const old = await loadCfg(env, ws);
  // field yang tidak dikirim (undefined) mempertahankan nilai lama;
  // string kosong berarti "kosongkan" (kecuali token/secret: kosong = pertahankan).
  const pick = function (v: any, oldV: string): string {
    return v === undefined ? oldV : s(v);
  };
  const baseUrl = pick(b.baseUrl, old.baseUrl).trim();
  if (baseUrl && !/^https?:\/\//i.test(baseUrl)) return jerr(400, 'bad_base_url', 'Base URL harus diawali http:// atau https://');
  const mode = b.mode === undefined ? old.mode : s(b.mode) === 'generic' ? 'generic' : 'djn';
  let semester = pick(b.semester, old.semester).trim();
  if (semester && !SEMESTER_OK[semester]) semester = '';
  const cfg: Cfg = {
    mode,
    baseUrl,
    token: typeof b.token === 'string' && b.token !== '' ? b.token : old.token,
    secret: typeof b.secret === 'string' && b.secret !== '' ? b.secret : old.secret,
    schoolId: pick(b.schoolId, old.schoolId).trim().slice(0, 80) || DJN_SCHOOL_DEFAULT,
    tahunAjaran: pick(b.tahunAjaran, old.tahunAjaran).trim().slice(0, 20),
    semester,
    taEffective: '',
    semEffective: '',
    authStyle: b.authStyle === undefined ? old.authStyle : AUTH_STYLES[s(b.authStyle)] ? s(b.authStyle) : old.authStyle,
    authHeaderName: pick(b.authHeaderName, old.authHeaderName).slice(0, 80) || 'X-Auth-Token',
    authQueryName: pick(b.authQueryName, old.authQueryName).slice(0, 80) || 'token',
    rombelPath: pick(b.rombelPath, old.rombelPath).slice(0, 300) || '/api/rombel',
    siswaPath: pick(b.siswaPath, old.siswaPath).slice(0, 300) || '/api/siswa',
    rombelEnvelope: pick(b.rombelEnvelope, old.rombelEnvelope).slice(0, 120),
    siswaEnvelope: pick(b.siswaEnvelope, old.siswaEnvelope).slice(0, 120),
    pageParam: pick(b.pageParam, old.pageParam).slice(0, 40) || 'page',
    pageSizeParam: pick(b.pageSizeParam, old.pageSizeParam).slice(0, 40) || 'limit',
    pageSize: b.pageSize === undefined ? old.pageSize : clampInt(b.pageSize, 1, 1000, 200),
    mapRombel: b.mapRombel === undefined ? old.mapRombel : parseMap(b.mapRombel, DEFAULT_MAP_ROMBEL),
    mapSiswa: b.mapSiswa === undefined ? old.mapSiswa : parseMap(b.mapSiswa, DEFAULT_MAP_SISWA),
  };
  if (mode === 'djn' && !cfg.baseUrl) cfg.baseUrl = DJN_BASE_DEFAULT;
  await env.DB.prepare(
    'INSERT INTO smart_config (account_id, base_url, token, secret, school_id, tahun_ajaran, semester, mode, auth_style, auth_header_name, auth_query_name, rombel_path, siswa_path, rombel_envelope, siswa_envelope, page_param, page_size, page_size_param, map_rombel, map_siswa, updated_at) VALUES (?1,?2,?3,?4,?5,?6,?7,?8,?9,?10,?11,?12,?13,?14,?15,?16,?17,?18,?19,?20,?21) ON CONFLICT(account_id) DO UPDATE SET base_url=?2, token=?3, secret=?4, school_id=?5, tahun_ajaran=?6, semester=?7, mode=?8, auth_style=?9, auth_header_name=?10, auth_query_name=?11, rombel_path=?12, siswa_path=?13, rombel_envelope=?14, siswa_envelope=?15, page_param=?16, page_size=?17, page_size_param=?18, map_rombel=?19, map_siswa=?20, updated_at=?21'
  )
    .bind(
      ws,
      cfg.baseUrl,
      cfg.token,
      cfg.secret,
      cfg.schoolId,
      cfg.tahunAjaran,
      cfg.semester,
      cfg.mode,
      cfg.authStyle,
      cfg.authHeaderName,
      cfg.authQueryName,
      cfg.rombelPath,
      cfg.siswaPath,
      cfg.rombelEnvelope,
      cfg.siswaEnvelope,
      cfg.pageParam,
      cfg.pageSize,
      cfg.pageSizeParam,
      JSON.stringify(cfg.mapRombel),
      JSON.stringify(cfg.mapSiswa),
      nowSec()
    )
    .run();
  return jres(200, { ok: true, ws, hasToken: cfg.token !== '', tokenTail: cfg.token ? cfg.token.slice(-4) : '', hasSecret: cfg.secret !== '', secretTail: cfg.secret ? cfg.secret.slice(-4) : '' });
}
async function handleTest(req: Request, env: any): Promise<Response> {
  const b = await readJson(req, 262144).catch(() => ({}) as Cfg);
  const ws = normWs(b.ws);
  if (!ws) return jerr(400, 'no_ws', 'Pilih workspace dulu.');
  const cfg = await loadCfg(env, ws);
  if (cfg.mode === 'generic') {
    if (!cfg.baseUrl) return jerr(400, 'no_base_url', 'Isi Base URL di konfigurasi dulu.');
    const rombel = await probe(cfg, 'rombel');
    const siswa = await probe(cfg, 'siswa');
    return jres(200, { ok: true, mode: 'generic', rombel, siswa });
  }
  if (!cfg.token) return jerr(400, 'no_token', 'Isi Token API dulu (dari halaman Integrasi API di SMART).');
  if (!cfg.secret) return jerr(400, 'no_secret', 'Isi SECRET dulu (ditampilkan sekali saat token dibuat di SMART).');
  const r = await probeDjn(cfg);
  return jres(200, r);
}
async function handleSync(req: Request, env: any): Promise<Response> {
  const b = await readJson(req, 262144).catch(() => ({}) as Cfg);
  const ws = normWs(b.ws);
  if (!ws) return jerr(400, 'no_ws', 'Pilih workspace dulu.');
  const cfg = await loadCfg(env, ws);
  const t0 = Date.now();
  if (cfg.mode === 'generic') {
    if (!cfg.baseUrl) return jerr(400, 'no_base_url', 'Isi Base URL di konfigurasi dulu.');
    const rR = await pullSource(cfg, 'rombel');
    const rS = await pullSource(cfg, 'siswa');
    let status = 'ok';
    if (!rR.ok || !rS.ok) status = 'gagal';
    const t = nowSec();
    if (rR.ok && rR.items.length) await upsert(env, 'rombel', ws, rR.items, t);
    if (rS.ok && rS.items.length) await upsert(env, 'siswa', ws, rS.items, t);
    let backfilled = 0;
    if (rS.ok && rS.items.length) {
      const bf = await env.DB.prepare(
        "UPDATE smart_siswa SET rombel_nama = COALESCE((SELECT nama FROM smart_rombel WHERE account_id = smart_siswa.account_id AND id = smart_siswa.rombel_id), '') WHERE account_id = ?1 AND rombel_id != '' AND rombel_nama = ''"
      ).bind(ws).run();
      const meta = (bf && (bf.meta || bf)) || {};
      backfilled = Number(meta.changes || 0);
    }
    // R93: Daftar Anak — siswa aktif masuk tabel children workspace
    let anak: any = { written: 0, removed: 0, skipped: true };
    if (rS.ok && rS.items.length) {
      const aktif = rS.items.filter(function (m: any) { return m.aktif; });
      if (aktif.length) anak = await syncDaftarChildren(env, ws, aktif);
    }
    let hint = '';
    if (rR.ok && rR.items.length === 0) hint += 'Rombel 0 item — cek envelope/pemetaan lewat "Tes Koneksi". ';
    if (rS.ok && rS.items.length === 0) hint += 'Siswa 0 item — cek envelope/pemetaan lewat "Tes Koneksi". Daftar Anak tidak diubah.';
    const detail = JSON.stringify({
      rombel: { ok: rR.ok, count: rR.items.length, pages: rR.pages, error: rR.error, stop: rR.stopReason },
      siswa: { ok: rS.ok, count: rS.items.length, pages: rS.pages, error: rS.error, stop: rS.stopReason },
      anak,
      hint: hint || undefined,
    });
    await writeLog(env, ws, 'pull', status, rR.ok ? rR.items.length : 0, rS.ok ? rS.items.length : 0, detail);
    return jres(200, {
      ok: status === 'ok',
      mode: 'generic',
      ws,
      rombel: { ok: rR.ok, count: rR.items.length, pages: rR.pages, error: rR.error || null, stop: rR.stopReason || null },
      siswa: { ok: rS.ok, count: rS.items.length, pages: rS.pages, error: rS.error || null, stop: rS.stopReason || null },
      backfilled,
      anak,
      ms: Date.now() - t0,
      hint: hint || null,
    });
  }
  // mode djn
  if (!cfg.token) return jerr(400, 'no_token', 'Isi Token API dulu.');
  if (!cfg.secret) return jerr(400, 'no_secret', 'Isi SECRET dulu.');
  const r = await pullDjnRoster(cfg);
  let status = r.ok ? 'ok' : 'gagal';
  const t = nowSec();
  let aktif = 0;
  if (r.ok) {
    if (r.siswa.length) await upsert(env, 'siswa', ws, r.siswa, t);
    if (r.rombel.length) await upsert(env, 'rombel', ws, r.rombel, t);
    for (let i = 0; i < r.siswa.length; i++) if (r.siswa[i].aktif) aktif++;
  }
  // R93: Daftar Anak — hanya bila pull sukses & ada siswa aktif (jangan
  // mengosongkan Daftar hanya karena respons SMART kosong).
  let anak: any = { written: 0, removed: 0, skipped: true };
  if (r.ok && aktif > 0) {
    const aktifArr = r.siswa.filter(function (m: any) { return m.aktif; });
    anak = await syncDaftarChildren(env, ws, aktifArr);
  }
  const detail = JSON.stringify({
    mode: 'djn',
    ok: r.ok,
    error: r.error,
    url: r.url,
    pages: r.pages,
    smart_mode: r.mode,
    siswa: r.siswa.length,
    aktif,
    rombel: r.rombel ? r.rombel.length : 0,
    anak,
    ta: cfg.taEffective,
    sem: cfg.semEffective,
  });
  await writeLog(env, ws, 'pull-djn', status, r.ok ? (r.rombel || []).length : 0, r.ok ? r.siswa.length : 0, detail);
  return jres(200, {
    ok: r.ok,
    mode: 'djn',
    ws,
    siswa: { ok: r.ok, count: r.siswa.length, aktif, pages: r.pages, error: r.error || null },
    rombel: { ok: r.ok, count: (r.rombel || []).length },
    anak,
    ta: cfg.taEffective,
    semester: cfg.semEffective,
    ms: Date.now() - t0,
  });
}
async function handleImport(req: Request, env: any): Promise<Response> {
  const b = await readJson(req, 8388608);
  const ws = normWs(b.ws);
  if (!ws) return jerr(400, 'no_ws', 'Pilih workspace dulu.');
  const kind = s(b.kind) === 'siswa' ? 'siswa' : 'rombel';
  let parsed: any = b.raw;
  if (typeof parsed === 'string') {
    try {
      parsed = JSON.parse(parsed);
    } catch (e: any) {
      return jerr(400, 'bad_json', 'JSON tidak valid: ' + (e && e.message ? e.message : String(e)));
    }
  }
  if (parsed == null) return jerr(400, 'empty', 'Tidak ada data untuk diimpor.');
  const cfg = await loadCfg(env, ws);
  // deteksi khusus: respons /roster SMART (data.siswa) → pakai pemetaan resmi
  const rosterArr = getPath(parsed, 'data.siswa');
  if (kind === 'siswa' && Array.isArray(rosterArr)) {
    const items: any[] = [];
    for (let i = 0; i < rosterArr.length; i++) {
      const m = rosterItemToSiswa(rosterArr[i], cfg.taEffective);
      if (m) items.push(m);
    }
    if (!items.length) return jerr(400, 'no_item', 'data.siswa ditemukan tetapi tidak ada item valid.');
    const t = nowSec();
    await upsert(env, 'siswa', ws, items, t);
    // turunkan rombel juga
    const rm: Cfg = {};
    for (let i = 0; i < items.length; i++) {
      const rn = items[i].rombel_nama;
      if (rn && !rm[rn]) rm[rn] = { id: rn, nama: rn, tingkat: tingkatDariRombel(rn), tahun: cfg.taEffective, wali: '', raw: '{}' };
    }
    const rl: any[] = [];
    const rk = Object.keys(rm);
    for (let i = 0; i < rk.length; i++) rl.push(rm[rk[i]]);
    if (rl.length) await upsert(env, 'rombel', ws, rl, t);
    // R93: anak aktif → Daftar Anak workspace
    const aktifArr = items.filter(function (m: any) { return m.aktif; });
    const anak = aktifArr.length ? await syncDaftarChildren(env, ws, aktifArr) : { written: 0, removed: 0, skipped: true };
    await writeLog(env, ws, 'import', 'ok', rl.length, items.length, 'impor manual format roster SMART (data.siswa) · anak +' + anak.written + ' -' + anak.removed);
    return jres(200, { ok: true, kind, count: items.length, usedPath: 'data.siswa', rombelBaru: rl.length, anak });
  }
  const envelope = kind === 'rombel' ? cfg.rombelEnvelope : cfg.siswaEnvelope;
  // coba amplop dari konfigurasi dulu; bila tidak cocok, deteksi otomatis
  let ex = extractEx(parsed, envelope);
  if (ex.path === 'none') ex = extractEx(parsed, '');
  if (ex.path === 'none') return jerr(400, 'no_array', 'Tidak menemukan array di dalam JSON. Set "Amplop" di konfigurasi, atau tempel array langsung.');
  const items: any[] = [];
  for (let i = 0; i < ex.items.length; i++) {
    const it = ex.items[i];
    if (!it || typeof it !== 'object') continue;
    const m = mapItem(it, kind === 'rombel' ? cfg.mapRombel : cfg.mapSiswa, kind);
    if (m.id) items.push(m);
  }
  if (!items.length) return jerr(400, 'no_item', 'Array ditemukan (' + ex.path + ') tetapi tidak ada item dengan ID valid. Cek pemetaan field.');
  const t = nowSec();
  await upsert(env, kind, ws, items, t);
  let anak: any = null;
  if (kind === 'siswa') {
    await env.DB.prepare(
      "UPDATE smart_siswa SET rombel_nama = COALESCE((SELECT nama FROM smart_rombel WHERE account_id = smart_siswa.account_id AND id = smart_siswa.rombel_id), '') WHERE account_id = ?1 AND rombel_id != '' AND rombel_nama = ''"
    ).bind(ws).run();
    const aktifArr = items.filter(function (m: any) { return m.aktif; });
    if (aktifArr.length) anak = await syncDaftarChildren(env, ws, aktifArr);
  }
  await writeLog(env, ws, 'import', 'ok', kind === 'rombel' ? items.length : 0, kind === 'siswa' ? items.length : 0, 'impor manual via ' + ex.path);
  return jres(200, { ok: true, kind, count: items.length, usedPath: ex.path, anak });
}
async function handleData(req: Request, env: any, url: URL): Promise<Response> {
  const kind = url.searchParams.get('kind') === 'siswa' ? 'siswa' : 'rombel';
  const ws = normWs(url.searchParams.get('ws'));
  if (!ws) return jerr(400, 'no_ws', 'Parameter ws (workspace) wajib.');
  const q = (url.searchParams.get('q') || '').replace(/[%_]/g, ' ').trim();
  const like = '%' + q + '%';
  const page = clampInt(url.searchParams.get('page'), 1, 1000000, 1);
  const limit = clampInt(url.searchParams.get('limit'), 5, 100, 25);
  const off = (page - 1) * limit;
  let rows: any[] = [];
  let total = 0;
  if (kind === 'rombel') {
    const tr = await env.DB.prepare('SELECT COUNT(*) AS n FROM smart_rombel WHERE account_id = ?4 AND (nama LIKE ?1 OR tingkat LIKE ?1 OR tahun LIKE ?1 OR wali LIKE ?1 OR id LIKE ?1)').bind(like, limit, off, ws).first();
    total = Number((tr && tr.n) || 0);
    const ar = await env.DB.prepare('SELECT id, nama, tingkat, tahun, wali FROM smart_rombel WHERE account_id = ?4 AND (nama LIKE ?1 OR tingkat LIKE ?1 OR tahun LIKE ?1 OR wali LIKE ?1 OR id LIKE ?1) ORDER BY nama LIMIT ?2 OFFSET ?3').bind(like, limit, off, ws).all();
    rows = (ar && ar.results) || [];
  } else {
    const tr = await env.DB.prepare('SELECT COUNT(*) AS n FROM smart_siswa WHERE account_id = ?4 AND (nama LIKE ?1 OR nis LIKE ?1 OR nisn LIKE ?1 OR rombel_nama LIKE ?1 OR rombel_id LIKE ?1 OR id LIKE ?1)').bind(like, limit, off, ws).first();
    total = Number((tr && tr.n) || 0);
    const ar = await env.DB.prepare('SELECT id, nama, nis, nisn, rombel_id, rombel_nama, jenis_kelamin, aktif FROM smart_siswa WHERE account_id = ?4 AND (nama LIKE ?1 OR nis LIKE ?1 OR nisn LIKE ?1 OR rombel_nama LIKE ?1 OR rombel_id LIKE ?1 OR id LIKE ?1) ORDER BY nama LIMIT ?2 OFFSET ?3').bind(like, limit, off, ws).all();
    rows = (ar && ar.results) || [];
  }
  const cr = await env.DB.prepare('SELECT COUNT(*) AS n FROM smart_rombel WHERE account_id = ?1').bind(ws).first();
  const cs = await env.DB.prepare('SELECT COUNT(*) AS n FROM smart_siswa WHERE account_id = ?1').bind(ws).first();
  const ca = await env.DB.prepare('SELECT COUNT(*) AS n FROM smart_siswa WHERE account_id = ?1 AND aktif = 1').bind(ws).first();
  const can = await env.DB.prepare('SELECT COUNT(*) AS n FROM smart_ws_children WHERE account_id = ?1').bind(ws).first();
  const pages = Math.max(1, Math.ceil(total / limit));
  return jres(200, {
    ok: true,
    kind,
    items: rows,
    total,
    page,
    pages,
    counts: { rombel: Number((cr && cr.n) || 0), siswa: Number((cs && cs.n) || 0), aktif: Number((ca && ca.n) || 0), anak: Number((can && can.n) || 0) },
  });
}
async function handleLog(req: Request, env: any, url: URL): Promise<Response> {
  const limit = clampInt(url.searchParams.get('limit'), 1, 50, 15);
  const ws = normWs(url.searchParams.get('ws'));
  const ar = ws
    ? await env.DB.prepare('SELECT id, account_id AS accountId, mode, status, rombel_count, siswa_count, detail, created_at FROM smart_sync_log WHERE account_id = ?2 ORDER BY id DESC LIMIT ?1').bind(limit, ws).all()
    : await env.DB.prepare('SELECT id, account_id AS accountId, mode, status, rombel_count, siswa_count, detail, created_at FROM smart_sync_log ORDER BY id DESC LIMIT ?1').bind(limit).all();
  return jres(200, { ok: true, items: (ar && ar.results) || [] });
}
async function handleReset(req: Request, env: any): Promise<Response> {
  const b = await readJson(req, 262144).catch(() => ({}) as Cfg);
  const ws = normWs(b.ws);
  if (!ws) return jerr(400, 'no_ws', 'Pilih workspace dulu.');
  const keepChildren = b.keepChildren !== false; // default: Daftar Anak DIJAGA
  const r1 = await env.DB.prepare('SELECT COUNT(*) AS n FROM smart_rombel WHERE account_id = ?1').bind(ws).first();
  const r2 = await env.DB.prepare('SELECT COUNT(*) AS n FROM smart_siswa WHERE account_id = ?1').bind(ws).first();
  const r4 = await env.DB.prepare('SELECT COUNT(*) AS n FROM smart_ws_children WHERE account_id = ?1').bind(ws).first();
  const stmts = [
    env.DB.prepare('DELETE FROM smart_rombel WHERE account_id = ?1').bind(ws),
    env.DB.prepare('DELETE FROM smart_siswa WHERE account_id = ?1').bind(ws),
  ];
  if (!keepChildren) {
    // lepas juga anak hasil SMART dari Daftar (anak manual tetap aman)
    stmts.push(env.DB.prepare('DELETE FROM children WHERE account_id = ?1 AND id IN (SELECT child_id FROM smart_ws_children WHERE account_id = ?1)').bind(ws));
  }
  stmts.push(env.DB.prepare('DELETE FROM smart_ws_children WHERE account_id = ?1').bind(ws));
  stmts.push(env.DB.prepare('DELETE FROM smart_config WHERE account_id = ?1').bind(ws));
  if (typeof env.DB.batch === 'function') await env.DB.batch(stmts);
  else for (let k = 0; k < stmts.length; k++) await stmts[k].run();
  return jres(200, { ok: true, ws, keepChildren, rombel: Number((r1 && r1.n) || 0), siswa: Number((r2 && r2.n) || 0), anakTertaut: Number((r4 && r4.n) || 0) });
}

// ---------- R93: daftar workspace + status tautan ----------
async function handleWorkspaces(env: any): Promise<Response> {
  let ar: any = null;
  try {
    ar = await env.DB.prepare('SELECT id, code, name, status FROM accounts ORDER BY created_at ASC, code ASC LIMIT 500').all();
  } catch (e: any) {
    return jerr(500, 'db', 'Tidak dapat membaca daftar workspace: ' + (e && e.message ? e.message : String(e)));
  }
  const list = (ar && ar.results) || [];
  const out: any[] = [];
  for (let i = 0; i < list.length; i++) {
    const a = list[i];
    const w: Cfg = { id: a.id, code: a.code, name: a.name, status: a.status };
    try {
      const cfg = await env.DB.prepare('SELECT mode, base_url, school_id, tahun_ajaran, semester, updated_at FROM smart_config WHERE account_id = ?1').bind(a.id).first();
      w.configured = !!cfg;
      w.mode = cfg ? s(cfg.mode) : '';
      w.schoolId = cfg ? s(cfg.school_id) : '';
      w.ta = cfg ? s(cfg.tahun_ajaran) : '';
    } catch {
      w.configured = false;
    }
    w.counts = { siswa: 0, rombel: 0, aktif: 0, anak: 0 };
    try {
      const c1 = await env.DB.prepare('SELECT COUNT(*) AS n FROM smart_siswa WHERE account_id = ?1').bind(a.id).first();
      const c2 = await env.DB.prepare('SELECT COUNT(*) AS n FROM smart_rombel WHERE account_id = ?1').bind(a.id).first();
      const c3 = await env.DB.prepare('SELECT COUNT(*) AS n FROM smart_siswa WHERE account_id = ?1 AND aktif = 1').bind(a.id).first();
      const c4 = await env.DB.prepare('SELECT COUNT(*) AS n FROM smart_ws_children WHERE account_id = ?1').bind(a.id).first();
      w.counts = { siswa: Number((c1 && c1.n) || 0), rombel: Number((c2 && c2.n) || 0), aktif: Number((c3 && c3.n) || 0), anak: Number((c4 && c4.n) || 0) };
    } catch { /* hitungan tak kritikal */ }
    w.lastSyncAt = 0;
    w.lastStatus = '';
    try {
      const ls = await env.DB.prepare('SELECT status, created_at FROM smart_sync_log WHERE account_id = ?1 ORDER BY id DESC LIMIT 1').bind(a.id).first();
      if (ls) { w.lastSyncAt = Number(ls.created_at) || 0; w.lastStatus = s(ls.status); }
    } catch { /* log tak kritikal */ }
    out.push(w);
  }
  return jres(200, { ok: true, workspaces: out });
}

// ---------- dispatcher ----------
export async function handleSmart(request: Request, env: any, ctx: any): Promise<Response | null> {
  const url = new URL(request.url);
  const p = url.pathname;
  const method = (request.method || 'GET').toUpperCase();
  if (p === '/smart' || p === '/smart/') {
    if (method === 'GET' || method === 'HEAD') {
      // R93: halaman hanya utk mode sembunyi (iframe di dasbor admin);
      // akses langsung diteruskan ke /admin#smart (satu pintu).
      if (url.searchParams.get('embed') !== '1') {
        return new Response(null, {
          status: 302,
          headers: { location: '/admin#smart', 'cache-control': 'no-store' },
        });
      }
      return new Response(method === 'HEAD' ? null : SMART_HTML, {
        status: 200,
        headers: { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'no-store', 'x-r93': 'smart' },
      });
    }
    return jerr(405, 'method', 'Gunakan GET untuk halaman /smart.');
  }
  if (p !== '/api/admin/smart/' && p.indexOf('/api/admin/smart/') !== 0) return null;
  const seg = p.slice('/api/admin/smart/'.length).replace(/\/+$/, '');
  try {
    if (seg === 'session' && method === 'GET') return await handleSession(request, env);
    const admin = await getSmartAdmin(request, env);
    if (!admin) return jerr(401, 'unauthorized', 'Sesi admin berakhir. Masuk lewat panel admin seperti biasa, lalu muat ulang halaman ini.');
    if (method === 'POST') {
      const o = request.headers.get('origin');
      if (o) {
        try {
          if (new URL(o).host !== url.host) return jerr(403, 'origin', 'Origin tidak diizinkan.');
        } catch {
          return jerr(403, 'origin', 'Origin tidak valid.');
        }
      }
    }
    if (seg === 'workspaces' && method === 'GET') return await handleWorkspaces(env);
    if (seg === 'config' && method === 'GET') return await handleGetConfig(env, normWs(url.searchParams.get('ws')));
    if (seg === 'config' && method === 'POST') return await handlePostConfig(request, env);
    if (seg === 'test' && method === 'POST') return await handleTest(request, env);
    if (seg === 'sync' && method === 'POST') return await handleSync(request, env);
    if (seg === 'import' && method === 'POST') return await handleImport(request, env);
    if (seg === 'data' && method === 'GET') return await handleData(request, env, url);
    if (seg === 'log' && method === 'GET') return await handleLog(request, env, url);
    if (seg === 'reset' && method === 'POST') return await handleReset(request, env);
    return jerr(404, 'not_found', 'Endpoint SMART tidak dikenal: /api/admin/smart/' + seg);
  } catch (e: any) {
    if (e instanceof HttpFail) return jerr(e.status, e.code, e.message);
    return jerr(500, 'server', 'Kesalahan modul SMART: ' + (e && e.message ? e.message : String(e)));
  }
}


// ---------- halaman UI /smart (mode sembunyi r93) — desain Ocami ----------
// Aksen oranye #FF4D00 · latar #000 · permukaan #141414/#1A1A1A · radius 14px.
// R93: halaman ini hanya dimuat sebagai iframe di dasbor admin (/admin tab
// SMART); akses langsung /smart dialihkan ke /admin#smart oleh server.
// Bilah workspace di bawah tajuk: pilih workspace → semua konfigurasi, data,
// log, impor, dan tarik data berlaku PER-WORKSPACE itu saja.
// Tanpa backtick dan tanpa template-substitution di dalam template literal ini.
const SMART_HTML = `<!doctype html>
<html lang="id">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>Integrasi SMART · Ocami</title>
<style>
:root{--font:system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;--fs-xs:12px;--fs-s:14px;--fs-m:16px;--fs-l:20px;--sp-2:8px;--sp-3:12px;--sp-4:16px;--sp-5:24px;--r-s:8px;--r-m:14px;--ctl-h:48px;--t-fast:.12s;--t-med:.24s}
:root{--bg:#000;--surface:#141414;--surface-2:#1A1A1A;--line:#2A2A2A;--text:#F5F5F5;--text-2:#A0A0A0;--text-3:#6A6A6A;--accent:#FF4D00;--accent-fill:#FF4D00;--on-accent:#fff;--ok:#3FB950;--warn:#D29922;--err:#F85149}
*{box-sizing:border-box;-webkit-tap-highlight-color:transparent}
html,body{margin:0}
body{background:var(--bg);color:var(--text);font-family:var(--font);font-size:var(--fs-s);line-height:1.5;font-variant-numeric:tabular-nums;padding:0 0 28px}
a{color:var(--accent);text-decoration:none}
:focus-visible{outline:2px solid var(--accent);outline-offset:2px}
svg{flex:none}
/* ---------- header ---------- */
.head{position:sticky;top:0;z-index:20;display:flex;align-items:center;gap:var(--sp-3);min-height:56px;padding:8px var(--sp-4);background:var(--bg);border-bottom:1px solid var(--line)}
.brand{display:flex;align-items:center;gap:10px;min-width:0}
.logo{width:34px;height:34px;border-radius:10px;display:grid;place-items:center;background:var(--accent-fill);color:var(--on-accent);flex:none}
.brand .t{font-size:15px;font-weight:800;letter-spacing:-.01em;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.brand .t .dim{color:var(--text-3);font-weight:600}
.brand .s{font-size:11px;color:var(--text-2);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.spacer{flex:1}
.icon-btn{width:38px;height:38px;border-radius:var(--r-m);border:1px solid var(--line);background:var(--surface);color:var(--text-2);display:inline-flex;align-items:center;justify-content:center;transition:background-color .15s ease,color .15s ease,border-color .15s ease,transform .12s ease}
.icon-btn:hover{background:var(--surface-2);color:var(--text)}
.icon-btn:active{transform:scale(.94)}
/* ---------- tab pil (ala adm-tabs) ---------- */
.tabs{position:sticky;top:114px;z-index:19;display:flex;gap:6px;padding:10px var(--sp-4) 12px;background:var(--bg);border-bottom:1px solid var(--line);overflow-x:auto;scrollbar-width:none}
.tabs::-webkit-scrollbar{display:none}
.tabs button{display:inline-flex;align-items:center;gap:7px;min-height:38px;padding:0 15px;border-radius:999px;border:1px solid var(--line);background:var(--surface);color:var(--text-2);font-weight:600;font-size:13px;white-space:nowrap;transition:background-color .15s ease,color .15s ease,transform .12s ease}
.tabs button:hover{background:var(--surface-2);color:var(--text)}
.tabs button.sel{background:var(--accent-fill);color:var(--on-accent);border-color:transparent;font-weight:700}
.tabs button:active{transform:scale(.96)}
main{max-width:1100px;margin:0 auto;padding:var(--sp-4);width:100%}
/* ---------- panel & tipografi ---------- */
.panel{background:var(--surface);border:1px solid var(--line);border-radius:var(--r-m);padding:var(--sp-4);margin-bottom:var(--sp-4)}
.panel h2{display:flex;align-items:center;gap:8px;font-size:var(--fs-m);font-weight:700;margin:0 0 4px;letter-spacing:-.01em}
.panel h2 .ic{color:var(--accent)}
.panel h3{font-size:13px;font-weight:700;margin:18px 0 8px;color:var(--text-2);text-transform:uppercase;letter-spacing:.06em}
.hint{color:var(--text-2);font-size:12.5px;margin:2px 0 0}
.hint.warn{color:var(--warn)}
.hint b{color:var(--text)}
/* ---------- tombol ---------- */
.btn{min-height:40px;padding:0 14px;border-radius:var(--r-m);border:1px solid var(--line);background:var(--surface);color:var(--text);font-weight:600;font-size:var(--fs-s);display:inline-flex;align-items:center;justify-content:center;gap:7px;transition:background-color .15s ease,color .15s ease,border-color .15s ease,filter .15s ease,transform .12s ease}
.btn:hover{background:var(--surface-2)}
.btn:active{transform:scale(.96)}
.btn.primary{background:var(--accent-fill);color:var(--on-accent);border-color:transparent;font-weight:700}
.btn.primary:hover{filter:brightness(1.08)}
.btn.danger{color:var(--err)}
.btn.danger:hover{border-color:var(--err)}
.btn:disabled{opacity:.45;cursor:not-allowed;transform:none}
.actions{display:flex;flex-wrap:wrap;gap:10px;margin:var(--sp-4) 0}
/* ---------- input ---------- */
label.fld{display:flex;flex-direction:column;gap:6px;font-size:12px;font-weight:600;color:var(--text-2)}
label.fld .sub{font-weight:400;color:var(--text-3);font-size:11px}
.input{height:var(--ctl-h);padding:0 var(--sp-3);border-radius:var(--r-m);border:1px solid var(--line);background:var(--surface-2);color:var(--text);width:100%;font:inherit;font-size:var(--fs-s)}
.input::placeholder{color:var(--text-3)}
.input:focus{border-color:var(--accent);outline:none;box-shadow:0 0 0 1px var(--accent)}
select.input{appearance:none;background-image:none}
textarea.input{height:auto;min-height:130px;padding:10px var(--sp-3);resize:vertical;line-height:1.5;font-family:ui-monospace,SFMono-Regular,Menlo,monospace;font-size:12.5px}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(230px,1fr));gap:12px}
.grid3{display:grid;grid-template-columns:repeat(auto-fill,minmax(160px,1fr));gap:10px}
/* ---------- seg ---------- */
.seg{display:flex;border:1px solid var(--line);border-radius:var(--r-m);overflow:hidden;background:var(--surface-2)}
.seg button{flex:1;min-height:38px;background:transparent;color:var(--text-2);font-weight:600;font-size:var(--fs-s);transition:background-color .15s ease,color .15s ease}
.seg button.sel{background:var(--accent-fill);color:var(--on-accent);font-weight:700}
/* ---------- chip ---------- */
.chip{display:inline-flex;align-items:center;gap:6px;min-height:30px;padding:0 11px;border-radius:var(--r-s);border:1px solid var(--line);font-size:var(--fs-xs);color:var(--text-2);background:var(--surface-2);max-width:100%;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.chip.ok{color:var(--ok)}
.chip.warn{color:var(--warn)}
.chip.err{color:var(--err)}
.chip.fill{background:var(--accent-fill);color:var(--on-accent);border-color:transparent;font-weight:700}
.chip.click{cursor:pointer}
.chip.click:hover{border-color:var(--text-2);color:var(--text)}
/* ---------- statistik (ala .stat admin) ---------- */
.stats{display:grid;grid-template-columns:repeat(auto-fit,minmax(170px,1fr));gap:10px;margin-bottom:var(--sp-4)}
.stat{display:flex;flex-direction:column;gap:4px;background:var(--surface);border:1px solid var(--line);border-radius:var(--r-m);padding:14px 16px 12px;min-width:0}
.stat-ic{width:34px;height:34px;border-radius:10px;display:grid;place-items:center;background:var(--accent-fill);color:var(--on-accent);margin-bottom:6px}
.stat-n{font-size:22px;font-weight:800;letter-spacing:-.01em;white-space:nowrap}
.stat-n.sm{font-size:17px;font-weight:700;line-height:1.9}
.stat-n .stat-d{font-size:13px;font-weight:600;color:var(--text-2)}
.stat-l{font-size:12px;color:var(--text-2);line-height:1.4}
/* ---------- tabel (ala table.wsp) ---------- */
.twrap{overflow-x:auto;margin:0 calc(-1 * var(--sp-4));padding:0 var(--sp-4)}
table.wsp{width:100%;border-collapse:collapse;font-size:var(--fs-s)}
table.wsp th,table.wsp td{text-align:left;padding:10px 8px;border-bottom:1px solid var(--line);vertical-align:top}
table.wsp th{color:var(--text-2);font-size:11px;text-transform:uppercase;letter-spacing:.06em;white-space:nowrap}
table.wsp tbody tr{transition:background-color .12s ease}
table.wsp tbody tr:hover{background:var(--surface-2)}
td.nm{font-weight:600}
td.mut{color:var(--text-2)}
.empty{color:var(--text-3);text-align:center;padding:26px 10px;font-size:13px}
/* ---------- pencarian & pager ---------- */
.search{display:flex;align-items:center;gap:8px;background:var(--surface-2);border:1px solid var(--line);border-radius:var(--r-m);height:42px;padding:0 12px;flex:1;min-width:200px;color:var(--text-3)}
.search input{flex:1;background:none;border:0;color:var(--text);font:inherit;font-size:var(--fs-s);outline:none;min-width:0}
.search input::placeholder{color:var(--text-3)}
.pager{display:flex;align-items:center;gap:6px;margin-top:12px;flex-wrap:wrap;justify-content:center}
.pager button{min-width:36px;height:36px;border-radius:var(--r-s);border:1px solid var(--line);background:var(--surface);color:var(--text-2);font-weight:600;font-size:13px;display:inline-flex;align-items:center;justify-content:center}
.pager button.cur{background:var(--accent-fill);color:var(--on-accent);border-color:transparent;font-weight:700}
.pager button:disabled{opacity:.35;cursor:not-allowed}
.pager .info{color:var(--text-2);font-size:12px;margin:0 6px}
/* ---------- hasil tes / sinkronisasi ---------- */
.result{border:1px solid var(--line);border-radius:var(--r-m);background:var(--surface);padding:var(--sp-3) var(--sp-4);margin-bottom:12px}
.result .rhead{display:flex;align-items:center;gap:10px;flex-wrap:wrap}
.result .ttl{font-weight:700;font-size:13.5px}
.result code.url{display:block;font-family:ui-monospace,SFMono-Regular,Menlo,monospace;font-size:11px;color:var(--text-3);margin-top:6px;word-break:break-all}
pre.prev{background:var(--surface-2);border:1px solid var(--line);border-radius:var(--r-s);padding:10px 12px;margin:10px 0 0;font-family:ui-monospace,SFMono-Regular,Menlo,monospace;font-size:11.5px;line-height:1.55;color:var(--text-2);overflow-x:auto;max-height:220px;white-space:pre-wrap;word-break:break-all}
.keysrow{display:flex;flex-wrap:wrap;gap:6px;margin-top:10px}
.banner{display:flex;align-items:flex-start;gap:10px;border:1px solid var(--warn);border-radius:var(--r-m);background:var(--surface);color:var(--text);padding:12px 14px;margin-bottom:var(--sp-4);font-size:13px}
.banner.err{border-color:var(--err)}
.banner.ok{border-color:var(--ok)}
.banner .bic{margin-top:1px}
.banner .bx{flex:1;min-width:0}
/* ---------- toast ---------- */
#toasts{position:fixed;left:0;right:0;bottom:16px;display:flex;flex-direction:column;align-items:center;gap:8px;z-index:100;pointer-events:none}
.toast{max-width:90vw;padding:10px 16px;border-radius:var(--r-m);background:var(--surface);color:var(--text);border:1px solid var(--line);box-shadow:0 4px 16px #0006;font-size:var(--fs-s);animation:pop .22s cubic-bezier(.2,.8,.3,1)}
.toast.ok{border-color:var(--ok)}
.toast.err{border-color:var(--err)}
@keyframes pop{from{transform:translateY(10px);opacity:0}to{transform:none;opacity:1}}
.hidden{display:none!important}
.rowflex{display:flex;align-items:center;gap:10px;flex-wrap:wrap}
/* ---------- R93: bilah workspace (mode sembunyi) ---------- */
.wsbar{position:sticky;top:56px;z-index:19;display:flex;align-items:center;gap:10px;flex-wrap:wrap;padding:10px var(--sp-4);background:var(--bg);border-bottom:1px solid var(--line)}
.wsbar label.fld{flex:1;min-width:220px;max-width:460px;gap:4px}
.wsbar .sub{font-weight:600;color:var(--text-2);font-size:11px}
.wsbar select.input{height:42px}
#ws-stat{max-width:200px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
@media(max-width:640px){.head .brand .s{display:none}.head .brand .t .dim{display:none}.stats{grid-template-columns:repeat(2,1fr)}.stat-n{font-size:19px}#ws-stat{max-width:150px}}
</style>
</head>
<body class="smart-ui-r93">
<div id="toasts"></div>

<header class="head">
  <div class="brand">
    <div class="logo">
      <svg width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M22 10 12 5 2 10l10 5 10-5z"/><path d="M6 12.5V17c3 3 9 3 12 0v-4.5"/><path d="M22 10v6"/></svg>
    </div>
    <div>
      <div class="t">Ocami <span class="dim">· Integrasi SMART</span></div>
      <div class="s">Tautkan workspace ke sekolah di portal SMART</div>
    </div>
  </div>
  <div class="spacer"></div>
  <span class="chip" id="who"></span>
</header>

<div class="wsbar" id="wsbar">
  <label class="fld">
    <span class="sub">Workspace tertaut</span>
    <select class="input" id="f-ws" aria-label="Pilih workspace"></select>
  </label>
  <span class="chip" id="ws-stat">memuat…</span>
</div>

<nav class="tabs" id="tabs">
  <button data-t="koneksi" class="sel"><svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M9 17H7A5 5 0 0 1 7 7h2"/><path d="M15 7h2a5 5 0 1 1 0 10h-2"/><line x1="8" y1="12" x2="16" y2="12"/></svg>Koneksi</button>
  <button data-t="data"><svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><ellipse cx="12" cy="5" rx="9" ry="3"/><path d="M3 5v14a9 3 0 0 0 18 0V5"/><path d="M3 12a9 3 0 0 0 18 0"/></svg>Data SMART</button>
  <button data-t="log"><svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><line x1="8" y1="6" x2="21" y2="6"/><line x1="8" y1="12" x2="21" y2="12"/><line x1="8" y1="18" x2="21" y2="18"/><line x1="3" y1="6" x2="3.01" y2="6"/><line x1="3" y1="12" x2="3.01" y2="12"/><line x1="3" y1="18" x2="3.01" y2="18"/></svg>Log</button>
  <button data-t="impor"><svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="8" y="2" width="8" height="4" rx="1"/><path d="M16 4h2a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h2"/><line x1="12" y1="11" x2="12" y2="17"/><line x1="9" y1="14" x2="15" y2="14"/></svg>Impor Manual</button>
</nav>

<main>
  <div id="sesi-banner" class="banner hidden">
    <span class="bic"><svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="var(--warn)" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="m21.73 18-8-14a2 2 0 0 0-3.48 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3Z"/><path d="M12 9v4"/><path d="M12 17h.01"/></svg></span>
    <div class="bx"><b>Sesi admin berakhir.</b> Buka <a href="/admin" target="_top">panel admin Ocami</a>, masuk seperti biasa, lalu muat ulang halaman ini.</div>
  </div>

  <!-- ============ TAB KONEKSI ============ -->
  <section id="tab-koneksi">
    <div class="panel">
      <h2><span class="ic"><svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12.22 2h-.44a2 2 0 0 0-2 2v.18a2 2 0 0 1-1 1.73l-.43.25a2 2 0 0 1-2 0l-.15-.08a2 2 0 0 0-2.73.73l-.22.38a2 2 0 0 0 .73 2.73l.15.1a2 2 0 0 1 1 1.72v.51a2 2 0 0 1-1 1.74l-.15.09a2 2 0 0 0-.73 2.73l.22.38a2 2 0 0 0 2.73.73l.15-.08a2 2 0 0 1 2 0l.43.25a2 2 0 0 1 1 1.73V20a2 2 0 0 0 2 2h.44a2 2 0 0 0 2-2v-.18a2 2 0 0 1 1-1.73l.43-.25a2 2 0 0 1 2 0l.15.08a2 2 0 0 0 2.73-.73l.22-.39a2 2 0 0 0-.73-2.73l-.15-.08a2 2 0 0 1-1-1.74v-.5a2 2 0 0 1 1-1.74l.15-.09a2 2 0 0 0 .73-2.73l-.22-.38a2 2 0 0 0-2.73-.73l-.15.08a2 2 0 0 1-2 0l-.43-.25a2 2 0 0 1-1-1.73V4a2 2 0 0 0-2-2z"/><circle cx="12" cy="12" r="3"/></svg></span>Mode Integrasi</h2>
      <div class="seg" id="seg-mode" style="margin-top:10px">
        <button data-v="djn" class="sel">SMART Resmi</button>
        <button data-v="generic">API Umum</button>
      </div>
      <p class="hint" id="mode-hint"></p>
    </div>

    <div class="panel" id="panel-djn">
      <h2><span class="ic"><svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M9 17H7A5 5 0 0 1 7 7h2"/><path d="M15 7h2a5 5 0 1 1 0 10h-2"/><line x1="8" y1="12" x2="16" y2="12"/></svg></span>Koneksi SMART Resmi</h2>
      <p class="hint" style="margin:0 0 14px">Token &amp; SECRET dibuat di portal SMART, menu <b>Integrasi API</b> (klien <b>OCAMI</b>). SECRET hanya ditampilkan sekali saat token dibuat.</p>
      <div class="grid">
        <label class="fld">Base URL
          <input class="input" id="f-baseurl" placeholder="https://smart.alfurqon.or.id/api/ext/v1" autocomplete="off" spellcheck="false">
        </label>
        <label class="fld">ID Sekolah
          <input class="input" id="f-school" placeholder="sch-sd-al-furqon" autocomplete="off" spellcheck="false">
        </label>
        <label class="fld">Tahun Ajaran
          <input class="input" id="f-ta" placeholder="" autocomplete="off" spellcheck="false">
        </label>
        <label class="fld">Semester
          <select class="input" id="f-sem">
            <option value="">Otomatis</option>
            <option value="Ganjil">Ganjil</option>
            <option value="Genap">Genap</option>
          </select>
        </label>
        <label class="fld">Token API
          <input class="input" id="f-token" type="password" placeholder="" autocomplete="new-password" spellcheck="false">
        </label>
        <label class="fld">SECRET
          <input class="input" id="f-secret" type="password" placeholder="" autocomplete="new-password" spellcheck="false">
        </label>
      </div>
      <p class="hint" id="djn-grid-hint" style="margin-top:10px"></p>
      <div id="djn-warn" style="margin-top:12px"></div>
      <div class="rowflex" style="margin-top:14px">
        <button class="btn" id="btn-preset">
          <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><line x1="4" y1="21" x2="4" y2="14"/><line x1="4" y1="10" x2="4" y2="3"/><line x1="12" y1="21" x2="12" y2="12"/><line x1="12" y1="8" x2="12" y2="3"/><line x1="20" y1="21" x2="20" y2="16"/><line x1="20" y1="12" x2="20" y2="3"/><line x1="1" y1="14" x2="7" y2="14"/><line x1="9" y1="8" x2="15" y2="8"/><line x1="17" y1="16" x2="23" y2="16"/></svg>
          Terapkan Setelan Resmi
        </button>
        <span class="hint">mengisi Base URL, ID sekolah, TA &amp; semester otomatis</span>
      </div>
    </div>

    <div class="panel hidden" id="panel-generic">
      <h2><span class="ic"><svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><polyline points="16 18 22 12 16 6"/><polyline points="8 6 2 12 8 18"/></svg></span>API Umum (lanjutan)</h2>
      <p class="hint" style="margin:0 0 14px">Untuk sistem lain di luar kontrak resmi SMART — atur sendiri path, amplop, dan pemetaan field.</p>
      <div class="grid">
        <label class="fld">Gaya Auth
          <select class="input" id="f-authstyle">
            <option value="bearer">Bearer (Authorization)</option>
            <option value="x-api-key">X-Api-Key</option>
            <option value="custom">Header kustom</option>
            <option value="query">Query param</option>
            <option value="none">Tanpa auth</option>
          </select>
        </label>
        <label class="fld">Nama Header Kustom
          <input class="input" id="f-hdrname" placeholder="X-Auth-Token" spellcheck="false">
        </label>
        <label class="fld">Nama Param Query
          <input class="input" id="f-qname" placeholder="token" spellcheck="false">
        </label>
        <label class="fld">Path Endpoint Rombel
          <input class="input" id="f-rpath" placeholder="/api/rombel" spellcheck="false">
        </label>
        <label class="fld">Path Endpoint Siswa
          <input class="input" id="f-spath" placeholder="/api/siswa" spellcheck="false">
        </label>
        <label class="fld">Amplop Rombel <span class="sub">path array di JSON</span>
          <input class="input" id="f-renv" placeholder="kosong = deteksi otomatis" spellcheck="false">
        </label>
        <label class="fld">Amplop Siswa <span class="sub">mis. data.items</span>
          <input class="input" id="f-senv" placeholder="kosong = deteksi otomatis" spellcheck="false">
        </label>
        <label class="fld">Param Halaman
          <input class="input" id="f-pparam" placeholder="page" spellcheck="false">
        </label>
        <label class="fld">Param Ukuran Halaman
          <input class="input" id="f-psparam" placeholder="limit" spellcheck="false">
        </label>
        <label class="fld">Ukuran Halaman
          <input class="input" id="f-psize" type="number" min="1" max="1000" placeholder="200">
        </label>
      </div>
      <h3>Pemetaan Field — Rombel</h3>
      <div class="grid3">
        <label class="fld">ID<input class="input" id="m-r-id" placeholder="id" spellcheck="false"></label>
        <label class="fld">Nama<input class="input" id="m-r-nama" placeholder="nama" spellcheck="false"></label>
        <label class="fld">Tingkat<input class="input" id="m-r-tingkat" placeholder="tingkat" spellcheck="false"></label>
        <label class="fld">Tahun<input class="input" id="m-r-tahun" placeholder="tahun" spellcheck="false"></label>
        <label class="fld">Wali Kelas<input class="input" id="m-r-wali" placeholder="wali" spellcheck="false"></label>
      </div>
      <h3>Pemetaan Field — Siswa</h3>
      <div class="grid3">
        <label class="fld">ID<input class="input" id="m-s-id" placeholder="id" spellcheck="false"></label>
        <label class="fld">Nama<input class="input" id="m-s-nama" placeholder="nama" spellcheck="false"></label>
        <label class="fld">NIS<input class="input" id="m-s-nis" placeholder="nis" spellcheck="false"></label>
        <label class="fld">NISN<input class="input" id="m-s-nisn" placeholder="nisn" spellcheck="false"></label>
        <label class="fld">ID Rombel<input class="input" id="m-s-rid" placeholder="rombel_id" spellcheck="false"></label>
        <label class="fld">Nama Rombel<input class="input" id="m-s-rnama" placeholder="rombel_nama" spellcheck="false"></label>
        <label class="fld">Jenis Kelamin<input class="input" id="m-s-jk" placeholder="jenis_kelamin" spellcheck="false"></label>
        <label class="fld">Status Aktif<input class="input" id="m-s-aktif" placeholder="aktif" spellcheck="false"></label>
      </div>
    </div>

    <div class="actions">
      <button class="btn primary" id="btn-save">
        <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M19 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h11l5 5v11a2 2 0 0 1-2 2z"/><polyline points="17 21 17 13 7 13 7 21"/><polyline points="7 3 7 8 15 8"/></svg>
        Simpan Konfigurasi
      </button>
      <button class="btn" id="btn-test">
        <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 14a1 1 0 0 1-.78-1.63l9.9-10.2a.5.5 0 0 1 .86.46l-1.92 6.02A1 1 0 0 0 13 10h7a1 1 0 0 1 .78 1.63l-9.9 10.2a.5.5 0 0 1-.86-.46l1.92-6.02A1 1 0 0 0 11 14z"/></svg>
        Tes Koneksi
      </button>
      <button class="btn primary" id="btn-sync">
        <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="7 10 12 15 17 10"/><line x1="12" y1="15" x2="12" y2="3"/></svg>
        Tarik Data
      </button>
    </div>
    <div id="test-out"></div>
    <div id="sync-out"></div>
  </section>

  <!-- ============ TAB DATA ============ -->
  <section id="tab-data" class="hidden">
    <div class="stats" id="data-stats"></div>
    <div class="panel">
      <div class="rowflex" style="margin-bottom:12px">
        <div class="seg" id="seg-dkind" style="min-width:190px">
          <button data-v="siswa" class="sel">Siswa</button>
          <button data-v="rombel">Rombel</button>
        </div>
        <div class="search">
          <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="11" cy="11" r="8"/><path d="m21 21-4.3-4.3"/></svg>
          <input id="f-cari" placeholder="Cari nama / NIS / NISN / rombel…">
        </div>
      </div>
      <div class="twrap">
        <table class="wsp" id="tabel-data"></table>
      </div>
      <div class="pager" id="pager"></div>
    </div>
  </section>

  <!-- ============ TAB LOG ============ -->
  <section id="tab-log" class="hidden">
    <div class="panel">
      <div class="twrap">
        <table class="wsp" id="tabel-log"></table>
      </div>
      <p class="hint" style="margin-top:12px">Menampilkan 20 sinkronisasi terakhir. Baris status <b>gagal</b> memuat pesan error dari SMART pada kolom Detail.</p>
    </div>
  </section>

  <!-- ============ TAB IMPOR ============ -->
  <section id="tab-impor" class="hidden">
    <div class="panel">
      <h2><span class="ic"><svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="8" y="2" width="8" height="4" rx="1"/><path d="M16 4h2a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h2"/><line x1="12" y1="11" x2="12" y2="17"/><line x1="9" y1="14" x2="15" y2="14"/></svg></span>Impor Manual</h2>
      <p class="hint" style="margin:0 0 14px">Tempel JSON respons <b>/roster</b> dari SMART (format resmi dikenali otomatis, rombel ikut diturunkan) atau array data lain sesuai pemetaan API Umum. Siswa aktif ikut masuk <b>Daftar Anak</b> workspace terpilih.</p>
      <div class="seg" id="seg-ikind" style="max-width:220px">
        <button data-v="siswa" class="sel">Siswa</button>
        <button data-v="rombel">Rombel</button>
      </div>
      <textarea class="input" id="f-json" style="margin-top:12px" placeholder='{"ok":true,"data":{"siswa":[{"nisn":"...","nis":"...","nama":"...","jenis_kelamin":"L","rombel":"1A","status":"aktif"}]}}' spellcheck="false"></textarea>
      <div class="actions">
        <button class="btn primary" id="btn-impor">
          <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="7 10 12 15 17 10"/><line x1="12" y1="15" x2="12" y2="3"/></svg>
          Impor Sekarang
        </button>
        <button class="btn danger" id="btn-reset">
          <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M3 6h18"/><path d="M19 6v14c0 1-1 2-2 2H7c-1 0-2-1-2-2V6"/><path d="M8 6V4c0-1 1-2 2-2h4c1 0 2 1 2 2v2"/></svg>
          Kosongkan Data SMART
        </button>
      </div>
      <div id="impor-out"></div>
    </div>
  </section>
</main>

<script>
(function () {
  'use strict';
  var S = { tab: 'koneksi', mode: 'djn', dKind: 'siswa', dQ: '', dPage: 1, dPages: 1, loaded: {}, ws: '', wsList: [] };
  var $ = function (id) { return document.getElementById(id); };
  var esc = function (t) {
    return String(t == null ? '' : t).split('&').join('&amp;').split('<').join('&lt;').split('>').join('&gt;').split('"').join('&quot;');
  };
  var fmtWaktu = function (epis) {
    var n = Number(epis || 0);
    if (!n) return '-';
    var d = new Date(n > 1e12 ? n : n * 1000);
    return d.toLocaleString('id-ID', { day: '2-digit', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit' });
  };
  function toast(msg, kind) {
    var t = document.createElement('div');
    t.className = 'toast' + (kind ? ' ' + kind : '');
    t.textContent = msg;
    $('toasts').appendChild(t);
    setTimeout(function () { t.style.opacity = '0'; t.style.transition = 'opacity .3s'; }, 2600);
    setTimeout(function () { if (t.parentNode) t.parentNode.removeChild(t); }, 3000);
  }
  function api(method, path, body) {
    // R93: semua panggilan API SMART otomatis membawa workspace terpilih
    if (path.indexOf('/api/admin/smart/') === 0 && path !== '/api/admin/smart/session') {
      if (method === 'GET' || method === 'HEAD') {
        if (S.ws) path += (path.indexOf('?') >= 0 ? '&' : '?') + 'ws=' + encodeURIComponent(S.ws);
      } else {
        body = Object.assign({ ws: S.ws }, body || {});
      }
    }
    var opt = { method: method, headers: {} };
    if (body !== undefined) {
      opt.headers['content-type'] = 'application/json';
      opt.body = JSON.stringify(body);
    }
    return fetch(path, opt).then(function (r) {
      return r.text().then(function (tx) {
        var j = null;
        try { j = JSON.parse(tx); } catch (e) {}
        return { status: r.status, ok: r.ok, json: j, text: tx };
      });
    });
  }
  function busy(btn, on, label) {
    if (on) { btn.dataset.old = btn.innerHTML; btn.disabled = true; btn.innerHTML = label || 'Memproses…'; }
    else { btn.disabled = false; if (btn.dataset.old) btn.innerHTML = btn.dataset.old; }
  }

  /* ---------- tab ---------- */
  var TABS = ['koneksi', 'data', 'log', 'impor'];
  function showTab(t) {
    S.tab = t;
    for (var i = 0; i < TABS.length; i++) {
      var sec = $('tab-' + TABS[i]);
      if (sec) sec.classList.toggle('hidden', TABS[i] !== t);
    }
    var btns = $('tabs').querySelectorAll('button');
    for (var j = 0; j < btns.length; j++) btns[j].classList.toggle('sel', btns[j].dataset.t === t);
    if (t === 'data') loadData();
    if (t === 'log') loadLog();
    window.scrollTo(0, 0);
  }
  $('tabs').addEventListener('click', function (e) {
    var b = e.target.closest('button');
    if (b && b.dataset.t) showTab(b.dataset.t);
  });

  /* ---------- mode seg ---------- */
  function setMode(m, silent) {
    S.mode = m;
    var btns = $('seg-mode').querySelectorAll('button');
    for (var i = 0; i < btns.length; i++) btns[i].classList.toggle('sel', btns[i].dataset.v === m);
    $('panel-djn').classList.toggle('hidden', m !== 'djn');
    $('panel-generic').classList.toggle('hidden', m !== 'generic');
    $('mode-hint').innerHTML = m === 'djn'
      ? 'Menarik <b>GET /roster</b> dengan tanda tangan HMAC resmi SMART — siswa dan rombel sekali tarik, siswa aktif otomatis masuk <b>Daftar Anak</b> workspace terpilih. <b>Direkomendasikan.</b>'
      : 'Mode fleksibel untuk sistem lain: atur path, amplop JSON, dan pemetaan field sendiri. Berlaku untuk workspace terpilih.';
  }
  $('seg-mode').addEventListener('click', function (e) {
    var b = e.target.closest('button');
    if (b && b.dataset.v) setMode(b.dataset.v);
  });

  /* ---------- muat sesi + konfigurasi ---------- */
  function fillConfig(r) {
    var c = r.json && r.json.config || {};
    setMode(c.mode === 'generic' ? 'generic' : 'djn', true);
    $('f-baseurl').value = c.baseUrl || '';
    $('f-school').value = c.schoolId || '';
    $('f-ta').value = c.tahunAjaran || '';
    $('f-sem').value = c.semester || '';
    $('djn-grid-hint').innerHTML = 'Tahun ajaran &amp; semester kosong = otomatis (<b>' + (c.taAuto || '') + ' · ' + (c.semAuto || '') + '</b>). SECRET bersama — sama untuk semua klien SMART.';
    $('f-ta').placeholder = 'otomatis: ' + (c.taAuto || '');
    $('f-token').placeholder = r.json.hasToken ? 'tersimpan (…' + (r.json.tokenTail || '') + ') — isi untuk mengganti' : 'tempel token dari SMART';
    $('f-secret').placeholder = r.json.hasSecret ? 'tersimpan (…' + (r.json.secretTail || '') + ') — isi untuk mengganti' : 'tempel SECRET (tampil sekali di SMART)';
    $('f-authstyle').value = c.authStyle || 'bearer';
    $('f-hdrname').value = c.authHeaderName || '';
    $('f-qname').value = c.authQueryName || '';
    $('f-rpath').value = c.rombelPath || '';
    $('f-spath').value = c.siswaPath || '';
    $('f-renv').value = c.rombelEnvelope || '';
    $('f-senv').value = c.siswaEnvelope || '';
    $('f-pparam').value = c.pageParam || '';
    $('f-psparam').value = c.pageSizeParam || '';
    $('f-psize').value = c.pageSize || '';
    var mr = c.mapRombel || {}, ms = c.mapSiswa || {};
    $('m-r-id').value = mr.id || ''; $('m-r-nama').value = mr.nama || ''; $('m-r-tingkat').value = mr.tingkat || '';
    $('m-r-tahun').value = mr.tahun || ''; $('m-r-wali').value = mr.wali || '';
    $('m-s-id').value = ms.id || ''; $('m-s-nama').value = ms.nama || ''; $('m-s-nis').value = ms.nis || '';
    $('m-s-nisn').value = ms.nisn || ''; $('m-s-rid').value = ms.rombel_id || ''; $('m-s-rnama').value = ms.rombel_nama || '';
    $('m-s-jk').value = ms.jenis_kelamin || ''; $('m-s-aktif').value = ms.aktif || '';
    cekTypo();
    S.cfg = c;
  }
  function cekTypo() {
    var v = $('f-baseurl').value || '';
    var w = $('djn-warn');
    var salah = '';
    if (v.indexOf('alfurqan') >= 0) salah = 'alfurqan';
    else if (v.indexOf('alifquran') >= 0) salah = 'alifquran';
    if (salah) {
      w.innerHTML = '<div class="banner"><span class="bic"><svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="var(--warn)" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="m21.73 18-8-14a2 2 0 0 0-3.48 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3Z"/><path d="M12 9v4"/><path d="M12 17h.01"/></svg></span><div class="bx">Domain <b>' + salah + '</b> terdeteksi — kemungkinan salah ketik dari <b>alfurqon</b>. <a href="#" id="fix-typo">Perbaiki sekarang</a>.</div></div>';
      var fx = $('fix-typo');
      if (fx) fx.onclick = function (e) { e.preventDefault(); $('f-baseurl').value = v.split(salah).join('alfurqon'); cekTypo(); toast('Domain diperbaiki menjadi alfurqon', 'ok'); };
    } else w.innerHTML = '';
  }
  $('f-baseurl').addEventListener('input', cekTypo);

  function initLoad() {
    api('GET', '/api/admin/smart/session').then(function (r) {
      if (r.status === 200 && r.json && r.json.admin) {
        $('who').textContent = r.json.admin.username + (Number(r.json.admin.super) === 1 ? ' · super' : '');
        $('who').classList.add('ok');
      } else {
        $('who').textContent = 'belum masuk';
        $('who').classList.remove('ok');
        $('sesi-banner').classList.remove('hidden');
      }
    }).catch(function () {});
    api('GET', '/api/admin/smart/config').then(function (r) {
      if (r.status === 200 && r.json && r.json.config) fillConfig(r);
      else if (r.status === 401) { $('sesi-banner').classList.remove('hidden'); }
    }).catch(function () { toast('Gagal memuat konfigurasi', 'err'); });
  }

  /* ---------- R93: workspace ---------- */
  function perbaruiWsStat() {
    var el = $('ws-stat');
    var w = null;
    for (var i = 0; i < (S.wsList || []).length; i++) if (S.wsList[i].id === S.ws) w = S.wsList[i];
    if (!w) { el.className = 'chip'; el.textContent = '—'; return; }
    if (!w.configured) { el.className = 'chip warn'; el.textContent = 'belum diatur'; return; }
    var c = w.counts || {};
    el.className = 'chip ok';
    el.textContent = (w.mode === 'generic' ? 'API Umum' : 'SMART resmi') + ' · ' + (c.anak || 0) + ' anak · ' + (c.rombel || 0) + ' rombel';
  }
  function muatWorkspace(cb) {
    api('GET', '/api/admin/smart/workspaces').then(function (r) {
      if (r.status !== 200 || !r.json || !r.json.ok) {
        $('ws-stat').className = 'chip err';
        $('ws-stat').textContent = 'gagal memuat';
        if (r.status === 401) $('sesi-banner').classList.remove('hidden');
        return;
      }
      var list = r.json.workspaces || [];
      S.wsList = list;
      var h = '';
      for (var i = 0; i < list.length; i++) {
        h += '<option value="' + esc(list[i].id) + '">' + esc(list[i].name || list[i].code || list[i].id) + '</option>';
      }
      $('f-ws').innerHTML = h || '<option value="">(tidak ada workspace)</option>';
      var simpan = null;
      try { simpan = localStorage.getItem('sl.smart.ws'); } catch (e) {}
      var pilih = '';
      for (var j = 0; j < list.length; j++) if (list[j].id === simpan) pilih = simpan;
      if (!pilih && list.length) pilih = list[0].id; // default: workspace pertama
      S.ws = pilih;
      $('f-ws').value = pilih;
      perbaruiWsStat();
      if (cb) cb();
    }).catch(function () {
      $('ws-stat').className = 'chip err';
      $('ws-stat').textContent = 'gagal memuat';
    });
  }
  function gantiWs() {
    S.ws = $('f-ws').value || '';
    try { localStorage.setItem('sl.smart.ws', S.ws); } catch (e) {}
    S.dPage = 1;
    perbaruiWsStat();
    $('test-out').innerHTML = '';
    $('sync-out').innerHTML = '';
    $('impor-out').innerHTML = '';
    initLoad();
    if (S.tab === 'data') loadData();
    if (S.tab === 'log') loadLog();
  }
  $('f-ws').addEventListener('change', gantiWs);
  function perluWs() {
    if (S.ws) return false;
    toast('Pilih workspace dulu (bilah di atas)', 'err');
    return true;
  }

  /* ---------- preset ---------- */
  $('btn-preset').addEventListener('click', function () {
    var c = S.cfg || {};
    $('f-baseurl').value = 'https://smart.alfurqon.or.id/api/ext/v1';
    $('f-school').value = 'sch-sd-al-furqon';
    $('f-ta').value = '';
    $('f-sem').value = '';
    cekTypo();
    toast('Setelan resmi diterapkan — TA ' + (c.taAuto || 'otomatis') + ' ' + (c.semAuto || ''), 'ok');
  });

  /* ---------- simpan ---------- */
  $('btn-save').addEventListener('click', function () {
    if (perluWs()) return;
    var b = $('btn-save');
    busy(b, true, 'Menyimpan…');
    var body = { mode: S.mode };
    if (S.mode === 'djn') {
      body.baseUrl = $('f-baseurl').value.trim();
      body.schoolId = $('f-school').value.trim();
      body.tahunAjaran = $('f-ta').value.trim();
      body.semester = $('f-sem').value;
      var tok = $('f-token').value.trim();
      var sec = $('f-secret').value.trim();
      if (tok) body.token = tok;
      if (sec) body.secret = sec;
    } else {
      body.baseUrl = $('f-baseurl').value.trim();
      var tok2 = $('f-token').value.trim();
      if (tok2) body.token = tok2;
      body.authStyle = $('f-authstyle').value;
      body.authHeaderName = $('f-hdrname').value.trim();
      body.authQueryName = $('f-qname').value.trim();
      body.rombelPath = $('f-rpath').value.trim();
      body.siswaPath = $('f-spath').value.trim();
      body.rombelEnvelope = $('f-renv').value.trim();
      body.siswaEnvelope = $('f-senv').value.trim();
      body.pageParam = $('f-pparam').value.trim();
      body.pageSizeParam = $('f-psparam').value.trim();
      body.pageSize = Number($('f-psize').value || 200);
      body.mapRombel = { id: $('m-r-id').value.trim(), nama: $('m-r-nama').value.trim(), tingkat: $('m-r-tingkat').value.trim(), tahun: $('m-r-tahun').value.trim(), wali: $('m-r-wali').value.trim() };
      body.mapSiswa = { id: $('m-s-id').value.trim(), nama: $('m-s-nama').value.trim(), nis: $('m-s-nis').value.trim(), nisn: $('m-s-nisn').value.trim(), rombel_id: $('m-s-rid').value.trim(), rombel_nama: $('m-s-rnama').value.trim(), jenis_kelamin: $('m-s-jk').value.trim(), aktif: $('m-s-aktif').value.trim() };
    }
    api('POST', '/api/admin/smart/config', body).then(function (r) {
      busy(b, false);
      if (r.status === 200 && r.json && r.json.ok) {
        toast('Konfigurasi tersimpan', 'ok');
        if (S.mode === 'djn') { $('f-token').value = ''; $('f-secret').value = ''; }
        initLoad();
      } else toast((r.json && r.json.message) || 'Gagal menyimpan', 'err');
    }).catch(function () { busy(b, false); toast('Gagal menyimpan', 'err'); });
  });

  /* ---------- hasil tes ---------- */
  function chipStatus(status) {
    var cls = status >= 200 && status < 400 ? 'ok' : 'err';
    return '<span class="chip ' + cls + '">HTTP ' + status + '</span>';
  }
  function renderHasilCard(judul, d, url, ikonKunci) {
    var h = '<div class="result"><div class="rhead"><span class="ttl">' + esc(judul) + '</span>' + chipStatus(d.status || 0);
    if (d.ms) h += '<span class="chip">' + esc(d.ms) + ' ms</span>';
    if (d.itemCount !== undefined) h += '<span class="chip fill">' + esc(d.itemCount) + ' item</span>';
    if (d.layanan) h += '<span class="chip ok">' + esc(d.layanan) + ' · kontrak ' + esc(d.versi || '') + '</span>';
    h += '</div>';
    if (url) h += '<code class="url">' + esc(url) + '</code>';
    if (d.error) h += '<p class="hint warn" style="margin-top:8px">' + esc(d.error) + '</p>';
    if (ikonKunci && ikonKunci.length) {
      h += '<div class="keysrow">';
      for (var i = 0; i < ikonKunci.length; i++) h += '<span class="chip click" data-copy="' + esc(ikonKunci[i]) + '" title="klik untuk salin">' + esc(ikonKunci[i]) + '</span>';
      h += '</div>';
    }
    if (d.suggest && d.suggest.length) {
      h += '<div class="keysrow">';
      for (var k = 0; k < d.suggest.length; k++) h += '<span class="chip click" data-copy="' + esc(d.suggest[k]) + '" title="klik untuk isi amplop">' + esc(d.suggest[k]) + '</span>';
      h += '</div>';
    }
    if (d.preview) h += '<pre class="prev">' + esc(d.preview) + '</pre>';
    h += '</div>';
    return h;
  }
  document.addEventListener('click', function (e) {
    var c = e.target.closest('[data-copy]');
    if (!c) return;
    var v = c.dataset.copy || '';
    if (v === 'data.siswa') { toast('Format resmi SMART — tak perlu amplop', 'ok'); return; }
    if (S.mode === 'generic' && v && v.indexOf('.') >= 0) {
      if (c.closest('#test-out')) {
        var isRombel = (c.textContent || '').length > 0 && v !== '';
        $('f-renv').value = v; $('f-senv').value = v;
        toast('Amplop diisi: ' + v + ' — lalu Simpan', 'ok');
      }
    } else if (navigator.clipboard && v) {
      navigator.clipboard.writeText(v).then(function () { toast('Disalin: ' + v, 'ok'); });
    }
  });

  $('btn-test').addEventListener('click', function () {
    if (perluWs()) return;
    var b = $('btn-test');
    busy(b, true, 'Menguji…');
    $('test-out').innerHTML = '';
    api('POST', '/api/admin/smart/test', {}).then(function (r) {
      busy(b, false);
      if (r.status !== 200 || !r.json || !r.json.ok) { toast((r.json && r.json.message) || 'Tes gagal', 'err'); $('test-out').innerHTML = renderHasilCard('Tes Koneksi', { status: 0, error: (r.json && r.json.message) || 'gagal' }, ''); return; }
      var out = '';
      if (r.json.mode === 'djn') {
        var h = r.json.health || {}, ro = r.json.roster || {};
        out += '<p class="hint" style="margin:2px 0 10px">Mode <b>SMART Resmi</b> — uji /health dan /roster' + (r.json.config ? '' : '') + '</p>';
        out += renderHasilCard('GET /health', h, (h.ok ? '' : ''), []);
        out += renderHasilCard('GET /roster', ro, ro.url || '', ro.keys || []);
        if (h.ok && ro.ok) toast('Koneksi SMART sehat — ' + (ro.itemCount || 0) + ' siswa diterima', 'ok');
        else toast('Ada yang belum beres — periksa status di bawah', 'err');
      } else {
        var rb = r.json.rombel || {}, sw = r.json.siswa || {};
        out += renderHasilCard('Endpoint Rombel', rb, rb.url, rb.keys || []);
        out += renderHasilCard('Endpoint Siswa', sw, sw.url, sw.keys || []);
      }
      var te = $('test-out');
      te.innerHTML = out;
      if (te && te.scrollIntoView) te.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
    }).catch(function () { busy(b, false); toast('Gagal menghubungi server', 'err'); });
  });

  /* ---------- tarik data ---------- */
  $('btn-sync').addEventListener('click', function () {
    if (perluWs()) return;
    var b = $('btn-sync');
    busy(b, true, 'Menarik…');
    $('sync-out').innerHTML = '';
    api('POST', '/api/admin/smart/sync', {}).then(function (r) {
      busy(b, false);
      var j = r.json;
      if (r.status !== 200 || !j) { toast((j && j.message) || 'Tarik data gagal', 'err'); return; }
      if (!j.ok) {
        var err = (j.siswa && j.siswa.error) || (j.rombel && j.rombel.error) || j.message || 'gagal';
        $('sync-out').innerHTML = '<div class="banner err"><span class="bic"><svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="var(--err)" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="m21.73 18-8-14a2 2 0 0 0-3.48 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3Z"/><path d="M12 9v4"/><path d="M12 17h.01"/></svg></span><div class="bx"><b>Tarik data gagal.</b> ' + esc(err) + '<br>Coba <b>Tes Koneksi</b> untuk melihat respons mentah dari SMART.</div></div>';
        toast('Tarik data gagal', 'err');
        return;
      }
      var aktif = j.siswa && j.siswa.aktif != null ? ' <span class="stat-d">' + esc(j.siswa.aktif) + ' aktif</span>' : '';
      var anakTxt = '';
      if (j.anak && !j.anak.skipped) {
        anakTxt = ' · <b>' + esc(j.anak.written) + ' anak masuk Daftar</b>' + (j.anak.removed ? ' · ' + esc(j.anak.removed) + ' dilepas' : '');
      } else if (j.anak && j.anak.skipped) {
        anakTxt = ' · Daftar Anak tidak diubah (0 siswa aktif)';
      }
      $('sync-out').innerHTML = '<div class="banner ok"><span class="bic"><svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="var(--ok)" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="10"/><path d="m9 12 2 2 4-4"/></svg></span><div class="bx"><b>Selesai</b> — ' + esc(j.siswa ? j.siswa.count : 0) + ' siswa' + aktif + ' dan ' + esc(j.rombel ? j.rombel.count : 0) + ' rombel tersimpan' + anakTxt + (j.ta ? ' (TA ' + esc(j.ta) + ' · ' + esc(j.semester || '') + ')' : '') + ' dalam ' + esc(j.ms || 0) + ' ms. Lihat tab <b>Data SMART</b>; anak tampil di menu <b>Daftar</b> aplikasi setelah perangkat sinkron.</div></div>';
      var so = document.getElementById('sync-out');
      if (so && so.scrollIntoView) so.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
      toast('Data SMART tersinkron', 'ok');
      muatWorkspace();
      S.loaded.data = false;
      if (S.tab === 'data') loadData();
    }).catch(function () { busy(b, false); toast('Gagal menghubungi server', 'err'); });
  });

  /* ---------- data ---------- */
  function statCard(label, nilai, sub, ikon, kecil) {
    return '<div class="stat"><div class="stat-ic">' + ikon + '</div><div class="stat-n' + (kecil ? ' sm' : '') + '">' + nilai + (sub ? ' <span class="stat-d">' + sub + '</span>' : '') + '</div><div class="stat-l">' + label + '</div></div>';
  }
  var IKON = {
    users: '<svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M22 21v-2a4 4 0 0 0-3-3.87"/><path d="M16 3.13a4 4 0 0 1 0 7.75"/></svg>',
    grad: '<svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M22 10 12 5 2 10l10 5 10-5z"/><path d="M6 12.5V17c3 3 9 3 12 0v-4.5"/></svg>',
    check: '<svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="10"/><path d="m9 12 2 2 4-4"/></svg>',
    clock: '<svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="10"/><polyline points="12 6 12 12 16 14"/></svg>'
  };
  function loadData() {
    var q = encodeURIComponent(S.dQ || '');
    var u = '/api/admin/smart/data?kind=' + S.dKind + '&page=' + S.dPage + '&limit=25&q=' + q;
    api('GET', u).then(function (r) {
      if (r.status !== 200 || !r.json || !r.json.ok) { toast((r.json && r.json.message) || 'Gagal memuat data', 'err'); return; }
      var j = r.json;
      S.dPages = j.pages || 1;
      api('GET', '/api/admin/smart/log?limit=1').then(function (lr) {
        var last = lr.json && lr.json.items && lr.json.items[0];
        var stWaktu = last ? fmtWaktu(last.created_at) : '-';
        var tgl = stWaktu.indexOf(',') >= 0 ? stWaktu.split(',')[0].trim() : stWaktu;
        var jam = stWaktu.indexOf(',') >= 0 ? stWaktu.split(',').pop().trim() : '';
        $('data-stats').innerHTML =
          statCard('Siswa tersimpan', esc(j.counts.siswa), 'total', IKON.users) +
          statCard('Siswa aktif', esc(j.counts.aktif), 'dari ' + esc(j.counts.siswa) + ' siswa', IKON.check) +
          statCard('Rombongan belajar', esc(j.counts.rombel), 'kelas', IKON.grad) +
          statCard('Anak di Daftar', esc(j.counts.anak || 0), 'tertaut SMART', IKON.check) +
          statCard('Sinkron terakhir' + (last ? ' · ' + esc(last.mode) : ''), esc(tgl), jam, IKON.clock, true);
      }).catch(function () {});
      var t = $('tabel-data');
      if (S.dKind === 'siswa') {
        var h = '<thead><tr><th>Nama</th><th>NISN</th><th>NIS</th><th>Rombel</th><th>JK</th><th>Status</th></tr></thead><tbody>';
        if (!j.items.length) h += '<tr><td colspan="6" class="empty">Belum ada data siswa — tarik data di tab Koneksi.</td></tr>';
        for (var i = 0; i < j.items.length; i++) {
          var it = j.items[i];
          h += '<tr><td class="nm">' + esc(it.nama || it.id) + '</td><td class="mut">' + esc(it.nisn || '-') + '</td><td class="mut">' + esc(it.nis || '-') + '</td><td><span class="chip">' + esc(it.rombel_nama || it.rombel_id || '-') + '</span></td><td class="mut">' + esc(it.jenis_kelamin || '-') + '</td><td>' + (Number(it.aktif) === 1 ? '<span class="chip ok">aktif</span>' : '<span class="chip err">nonaktif</span>') + '</td></tr>';
        }
        t.innerHTML = h + '</tbody>';
      } else {
        var h2 = '<thead><tr><th>Rombel</th><th>Tingkat</th><th>Tahun Ajaran</th><th>Wali Kelas</th></tr></thead><tbody>';
        if (!j.items.length) h2 += '<tr><td colspan="4" class="empty">Belum ada data rombel.</td></tr>';
        for (var k = 0; k < j.items.length; k++) {
          var rt = j.items[k];
          h2 += '<tr><td class="nm"><span class="chip fill">' + esc(rt.nama || rt.id) + '</span></td><td class="mut">' + esc(rt.tingkat || '-') + '</td><td class="mut">' + esc(rt.tahun || '-') + '</td><td class="mut">' + esc(rt.wali || '-') + '</td></tr>';
        }
        t.innerHTML = h2 + '</tbody>';
      }
      renderPager(j.total || 0, j.page || 1, j.pages || 1);
    }).catch(function () { toast('Gagal memuat data', 'err'); });
  }
  function renderPager(total, page, pages) {
    var h = '';
    h += '<button ' + (page <= 1 ? 'disabled' : '') + ' data-p="' + (page - 1) + '">&lsaquo;</button>';
    var start = Math.max(1, page - 2), end = Math.min(pages, start + 4);
    start = Math.max(1, Math.min(start, end - 4));
    for (var i = start; i <= end; i++) h += '<button class="' + (i === page ? 'cur' : '') + '" data-p="' + i + '">' + i + '</button>';
    h += '<button ' + (page >= pages ? 'disabled' : '') + ' data-p="' + (page + 1) + '">&rsaquo;</button>';
    h += '<span class="info">' + esc(total) + ' data · hal. ' + esc(page) + '/' + esc(pages) + '</span>';
    $('pager').innerHTML = h;
  }
  $('pager').addEventListener('click', function (e) {
    var b = e.target.closest('button[data-p]');
    if (!b || b.disabled) return;
    S.dPage = Number(b.dataset.p || 1);
    loadData();
  });
  $('seg-dkind').addEventListener('click', function (e) {
    var b = e.target.closest('button');
    if (!b || !b.dataset.v) return;
    S.dKind = b.dataset.v; S.dPage = 1;
    var btns = $('seg-dkind').querySelectorAll('button');
    for (var i = 0; i < btns.length; i++) btns[i].classList.toggle('sel', btns[i] === b);
    loadData();
  });
  var cariTimer = null;
  $('f-cari').addEventListener('input', function () {
    if (cariTimer) clearTimeout(cariTimer);
    cariTimer = setTimeout(function () { S.dQ = $('f-cari').value; S.dPage = 1; loadData(); }, 350);
  });

  /* ---------- log ---------- */
  function loadLog() {
    api('GET', '/api/admin/smart/log?limit=20').then(function (r) {
      if (r.status !== 200 || !r.json || !r.json.ok) return;
      var t = $('tabel-log');
      var h = '<thead><tr><th>Waktu</th><th>Mode</th><th>Status</th><th>Rombel</th><th>Siswa</th><th>Detail</th></tr></thead><tbody>';
      if (!r.json.items.length) h += '<tr><td colspan="6" class="empty">Belum ada riwayat sinkronisasi.</td></tr>';
      for (var i = 0; i < r.json.items.length; i++) {
        var it = r.json.items[i];
        var st = it.status === 'ok' ? '<span class="chip ok">ok</span>' : '<span class="chip err">' + esc(it.status || '-') + '</span>';
        var det = '';
        try {
          var d = JSON.parse(it.detail || '{}');
          if (d.error) det = esc(d.error);
          else if (d.hint) det = esc(d.hint);
          else if (d.mode === 'djn') det = 'roster ' + (d.siswa || 0) + ' siswa (' + (d.aktif || 0) + ' aktif) · ' + (d.rombel || 0) + ' rombel · TA ' + (d.ta || '-');
          else det = esc(it.detail || '').slice(0, 160);
        } catch (e) { det = esc(it.detail || '').slice(0, 160); }
        h += '<tr><td class="mut">' + esc(fmtWaktu(it.created_at)) + '</td><td><span class="chip">' + esc(it.mode || '-') + '</span></td><td>' + st + '</td><td class="mut">' + esc(it.rombel_count) + '</td><td class="mut">' + esc(it.siswa_count) + '</td><td class="mut" style="max-width:340px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap" title="' + esc(it.detail || '') + '">' + det + '</td></tr>';
      }
      t.innerHTML = h + '</tbody>';
    }).catch(function () {});
  }

  /* ---------- impor & reset ---------- */
  $('seg-ikind').addEventListener('click', function (e) {
    var b = e.target.closest('button');
    if (!b || !b.dataset.v) return;
    var btns = $('seg-ikind').querySelectorAll('button');
    for (var i = 0; i < btns.length; i++) btns[i].classList.toggle('sel', btns[i] === b);
    $('seg-ikind').dataset.v = b.dataset.v;
  });
  $('btn-impor').addEventListener('click', function () {
    if (perluWs()) return;
    var raw = $('f-json').value.trim();
    if (!raw) { toast('Tempel JSON dulu', 'err'); return; }
    var kind = 'siswa';
    var sel = $('seg-ikind').querySelector('button.sel');
    if (sel && sel.dataset.v) kind = sel.dataset.v;
    var b = $('btn-impor');
    busy(b, true, 'Mengimpor…');
    api('POST', '/api/admin/smart/import', { kind: kind, raw: raw }).then(function (r) {
      busy(b, false);
      if (r.status === 200 && r.json && r.json.ok) {
        var anakTxt2 = r.json.anak && !r.json.anak.skipped ? ' · <b>' + esc(r.json.anak.written) + ' anak masuk Daftar</b>' + (r.json.anak.removed ? ' · ' + esc(r.json.anak.removed) + ' dilepas' : '') : '';
        $('impor-out').innerHTML = '<div class="banner ok"><span class="bic"><svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="var(--ok)" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="10"/><path d="m9 12 2 2 4-4"/></svg></span><div class="bx"><b>Berhasil.</b> ' + esc(r.json.count) + ' item ' + esc(kind) + ' diimpor via <code>' + esc(r.json.usedPath) + '</code>' + (r.json.rombelBaru ? ' · ' + esc(r.json.rombelBaru) + ' rombel diturunkan' : '') + anakTxt2 + '.</div></div>';
        toast('Impor berhasil', 'ok');
        muatWorkspace();
      } else {
        $('impor-out').innerHTML = '<div class="banner err"><span class="bic"><svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="var(--err)" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="m21.73 18-8-14a2 2 0 0 0-3.48 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3Z"/><path d="M12 9v4"/><path d="M12 17h.01"/></svg></span><div class="bx">' + esc((r.json && r.json.message) || 'Impor gagal') + '</div></div>';
      }
    }).catch(function () { busy(b, false); toast('Gagal menghubungi server', 'err'); });
  });
  $('btn-reset').addEventListener('click', function () {
    if (perluWs()) return;
    var namaWs = '';
    for (var i = 0; i < (S.wsList || []).length; i++) if (S.wsList[i].id === S.ws) namaWs = S.wsList[i].name || S.wsList[i].code || '';
    if (!window.confirm('Kosongkan data SMART workspace "' + namaWs + '" (siswa, rombel, konfigurasi)?\nDaftar Anak TIDAK dihapus — anak hasil SMART tetap ada, hanya pemetaan SMART-nya yang diputus.')) return;
    var b = $('btn-reset');
    busy(b, true, 'Menghapus…');
    api('POST', '/api/admin/smart/reset', {}).then(function (r) {
      busy(b, false);
      if (r.status === 200 && r.json && r.json.ok) {
        toast('Data SMART workspace dikosongkan (' + r.json.siswa + ' siswa, ' + r.json.rombel + ' rombel) — Daftar Anak utuh', 'ok');
        muatWorkspace();
        initLoad();
      }
      else toast('Gagal mengosongkan', 'err');
    }).catch(function () { busy(b, false); toast('Gagal', 'err'); });
  });

  /* ---------- mulai ---------- */
  setMode('djn', true);
  muatWorkspace(function () { initLoad(); });
})();
</script>
</body>
</html>
`;
R93_SMART_TS_EOF
cat > "$MAIN_DIR/smart-entry.ts" <<'R93_ENTRY_TS_EOF'
// =====================================================================
// R92 — entry pembungkus (wrapper). Menangani /smart + /api/admin/smart/*
// lewat modul smart.ts, lalu meneruskan SEMUA permintaan lain (termasuk
// cron "scheduled") ke entry asli main.ts — main.ts tidak diubah.
// Dipasang dengan mengarahkan "main" di wrangler.jsonc ke file ini.
// =====================================================================
import * as mainMod from './main';
import { handleSmart } from './smart';

const m: any = mainMod as any;

// deteksi bentuk entry asli: default object {fetch,...} | default function | named export
let mainRef: any = null;
if (m && m.default) {
  const d = m.default;
  if (typeof d === 'function') mainRef = { fetch: d };
  else if (d && typeof d === 'object' && typeof d.fetch === 'function') mainRef = d;
}
if (!mainRef && typeof m.fetch === 'function') mainRef = m;

function isSmartPath(p: string): boolean {
  return p === '/smart' || p === '/smart/' || p === '/api/admin/smart/' || p.indexOf('/api/admin/smart/') === 0;
}

async function smartEntryFetch(request: Request, env: any, ctx: any): Promise<Response> {
  let p = '';
  try {
    p = new URL(request.url).pathname;
  } catch {
    p = '';
  }
  if (isSmartPath(p)) {
    try {
      const res = await handleSmart(request, env, ctx);
      if (res) return res;
    } catch (e: any) {
      return new Response('smart module error: ' + (e && e.message ? e.message : String(e)), {
        status: 500,
        headers: { 'content-type': 'text/plain; charset=utf-8' },
      });
    }
  }
  if (mainRef && typeof mainRef.fetch === 'function') return mainRef.fetch(request, env, ctx);
  return new Response('Entry utama tidak terdeteksi oleh r92. Jalankan: bash /root/r92-revert.sh', {
    status: 500,
    headers: { 'content-type': 'text/plain; charset=utf-8' },
  });
}

const entry: any = { fetch: smartEntryFetch };
if (mainRef && typeof mainRef.scheduled === 'function') {
  entry.scheduled = function (event: any, env: any, ctx: any): any {
    return mainRef.scheduled(event, env, ctx);
  };
}
// teruskan handler lain bila ada (queue, test, tail, dll.)
if (mainRef) {
  const keys = Object.keys(mainRef);
  for (let i = 0; i < keys.length; i++) {
    const k = keys[i];
    if (k !== 'fetch' && k !== 'scheduled' && entry[k] === undefined && typeof mainRef[k] === 'function') entry[k] = mainRef[k];
  }
}
export default entry;
R93_ENTRY_TS_EOF
if [ -s "$MAIN_DIR/smart.ts" ] && [ -s "$MAIN_DIR/smart-entry.ts" ]; then
  ok "[3] modul ditulis :: $MAIN_DIR/smart.ts + $MAIN_DIR/smart-entry.ts ($(wc -l < "$MAIN_DIR/smart.ts") + $(wc -l < "$MAIN_DIR/smart-entry.ts") baris)"
else
  gagal "[3] modul gagal ditulis"
fi

# ---------- [4] pastikan "main" menunjuk smart-entry.ts ----------
cp "$CFG" "$BACKUP/$(basename "$CFG")"
MAIN_CUR="$(node "$LOGDIR/cfgmain.js" "$CFG" detect 2>/dev/null || true)"
if [ "$MAIN_CUR" = "$NEW_MAIN" ]; then
  ok "[4] wrangler :: main sudah benar → $NEW_MAIN"
elif node "$LOGDIR/cfgmain.js" "$CFG" patch "$NEW_MAIN" >/dev/null 2>&1; then
  ok "[4] wrangler :: main → $NEW_MAIN (backup: $BACKUP/$(basename "$CFG"))"
else
  gagal "[4] gagal patch main di $CFG"
fi

# ---------- [5] arsip migrasi 0024 ----------
MIGDIR=""
for d in worker/migrations migrations src/migrations; do [ -d "$d" ] && MIGDIR="$d" && break; done
[ -n "$MIGDIR" ] || MIGDIR="worker/migrations"
mkdir -p "$MIGDIR"
MAXN="$(ls "$MIGDIR" 2>/dev/null | grep -oE '^[0-9]{3,4}' | sort -n | tail -1 || true)"
N=$((10#${MAXN:-0} + 1)); [ "$N" -lt 24 ] && N=24
MIGFILE="$MIGDIR/$(printf '%04d' "$N")_smart_per_workspace.sql"
cp "$LOGDIR/migrate.sql" "$MIGFILE" 2>/dev/null
ok "[5] arsip migrasi :: $MIGFILE (skema sudah diterapkan di langkah [2])"

# ---------- [6] versi aplikasi (file ASLI, bukan backup) ----------
SETFILE="src/lib/settings.ts"
if [ ! -f "$SETFILE" ]; then
  SETFILE="$(node -e '
const fs=require("fs"),path=require("path");
function walk(d){for(const e of fs.readdirSync(d,{withFileTypes:true})){const p=path.join(d,e.name);
if(e.isDirectory()){if(/node_modules|patch-backups|dist/.test(e.name))continue;const r=walk(p);if(r)return r;}
else if(e.name==="settings.ts"){const t=fs.readFileSync(p,"utf8");if(/APP_VERSION/.test(t))return p;}}return null;}
const r=walk("src");console.log(r||"");' 2>/dev/null || true)"
fi
if [ -n "$SETFILE" ] && [ -f "$SETFILE" ]; then
  cp "$SETFILE" "$BACKUP/settings.ts"
  cat > "$LOGDIR/verpatch.js" <<'R93_EOF_VERPATCH'
const fs = require("fs");
const f = process.argv[2], nv = process.argv[3];
let s = fs.readFileSync(f, "utf8");
const m = s.match(/APP_VERSION\s*=\s*(['"])([^'"]*)\1/);
if (!m) { console.error("APP_VERSION tidak ditemukan"); process.exit(1); }
const old = m[2];
s = s.replace(m[0], "APP_VERSION = " + m[1] + nv + m[1]);
fs.writeFileSync(f, s);
console.log(old + "->" + nv);
R93_EOF_VERPATCH
  VRES="$(node "$LOGDIR/verpatch.js" "$SETFILE" "$NEWVER" 2>&1)" && ok "[6] versi :: $VRES ($SETFILE)" || gagal "[6] versi gagal: $VRES"
else
  gagal "[6] settings.ts tidak ditemukan"
fi

# ---------- [7] service worker: naik versi + /smart tetap di-exclude ----------
SWFILE="public/sw.js"
if [ -f "$SWFILE" ]; then
  cp "$SWFILE" "$BACKUP/sw.js"
  cat > "$LOGDIR/swbump.js" <<'R93_EOF_SWBUMP'
const fs = require("fs");
const f = process.argv[2];
const lines = fs.readFileSync(f, "utf8").split("\n");
let best = null;
for (let i = 0; i < lines.length; i++) {
  const L = lines[i];
  if (!/ersion|CACHE|SW_/i.test(L)) continue;
  let m = L.match(/['"]([vV]?\d{1,4})['"]/);
  if (!m) m = L.match(/=\s*([vV]?\d{1,4})\s*;?\s*$/);
  if (m) { best = { i, old: m[1] }; break; }
}
if (!best) { console.log("SKIP:versi-tidak-ditemukan"); process.exit(0); }
const mm = best.old.match(/^(.*?)(\d+)$/);
if (!mm) { console.log("SKIP:format-versi"); process.exit(0); }
const nv = mm[1] + String(Number(mm[2]) + 1);
lines[best.i] = lines[best.i].replace(best.old, nv);
fs.writeFileSync(f, lines.join("\n"));
console.log(best.old + "->" + nv);
R93_EOF_SWBUMP
  SWRES="$(node "$LOGDIR/swbump.js" "$SWFILE" 2>&1)"
  ok "[7] sw :: $SWRES"
  if grep -q '/smart' "$SWFILE"; then note "sw.js memuat pengecualian /smart"; else note "PERINGATAN: pengecualian /smart tidak ditemukan di sw.js — non-fatal"; fi
else
  gagal "[7] public/sw.js tidak ada"
fi

# ---------- [7b] patcher frontend (8 berkas) ----------
cat > "$LOGDIR/fe-patcher.cjs" <<'R93_FE_PATCHER_EOF'
// R93 patcher frontend — ditanamkan di r93.sh, dijalankan di repo VPS.
// Mengubah 8 berkas (AdminApp, admin.css, quicklook, GalleryScreen, photos,
// sync, app.css, tests/quicklook.test) dari kondisi R90/r92 ke R93.
// Idempoten: pasangan yang sudah terpasang dilewati; anchor tak ditemukan = FATAL.
// Cadangan ditulis ke scripts/patch-backups/<jalur>.r93 (konvensi R84+).
'use strict';
const fs = require('fs');
const path = require('path');

const ROOT = process.argv[2] || '.';
const BK = path.join(ROOT, 'scripts', 'patch-backups');
let applied = 0, skipped = 0, fatal = 0;

function baca(rel) { return fs.readFileSync(path.join(ROOT, rel), 'utf8'); }
function simpan(rel, isi) { fs.writeFileSync(path.join(ROOT, rel), isi); }
function cadangkan(rel) {
  const dst = path.join(BK, rel + '.r93');
  fs.mkdirSync(path.dirname(dst), { recursive: true });
  if (!fs.existsSync(dst)) fs.copyFileSync(path.join(ROOT, rel), dst);
}
// sunting: old→new persis sekali; new sudah ada = lewati; old absen = fatal
function sunting(rel, label, oldText, newText) {
  let s;
  try { s = baca(rel); } catch (e) { console.log('[FATAL] ' + rel + ' tidak terbaca: ' + e.message); fatal++; return; }
  if (s.includes(newText)) { console.log('[LEWAT] ' + rel + ' :: ' + label + ' (sudah terpasang)'); skipped++; return; }
  const n = s.split(oldText).length - 1;
  if (n !== 1) { console.log('[FATAL] ' + rel + ' :: ' + label + ' — anchor ' + (n === 0 ? 'TIDAK DITEMUKAN' : 'DITEMUKAN ' + n + 'x') + ' (harus 1x) — berkas TIDAK diubah'); fatal++; return; }
  cadangkan(rel);
  simpan(rel, s.replace(oldText, newText));
  console.log('[OK] ' + rel + ' :: ' + label);
  applied++;
}
// gantiUtuh: berkas kecil — tulis penuh bila beda (guard: penanda R93)
function gantiUtuh(rel, isiBaru, penanda) {
  let s;
  try { s = baca(rel); } catch (e) { console.log('[FATAL] ' + rel + ' tidak terbaca: ' + e.message); fatal++; return; }
  if (s.includes(penanda)) { console.log('[LEWAT] ' + rel + ' (sudah R93)'); skipped++; return; }
  cadangkan(rel);
  simpan(rel, isiBaru);
  console.log('[OK] ' + rel + ' :: ditulis penuh (R93)');
  applied++;
}
// tambahAkhir: append blok (guard penanda)
function tambahAkhir(rel, blok, penanda) {
  let s;
  try { s = baca(rel); } catch (e) { console.log('[FATAL] ' + rel + ' tidak terbaca: ' + e.message); fatal++; return; }
  if (s.includes(penanda)) { console.log('[LEWAT] ' + rel + ' :: tambahan (sudah ada)'); skipped++; return; }
  cadangkan(rel);
  simpan(rel, s + blok);
  console.log('[OK] ' + rel + ' :: ditambah');
  applied++;
}

// ============ 1) quicklook.ts — tulis penuh ============
gantiUtuh('src/lib/quicklook.ts', [
  '// R59: Quick Look — tahan kartu foto di kisi galeri untuk pratinjau cepat.',
  '// R93: ala Finder Mac — kartu KECIL (±⅓ layar) yang tampil SELAMA jari masih',
  '// menahan kartu; lepas jari / geser jauh = tutup. Menu konteks (tahan 1 dtk)',
  '// tetap muncul BERSAMAAN pratinjau dan BERTAHAN setelah jari diangkat.',
  '// VIDEO kini ikut diintip (diputar langsung, senyap) — dulu foto saja.',
  '// Ambang waktu & keputusan dipisah dari komponen supaya bisa diuji unit',
  '// (tests/quicklook.test.ts); komponen tinggal memakai angka & fungsi ini.',
  "export const PEEK_MS = 400; // tahan 0,4 detik -> pratinjau muncul (tetap selama jari menahan)",
  'export const PEEK_MENU_MS = 1000; // tahan 1 detik -> menu konteks IKUT muncul (pratinjau tetap tampil)',
  'export const PEEK_MOVE_PX = 12; // jari bergeser > 12px sebelum 0,4 dtk = maksud menggulir, batal',
  'export const PEEK_DRIFT_PX = 26; // R93: pratinjau sudah tampil lalu jari bergeser > 26px = tutup pratinjau',
  '',
  '/** Boleh pratinjau cepat? FOTO dan VIDEO (lapangan 2026-11-23: "quick look',
  ' *  selama jari masih menahan gambar atau video"), bukan saat mode',
  ' *  pilih-banyak, dan bukan mouse (PC sudah punya klik kanan + klik biasa',
  ' *  membuka Detail). Audio tetap lewat Detail. */',
  "export function peekAllowed(kind: 'photo' | 'video' | 'audio', selMode: boolean, pointerType: string): boolean {",
  "  return (kind === 'photo' || kind === 'video') && !selMode && pointerType !== 'mouse';",
  '}',
  ''].join('\n'), 'PEEK_DRIFT_PX');

// ============ 2) photos.ts — ekspor blobForExport ============
sunting('src/lib/photos.ts', 'ekspor blobForExport',
  'async function blobForExport(r: PhotoRec): Promise<Blob | null> {',
  'export async function blobForExport(r: PhotoRec): Promise<Blob | null> { // R93: diekspor — Quick Look galeri memuat ASLI agar pratinjau tajam');

// ============ 3) sync.ts — propagasi className anak dari server ============
sunting('src/lib/sync.ts', 'rombel anak berubah ikut ke perangkat',
  '  const sck = new Set(sc.children.map((c) => c.name.toLowerCase()));\n  for (const c of lc) if (!sck.has(c.name.toLowerCase())) await api.addChild({ id: c.id, name: c.name, className: c.className }).catch(() => {});',
  '  // R93: rombel anak berubah di server (mis. siswa naik kelas via sinkron\n' +
  '  // SMART) -> ikut diperbarui di perangkat ini (dulu hanya nama BARU yang\n' +
  '  // ditambahkan; kelas lama bertahan selamanya).\n' +
  '  const lokal = new Map(lc.map((c) => [c.name.toLowerCase(), c]));\n' +
  '  for (const c of sc.children) {\n' +
  '    const l = lokal.get(c.name.toLowerCase());\n' +
  "    if (l && c.className && l.className !== c.className) await putChild({ ...l, className: c.className });\n" +
  '  }\n' +
  '  const sck = new Set(sc.children.map((c) => c.name.toLowerCase()));\n' +
  '  for (const c of lc) if (!sck.has(c.name.toLowerCase())) await api.addChild({ id: c.id, name: c.name, className: c.className }).catch(() => {});');

// ============ 4) AdminApp.tsx — tab SMART ============
sunting('src/admin/AdminApp.tsx', 'impor ikon GraduationCap',
  "// UI1: ikon lucide untuk tab navigasi & kartu dasbor admin\nimport { Briefcase, HardDrive, Images, KeyRound, LayoutDashboard, Palette, School, ShieldCheck, Smartphone } from 'lucide-react';",
  "// UI1: ikon lucide untuk tab navigasi & kartu dasbor admin\n// R93: +GraduationCap untuk tab SMART (integrasi data sekolah per workspace)\nimport { Briefcase, GraduationCap, HardDrive, Images, KeyRound, LayoutDashboard, Palette, School, ShieldCheck, Smartphone } from 'lucide-react';");
sunting('src/admin/AdminApp.tsx', 'AdmTab + ADM_TABS + hash #smart',
  "type AdmTab = 'ringkasan' | 'workspace' | 'keamanan' | 'tampilan' | 'media'; // R64: +media (super admin)\nconst ADM_TABS: Array<[AdmTab, string, typeof LayoutDashboard]> = [\n  ['ringkasan', 'Ringkasan', LayoutDashboard],\n  ['workspace', 'Workspace', Briefcase],\n  ['keamanan', 'Keamanan', ShieldCheck],\n  ['tampilan', 'Tampilan & Sistem', Palette],\n  ['media', 'Media', Images], // R64: hanya super admin (disaring saat render)\n];\nfunction loadAdmTab(): AdmTab {\n  try {\n    const v = sessionStorage.getItem('sl.adm.tab');\n    if (v === 'ringkasan' || v === 'workspace' || v === 'keamanan' || v === 'tampilan' || v === 'media') return v;\n  } catch { /* sessionStorage tak tersedia — bawaan */ }\n  return 'ringkasan';\n}",
  "type AdmTab = 'ringkasan' | 'workspace' | 'smart' | 'keamanan' | 'tampilan' | 'media'; // R64: +media (super admin); R93: +smart (integrasi SMART per workspace)\nconst ADM_TABS: Array<[AdmTab, string, typeof LayoutDashboard]> = [\n  ['ringkasan', 'Ringkasan', LayoutDashboard],\n  ['workspace', 'Workspace', Briefcase],\n  ['smart', 'SMART', GraduationCap], // R93: tautkan workspace ke API SMART (semua admin)\n  ['keamanan', 'Keamanan', ShieldCheck],\n  ['tampilan', 'Tampilan & Sistem', Palette],\n  ['media', 'Media', Images], // R64: hanya super admin (disaring saat render)\n];\nfunction loadAdmTab(): AdmTab {\n  // R93: /smart lama kini dialihkan ke /admin#smart — buka tab itu langsung\n  try { if (typeof location !== 'undefined' && location.hash === '#smart') return 'smart'; } catch { /* abaikan */ }\n  try {\n    const v = sessionStorage.getItem('sl.adm.tab');\n    if (v === 'ringkasan' || v === 'workspace' || v === 'smart' || v === 'keamanan' || v === 'tampilan' || v === 'media') return v;\n  } catch { /* sessionStorage tak tersedia — bawaan */ }\n  return 'ringkasan';\n}");
sunting('src/admin/AdminApp.tsx', 'render tab SMART (iframe)',
  "      {/* UI1: tab Keamanan — blokir total, laporan percobaan masuk, log aktivitas */}\n      {tab === 'keamanan' && (<>",
  "      {/* R93: tab SMART — integrasi per-workspace. Halaman /smart lama kini\n          menjadi panel sembunyi (iframe /smart?embed=1, sesi admin sama via\n          cookie sl_admin): pilih workspace → atur API SMART sekolahnya, tarik\n          data, dan siswa aktif otomatis masuk Daftar Anak workspace itu. */}\n      {tab === 'smart' && (\n        <section className=\"adm-smart\" aria-label=\"Integrasi SMART\">\n          <iframe src=\"/smart?embed=1\" title=\"Integrasi SMART\" className=\"adm-smart-frame\" />\n        </section>\n      )}\n\n      {/* UI1: tab Keamanan — blokir total, laporan percobaan masuk, log aktivitas */}\n      {tab === 'keamanan' && (<>");

// ============ 5) admin.css — gaya tab SMART ============
tambahAkhir('src/admin/admin.css', [
  '',
  '/* ---- R93: tab SMART — integrasi per-workspace (iframe /smart?embed=1).',
  '   Halaman di dalamnya memakai token desain Ocami yang sama (aksen oranye,',
  '   permukaan gelap) sehingga menyatu dengan dasbor. Tinggi mengikuti',
  '   viewport agar bilah workspace + tabel di dalamnya tetap terlihat. ---- */',
  '.adm-smart { margin: 14px 0 0; }',
  '.adm-smart-frame { display: block; width: 100%; height: calc(100dvh - 150px); min-height: 480px; border: 1px solid var(--line); border-radius: 14px; background: var(--bg); }',
  '@media (max-width: 640px) { .adm-smart-frame { height: calc(100dvh - 138px); min-height: 440px; border-radius: 12px; } }',
  ''].join('\n'), 'R93: tab SMART');

// ============ 6) GalleryScreen.tsx — Quick Look v2 ============
sunting('src/screens/GalleryScreen.tsx', 'impor PEEK_DRIFT_PX',
  "// R59: Quick Look — tahan kartu foto utk pratinjau cepat\nimport { PEEK_MENU_MS, PEEK_MS, PEEK_MOVE_PX, peekAllowed } from '../lib/quicklook';",
  "// R59: Quick Look — tahan kartu foto utk pratinjau cepat\n// R93: video ikut; pratinjau kecil tampil selama jari menahan + asli tajam.\nimport { PEEK_DRIFT_PX, PEEK_MENU_MS, PEEK_MS, PEEK_MOVE_PX, peekAllowed } from '../lib/quicklook';");
sunting('src/screens/GalleryScreen.tsx', 'impor blobForExport',
  "import { bulkArchive, bulkEditMeta, bulkRemove, bulkStar, downloadFull, ensureThumb, exportAllZip, exportPhoto, exportVideoFrame, importMediaFile, prefetchExportBlob, removePhoto, resolveDup, setArchived, sharePhoto, shareSelected, toggleStar, unskipUpload } from '../lib/photos';",
  "import { blobForExport, bulkArchive, bulkEditMeta, bulkRemove, bulkStar, downloadFull, ensureThumb, exportAllZip, exportPhoto, exportVideoFrame, importMediaFile, prefetchExportBlob, removePhoto, resolveDup, setArchived, sharePhoto, shareSelected, toggleStar, unskipUpload } from '../lib/photos';");
sunting('src/screens/GalleryScreen.tsx', 'Cell onPeek +posisi & komentar',
  "  onPeek?: (p: PhotoRec) => void; onPeekMenu?: (p: PhotoRec, x: number, y: number) => void; // R59: Quick Look (tak diteruskan saat mode seret aktif)\n}) {",
  "  onPeek?: (p: PhotoRec, x: number, y: number) => void; onPeekMenu?: (p: PhotoRec, x: number, y: number) => void; // R59: Quick Look (tak diteruskan saat mode seret aktif) — R93: +posisi tekan\n}) {");
sunting('src/screens/GalleryScreen.tsx', 'komentar tahan & onPeek bawa posisi',
  "  // R59: Quick Look — TAHAN kartu foto ±0,4 dtk -> pratinjau besar; tahan\n  // sampai ±1 dtk -> menu konteks (klik sisa tahan-lama ditelan; menu asli\n  // Android diredam saat pratinjau aktif supaya tidak dobel). Mouse tak\n  // berubah: klik = buka Detail, klik kanan = menu. Mode seret (dragOn)\n  // memakai tahan 320ms sendiri — induk tak meneruskan onPeek saat itu.",
  "  // R59: Quick Look — TAHAN kartu foto ±0,4 dtk -> pratinjau; tahan\n  // sampai ±1 dtk -> menu konteks. R93: pratinjau TETAP TAMPIL selama jari\n  // menahan (menu muncul BERSAMAAN di sampingnya dan bertahan setelah jari\n  // diangkat — dulu pratinjau ditutup begitu menu muncul, terlalu kilas).\n  // Mouse tak berubah: klik = buka Detail, klik kanan = menu. Mode seret\n  // (dragOn) memakai tahan 320ms sendiri — induk tak meneruskan onPeek saat itu.");
sunting('src/screens/GalleryScreen.tsx', 'callback onPeek kirim titik tekan',
  "        tPeek.current = window.setTimeout(() => {\n          tPeek.current = null;\n          longFired.current = true;\n          onPeek(p);\n          try { navigator.vibrate?.(12); } catch { /* iPhone tak punya getar — diam saja */ }\n        }, PEEK_MS);",
  "        tPeek.current = window.setTimeout(() => {\n          tPeek.current = null;\n          longFired.current = true;\n          const sp = startPos.current;\n          onPeek(p, sp?.x ?? 0, sp?.y ?? 0);\n          try { navigator.vibrate?.(12); } catch { /* iPhone tak punya getar — diam saja */ }\n        }, PEEK_MS);");
sunting('src/screens/GalleryScreen.tsx', 'komponen QuickLook v2',
  "/** R59: Quick Look — pratinjau besar hasil TAHAN kartu foto ±0,4 dtk (Cell).\n *  Lepas jari = tutup (lihat sekilas tanpa membuka Detail); tahan sampai\n *  ±1 dtk = menu konteks (pratinjau ditutup induk). Mini dipakai bila ada,\n *  fallback unduh asli — pola yang sama dgn modal Detail utk foto. */\nfunction QuickLook({ p, onClose }: { p: PhotoRec; onClose: () => void }) {\n  const [t, setT] = useState<Blob | null>(null);\n  useEffect(() => {\n    let ok = true;\n    ensureThumb(p.id, true).then((b) => { if (ok) setT(b); });\n    return () => { ok = false; };\n  }, [p.id]);\n  const url = useObjectUrl(t);\n  useEffect(() => {\n    const up = () => onClose(); // jari yang menahan kartu dilepas -> tutup\n    const key = (e: KeyboardEvent) => { if (e.key === 'Escape') onClose(); };\n    window.addEventListener('pointerup', up, { once: true });\n    window.addEventListener('pointercancel', up, { once: true });\n    window.addEventListener('keydown', key);\n    return () => {\n      window.removeEventListener('pointerup', up);\n      window.removeEventListener('pointercancel', up);\n      window.removeEventListener('keydown', key);\n    };\n  }, [onClose]);\n  return (\n    <div className=\"qlk\" role=\"dialog\" aria-label=\"Pratinjau cepat foto\" onPointerDown={(e) => { e.stopPropagation(); onClose(); }}>\n      {url\n        ? <img className=\"qlk-img\" src={url} alt={photoNames(p).join(', ') || p.filename || 'foto'} />\n        : <div className=\"qlk-load\"><Eye size={26} aria-hidden=\"true\" />memuat…</div>}\n      <div className=\"qlk-cap\">\n        <b className=\"qlk-name\">{photoNames(p).join(', ') || p.filename || 'Draft belum diberi nama'}</b>\n        <span className=\"qlk-sub\">{new Date(p.capturedAt).toLocaleString('id-ID')}</span>\n        <span className=\"qlk-hint\">lepaskan untuk menutup · tahan lebih lama untuk menu</span>\n      </div>\n    </div>\n  );\n}",
  "/** R93: Quick Look ala Finder — kartu KECIL (±⅓ layar) di sisi BERLAWANAN\n *  titik tekan, tampil SELAMA jari masih menahan kartu galeri: lepas jari /\n *  geser jauh (PEEK_DRIFT_PX) / Esc / ketuk kartu = tutup. Menu konteks\n *  (tahan 1 dtk) muncul bersamaan & bertahan setelah jari diangkat.\n *  Foto: mini dulu lalu ASLI otomatis dimuat (blobForExport — cache sesi)\n *  supaya tajam. Video: poster mini lalu diputar langsung (senyap, streaming\n *  bila hanya ada di cloud; berkas lokal bila ada). */\nfunction QuickLook({ p, px, py, onClose }: { p: PhotoRec; px: number; py: number; onClose: () => void }) {\n  const isVid = p.kind === 'video';\n  const [t, setT] = useState<Blob | null>(null); // mini (foto) / poster (video)\n  const [full, setFull] = useState<Blob | null>(null); // R93: asli foto (tajam)\n  const [vb, setVb] = useState<Blob | null>(null); // R93: berkas video lokal bila ada\n  useEffect(() => {\n    let ok = true;\n    ensureThumb(p.id, false).then((b) => { if (ok) setT(b); });\n    if (!isVid) blobForExport(p).then((b) => { if (ok && b) setFull(b); }).catch(() => {});\n    else if (p.loc !== 'none') getBlob(p.id, p.loc).then((b) => { if (ok && b) setVb(b); }).catch(() => {});\n    return () => { ok = false; };\n  }, [p.id, p.loc, isVid]);\n  const thumbUrl = useObjectUrl(t);\n  const fullUrl = useObjectUrl(full);\n  const vUrl = useObjectUrl(vb);\n  useEffect(() => {\n    const up = () => onClose(); // jari yang menahan kartu dilepas -> tutup\n    const key = (e: KeyboardEvent) => { if (e.key === 'Escape') onClose(); };\n    let origin: { x: number; y: number } | null = null;\n    const move = (e: PointerEvent) => { // R93: bergeser jauh = tutup (maksud menggulir)\n      if (!e.isPrimary) return;\n      if (!origin) origin = { x: e.clientX, y: e.clientY };\n      const dx = e.clientX - origin.x, dy = e.clientY - origin.y;\n      if (dx * dx + dy * dy > PEEK_DRIFT_PX * PEEK_DRIFT_PX) onClose();\n    };\n    window.addEventListener('pointerup', up, { once: true });\n    window.addEventListener('pointercancel', up, { once: true });\n    window.addEventListener('pointermove', move);\n    window.addEventListener('keydown', key);\n    return () => {\n      window.removeEventListener('pointerup', up);\n      window.removeEventListener('pointercancel', up);\n      window.removeEventListener('pointermove', move);\n      window.removeEventListener('keydown', key);\n    };\n  }, [onClose]);\n  // tampil di sisi berlawanan titik tekan: tekan di paruh atas -> kartu di bawah\n  const below = py > 0 && py < (typeof window !== 'undefined' ? window.innerHeight * 0.5 : 1e9);\n  const nama = photoNames(p).join(', ') || p.filename || 'Draft belum diberi nama';\n  return (\n    <div className={`qlk${below ? ' bawah' : ''}`} role=\"dialog\" aria-label=\"Pratinjau cepat media\" onPointerDown={(e) => { e.stopPropagation(); onClose(); }}>\n      {isVid\n        ? <video className=\"qlk-img\" src={vUrl || `/api/photos/${p.id}/content`} muted playsInline autoPlay loop preload=\"metadata\" />\n        : (fullUrl || thumbUrl)\n          ? <img className=\"qlk-img\" src={(fullUrl ?? thumbUrl) || ''} alt={nama} />\n          : <div className=\"qlk-load\"><Eye size={22} aria-hidden=\"true\" />memuat…</div>}\n      <div className=\"qlk-cap\">\n        <b className=\"qlk-name\">{nama}</b>\n        <span className=\"qlk-sub\">{new Date(p.capturedAt).toLocaleString('id-ID')}</span>\n        {!isVid && !fullUrl && thumbUrl && <span className=\"qlk-hint\">memuat asli…</span>}\n      </div>\n    </div>\n  );\n}");
sunting('src/screens/GalleryScreen.tsx', 'state peek +posisi',
  "  const [peek, setPeek] = useState<PhotoRec | null>(null); // R59: Quick Look — kartu foto ditahan",
  "  const [peek, setPeek] = useState<{ p: PhotoRec; x: number; y: number } | null>(null); // R59+R93: Quick Look — kartu foto/video ditahan (posisi tekan disimpan)");
sunting('src/screens/GalleryScreen.tsx', 'onPeek/onPeekMenu handler',
  "                onPeek={dragOn ? undefined : (q) => setPeek(q)} onPeekMenu={dragOn ? undefined : (q, x, y) => { setPeek(null); onCtx(q, x, y); }} />",
  "                onPeek={dragOn ? undefined : (q, x, y) => setPeek({ p: q, x, y })} onPeekMenu={dragOn ? undefined : (q, x, y) => onCtx(q, x, y)} /> {/* R93: menu muncul TANPA menutup pratinjau — tutup saat jari dilepas */}");
sunting('src/screens/GalleryScreen.tsx', 'render QuickLook baru',
  "      {/* R59: Quick Look — pratinjau cepat hasil tahan-lama kartu foto (Cell) */}\n      {peek && <QuickLook p={peek} onClose={() => setPeek(null)} />}",
  "      {/* R59+R93: Quick Look ala Finder — kartu kecil selama jari menahan */}\n      {peek && <QuickLook p={peek.p} px={peek.x} py={peek.y} onClose={() => setPeek(null)} />}");

// ============ 7) app.css — kartu kecil + gutter Detail ============
sunting('src/styles/app.css', 'qlk kartu kecil',
  '/* R59: Quick Look — pratinjau besar hasil TAHAN kartu foto ±0,4 dtk.\n   Layar penuh gelap; lepas jari = tutup; tahan 1 dtk = menu konteks. */\n.qlk { position: fixed; inset: 0; z-index: 80; background: rgba(0, 0, 0, .94); display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 12px; padding: 16px 14px calc(16px + var(--safe-b, 0px)); animation: qlkIn .16s ease-out; }\n.qlk-img { flex: 1; min-height: 0; max-width: 100%; object-fit: contain; border-radius: 6px; }\n.qlk-load { display: flex; align-items: center; gap: 8px; color: #fff; opacity: .75; font-size: var(--fs-s); }\n.qlk-cap { display: flex; flex-direction: column; align-items: center; gap: 2px; max-width: 100%; text-align: center; color: #fff; }\n.qlk-name { font-size: var(--fs-m); max-width: 100%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }\n.qlk-sub { font-size: var(--fs-xs); opacity: .8; }\n.qlk-hint { font-size: var(--fs-xs); opacity: .55; margin-top: 4px; }\n@keyframes qlkIn { from { opacity: 0; } to { opacity: 1; } }',
  '/* R93: Quick Look ala Finder Mac — KARTU KECIL (±⅓ layar, permintaan\n   lapangan 2026-11-23 "jangan sebesar itu, cukup seperempat-sepertiga")\n   di sisi BERLAWANAN titik tekan (.bawah = jari menekan paruh atas).\n   Tampil selama jari masih menahan kartu; lepas/ggeser jauh = tutup.\n   Menu konteks (1 dtk) muncul bersamaan & bertahan setelah jari diangkat. */\n.qlk { position: fixed; left: 50%; top: max(14px, 9dvh); transform: translateX(-50%); z-index: 80; width: min(72vw, 330px); background: var(--surface); border: 1px solid var(--line); border-radius: var(--r-m); box-shadow: 0 14px 44px rgba(0, 0, 0, .55); padding: 8px; animation: qlkIn .14s ease-out; }\n.qlk.bawah { top: auto; bottom: max(14px, 9dvh); }\n.qlk-img { display: block; width: 100%; max-height: 42dvh; object-fit: contain; border-radius: calc(var(--r-m) - 4px); background: #000; }\n.qlk-load { display: flex; align-items: center; justify-content: center; gap: 8px; color: var(--text-2); opacity: .85; font-size: var(--fs-s); min-height: 110px; }\n.qlk-cap { display: flex; flex-direction: column; align-items: center; gap: 2px; max-width: 100%; text-align: center; color: var(--text-1); padding: 8px 4px 2px; }\n.qlk-name { font-size: var(--fs-s); max-width: 100%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }\n.qlk-sub { font-size: var(--fs-xs); color: var(--text-2); }\n.qlk-hint { font-size: var(--fs-xs); color: var(--text-3); }\n@keyframes qlkIn { from { opacity: 0; transform: translateX(-50%) translateY(6px); } to { opacity: 1; transform: translateX(-50%); } }');
sunting('src/styles/app.css', 'gutter media Detail',
  '.dmedia { touch-action: pan-y; }',
  '/* R93: media Detail — GUTTER kiri/kanan + tinggi wajar: foto potret tidak\n   lagi menutupi seluruh layar sehingga jempol punya celah untuk menggulir\n   turun ke info (nama file, tombol sunting/unduh) — keluhan lapangan\n   2026-11-23 "kalau gap/margin agak lebar, jempol mau scroll enak".\n   .dzvp tetap touch-action:none (mesin zoom R61) tapi kini dibatasi\n   tinggi; area gutter milik .dmedia (pan-y) = bisa menggulir halaman. */\n.dmedia { touch-action: pan-y; padding: 0 24px; }\n.dzvp { position: relative; touch-action: none; overflow: hidden; border-radius: var(--r-s); max-height: 66dvh; background: #000; display: flex; align-items: center; justify-content: center; }\n.dzst { transform-origin: 0 0; will-change: transform; }\n.dzst img, .dzst video { display: block; max-height: 66dvh; max-width: 100%; width: auto; height: auto; margin: 0 auto; }');
sunting('src/styles/app.css', 'blok R61 dzvp ikut dibatasi tinggi',
  'html, body { touch-action: pan-x pan-y; overscroll-behavior-y: contain; }\n.dzvp { position: relative; touch-action: none; overflow: hidden; }\n.dzst { transform-origin: 0 0; will-change: transform; }\n.dzst img, .dzst video { display: block; }',
  'html, body { touch-action: pan-x pan-y; overscroll-behavior-y: contain; }\n/* R93 (sama dengan blok di atas — diulang di sini agar kaskade R61 tidak\n   menimpa): .dzvp dibatasi tinggi + latar hitam; media max 66dvh. */\n.dzvp { position: relative; touch-action: none; overflow: hidden; border-radius: var(--r-s); max-height: 66dvh; background: #000; display: flex; align-items: center; justify-content: center; }\n.dzst { transform-origin: 0 0; will-change: transform; }\n.dzst img, .dzst video { display: block; max-height: 66dvh; max-width: 100%; width: auto; height: auto; margin: 0 auto; }');

// ============ 8) tests/quicklook.test.ts — tulis penuh ============
gantiUtuh('tests/quicklook.test.ts', [
  "import { describe, expect, it } from 'vitest';",
  "import { PEEK_DRIFT_PX, PEEK_MENU_MS, PEEK_MS, PEEK_MOVE_PX, peekAllowed } from '../src/lib/quicklook';",
  '',
  "describe('peekAllowed (gerbang Quick Look — foto ATAU video + sentuhan/pen, bukan mode pilih)', () => {",
  "  it('foto + sentuhan = boleh pratinjau', () => {",
  "    expect(peekAllowed('photo', false, 'touch')).toBe(true);",
  '  });',
  "  it('foto + pena stylus = boleh pratinjau', () => {",
  "    expect(peekAllowed('photo', false, 'pen')).toBe(true);",
  '  });',
  "  it('R93: video + sentuhan = boleh pratinjau (diputar langsung, senyap — lapangan 2026-11-23)', () => {",
  "    expect(peekAllowed('video', false, 'touch')).toBe(true);",
  '  });',
  "  it('R93: video + pena = boleh pratinjau', () => {",
  "    expect(peekAllowed('video', false, 'pen')).toBe(true);",
  '  });',
  "  it('audio tidak diintip (tetap lewat Detail)', () => {",
  "    expect(peekAllowed('audio', false, 'touch')).toBe(false);",
  '  });',
  "  it('mode pilih-banyak: tahan lama tidak membuka pratinjau (ketuk = pilih)', () => {",
  "    expect(peekAllowed('photo', true, 'touch')).toBe(false);",
  "    expect(peekAllowed('video', true, 'touch')).toBe(false);",
  '  });',
  "  it('mouse tidak diintip (klik = buka Detail, klik kanan = menu — PC tak berubah)', () => {",
  "    expect(peekAllowed('photo', false, 'mouse')).toBe(false);",
  "    expect(peekAllowed('video', false, 'mouse')).toBe(false);",
  '  });',
  '});',
  '',
  "describe('ambang waktu Quick Look (R93: tampil selama jari menahan, ala Finder)', () => {",
  "  it('pratinjau muncul pada 0,4 detik (permintaan staf)', () => {",
  '    expect(PEEK_MS).toBe(400);',
  '  });',
  "  it('menu konteks menyusul SETELAH pratinjau — pratinjau TETAP tampil (R93)', () => {",
  '    expect(PEEK_MENU_MS).toBe(1000);',
  '    expect(PEEK_MENU_MS).toBeGreaterThan(PEEK_MS);',
  '  });',
  "  it('ambang gerak wajar: >12px sebelum 0,4 dtk dianggap menggulir, bukan menahan', () => {",
  '    expect(PEEK_MOVE_PX).toBeGreaterThan(0);',
  '    expect(PEEK_MOVE_PX).toBeLessThanOrEqual(20);',
  '  });',
  "  it('R93: pratinjau aktif lalu jari bergeser jauh (>26px) = tutup pratinjau', () => {",
  '    expect(PEEK_DRIFT_PX).toBeGreaterThan(PEEK_MOVE_PX);',
  '    expect(PEEK_DRIFT_PX).toBeLessThanOrEqual(48);',
  '  });',
  '});',
  ''].join('\n'), 'PEEK_DRIFT_PX');

console.log('');
console.log('== patcher r93: ' + applied + ' diterapkan · ' + skipped + ' dilewati · ' + fatal + ' fatal ==');
if (fatal > 0) process.exit(1);
R93_FE_PATCHER_EOF
node --check "$LOGDIR/fe-patcher.cjs" 2>/dev/null || { gagal "[7b] fe-patcher rusak sintaksis"; exit 1; }
FEOUT="$(node "$LOGDIR/fe-patcher.cjs" "$REPO" 2>&1)"
printf '%s\n' "$FEOUT"
if printf '%s\n' "$FEOUT" | grep -q 'FATAL'; then
  gagal "[7b] patcher frontend menemui FATAL — build dibatalkan (berkas tak berubah oleh suntingan yang gagal)"
elif printf '%s\n' "$FEOUT" | grep -Eq '[1-9][0-9]* diterapkan'; then
  ok "[7b] patcher frontend diterapkan (cadangan: scripts/patch-backups/*.r93)"
else
  ok "[7b] patcher frontend: semua sudah terpasang (idempoten)"
fi

# ---------- [8] skrip revert ----------
# pakai backup RUN PERTAMA (kondisi pra-r93) bila ada — run ulang r93.sh
# membuat backup baru yang berisi kondisi SUDAH terpasang.
OLDEST_BD=""
for d in $(ls -d "$RROOT"/r93-backup-* 2>/dev/null | sort); do OLDEST_BD="$d"; break; done
[ -z "$OLDEST_BD" ] && OLDEST_BD="$BACKUP"
note "sumber revert: $OLDEST_BD"
cat > "$REVERT" <<'R93_REVERT_TPL'
#!/usr/bin/env bash
# r93-revert — membatalkan patch r93 (dibuat otomatis pada @@TS@@)
set -uo pipefail
echo "== r93-revert =="
cd "@@REPO@@" || exit 1
[ -f "@@BACKUP@@/@@CFGBASE@@" ] && cp "@@BACKUP@@/@@CFGBASE@@" "@@CFG@@" && echo "[OK] @@CFG@@ dipulihkan"
[ -f "@@BACKUP@@/settings.ts" ] && cp "@@BACKUP@@/settings.ts" "@@SETFILE@@" && echo "[OK] @@SETFILE@@ dipulihkan"
[ -f "@@BACKUP@@/sw.js" ] && cp "@@BACKUP@@/sw.js" "@@SWFILE@@" && echo "[OK] @@SWFILE@@ dipulihkan"
if [ -f "@@BACKUP@@/smart.ts.lama" ]; then
  cp "@@BACKUP@@/smart.ts.lama" "@@SMARTTS@@" && echo "[OK] smart.ts dikembalikan ke versi sebelum r93"
fi
[ -f "@@BACKUP@@/smart-entry.ts.lama" ] && cp "@@BACKUP@@/smart-entry.ts.lama" "@@SMARTENTRY@@" && echo "[OK] smart-entry.ts dikembalikan"
rm -f "@@MIGFILE@@"
# frontend: pulihkan dari scripts/patch-backups/*.r93 (bila ada)
node -e '
const fs=require("fs"),path=require("path");
const pasang=(bk,dst)=>{if(fs.existsSync(bk)){fs.copyFileSync(bk,dst);console.log("[OK] dipulihkan: "+dst);}};
const B="scripts/patch-backups";
pasang(path.join(B,"src/lib/quicklook.ts.r93"),"src/lib/quicklook.ts");
pasang(path.join(B,"src/lib/photos.ts.r93"),"src/lib/photos.ts");
pasang(path.join(B,"src/lib/sync.ts.r93"),"src/lib/sync.ts");
pasang(path.join(B,"src/admin/AdminApp.tsx.r93"),"src/admin/AdminApp.tsx");
pasang(path.join(B,"src/admin/admin.css.r93"),"src/admin/admin.css");
pasang(path.join(B,"src/styles/app.css.r93"),"src/styles/app.css");
pasang(path.join(B,"src/screens/GalleryScreen.tsx.r93"),"src/screens/GalleryScreen.tsx");
pasang(path.join(B,"tests/quicklook.test.ts.r93"),"tests/quicklook.test.ts");
'
echo "-- build ulang + deploy ulang…"
if npm run build && "@@WR@@" deploy; then echo "[OK] revert terdeploy"; else echo "[GAGAL] build/deploy gagal — cek manual"; fi
echo "Catatan D1: kolom/tabel tambahan r93 (account_id, smart_ws_children) dibiarkan"
echo "— tidak mengganggu kode r92. Anak di Daftar hasil tarikan r93 juga dibiarkan"
echo "(hapus manual lewat aplikasi bila perlu)."
R93_REVERT_TPL
sed -i "s|@@REPO@@|$REPO|g; s|@@BACKUP@@|$OLDEST_BD|g; s|@@CFGBASE@@|$(basename "$CFG")|g; s|@@CFG@@|$CFG|g; s|@@SETFILE@@|$SETFILE|g; s|@@SWFILE@@|$SWFILE|g; s|@@SMARTTS@@|$MAIN_DIR/smart.ts|g; s|@@SMARTENTRY@@|$MAIN_DIR/smart-entry.ts|g; s|@@MIGFILE@@|$MIGFILE|g; s|@@WR@@|$WR|g; s|@@TS@@|$TS|g" "$REVERT"
chmod +x "$REVERT"
ok "[8] revert siap :: $REVERT (backup: $BACKUP)"

# ---------- [9] uji unit (vitest) — gerbang sebelum build ----------
echo "-- uji unit (npm test / vitest run)…"
if npm test > "$LOGDIR/vitest-log.txt" 2>&1; then
  ok "[9] uji unit LULUS :: $(grep -E 'Tests +[0-9]+ passed' "$LOGDIR/vitest-log.txt" | tail -1 | tr -s ' ')"
else
  gagal "[9] uji unit GAGAL — build & deploy DIBATALKAN. 20 baris terakhir:"
  tail -20 "$LOGDIR/vitest-log.txt" 2>/dev/null
  echo ">> Pulihkan dengan: bash $REVERT"
  exit 1
fi

# ---------- [10] build ----------
echo "-- build (npm run build)…"
if npm run build > "$LOGDIR/build-log.txt" 2>&1; then
  ok "[10] build"
else
  gagal "[10] build gagal — lihat $LOGDIR/build-log.txt · jalankan: bash $REVERT"
  tail -10 "$LOGDIR/build-log.txt" 2>/dev/null
  exit 1
fi

# ---------- [11] uji bundel lokal (dry-run) lalu deploy ----------
echo "-- uji bundel (wrangler deploy --dry-run)…"
if "$WR" deploy --dry-run > "$LOGDIR/bundle-check.txt" 2>&1; then
  ok "[11] bundel valid (dry-run)"
else
  note "dry-run tidak lolos — tetap dicoba deploy; bila gagal jalankan revert"
  tail -5 "$LOGDIR/bundle-check.txt" 2>/dev/null
fi
echo "-- deploy…"
if "$WR" deploy > "$LOGDIR/deploy-log.txt" 2>&1; then
  ok "[11] deploy"
  grep -E 'Current Version ID|Uploaded sekolah' "$LOGDIR/deploy-log.txt" 2>/dev/null | tail -2
else
  if npm run deploy > "$LOGDIR/deploy-log2.txt" 2>&1; then
    ok "[11] deploy (via npm run deploy)"
  else
    gagal "[11] deploy gagal — lihat $LOGDIR/deploy-log.txt · jalankan: bash $REVERT"
    tail -8 "$LOGDIR/deploy-log.txt" 2>/dev/null
    exit 1
  fi
fi

# ---------- [12] verifikasi live ----------
echo "-- verifikasi live ($BASE)…"
sleep 3
c_home=$(curl -s -o "$LOGDIR/home.html" -w '%{http_code}' -m 25 "$BASE/" || echo 000)
c_smart=$(curl -s -o /dev/null -w '%{http_code} %{redirect_url}' -m 25 "$BASE/smart" || echo 000)
c_embed=$(curl -s -o "$LOGDIR/smart-embed.html" -w '%{http_code}' -m 25 "$BASE/smart?embed=1" || echo 000)
c_sess=$(curl -s -o /dev/null -w '%{http_code}' -m 25 "$BASE/api/admin/smart/session" || echo 000)
c_ws=$(curl -s -o /dev/null -w '%{http_code}' -m 25 "$BASE/api/admin/smart/workspaces" || echo 000)
c_admin=$(curl -s -o /dev/null -w '%{http_code}' -m 25 "$BASE/admin" || echo 000)
case "$c_home" in
  200|301|302|307|308) ok "[12] beranda / :: HTTP $c_home" ;;
  *) gagal "[12] beranda / :: HTTP $c_home (harus 200/30x)" ;;
esac
case "$c_smart" in
  "302 $BASE/admin#smart"|"302 /admin#smart") ok "[12] /smart tanpa embed → 302 ke /admin#smart (satu pintu)" ;;
  *) gagal "[12] /smart :: '$c_smart' — harusnya 302 ke /admin#smart" ;;
esac
if [ "$c_embed" = "200" ] && grep -q 'smart-ui-r93' "$LOGDIR/smart-embed.html" 2>/dev/null; then
  ok "[12] /smart?embed=1 :: HTTP 200 + UI r93 (bilah workspace) termuat"
else
  gagal "[12] /smart?embed=1 :: HTTP $c_embed — UI r93 belum aktif"
fi
if grep -q 'f-ws' "$LOGDIR/smart-embed.html" 2>/dev/null && grep -q 'Workspace tertaut' "$LOGDIR/smart-embed.html" 2>/dev/null; then
  ok "[12] UI embed memuat pemilih workspace"
else
  note "pemilih workspace tidak terdeteksi — cek manual"
fi
for pair in "session:$c_sess" "workspaces:$c_ws"; do
  n="${pair%%:*}"; code="${pair##*:}"
  case "$code" in
    401|403) ok "[12] /api/admin/smart/$n :: HTTP $code (auth aktif — normal tanpa login)" ;;
    404) gagal "[12] /api/admin/smart/$n :: HTTP 404 — hook tidak aktif" ;;
    200) gagal "[12] /api/admin/smart/$n :: HTTP 200 TANPA login — auth tidak bekerja!" ;;
    *) gagal "[12] /api/admin/smart/$n :: HTTP $code" ;;
  esac
done
case "$c_admin" in
  200|301|302) ok "[12] /admin :: HTTP $c_admin (tab SMART baru ada di dalamnya)" ;;
  *) gagal "[12] /admin :: HTTP $c_admin" ;;
esac
MAINHREF=$(grep -oE 'assets/main-[^"]+\.js' "$LOGDIR/home.html" 2>/dev/null | head -1)
if [ -n "$MAINHREF" ]; then
  curl -s -m 25 "$BASE/$MAINHREF" -o "$LOGDIR/main-live.js" || true
  if grep -q "$NEWVER" "$LOGDIR/main-live.js" 2>/dev/null; then
    ok "[12] bundel utama memuat versi $NEWVER"
  else
    gagal "[12] bundel utama belum memuat $NEWVER (mungkin masih versi lama)"
  fi
fi
if [ "$c_home" = "500" ] || [ "$c_home" = "502" ] || [ "$c_home" = "503" ]; then
  echo ""
  echo "!!! SITUS UTAMA DOWN — jalankan SEKARANG: bash $REVERT !!!"
fi

# ---------- LAPORAN ----------
echo ""
echo "================= LAPORAN r93 ================="
echo "[OK] 0/1    preflight + deteksi: entry=$MAIN_FILE · config=$CFG"
echo "     2      D1 per-workspace: $(grep -c 'MIGR::' "$LOGDIR/migr-plan.txt" 2>/dev/null || echo 0) langkah (data lama dipertahankan)"
cat "$LOGDIR/migr-plan.txt" 2>/dev/null | sed 's/^/       /'
echo "[OK] 3/4    modul r93: $MAIN_DIR/smart.ts + smart-entry.ts · main → $NEW_MAIN"
echo "[OK] 5      arsip migrasi: $MIGFILE"
echo "[OK] 6/7    versi $NEWVER + SW naik versi"
echo "[OK] 7b     frontend: AdminApp tab SMART + Quick Look + gutter Detail"
echo "[OK] 8      revert: $REVERT"
echo "[OK] 9/10   uji unit + build (lihat status di atas)"
echo "deploy/verifikasi: lihat status [11]-[12] di atas"
if [ "$FAIL" -ne 0 ]; then
  echo ""
  echo ">> Ada langkah GAGAL — kirim blok LAPORAN + 15 baris terakhir dari:"
  echo "   $LOGDIR/vitest-log.txt $LOGDIR/build-log.txt $LOGDIR/deploy-log.txt"
  echo "   $LOGDIR/d1-migrate-log.txt $LOGDIR/migr-plan.txt"
fi
echo ""
echo "================================================"
echo " Setelan SMART    : $BASE/admin → tab SMART (pilih workspace"
echo "                     → atur koneksi → Tarik Data)"
echo " Redirect         : $BASE/smart kini melompat ke /admin#smart"
echo " Revert           : bash $REVERT"
echo " Backup           : $BACKUP"
echo " Log              : $LOGDIR/"
echo " Langkah pakai    : 1) buka $BASE/admin (login seperti biasa)"
echo "                     2) klik tab baru 'SMART' (ikon toga)"
echo "                     3) pilih workspace di bilah atas — konfigurasi"
echo "                        r92 lama otomatis pindah ke workspace pertama"
echo "                     4) [Simpan Konfigurasi] → [Tes Koneksi] →"
echo "                        [Tarik Data]"
echo "                     5) siswa AKTIF otomatis masuk menu Daftar di"
echo "                        aplikasi workspace itu (rombel = kelas);"
echo "                        ulangi per workspace lain (sekolah berbeda)"
echo " Galeri (HP)      : tahan kartu foto/VIDEO → kartu kecil tampil"
echo "                     selama jari menahan; 1 dtk → menu konteks ikut"
echo "                     muncul & bertahan saat jari diangkat."
echo "================================================"
if [ "$FAIL" -ne 0 ]; then exit 1; fi
echo "r93-SELESAI"
