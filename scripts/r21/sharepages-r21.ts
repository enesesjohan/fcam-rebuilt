// ============================================================================
// R17 - Album Berbagi: halaman mandiri (tanpa dependensi eksternal).
//   renderStaffPage()  ->  /s        (pusat album, khusus staf)
//   renderAlbumPage()  ->  /s/<id>   (album publik untuk wali murid)
// Token __API_PREFIX__ diganti saat runtime oleh share.ts.
// Berkas ini sengaja bebas anotasi TypeScript sehingga juga bisa diuji sebagai JS murni.
// R21: audio & video kini tampil di halaman publik (tile \u266A/\u25B6, lightbox <audio>/<video>);
//      pemilih staf sadar-kind; caption generik; hitungan "item" (bukan hanya foto).
// ===========================================================================

const CSS = `
:root{--bg:#f4f6f8;--card:#fff;--ink:#1c2733;--mut:#68737f;--line:#e4e8ee;--acc:#e8590c;--acc2:#f08c4a;--bad:#c92a2a;--r:16px}
*{box-sizing:border-box;-webkit-tap-highlight-color:transparent}
[hidden]{display:none!important}
html,body{margin:0;padding:0}
body{background:var(--bg);color:var(--ink);font:16px/1.5 -apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,"Helvetica Neue",Arial,sans-serif}
a{color:var(--acc);text-decoration:none}
h3{margin:0;line-height:1.25;font-size:17px}
.hdr{position:sticky;top:0;z-index:30;display:flex;align-items:center;gap:10px;padding:12px 16px;padding-top:calc(12px + env(safe-area-inset-top));background:rgba(255,255,255,.94);backdrop-filter:blur(10px);border-bottom:1px solid var(--line)}
.logo{width:34px;height:34px;border-radius:10px;background:linear-gradient(135deg,var(--acc),var(--acc2));display:flex;align-items:center;justify-content:center;flex:0 0 auto}
.logo svg{width:19px;height:19px}
.tt{font-weight:800;font-size:16px;letter-spacing:.2px}
.sub{font-size:12px;color:var(--mut);margin-top:1px}
.sp{flex:1}
.wrap{max-width:720px;margin:0 auto;padding:16px}
.btn{display:inline-flex;align-items:center;justify-content:center;gap:8px;border:0;border-radius:12px;padding:11px 16px;font:600 15px/1 inherit;background:var(--acc);color:#fff;cursor:pointer;transition:transform .06s,opacity .15s;text-decoration:none}
.btn:active{transform:scale(.97)}
.btn:disabled{opacity:.5;cursor:default}
.btn.gh{background:#fff;color:var(--ink);border:1px solid var(--line)}
.btn.dgr{background:#fff;color:var(--bad);border:1px solid #f0c9c9}
.btn.sm{padding:8px 12px;font-size:13px;border-radius:10px}
.card{background:var(--card);border:1px solid var(--line);border-radius:var(--r);padding:16px;box-shadow:0 1px 2px rgba(16,24,40,.04)}
.row{display:flex;align-items:center;gap:8px;flex-wrap:wrap}
.mut{color:var(--mut)}.sm{font-size:13px}
.note{background:#fff8f3;border:1px solid #ffe3d0;color:#a4500f;border-radius:12px;padding:10px 14px;font-size:13px;margin:12px 0}
.chip{display:inline-flex;align-items:center;border:1px solid var(--line);background:#fff;border-radius:999px;padding:8px 14px;font-size:14px;cursor:pointer}
.chip.on{background:var(--acc);border-color:var(--acc);color:#fff}
.stt{font-size:12px;font-weight:700;border-radius:999px;padding:4px 10px;white-space:nowrap}
.stt.okk{background:#e9f7ee;color:#2b8a3e}
.stt.bdd{background:#fdeeee;color:var(--bad)}
input{width:100%;border:1px solid var(--line);border-radius:12px;padding:11px 12px;font:15px inherit;background:#fff;color:var(--ink)}
input:focus{outline:2px solid #ffd9bf;border-color:var(--acc)}
label{display:block;font-size:13px;font-weight:600;color:var(--mut);margin:14px 0 6px}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(104px,1fr));gap:8px}
.tile{position:relative;aspect-ratio:1/1;border-radius:10px;overflow:hidden;background:#e9edf1;cursor:pointer;border:2px solid transparent}
.tile img{width:100%;height:100%;object-fit:cover;display:block}
.tile.sel{border-color:var(--acc)}
.tick{position:absolute;right:5px;top:5px;width:22px;height:22px;border-radius:50%;background:var(--acc);color:#fff;display:none;align-items:center;justify-content:center}
.tick svg{width:12px;height:12px}
.tile.sel .tick{display:flex}
.tile.dead{display:flex;align-items:center;justify-content:center;color:var(--mut);font-size:11px;text-align:center;padding:4px;border:0}
.tile.au{background:linear-gradient(135deg,#6741d9,#845ef7);display:flex;align-items:center;justify-content:center}
.tile.vd{background:linear-gradient(135deg,#0b7285,#15aabf);display:flex;align-items:center;justify-content:center}
.tile .ic{font-size:30px;color:#fff;line-height:1;opacity:.95;text-shadow:0 1px 3px rgba(0,0,0,.25)}
.alb{margin-bottom:12px}
.lnk{display:flex;gap:8px;margin:10px 0}
.lnk input{flex:1;font-size:13px;color:var(--mut)}
.acts{justify-content:flex-end}
#sheetBack{position:fixed;inset:0;background:rgba(20,26,34,.45);z-index:40;display:flex;align-items:flex-end;justify-content:center}
#sheet{background:#fff;width:100%;max-width:560px;max-height:92vh;overflow:auto;border-radius:20px 20px 0 0;padding:18px 18px calc(18px + env(safe-area-inset-bottom))}
.bar{position:sticky;bottom:0;background:#fff;border-top:1px solid var(--line);margin:12px -18px calc(-18px - env(safe-area-inset-bottom));padding:12px 18px calc(12px + env(safe-area-inset-bottom));display:flex;align-items:center;gap:10px;justify-content:space-between}
#toast{position:fixed;left:50%;bottom:28px;transform:translateX(-50%);background:#1c2733;color:#fff;border-radius:999px;padding:10px 18px;font-size:14px;z-index:60;max-width:88vw;text-align:center}
.state{display:flex;align-items:center;justify-content:center;min-height:46vh;color:var(--mut);text-align:center;flex-direction:column;gap:10px}
.state .big{font-size:44px;font-weight:800;color:#d8dee6;line-height:1}
.dots{display:flex;gap:12px;justify-content:center;margin:18px 0}
.dot{width:16px;height:16px;border-radius:50%;border:2px solid var(--line);background:#fff}
.dot.fill{background:var(--acc);border-color:var(--acc)}
.pad{display:grid;grid-template-columns:repeat(3,1fr);gap:10px;max-width:300px;margin:0 auto}
.key{height:60px;border-radius:14px;border:1px solid var(--line);background:#fff;font:600 22px inherit;display:flex;align-items:center;justify-content:center;cursor:pointer}
.key:active{background:#f1f3f6}
.key.ghost{border:0;background:transparent;cursor:default}
.key svg{width:22px;height:22px}
.shake{animation:sh .3s}
@keyframes sh{0%,100%{transform:translateX(0)}25%{transform:translateX(-7px)}75%{transform:translateX(7px)}}
.errmsg{color:var(--bad);font-size:13px;text-align:center;min-height:20px;margin-top:10px}
.cd{background:#fff4e6;color:#d9480f;font-size:12px;font-weight:700;border-radius:999px;padding:5px 11px;white-space:nowrap}
.ft{text-align:center;color:var(--mut);font-size:12px;padding:26px 0 34px}
#lb{position:fixed;inset:0;background:#0b0e12;z-index:50;display:flex;flex-direction:column}
.lbTop{display:flex;align-items:center;gap:10px;padding:12px 14px;padding-top:calc(12px + env(safe-area-inset-top));color:#fff}
.lbTop button{background:rgba(255,255,255,.14);color:#fff;border:0;border-radius:10px;padding:9px 14px;font:600 14px inherit;cursor:pointer}
.lbMid{flex:1;display:flex;align-items:center;justify-content:center;position:relative;min-height:0}
#lbImg{max-width:100%;max-height:100%;object-fit:contain}
#lbAud{width:min(92%,560px)}
#lbVid{max-width:100%;max-height:100%;object-fit:contain}
.lbNav{position:absolute;top:50%;transform:translateY(-50%);background:rgba(255,255,255,.14);color:#fff;border:0;border-radius:50%;width:42px;height:42px;font-size:22px;cursor:pointer;z-index:2}
.lbNav.prev{left:8px}.lbNav.next{right:8px}
.lbCap{color:#c8cfd8;font-size:12px;text-align:center;padding:10px 14px calc(10px + env(safe-area-inset-bottom))}
@media (min-width:600px){.wrap{padding:24px}.grid{grid-template-columns:repeat(auto-fill,minmax(130px,1fr))}}
`;

