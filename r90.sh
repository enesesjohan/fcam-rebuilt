#!/usr/bin/env bash
# r90.sh — Integrasi SMART (tarik rombel & siswa) — ALL-IN-ONE
# sekolah-lens-v2: 2.86 → 2.87 · SW v18 → v19 · halaman /smart + /api/admin/smart/*
# Idempotent: aman dijalankan ulang. Revert: /root/r90-revert.sh (dibuat otomatis)
set -uo pipefail
T="/tmp/r90"
mkdir -p "$T"
die(){ echo "FATAL: $*"; exit 1; }
echo "========== r90 — Integrasi SMART — $(date '+%F %T') =========="

# ---------- [A] payload SQL ----------
echo "-- [A] payload SQL"
cat > "$T/r90.sql" <<'R90SQL'
-- r90: Integrasi SMART — rombel & siswa (sekolah-lens-v2 v2.87)
CREATE TABLE IF NOT EXISTS smart_config (account_id TEXT PRIMARY KEY, base_url TEXT NOT NULL DEFAULT 'https://smart.alfurqon.or.id', api_prefix TEXT NOT NULL DEFAULT '/api/ext/v1', token TEXT NOT NULL DEFAULT '', school_filter TEXT NOT NULL DEFAULT '', sign_secret TEXT NOT NULL DEFAULT '', last_health TEXT NOT NULL DEFAULT '', last_health_at TEXT NOT NULL DEFAULT '', last_sync_at TEXT NOT NULL DEFAULT '', last_sync_counts TEXT NOT NULL DEFAULT '', updated_at TEXT NOT NULL DEFAULT '');
CREATE TABLE IF NOT EXISTS smart_rombel (account_id TEXT NOT NULL, id TEXT NOT NULL, nama TEXT NOT NULL, tingkat TEXT NOT NULL DEFAULT '', jenjang TEXT NOT NULL DEFAULT '', wali TEXT NOT NULL DEFAULT '', tahun_ajaran TEXT NOT NULL DEFAULT '', jumlah_siswa INTEGER NOT NULL DEFAULT 0, raw TEXT NOT NULL DEFAULT '', synced_at TEXT NOT NULL, PRIMARY KEY (account_id, id));
CREATE TABLE IF NOT EXISTS smart_siswa (account_id TEXT NOT NULL, nisn TEXT NOT NULL, nama TEXT NOT NULL, rombel_id TEXT NOT NULL DEFAULT '', rombel_nama TEXT NOT NULL DEFAULT '', jenis_kelamin TEXT NOT NULL DEFAULT '', raw TEXT NOT NULL DEFAULT '', synced_at TEXT NOT NULL, PRIMARY KEY (account_id, nisn));
CREATE TABLE IF NOT EXISTS smart_sync_log (id INTEGER PRIMARY KEY AUTOINCREMENT, account_id TEXT NOT NULL, kind TEXT NOT NULL, status TEXT NOT NULL DEFAULT '', message TEXT NOT NULL DEFAULT '', rombel_count INTEGER NOT NULL DEFAULT 0, siswa_count INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL);
CREATE INDEX IF NOT EXISTS idx_smart_siswa_nama ON smart_siswa (account_id, nama);
CREATE INDEX IF NOT EXISTS idx_smart_rombel_nama ON smart_rombel (account_id, nama);
R90SQL
grep -q smart_sync_log "$T/r90.sql" || die "r90.sql tidak utuh (paste terpotong) — ulangi copy"

