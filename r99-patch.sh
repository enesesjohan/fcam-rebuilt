# ============================================================
# R99 (v2.95) — Ocami
#  - Pensiunkan modul AI: Baca teks/OCR, pencarian pintar, cari
#    kembar, label pintar (potong latar + bersihkan suara tetap).
#  - Panel "Foto kembar terdeteksi" dimatikan langsung.
#  - Lencana teks "Di Cloud"/"Gagal" -> ikon SVG (bila ketemu).
#  - Versi aplikasi -> 2.95.
#  - Cek pembaruan diberi cache no-store (anti banner palsu).
#  Aman: backup otomatis, tidak menyentuh live sebelum deploy.
# Jalankan: tempel seluruh blok ini di SSH root@esyer.
# ============================================================
cd /opt/fcam-rebuilt || { echo "folder /opt/fcam-rebuilt tidak ada"; exit 1; }
TS=$(date +%Y%m%d-%H%M%S)
BK="backup/r99-$TS"; mkdir -p "$BK"
echo "===== BACKUP -> $BK ====="
for f in src/lib/settings.ts src/lib/update.ts src/App.tsx src/screens/GalleryScreen.tsx src/screens/SettingsScreen.tsx src/app.css; do
  [ -f "$f" ] && cp "$f" "$BK/$(printf '%s' "$f" | tr '/' '_')" && echo "  + $f"
done

echo; echo "===== A. INTEL (bahan patch lanjutan r99) ====="
echo "--- A1. src/lib/settings.ts PENUH ---"
cat -n src/lib/settings.ts
echo "--- A2. pemakaian modul AI ---"
grep -rn "AI_MODULE_META\|aiModules\|AiModules" src --include=*.ts --include=*.tsx | head -25
grep -n "smartSupported\|rankByMeaning\|ocrSupported\|ocrPhoto\|embedForLabels" src/screens/GalleryScreen.tsx | head -20
echo "--- A3. foto kembar ---"
grep -n "kembar\|Kembar\|twin" src/screens/GalleryScreen.tsx | head -25
grep -rln "kembar\|twin" src/lib | head -8
echo "--- A4. src/lib/update.ts PENUH ---"
cat -n src/lib/update.ts
echo "--- A5. App.tsx 55-100 + tombol pembaruan + menu Lainnya ---"
awk 'NR>=55 && NR<=100 {printf "%d\t%s\n", NR, $0}' src/App.tsx
grep -rn "Periksa pembaruan\|Pembaruan tersedia\|checkUpdate" src/screens src/App.tsx | head -12
grep -rn "Lainnya" src/screens src/App.tsx | head -12
echo "--- A6. lencana status (bahan r99 ikon) ---"
grep -n "Di Cloud\|di cloud\|Di cloud\|Gagal\|Antre\|antre\|Antrean" src/screens/GalleryScreen.tsx | head -30
grep -rn "Di Cloud\|Gagal\|Antre" src/components 2>/dev/null | head -12
echo "--- A7. Bagikan ke Ocami (share target R95) ---"
grep -rn "share_target\|shareTarget\|ShareTarget" src public wrangler.toml 2>/dev/null | head -10
ls public 2>/dev/null | head -12
grep -n "readShareInbox\|clearShareInbox\|shareinbox" src/screens/GalleryScreen.tsx | head -8
echo "--- A8. ganti workspace (bahan r99-4) ---"
grep -n "wsList\|wsPick\|doSwitchWs\|onSwitched\|listSavedWs\|rememberWs" src/screens/SettingsScreen.tsx src/App.tsx | head -25
echo "--- A9. APP_VERSION & ikon antrean ---"
grep -rn "APP_VERSION" src | head -6
grep -n "Upload\|RefreshCw\|CloudOff" src/screens/GalleryScreen.tsx | head -12

echo; echo "===== B. PATCH ====="
python3 - <<'PYEOF'
import re, io, glob

Q = chr(39)  # tanda petik tunggal, agar regex bebas dari campuran petik

def load(p):
    with io.open(p, encoding='utf-8') as fh: return fh.read()

def save(p, s):
    with io.open(p, 'w', encoding='utf-8') as fh: fh.write(s)
    print('   [OK] ditulis: ' + p)

SET='src/lib/settings.ts'; GAL='src/screens/GalleryScreen.tsx'; UPD='src/lib/update.ts'
KEEPRE=re.compile(r'cutout|potong|denoise|bersih|suara', re.I)