const LOGO_SVG =
  '<svg viewBox="0 0 24 24" fill="none" stroke="#fff" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M23 19a2 2 0 0 1-2 2H3a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h4l2-3h6l2 3h4a2 2 0 0 1 2 2z"/><circle cx="12" cy="13" r="4"/></svg>';

const CHECK_SVG =
  '<svg viewBox="0 0 24 24" fill="none" stroke="#fff" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"><path d="M20 6 9 17l-5-5"/></svg>';

const BACK_SVG =
  '<svg viewBox="0 0 24 24" fill="none" stroke="#51606f" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 5v14H8l-5-5V5z"/><path d="M21 19l-9-9"/></svg>';

function shell(title: string, body: string, js: string): string {
  return (
    '<!doctype html>\n<!-- R17-PAGE -->\n<html lang="id">\n<head>\n' +
    '<meta charset="utf-8">' +
    '<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">' +
    '<meta name="robots" content="noindex, nofollow">' +
    '<meta name="referrer" content="no-referrer">' +
    '<meta name="theme-color" content="#e8590c">' +
    '<title>' + title + '</title>\n' +
    '<style>' + CSS + '</style>\n</head>\n<body>\n' + body + '\n<script>\n' + js + '\n</script>\n</body>\n</html>'
  );
}

