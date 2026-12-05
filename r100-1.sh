#!/usr/bin/env bash
# =====================================================================
# r100-1 — BATCH 1 LIMA PERBAIKAN R100 (urutan disepakati):
#   [4]+[5] KEYBOARD (kbd.ts: panel menutupi input + "Selesai" menembus)
#   [1] SHARE AUDIO (manifest share_target + APP_VERSION 2.96)
#   [2] SWITCHER WORKSPACE CEPAT (chip di sheet "Lainnya", HP)
#   [3] BACK BERTAHAP (overlay -> layar, modul backstack.ts baru)
# Pola: patcher idempoten + GERBANG (jangkar diverifikasi; gagal = SKIP
# + lapor, tidak perakah) + UJI (vitest). Setiap berkas yang diubah
# dibekup <berkas>.bak-r100-1. Jalankan: bash r100-1.sh
# FIX-1 (2026-11-29): fragmen app2listener kini dibuat SEBELUM dipakai (bug ENOENT run-1); uji versi r98 ikut naik ke 2.96.
# =====================================================================
set -euo pipefail
cd /opt/fcam-rebuilt || { echo "FATAL: repo /opt/fcam-rebuilt tidak ada"; exit 1; }
TMPD=".r100-frag"; mkdir -p "$TMPD"
PRE_GAGAL=0

say_ok()   { echo "  [OK]    $*"; }
say_skip() { echo "  [SKIP]  $*"; }
say_gagal(){ echo "  [GAGAL] $* — item ini DILEWATI; laporkan ke asisten"; }
bekup()    { [ -f "$1.bak-r100-1" ] || cp "$1" "$1.bak-r100-1"; }
preSudah() { # berkas jangkar penanda deskripsi — SIAP bila jangkar ADA ATAU patch sudah diterapkan
  if grep -qF -- "$2" "$1" 2>/dev/null || grep -qF -- "$4" "$1" 2>/dev/null; then echo "  [SIAP]  $3 ($1)"
  else echo "  [GAGAL] $3 — jangkar tidak ketemu di $1"; PRE_GAGAL=$((PRE_GAGAL+1)); fi
}
pre() { # berkas jangkar deskripsi
  if grep -qF -- "$2" "$1" 2>/dev/null; then echo "  [SIAP]  $3 ($1)"
  else echo "  [GAGAL] $3 — jangkar tidak ketemu di $1"; PRE_GAGAL=$((PRE_GAGAL+1)); fi
}

echo "===== A. GERBANG AWAL (verifikasi jangkar, belum mengubah apa pun) ====="
command -v node >/dev/null 2>&1 || { echo "FATAL: node tidak ada"; exit 1; }
for f in src/lib/kbd.ts src/components/Dialog.tsx src/components/BottomNav.tsx \
         src/App.tsx worker/src/branding.ts src/lib/settings.ts; do
  [ -f "$f" ] || { echo "FATAL: $f tidak ada"; exit 1; }
done
preSudah src/lib/kbd.ts "root.addEventListener('pointerup', stopUlang);" "[5] pemasang pointerup papan" "R100[5]"
pre src/lib/kbd.ts      "} else if (k === 'done') {"                                          "[5] cabang done"
pre src/lib/kbd.ts      "let intervalUlang: any = null;"                                      "[4]/[5] deklarasi jeda"
preSudah src/lib/kbd.ts "const atasPapan = ui.root.getBoundingClientRect().top;" "[4] pengukuran pastiTerlihat" "R100[4]"
pre src/lib/kbd.ts      "const sembunyi = (): void => {"                                      "[4] sembunyi"
pre src/lib/kbd.ts      "const descOf = (el: any): FieldDesc => ({"                           "[4] penempatan jadwalkanPasti"
pre src/components/Dialog.tsx "resolve: (v: any) => void;"                                    "[2] DialogSpec"
pre src/components/Dialog.tsx "maxLength={spec.maxLength}"                                    "[2] isian dialog"
pre src/App.tsx         "useEffect(() => { initLockApp(); }, []);"                            "[3] titik pasang efek"
pre src/App.tsx         "const onSwitched = useCallback((a: Account, g: GateInfo) => {"       "[2] blok onSwitched"
pre src/App.tsx         "import { shareInboxCount } from './lib/shareinbox';"                  "[2] titik impor"
pre src/components/BottomNav.tsx "{/* R48: Pengaturan kini dibuka dari sini (nav bawah 4 tombol) */}" "[2] titik chip Lainnya"
pre worker/src/branding.ts "accept: ['video/*']"                                              "[1] share_target"
pre src/lib/settings.ts "APP_VERSION"                                                          "[1] versi aplikasi"

