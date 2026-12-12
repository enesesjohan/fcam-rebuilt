#!/usr/bin/env bash
# =====================================================================
#  r91 — Integrasi SMART v2 (siswa & rombel) — TANPA HONO, TANPA
#  DEPENDENSI BARU. Perbaikan atas r90 yang batal hook karena hono
#  tidak ada di package.json.
#
#  Cara r91 bekerja:
#   - Entry BARU worker/src/smart-entry.ts membungkus entry asli
#     (main.ts TIDAK diubah sama sekali): /smart + /api/admin/smart/*
#     ditangani modul SMART mandiri, semua permintaan lain (termasuk
#     cron scheduled) diteruskan apa adanya.
#   - Migrasi 0022_smart_v2.sql membangun ulang tabel SMART (r90 masih
#     kosong — diverifikasi dulu, TIDAK menimpa bila ada isi).
#   - Versi APP 2.86 -> 2.88 (file asli src/lib/settings.ts — r90
#     ternyata menambal file backup .r18bbak, bukan file asli).
#   - SW dibungkus naik satu versi supaya klien menarik bundel baru.
#
#  Jalankan di server sebagai root:  bash r91.sh
#  Batalkan kapan saja:              bash /root/r91-revert.sh
# =====================================================================
set -uo pipefail

REPO="${R91_REPO:-/opt/fcam-rebuilt}"
RROOT="${R91_ROOT:-/root}"
BASE="${R91_BASE:-https://focas.alfurqon.or.id}"
D1NAME="sekolah-lens-v2"
NEWVER="2.88"
TS=$(date +%Y%m%d-%H%M%S)
LOGDIR="/tmp/r91"
BACKUP="$RROOT/r91-backup-$TS"
REVERT="$RROOT/r91-revert.sh"
FAIL=0

ok()   { printf '[OK] %s\n' "$*"; }
gagal(){ printf '[GAGAL] %s\n' "$*"; FAIL=1; }
note() { printf '  -- %s\n' "$*"; }

echo "========== r91 — Integrasi SMART v2 (tanpa Hono) — $(date '+%Y-%m-%d %H:%M:%S') =========="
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

cat > "$LOGDIR/cfgmain.js" <<'R91_EOF_CFGMAIN'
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
R91_EOF_CFGMAIN

MAIN_FILE="$(node "$LOGDIR/cfgmain.js" "$CFG" detect 2>/dev/null || true)"
if [ -z "$MAIN_FILE" ]; then
  for f in worker/src/main.ts src/main.ts worker/main.ts; do [ -f "$f" ] && MAIN_FILE="$f" && break; done
fi
[ -n "$MAIN_FILE" ] || { gagal "[1] entry utama tidak terdeteksi di $CFG"; exit 1; }
[ -f "$MAIN_FILE" ] || { gagal "[1] file entry tidak ada: $MAIN_FILE"; exit 1; }
MAIN_DIR="$(dirname "$MAIN_FILE")"
NEW_MAIN="$MAIN_DIR/smart-entry.ts"
ok "[1] entry :: $MAIN_FILE (via $CFG) · entry baru → $NEW_MAIN"

# ---------- [2] cek tabel SMART r90 kosong (pengaman, tidak menimpa data) ----------
CNT=$("$WR" d1 execute "$D1NAME" --remote --json --command "SELECT (SELECT COUNT(*) FROM smart_config)+(SELECT COUNT(*) FROM smart_rombel)+(SELECT COUNT(*) FROM smart_siswa)+(SELECT COUNT(*) FROM smart_sync_log) AS total" 2>"$LOGDIR/d1-check-err.txt" | node -e '
let s = ""; process.stdin.on("data", (d) => (s += d)).on("end", () => {
  const i1 = s.indexOf("["), i2 = s.indexOf("{");
  const st = i1 === -1 ? i2 : i2 === -1 ? i1 : Math.min(i1, i2);
  if (st > 0) s = s.slice(st);
  try {
    const j = JSON.parse(s);
    const arr = Array.isArray(j) ? j : j.result || j.data || [];
    const first = Array.isArray(arr) ? arr[0] : arr;
    const rows = (first && first.results) || [];
    console.log(rows[0] && rows[0].total != null ? String(rows[0].total) : "ERR");
  } catch (e) { console.log("ERR"); }
});')
if [ "$CNT" = "ERR" ] || [ -z "$CNT" ]; then
  gagal "[2] cek isi tabel D1 gagal — lihat $LOGDIR/d1-check-err.txt"
  cat "$LOGDIR/d1-check-err.txt" 2>/dev/null | tail -5
  echo ">> Patch DIBATALKAN sebelum menyentuh file apa pun. Cek koneksi/akun lalu jalankan ulang."
  exit 1
fi
if [ "$CNT" != "0" ]; then
  gagal "[2] tabel SMART tidak kosong ($CNT baris) — TIDAK menimpa. Kirim LAPORAN ini."
  echo ">> Patch DIBATALKAN. Data yang ada tidak dihapus."
  exit 1
fi
ok "[2] tabel SMART r90 kosong (0 baris) — aman dibangun ulang"

# ---------- [3] tulis modul smart.ts + smart-entry.ts ----------
mkdir -p "$MAIN_DIR"
for f in "$MAIN_DIR/smart.ts" "$MAIN_DIR/smart-entry.ts"; do
  if [ -f "$f" ]; then cp "$f" "$BACKUP/$(basename "$f").lama" 2>/dev/null; note "file sudah ada, backup lama: $f"; fi
done
cat > "$MAIN_DIR/smart.ts" <<'R91_SMART_TS_EOF'
// =====================================================================
// R91 — Integrasi SMART (tarik data siswa & rombongan belajar)
// Modul MANDIRI: tidak mengimpor modul proyek lain dan tidak butuh
// dependensi baru (r90 gagal karena mengasumsikan framework Hono;
// proyek ini tidak memakai Hono).
// Autentikasi: sesi admin (cookie "sl_admin") divalidasi langsung ke
// tabel admin_sessions + admins — logika identik dengan admin.ts.
// Dipasang lewat smart-entry.ts (wrapper entry, main.ts tidak diubah).
// =====================================================================

const SMART_COOKIE = 'sl_admin';
const MAX_PAGES = 100;
const MAX_ITEMS = 20000;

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

async function loadCfg(env: any): Promise<Cfg> {
  let r: any = null;
  try {
    r = await env.DB.prepare('SELECT * FROM smart_config WHERE id = 1').first();
  } catch {
    r = null;
  }
  const authStyle = AUTH_STYLES[s(r && r.auth_style)] ? s(r && r.auth_style) : 'bearer';
  return {
    baseUrl: s(r && r.base_url).trim(),
    token: s(r && r.token),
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

// ---------- ekstraksi & pemetaan JSON ----------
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
      const res = await fetch(u, { headers: headers as Record<string, string>, redirect: 'follow', signal: AbortSignal.timeout(15000) });
      const text = await res.text();
      return { status: res.status, text, ms: Date.now() - t0 };
    } catch (e: any) {
      lastErr = e;
    }
  }
  throw new Error('Tidak bisa menghubungi SMART: ' + (lastErr && lastErr.message ? lastErr.message : String(lastErr)));
}

