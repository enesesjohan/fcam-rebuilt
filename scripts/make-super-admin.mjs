// R64: Menjadikan SATU akun admin sebagai SUPER ADMIN Sekolah Lens v2
// (dapat melihat media semua workspace + salin lintas workspace; admin biasa
// tetap tidak bisa melihat media).
// Pakai:  node scripts/make-super-admin.mjs [namauser] [katasandi] [--remote]
//   tanpa --remote → database VPS (lokal); dengan --remote → database Cloudflare.
// Akun admin LAIN otomatis turun menjadi admin biasa (super = 0) — hanya SATU
// super dalam satu waktu. Menjalankan ulang = ganti sandi + pastikan akun ini
// tetap satu-satunya super.
import { readFileSync, writeFileSync, rmSync } from 'node:fs';
import { execSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

process.chdir(join(dirname(fileURLToPath(import.meta.url)), '..'));

const args = process.argv.slice(2);
const REMOTE = args.includes('--remote');
const pos = args.filter((a) => !a.startsWith('--'));
const username = (pos[0] || 'admin').toLowerCase().replace(/[^a-z0-9_-]/g, '').slice(0, 40);
if (!username) { console.error('Username tidak valid.'); process.exit(1); }
const CHARS = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789';
const password = pos[1] || Array.from(crypto.getRandomValues(new Uint8Array(20)), (x) => CHARS[x % CHARS.length]).join('');
if (password.length < 10) { console.error('Kata sandi minimal 10 karakter.'); process.exit(1); }

// Pepper dibaca dari .dev.vars dan tidak pernah dicetak.
let pepper = '';
for (const line of readFileSync('.dev.vars', 'utf8').split('\n')) {
  const m = line.match(/^\s*PIN_PEPPER\s*=\s*(.+?)\s*$/);
  if (m) pepper = m[1];
}
if (!pepper) { console.error('PIN_PEPPER tidak ditemukan di .dev.vars.'); process.exit(1); }

// Hash PERSIS seperti di worker/src/admin.ts: PBKDF2-SHA256 100.000 iterasi atas "admin:SANDI:PEPPER".
const saltHex = Array.from(crypto.getRandomValues(new Uint8Array(16)), (b) => b.toString(16).padStart(2, '0')).join('');
const key = await crypto.subtle.importKey('raw', new TextEncoder().encode(`admin:${password}:${pepper}`), 'PBKDF2', false, ['deriveBits']);
const bits = await crypto.subtle.deriveBits({ name: 'PBKDF2', hash: 'SHA-256', salt: Uint8Array.from(saltHex.match(/../g).map((h) => parseInt(h, 16))), iterations: 100_000 }, key, 256);
const hash = Array.from(new Uint8Array(bits), (b) => b.toString(16).padStart(2, '0')).join('');

// Dua pernyataan: (1) demote semua super lain → admin biasa (jaga invariant
// SATU super); (2) upsert akun target dengan super = 1 (baru ATAU promote
// akun admin yang sudah ada — sandinya diganti yang baru ini).
const sql =
  `UPDATE admins SET super=0 WHERE username<>'${username}';\n` +
  `INSERT INTO admins(id,username,password_hash,salt,iterations,super,created_at) VALUES('${crypto.randomUUID()}','${username}','${hash}','${saltHex}',100000,1,${Date.now()}) ` +
  `ON CONFLICT(username) DO UPDATE SET password_hash=excluded.password_hash, salt=excluded.salt, iterations=excluded.iterations, super=1;`;
const tmp = `/tmp/sl-super-${Date.now()}.sql`;
writeFileSync(tmp, sql);
try {
  execSync(`npx wrangler d1 execute sekolah-lens-v2 ${REMOTE ? '--remote' : '--local'} --file ${tmp}`, { stdio: 'inherit' });
} finally { rmSync(tmp, { force: true }); }
console.log('');
console.log('=== SUPER ADMIN TERSIMPAN (' + (REMOTE ? 'CLOUDFLARE' : 'VPS LOKAL') + ') ===');
console.log('Nama pengguna :', username);
console.log('Kata sandi    :', password);
console.log('Akun admin lain otomatis menjadi admin biasa (super = 0).');
console.log('Buka /admin lalu masuk dengan akun ini — tab "Media" akan muncul.');