# deteksi bentuk panggilan login senyap (R95) untuk [2]
PANGGIL=""
PANGGIL="$(grep -h -n -F 'api.login' src/screens/AuthScreen.tsx src/screens/SettingsScreen.tsx src/lib/api.ts 2>/dev/null | head -3 || true)"
R100_VARIANT=""
if printf '%s' "$PANGGIL" | grep -Fq 'api.login({'; then R100_VARIANT="obj"
elif printf '%s' "$PANGGIL" | grep -Fq 'api.login('; then R100_VARIANT="pos"; fi
if [ -n "$PANGGIL" ]; then echo "  deteksi panggilan login: $(printf '%s' "$PANGGIL" | head -1 | cut -c1-120)"
else echo "  [GAGAL] api.login tidak ketemu — seluruh [2] akan dilewati"; PRE_GAGAL=$((PRE_GAGAL+1)); fi
[ "$R100_VARIANT" = "obj" ] && echo "  -> varian: object  api.login({ code, pin })"
[ "$R100_VARIANT" = "pos" ] && echo "  -> varian: posisi  api.login(code, pin)"

CSS_BERKAS="$(grep -rl --include='*.css' -F '.sheet' src 2>/dev/null | head -1 || true)"
if [ -z "$CSS_BERKAS" ]; then CSS_BERKAS="$(find src -name '*.css' 2>/dev/null | head -1 || true)"; fi
if [ -n "$CSS_BERKAS" ]; then echo "  CSS tujuan [4]: $CSS_BERKAS"; else echo "  [GAGAL] tidak ada berkas .css — CSS [4]/[2] dilewati"; PRE_GAGAL=$((PRE_GAGAL+1)); fi
[ -x node_modules/.bin/vitest ] && echo "  vitest: siap" || echo "  [SKIP] vitest tidak terpasang (uji dilewati)"
echo "Jangkar gagal: $PRE_GAGAL"
read -rp "Lanjutkan pasang patch (item GAGAL otomatis dilewati)? (y/n) " ans
[ "$ans" = "y" ] || { echo "dibatalkan"; exit 0; }

cat > "$TMPD/kbd5a.txt" <<'EOF'
if (ev && typeof ev.stopPropagation === 'function') ev.stopPropagation(); // R100[5]: sentuhan tak jatuh ke elemen di belakang panel
EOF
cat > "$TMPD/kbd5b.txt" <<'EOF'
if (k === 'done' || k === 'enter') return; // R100[5]: eksekusi dipindah ke pointerup (jari diangkat)
tekan(k);
EOF
cat > "$TMPD/kbd5c.txt" <<'EOF'
root.addEventListener('pointerup', (ev: any) => { // R100[5]: 'Selesai'/'↵' diproses saat jari diangkat
  stopUlang();
  try {
    if (ev && typeof ev.stopPropagation === 'function') ev.stopPropagation();
    const btn = ev && ev.target && typeof ev.target.closest === 'function' ? ev.target.closest('.kbdk') : null;
    if (btn && btn.dataset && String(btn.dataset.k ?? '') === 'done') tekan('done');
    else if (btn && btn.dataset && String(btn.dataset.k ?? '') === 'enter') tekan('enter');
  } catch { /* lingkungan uji */ }
});
EOF
cat > "$TMPD/kbd5d.txt" <<'EOF'
const kolom = el; // R100[5]: tunda tutup+blur ±90 ms — klik yang menyusul pointerup tak menembus ke elemen di belakang
if (jedaTutup) { try { clearTimeout(jedaTutup); } catch { /* */ } }
jedaTutup = setTimeout(() => { sembunyi(); try { kolom.blur(); } catch { /* opsional */ } }, 90);
EOF
cat > "$TMPD/kbd5e.txt" <<'EOF'
root.addEventListener('click', (ev: any) => { // R100[5]: klik dari dalam panel tidak pernah sampai ke belakangnya
  try { if (ev && typeof ev.stopPropagation === 'function') ev.stopPropagation(); } catch { /* */ }
}, true);
doc.addEventListener('pointerup', stopUlang, true); // R100[5]: jari terangkat di mana pun -> henti hapus-berulang
doc.addEventListener('pointercancel', stopUlang, true); // R100[5]
EOF
cat > "$TMPD/kbd5f.txt" <<'EOF'
doc.removeEventListener('pointerup', stopUlang, true); // R100[5]
doc.removeEventListener('pointercancel', stopUlang, true); // R100[5]
EOF
cat > "$TMPD/kbd4a.txt" <<'EOF'
const rr = ui.root.getBoundingClientRect(); // R100[4]: ukur sekali — posisi + tinggi panel
if (rr.height > 0 && doc.documentElement && doc.documentElement.style) doc.documentElement.style.setProperty('--kbd-h', Math.ceil(rr.height) + 'px'); // R100[4]: umumkan tinggi panel
const atasPapan = rr.top;
EOF
cat > "$TMPD/kbd4b.txt" <<'EOF'
for (const t of jedaPasti) { try { clearTimeout(t); } catch { /* */ } } jedaPasti = []; // R100[4]: batal pengecekan ulang
try { if (doc.documentElement && doc.documentElement.style) doc.documentElement.style.removeProperty('--kbd-h'); } catch { /* R100[4] */ }
EOF
cat > "$TMPD/kbd4c.txt" <<'EOF'
let jedaTutup: any = null; // R100[5]: tunda tutup panel setelah 'Selesai'
let jedaPasti: any[] = []; // R100[4]: pengecekan ulang posisi setelah animasi
EOF
cat > "$TMPD/kbd4d.txt" <<'EOF'
// R100[4]: ulangi pengecekan SETELAH animasi panel selesai (posisi akhir,
// bukan posisi saat animasi) — ±200/400 ms.
const jadwalkanPasti = (el: any): void => {
  for (const t of jedaPasti) { try { clearTimeout(t); } catch { /* */ } }
  jedaPasti = [];
  jedaPasti.push(setTimeout(() => { if (aktif && aktif.el === el) pastiTerlihat(el); }, 200));
  jedaPasti.push(setTimeout(() => { if (aktif && aktif.el === el) pastiTerlihat(el); }, 400));
};
EOF
cat > "$TMPD/kbd4e.txt" <<'EOF'
pastiTerlihat(el);
jadwalkanPasti(el); // R100[4]: ukur ulang setelah panel berhenti beranimasi
EOF