print('-- B4: nomor versi -> 2.95 --')
bumped=False
for p in sorted(glob.glob('src/**/*.ts*', recursive=True)):
    s=load(p)
    m=re.search(r"APP_VERSION\s*=\s*'([0-9.]+)'", s)
    if m:
        print('   versi lama: ' + m.group(1) + ' -> 2.95   (' + p + ')')
        s = s[:m.start()] + "APP_VERSION = '2.95'" + s[m.end():]
        save(p, s); bumped=True; break
if not bumped: print('   [SKIP] definisi APP_VERSION tidak ketemu (lihat A9)')

print('-- B1: modul AI dipensiunkan (settings.ts) --')
s=load(SET); orig=s
fields=[]
m=re.search(r'(?:interface|type)\s+AiModules\b[^{=]*[={]\s*\n(.*?)^\s*\}', s, re.S|re.M)
if m: fields=re.findall(r'([A-Za-z_]\w*)\s*\??:', m.group(1))
if not fields:
    m=re.search(r'(?:interface|type)\s+AiModules\b[^{=]*[={]\s*([^}\n]+)[\}\n]', s)
    if m: fields=re.findall(r'([A-Za-z_]\w*)\s*\??:', m.group(1))
if fields:
    cand=[f for f in fields if not KEEPRE.search(f)]
else:
    print('   [WARN] blok AiModules tidak terbaca — pakai daftar tebakan (lihat A1)')
    cand=['ocr','smart','cari','cariPintar','semantik','semantic','kembar','twin','twins','label','labels','labelPintar','slabel','slabels']
# saring tegas: hanya field yang di file ini benar-benar bernilai boolean literal
retired=[f for f in dict.fromkeys(cand) if re.search(r'\b'+re.escape(f)+r'\s*:\s*(true|false)\b', s)]
print('   field AiModules: ' + (', '.join(fields) if fields else '(tak terbaca)'))
print('   dipensiunkan: ' + (', '.join(retired) if retired else '(kosong)'))
for f in retired:
    s2=re.sub(r'\b'+re.escape(f)+r'\s*:\s*true\b', f+': false', s)
    if s2!=s: print('   [OK] default ' + f + ': true -> false'); s=s2
if retired:
    ids='|'.join(re.escape(x) for x in retired)
    pat_meta=r"\s*\{[^{}]*\b(?:id|key)\s*:\s*['\"](?:"+ids+r")['\"][^{}]*\},?"
    im=re.search(r'AI_MODULE_META\b', s)
    if im:
        ieq=s.find('=', im.end())
        ib=s.find('[', ieq) if ieq>0 else -1
        j=s.find(']', ib) if ib>0 else -1
        if j>0:
            block=s[ib+1:j]
            block2,cnt=re.subn(pat_meta, '', block)
            if cnt:
                s=s[:ib+1]+block2+s[j:]
                print('   [OK] ' + str(cnt) + ' entri toggle AI dihapus dari AI_MODULE_META')
            else:
                print('   [SKIP] tidak ada entri cocok di blok AI_MODULE_META')
        else:
            print('   [SKIP] blok array AI_MODULE_META tidak terbaca')
    else:
        print('   [SKIP] AI_MODULE_META tidak ketemu — toggle mungkin dibangun manual (lihat A2)')
pcnt=[0]
def wrapparse(mm):
    pcnt[0]+=1
    return '__r99ai(JSON.parse(' + mm.group(1) + '))'
s2=re.sub(r'JSON\.parse\(([^()]*(?:\([^()]*\)[^()]*)*)\)', wrapparse, s)
if pcnt[0] and '__r99ai' not in orig:
    helper='''
// R99: modul AI dipensiunkan (Baca teks/OCR, pencarian pintar, foto kembar,
// label pintar) — paksa mati saat setelan lama perangkat masih menyimpan true.
function __r99ai<T>(v: T): T {
  try {
    const o: any = v;
    const a: any = o ? (o.aiModules ?? o.ai) : null;
    if (a && typeof a === 'object') {
      for (const k of Object.keys(a)) {
        if (!/cutout|potong|denoise|bersih|suara/i.test(k)) a[k] = false;
      }
    }
  } catch { /* setelan tidak biasa — biarkan */ }
  return v;
}
'''
    s = s2.rstrip() + '\n' + helper
    print('   [OK] penjaga AI-off dipasang di ' + str(pcnt[0]) + ' titik JSON.parse')
else:
    print('   [SKIP] JSON.parse tidak ketemu / penjaga sudah ada — lihat A1')
if s!=orig: save(SET, s)
else: print('   [SKIP] settings.ts tidak berubah')

print('-- B2: panel "Foto kembar terdeteksi" dimatikan --')
g0=load(GAL); g=g0
old='{!isVideo && !audio && twinPeers && twinPeers.length > 0 && ('
new='{!isVideo && !audio && false && twinPeers && twinPeers.length > 0 && ( /* R99: cari kembar dipensiunkan */'
c=g.count(old)
if c:
    g=g.replace(old,new); print('   [OK] panel kembar dimatikan di ' + str(c) + ' tempat')