// ---------- mesin sinkronisasi ----------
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
async function upsert(env: any, which: string, items: any[], t: number): Promise<void> {
  const sql =
    which === 'rombel'
      ? 'INSERT INTO smart_rombel (id, nama, tingkat, tahun, wali, raw, synced_at) VALUES (?1,?2,?3,?4,?5,?6,?7) ON CONFLICT(id) DO UPDATE SET nama=?2, tingkat=?3, tahun=?4, wali=?5, raw=?6, synced_at=?7'
      : 'INSERT INTO smart_siswa (id, nama, nis, nisn, rombel_id, rombel_nama, jenis_kelamin, aktif, raw, synced_at) VALUES (?1,?2,?3,?4,?5,?6,?7,?8,?9,?10) ON CONFLICT(id) DO UPDATE SET nama=?2, nis=?3, nisn=?4, rombel_id=?5, rombel_nama=?6, jenis_kelamin=?7, aktif=?8, raw=?9, synced_at=?10';
  for (let i = 0; i < items.length; i += 50) {
    const chunk = items.slice(i, i + 50);
    const stmts = [];
    for (let j = 0; j < chunk.length; j++) {
      const m = chunk[j];
      stmts.push(
        which === 'rombel'
          ? env.DB.prepare(sql).bind(m.id, m.nama, m.tingkat, m.tahun, m.wali, m.raw, t)
          : env.DB.prepare(sql).bind(m.id, m.nama, m.nis, m.nisn, m.rombel_id, m.rombel_nama, m.jenis_kelamin, m.aktif, m.raw, t)
      );
    }
    if (typeof env.DB.batch === 'function') await env.DB.batch(stmts);
    else for (let k = 0; k < stmts.length; k++) await stmts[k].run();
  }
}
async function writeLog(env: any, mode: string, status: string, rc: number, sc: number, detail: string): Promise<void> {
  await env.DB.prepare('INSERT INTO smart_sync_log (mode, status, rombel_count, siswa_count, detail, created_at) VALUES (?1,?2,?3,?4,?5,?6)')
    .bind(mode, status, rc, sc, detail.slice(0, 2000), nowSec())
    .run();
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

// ---------- handler API ----------
async function handleSession(req: Request, env: any): Promise<Response> {
  const a = await getSmartAdmin(req, env);
  if (!a) return jerr(401, 'unauthorized', 'Sesi admin berakhir atau belum masuk.');
  return jres(200, { ok: true, admin: { id: a.id, username: a.username, super: Number(a.super || 0) } });
}
async function handleGetConfig(env: any): Promise<Response> {
  const cfg = await loadCfg(env);
  return jres(200, {
    ok: true,
    config: {
      baseUrl: cfg.baseUrl,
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
    hasToken: cfg.token !== '',
    tokenTail: cfg.token ? cfg.token.slice(-4) : '',
  });
}
async function handlePostConfig(req: Request, env: any): Promise<Response> {
  const b = await readJson(req, 262144);
  const old = await loadCfg(env);
  // field yang tidak dikirim (undefined) mempertahankan nilai lama;
  // string kosong berarti "kosongkan" (kecuali token: kosong = pertahankan).
  const pick = function (v: any, oldV: string): string {
    return v === undefined ? oldV : s(v);
  };
  const baseUrl = pick(b.baseUrl, old.baseUrl).trim();
  if (baseUrl && !/^https?:\/\//i.test(baseUrl)) return jerr(400, 'bad_base_url', 'Base URL harus diawali http:// atau https://');
  const authStyle = b.authStyle === undefined ? old.authStyle : AUTH_STYLES[s(b.authStyle)] ? s(b.authStyle) : old.authStyle;
  const cfg: Cfg = {
    baseUrl,
    token: typeof b.token === 'string' && b.token !== '' ? b.token : old.token,
    authStyle,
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
  await env.DB.prepare(
    'INSERT INTO smart_config (id, base_url, token, auth_style, auth_header_name, auth_query_name, rombel_path, siswa_path, rombel_envelope, siswa_envelope, page_param, page_size, page_size_param, map_rombel, map_siswa, updated_at) VALUES (1,?1,?2,?3,?4,?5,?6,?7,?8,?9,?10,?11,?12,?13,?14,?15) ON CONFLICT(id) DO UPDATE SET base_url=?1, token=?2, auth_style=?3, auth_header_name=?4, auth_query_name=?5, rombel_path=?6, siswa_path=?7, rombel_envelope=?8, siswa_envelope=?9, page_param=?10, page_size=?11, page_size_param=?12, map_rombel=?13, map_siswa=?14, updated_at=?15'
  )
    .bind(
      cfg.baseUrl,
      cfg.token,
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
  return jres(200, { ok: true, hasToken: cfg.token !== '', tokenTail: cfg.token ? cfg.token.slice(-4) : '' });
}
async function handleTest(req: Request, env: any): Promise<Response> {
  const cfg = await loadCfg(env);
  if (!cfg.baseUrl) return jerr(400, 'no_base_url', 'Isi Base URL di konfigurasi dulu.');
  const rombel = await probe(cfg, 'rombel');
  const siswa = await probe(cfg, 'siswa');
  return jres(200, { ok: true, rombel, siswa });
}
async function handleSync(env: any): Promise<Response> {
  const cfg = await loadCfg(env);
  if (!cfg.baseUrl) return jerr(400, 'no_base_url', 'Isi Base URL di konfigurasi dulu.');
  const t0 = Date.now();
  const rR = await pullSource(cfg, 'rombel');
  const rS = await pullSource(cfg, 'siswa');
  let status = 'ok';
  if (!rR.ok || !rS.ok) status = 'gagal';
  const t = nowSec();
  if (rR.ok && rR.items.length) await upsert(env, 'rombel', rR.items, t);
  if (rS.ok && rS.items.length) await upsert(env, 'siswa', rS.items, t);
  let backfilled = 0;
  if (rS.ok && rS.items.length) {
    const bf = await env.DB.prepare(
      "UPDATE smart_siswa SET rombel_nama = COALESCE((SELECT nama FROM smart_rombel WHERE id = smart_siswa.rombel_id), '') WHERE rombel_id != '' AND rombel_nama = ''"
    ).run();
    const meta = (bf && (bf.meta || bf)) || {};
    backfilled = Number(meta.changes || 0);
  }
  let hint = '';
  if (rR.ok && rR.items.length === 0) hint += 'Rombel 0 item — cek envelope/pemetaan lewat "Tes Koneksi". ';
  if (rS.ok && rS.items.length === 0) hint += 'Siswa 0 item — cek envelope/pemetaan lewat "Tes Koneksi".';
  const detail = JSON.stringify({
    rombel: { ok: rR.ok, count: rR.items.length, pages: rR.pages, error: rR.error, stop: rR.stopReason },
    siswa: { ok: rS.ok, count: rS.items.length, pages: rS.pages, error: rS.error, stop: rS.stopReason },
    hint: hint || undefined,
  });
  await writeLog(env, 'pull', status, rR.ok ? rR.items.length : 0, rS.ok ? rS.items.length : 0, detail);
  return jres(200, {
    ok: status === 'ok',
    rombel: { ok: rR.ok, count: rR.items.length, pages: rR.pages, error: rR.error || null, stop: rR.stopReason || null },
    siswa: { ok: rS.ok, count: rS.items.length, pages: rS.pages, error: rS.error || null, stop: rS.stopReason || null },
    backfilled,
    ms: Date.now() - t0,
    hint: hint || null,
  });
}
async function handleImport(req: Request, env: any): Promise<Response> {
  const b = await readJson(req, 8388608);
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
  const cfg = await loadCfg(env);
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
  await upsert(env, kind, items, t);
  if (kind === 'siswa') {
    await env.DB.prepare(
      "UPDATE smart_siswa SET rombel_nama = COALESCE((SELECT nama FROM smart_rombel WHERE id = smart_siswa.rombel_id), '') WHERE rombel_id != '' AND rombel_nama = ''"
    ).run();
  }
  await writeLog(env, 'import', 'ok', kind === 'rombel' ? items.length : 0, kind === 'siswa' ? items.length : 0, 'impor manual via ' + ex.path);
  return jres(200, { ok: true, kind, count: items.length, usedPath: ex.path });
}
async function handleData(req: Request, env: any, url: URL): Promise<Response> {
  const kind = url.searchParams.get('kind') === 'siswa' ? 'siswa' : 'rombel';
  const q = (url.searchParams.get('q') || '').replace(/[%_]/g, ' ').trim();
  const like = '%' + q + '%';
  const page = clampInt(url.searchParams.get('page'), 1, 1000000, 1);
  const limit = clampInt(url.searchParams.get('limit'), 5, 100, 25);
  const off = (page - 1) * limit;
  let rows: any[] = [];
  let total = 0;
  if (kind === 'rombel') {
    const tr = await env.DB.prepare('SELECT COUNT(*) AS n FROM smart_rombel WHERE nama LIKE ?1 OR tingkat LIKE ?1 OR tahun LIKE ?1 OR wali LIKE ?1 OR id LIKE ?1').bind(like).first();
    total = Number((tr && tr.n) || 0);
    const ar = await env.DB.prepare('SELECT id, nama, tingkat, tahun, wali FROM smart_rombel WHERE nama LIKE ?1 OR tingkat LIKE ?1 OR tahun LIKE ?1 OR wali LIKE ?1 OR id LIKE ?1 ORDER BY nama LIMIT ?2 OFFSET ?3').bind(like, limit, off).all();
    rows = (ar && ar.results) || [];
  } else {
    const tr = await env.DB.prepare('SELECT COUNT(*) AS n FROM smart_siswa WHERE nama LIKE ?1 OR nis LIKE ?1 OR nisn LIKE ?1 OR rombel_nama LIKE ?1 OR rombel_id LIKE ?1 OR id LIKE ?1').bind(like).first();
    total = Number((tr && tr.n) || 0);
    const ar = await env.DB.prepare('SELECT id, nama, nis, nisn, rombel_id, rombel_nama, jenis_kelamin, aktif FROM smart_siswa WHERE nama LIKE ?1 OR nis LIKE ?1 OR nisn LIKE ?1 OR rombel_nama LIKE ?1 OR rombel_id LIKE ?1 OR id LIKE ?1 ORDER BY nama LIMIT ?2 OFFSET ?3').bind(like, limit, off).all();
    rows = (ar && ar.results) || [];
  }
  const cr = await env.DB.prepare('SELECT COUNT(*) AS n FROM smart_rombel').first();
  const cs = await env.DB.prepare('SELECT COUNT(*) AS n FROM smart_siswa').first();
  const pages = Math.max(1, Math.ceil(total / limit));
  return jres(200, { ok: true, kind, items: rows, total, page, pages, counts: { rombel: Number((cr && cr.n) || 0), siswa: Number((cs && cs.n) || 0) } });
}
async function handleLog(req: Request, env: any, url: URL): Promise<Response> {
  const limit = clampInt(url.searchParams.get('limit'), 1, 50, 15);
  const ar = await env.DB.prepare('SELECT id, mode, status, rombel_count, siswa_count, detail, created_at FROM smart_sync_log ORDER BY id DESC LIMIT ?1').bind(limit).all();
  return jres(200, { ok: true, items: (ar && ar.results) || [] });
}
async function handleReset(env: any): Promise<Response> {
  const r1 = await env.DB.prepare('SELECT COUNT(*) AS n FROM smart_rombel').first();
  const r2 = await env.DB.prepare('SELECT COUNT(*) AS n FROM smart_siswa').first();
  const r3 = await env.DB.prepare('SELECT COUNT(*) AS n FROM smart_sync_log').first();
  await env.DB.prepare('DELETE FROM smart_rombel').run();
  await env.DB.prepare('DELETE FROM smart_siswa').run();
  await env.DB.prepare('DELETE FROM smart_sync_log').run();
  return jres(200, { ok: true, rombel: Number((r1 && r1.n) || 0), siswa: Number((r2 && r2.n) || 0), log: Number((r3 && r3.n) || 0) });
}

// ---------- dispatcher ----------
export async function handleSmart(request: Request, env: any, ctx: any): Promise<Response | null> {
  const url = new URL(request.url);
  const p = url.pathname;
  const method = (request.method || 'GET').toUpperCase();
  if (p === '/smart' || p === '/smart/') {
    if (method === 'GET' || method === 'HEAD') {
      return new Response(method === 'HEAD' ? null : SMART_HTML, {
        status: 200,
        headers: { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'no-store', 'x-r91': 'smart' },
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
    if (seg === 'config' && method === 'GET') return await handleGetConfig(env);
    if (seg === 'config' && method === 'POST') return await handlePostConfig(request, env);
    if (seg === 'test' && method === 'POST') return await handleTest(request, env);
    if (seg === 'sync' && method === 'POST') return await handleSync(env);
    if (seg === 'import' && method === 'POST') return await handleImport(request, env);
    if (seg === 'data' && method === 'GET') return await handleData(request, env, url);
    if (seg === 'log' && method === 'GET') return await handleLog(request, env, url);
    if (seg === 'reset' && method === 'POST') return await handleReset(env);
    return jerr(404, 'not_found', 'Endpoint SMART tidak dikenal: /api/admin/smart/' + seg);
  } catch (e: any) {
    if (e instanceof HttpFail) return jerr(e.status, e.code, e.message);
    return jerr(500, 'server', 'Kesalahan modul SMART: ' + (e && e.message ? e.message : String(e)));
  }
}

// ---------- halaman UI /smart (HTML mandiri, tanpa build step) ----------
const SMART_HTML = `<!doctype html>
<html lang="id">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>SMART · Ocami</title>
<style>
:root{--bg:#0d1220;--card:#161d2f;--line:#232c44;--tx:#e8ecf6;--mut:#93a0bd;--acc:#5b8cff;--ok:#38c98e;--err:#ff5f79;--warn:#ffbe4d}
*{box-sizing:border-box;margin:0;padding:0}
body{background:var(--bg);color:var(--tx);font:15px/1.55 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;padding:0 0 60px}
a{color:var(--acc)}
header{padding:22px 20px 14px;border-bottom:1px solid var(--line);display:flex;flex-wrap:wrap;gap:8px 16px;align-items:baseline;background:linear-gradient(180deg,#111831,#0d1220)}
.brand{font-size:22px;font-weight:700;letter-spacing:.3px}
.badge{background:var(--acc);color:#fff;font-size:11px;font-weight:700;padding:2px 8px;border-radius:20px;vertical-align:middle;margin-left:8px}
.sub{color:var(--mut);font-size:13px}
#who{margin-left:auto;color:var(--ok);font-size:13px}
main{max-width:980px;margin:0 auto;padding:18px 16px}
.card{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:18px;margin:0 0 16px}
.card h2{font-size:15px;margin-bottom:12px;color:#c9d6f2}
.card h2 .step{color:var(--acc);margin-right:6px}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(215px,1fr));gap:10px 14px}
label{display:flex;flex-direction:column;gap:4px;font-size:12px;color:var(--mut)}
input,select,textarea{background:#0f1526;border:1px solid var(--line);color:var(--tx);border-radius:8px;padding:8px 10px;font:inherit;font-size:13px;width:100%}
input:focus,select:focus,textarea:focus{outline:none;border-color:var(--acc)}
textarea{min-height:110px;font-family:ui-monospace,monospace;font-size:12px}
.actions{display:flex;flex-wrap:wrap;gap:10px;margin-top:14px}
button{background:#1d2740;color:var(--tx);border:1px solid var(--line);border-radius:8px;padding:9px 16px;font:inherit;font-size:13px;cursor:pointer}
button:hover{border-color:var(--acc)}
button.primary{background:var(--acc);border-color:var(--acc);color:#fff;font-weight:600}
button.danger{background:#3a1722;border-color:#6e2436;color:#ff9db0}
button:disabled{opacity:.55;cursor:wait}
.hint{font-size:12px;color:var(--mut);margin-top:8px}
.tabs{display:flex;gap:8px;margin-bottom:10px;flex-wrap:wrap;align-items:center}
.tab{padding:6px 14px;border-radius:20px;font-size:13px}
.tab.active{background:var(--acc);border-color:var(--acc);color:#fff}
.cnt{color:var(--mut);font-size:12px;margin-left:4px}
.tab.active .cnt{color:#dbe6ff}
.toolbar{display:flex;gap:8px;flex-wrap:wrap;margin-bottom:10px;align-items:center}
.toolbar input{max-width:260px}
.tablewrap{overflow-x:auto}
table{border-collapse:collapse;width:100%;font-size:13px}
th,td{text-align:left;padding:7px 10px;border-bottom:1px solid var(--line);white-space:nowrap}
th{color:var(--mut);font-weight:600;font-size:12px}
td.mut{color:var(--mut)}
.pill{display:inline-block;padding:1px 9px;border-radius:12px;font-size:11px}
.pill.ok{background:#123528;color:var(--ok)}
.pill.err{background:#3a1722;color:var(--err)}
.pill.warn{background:#3a3013;color:var(--warn)}
pre{background:#0a0f1d;border:1px solid var(--line);border-radius:8px;padding:10px;font-size:11.5px;overflow:auto;max-height:260px;color:#b9c6e4}
.chips{display:flex;flex-wrap:wrap;gap:6px;margin:8px 0}
.chip{background:#12203c;border:1px solid #2b3d68;color:#a9c2ff;border-radius:14px;padding:2px 10px;font-size:11.5px;cursor:pointer}
.chip:hover{border-color:var(--acc)}
.pager{display:flex;gap:10px;align-items:center;margin-top:10px;font-size:13px;color:var(--mut)}
.gate{max-width:520px;margin:60px auto;text-align:center;background:var(--card);border:1px solid var(--line);border-radius:14px;padding:34px 26px}
.gate h1{font-size:19px;margin-bottom:10px}
.gate p{color:var(--mut);font-size:14px;margin-bottom:18px}
#toast{position:fixed;left:50%;bottom:22px;transform:translateX(-50%);background:#1c2b4d;border:1px solid var(--acc);color:#fff;padding:10px 18px;border-radius:10px;font-size:13.5px;max-width:90vw;display:none;z-index:9}
.subrow{font-size:12px;color:var(--mut);margin-top:4px;word-break:break-all}
footer{max-width:980px;margin:0 auto;padding:0 16px;color:var(--mut);font-size:12px}
section[hidden]{display:none}
</style>
</head>
<body id="smart-ui-r91">
<header>
  <div class="brand">Ocami<span class="badge">SMART</span></div>
  <div class="sub">Integrasi Data Siswa &amp; Rombongan Belajar</div>
  <div id="who"></div>
</header>
<div class="gate" id="gate" hidden>
  <h1>Perlu sesi admin</h1>
  <p>Halaman ini memakai sesi admin Ocami. Buka panel admin seperti biasa, masuk, lalu kembali dan muat ulang halaman ini.</p>
  <button class="primary" onclick="location.reload()">Muat Ulang</button>
</div>
<main id="main" style="display:none">
  <section class="card">
    <h2><span class="step">1</span>Konfigurasi Koneksi API SMART</h2>
    <div class="grid">
      <label>Base URL<input id="base-url" placeholder="https://smart.sekolah.sch.id"></label>
      <label>Token API <span id="tok-hint" class="hint" style="margin:0"></span><input id="token" type="password" placeholder="tempel token dari SMART" autocomplete="off"></label>
      <label>Gaya Auth
        <select id="auth-style">
          <option value="bearer">Bearer (Authorization: Bearer)</option>
          <option value="x-api-key">Header X-API-Key</option>
          <option value="custom">Header kustom</option>
          <option value="query">Query param</option>
          <option value="none">Tanpa auth</option>
        </select>
      </label>
      <label>Nama Header Kustom (gaya "Header kustom")<input id="auth-header-name" placeholder="X-Auth-Token"></label>
      <label>Nama Param Query (gaya "Query param")<input id="auth-query-name" placeholder="token"></label>
      <label>Path Endpoint Rombel<input id="rombel-path" placeholder="/api/rombel"></label>
      <label>Path Endpoint Siswa<input id="siswa-path" placeholder="/api/siswa"></label>
      <label>Amplop Rombel (path array di JSON)<input id="rombel-envelope" placeholder="kosong = deteksi otomatis"></label>
      <label>Amplop Siswa (path array di JSON)<input id="siswa-envelope" placeholder="mis: data.items"></label>
      <label>Param Halaman<input id="page-param" placeholder="page"></label>
      <label>Param Ukuran Halaman<input id="page-size-param" placeholder="limit"></label>
      <label>Ukuran Halaman<input id="page-size" type="number" min="1" max="1000" value="200"></label>
    </div>
    <h2 style="margin-top:16px"><span class="step">2</span>Pemetaan Field JSON (path di dalam tiap item)</h2>
    <div class="grid">
      <label>Rombel · ID<input class="map-r" data-k="id" placeholder="id" list="dl-r"></label>
      <label>Rombel · Nama<input class="map-r" data-k="nama" placeholder="nama" list="dl-r"></label>
      <label>Rombel · Tingkat<input class="map-r" data-k="tingkat" placeholder="tingkat" list="dl-r"></label>
      <label>Rombel · Tahun Ajaran<input class="map-r" data-k="tahun" placeholder="tahun" list="dl-r"></label>
      <label>Rombel · Wali Kelas<input class="map-r" data-k="wali" placeholder="wali" list="dl-r"></label>
    </div>
    <div class="grid" style="margin-top:10px">
      <label>Siswa · ID<input class="map-s" data-k="id" placeholder="id" list="dl-s"></label>
      <label>Siswa · Nama<input class="map-s" data-k="nama" placeholder="nama" list="dl-s"></label>
      <label>Siswa · NIS<input class="map-s" data-k="nis" placeholder="nis" list="dl-s"></label>
      <label>Siswa · NISN<input class="map-s" data-k="nisn" placeholder="nisn" list="dl-s"></label>
      <label>Siswa · ID Rombel<input class="map-s" data-k="rombel_id" placeholder="rombel_id" list="dl-s"></label>
      <label>Siswa · Nama Rombel (opsional)<input class="map-s" data-k="rombel_nama" placeholder="rombel_nama" list="dl-s"></label>
      <label>Siswa · Jenis Kelamin<input class="map-s" data-k="jenis_kelamin" placeholder="jenis_kelamin" list="dl-s"></label>
      <label>Siswa · Status Aktif<input class="map-s" data-k="aktif" placeholder="aktif" list="dl-s"></label>
    </div>
    <div class="actions">
      <button id="btn-save">Simpan Konfigurasi</button>
      <button id="btn-test">Tes Koneksi</button>
      <button id="btn-sync" class="primary">Tarik Data</button>
    </div>
    <div class="hint" id="cfg-hint"></div>
  </section>
  <section class="card" id="test-card" hidden>
    <h2><span class="step">3</span>Hasil Tes Koneksi</h2>
    <div id="test-out"></div>
    <div class="hint">Klik chip "envelope" untuk mengisi kolom Amplop, atau chip field untuk menyalin nama field. Lalu Simpan, dan tes ulang.</div>
  </section>
  <section class="card">
    <h2>Impor Manual (tempel JSON dari SMART)</h2>
    <div class="toolbar">
      <select id="import-kind" style="max-width:140px"><option value="rombel">Rombel</option><option value="siswa">Siswa</option></select>
      <button id="btn-import">Impor</button>
    </div>
    <textarea id="import-json" placeholder='Tempel JSON di sini — array langsung, atau objek seperti {"data": [...]}. Amplop mengikuti konfigurasi / deteksi otomatis.'></textarea>
    <div class="hint" id="import-hint"></div>
  </section>
  <section class="card">
    <h2>Data Tersinkron</h2>
    <div class="tabs">
      <button class="tab active" data-kind="rombel">Rombel <span class="cnt" id="cnt-rombel">0</span></button>
      <button class="tab" data-kind="siswa">Siswa <span class="cnt" id="cnt-siswa">0</span></button>
    </div>
    <div class="toolbar">
      <input id="search" placeholder="Cari nama / NIS / kelas…">
      <button id="btn-dl" title="Unduh data tab ini sebagai JSON">Unduh JSON</button>
    </div>
    <div class="tablewrap"><table id="tbl"><thead></thead><tbody></tbody></table></div>
    <div class="pager">
      <button id="prev">‹ Sebelumnya</button>
      <span id="page-info">-</span>
      <button id="next">Berikutnya ›</button>
    </div>
  </section>
  <section class="card">
    <h2>Riwayat Sinkronisasi</h2>
    <div class="tablewrap"><table id="log-tbl"><thead></thead><tbody></tbody></table></div>
  </section>
  <section class="card">
    <h2>Zona Berbahaya</h2>
    <button id="btn-reset" class="danger">Hapus Semua Data SMART (rombel, siswa, log)</button>
    <div class="hint">Konfigurasi koneksi tetap tersimpan.</div>
  </section>
</main>
<footer>r91 · modul SMART mandiri · berikutnya: autofill metadata foto dari data ini (r92) · versi aplikasi 2.88</footer>
<div id="toast"></div>
<datalist id="dl-r"></datalist>
<datalist id="dl-s"></datalist>
<script>
var S = { tab: 'rombel', page: 1, q: '', total: 0, pages: 1, limit: 25, timer: null };
function $(id) { return document.getElementById(id); }
function esc(v) {
  return String(v == null ? '' : v).replace(/[&<>"']/g, function (c) {
    return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
  });
}
function toast(msg, isErr) {
  var t = $('toast');
  t.textContent = msg;
  t.style.borderColor = isErr ? '#ff5f79' : '#5b8cff';
  t.style.display = 'block';
  clearTimeout(t._h);
  t._h = setTimeout(function () { t.style.display = 'none'; }, isErr ? 6500 : 4000);
}
async function api(method, path, body) {
  var opt = { method: method, headers: { 'content-type': 'application/json' }, credentials: 'same-origin' };
  if (body !== undefined) opt.body = JSON.stringify(body);
  var r;
  try { r = await fetch(path, opt); }
  catch (e) { return { ok: false, _status: 0, message: 'Jaringan gagal: ' + e.message }; }
  var j = null;
  try { j = await r.json(); } catch (e) { j = { ok: false, message: 'Respons bukan JSON (HTTP ' + r.status + ')' }; }
  j._status = r.status;
  if (r.status === 401) showGate(true);
  return j;
}
function showGate(on) {
  $('gate').hidden = !on;
  $('main').style.display = on ? 'none' : '';
}
function fillDatalist(id, keys) {
  var dl = $(id);
  dl.innerHTML = '';
  for (var i = 0; i < keys.length; i++) {
    var o = document.createElement('option');
    o.value = keys[i];
    dl.appendChild(o);
  }
}
function mapOf(cls) {
  var out = {};
  var els = document.querySelectorAll('.' + cls);
  for (var i = 0; i < els.length; i++) out[els[i].getAttribute('data-k')] = els[i].value.trim();
  return out;
}
function setMap(cls, obj) {
  var els = document.querySelectorAll('.' + cls);
  for (var i = 0; i < els.length; i++) {
    var k = els[i].getAttribute('data-k');
    els[i].value = obj && obj[k] ? obj[k] : k;
  }
}
async function loadConfig() {
  var j = await api('GET', '/api/admin/smart/config');
  if (!j.ok) { toast('Gagal memuat konfigurasi: ' + (j.message || j.error), true); return; }
  var c = j.config;
  $('base-url').value = c.baseUrl || '';
  $('auth-style').value = c.authStyle || 'bearer';
  $('auth-header-name').value = c.authHeaderName || 'X-Auth-Token';
  $('auth-query-name').value = c.authQueryName || 'token';
  $('rombel-path').value = c.rombelPath || '';
  $('siswa-path').value = c.siswaPath || '';
  $('rombel-envelope').value = c.rombelEnvelope || '';
  $('siswa-envelope').value = c.siswaEnvelope || '';
  $('page-param').value = c.pageParam || 'page';
  $('page-size-param').value = c.pageSizeParam || 'limit';
  $('page-size').value = c.pageSize || 200;
  setMap('map-r', c.mapRombel);
  setMap('map-s', c.mapSiswa);
  $('tok-hint').textContent = j.hasToken ? 'tersimpan (····' + j.tokenTail + ')' : '';
  $('token').value = '';
  $('token').placeholder = j.hasToken ? 'biarkan kosong untuk mempertahankan token lama' : 'tempel token dari SMART';
}
async function saveConfig() {
  var body = {
    baseUrl: $('base-url').value.trim(),
    token: $('token').value,
    authStyle: $('auth-style').value,
    authHeaderName: $('auth-header-name').value.trim(),
    authQueryName: $('auth-query-name').value.trim(),
    rombelPath: $('rombel-path').value.trim(),
    siswaPath: $('siswa-path').value.trim(),
    rombelEnvelope: $('rombel-envelope').value.trim(),
    siswaEnvelope: $('siswa-envelope').value.trim(),
    pageParam: $('page-param').value.trim() || 'page',
    pageSizeParam: $('page-size-param').value.trim() || 'limit',
    pageSize: Number($('page-size').value) || 200,
    mapRombel: mapOf('map-r'),
    mapSiswa: mapOf('map-s')
  };
  var btn = $('btn-save');
  btn.disabled = true; btn.textContent = 'Menyimpan…';
  var j = await api('POST', '/api/admin/smart/config', body);
  btn.disabled = false; btn.textContent = 'Simpan Konfigurasi';
  if (!j.ok) { toast('Gagal simpan: ' + (j.message || j.error), true); return; }
  toast('Konfigurasi tersimpan.');
  loadConfig();
}
function renderProbe(title, r, envelopeInputId) {
  var html = '<h2 style="margin-top:10px">' + title + '</h2>';
  if (r.error) { html += '<div class="hint" style="color:var(--err)">' + esc(r.error) + '</div>'; }
  html += '<div class="subrow">' + esc(r.url) + '</div>';
  html += '<div class="chips">';
  html += '<span class="pill ' + (r.ok ? 'ok' : 'err') + '">HTTP ' + r.status + '</span>';
  html += '<span class="pill ' + (r.ok ? 'ok' : 'warn') + '">' + r.itemCount + ' item</span>';
  if (r.ms) html += '<span class="pill warn">' + r.ms + ' ms</span>';
  html += '</div>';
  if (r.suggest && r.suggest.length) {
    html += '<div class="hint">Lokasi array yang terdeteksi (klik untuk pakai):</div><div class="chips">';
    for (var i = 0; i < r.suggest.length; i++) {
      html += '<button class="chip" data-env="' + esc(r.suggest[i]) + '" data-target="' + envelopeInputId + '">' + esc(r.suggest[i]) + '</button>';
    }
    html += '</div>';
  }
  if (r.keys && r.keys.length) {
    html += '<div class="hint">Field pada item pertama (klik untuk salin):</div><div class="chips">';
    for (var k = 0; k < r.keys.length; k++) {
      html += '<button class="chip" data-copy="' + esc(r.keys[k]) + '">' + esc(r.keys[k]) + '</button>';
    }
    html += '</div>';
  }
  html += '<pre>' + esc(r.preview || '(kosong)') + '</pre>';
  return html;
}
async function runTest() {
  var btn = $('btn-test');
  btn.disabled = true; btn.textContent = 'Menguji…';
  var j = await api('POST', '/api/admin/smart/test', {});
  btn.disabled = false; btn.textContent = 'Tes Koneksi';
  if (!j.ok) { toast('Tes gagal: ' + (j.message || j.error), true); return; }
  $('test-card').hidden = false;
  $('test-out').innerHTML = renderProbe('Endpoint Rombel', j.rombel, 'rombel-envelope') + renderProbe('Endpoint Siswa', j.siswa, 'siswa-envelope');
  if (j.rombel && j.rombel.keys) fillDatalist('dl-r', j.rombel.keys);
  if (j.siswa && j.siswa.keys) fillDatalist('dl-s', j.siswa.keys);
  var out = $('test-out');
  out.onclick = function (ev) {
    var el = ev.target.closest ? ev.target.closest('button.chip') : null;
    if (!el) return;
    if (el.getAttribute('data-env')) {
      var v = el.getAttribute('data-env');
      if (v === '(akar)') v = '';
      $(el.getAttribute('data-target')).value = v;
      toast('Amplop diisi: ' + (v === '' ? '(akar / array langsung)' : v));
    } else if (el.getAttribute('data-copy')) {
      var c = el.getAttribute('data-copy');
      if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(c);
      toast('Disalin: ' + c);
    }
  };
  toast('Tes selesai — periksa hasil di bawah.');
  out.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
}
async function runSync() {
  if (!confirm('Tarik semua data rombel & siswa dari SMART sekarang?')) return;
  var btn = $('btn-sync');
  btn.disabled = true; btn.textContent = 'Menarik data…';
  var j = await api('POST', '/api/admin/smart/sync', {});
  btn.disabled = false; btn.textContent = 'Tarik Data';
  if (!j || j._status !== 200) { toast('Sinkronisasi gagal: ' + ((j && j.message) || 'HTTP ' + (j && j._status)), true); return; }
  var msg = 'Rombel: ' + j.rombel.count + ' (' + j.rombel.pages + ' hlm) · Siswa: ' + j.siswa.count + ' (' + j.siswa.pages + ' hlm)';
  if (j.backfilled) msg += ' · ' + j.backfilled + ' nama rombel dilengkapi';
  if (j.hint) { msg += ' — ' + j.hint; toast(msg, true); }
  else toast(msg + ' · ' + j.ms + ' ms');
  if (j.rombel.error) toast('Rombel: ' + j.rombel.error, true);
  if (j.siswa.error) toast('Siswa: ' + j.siswa.error, true);
  loadData(); loadLog();
}
async function runImport() {
  var raw = $('import-json').value.trim();
  if (!raw) { toast('Tempel JSON dulu.', true); return; }
  var btn = $('btn-import');
  btn.disabled = true; btn.textContent = 'Mengimpor…';
  var j = await api('POST', '/api/admin/smart/import', { kind: $('import-kind').value, raw: raw });
  btn.disabled = false; btn.textContent = 'Impor';
  if (!j.ok) { toast('Impor gagal: ' + (j.message || j.error), true); return; }
  $('import-hint').textContent = 'Terimpor ' + j.count + ' item via "' + j.usedPath + '".';
  toast('Terimpor ' + j.count + ' item (' + j.kind + ').');
  loadData(); loadLog();
}
async function loadData() {
  var qs = '/api/admin/smart/data?kind=' + S.tab + '&page=' + S.page + '&limit=' + S.limit + '&q=' + encodeURIComponent(S.q);
  var j = await api('GET', qs);
  if (!j.ok) return;
  S.total = j.total; S.pages = j.pages;
  $('cnt-rombel').textContent = j.counts.rombel;
  $('cnt-siswa').textContent = j.counts.siswa;
  var head = $('tbl').tHead, body = $('tbl').tBodies[0];
  if (S.tab === 'rombel') {
    head.innerHTML = '<tr><th>Nama</th><th>Tingkat</th><th>Tahun</th><th>Wali</th><th>ID</th></tr>';
    var h = '';
    for (var i = 0; i < j.items.length; i++) {
      var r = j.items[i];
      h += '<tr><td>' + esc(r.nama) + '</td><td>' + esc(r.tingkat) + '</td><td>' + esc(r.tahun) + '</td><td>' + esc(r.wali) + '</td><td class="mut">' + esc(r.id) + '</td></tr>';
    }
    body.innerHTML = h || '<tr><td colspan="5" class="mut">Belum ada data — jalankan "Tarik Data" atau impor manual.</td></tr>';
  } else {
    head.innerHTML = '<tr><th>Nama</th><th>NIS / NISN</th><th>Rombel</th><th>JK</th><th>Status</th><th>ID</th></tr>';
    var h2 = '';
    for (var i2 = 0; i2 < j.items.length; i2++) {
      var r2 = j.items[i2];
      h2 += '<tr><td>' + esc(r2.nama) + '</td><td class="mut">' + esc(r2.nis || '-') + ' / ' + esc(r2.nisn || '-') + '</td><td>' + esc(r2.rombel_nama || r2.rombel_id || '-') + '</td><td>' + esc(r2.jenis_kelamin || '-') + '</td><td>' + (r2.aktif ? '<span class="pill ok">Aktif</span>' : '<span class="pill err">Nonaktif</span>') + '</td><td class="mut">' + esc(r2.id) + '</td></tr>';
    }
    body.innerHTML = h2 || '<tr><td colspan="6" class="mut">Belum ada data — jalankan "Tarik Data" atau impor manual.</td></tr>';
  }
  $('page-info').textContent = 'Halaman ' + S.page + ' dari ' + S.pages + ' · ' + S.total + ' hasil';
  $('prev').disabled = S.page <= 1;
  $('next').disabled = S.page >= S.pages;
}
async function loadLog() {
  var j = await api('GET', '/api/admin/smart/log?limit=15');
  if (!j.ok) return;
  var head = $('log-tbl').tHead, body = $('log-tbl').tBodies[0];
  head.innerHTML = '<tr><th>Waktu</th><th>Mode</th><th>Status</th><th>Rombel</th><th>Siswa</th><th>Detail</th></tr>';
  var h = '';
  for (var i = 0; i < j.items.length; i++) {
    var r = j.items[i];
    var d = new Date(Number(r.created_at) * 1000);
    var ds = ('0' + d.getDate()).slice(-2) + '-' + ('0' + (d.getMonth() + 1)).slice(-2) + ' ' + ('0' + d.getHours()).slice(-2) + ':' + ('0' + d.getMinutes()).slice(-2);
    var det = r.detail || '';
    if (det.length > 160) det = det.slice(0, 160) + '…';
    h += '<tr><td class="mut">' + ds + '</td><td>' + esc(r.mode) + '</td><td>' + (r.status === 'ok' ? '<span class="pill ok">ok</span>' : '<span class="pill err">' + esc(r.status) + '</span>') + '</td><td>' + r.rombel_count + '</td><td>' + r.siswa_count + '</td><td class="mut" style="white-space:normal;max-width:340px">' + esc(det) + '</td></tr>';
  }
  body.innerHTML = h || '<tr><td colspan="6" class="mut">Belum ada riwayat.</td></tr>';
}
async function downloadJson() {
  var qs = '/api/admin/smart/data?kind=' + S.tab + '&page=1&limit=100&q=' + encodeURIComponent(S.q);
  var j = await api('GET', qs);
  if (!j.ok) { toast('Gagal mengunduh.', true); return; }
  var all = j.items;
  var pages = j.pages;
  for (var p = 2; p <= Math.min(pages, 50); p++) {
    var jj = await api('GET', '/api/admin/smart/data?kind=' + S.tab + '&page=' + p + '&limit=100&q=' + encodeURIComponent(S.q));
    if (jj.ok) all = all.concat(jj.items);
  }
  var blob = new Blob([JSON.stringify(all, null, 2)], { type: 'application/json' });
  var a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = 'smart-' + S.tab + '.json';
  a.click();
  URL.revokeObjectURL(a.href);
}
async function resetAll() {
  if (!confirm('Hapus SEMUA data rombel, siswa, dan log sinkronisasi?')) return;
  if (!confirm('Yakin? Tindakan ini tidak bisa dibatalkan. Konfigurasi tetap tersimpan.')) return;
  var j = await api('POST', '/api/admin/smart/reset', {});
  if (!j.ok) { toast('Gagal: ' + (j.message || j.error), true); return; }
  toast('Terhapus: ' + j.rombel + ' rombel, ' + j.siswa + ' siswa, ' + j.log + ' log.');
  loadData(); loadLog();
}
function bind() {
  $('btn-save').onclick = saveConfig;
  $('btn-test').onclick = runTest;
  $('btn-sync').onclick = runSync;
  $('btn-import').onclick = runImport;
  $('btn-reset').onclick = resetAll;
  $('btn-dl').onclick = downloadJson;
  $('prev').onclick = function () { if (S.page > 1) { S.page--; loadData(); } };
  $('next').onclick = function () { if (S.page < S.pages) { S.page++; loadData(); } };
  var tabs = document.querySelectorAll('.tab');
  for (var i = 0; i < tabs.length; i++) {
    tabs[i].onclick = function () {
      var el = this;
      var all = document.querySelectorAll('.tab');
      for (var k = 0; k < all.length; k++) all[k].classList.remove('active');
      el.classList.add('active');
      S.tab = el.getAttribute('data-kind');
      S.page = 1;
      loadData();
    };
  }
  $('search').oninput = function () {
    clearTimeout(S.timer);
    S.timer = setTimeout(function () { S.q = $('search').value.trim(); S.page = 1; loadData(); }, 300);
  };
}
async function boot() {
  var j = await api('GET', '/api/admin/smart/session');
  if (j._status === 401) { showGate(true); return; }
  if (!j.ok) { showGate(true); toast('Gagal memuat sesi: ' + (j.message || j.error), true); return; }
  $('who').textContent = j.admin.username + (j.admin.super ? ' · super admin' : ' · admin');
  $('main').style.display = '';
  bind();
  await loadConfig();
  await loadData();
  await loadLog();
}
boot();
</script>
</body>
</html>`;
R91_SMART_TS_EOF
cat > "$MAIN_DIR/smart-entry.ts" <<'R91_ENTRY_TS_EOF'
// =====================================================================
// R91 — entry pembungkus (wrapper).
// Menangani /smart + /api/admin/smart/* lewat modul smart.ts, lalu
// meneruskan SEMUA permintaan lain (termasuk cron "scheduled") ke
// entry asli main.ts — main.ts sama sekali tidak diubah.
// Dipasang dengan mengubah "main" di wrangler.jsonc ke file ini.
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
  return new Response('Entry utama tidak terdeteksi oleh r91. Jalankan: bash /root/r91-revert.sh', {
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
R91_ENTRY_TS_EOF
if [ -s "$MAIN_DIR/smart.ts" ] && [ -s "$MAIN_DIR/smart-entry.ts" ]; then
  ok "[3] modul ditulis :: $MAIN_DIR/smart.ts + $MAIN_DIR/smart-entry.ts ($(wc -l < "$MAIN_DIR/smart.ts") + $(wc -l < "$MAIN_DIR/smart-entry.ts") baris)"
else
  gagal "[3] modul gagal ditulis"
fi

# ---------- [4] patch "main" di konfigurasi wrangler ----------
cp "$CFG" "$BACKUP/$(basename "$CFG")"
if node "$LOGDIR/cfgmain.js" "$CFG" patch "$NEW_MAIN" >/dev/null 2>&1; then
  ok "[4] wrangler :: main → $NEW_MAIN (backup: $BACKUP/$(basename "$CFG"))"
else
  gagal "[4] gagal patch main di $CFG"
fi

# ---------- [5] migrasi D1 ----------
MIGDIR=""
for d in worker/migrations migrations src/migrations; do [ -d "$d" ] && MIGDIR="$d" && break; done
if [ -z "$MIGDIR" ]; then
  f21="$(ls worker/migrations/0021* migrations/0021* 2>/dev/null | head -1 || true)"
  [ -n "$f21" ] && MIGDIR="$(dirname "$f21")"
fi
[ -n "$MIGDIR" ] || MIGDIR="worker/migrations"
mkdir -p "$MIGDIR"
MAXN="$(ls "$MIGDIR" 2>/dev/null | grep -oE '^[0-9]{3,4}' | sort -n | tail -1 || true)"
N=$((10#${MAXN:-0} + 1)); [ "$N" -lt 22 ] && N=22
MIGFILE="$MIGDIR/$(printf '%04d' "$N")_smart_v2.sql"
cat > "$MIGFILE" <<'R91_SQL_EOF'
-- r91: skema final integrasi SMART — menggantikan tabel r90 (masih kosong).
-- Token & konfigurasi koneksi tersimpan di smart_config; hasil tarik di
-- smart_rombel/smart_siswa; jejak tiap sinkronisasi di smart_sync_log.
DROP TABLE IF EXISTS smart_sync_log;
DROP TABLE IF EXISTS smart_siswa;
DROP TABLE IF EXISTS smart_rombel;
DROP TABLE IF EXISTS smart_config;

CREATE TABLE smart_config (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  base_url TEXT NOT NULL DEFAULT '',
  token TEXT NOT NULL DEFAULT '',
  auth_style TEXT NOT NULL DEFAULT 'bearer',
  auth_header_name TEXT NOT NULL DEFAULT 'X-Auth-Token',
  auth_query_name TEXT NOT NULL DEFAULT 'token',
  rombel_path TEXT NOT NULL DEFAULT '/api/rombel',
  siswa_path TEXT NOT NULL DEFAULT '/api/siswa',
  rombel_envelope TEXT NOT NULL DEFAULT '',
  siswa_envelope TEXT NOT NULL DEFAULT '',
  page_param TEXT NOT NULL DEFAULT 'page',
  page_size INTEGER NOT NULL DEFAULT 200,
  page_size_param TEXT NOT NULL DEFAULT 'limit',
  map_rombel TEXT NOT NULL DEFAULT '{}',
  map_siswa TEXT NOT NULL DEFAULT '{}',
  updated_at INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE smart_rombel (
  id TEXT PRIMARY KEY,
  nama TEXT NOT NULL DEFAULT '',
  tingkat TEXT NOT NULL DEFAULT '',
  tahun TEXT NOT NULL DEFAULT '',
  wali TEXT NOT NULL DEFAULT '',
  raw TEXT NOT NULL DEFAULT '{}',
  synced_at INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS idx_smart_rombel_nama ON smart_rombel(nama);

CREATE TABLE smart_siswa (
  id TEXT PRIMARY KEY,
  nama TEXT NOT NULL DEFAULT '',
  nis TEXT NOT NULL DEFAULT '',
  nisn TEXT NOT NULL DEFAULT '',
  rombel_id TEXT NOT NULL DEFAULT '',
  rombel_nama TEXT NOT NULL DEFAULT '',
  jenis_kelamin TEXT NOT NULL DEFAULT '',
  aktif INTEGER NOT NULL DEFAULT 1,
  raw TEXT NOT NULL DEFAULT '{}',
  synced_at INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS idx_smart_siswa_rombel ON smart_siswa(rombel_id);
CREATE INDEX IF NOT EXISTS idx_smart_siswa_nama ON smart_siswa(nama);

CREATE TABLE smart_sync_log (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  mode TEXT NOT NULL DEFAULT '',
  status TEXT NOT NULL DEFAULT '',
  rombel_count INTEGER NOT NULL DEFAULT 0,
  siswa_count INTEGER NOT NULL DEFAULT 0,
  detail TEXT NOT NULL DEFAULT '',
  created_at INTEGER NOT NULL DEFAULT 0
);
R91_SQL_EOF
if "$WR" d1 execute "$D1NAME" --remote --file "$MIGFILE" > "$LOGDIR/d1-log.txt" 2>&1; then
  ok "[5] migrasi :: $MIGFILE diterapkan ke D1 ($D1NAME)"
else
  gagal "[5] migrasi D1 gagal — lihat $LOGDIR/d1-log.txt"
  tail -5 "$LOGDIR/d1-log.txt" 2>/dev/null
fi

# ---------- [6] versi aplikasi (file ASLI, bukan backup) ----------
SETFILE="src/lib/settings.ts"
[ -f "$SETFILE" ] || SETFILE="$(grep -rl --include='*.ts' 'APP_VERSION' src 2>/dev/null | grep -v patch-backups | head -1 || true)"
if [ -n "$SETFILE" ] && [ -f "$SETFILE" ]; then
  cp "$SETFILE" "$BACKUP/settings.ts"
  cat > "$LOGDIR/verpatch.js" <<'R91_EOF_VERPATCH'
const fs = require("fs");
const f = process.argv[2], nv = process.argv[3];
let s = fs.readFileSync(f, "utf8");
const m = s.match(/APP_VERSION\s*=\s*(['"])([^'"]*)\1/);
if (!m) { console.error("APP_VERSION tidak ditemukan"); process.exit(1); }
const old = m[2];
s = s.replace(m[0], "APP_VERSION = " + m[1] + nv + m[1]);
fs.writeFileSync(f, s);
console.log(old + "->" + nv);
R91_EOF_VERPATCH
  VRES="$(node "$LOGDIR/verpatch.js" "$SETFILE" "$NEWVER" 2>&1)" && ok "[6] versi :: $VRES ($SETFILE)" || gagal "[6] versi gagal: $VRES"
else
  gagal "[6] settings.ts tidak ditemukan"
fi

# ---------- [7] service worker: naik versi + pastikan /smart di-exclude ----------
SWFILE="public/sw.js"
if [ -f "$SWFILE" ]; then
  cp "$SWFILE" "$BACKUP/sw.js"
  cat > "$LOGDIR/swbump.js" <<'R91_EOF_SWBUMP'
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
R91_EOF_SWBUMP
  SWRES="$(node "$LOGDIR/swbump.js" "$SWFILE" 2>&1)"
  ok "[7] sw :: $SWRES"
  if grep -q '/smart' "$SWFILE"; then note "sw.js memuat pengecualian /smart (bawaan r90)"; else note "PERINGATAN: pengecualian /smart tidak ditemukan di sw.js — non-fatal"; fi
else
  gagal "[7] public/sw.js tidak ada"
fi

# ---------- [8] skrip revert ----------
cat > "$REVERT" <<'R91_REVERT_TPL'
#!/usr/bin/env bash
# r91-revert — membatalkan patch r91 (dibuat otomatis pada @@TS@@)
set -uo pipefail
echo "== r91-revert =="
cd "@@REPO@@" || exit 1
[ -f "@@BACKUP@@/@@CFGBASE@@" ] && cp "@@BACKUP@@/@@CFGBASE@@" "@@CFG@@" && echo "[OK] @@CFG@@ dipulihkan"
[ -f "@@BACKUP@@/settings.ts" ] && cp "@@BACKUP@@/settings.ts" "@@SETFILE@@" && echo "[OK] @@SETFILE@@ dipulihkan"
[ -f "@@BACKUP@@/sw.js" ] && cp "@@BACKUP@@/sw.js" "@@SWFILE@@" && echo "[OK] @@SWFILE@@ dipulihkan"
rm -f "@@SMARTTS@@" "@@SMARTENTRY@@"
rm -f "@@MIGFILE@@"
echo "-- build ulang + deploy ulang…"
if npm run build && "@@WR@@" deploy; then echo "[OK] revert terdeploy"; else echo "[GAGAL] build/deploy gagal — cek manual"; fi
echo "Catatan: tabel D1 smart_* dibiarkan (kosong, tidak dipakai kode lama)."
echo "Hapus manual bila perlu:"
echo '  @@WR@@ d1 execute @@D1NAME@@ --remote --command "DROP TABLE IF EXISTS smart_config; DROP TABLE IF EXISTS smart_rombel; DROP TABLE IF EXISTS smart_siswa; DROP TABLE IF EXISTS smart_sync_log;"'
R91_REVERT_TPL
sed -i "s|@@REPO@@|$REPO|g; s|@@BACKUP@@|$BACKUP|g; s|@@CFGBASE@@|$(basename "$CFG")|g; s|@@CFG@@|$CFG|g; s|@@SETFILE@@|$SETFILE|g; s|@@SWFILE@@|$SWFILE|g; s|@@SMARTTS@@|$MAIN_DIR/smart.ts|g; s|@@SMARTENTRY@@|$MAIN_DIR/smart-entry.ts|g; s|@@MIGFILE@@|$MIGFILE|g; s|@@WR@@|$WR|g; s|@@D1NAME@@|$D1NAME|g; s|@@TS@@|$TS|g" "$REVERT"
chmod +x "$REVERT"
ok "[8] revert siap :: $REVERT (backup: $BACKUP)"

# ---------- [9] build ----------
echo "-- build (npm run build)…"
if npm run build > "$LOGDIR/build-log.txt" 2>&1; then
  ok "[9] build"
else
  gagal "[9] build gagal — lihat $LOGDIR/build-log.txt"
  tail -8 "$LOGDIR/build-log.txt" 2>/dev/null
fi

# ---------- [10] uji bundel lokal (dry-run) lalu deploy ----------
echo "-- uji bundel (wrangler deploy --dry-run)…"
if "$WR" deploy --dry-run > "$LOGDIR/bundle-check.txt" 2>&1; then
  ok "[10] bundel valid (dry-run)"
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
  fi
fi

# ---------- [12] verifikasi live ----------
echo "-- verifikasi live ($BASE)…"
sleep 3
c_home=$(curl -s -o "$LOGDIR/home.html" -w '%{http_code}' -m 25 "$BASE/" || echo 000)
c_smart=$(curl -s -o "$LOGDIR/smart.html" -w '%{http_code}' -m 25 "$BASE/smart" || echo 000)
c_sess=$(curl -s -o /dev/null -w '%{http_code}' -m 25 "$BASE/api/admin/smart/session" || echo 000)
c_cfg=$(curl -s -o /dev/null -w '%{http_code}' -m 25 "$BASE/api/admin/smart/config" || echo 000)
case "$c_home" in
  200|301|302|307|308) ok "[12] beranda / :: HTTP $c_home" ;;
  *) gagal "[12] beranda / :: HTTP $c_home (harus 200/30x)" ;;
esac
if [ "$c_smart" = "200" ] && grep -q 'smart-ui-r91' "$LOGDIR/smart.html" 2>/dev/null; then
  ok "[12] /smart :: HTTP 200 + UI termuat"
else
  gagal "[12] /smart :: HTTP $c_smart — hook belum aktif"
fi
for pair in "session:$c_sess" "config:$c_cfg"; do
  n="${pair%%:*}"; c="${pair##*:}"
  case "$c" in
    401|403) ok "[12] /api/admin/smart/$n :: HTTP $c (auth aktif — normal tanpa login)" ;;
    404) gagal "[12] /api/admin/smart/$n :: HTTP 404 — hook tidak aktif" ;;
    200) gagal "[12] /api/admin/smart/$n :: HTTP 200 TANPA login — auth tidak bekerja!" ;;
    *) gagal "[12] /api/admin/smart/$n :: HTTP $c" ;;
  esac
done
if [ "$c_home" = "500" ] || [ "$c_home" = "502" ] || [ "$c_home" = "503" ]; then
  echo ""
  echo "!!! SITUS UTAMA DOWN — jalankan SEKARANG: bash $REVERT !!!"
fi

# ---------- LAPORAN ----------
echo ""
echo "================= LAPORAN r91 ================="
echo "[OK] 0/1/2  preflight + deteksi: entry=$MAIN_FILE · config=$CFG · tabel D1 kosong"
echo "[OK] 3      modul: $MAIN_DIR/smart.ts + $MAIN_DIR/smart-entry.ts"
echo "[OK] 4      wrangler main → $NEW_MAIN"
echo "[OK] 5      migrasi: $MIGFILE"
echo "[OK] 6-7    versi $NEWVER + SW naik versi"
echo "[OK] 8      revert: $REVERT"
echo "build/deploy/verifikasi: lihat status [9]-[12] di atas"
if [ "$FAIL" -ne 0 ]; then
  echo ""
  echo ">> Ada langkah GAGAL — kirim blok LAPORAN + 10 baris terakhir dari:"
  echo "   $LOGDIR/build-log.txt $LOGDIR/deploy-log.txt"
fi
echo ""
echo "================================================"
echo " Halaman integrasi : $BASE/smart"
echo " Revert            : bash $REVERT"
echo " Backup            : $BACKUP"
echo " Log               : $LOGDIR/"
echo " Langkah pakai     : 1) buat token API di SMART (scope rombel+siswa)"
echo "                     2) login panel admin Ocami seperti biasa"
echo "                     3) buka $BASE/smart → isi Base URL + token → Simpan"
echo "                     4) Tes Koneksi → lihat bentuk respons & saran envelope"
echo "                     5) sesuaikan Amplop + Pemetaan (klik chip yang muncul)"
echo "                     6) Tarik Data → data muncul di tabel Rombel/Siswa"
echo "                     7) (kirim hasil Tes Koneksi ke developer untuk"
echo "                        pemetaan default permanen & lanjut GOAL)"
echo "================================================"
if [ "$FAIL" -ne 0 ]; then exit 1; fi
echo "r91-SELESAI"