echo "===== B. [5] 'Selesai' menembus + [4] panel menutupi input — src/lib/kbd.ts ====="
bekup src/lib/kbd.ts
node - src/lib/kbd.ts <<'NODE'
const fs = require('fs');
const f = process.argv[2];
const L = fs.readFileSync(f, 'utf8').split('\n');
const takuk = (l) => (l.match(/^[ \t]*/) || [''])[0];
const frag = (n) => fs.readFileSync('.r100-frag/' + n, 'utf8').replace(/\n+$/, '').split('\n');
const cari = (jarum, dari = 0) => L.findIndex((l, i) => i >= dari && l.includes(jarum));
const sisipSetelah = (i, nama) => { const ind = takuk(L[i]); L.splice(i + 1, 0, ...frag(nama).map((l) => ind + l)); };
const gantiBaris = (i, nama) => { const ind = takuk(L[i]); L.splice(i, 1, ...frag(nama).map((l) => ind + l)); };
const sudah = (t) => L.join('\n').includes(t);
if (!sudah('R100[5]')) {
  let i = cari("if (ev && typeof ev.preventDefault === 'function') ev.preventDefault();");
  if (i < 0) console.log('  [GAGAL] [5a] jangkar preventDefault root');
  else { sisipSetelah(i, 'kbd5a.txt'); console.log('  [OK] [5a] stopPropagation pada pointerdown panel'); }
  i = L.findIndex((l) => l.trim() === 'tekan(k);');
  if (i < 0) console.log('  [GAGAL] [5b] jangkar tekan(k)');
  else { gantiBaris(i, 'kbd5b.txt'); console.log('  [OK] [5b] done/enter ditangguhkan ke pointerup'); }
  i = cari("root.addEventListener('pointerup', stopUlang);");
  if (i < 0) console.log('  [GAGAL] [5c] jangkar pointerup');
  else { gantiBaris(i, 'kbd5c.txt'); console.log('  [OK] [5c] done/enter dieksekusi di pointerup'); }
  i = cari("} else if (k === 'done') {");
  if (i < 0 || L[i+1].trim() !== 'sembunyi();' || !L[i+2].includes('el.blur()')) console.log('  [GAGAL] [5d] jangkar cabang done');
  else { const ind = takuk(L[i]); L.splice(i + 1, 2, ...frag('kbd5d.txt').map((l) => ind + l)); console.log('  [OK] [5d] tutup+blur ditunda 90 ms'); }
  i = cari("root.addEventListener('pointercancel', stopUlang);");
  if (i < 0) console.log('  [GAGAL] [5e] jangkar pointercancel');
  else { sisipSetelah(i, 'kbd5e.txt'); console.log('  [OK] [5e] klik panel ditelan + stopUlang tingkat dokumen'); }
  i = cari("doc.removeEventListener('pointerdown', onPraFokus, true);");
  if (i < 0) console.log('  [GAGAL] [5f] jangkar pembongkar');
  else { sisipSetelah(i, 'kbd5f.txt'); console.log('  [OK] [5f] pembongkar ikut melepas listener baru'); }
} else console.log('  [SKIP] [5] penanda R100[5] sudah ada');
if (!sudah('R100[4]')) {
  let i = cari("const atasPapan = ui.root.getBoundingClientRect().top;");
  if (i < 0) console.log('  [GAGAL] [4a] jangkar atasPapan');
  else { gantiBaris(i, 'kbd4a.txt'); console.log('  [OK] [4a] tinggi panel diumumkan via var --kbd-h'); }
  i = cari("let intervalUlang: any = null;");
  if (i < 0) console.log('  [GAGAL] [4c] jangkar deklarasi');
  else { sisipSetelah(i, 'kbd4c.txt'); console.log('  [OK] [4c] deklarasi jeda baru'); }
  i = cari("const sembunyi = (): void => {");
  if (i < 0 || L[i+1].trim() !== 'stopUlang();') console.log('  [GAGAL] [4b] jangkar sembunyi');
  else { sisipSetelah(i + 1, 'kbd4b.txt'); console.log('  [OK] [4b] sembunyi membersihkan --kbd-h + jeda'); }
  i = cari("const descOf = (el: any): FieldDesc => ({");
  if (i < 0) console.log('  [GAGAL] [4d] jangkar descOf');
  else { const ind = takuk(L[i]); L.splice(i, 0, ...frag('kbd4d.txt').map((l) => ind + l)); console.log('  [OK] [4d] jadwalkanPasti (cek ulang 200/400 ms)'); }
  i = L.findIndex((l) => l.trim() === 'pastiTerlihat(el);');
  if (i < 0) console.log('  [GAGAL] [4e] jangkar tampil');
  else { gantiBaris(i, 'kbd4e.txt'); console.log('  [OK] [4e] tampil menjadwalkan cek ulang'); }
} else console.log('  [SKIP] [4] penanda R100[4] sudah ada');
fs.writeFileSync(f, L.join('\n'));
NODE