else:
    print('   [SKIP] pola panel kembar tidak ketemu persis — kirim A3')
gB2=g

print('-- B3: lencana teks -> ikon --')
def swap_label(gg, label, elem):
    tot=[0]; c1=[0]
    def r1(mm):
        c1[0]+=1; tot[0]+=1
        return '>' + '<' + elem + ' />'   # pertahankan ">" penutup tag pembuka
    gg=re.sub(r'>\s*'+re.escape(label)+r'\s*(?=<)', r1, gg)
    def r2(mm):
        awal=gg[max(0, mm.start()-60):mm.start()]
        if re.search(r'(title|aria-[a-z]+|label|text)\s*[:=]\s*$', awal): return mm.group(0)
        tot[0]+=1
        return '<' + elem + ' />'
    pat_lit=r"(?<![\w])'"+re.escape(label)+r"'"
    gg=re.sub(pat_lit, r2, gg)
    if tot[0]: print('   [OK] "'+label+'" -> <'+elem+' />  (teks JSX: '+str(c1[0])+', literal: '+str(tot[0]-c1[0])+')')
    return gg, tot[0]

pat_var=r"['\">]([Dd]i [Cc]loud[^'\"<\n]{0,26})(?=['\"<])"
vc=sorted(set(re.findall(pat_var, g)), key=len, reverse=True)
print('   varian teks cloud: ' + (' | '.join(vc) if vc else '(tidak ketemu di GalleryScreen)'))
for v in vc:
    elem='IcCloudOk' if re.search('cek|check|klis|centang|'+chr(0x2713), v, re.I) else 'IcCloud'
    g,_=swap_label(g, v, elem)
pat_gag=r"['\">](Gagal[^'\"<\n]{0,14})(?=['\"<])"
vg=sorted(set(re.findall(pat_gag, g)), key=len, reverse=True)
print('   varian teks gagal: ' + (' | '.join(vg) if vg else '(tidak ketemu)'))
for v in vg:
    if v=='Gagal':
        g,_=swap_label(g, v, 'IcWarn')
    else:
        print('   (dilewati — pesan error, bukan lencana): "'+v+'"')

print('-- B3b: penjaga AI-off di sisi pemakai (GalleryScreen) --')
alias=None; mend=0
m1=re.search(r'(?:const|let)\s*\{[^}]*?\baiModules\b\s*:\s*([A-Za-z_]\w*)[^}]*\}\s*=[^\n]*\n', g)
if m1: alias=m1.group(1); mend=m1.end()
else:
    m2=re.search(r'(?:const|let)\s+([A-Za-z_]\w*)\s*=\s*[^;\n]*\b(?:aiModules|settings\.ai)\b[^\n]*\n', g)
    if m2: alias=m2.group(1); mend=m2.end()
if alias and '__aiR99' not in g:
    ins=('  // R99: penjaga pemakai — modul AI pensiun dipaksa mati walau setelan lama menyimpan true\n'
         '  const __aiR99 = '+alias+' as unknown as Record<string, unknown> | null;\n'
         '  if (__aiR99) for (const __k of Object.keys(__aiR99)) if (!/cutout|potong|denoise|bersih|suara/i.test(__k)) __aiR99[__k] = false;\n')
    g=g[:mend]+ins+g[mend:]
    print('   [OK] penjaga disisipkan setelah deklarasi "'+alias+'"')
else:
    print('   [SKIP] deklarasi ai/aiModules tidak ketemu — lihat A2')

useds=[n for n in ('IcCloud','IcCloudOk','IcWarn') if len(re.findall(r'\b'+n+r'\b', g))>0]
if useds and '// R99: ikon lencana' in g:
    print('   [SKIP] ikon sudah tersisip sebelumnya')