// ---------------------------------------------------------------------------
// HALAMAN STAF (/s) -- daftar album, buat album, perpanjang, cabut, hapus
// ---------------------------------------------------------------------------
export function renderStaffPage(): string {
  const body = `
<!-- R17-STAFF -->
<header class="hdr">
  <div class="logo">${LOGO_SVG}</div>
  <div><div class="tt">Album Berbagi</div><div class="sub">FOCAS &middot; Sekolah Lens</div></div>
  <div class="sp"></div>
  <a class="btn gh sm" href="/">Buka Aplikasi</a>
</header>
<main class="wrap">
  <div id="gate" hidden>
    <div class="card state"><div class="big">FOCAS</div><b>Khusus staf</b>
      <p class="sm mut" style="margin:0">Halaman ini memerlukan sesi login staf.<br>
      Buka aplikasi FOCAS, login, lalu kembali ke halaman ini<br>(gunakan browser yang sama dengan yang dipakai login).</p>
      <div class="row" style="justify-content:center;margin-top:6px">
        <a class="btn" href="/">Buka Aplikasi FOCAS</a>
        <button class="btn gh" id="retryBtn">Coba Lagi</button>
      </div>
    </div>
  </div>
  <div id="main" hidden>
    <div class="row" style="justify-content:space-between">
      <button class="btn" id="newBtn">+ Album Baru</button>
      <span class="sm mut" id="countTxt"></span>
    </div>
    <div class="note">Tautan album bisa dibuka siapa saja yang memilikinya &mdash; bagikan hanya kepada wali yang berkenan. Mode <b>tanpa batas waktu</b> wajib memakai PIN 6 digit.</div>
    <div id="list"></div>
  </div>
</main>
<div id="sheetBack" hidden><div id="sheet"></div></div>
<div id="toast" hidden></div>`;

  const js = `
var API = "__API_PREFIX__";
var CHECK = '${CHECK_SVG}';
function $(s){ return document.querySelector(s); }
function esc(s){ return String(s == null ? '' : s).replace(/[&<>"']/g, function(c){ return {'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]; }); }
function fmtT(ts){ if (!ts) return '-'; var d = new Date(Number(ts)); return d.toLocaleDateString('id-ID',{day:'numeric',month:'short'}) + ' ' + d.toLocaleTimeString('id-ID',{hour:'2-digit',minute:'2-digit'}); }
function fmtLeft(ms){ ms = Math.max(0, ms); var m = Math.floor(ms/60000); if (m < 60) return m + ' menit'; var h = Math.floor(m/60); if (h < 48) return h + ' jam ' + (m%60) + ' mnt'; return Math.floor(h/24) + ' hari'; }
function toast(msg){ var t = $('#toast'); t.textContent = msg; t.hidden = false; clearTimeout(t._h); t._h = setTimeout(function(){ t.hidden = true; }, 2600); }
function fallbackCopy(txt){ var ta = document.createElement('textarea'); ta.value = txt; ta.style.position = 'fixed'; ta.style.opacity = '0'; document.body.appendChild(ta); ta.select(); try { document.execCommand('copy'); } catch (e) {} document.body.removeChild(ta); }
function copyText(txt){ if (navigator.clipboard && navigator.clipboard.writeText) { navigator.clipboard.writeText(txt).then(function(){ toast('Tautan disalin'); }, function(){ fallbackCopy(txt); toast('Tautan disalin'); }); } else { fallbackCopy(txt); toast('Tautan disalin'); } }
var DUR = [[30,'30 menit'],[60,'1 jam'],[180,'3 jam'],[360,'6 jam'],[720,'12 jam'],[1440,'1 hari'],[4320,'3 hari'],[10080,'7 hari'],[43200,'30 hari'],[null,'Tanpa batas (PIN)']];
var EXT = [[60,'+1 jam'],[360,'+6 jam'],[1440,'+24 jam'],[4320,'+3 hari'],[10080,'+7 hari'],[43200,'+30 hari']];
function init(){
  $('#gate').hidden = true; $('#main').hidden = true;
  fetch(API + '/list').then(function(r){
    if (r.status === 401) { $('#gate').hidden = false; return null; }
    if (!r.ok) throw new Error('HTTP ' + r.status);
    return r.json();
  }).then(function(j){
    if (!j) return;
    render(j.albums || []);
  }).catch(function(){ $('#gate').hidden = false; });
}
function chipFor(a){
  if (a.status === 'revoked') return '<span class="stt bdd">Dicabut</span>';
  if (a.status === 'expired') return '<span class="stt bdd">Berakhir</span>';
  if (a.status === 'pin') return '<span class="stt okk">Aktif &middot; PIN</span>';
  return '<span class="stt okk">Aktif</span>';
}
function card(a){
  var url = location.origin + a.url;
  var exp = a.expires_at ? ' &middot; berakhir ' + fmtT(a.expires_at) + ' (sisa ' + fmtLeft(a.expires_at - Date.now()) + ')' : ' &middot; tanpa batas (PIN)';
  var acts = '<button class="btn gh sm" data-act="copy">Salin</button><button class="btn gh sm" data-act="open">Buka</button>';
  if (a.expires_at && a.status !== 'revoked') acts += '<button class="btn gh sm" data-act="ext">Perpanjang</button>';
  if (a.status === 'active' || a.status === 'pin') acts += '<button class="btn dgr sm" data-act="rev">Cabut</button>';
  acts += '<button class="btn dgr sm" data-act="del">Hapus</button>';
  return '<div class="card alb" data-id="' + a.id + '" data-url="' + url + '">' +
    '<div class="row" style="justify-content:space-between"><h3>' + esc(a.title) + '</h3>' + chipFor(a) + '</div>' +
    '<div class="sm mut" style="margin-top:6px">' + a.count + ' item &middot; dibuat ' + fmtT(a.created_at) + exp + '</div>' +
    '<div class="lnk"><input readonly value="' + url + '"><button class="btn gh sm" data-act="copy">Salin</button></div>' +
    '<div class="row acts">' + acts + '</div></div>';
}
function render(albums){
  $('#main').hidden = false;
  $('#countTxt').textContent = albums.length + ' album';
  var h = '';
  for (var i = 0; i < albums.length; i++) h += card(albums[i]);
  $('#list').innerHTML = h || '<div class="card state"><div class="big">0</div><b>Belum ada album</b><p class="sm mut" style="margin:0">Ketuk tombol Album Baru untuk membuat tautan galeri untuk wali murid.</p></div>';
}
 $('#list').addEventListener('click', function(ev){
  var b = ev.target.closest('button'); if (!b) return;
  var c = b.closest('.alb'); if (!c) return;
  var id = c.getAttribute('data-id'), url = c.getAttribute('data-url'), act = b.getAttribute('data-act');
  if (act === 'copy') copyText(url);
  else if (act === 'open') window.open(url, '_blank');
  else if (act === 'ext') extendSheet(id);
  else if (act === 'rev') { if (confirm('Cabut tautan ini? Penerima tidak akan bisa membukanya lagi.')) post('/revoke', { id: id }); }
  else if (act === 'del') { if (confirm('Hapus album ini? Foto asli TIDAK ikut terhapus dari arsip sekolah.')) post('/delete', { id: id }); }
});
function post(path, body){
  fetch(API + path, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(body) })
    .then(function(r){ return r.json().then(function(j){ return { ok: r.ok, j: j }; }); })
    .then(function(res){
      if (!res.ok) { toast(res.j.message || 'Gagal'); return; }
      toast('Berhasil'); closeSheet(); init();
    })
    .catch(function(){ toast('Koneksi bermasalah'); });
}
function openSheet(html){ $('#sheet').innerHTML = html; $('#sheetBack').hidden = false; }
function closeSheet(){ $('#sheetBack').hidden = true; $('#sheet').innerHTML = ''; }
 $('#sheetBack').addEventListener('click', function(ev){ if (ev.target === this) closeSheet(); });
var st = { title: '', dur: 1440, pin: '' };
 $('#newBtn').addEventListener('click', step1);
function durChips(sel){
  var h = '';
  for (var i = 0; i < DUR.length; i++) h += '<button class="chip' + (DUR[i][0] === sel ? ' on' : '') + '" data-dur="' + (DUR[i][0] === null ? '' : DUR[i][0]) + '">' + DUR[i][1] + '</button>';
  return '<div class="row" id="durChips">' + h + '</div>';
}
function step1(){
  st = { title: '', dur: 1440, pin: '' };
  openSheet(
    '<h3>Album Baru</h3>' +
    '<label for="fTitle">Judul album</label>' +
    '<input id="fTitle" maxlength="80" placeholder="mis. Kegiatan Outing Class RA A1">' +
    '<label>Masa berlaku tautan (maks 30 hari)</label>' + durChips(st.dur) +
    '<div id="pinWrap"><label for="fPin">PIN 6 digit (wajib untuk mode tanpa batas)</label>' +
    '<input id="fPin" inputmode="numeric" maxlength="6" placeholder="contoh: 418702"></div>' +
    '<div class="row" style="justify-content:space-between;margin-top:18px">' +
    '<button class="btn gh" id="cCancel">Batal</button><button class="btn" id="cNext">Pilih Item</button></div>'
  );
  $('#cCancel').onclick = closeSheet;
  $('#pinWrap').hidden = true;
  $('#durChips').onclick = function(ev){
    var ch = ev.target.closest('.chip'); if (!ch) return;
    var v = ch.getAttribute('data-dur');
    st.dur = (v === '') ? null : Number(v);
    var chips = this.querySelectorAll('.chip');
    for (var i = 0; i < chips.length; i++) chips[i].classList.remove('on');
    ch.classList.add('on');
    $('#pinWrap').hidden = st.dur !== null;
  };
  $('#cNext').onclick = function(){
    st.title = $('#fTitle').value.trim();
    st.pin = ($('#fPin') && $('#fPin').value.trim()) || '';
    if (!st.title) { toast('Judul album wajib diisi'); return; }
    if (st.dur === null && !/^\\d{6}$/.test(st.pin)) { toast('Mode tanpa batas wajib PIN 6 digit'); return; }
    if (st.pin && !/^\\d{6}$/.test(st.pin)) { toast('PIN harus 6 digit angka'); return; }
    step2();
  };
}
var sel = {}, pq = '', pOff = 0, pTotal = -1, busy = false;
function step2(){
  sel = {}; pq = ''; pOff = 0; pTotal = -1;
  openSheet(
    '<h3>Pilih Item</h3>' +
    '<input id="fQ" placeholder="Cari nama anak / kelas / tanggal (berdasar nama file)">' +
    '<div class="row sm mut" style="justify-content:space-between;margin-top:8px"><span id="selTxt">0 item dipilih</span><button class="btn gh sm" id="pBack">Kembali</button></div>' +
    '<div class="grid" id="pick" style="margin-top:10px"></div>' +
    '<button class="btn gh" id="moreBtn" style="width:100%;margin-top:10px" hidden>Muat lagi</button>' +
    '<div class="bar"><div class="sm mut">Ketuk item untuk memilih / membatalkan</div><button class="btn" id="cCreate">Buat Album</button></div>'
  );
  $('#pBack').onclick = step1;
  var deb = null;
  $('#fQ').oninput = function(){ var v = this.value; clearTimeout(deb); deb = setTimeout(function(){ pq = v; load(true); }, 350); };
  $('#moreBtn').onclick = function(){ load(false); };
  $('#cCreate').onclick = create;
  load(true);
}
function load(reset){
  if (busy) return; busy = true;
  if (reset) { pOff = 0; pTotal = -1; $('#pick').innerHTML = ''; }
  var mb = $('#moreBtn'); mb.hidden = false; mb.textContent = 'Memuat...';
  fetch(API + '/candidates?q=' + encodeURIComponent(pq) + '&limit=60&offset=' + pOff)
    .then(function(r){ if (!r.ok) throw new Error('HTTP ' + r.status); return r.json(); })
    .then(function(j){
      pTotal = j.total || 0;
      var items = j.items || [];
      for (var i = 0; i < items.length; i++) tile(items[i]);
      pOff += items.length;
      mb.hidden = !(pOff < pTotal);
      mb.textContent = 'Muat lebih banyak (' + pOff + '/' + pTotal + ')';
      busy = false;
    })
    .catch(function(){ busy = false; mb.hidden = false; mb.textContent = 'Gagal memuat - ketuk untuk coba lagi'; });
}
function tile(p){
  var d = document.createElement('div');
  d.className = 'tile' + (sel[p.id] ? ' sel' : '');
  if (p.kind === 'audio' || p.kind === 'video') { // R21: kandidat non-foto tak perlu memuat byte
    d.classList.add(p.kind === 'audio' ? 'au' : 'vd');
    var ic = document.createElement('span'); ic.className = 'ic';
    ic.textContent = p.kind === 'audio' ? '\u266A' : '\u25B6';
    d.appendChild(ic);
  } else {
    var im = document.createElement('img');
    im.loading = 'lazy'; im.decoding = 'async';
    im.src = API + '/candidates/' + encodeURIComponent(p.id) + '/img';
    im.onerror = function(){ d.classList.add('dead'); d.innerHTML = '<span>Tidak tersedia</span>'; };
    d.appendChild(im);
  }
  var tick = document.createElement('span'); tick.className = 'tick'; tick.innerHTML = CHECK;
  d.appendChild(tick);
  d.onclick = function(){
    if (sel[p.id]) { delete sel[p.id]; d.classList.remove('sel'); }
    else { sel[p.id] = p.file || p.id; d.classList.add('sel'); }
    $('#selTxt').textContent = Object.keys(sel).length + ' item dipilih';
  };
  $('#pick').appendChild(d);
}
function create(){
  var ids = Object.keys(sel);
  if (!ids.length) { toast('Pilih minimal 1 item'); return; }
  var btn = $('#cCreate'); btn.disabled = true; btn.textContent = 'Membuat...';
  fetch(API + '/create', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ title: st.title, durationMinutes: st.dur, pin: st.pin || null, photoIds: ids }) })
    .then(function(r){ return r.json().then(function(j){ return { ok: r.ok, j: j }; }); })
    .then(function(res){
      if (!res.ok) { btn.disabled = false; btn.textContent = 'Buat Album'; toast(res.j.message || 'Gagal membuat album'); return; }
      result(location.origin + res.j.url);
    })
    .catch(function(){ btn.disabled = false; btn.textContent = 'Buat Album'; toast('Koneksi bermasalah'); });
}
function result(url){
  openSheet(
    '<h3>Album siap dibagikan</h3>' +
    '<div class="note" style="text-align:center;word-break:break-all">' + esc(url) + '</div>' +
    '<div class="row" style="justify-content:center">' +
    '<button class="btn" id="rCopy">Salin Tautan</button>' +
    '<a class="btn gh" href="' + url + '" target="_blank" rel="noopener">Buka</a>' +
    '<button class="btn gh" id="rDone">Selesai</button></div>'
  );
  $('#rCopy').onclick = function(){ copyText(url); };
  $('#rDone').onclick = function(){ closeSheet(); init(); };
}
function extendSheet(id){
  var h = '<h3>Perpanjang Masa Berlaku</h3><p class="sm mut" style="margin-top:6px">Pilih tambahan waktu (maksimal 30 hari dari sekarang).</p><div class="row" id="extChips">';
  for (var i = 0; i < EXT.length; i++) h += '<button class="chip" data-min="' + EXT[i][0] + '">' + EXT[i][1] + '</button>';
  h += '</div><div class="row" style="justify-content:flex-end;margin-top:16px"><button class="btn gh" id="eCancel">Batal</button></div>';
  openSheet(h);
  $('#eCancel').onclick = closeSheet;
  $('#extChips').onclick = function(ev){
    var ch = ev.target.closest('.chip'); if (!ch) return;
    post('/extend', { id: id, durationMinutes: Number(ch.getAttribute('data-min')) });
  };
}
 $('#retryBtn').addEventListener('click', init);
init();`;

  return shell('Album Berbagi - FOCAS', body, js);
}