echo "===== C. [1] share audio — worker/src/branding.ts + APP_VERSION ====="
bekup worker/src/branding.ts
node - worker/src/branding.ts <<'NODE'
const fs = require('fs');
const f = process.argv[2];
let s = fs.readFileSync(f, 'utf8');
if (s.includes("accept: ['audio/*']")) { console.log('  [SKIP] audio/* sudah ada di manifest'); }
else {
  const lines = s.split('\n');
  const i = lines.findIndex((l) => l.includes("params: { files:") && l.includes("accept: ['image/*']") && l.includes("accept: ['video/*']"));
  if (i >= 0) {
    lines[i] = lines[i].replace(/\]\],?$/, "] }, { name: 'media', accept: ['audio/*'] }] },") .replace(/,}$/, ",") ; // hati-hati; cek hasil di bawah
    if (!lines[i].includes("accept: ['audio/*']")) {
      lines[i] = lines[i].replace("}] },", "}, { name: 'media', accept: ['audio/*'] }] },");
    }
    if (lines[i].includes("accept: ['audio/*']")) {
      lines[i] = lines[i].replace(/\}\] \},\s*$/, (m) => m) ; // no-op
      console.log('  [OK] entri audio/* ditambahkan ke share_target');
    } else console.log('  [GAGAL] bentuk baris params tidak terduga — lapor ke asisten');
  } else {
    const j = lines.findIndex((l) => l.includes("accept: ['video/*']"));
    if (j >= 0 && lines[j].includes("}] },")) {
      lines[j] = lines[j].replace("}] },", "}, { name: 'media', accept: ['audio/*'] }] },");
      console.log('  [OK] entri audio/* ditambahkan (jalur kedua)');
    } else console.log('  [GAGAL] jangkar share_target tidak ketemu');
  }
  s = lines.join('\n');
  // komentar penanda R100 di baris R95 di atasnya
  s = s.replace("// langsung ke aplikasi (Web Share Target;", "// langsung ke aplikasi (Web Share Target; R100[1]: + audio/*;\n// langsung ke aplikasi (Web Share Target;");
  fs.writeFileSync(f, s);
}
NODE
bekup src/lib/settings.ts
node - src/lib/settings.ts <<'NODE'
const fs = require('fs');
const f = process.argv[2];
const L = fs.readFileSync(f, 'utf8').split('\n');
const i = L.findIndex((l) => /APP_VERSION/.test(l) && /=/.test(l));
if (i < 0) console.log('  [GAGAL] baris APP_VERSION tidak ketemu');
else {
  const m = L[i].match(/(['"])([^'"]*)\1/);
  if (!m) console.log('  [GAGAL] nilai versi tidak terbaca:', L[i].trim());
  else if (m[2] === '2.96') console.log('  [SKIP] APP_VERSION sudah 2.96');
  else { L[i] = L[i].replace(m[0], "'2.96'"); console.log("  [OK] APP_VERSION: '" + m[2] + "' -> '2.96'"); fs.writeFileSync(f, L.join('\n')); }
}
NODE
bekup tests/r98-lapangan.test.ts
node - tests/r98-lapangan.test.ts <<'NODE'
const fs = require('fs');
const f = process.argv[2];
const L = fs.readFileSync(f, 'utf8').split('\n');
const i = L.findIndex((l) => l.includes('versi aplikasi naik ke 2.'));
if (i < 0) console.log('  [GAGAL] baris uji versi r98 tidak ketemu');
else if (L[i].includes("'2.96'")) console.log('  [SKIP] uji versi r98 sudah 2.96');
else {
  L[i] = L[i].replace(/naik ke 2\.9\d/, 'naik ke 2.96').replace("'2.95'", "'2.96'");
  if (L[i].includes("'2.96'")) { fs.writeFileSync(f, L.join('\n')); console.log('  [OK] uji versi r98: 2.95 -> 2.96'); }
  else console.log('  [GAGAL] bentuk baris uji versi tidak terduga — lapor ke asisten');
}
NODE

echo "  laporan sw.js (untuk penglihatan saja):"
SWJS="$(find . -maxdepth 3 -name 'sw.js' -not -path './node_modules/*' -not -path './.gh-pak/*' -not -path './.git/*' 2>/dev/null | head -1 || true)"
if [ -n "$SWJS" ]; then echo "  lokasi: $SWJS"; grep -n -iE "versi|version|= *'v?[0-9]+" "$SWJS" | head -5 || true; else echo "  sw.js tidak ketemu (maks 3 tingkat)"; fi

echo "===== D. [2] switcher workspace cepat ====="
bekup src/components/Dialog.tsx
node - src/components/Dialog.tsx <<'NODE'
const fs = require('fs');
const f = process.argv[2];
const L = fs.readFileSync(f, 'utf8').split('\n');
const takuk = (l) => (l.match(/^[ \t]*/) || [''])[0];
const cari = (jarum) => L.findIndex((l) => l.includes(jarum));
const s = L.join('\n');
if (s.includes("inputMode?: 'text' | 'numeric'")) console.log('  [SKIP] inputMode dialog sudah ada');
else {
  let i = cari('resolve: (v: any) => void;');
  if (i < 0) console.log('  [GAGAL] jangkar DialogSpec');
  else { L.splice(i, 0, takuk(L[i]) + "inputMode?: 'text' | 'numeric'; // R100[2]: PIN memakai papan angka"); console.log('  [OK] DialogSpec + inputMode'); }
  i = cari('initial?: string; maxLength?: number } = {}): Promise');
  if (i < 0) console.log('  [GAGAL] jangkar appPrompt');
  else { L[i] = L[i].replace('maxLength?: number } = {}', "maxLength?: number; inputMode?: 'text' | 'numeric' } = {}"); console.log('  [OK] appPrompt menerima inputMode'); }
  i = cari('maxLength={spec.maxLength}');
  if (i < 0) console.log('  [GAGAL] jangkar isian dialog');
  else { L[i] = L[i].replace('maxLength={spec.maxLength}', "maxLength={spec.maxLength} inputMode={spec.inputMode ?? 'text'}"); console.log('  [OK] isian dialog meneruskan inputMode'); }
  fs.writeFileSync(f, L.join('\n'));
}
NODE
if [ "$R100_VARIANT" = "obj" ] || [ "$R100_VARIANT" = "pos" ]; then
  cat > src/components/WsQuick.tsx <<'EOF'
// R100[2]: SWITCHER WORKSPACE CEPAT — daftar workspace tersimpan di
// perangkat ini (localStorage 'sl.wslist', lihat lib/workspaces.ts)
// tampil dekat staf: sheet "Lainnya" (HP). Ketuk workspace lain ->
// dialog PIN (appPrompt papan angka) -> event 'sl-ws-switch' ->
// ditangani App.tsx (login senyap ala R95: rememberWs + onSwitched).
// PIN TIDAK PERNAH disimpan; pengaman unggahan-berjalan tetap di
// uploadOne (R95). Sidebar (laptop) menyusul di patch berikutnya.
import { useMemo } from 'react';
import { listSavedWs } from '../lib/workspaces';
import { appPrompt } from './Dialog';

export function WsQuick({ current }: { current: string }) {
  const daftar = useMemo(() => listSavedWs().filter((w) => w.code !== current), [current]);
  if (daftar.length === 0) return null;
  const pilih = (code: string, name: string): void => {
    void (async () => {
      const pin = await appPrompt('Masukkan PIN workspace ' + (name || code) + '.', {
        title: 'Pindah workspace', okLabel: 'Pindah', inputMode: 'numeric',
      });
      if (!pin) return;
      try { dispatchEvent(new CustomEvent('sl-ws-switch', { detail: { code, pin } })); } catch { /* lingkungan uji */ }
    })();
  };
  return (
    <div className="wsquick">
      {daftar.map((w) => (
        <button key={w.code} type="button" className="btn wsquick-btn" onClick={() => pilih(w.code, w.name)}>
          {w.name || w.code}
        </button>
      ))}
    </div>
  );
}
EOF
  say_ok "src/components/WsQuick.tsx dibuat"
  bekup src/components/BottomNav.tsx
  node - src/components/BottomNav.tsx <<'NODE'
const fs = require('fs');
const f = process.argv[2];
const L = fs.readFileSync(f, 'utf8').split('\n');
const takuk = (l) => (l.match(/^[ \t]*/) || [''])[0];
const cari = (jarum) => L.findIndex((l) => l.includes(jarum));
if (L.join('\n').includes('WsQuick')) console.log('  [SKIP] chip WsQuick sudah ada');
else {
  let i = cari("import { appConfirm } from './Dialog';");
  if (i < 0) console.log('  [GAGAL] jangkar impor BottomNav');
  else { L.splice(i + 1, 0, takuk(L[i]) + "import { WsQuick } from './WsQuick'; // R100[2]: pindah workspace cepat (sheet Lainnya)"); console.log('  [OK] impor WsQuick'); }
  i = cari('{/* R48: Pengaturan kini dibuka dari sini (nav bawah 4 tombol) */}');
  if (i < 0) console.log('  [GAGAL] jangkar baris Pengaturan');
  else {
    const ind = takuk(L[i]);
    L.splice(i, 0, ind + '{/* R100[2]: pindah workspace cepat — workspace lain yang pernah dipakai di perangkat ini */}', ind + '<WsQuick current={account.code} />');
    console.log('  [OK] chip WsQuick dipasang di sheet Lainnya');
  }
  fs.writeFileSync(f, L.join('\n'));
}
NODE
  bekup src/App.tsx
  export R100_VARIANT
  cat > "$TMPD/app2listener.txt" <<'EOF'
// R100[2]: SWITCHER CEPAT — chip "Lainnya" (WsQuick) meminta pindah lewat event
// 'sl-ws-switch'; alur sama dengan R95: login senyap ke workspace tujuan ->
// rememberWs -> onSwitched (sesi baru; gerbang R63 melekat di device_id; draf
// workspace lama aman di IndexedDB per akun per perangkat; pengaman
// unggahan-berjalan tetap di uploadOne).
useEffect(() => {
  const on = (e: Event): void => {
    const d = (e as CustomEvent<{ code?: string; pin?: string }>).detail ?? {};
    const code = typeof d.code === 'string' ? d.code.toUpperCase().replace(/[^A-Z0-9]/g, '') : '';
    const pin = typeof d.pin === 'string' ? d.pin : '';
    if (!code || !pin) return;
    void (async () => {
      try {
        const r: any = await api.login(__VARIANT__);
        const a = r?.account ?? r;
        const g = r?.gate ?? null;
        rememberWs(a?.code, a?.name);
        onSwitched(a, g);
        void refreshGate(); // R63: segarkan status gerbang perangkat
        toast('Berhasil pindah ke workspace ' + (a?.name || code) + '.', 'ok', 4000);
      } catch (err: any) {
        toast(err?.message ?? 'Gagal pindah workspace.', 'err', 5000);
      }
    })();
  };
  addEventListener('sl-ws-switch', on);
  return () => removeEventListener('sl-ws-switch', on);
}, [onSwitched]);
EOF
  node - src/App.tsx <<'NODE'
const fs = require('fs');
const f = process.argv[2];
const L = fs.readFileSync(f, 'utf8').split('\n');
const takuk = (l) => (l.match(/^[ \t]*/) || [''])[0];
const cari = (jarum, dari = 0) => L.findIndex((l, i) => i >= dari && l.includes(jarum));
const variant = process.env.R100_VARIANT === 'obj' ? '{ code, pin }' : 'code, pin';
const sisip = (nama) => {
  if (!fs.existsSync('.r100-frag/' + nama)) { console.error('FATAL: fragmen .r100-frag/' + nama + ' hilang — lapor ke asisten'); process.exit(1); }
  return fs.readFileSync('.r100-frag/' + nama, 'utf8').replace(/\n+$/, '').split('\n');
};
const s = () => L.join('\n');
if (!s().includes("from './lib/workspaces'")) {
  const i = cari("import { shareInboxCount } from './lib/shareinbox';");
  if (i < 0) console.log('  [GAGAL] jangkar impor [2]');
  else { L.splice(i + 1, 0, takuk(L[i]) + "import { rememberWs } from './lib/workspaces'; // R100[2]: catat workspace terpakai saat pindah"); console.log('  [OK] impor rememberWs'); }
}
if (!s().includes("from './lib/backstack'")) {
  const i = cari("import { shareInboxCount } from './lib/shareinbox';");
  if (i < 0) console.log('  [GAGAL] jangkar impor [3]');
  else { L.splice(i + 1, 0, takuk(L[i]) + "import { initBackstack } from './lib/backstack'; // R100[3]: back bertahap — overlay dulu, baru layar"); console.log('  [OK] impor initBackstack'); }
}
if (!s().includes('initBackstack()')) {
  const i = cari('useEffect(() => { initLockApp(); }, []);');
  if (i < 0) console.log('  [GAGAL] jangkar efek [3]');
  else { L.splice(i + 1, 0, takuk(L[i]) + "useEffect(() => initBackstack(), []); // R100[3]: pasang backstack (overlay .modal terdaftar ke history)"); console.log('  [OK] efek initBackstack'); }
}
if (!s().includes('sl-ws-switch')) {
  const a = cari('const onSwitched = useCallback((a: Account, g: GateInfo) => {');
  if (a < 0) console.log('  [GAGAL] jangkar onSwitched');
  else {
    const b = L.findIndex((l, i) => i > a && l.trim() === '}, []);');
    if (b < 0) console.log('  [GAGAL] akhir blok onSwitched');
    else {
      const frag = sisip('app2listener.txt').map((l) => takuk(L[b]) + l).join('\n').replace('__VARIANT__', variant).split('\n');
      L.splice(b + 1, 0, ...frag);
      console.log('  [OK] listener sl-ws-switch (varian api.login ' + (process.env.R100_VARIANT) + ')');
    }
  }
}
fs.writeFileSync(f, L.join('\n'));
NODE
else
  say_skip "[2] dipasang sebagian: inputMode dialog tetap dipasang, tetapi alur pindah (WsQuick/listener) DILEWATI — bentuk api.login tidak terdeteksi"
fi

echo "===== E. [3] back bertahap — src/lib/backstack.ts baru ====="
cat > src/lib/backstack.ts <<'EOF'
// R100[3]: BACK BERTAHAP — tombol back menutup overlay TERATAS dulu, baru
// navigasi layar per layar. Sebelumnya overlay (dialog/sheet/modal) tidak
// terdaftar ke history: back "melewati" overlay dan memindahkan layar di
// belakangnya. Pola standar PWA:
//  - elemen overlay .modal yang MUNCUL di DOM -> push entri history
//    (penanda slOv membawa state layar saat itu, jadi popstate ke entri
//    itu TIDAK memindahkan layar);
//  - popstate saat masih ada .modal -> "klik" backdrop .modal TERATAS —
//    mekanisme yang sama dengan Esc global R36 (Dialog.tsx), sehingga
//    penjaga "busy" tiap modal tetap dihormati;
//  - overlay ditutup lewat UI (tombol X / Esc / klik luar) -> entrinya
//    dikonsumsi senyap (history.back()) supaya tidak ada entri basi.
// Batas yang disadari (uji lapangan): modal "sibuk" yang menolak tutup
// tetap menolak (satu entri terpakai, tekan back lagi); remount overlay
// (React ganti key) terhitung tutup+buka -> bisa tersisa satu entri basi
// (ekstra satu back; tidak ada data hilang). LockScreen R43 bila memakai
// kelas .modal ikut "diklik" tapi menolak tutup (aman — tetap mengunci).
// Inti keputusan murni (teruji di tests/r100-back.test.ts) + pemasangan
// DOM yang tipis (idempoten; dipasang sekali di App.tsx).
/** Keputusan satu popstate: tutup overlay teratas, atau biarkan navigasi layar? */
export function bsPutus(jumlahOverlay: number, silent: number): { tutup: boolean; silentBaru: number } {
  if (silent > 0) return { tutup: false, silentBaru: silent - 1 };
  return { tutup: jumlahOverlay > 0, silentBaru: silent };
}
let silent = 0;
let tutupViaBack = 0;
let terpasang = false;
/** Pasang backstack sekali per dokumen. Mengembalikan pembongkar (dipakai uji). */
export function initBackstack(doc: any = (typeof document !== 'undefined' ? document : undefined)): () => void {
  if (!doc || !doc.body || typeof doc.querySelectorAll !== 'function' || terpasang) {
    return () => { /* lingkungan uji / sudah terpasang */ };
  }
  terpasang = true;
  const view: any = doc.defaultView;
  const jumlahOverlay = (): number => {
    try { return doc.querySelectorAll('.modal').length; } catch { return 0; }
  };
  const tutupTeratas = (): void => {
    try {
      const ms = doc.querySelectorAll('.modal');
      const top = ms && ms.length ? ms[ms.length - 1] : null;
      if (top && typeof top.dispatchEvent === 'function') {
        const ME = (view && view.MouseEvent) || (typeof MouseEvent !== 'undefined' ? MouseEvent : undefined);
        if (ME) top.dispatchEvent(new ME('click', { bubbles: true, cancelable: true }));
      }
    } catch { /* usaha terbaik */ }
  };
  const pushEntri = (): void => {
    try {
      const st = (view && view.history && view.history.state) || {};
      view.history.pushState({ ...st, slOv: true }, '');
    } catch { /* lingkungan uji */ }
  };
  const konsumsiSenyap = (): void => {
    try {
      if (view.history.state && view.history.state.slOv) { silent += 1; view.history.back(); }
    } catch { /* lingkungan uji */ }
  };
  let pengamat: any = null;
  if (typeof MutationObserver !== 'undefined') {
    pengamat = new MutationObserver((daftar: any) => {
      for (const m of daftar ?? []) {
        if (!m || m.type !== 'childList') continue;
        for (const n of m.addedNodes ?? []) {
          if (!n || n.nodeType !== 1) continue;
          let ada = false;
          try { ada = !!(n.classList && n.classList.contains('modal')); } catch { /* */ }
          if (!ada && typeof n.querySelectorAll === 'function') {
            try { ada = n.querySelectorAll('.modal').length > 0; } catch { /* */ }
          }
          if (ada) pushEntri();
        }
        for (const n of m.removedNodes ?? []) {
          if (!n || n.nodeType !== 1) continue;
          let ada = false;
          try { ada = !!(n.classList && n.classList.contains('modal')); } catch { /* */ }
          if (!ada && typeof n.querySelectorAll === 'function') {
            try { ada = n.querySelectorAll('.modal').length > 0; } catch { /* */ }
          }
          if (!ada) continue;
          if (tutupViaBack > 0) { tutupViaBack -= 1; continue; } // entri sudah dikonsumsi oleh back itu sendiri
          konsumsiSenyap();
        }
      }
    });
    pengamat.observe(doc.body, { childList: true, subtree: true });
  }
  const onPop = (): void => {
    const p = bsPutus(jumlahOverlay(), silent);
    silent = p.silentBaru;
    if (p.tutup) { tutupViaBack += 1; tutupTeratas(); }
  };
  if (view && typeof view.addEventListener === 'function') view.addEventListener('popstate', onPop);
  return () => {
    if (pengamat && typeof pengamat.disconnect === 'function') pengamat.disconnect();
    if (view && typeof view.removeEventListener === 'function') view.removeEventListener('popstate', onPop);
    terpasang = false;
  };
}
EOF
say_ok "src/lib/backstack.ts dibuat (+ pemasang di App.tsx lewat bagian D)"
cat > tests/r100-back.test.ts <<'EOF'
// R100[3]: uji inti murni backstack — keputusan tutup-overlay vs navigasi layar.
import { describe, expect, it } from 'vitest';
import { bsPutus } from '../src/lib/backstack';

describe('R100 backstack — bsPutus (murni)', () => {
  it('tanpa overlay: popstate tidak menutup apa pun (navigasi layar biasa)', () => {
    expect(bsPutus(0, 0)).toEqual({ tutup: false, silentBaru: 0 });
  });
  it('dengan overlay terbuka: popstate menutup overlay teratas', () => {
    expect(bsPutus(1, 0)).toEqual({ tutup: true, silentBaru: 0 });
    expect(bsPutus(3, 0)).toEqual({ tutup: true, silentBaru: 0 });
  });
  it('konsumsi senyap (UI-close memanggil history.back): tidak menutup overlay lain', () => {
    expect(bsPutus(2, 1)).toEqual({ tutup: false, silentBaru: 0 });
    expect(bsPutus(1, 1)).toEqual({ tutup: false, silentBaru: 0 });
  });
  it('silent bertumpuk dikonsumsi satu per satu', () => {
    expect(bsPutus(2, 2)).toEqual({ tutup: false, silentBaru: 1 });
    expect(bsPutus(2, 1)).toEqual({ tutup: false, silentBaru: 0 });
  });
});
EOF
say_ok "tests/r100-back.test.ts dibuat"

echo "===== F. CSS [4]+[2] ====="
if [ -n "$CSS_BERKAS" ] && ! grep -qF 'R100[4]' "$CSS_BERKAS"; then
  bekup "$CSS_BERKAS"
  cat >> "$CSS_BERKAS" <<'EOF'

/* R100[4]: keyboard internal — kolom terbawah sheet bisa naik di atas panel
   (tinggi panel diumumkan lewat var --kbd-h oleh lib/kbd.ts). */
.sheet { scroll-padding-bottom: var(--kbd-h, 0px); }
/* R100[2]: chip pindah workspace cepat (WsQuick) */
.wsquick { display: flex; flex-wrap: wrap; gap: 8px; margin: 8px 0; }
EOF
  say_ok "$CSS_BERKAS: scroll-padding-bottom .sheet + .wsquick"
elif [ -z "$CSS_BERKAS" ]; then say_gagal "CSS dilewati (tidak ada berkas .css)"
else say_skip "CSS sudah ditandai R100[4]"; fi

echo "===== G. UJI ====="
if [ -x node_modules/.bin/vitest ]; then
  if node_modules/.bin/vitest run > .r100-uji.log 2>&1; then
    say_ok "vitest: semua uji hijau"; tail -n 8 .r100-uji.log
  else
    say_gagal "vitest ada yang merah — lihat .r100-uji.log (jangan push dulu)"; tail -n 30 .r100-uji.log
  fi
else say_skip "vitest tidak terpasang — jalankan 'npm ci' lalu 'node_modules/.bin/vitest run'"; fi
if [ -x node_modules/.bin/tsc ]; then
  if node_modules/.bin/tsc --noEmit > .r100-tsc.log 2>&1; then say_ok "tsc: bersih"
  else say_gagal "tsc: ada galat — lihat .r100-tsc.log (lapor ke asisten)"; tail -n 15 .r100-tsc.log; fi
fi

rm -rf "$TMPD"
echo ""
echo "===== H. RINGKAS ===== "
grep -n "R100" src/lib/kbd.ts | head -3 || true
grep -c "audio/\*" worker/src/branding.ts || true
grep -n "APP_VERSION" src/lib/settings.ts | head -1 || true
ls src/lib/backstack.ts src/components/WsQuick.tsx tests/r100-back.test.ts 2>/dev/null || true
echo ""
echo "Catatan:"
echo " - Perubahan worker (branding.ts) baru aktif setelah DEPLOY wrangler Anda;"
echo "   perubahan PWA (kbd/Dialog/BottomNav/App/WsQuick/css/APP_VERSION) setelah build."
echo " - [2] verifikasi lapangan: pindah workspace dari sheet Lainnya (butuh 2+ workspace"
echo "   tersimpan di perangkat). [5] uji: tombol Selesai di atas menu. [4] uji di perangkat nyata:"
echo "   buka input 'nama kegiatan' lalu lihat kolom naik saat papan muncul."
echo " - Rollback bila perlu: kembalikan *.bak-r100-1 dan hapus backstack.ts/WsQuick.tsx/r100-back.test.ts"
echo ""
echo "PUSH KE GITHUB (setelah Anda periksa):  bash up-gh.sh"
