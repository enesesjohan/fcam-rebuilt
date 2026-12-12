#!/usr/bin/env node
// =====================================================================
//  check-inline-js (R94) — gerbang sintaks untuk SEMUA <script> inline
//  yang disajikan worker. Latar: r93 menulis string confirm terpotong
//  baris di JS inline UI SMART -> SyntaxError di browser -> seluruh
//  tombol mati, padahal tsc/vitest/build/dry-run lolos semua (tidak
//  ada yang memeriksa isi template HTML).
//
//  Pemakaian (dari akar repo):
//    node scripts/check-inline-js.mjs                     # sumber: worker/src/smart.ts
//    node scripts/check-inline-js.mjs --src <berkas.ts>   # sumber: berkas lain
//    node scripts/check-inline-js.mjs --src-all           # sumber: semua worker/src/*.ts
//    node scripts/check-inline-js.mjs --file <halaman.html>
//    node scripts/check-inline-js.mjs --url <url>         # halaman live
//  Keluar 0 = lolos; 1 = ada blok <script> inline tidak valid.
// =====================================================================
import { readFileSync, writeFileSync, readdirSync, mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { spawnSync } from 'node:child_process';
import { join } from 'node:path';

const args = process.argv.slice(2);
const val = (flag) => { const i = args.indexOf(flag); return i >= 0 ? args[i + 1] : null; };
const URLARG = val('--url');
const FILEARG = val('--file');
const SRCARG = val('--src');
const SRCALL = args.includes('--src-all');
const fail = (m) => { console.error('check-inline-js: GAGAL — ' + m); process.exit(1); };

const SKIP_TYPE = /type\s*=\s*["']?(application\/(json|ld\+json)|importmap|speculationrules)/i;
const SCRIPT_RE = /<script([^>]*)>([\s\S]*?)<\/script>/g;
const indent = (s, pre) => s.split('\n').map((l) => pre + l).join('\n');

function mkStub() {
  const fn = function () { return P; };
  const P = new Proxy(fn, {
    get: (t, p) => {
      if (p === Symbol.toPrimitive) return () => '0';
      if (p === Symbol.iterator) return function* () {};
      return P;
    },
    apply: () => P,
    construct: () => P,
  });
  return P;
}

function tplSpans(src) {
  const sp = [];
  let i = 0;
  while (i < src.length) {
    if (src[i] !== '`') { i++; continue; }
    let j = i + 1;
    while (j < src.length) {
      if (src[j] === '\\') { j += 2; continue; }
      if (src[j] === '`') break;
      if (src[j] === '$' && src[j + 1] === '{') {
        let d = 1, k = j + 2;
        while (k < src.length && d > 0) {
          if (src[k] === '\\') { k += 2; continue; }
          if (src[k] === '{') d++; else if (src[k] === '}') d--;
          k++;
        }
        j = k; continue;
      }
      j++;
    }
    if (j < src.length) sp.push([i + 1, j]);
    i = j + 1;
  }
  return sp;
}

function evalTpl(raw) {
  try { return (0, eval)('(function(){ with (__STUB) { return `' + raw + '\n`; } })()'); } catch (e) {}
  let s = '', i = 0;
  while (i < raw.length) {
    if (raw[i] === '$' && raw[i + 1] === '{') {
      let d = 1, k = i + 2;
      while (k < raw.length && d > 0) {
        if (raw[k] === '\\') { k += 2; continue; }
        if (raw[k] === '{') d++; else if (raw[k] === '}') d--;
        k++;
      }
      s += '0'; i = k; continue;
    }
    s += raw[i]; i++;
  }
  try { return (0, eval)('(function(){ return `' + s + '\n`; })()'); } catch (e) { return null; }
}

const docs = [];
if (URLARG) {
  let r;
  try { r = await fetch(URLARG, { redirect: 'follow' }); }
  catch (e) { fail('tidak bisa mengambil ' + URLARG + ' — ' + e.message); }
  if (!r.ok) fail('HTTP ' + r.status + ' dari ' + URLARG);
  docs.push({ nama: URLARG, html: await r.text() });
} else if (FILEARG) {
  docs.push({ nama: FILEARG, html: readFileSync(FILEARG, 'utf8') });
} else {
  globalThis.__STUB = mkStub();
  let files;
  if (SRCALL) {
    try { files = readdirSync('worker/src').filter((f) => f.endsWith('.ts')).map((f) => 'worker/src/' + f); }
    catch (e) { fail('direktori worker/src tidak terbaca — jalankan dari akar repo'); }
  } else {
    files = [SRCARG || 'worker/src/smart.ts'];
  }
  for (const f of files) {
    let src;
    try { src = readFileSync(f, 'utf8'); } catch (e) { fail('berkas tidak terbaca: ' + f); }
    if (!src.includes('<script')) continue;
    let n = 0;
    for (const [a, b] of tplSpans(src)) {
      const out = evalTpl(src.slice(a, b));
      if (typeof out === 'string' && out.includes('<script')) { docs.push({ nama: f, html: out }); n++; }
    }
    if (n) console.log('  sumber: ' + f + ' -> ' + n + ' template HTML dengan <script>');
  }
  if (!docs.length) { console.log('check-inline-js: LOLOS — tidak ada template HTML <script> yang diperiksa'); process.exit(0); }
}

const dir = mkdtempSync(join(tmpdir(), 'inline-js-'));
let total = 0, bad = 0;
for (const d of docs) {
  SCRIPT_RE.lastIndex = 0;
  let m;
  while ((m = SCRIPT_RE.exec(d.html)) !== null) {
    const attrs = m[1] || '';
    const js = m[2] || '';
    if (/\bsrc\s*=/.test(attrs)) continue;
    if (SKIP_TYPE.test(attrs)) continue;
    if (!js.trim()) continue;
    total++;
    const isModule = /type\s*=\s*["']?module/i.test(attrs);
    const tmpf = join(dir, 'inline-' + total + (isModule ? '.mjs' : '.js'));
    writeFileSync(tmpf, js);
    const r = spawnSync(process.execPath, ['--check', tmpf], { encoding: 'utf8' });
    if (r.status === 0) {
      console.log('  OK   : [' + d.nama + '] blok #' + total + ' (' + js.length + ' char)');
    } else {
      bad++;
      const err = String(r.stderr || r.stdout || '');
      console.log('  ERROR: [' + d.nama + '] blok #' + total + ' — sintaks tidak valid:');
      console.log(indent(err.trim().split('\n').slice(0, 4).join('\n'), '     '));
      const lm = /:(\d+)\s*$/.exec(err.split('\n')[0] || '');
      if (lm) {
        const L = parseInt(lm[1], 10);
        const lines = js.split('\n');
        const st = Math.max(0, L - 4);
        console.log('     --- konteks:');
        for (let ix = st; ix < Math.min(lines.length, L + 2); ix++) console.log('     ' + (ix + 1) + ': ' + lines[ix]);
      }
    }
  }
}
try { rmSync(dir, { recursive: true, force: true }); } catch (e) {}
if (!total) { console.log('check-inline-js: LOLOS — tidak ada blok <script> inline'); process.exit(0); }
if (bad) fail(bad + ' dari ' + total + ' blok <script> inline tidak valid — JANGAN deploy sebelum diperbaiki');
console.log('check-inline-js: LOLOS — ' + total + ' blok <script> inline valid');