// ---------------------------------------------------------------------------
// HALAMAN PUBLIK (/s/<id>) -- untuk wali murid, tanpa login aplikasi
// ---------------------------------------------------------------------------
export function renderAlbumPage(): string {
  const body = `
<!-- R17-ALBUM -->
<header class="hdr">
  <div class="logo">${LOGO_SVG}</div>
  <div><div class="tt" id="aTitle">Album</div><div class="sub" id="aSchool">FOCAS</div></div>
</header>
<main class="wrap">
  <div id="loading" class="state"><div class="big">FOCAS</div>Memuat album...</div>
  <div id="dead" hidden class="card state"><div class="big">!</div><b>Album tidak tersedia</b><p class="sm mut" id="deadMsg" style="margin:0"></p></div>
  <div id="pin" hidden>
    <div class="card" id="pinbox" style="max-width:360px;margin:24px auto">
      <p class="sm mut" style="margin:0 0 4px;text-align:center">Album ini dilindungi PIN.<br>Masukkan 6 digit yang diberikan sekolah.</p>
      <div class="dots" id="dots"><span class="dot"></span><span class="dot"></span><span class="dot"></span><span class="dot"></span><span class="dot"></span><span class="dot"></span></div>
      <div class="pad" id="pad"></div>
      <div class="errmsg" id="perr"></div>
    </div>
  </div>
  <div id="view" hidden>
    <div class="row" style="justify-content:space-between;margin-bottom:10px">
      <span class="sm mut" id="cnt"></span>
      <span class="cd" id="cd" hidden></span>
    </div>
    <div class="grid" id="grid"></div>
  </div>
</main>
<div id="lb" hidden>
  <div class="lbTop"><b id="lbIdx"></b><span class="sp"></span><button id="lbDl">Unduh</button><button id="lbX">Tutup</button></div>
  <div class="lbMid" id="lbMid">
    <button class="lbNav prev" id="lbPrev">&#8249;</button>
    <img id="lbImg" alt="">
    <audio id="lbAud" controls hidden></audio>
    <video id="lbVid" controls playsinline hidden></video>
    <button class="lbNav next" id="lbNext">&#8250;</button>
  </div>
  <div class="lbCap" id="lbCap"></div>
</div>
<div class="ft">Dibagikan melalui FOCAS &middot; Sekolah Lens</div>`;

  const js = `
var API = "__API_PREFIX__";
var BACK = '${BACK_SVG}';
function $(s){ return document.querySelector(s); }
function fmtLeft(ms){ ms = Math.max(0, ms); var m = Math.floor(ms/60000); if (m < 60) return m + ' menit'; var h = Math.floor(m/60); if (h < 48) return h + ' jam ' + (m%60) + ' mnt'; return Math.floor(h/24) + ' hari'; }
var id = location.pathname.split('/').pop().replace(/\\/+$/, '');
var meta = null, token = null, photos = [], cur = -1, tmr = null;
init();
function init(){
  fetch(API + '/album/' + encodeURIComponent(id))
    .then(function(r){ return r.json().then(function(j){ return { ok: r.ok, j: j }; }); })
    .then(function(res){
      $('#loading').hidden = true;
      if (res.ok && res.j.status === 'ok') { meta = res.j.album; afterMeta(); }
      else if (res.j.status === 'expired') dead('Masa berbagi album ini sudah berakhir.');
      else if (res.j.status === 'revoked') dead('Tautan album ini sudah dicabut oleh sekolah.');
      else dead('Album tidak ditemukan. Periksa kembali tautan yang Anda terima.');
    })
    .catch(function(){ dead('Tidak dapat terhubung. Periksa koneksi internet, lalu muat ulang halaman.'); });
}
function afterMeta(){
  document.title = meta.title + ' - Album FOCAS';
  $('#aTitle').textContent = meta.title;
  $('#aSchool').textContent = meta.school || 'FOCAS';
  $('#cnt').textContent = meta.count + ' item';
  if (meta.requires_pin) showPin(); else fetchPhotos(null);
}
function dead(msg){
  clearInterval(tmr);
  var ids = ['pin', 'view', 'loading'];
  for (var i = 0; i < ids.length; i++) { var el = document.getElementById(ids[i]); if (el) el.hidden = true; }
  document.getElementById('deadMsg').textContent = msg;
  document.getElementById('dead').hidden = false;
}
var pinv = '';
function showPin(){
  document.getElementById('pin').hidden = false;
  var pad = document.getElementById('pad');
  var keys = ['1','2','3','4','5','6','7','8','9','','0','back'];
  var h = '';
  for (var i = 0; i < keys.length; i++) {
    if (keys[i] === '') h += '<button class="key ghost" tabindex="-1"></button>';
    else if (keys[i] === 'back') h += '<button class="key" data-k="back" aria-label="Hapus">' + BACK + '</button>';
    else h += '<button class="key" data-k="' + keys[i] + '">' + keys[i] + '</button>';
  }
  pad.innerHTML = h;
  pad.onclick = function(ev){ var b = ev.target.closest('button'); if (!b) return; var k = b.getAttribute('data-k'); if (k === 'back') back(); else key(k); };
  document.addEventListener('keydown', function(ev){
    if (document.getElementById('pin').hidden) return;
    if (/^[0-9]$/.test(ev.key)) key(ev.key);
    else if (ev.key === 'Backspace') back();
  });
}
function key(k){ if (pinv.length >= 6) return; pinv += k; dots(); if (pinv.length === 6) setTimeout(submitPin, 140); }
function back(){ pinv = pinv.slice(0, -1); dots(); }
function dots(){ var ds = document.getElementById('dots').children; for (var i = 0; i < ds.length; i++) ds[i].className = 'dot' + (i < pinv.length ? ' fill' : ''); }
function submitPin(){
  var err = document.getElementById('perr');
  err.textContent = '';
  fetch(API + '/album/' + encodeURIComponent(id) + '/unlock', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ pin: pinv }) })
    .then(function(r){ return r.json().then(function(j){ return { ok: r.ok, j: j }; }); })
    .then(function(res){
      if (res.ok) { token = res.j.token; photos = res.j.photos || []; showView(); }
      else if (res.j.error === 'locked') { err.textContent = 'Terlalu banyak percobaan. Coba lagi dalam ' + fmtLeft(Number(res.j.retry_after_ms) || 60000) + '.'; pinv = ''; dots(); }
      else { err.textContent = res.j.message || 'PIN salah'; pinv = ''; dots(); var b = document.getElementById('pinbox'); b.classList.remove('shake'); void b.offsetWidth; b.classList.add('shake'); }
    })
    .catch(function(){ err.textContent = 'Koneksi bermasalah, coba lagi.'; pinv = ''; dots(); });
}
function fetchPhotos(tok){
  var u = API + '/album/' + encodeURIComponent(id) + '/photos';
  if (tok) u += '?t=' + encodeURIComponent(tok);
  fetch(u)
    .then(function(r){ return r.json().then(function(j){ return { ok: r.ok, j: j }; }); })
    .then(function(res){
      if (!res.ok) { dead('Tidak dapat membuka album' + (res.j && res.j.message ? ': ' + res.j.message : '.')); return; }
      token = tok; photos = res.j.photos || []; showView();
    })
    .catch(function(){ dead('Koneksi bermasalah. Muat ulang halaman lalu coba lagi.'); });
}
function psrc(p){ return API + '/album/' + encodeURIComponent(id) + '/photo/' + encodeURIComponent(p.id) + (token ? '?t=' + encodeURIComponent(token) : ''); }
function showView(){
  document.getElementById('pin').hidden = true;
  document.getElementById('view').hidden = false;
  var g = document.getElementById('grid');
  g.innerHTML = '';
  if (!photos.length) { g.innerHTML = '<div class="card state"><b>Album ini kosong</b></div>'; return; }
  for (var i = 0; i < photos.length; i++) {
    (function(i){
      var p = photos[i];
      var d = document.createElement('div'); d.className = 'tile';
      if (p.kind === 'audio' || p.kind === 'video') { // R21: tile non-foto (\u266A / \u25B6)
        d.classList.add(p.kind === 'audio' ? 'au' : 'vd');
        var ic = document.createElement('span'); ic.className = 'ic';
        ic.textContent = p.kind === 'audio' ? '\u266A' : '\u25B6';
        d.appendChild(ic);
      } else {
        var im = document.createElement('img'); im.loading = 'lazy'; im.decoding = 'async'; im.alt = p.file || '';
        im.src = psrc(p);
        im.onerror = function(){ d.className = 'tile dead'; d.innerHTML = '<span>Foto tidak tersedia<br>(penyimpanan sedang offline)</span>'; };
        d.appendChild(im);
      }
      d.onclick = function(){ lbOpen(i); };
      g.appendChild(d);
    })(i);
  }
  if (meta.expires_at) { tick(); tmr = setInterval(tick, 30000); }
}
function tick(){
  var left = meta.expires_at - Date.now();
  if (left <= 0) { dead('Masa berbagi album ini sudah berakhir.'); return; }
  var c = document.getElementById('cd');
  c.hidden = false; c.textContent = 'Berakhir dalam ' + fmtLeft(left);
}
function lbOpen(i){ cur = i; document.getElementById('lb').hidden = false; document.body.style.overflow = 'hidden'; lbShow(); }
function stopMedia(){ // R21: hentikan pemutar saat pindah item / menutup lightbox
  var au = document.getElementById('lbAud'), vd = document.getElementById('lbVid');
  try { au.pause(); } catch (e) {}
  try { vd.pause(); } catch (e) {}
  au.removeAttribute('src'); vd.removeAttribute('src');
  try { au.load(); vd.load(); } catch (e) {}
}
function capFor(p){ // R21: buang ekstensi apa pun (dulu hanya .jpg), spasi pengganti underscore
  return String(p.file || '').replace(/\\.[a-z0-9]{1,5}$/i, '').replace(/_/g, ' ');
}
function lbShow(){
  var p = photos[cur];
  var im = document.getElementById('lbImg');
  var au = document.getElementById('lbAud');
  var vd = document.getElementById('lbVid');
  var k = p.kind;
  stopMedia();
  im.hidden = k === 'audio' || k === 'video';
  au.hidden = k !== 'audio';
  vd.hidden = k !== 'video';
  if (k === 'audio') au.src = psrc(p);
  else if (k === 'video') vd.src = psrc(p);
  else im.src = psrc(p);
  document.getElementById('lbIdx').textContent = (cur + 1) + ' / ' + photos.length;
  document.getElementById('lbCap').textContent = capFor(p);
  document.getElementById('lbPrev').hidden = cur <= 0;
  document.getElementById('lbNext').hidden = cur >= photos.length - 1;
}
function lbClose(){ stopMedia(); document.getElementById('lb').hidden = true; document.body.style.overflow = ''; }
function lbGo(d){ var n = cur + d; if (n >= 0 && n < photos.length) { cur = n; lbShow(); } }
document.getElementById('lbX').onclick = lbClose;
document.getElementById('lbPrev').onclick = function(){ lbGo(-1); };
document.getElementById('lbNext').onclick = function(){ lbGo(1); };
document.getElementById('lbDl').onclick = function(){ window.open(psrc(photos[cur]) + (token ? '&dl=1' : '?dl=1'), '_blank'); };
document.addEventListener('keydown', function(ev){
  if (document.getElementById('lb').hidden) return;
  if (ev.key === 'Escape') lbClose();
  else if (ev.key === 'ArrowLeft') lbGo(-1);
  else if (ev.key === 'ArrowRight') lbGo(1);
});
(function(){
  var sx = 0;
  var mid = document.getElementById('lbMid');
  mid.addEventListener('touchstart', function(ev){ sx = ev.touches[0].clientX; }, { passive: true });
  mid.addEventListener('touchend', function(ev){
    var dx = ev.changedTouches[0].clientX - sx;
    if (Math.abs(dx) > 42) lbGo(dx < 0 ? 1 : -1);
  }, { passive: true });
})();`;

  return shell('Album - FOCAS', body, js);
}