# ---------- [B] halaman UI /smart ----------
echo "-- [B] halaman UI /smart"
cat > "$T/smart-page.html" <<'R90HTML'
<!doctype html>
<html lang="id">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Integrasi SMART · sekolah-lens</title>
<style>
:root{--bg:#0b1220;--card:#131c2e;--line:#24334d;--tx:#e9effc;--mut:#8ea4c9;--ac:#4f8cff;--ok:#31c48d;--er:#f05252}
*{box-sizing:border-box}
body{margin:0;background:var(--bg);color:var(--tx);font:15px/1.55 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif}
.w{max-width:960px;margin:0 auto;padding:22px 16px 70px}
h1{font-size:21px;margin:0}.sub{color:var(--mut);font-size:13px;margin:3px 0 20px}
a{color:var(--ac);text-decoration:none}
.card{background:var(--card);border:1px solid var(--line);border-radius:14px;padding:16px;margin-bottom:14px}
h2{font-size:15px;margin:0 0 12px;display:flex;gap:9px;align-items:center}
h2 .n{background:var(--ac);color:#fff;width:22px;height:22px;border-radius:7px;display:inline-flex;align-items:center;justify-content:center;font-size:12px;flex:none}
label{display:block;color:var(--mut);font-size:12px;margin:11px 0 4px}
input{width:100%;background:#0d1526;border:1px solid var(--line);border-radius:9px;color:var(--tx);padding:9px 11px;font-size:14px}
input:focus{outline:0;border-color:var(--ac)}
.row{display:flex;gap:10px;flex-wrap:wrap}.row>div{flex:1;min-width:190px}
button{background:var(--ac);border:0;color:#fff;border-radius:9px;padding:9px 16px;font-size:14px;font-weight:600;cursor:pointer}
button.s{background:#1b2740;color:var(--tx);border:1px solid var(--line)}
button.d{background:transparent;color:var(--er);border:1px solid var(--er)}
button:disabled{opacity:.5;cursor:default}
.btns{display:flex;gap:8px;margin-top:13px;flex-wrap:wrap;align-items:center}
.badge{display:inline-block;padding:2px 10px;border-radius:99px;font-size:12px;font-weight:700}
.bok{background:rgba(49,196,141,.15);color:var(--ok)}.ber{background:rgba(240,82,82,.15);color:var(--er)}
pre{background:#0d1526;border:1px solid var(--line);border-radius:9px;padding:10px;overflow:auto;font-size:12px;max-height:260px;color:#c9d6f2;white-space:pre-wrap;word-break:break-word}
table{width:100%;border-collapse:collapse;font-size:13px}
th,td{text-align:left;padding:7px 8px;border-bottom:1px solid var(--line);white-space:nowrap}
th{color:var(--mut);font-size:11px;text-transform:uppercase;letter-spacing:.4px}
.tabs{display:flex;gap:6px;margin-bottom:10px;flex-wrap:wrap}
.tabs button{background:#1b2740;border:1px solid var(--line);color:var(--mut);padding:6px 14px;font-weight:500}
.tabs button.on{background:var(--ac);color:#fff;border-color:var(--ac)}
.mut{color:var(--mut);font-size:12px}
.warn{background:rgba(240,82,82,.09);border:1px solid rgba(240,82,82,.45);border-radius:9px;padding:10px 13px;font-size:13px;margin-bottom:14px;display:none}
footer{color:var(--mut);font-size:12px;margin-top:20px;line-height:1.7}
</style>
</head>
<body>
<div class="w">
<h1>Integrasi SMART</h1>
<div class="sub"><a href="/">&larr; kembali ke aplikasi</a> · Tarik data rombel &amp; siswa dari SMART (smart.alfurqon.or.id) · sekolah-lens v2.87 (r90)</div>
<div id="warn" class="warn"></div>

<div class="card">
<h2><span class="n">1</span>Konfigurasi</h2>
<label>Base URL SMART</label>
<input id="base_url" placeholder="https://smart.alfurqon.or.id">
<label>Prefix API (klien pihak ketiga — bukan DJN)</label>
<input id="api_prefix" placeholder="/api/ext/v1">
<label>Token Bearer — dibuat di SMART &rsaquo; Integrasi API &rsaquo; Klien API (scope: roster + siswa)</label>
<input id="token" type="password" placeholder="tempel token di sini">
<div class="row">
<div><label>Filter sekolah (opsional — token biasanya sudah membatasi)</label><input id="school_filter" placeholder="mis. SD IT AL-FURQON KOTAGAJAH"></div>
<div><label>Secret HMAC (opsional — kosongkan bila cukup Bearer)</label><input id="sign_secret" type="password" placeholder=""></div>
</div>
<div class="btns"><button id="bSave">Simpan Konfigurasi</button><span id="saveMsg" class="mut"></span></div>
</div>

<div class="card">
<h2><span class="n">2</span>Koneksi</h2>
<div class="btns"><button class="s" id="bTest">Tes Koneksi — GET /health</button><span id="testB"></span></div>
<pre id="testOut" style="display:none;margin-top:12px"></pre>
</div>

<div class="card">
<h2><span class="n">3</span>Tarik Data</h2>
<div class="btns"><button id="bSync">Tarik Rombel &amp; Siswa — GET /roster</button></div>
<div id="syncOut" style="margin-top:10px"></div>
<label style="margin-top:14px">Tarik satu siswa berdasar NISN — GET /siswa/:nisn</label>
<input id="nisn" placeholder="mis. 0123456789">
<div class="btns"><button class="s" id="bLook">Tarik Siswa</button></div>
<div id="lookOut"></div>
</div>

<div class="card">
<h2><span class="n">4</span>Data Lokal</h2>
<div class="tabs"><button id="tR" class="on">Rombel</button><button id="tS">Siswa</button><button id="tL">Riwayat</button></div>
<input id="q" placeholder="cari nama / NISN / kelas…">
<div id="dataOut" style="margin-top:12px"></div>
<div class="btns"><button class="s" id="bRel">Muat Ulang</button><button class="d" id="bDel">Hapus Data Lokal</button></div>
</div>

<footer>
SMART bersifat <b>baca-saja</b> bagi klien pihak ketiga (kecuali absensi) · batas <b>60 permintaan/menit</b> ·
token hanya ditampilkan sekali saat dibuat (Pasal 5.9) · semua permintaan dicatat di log SMART (Pasal 11.1) ·
bantuan: helpdesk@alfurqon.or.id<br>
Halaman ini bagian dari sekolah-lens v2.87 (patch r90). Bila muncul galat autentikasi (401): login admin di aplikasi, lalu muat ulang halaman ini.
</footer>
</div>

<script>
(function(){
'use strict';
var TAB='rombel';
function $(id){return document.getElementById(id)}
function esc(s){return String(s==null?'':s).replace(/[&<>"']/g,function(c){return{'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]})}
function warn(t){var w=$('warn');if(!t){w.style.display='none';return}w.style.display='block';w.innerHTML=t}
function admTok(){
  var v=null;try{v=localStorage.getItem('sl2_smart_tok')}catch(e){}
  if(v)return v;
  try{
    for(var i=0;i<localStorage.length;i++){
      var k=localStorage.key(i),x=localStorage.getItem(k);
      if(x&&x.length>28&&/^ey[A-Za-z0-9_-]+\./.test(x))return x;
    }
  }catch(e){}
  return '';
}
function api(p,opt){
  opt=opt||{};opt.method=opt.method||'GET';
  opt.headers={'content-type':'application/json'};
  var mt=document.getElementById('mtok')?document.getElementById('mtok').value.trim():'';
  var at=mt||admTok();
  if(at)opt.headers['authorization']='Bearer '+at;
  opt.credentials='include';
  return fetch('/api/admin/smart'+p,opt).then(function(r){
    return r.text().then(function(tx){var j=null;try{j=JSON.parse(tx)}catch(e){}
      return{status:r.status,ok:r.ok,json:j,text:tx};});
  });
}
function busy(b,id){var el=$(id);if(el)el.disabled=b}
function pre(el,obj){el.style.display='block';try{el.textContent=JSON.stringify(obj,null,2)}catch(e){el.textContent=String(obj)}}

function loadCfg(){
  api('/config').then(function(r){
    if(r.status===401||r.status===403){
      warn('Sesi admin belum dikenali ('+r.status+'). Buka aplikasi sekolah-lens dan login sebagai admin, lalu <b>muat ulang halaman ini</b>. Bila tetap gagal, tempel token sesi admin di bawah lalu coba lagi.'+
        '<div class="row" style="margin-top:8px"><div><input id="mtok" placeholder="tempel token sesi admin (opsional)"></div></div>');
    }else{warn('')}
    if(r.ok&&r.json&&r.json.cfg){
      var c=r.json.cfg;
      $('base_url').value=c.base_url||'';
      $('api_prefix').value=c.api_prefix||'';
      $('school_filter').value=c.school_filter||'';
      if(c.has_token){$('token').placeholder='sudah tersimpan ('+esc(c.token)+') — biarkan kosong untuk memakai yang lama';}
      if(c.sign_secret_set){$('sign_secret').placeholder='sudah tersimpan — biarkan kosong untuk memakai yang lama';}
    }
    loadData();
  });
}
function saveCfg(){
  var b={};
  b.base_url=$('base_url').value.trim();
  b.api_prefix=$('api_prefix').value.trim()||'/api/ext/v1';
  b.school_filter=$('school_filter').value.trim();
  if($('token').value.trim())b.token=$('token').value.trim();
  if($('sign_secret').value.trim())b.sign_secret=$('sign_secret').value.trim();
  busy(true,'bSave');
  api('/config',{method:'PUT',body:JSON.stringify(b)}).then(function(r){
    busy(false,'bSave');
    $('saveMsg').textContent=r.ok?'Tersimpan.':'Gagal: '+((r.json&&r.json.error)||r.status);
    if(r.ok){$('token').value='';$('sign_secret').value='';}
    setTimeout(function(){$('saveMsg').textContent=''},4000);
  });
}
function testConn(){
  busy(true,'bTest');$('testB').innerHTML='';
  api('/test',{method:'POST'}).then(function(r){
    busy(false,'bTest');
    var j=r.json||{};
    if(r.ok&&j.ok){$('testB').innerHTML='<span class="badge bok">TERHUBUNG · '+esc(j.latency_ms||'?')+' ms</span>';}
    else{$('testB').innerHTML='<span class="badge ber">GAGAL'+(j.status?' · HTTP '+esc(j.status):'')+'</span>';}
    pre($('testOut'),j.body!==undefined?j.body:(r.json||r.text));
  });
}
function doSync(){
  busy(true,'bSync');$('syncOut').innerHTML='<span class="mut">Menarik data…</span>';
  api('/sync',{method:'POST'}).then(function(r){
    busy(false,'bSync');
    var j=r.json||{};
    if(r.ok&&j.ok){
      $('syncOut').innerHTML='<span class="badge bok">SINKRON</span> '+
        '<b>'+esc(j.rombel)+'</b> rombel · <b>'+esc(j.siswa)+'</b> siswa'+
        (j.catatan?'<div class="mut" style="margin-top:6px">'+esc(j.catatan)+'</div>':'')+
        (j.samples&&j.samples.length?'<div class="mut" style="margin:8px 0 4px">Contoh data mentah (cek pemetaan field):</div><pre>'+esc(JSON.stringify(j.samples.slice(0,2),null,2))+'</pre>':'');
      loadData();
    }else{
      $('syncOut').innerHTML='<span class="badge ber">GAGAL</span><pre>'+esc(String(j.error||r.text||'').slice(0,800))+'</pre>'+(j.url?'<div class="mut">'+esc(j.url)+'</div>':'');
    }
  });
}
function doLookup(){
  var n=$('nisn').value.trim();if(!n)return;
  busy(true,'bLook');$('lookOut').innerHTML='';
  api('/lookup?nisn='+encodeURIComponent(n)).then(function(r){
    busy(false,'bLook');
    var j=r.json||{};
    if(r.ok&&j.ok){$('lookOut').innerHTML='<span class="badge bok">OK</span><pre>'+esc(JSON.stringify(j.siswa,null,2))+'</pre>';loadData();}
    else{$('lookOut').innerHTML='<span class="badge ber">GAGAL</span><pre>'+esc(String(j.error||r.text||'').slice(0,800))+'</pre>';}
  });
}
function loadData(){
  var q=$('q').value.trim();
  api('/data?kind='+TAB+'&q='+encodeURIComponent(q)).then(function(r){
    var j=r.json||{};var rows=j.rows||[];
    if(!r.ok){$('dataOut').innerHTML='<span class="badge ber">GAGAL</span> '+esc(j.error||r.status);return}
    var h='';
    if(TAB==='rombel'){
      h='<table><tr><th>Rombel</th><th>Tingkat</th><th>Wali</th><th>T.A.</th><th>Siswa</th></tr>';
      rows.forEach(function(x){h+='<tr><td>'+esc(x.nama)+'</td><td>'+esc(x.tingkat)+'</td><td>'+esc(x.wali)+'</td><td>'+esc(x.tahun_ajaran)+'</td><td>'+esc(x.jumlah_siswa)+'</td></tr>'});
      h+='</table>';
    }else if(TAB==='siswa'){
      h='<table><tr><th>NISN</th><th>Nama</th><th>Rombel</th><th>JK</th></tr>';
      rows.forEach(function(x){h+='<tr><td>'+esc(x.nisn)+'</td><td>'+esc(x.nama)+'</td><td>'+esc(x.rombel_nama)+'</td><td>'+esc(x.jenis_kelamin)+'</td></tr>'});
      h+='</table>';
    }else{
      h='<table><tr><th>Waktu</th><th>Jenis</th><th>Status</th><th>Rombel</th><th>Siswa</th><th>Keterangan</th></tr>';
      rows.forEach(function(x){h+='<tr><td>'+esc(x.created_at)+'</td><td>'+esc(x.kind)+'</td><td>'+esc(x.status)+'</td><td>'+esc(x.rombel_count)+'</td><td>'+esc(x.siswa_count)+'</td><td>'+esc(x.message)+'</td></tr>'});
      h+='</table>';
    }
    if(!rows.length)h+='<div class="mut" style="padding:8px 2px">Belum ada data'+(TAB==='log'?'':' — jalankan tombol Tarik Rombel &amp; Siswa di atas')+'.</div>';
    else h+='<div class="mut" style="padding:8px 2px">'+rows.length+' baris</div>';
    $('dataOut').innerHTML=h;
  });
}
function clearData(){
  if(!confirm('Hapus SEMUA data lokal (rombel & siswa) hasil tarikan SMART? Konfigurasi tetap tersimpan.'))return;
  api('/data',{method:'DELETE'}).then(function(){loadData()});
}
function setTab(t){
  TAB=t;
  $('tR').classList.remove('on');$('tS').classList.remove('on');$('tL').classList.remove('on');
  $({rombel:'tR',siswa:'tS',log:'tL'}[t]).classList.add('on');
  loadData();
}
 $('bSave').onclick=saveCfg;$('bTest').onclick=testConn;$('bSync').onclick=doSync;
 $('bLook').onclick=doLookup;$('bRel').onclick=loadData;$('bDel').onclick=clearData;
 $('tR').onclick=function(){setTab('rombel')};
 $('tS').onclick=function(){setTab('siswa')};
 $('tL').onclick=function(){setTab('log')};
var qt=null;
 $('q').oninput=function(){clearTimeout(qt);qt=setTimeout(loadData,300)};
loadCfg();
})();
</script>
</body>
</html>
R90HTML
grep -q '</html>' "$T/smart-page.html" || die "smart-page.html tidak utuh (paste terpotong) — ulangi copy"

# ---------- [C] template backend smart.ts ----------
echo "-- [C] template backend smart.ts"
cat > "$T/smart.ts.tpl" <<'R90TPL'
/* =====================================================================
 * smart.ts · Integrasi SMART — tarik rombel & siswa · r90 · v2.87
 * Klien API eksternal SMART (https://smart.alfurqon.or.id) — READ-ONLY.
 * Dipakai: GET /health · GET /roster (scope roster) · GET /siswa/:nisn (scope siswa)
 *
 * Endpoint lokal (di-mount pada /api/admin/smart):
 *   GET /page · GET /config · PUT /config · POST /test · POST /sync
 *   GET /lookup?nisn= · GET /data?kind=rombel|siswa|log · DELETE /data
 * ===================================================================== */
import { Hono } from 'hono';
/*__GUARD_IMPORT__*/

type Row = Record<string, any>;

const DB_BINDING = '__DB_BINDING__';

export const smartRoutes = new Hono();
export const smartPageHTML: string = __PAGE_HTML__;

/*__AUTH_USE__*/

/*__AUTH_HELPER__*/

const AUTH_ERR = __AUTH_ERR__;

function acctOf(c: any, adm: any): string {
  if (adm && adm.account_id) return String(adm.account_id);
  if (adm && adm.account) return String(adm.account);
  try {
    const h = c.req.header('x-account-id');
    if (h) return String(h);
  } catch { /* abaikan */ }
  return 'default';
}

function nowIso(): string { return new Date().toISOString(); }

function getDB(c: any): any {
  const env = (c && c.env) || {};
  return env[DB_BINDING];
}

function safeStr(v: any, n: number): string {
  if (v === null || v === undefined) return '';
  let s = '';
  try { s = typeof v === 'string' ? v : JSON.stringify(v); } catch { s = String(v); }
  return s.length > n ? s.slice(0, n) : s;
}

function pick(o: Row, keys: string[]): string {
  if (!o || typeof o !== 'object') return '';
  for (const k of keys) {
    const v = o[k];
    if (v !== undefined && v !== null && v !== '') return String(v);
  }
  return '';
}

const K_ID = ['id', 'rombel_id', 'kode', 'uuid', 'slug'];
const K_NAMA_ROMBEL = ['nama', 'nama_rombel', 'name', 'label', 'title', 'rombel'];
const K_TINGKAT = ['tingkat', 'jenjang', 'kelas', 'level', 'grade'];
const K_WALI = ['wali', 'wali_kelas', 'guru', 'homeroom'];
const K_TA = ['tahun_ajaran', 'tahun', 'ta', 'academic_year'];
const K_SISWA_LIST = ['siswa', 'anggota', 'members', 'students', 'data_siswa', 'list_siswa', 'peserta_didik'];
const K_NISN = ['nisn', 'NISN', 'nis', 'nomor_induk', 'no_induk'];
const K_NAMA_SISWA = ['nama', 'nama_siswa', 'name', 'nama_lengkap', 'nama_peserta_didik'];
const K_JK = ['jenis_kelamin', 'jk', 'gender', 'sex'];

interface Cfg {
  account_id: string;
  base_url: string;
  api_prefix: string;
  token: string;
  school_filter: string;
  sign_secret: string;
  last_health: string;
  last_health_at: string;
  last_sync_at: string;
  last_sync_counts: string;
  updated_at: string;
}

async function loadCfg(DB: any, accountId: string): Promise<Cfg> {
  const row = await DB.prepare('SELECT * FROM smart_config WHERE account_id = ?').bind(accountId).first();
  const base: Cfg = {
    account_id: accountId,
    base_url: 'https://smart.alfurqon.or.id',
    api_prefix: '/api/ext/v1',
    token: '',
    school_filter: '',
    sign_secret: '',
    last_health: '',
    last_health_at: '',
    last_sync_at: '',
    last_sync_counts: '',
    updated_at: '',
  };
  if (!row) return base;
  return {
    account_id: accountId,
    base_url: String(row.base_url || base.base_url),
    api_prefix: String(row.api_prefix || base.api_prefix),
    token: String(row.token || ''),
    school_filter: String(row.school_filter || ''),
    sign_secret: String(row.sign_secret || ''),
    last_health: String(row.last_health || ''),
    last_health_at: String(row.last_health_at || ''),
    last_sync_at: String(row.last_sync_at || ''),
    last_sync_counts: String(row.last_sync_counts || ''),
    updated_at: String(row.updated_at || ''),
  };
}

async function saveCfg(DB: any, cfg: Cfg): Promise<void> {
  await DB.prepare(
    'INSERT INTO smart_config (account_id, base_url, api_prefix, token, school_filter, sign_secret, last_health, last_health_at, last_sync_at, last_sync_counts, updated_at) ' +
    'VALUES (?,?,?,?,?,?,?,?,?,?,?) ' +
    'ON CONFLICT(account_id) DO UPDATE SET base_url=excluded.base_url, api_prefix=excluded.api_prefix, token=excluded.token, ' +
    'school_filter=excluded.school_filter, sign_secret=excluded.sign_secret, last_health=excluded.last_health, last_health_at=excluded.last_health_at, ' +
    'last_sync_at=excluded.last_sync_at, last_sync_counts=excluded.last_sync_counts, updated_at=excluded.updated_at'
  ).bind(cfg.account_id, cfg.base_url, cfg.api_prefix, cfg.token, cfg.school_filter, cfg.sign_secret,
    cfg.last_health, cfg.last_health_at, cfg.last_sync_at, cfg.last_sync_counts, cfg.updated_at).run();
}

async function logSync(DB: any, accountId: string, kind: string, status: string, message: string, nR: number, nS: number): Promise<void> {
  await DB.prepare('INSERT INTO smart_sync_log (account_id, kind, status, message, rombel_count, siswa_count, created_at) VALUES (?,?,?,?,?,?,?)')
    .bind(accountId, kind, status, safeStr(message, 280), nR, nS, nowIso()).run();
}

function maskCfg(cfg: Cfg): Row {
  return {
    base_url: cfg.base_url,
    api_prefix: cfg.api_prefix,
    school_filter: cfg.school_filter,
    has_token: !!cfg.token,
    token: cfg.token ? '····' + cfg.token.slice(-4) : '',
    sign_secret_set: !!cfg.sign_secret,
    last_health: cfg.last_health,
    last_health_at: cfg.last_health_at,
    last_sync_at: cfg.last_sync_at,
    last_sync_counts: cfg.last_sync_counts,
    updated_at: cfg.updated_at,
  };
}

async function hmacHex(secret: string, msg: string): Promise<string> {
  const enc = new TextEncoder();
  const key = await crypto.subtle.importKey('raw', enc.encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  const sig = await crypto.subtle.sign('HMAC', key, enc.encode(msg));
  const bytes = new Uint8Array(sig);
  let hex = '';
  for (let i = 0; i < bytes.length; i++) hex += bytes[i].toString(16).padStart(2, '0');
  return hex;
}

async function smartFetch(cfg: Cfg, p: string): Promise<Row> {
  const base = String(cfg.base_url || '').replace(/\/+$/, '');
  const prefix = String(cfg.api_prefix || '/api/ext/v1').replace(/\/+$/, '');
  const url = base + prefix + p;
  const t0 = Date.now();
  const headers: Record<string, string> = { Authorization: 'Bearer ' + (cfg.token || '') };
  const ts = Math.floor(Date.now() / 1000).toString();
  headers['X-DJN-Timestamp'] = ts;
  if (cfg.sign_secret) {
    headers['X-DJN-Signature'] = await hmacHex(cfg.sign_secret, ts + ':GET:' + p);
  }
  try {
    const res = await fetch(url, { headers });
    const text = await res.text();
    let json: any = null;
    try { json = JSON.parse(text); } catch { /* respons bukan JSON */ }
    return { ok: res.ok, status: res.status, json, text, latency: Date.now() - t0, url };
  } catch (e: any) {
    return { ok: false, status: 0, json: null, text: safeStr(e && e.message ? e.message : e, 300), latency: Date.now() - t0, url };
  }
}

function findArray(payload: any): any[] | null {
  if (Array.isArray(payload)) return payload;
  if (!payload || typeof payload !== 'object') return null;
  const prefer = ['roster', 'rombel', 'data', 'results', 'items', 'list'];
  for (const k of prefer) {
    const v = payload[k];
    if (Array.isArray(v) && v.length) return v;
  }
  for (const k of Object.keys(payload)) {
    const v = payload[k];
    if (Array.isArray(v) && v.length && v.every((x: any) => x && typeof x === 'object')) return v;
  }
  return null;
}

function stmtSiswa(DB: any, accountId: string, s: any, rombelId: string, rombelNama: string, ts: string): any {
  if (!s || typeof s !== 'object') return null;
  const nisn = pick(s, K_NISN);
  const nama = pick(s, K_NAMA_SISWA);
  if (!nisn && !nama) return null;
  const key = nisn || 'nonisn-' + nama.toLowerCase().replace(/[^a-z0-9]+/g, '-');
  return DB.prepare('INSERT OR REPLACE INTO smart_siswa (account_id, nisn, nama, rombel_id, rombel_nama, jenis_kelamin, raw, synced_at) VALUES (?,?,?,?,?,?,?,?)')
    .bind(accountId, key, nama,
      rombelId || pick(s, ['rombel_id', 'id_rombel']),
      rombelNama || pick(s, ['rombel_nama', 'nama_rombel', 'rombel', 'kelas']),
      pick(s, K_JK), safeStr(s, 4000), ts);
}

smartRoutes.get('/page', (c: any) => c.html(smartPageHTML));

smartRoutes.get('/config', async (c: any) => {
  const adm = await guard(c);
  if (!adm) return c.json({ ok: false, error: AUTH_ERR }, 401);
  const DB = getDB(c);
  const cfg = await loadCfg(DB, acctOf(c, adm));
  return c.json({ ok: true, cfg: maskCfg(cfg) });
});

smartRoutes.put('/config', async (c: any) => {
  const adm = await guard(c);
  if (!adm) return c.json({ ok: false, error: AUTH_ERR }, 401);
  const DB = getDB(c);
  const body = await c.req.json().catch(() => ({} as Row));
  const cfg = await loadCfg(DB, acctOf(c, adm));
  if (body && typeof body.base_url === 'string' && body.base_url.trim()) cfg.base_url = body.base_url.trim();
  if (body && typeof body.api_prefix === 'string' && body.api_prefix.trim()) cfg.api_prefix = body.api_prefix.trim();
  if (body && typeof body.school_filter === 'string') cfg.school_filter = body.school_filter.trim();
  if (body && typeof body.token === 'string' && body.token.trim() && body.token.indexOf('····') < 0) cfg.token = body.token.trim();
  if (body && typeof body.sign_secret === 'string' && body.sign_secret.trim()) cfg.sign_secret = body.sign_secret.trim();
  cfg.updated_at = nowIso();
  await saveCfg(DB, cfg);
  return c.json({ ok: true, cfg: maskCfg(cfg) });
});

smartRoutes.post('/test', async (c: any) => {
  const adm = await guard(c);
  if (!adm) return c.json({ ok: false, error: AUTH_ERR }, 401);
  const DB = getDB(c);
  const cfg = await loadCfg(DB, acctOf(c, adm));
  if (!cfg.token) return c.json({ ok: false, error: 'Token SMART belum diisi — isi dulu di bagian Konfigurasi.' });
  const r = await smartFetch(cfg, '/health');
  await saveCfg(DB, { ...cfg, last_health: safeStr(r.json || r.text, 280), last_health_at: nowIso() });
  return c.json({ ok: r.ok, status: r.status, latency_ms: r.latency, url: r.url, body: r.json !== null ? r.json : safeStr(r.text, 400) });
});

smartRoutes.post('/sync', async (c: any) => {
  const adm = await guard(c);
  if (!adm) return c.json({ ok: false, error: AUTH_ERR }, 401);
  const DB = getDB(c);
  const accountId = acctOf(c, adm);
  const cfg = await loadCfg(DB, accountId);
  if (!cfg.token) return c.json({ ok: false, error: 'Token SMART belum diisi — isi dulu di bagian Konfigurasi.' });
  let qs = '';
  if (cfg.school_filter) {
    const f = encodeURIComponent(cfg.school_filter);
    qs = '?sekolah=' + f + '&school=' + f;
  }
  const r = await smartFetch(cfg, '/roster' + qs);
  if (!r.ok) {
    await logSync(DB, accountId, 'sync', 'gagal', 'HTTP ' + r.status + ' ' + safeStr(r.text, 200), 0, 0);
    return c.json({ ok: false, status: r.status, url: r.url, error: safeStr(r.text, 600) || 'Permintaan ke SMART gagal (HTTP ' + r.status + ').' });
  }
  const arr = findArray(r.json);
  if (!arr) {
    return c.json({ ok: false, url: r.url, error: 'Format respons /roster belum dikenali (tidak ada array). Salin contoh JSON di bawah dan kirim ke developer untuk dipetakan di r90.1.', sample: safeStr(r.json, 1600) });
  }
  const ts = nowIso();
  const stmts: any[] = [];
  const samples: any[] = [];
  let nR = 0;
  let nS = 0;
  for (const item of arr) {
    if (!item || typeof item !== 'object') continue;
    if (samples.length < 3) samples.push(item);
    let siswaArr: any[] | null = null;
    for (const k of K_SISWA_LIST) {
      const v = item[k];
      if (Array.isArray(v) && v.length) { siswaArr = v; break; }
    }
    if (!siswaArr && pick(item, K_NISN)) {
      const st = stmtSiswa(DB, accountId, item, '', '', ts);
      if (st) { stmts.push(st); nS++; }
      continue;
    }
    const id = pick(item, K_ID) || 'rombel-' + (nR + 1);
    const nama = pick(item, K_NAMA_ROMBEL) || id;
    stmts.push(DB.prepare('INSERT OR REPLACE INTO smart_rombel (account_id, id, nama, tingkat, jenjang, wali, tahun_ajaran, jumlah_siswa, raw, synced_at) VALUES (?,?,?,?,?,?,?,?,?,?)')
      .bind(accountId, id, nama, pick(item, K_TINGKAT), pick(item, ['jenjang']), pick(item, K_WALI), pick(item, K_TA),
        siswaArr ? siswaArr.length : 0, safeStr(item, 4000), ts));
    nR++;
    if (siswaArr) {
      for (const s of siswaArr) {
        const st = stmtSiswa(DB, accountId, s, id, nama, ts);
        if (st) { stmts.push(st); nS++; }
      }
    }
    if (stmts.length >= 50) { await DB.batch(stmts.splice(0, 50)); }
  }
  if (r.json && typeof r.json === 'object') {
    for (const k of ['siswa', 'students', 'anggota', 'peserta_didik']) {
      const v = r.json[k];
      if (Array.isArray(v) && v.length) {
        for (const s of v) {
          const st = stmtSiswa(DB, accountId, s, '', '', ts);
          if (st) { stmts.push(st); nS++; }
        }
      }
    }
  }
  while (stmts.length) { await DB.batch(stmts.splice(0, 50)); }
  await saveCfg(DB, { ...cfg, last_sync_at: ts, last_sync_counts: JSON.stringify({ rombel: nR, siswa: nS }) });
  await logSync(DB, accountId, 'sync', 'sukses', nR + ' rombel, ' + nS + ' siswa', nR, nS);
  return c.json({
    ok: true,
    rombel: nR,
    siswa: nS,
    url: r.url,
    samples,
    catatan: nS ? '' : 'Roster tidak memuat daftar siswa. Gunakan tombol Tarik Siswa by NISN, atau kirim contoh JSON ke developer.',
  });
});

smartRoutes.get('/lookup', async (c: any) => {
  const adm = await guard(c);
  if (!adm) return c.json({ ok: false, error: AUTH_ERR }, 401);
  const DB = getDB(c);
  const accountId = acctOf(c, adm);
  const cfg = await loadCfg(DB, accountId);
  const nisn = String(c.req.query('nisn') || '').trim();
  if (!nisn) return c.json({ ok: false, error: 'Parameter nisn wajib diisi.' });
  if (!cfg.token) return c.json({ ok: false, error: 'Token SMART belum diisi — isi dulu di bagian Konfigurasi.' });
  const r = await smartFetch(cfg, '/siswa/' + encodeURIComponent(nisn));
  if (!r.ok) {
    await logSync(DB, accountId, 'lookup', 'gagal', 'NISN ' + nisn + ' HTTP ' + r.status, 0, 0);
    return c.json({ ok: false, status: r.status, url: r.url, error: safeStr(r.text, 600) || 'Permintaan gagal.' });
  }
  let s = r.json;
  if (s && typeof s === 'object' && !Array.isArray(s)) {
    s = s.data || s.siswa || s;
  }
  const ts = nowIso();
  const st = stmtSiswa(DB, accountId, s, '', '', ts);
  if (st) await DB.batch([st]);
  await logSync(DB, accountId, 'lookup', 'sukses', 'NISN ' + nisn, 0, st ? 1 : 0);
  return c.json({ ok: true, siswa: s, url: r.url });
});

smartRoutes.get('/data', async (c: any) => {
  const adm = await guard(c);
  if (!adm) return c.json({ ok: false, error: AUTH_ERR }, 401);
  const DB = getDB(c);
  const accountId = acctOf(c, adm);
  const kind = String(c.req.query('kind') || 'rombel');
  const q = String(c.req.query('q') || '').trim().replace(/[%_]/g, '');
  const like = q ? '%' + q + '%' : '';
  const limit = Math.min(parseInt(String(c.req.query('limit') || '200'), 10) || 200, 500);
  let res: any;
  if (kind === 'siswa') {
    res = q
      ? await DB.prepare('SELECT nisn, nama, rombel_nama, jenis_kelamin, synced_at FROM smart_siswa WHERE account_id=? AND (nama LIKE ? OR nisn LIKE ? OR rombel_nama LIKE ?) ORDER BY nama LIMIT ?').bind(accountId, like, like, like, limit).all()
      : await DB.prepare('SELECT nisn, nama, rombel_nama, jenis_kelamin, synced_at FROM smart_siswa WHERE account_id=? ORDER BY nama LIMIT ?').bind(accountId, limit).all();
  } else if (kind === 'log') {
    res = await DB.prepare('SELECT kind, status, message, rombel_count, siswa_count, created_at FROM smart_sync_log WHERE account_id=? ORDER BY id DESC LIMIT 40').bind(accountId).all();
  } else {
    res = q
      ? await DB.prepare('SELECT id, nama, tingkat, wali, tahun_ajaran, jumlah_siswa, synced_at FROM smart_rombel WHERE account_id=? AND (nama LIKE ? OR tingkat LIKE ? OR wali LIKE ?) ORDER BY nama LIMIT ?').bind(accountId, like, like, like, limit).all()
      : await DB.prepare('SELECT id, nama, tingkat, wali, tahun_ajaran, jumlah_siswa, synced_at FROM smart_rombel WHERE account_id=? ORDER BY nama LIMIT ?').bind(accountId, limit).all();
  }
  return c.json({ ok: true, kind, rows: (res && res.results) || [] });
});

smartRoutes.delete('/data', async (c: any) => {
  const adm = await guard(c);
  if (!adm) return c.json({ ok: false, error: AUTH_ERR }, 401);
  const DB = getDB(c);
  const accountId = acctOf(c, adm);
  await DB.batch([
    DB.prepare('DELETE FROM smart_rombel WHERE account_id=?').bind(accountId),
    DB.prepare('DELETE FROM smart_siswa WHERE account_id=?').bind(accountId),
  ]);
  await logSync(DB, accountId, 'hapus', 'sukses', 'data lokal dihapus', 0, 0);
  return c.json({ ok: true });
});
R90TPL
grep -q "smartRoutes.delete('/data'" "$T/smart.ts.tpl" || die "smart.ts.tpl tidak utuh (paste terpotong) — ulangi copy"

# ---------- [D] mesin patch ----------
echo "-- [D] mesin patch"
cat > "$T/r90_patch.mjs" <<'R90MJS'
#!/usr/bin/env node
/* r90_patch.mjs — mesin patch r90. Dipanggil oleh r90.sh bagian [E] (R90_ROOT, R90_BK). */
import fs from 'node:fs';
import path from 'node:path';

const ROOT = process.env.R90_ROOT || '/opt/fcam-rebuilt';
const T = '/tmp/r90';
const BK = process.env.R90_BK || '/root/r90-backup';
const state = { edited: [], added: [], auth: 'deny', smartFile: '', notes: [] };
let ctx = [];

const exists = (p) => { try { fs.accessSync(p); return true; } catch { return false; } };
const rd = (p) => fs.readFileSync(p, 'utf8');
const wr = (p, s) => fs.writeFileSync(p, s);
function rel(fromDir, toFile) {
  let r = path.relative(fromDir, toFile).replace(/\\/g, '/').replace(/\.ts$/, '');
  if (!r.startsWith('.')) r = './' + r;
  return r;
}
function backup(f) {
  if (!state.edited.includes(f)) {
    state.edited.push(f);
    fs.copyFileSync(f, path.join(BK, path.basename(f)));
  }
}
function walk(dir, depth, out) {
  if (depth < 0) return;
  let es = [];
  try { es = fs.readdirSync(dir, { withFileTypes: true }); } catch { return; }
  for (const e of es) {
    if (['node_modules', '.git', 'dist', 'build', '.wrangler', '.vite', 'coverage', '.cache'].includes(e.name)) continue;
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walk(p, depth - 1, out);
    else out.push(p);
  }
}
const files = [];
walk(ROOT, 5, files);
const okSteps = [];
const failSteps = [];
function say(ok, id, msg) {
  const line = (ok ? '[OK] ' : '[GAGAL] ') + id + (msg ? ' :: ' + msg : '');
  console.log(line);
  (ok ? okSteps : failSteps).push(line);
}
function finish(code) {
  try {
    fs.mkdirSync(BK, { recursive: true });
    wr(path.join(T, 'state.json'), JSON.stringify(state, null, 2));
    wr(path.join(T, 'meta.json'), JSON.stringify({ entry: state.entry || '', dbBinding: state.dbBinding || 'DB', dbName: state.dbName || 'sekolah-lens-v2', auth: state.auth }, null, 2));
    wr(path.join(T, 'konteks.txt'), ctx.join('\n\n'));
  } catch { }
  if (state.notes.length) console.log(state.notes.join('\n'));
  console.log('\n=== RINGKASAN PATCH: ' + okSteps.length + ' OK, ' + failSteps.length + ' GAGAL ===');
  process.exit(code);
}

try {
  /* 1. konfigurasi wrangler + entry */
  let cfgText = '';
  for (const c of ['wrangler.jsonc', 'wrangler.json']) {
    if (exists(path.join(ROOT, c))) { cfgText = rd(path.join(ROOT, c)); break; }
  }
  let entry = '';
  let dbBinding = 'DB';
  let dbName = 'sekolah-lens-v2';
  if (cfgText) {
    const sec = (key) => { const i = cfgText.indexOf('"' + key + '"'); return i < 0 ? '' : cfgText.slice(i, i + 1200); };
    const d1 = sec('d1_databases');
    dbBinding = (d1.match(/"binding"\s*:\s*"([^"]+)"/) || [])[1] || 'DB';
    dbName = (d1.match(/"database_name"\s*:\s*"([^"]+)"/) || [])[1] || 'sekolah-lens-v2';
    const mainRel = (cfgText.match(/"main"\s*:\s*"([^"]+)"/) || [])[1] || '';
    if (mainRel && exists(path.join(ROOT, mainRel))) entry = path.join(ROOT, mainRel);
  }
  if (!entry) {
    for (const c of ['src/index.ts', 'index.ts', 'src/worker.ts', 'src/worker/index.ts', 'src/server/index.ts']) {
      if (exists(path.join(ROOT, c))) { entry = path.join(ROOT, c); break; }
    }
  }
  if (!entry) {
    const c = files.find((f) => /(^|\/)(index|worker|server)\.ts$/.test(f) && /export default/.test(rd(f)));
    if (c) entry = c;
  }
  state.entry = entry;
  state.dbBinding = dbBinding;
  state.dbName = dbName;
  if (!entry) { say(false, '1.entry', 'file entry worker tidak ditemukan'); finish(2); }
  say(true, '1.entry', entry.slice(ROOT.length + 1) + ' · DB binding=' + dbBinding + ' · nama D1=' + dbName);

  /* 2. framework */
  let pkg = {};
  try { pkg = JSON.parse(rd(path.join(ROOT, 'package.json'))); } catch { }
  const deps = Object.assign({}, pkg.dependencies || {}, pkg.devDependencies || {});
  if (!deps.hono) say(false, '2.framework', 'hono tidak ada di package.json — hook backend dibatalkan, kirim LAPORAN');
  else say(true, '2.framework', 'hono ' + deps.hono + (pkg.scripts && pkg.scripts.build ? ' · build: ' + pkg.scripts.build : ''));

  /* 3. lokasi modul */
  const adminFile = files.find((f) => /(^|\/)admin\.ts$/.test(f)) || '';
  const utilFile = files.find((f) => /(^|\/)util\.ts$/.test(f)) || '';
  const dataFile = files.find((f) => /(^|\/)data\.ts$/.test(f)) || '';
  say(true, '3.modul', [adminFile && 'admin.ts', utilFile && 'util.ts', dataFile && 'data.ts'].filter(Boolean).map((f) => f.slice(ROOT.length + 1)).join(' · ') || 'tidak ketemu (tidak fatal)');

  /* 4. deteksi auth */
  const entryText = rd(entry);
  const adminText = adminFile ? rd(adminFile) : '';
  const dataText = dataFile ? rd(dataFile) : '';
  const AUTHY = /auth|admin|session|guard|token|login|jwt|verify|protect/i;
  function coversPath(pt) {
    if (!pt) return false;
    if (pt === '*' || pt === '/*') return true;
    let p = String(pt).replace(/\/+$/, '');
    if (p.endsWith('/*')) p = p.slice(0, -2);
    if (p === '' || p === '/') return true;
    const tgt = '/api/admin/smart';
    return tgt === p || tgt.startsWith(p + '/');
  }
  let authMode = 'deny';
  let guardName = '';
  let guardFile = '';
  let m;
  if (deps.hono) {
    const useRe = /\.use\(\s*['"`]([^'"`]+)['"`]\s*,\s*([A-Za-z_$][\w$]*)/g;
    while ((m = useRe.exec(entryText))) {
      if (AUTHY.test(m[2]) && coversPath(m[1])) { authMode = 'inherit'; break; }
    }
    if (authMode === 'deny') {
      const chainRe = /\.(get|post|put|delete|patch)\(\s*['"`][^'"`]+['"`]\s*,\s*([A-Za-z_$][\w$]*)\s*,/g;
      const seen = new Set();
      while ((m = chainRe.exec(adminText + '\n' + dataText))) {
        if (AUTHY.test(m[2]) && !/^(cors|logger|cache|compress|pretty|secure)/i.test(m[2])) seen.add(m[2]);
      }
      if (seen.size) { authMode = 'chain'; guardName = [...seen][0]; }
    }
    if (authMode === 'deny') {
      const helpRe = /\b([A-Za-z_$][\w$]*)\s*\(\s*c\s*\)/g;
      const seen = new Set();
      while ((m = helpRe.exec(adminText + '\n' + dataText))) {
        if (AUTHY.test(m[1])) seen.add(m[1]);
      }
      if (seen.size) { authMode = 'helper'; guardName = [...seen][0]; }
    }
    if (guardName) {
      const defRe = new RegExp('export\\s+(?:async\\s+)?(?:function|const)\\s+' + guardName + '\\b');
      for (const f of files.filter((x) => /\.ts$/.test(x))) {
        try { if (defRe.test(rd(f))) { guardFile = f; break; } } catch { }
      }
    }
  }
  if ((authMode === 'chain' || authMode === 'helper') && !guardFile) { authMode = 'deny'; guardName = ''; }
  state.auth = authMode;
  say(true, '4.auth', authMode + (guardName ? ' → ' + guardName + ' (' + (guardFile ? guardFile.slice(ROOT.length + 1) : '') + ')' : ''));

  /* 5. tulis smart.ts */
  let smartFile = '';
  if (deps.hono) {
    const smartDir = adminFile ? path.dirname(adminFile) : path.dirname(entry);
    smartFile = path.join(smartDir, 'smart.ts');
    let tpl = rd(path.join(T, 'smart.ts.tpl'));
    const html = rd(path.join(T, 'smart-page.html'));
    let guardImport = '';
    let authUse = '';
    let authHelper = '';
    let authErr = "'Tidak berwenang (401).'";
    if (authMode === 'chain' && guardFile) {
      guardImport = 'import { ' + guardName + ' as __guard } from ' + JSON.stringify(rel(smartDir, guardFile)) + ';';
      authUse = "smartRoutes.use('*', __guard);";
      authHelper = "async function guard(c: any): Promise<any> { return { via: 'middleware' }; }";
    } else if (authMode === 'helper' && guardFile) {
      guardImport = 'import { ' + guardName + ' as __guard } from ' + JSON.stringify(rel(smartDir, guardFile)) + ';';
      authHelper = 'async function guard(c: any): Promise<any> { try { const a = await __guard(c); if (a instanceof Response) return null; return a || null; } catch { return null; } }';
    } else if (authMode === 'inherit') {
      authHelper = "async function guard(c: any): Promise<any> { return { via: 'app-middleware' }; }";
    } else {
      authHelper = 'async function guard(c: any): Promise<any> { return null; }';
      authErr = "'Auth admin belum terpasang otomatis (mode DENY) — endpoint dikunci. Kirim LAPORAN r90 untuk pemasangan auth di r90.1.'";
    }
    tpl = tpl.split('__PAGE_HTML__').join(JSON.stringify(html))
      .split('__DB_BINDING__').join(dbBinding)
      .split('/*__GUARD_IMPORT__*/').join(guardImport)
      .split('/*__AUTH_USE__*/').join(authUse)
      .split('/*__AUTH_HELPER__*/').join(authHelper)
      .split('__AUTH_ERR__').join(authErr);
    if (exists(smartFile)) backup(smartFile);
    else state.added.push(smartFile);
    wr(smartFile, tpl);
    state.smartFile = smartFile;
    say(true, '5.smart.ts', smartFile.slice(ROOT.length + 1) + ' · auth=' + authMode + ' · ' + tpl.length + ' byte');
  }

  /* 6. hook entry */
  if (deps.hono && smartFile) {
    let txt = rd(entry);
    if (txt.includes('smartRoutes')) {
      say(true, '6.hook', 'sudah terpasang sebelumnya (skip)');
    } else {
      const am = /const\s+([A-Za-z_$][\w$]*)\s*=\s*new Hono\b/.exec(txt);
      if (!am) {
        say(false, '6.hook', 'pola "const app = new Hono" tidak ketemu di entry — kirim LAPORAN');
        state.notes.push('ENTRY_HEAD:\n' + txt.split('\n').slice(0, 30).join('\n'));
      } else {
        const app = am[1];
        const isTs = entry.endsWith('.ts');
        const imp = 'import { smartRoutes, smartPageHTML } from ' + JSON.stringify(rel(path.dirname(entry), smartFile)) + ';';
        txt = '/* r90: integrasi SMART */\n' + imp + '\n' + txt;
        const mount = '\n/* r90: mount API & halaman integrasi SMART */\n'
          + app + ".route('/api/admin/smart', smartRoutes" + (isTs ? ' as any' : '') + ");\n"
          + app + ".get('/smart', " + (isTs ? '(c: any)' : '(c)') + " => c.html(smartPageHTML));\n";
        const fb = txt.search(new RegExp(app + '\\.(get|all|use|on)\\(\\s*[\'"`]\\*[\'"`]'));
        let pos;
        if (fb >= 0) {
          pos = txt.lastIndexOf('\n', fb) + 1;
        } else {
          const edm = /^export\s+default\b/m.exec(txt);
          pos = edm ? edm.index : txt.length;
        }
        txt = txt.slice(0, pos) + mount + txt.slice(pos);
        backup(entry);
        wr(entry, txt);
        say(true, '6.hook', 'mount /api/admin/smart + /smart di ' + entry.slice(ROOT.length + 1));
      }
    }
  }

  /* 7. versi aplikasi */
  const stFile = files.find((f) => /(^|\/)settings\.ts$/.test(f) && /APP_VERSION/.test(rd(f))) || '';
  if (!stFile) say(false, '7.versi', 'settings.ts dengan APP_VERSION tidak ketemu (non-fatal)');
  else {
    let t = rd(stFile);
    const vm = /(APP_VERSION\s*[:=]\s*['"])(\d+\.\d+(?:\.\d+)?)(['"])/.exec(t);
    if (vm && vm[2] === '2.87') say(true, '7.versi', 'sudah 2.87 (skip)');
    else if (vm) { backup(stFile); t = t.replace(vm[0], vm[1] + '2.87' + vm[3]); wr(stFile, t); say(true, '7.versi', vm[2] + ' → 2.87 (' + stFile.slice(ROOT.length + 1) + ')'); }
    else say(false, '7.versi', 'pola APP_VERSION tidak cocok (non-fatal)');
  }

  /* 8. service worker */
  const swCands = ['public/sw.js', 'sw.js', 'src/sw.js', 'www/sw.js'].map((c) => path.join(ROOT, c)).filter(exists);
  if (!swCands.length) say(false, '8.sw', 'sw.js tidak ketemu (non-fatal)');
  else {
    const sw = swCands[0];
    let t = rd(sw);
    if (t.includes('/api/admin/smart')) say(true, '8.sw', 'sudah dikecualikan (skip)');
    else {
      let changed = false;
      let bumped = false;
      const lines = t.split('\n');
      const vi = lines.findIndex((l) => /(VERSION|CACHE|version|cache)/i.test(l) && l.includes('18'));
      if (vi >= 0) { lines[vi] = lines[vi].replace('18', '19'); bumped = true; changed = true; }
      t = lines.join('\n');
      let excluded = false;
      const fm = /addEventListener\(\s*['"]fetch['"]\s*,\s*(?:async\s+)?(?:function\s*\(\s*(\w+)\s*\)|\(\s*(\w+)\s*\)\s*=>)/.exec(t);
      if (fm) {
        const ev = fm[1] || fm[2] || 'event';
        const after = t.indexOf(fm[0]) + fm[0].length;
        const braceM = /^\s*\{/.exec(t.slice(after));
        if (braceM) {
          const at = after + braceM[0].length;
          const ins = '\n  /* r90: jangan intersep halaman & API integrasi SMART */\n  try { const __u = new URL(' + ev + '.request.url); if (__u.pathname === \'/smart\' || __u.pathname.indexOf(\'/api/admin/smart\') === 0) return; } catch (e) {}\n';
          t = t.slice(0, at) + ins + t.slice(at);
          changed = true;
          excluded = true;
        }
      }
      if (changed) { backup(sw); wr(sw, t); say(true, '8.sw', sw.slice(ROOT.length + 1) + (bumped ? ' · v18→v19' : '') + (excluded ? ' · exclude /smart' : '')); }
      else say(false, '8.sw', 'pola fetch/version tidak dikenali — SW tidak diubah (non-fatal)');
    }
  }

  /* 9. file migrasi */
  let migDir = (cfgText.match(/"migrations_dir"\s*:\s*"([^"]+)"/) || [])[1] || '';
  let migAbs = '';
  if (migDir && exists(path.join(ROOT, migDir))) migAbs = path.join(ROOT, migDir);
  if (!migAbs) {
    const c = files.filter((f) => /\/\d{3,4}_[^/]+\.sql$/.test(f));
    if (c.length) migAbs = path.dirname(c[0]);
  }
  if (!migAbs) say(false, '9.migrasi', 'folder migrasi tidak ketemu — SQL tetap dieksekusi langsung oleh bagian [E]');
  else {
    let names = [];
    try { names = fs.readdirSync(migAbs); } catch { }
    if (names.some((f) => /_smart_integration\.sql$/.test(f))) {
      say(true, '9.migrasi', 'sudah ada (skip)');
    } else {
      let next = '0020';
      try {
        const nums = names.map((f) => parseInt((f.match(/^(\d{3,4})_/) || [])[1] || '0', 10)).filter((n) => n > 0);
        if (nums.length) next = String(Math.max(...nums) + 1).padStart(4, '0');
      } catch { }
      const dest = path.join(migAbs, next + '_smart_integration.sql');
      fs.copyFileSync(path.join(T, 'r90.sql'), dest);
      if (!state.added.includes(dest)) state.added.push(dest);
      say(true, '9.migrasi', dest.slice(ROOT.length + 1));
    }
  }

  /* 10. konteks developer */
  const grepLines = (f, re, max) => rd(f).split('\n').map((l, i) => [i + 1, l]).filter((x) => re.test(x[1])).slice(0, max).map((x) => x[0] + ': ' + x[1].trim().slice(0, 150)).join('\n');
  ctx.push('== entry routes ==\n' + grepLines(entry, /\.(get|post|put|delete|use|route|all|on)\(/, 30));
  if (adminFile) ctx.push('== admin.ts routes ==\n' + grepLines(adminFile, /\.(get|post|put|delete|use|route|all)\(/, 25));
  if (adminFile) ctx.push('== admin.ts auth ==\n' + grepLines(adminFile, /admin|auth|session|token|Bearer|cookie/i, 20));
  ctx.push('== dependencies ==\n' + Object.keys(deps).join(', '));
  const screens = files.filter((f) => /\/src\/screens\/[^/]+\.tsx$/.test(f)).map((f) => path.basename(f));
  if (screens.length) ctx.push('== src/screens ==\n' + screens.join(', '));
} catch (e) {
  say(false, 'patcher', String((e && e.message) || e));
  finish(1);
}
finish(failSteps.length ? 1 : 0);
R90MJS
node --check "$T/r90_patch.mjs" || die "r90_patch.mjs rusak (paste terpotong?) — ulangi copy bagian [D]"

# ---------- [E] eksekusi ----------
echo "-- [E] eksekusi: patch → D1 → build → deploy → verifikasi"
ROOT="/opt/fcam-rebuilt"
TS="$(date +%Y%m%d-%H%M%S)"
BK="/root/r90-backup-$TS"
DOMAIN="https://focas.alfurqon.or.id"
GAGAL=0
ok(){ echo "[OK] $*"; }
gagal(){ echo "[GAGAL] $*"; GAGAL=$((GAGAL+1)); }
info(){ echo "-- $*"; }

[ -d "$ROOT" ] || die "folder $ROOT tidak ada"
cd "$ROOT" || die "tidak bisa cd $ROOT"
command -v node >/dev/null 2>&1 || die "node tidak ditemukan"
[ -x ./node_modules/.bin/wrangler ] || die "./node_modules/.bin/wrangler tidak ada"
ok "[0] preflight"

mkdir -p "$BK"
R90_ROOT="$ROOT" R90_BK="$BK" node "$T/r90_patch.mjs" 2>&1 | tee "$T/patch-log.txt"
P_EXIT="${PIPESTATUS[0]}"
ENTRY="$(node -e 'try{console.log(require("/tmp/r90/meta.json").entry||"")}catch(e){console.log("")}')"
DB_NAME="$(node -e 'try{console.log(require("/tmp/r90/meta.json").dbName||"sekolah-lens-v2")}catch(e){console.log("sekolah-lens-v2")}')"
[ -n "$ENTRY" ] || die "entry worker tidak ketemu — kirim LAPORAN (konteks: $T/konteks.txt)"
if [ "$P_EXIT" != "0" ]; then
  echo ">> Ada langkah GAGAL — build tetap dicoba. Bila build gagal: bash /root/r90-revert.sh"
fi

node -e '
const fs = require("fs");
const path = require("path");
let st = { edited: [], added: [] };
try { st = JSON.parse(fs.readFileSync("/tmp/r90/state.json", "utf8")); } catch (e) {}
const bk = process.argv[1];
let s = "#!/usr/bin/env bash\nset -e\ncd /opt/fcam-rebuilt\n";
for (const f of st.edited) { s += "cp " + JSON.stringify(path.join(bk, path.basename(f))) + " " + JSON.stringify(f) + "\n"; }
for (const f of st.added) { s += "rm -f " + JSON.stringify(f) + "\n"; }
s += "npm run build 2>/dev/null || true\n./node_modules/.bin/wrangler deploy\necho r90 dipulihkan.\n";
fs.writeFileSync("/root/r90-revert.sh", s);
console.log("[OK] [1b] /root/r90-revert.sh siap (" + st.edited.length + " backup, " + st.added.length + " file baru)");
' "$BK"
chmod +x /root/r90-revert.sh 2>/dev/null || true

info "membuat tabel di D1 ($DB_NAME)…"
./node_modules/.bin/wrangler d1 execute "$DB_NAME" --remote --file "$T/r90.sql" --yes >"$T/d1-log.txt" 2>&1
D1X=$?
if [ "$D1X" != "0" ]; then
  info "retry tanpa --yes…"
  ./node_modules/.bin/wrangler d1 execute "$DB_NAME" --remote --file "$T/r90.sql" </dev/null >>"$T/d1-log.txt" 2>&1
  D1X=$?
fi
if [ "$D1X" = "0" ]; then ok "[2] tabel D1 dibuat (smart_config, smart_rombel, smart_siswa, smart_sync_log)";
else
  echo "[GAGAL] [2] D1 execute — tail log:"; tail -5 "$T/d1-log.txt"
  echo ">> Deploy DITAHAN. Perbaiki penyebabnya lalu jalankan ulang: bash /root/r90.sh"
  exit 1
fi

BUILD=""
if grep -qE '"build"[[:space:]]*:' package.json 2>/dev/null; then BUILD="npm run build"; fi
if [ -n "$BUILD" ]; then
  info "build ($BUILD)…"
  $BUILD >"$T/build-log.txt" 2>&1
  BX=$?
  if [ "$BX" != "0" ]; then
    gagal "[3] build — tail log:"
    tail -25 "$T/build-log.txt"
    echo ""
    echo ">> TIDAK ada yang dideploy (live tetap aman di versi lama)."
    echo ">> Opsi: (a) kirim log $T/build-log.txt ke developer, atau (b) pulihkan: bash /root/r90-revert.sh"
    exit 1
  fi
  ok "[3] build"
else
  info "tidak ada script build — langsung deploy"
fi

info "deploy…"
./node_modules/.bin/wrangler deploy >"$T/deploy-log.txt" 2>&1
DX=$?
if [ "$DX" != "0" ]; then
  gagal "[4] deploy — tail log:"; tail -25 "$T/deploy-log.txt"; exit 1
fi
ok "[4] deploy"
grep -E "Deployed|Uploaded|Current Version" "$T/deploy-log.txt" | head -5 || true

info "verifikasi live…"
CODE=$(curl -s -o "$T/live-smart.html" -w '%{http_code}' --max-time 30 "$DOMAIN/smart")
if [ "$CODE" = "200" ] && grep -q "Integrasi SMART" "$T/live-smart.html"; then
  ok "[5] /smart → 200 (halaman integrasi tampil)"
elif [ "$CODE" = "200" ]; then
  gagal "[5] /smart 200 tapi isinya bukan halaman integrasi — kirim LAPORAN r90"
else
  gagal "[5] /smart HTTP $CODE — cek $T/deploy-log.txt"
fi
FULL=$(curl -s --max-time 30 -w $'\n__HTTP__%{http_code}' "$DOMAIN/api/admin/smart/config")
CODE2="${FULL##*__HTTP__}"
if [ "$CODE2" = "401" ] || [ "$CODE2" = "403" ]; then
  ok "[5] /api/admin/smart/config → $CODE2 (API aktif, terkunci auth — normal tanpa login)"
elif [ "$CODE2" = "200" ]; then
  gagal "[5] /config bisa diakses TANPA login — JANGAN isi token dulu, kirim LAPORAN r90"
  echo "   respons: ${FULL:0:200}"
else
  info "[5] /api/admin/smart/config → HTTP $CODE2 (401/403 = normal; 404 = hook gagal — kirim LAPORAN)"
fi

echo ""
echo "================= LAPORAN r90 ================="
grep -E "^\[(OK|GAGAL)\]" "$T/patch-log.txt" 2>/dev/null || echo "(log patch tidak ada)"
echo ""
echo "---- KONTEKS DEVELOPER (kirim kalau ada GAGAL) ----"
head -c 2600 "$T/konteks.txt" 2>/dev/null || echo "(kosong)"
echo ""
echo "================================================"
echo " Halaman integrasi : $DOMAIN/smart"
echo " Revert            : bash /root/r90-revert.sh"
echo " Backup            : $BK"
echo " Log               : $T/"
echo " Langkah pakai     : 1) buat token di SMART (scope roster+siswa)"
echo "                     2) buka $DOMAIN/smart (login admin dulu)"
echo "                     3) tempel token → Simpan → Tes Koneksi → Tarik Data"
echo "================================================"
if [ "$GAGAL" = "0" ]; then echo " r90 SELESAI — tidak ada catatan GAGAL."; else echo " r90 selesai dengan $GAGAL catatan GAGAL — kirim blok LAPORAN ini ke developer."; fi
echo "r90-SELESAI"