elif useds:
    ICONS={
     'IcCloud': "const IcCloud = ({ s = 13 }: { s?: number }) => (\n  <svg width={s} height={s} viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" strokeWidth=\"2.4\" strokeLinecap=\"round\" strokeLinejoin=\"round\" role=\"img\" aria-label=\"Di cloud\"><path d=\"M17.5 19H9a7 7 0 1 1 6.71-9h1.79a4.5 4.5 0 1 1 0 9Z\" /></svg>\n);\n",
     'IcCloudOk': "const IcCloudOk = ({ s = 13 }: { s?: number }) => (\n  <svg width={s} height={s} viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" strokeWidth=\"2.4\" strokeLinecap=\"round\" strokeLinejoin=\"round\" role=\"img\" aria-label=\"Di cloud, sinkron penuh\"><path d=\"M17.5 15.5H9A7 7 0 1 1 15.71 6h1.79a4.5 4.5 0 0 1 .5 8.97\" /><path d=\"m10.5 16 2.25 2.25L17 13.5\" /></svg>\n);\n",
     'IcWarn': "const IcWarn = ({ s = 13 }: { s?: number }) => (\n  <svg width={s} height={s} viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" strokeWidth=\"2.4\" strokeLinecap=\"round\" strokeLinejoin=\"round\" role=\"img\" aria-label=\"Gagal\"><path d=\"m21.73 18-8-14a2 2 0 0 0-3.46 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3Z\" /><path d=\"M12 9v4\" /><path d=\"M12 17h.01\" /></svg>\n);\n",
    }
    i=g.find('function Cell(')
    if i>=0:
        block='// R99: ikon lencana pengganti teks status — SVG inline, tanpa dependensi baru.\n'+''.join(ICONS[n] for n in useds)+'\n'
        g=g[:i]+block+g[i:]
        print('   [OK] ikon disisipkan: '+', '.join(useds))
    else:
        g=gB2
        print('   [WARN] anchor "function Cell(" tidak ketemu — penggantian ikon dibatalkan (kirim A6)')
else:
    print('   [SKIP] tidak ada label yang tertukar — ikon tidak disisipkan')

if g!=g0: save(GAL, g)
else: print('   [SKIP] GalleryScreen tidak berubah')

print('-- B5: cek pembaruan anti-cache (update.ts) --')
try:
    u=load(UPD)
except Exception:
    u=None; print('   [SKIP] src/lib/update.ts tidak ada')
if u is not None:
    if 'no-store' in u or 'cache:' in u:
        print('   [SKIP] sudah memakai opsi cache — tunggu analisis A4')
    else:
        u2,cnt=re.subn(r'fetch\(([^(),]+)\)', r"fetch(\1, { cache: 'no-store' })", u)
        if cnt:
            save(UPD, u2); print('   [OK] '+str(cnt)+' fetch diberi cache no-store')
        else:
            print('   [SKIP] pola fetch sederhana tidak ketemu — lihat A4')
print('-- patch python selesai --')
PYEOF

echo; echo "===== C. TYPECHECK + BUILD ====="
node -e "const p=require('./package.json'); console.log('scripts:', JSON.stringify(p.scripts||{}))"
TSC=./node_modules/.bin/tsc; [ -x "$TSC" ] || TSC="npx tsc"
TSCOUT=$($TSC --noEmit 2>&1); TSCRC=$?
if [ "$TSCRC" = "0" ]; then
  echo "  tsc: OK"
  if node -e "const p=require('./package.json');process.exit((p.scripts||{}).build?0:1)"; then
    if npm run build > /tmp/r99-build.log 2>&1; then echo "  build: OK"; tail -n 6 /tmp/r99-build.log; else echo "  build: GAGAL"; tail -n 25 /tmp/r99-build.log; fi
  else
    echo "  build: script 'build' tidak ada di package.json — dilewati"
  fi
else
  echo "  tsc: GAGAL (rc=$TSCRC) — 25 baris terakhir:"
  printf '%s\n' "$TSCOUT" | tail -n 25
  echo "  build dilewati. Perbaiki dulu (atau restore)."
fi
if node -e "const d=require('./package.json').devDependencies||{};process.exit(d.vitest?0:1)" 2>/dev/null; then
  if npx vitest run --reporter=dot > /tmp/r99-test.log 2>&1; then echo "  test: OK"; else echo "  test: GAGAL — ringkas:"; tail -n 20 /tmp/r99-test.log; fi
else
  echo "  test: vitest tidak terpasang — dilewati"
fi

echo; echo "--- verifikasi cepat hasil patch ---"
grep -rn "APP_VERSION = " src | head -3
grep -n "R99\|__r99ai" src/lib/settings.ts | head -8
grep -n "R99\|IcCloud\|IcCloudOk\|IcWarn" src/screens/GalleryScreen.tsx | head -14
grep -n "no-store" src/lib/update.ts | head -3

echo; echo "RESTORE darurat (tempel seluruh blok ini bila perlu):"
echo "  for f in $BK/*; do cp \"\$f\" \"src/\$(printf '%s' \"\$(basename \"\$f\")\" | sed -e 's/^src_//' -e 's/_/\\//g')\"; done"
echo
echo "Skrip ini TIDAK mengunggah apa pun. Deploy hanya setelah output direview:"
echo "  cd /opt/fcam-rebuilt && ./node_modules/.bin/wrangler deploy"
