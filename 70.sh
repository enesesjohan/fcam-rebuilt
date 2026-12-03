# ============================================================================
# BLOK-R70: OFFLINE RAPI — service worker v17 (app shell selalu segar)
# LAPORAN LAPANGAN yang mendasari: "saat PWA offline... aplikasi langsung
#   berantakan UI-nya".
# Diagnosis dari kode + LAB BUKTI (emulasi offline headless-browser):
#   v16 meng-precache '/' HANYA saat instalasi pertama; isi sw.js tak pernah
#   berubah antar deploy -> browser tak pernah memasang ulang SW -> '/' di
#   cache = build dari saat PWA PERTAMA dipasang. Terbukti di lab:
#   (a) offline membuka build PURBA (tampilan lama = "berantakan");
#   (b) bila aset build lama sudah dibuang browser (tekanan penyimpanan):
#       LAYAR KOSONG (3 permintaan aset gagal; root kosong);
#   (c) koneksi sempat mati sesaat = rollback diam-diam ke build lama;
#   (d) URL /admin offline dibalas aplikasi STAF (salah aplikasi);
#   (e) URL berquery ('/?slupd=...') ikut tersimpan -> cache menumpuk.
# Perbaikan (8 berkas; 7 modifikasi + 1 uji baru), tanpa mengubah fitur:
#   - SW v17: shell ('/' & '/admin') disegarkan otomatis (install + tiap
#     navigasi sukses, throttle 30 menit + ketukan halaman); html baru hanya
#     dipasang bila SEMUA asetnya siap; fallback per-path; aset build lama
#     dipangkas (GC); ikon/manifest/nama aplikasi kini bisa offline;
#   - banner offline global 1 baris: "Offline — foto & data aman di
#     perangkat..." (konsisten di semua layar, hilang sendiri saat tersambung);
#   - toast anti-banjir: pesan identik tak menumpuk, maksimal 4;
#   - pesan error jaringan jujur & menenangkan saat offline;
#   - sel galeri foto cloud tanpa pratinjau = kartu "Di cloud" yang rapi
#     (bukan kotak gelap kosong).
# SYARAT KERAS: pohon HARUS pasca-R69 (v2.67) — jalankan blok R69 dulu
#   bila belum; pra-R69 = patcher STOP jujur sendiri.
# PROSEDUR KERAS (pelajaran insiden halaman-404):
#   - curl -fSL: 404 = gagal keras, TIDAK menyimpan halaman error sebagai file
#   - GERBANG SHA256 SEBELUM ekstrak: sha tak cocok = STOP total
#   - Verifikasi isi tar SEBELUM ekstrak (patcher + 8 payload harus ada)
# Patcher: PASANG -> VITEST (336 uji, +8 baru) -> BUILD -> DEPLOY -> ASAP
#   (backup .r70 otomatis; idempoten; asing-modify = forensik + timpa;
#    GUARD 46 berkas beda = STOP).
# CATATAN PASCA-PASANG: SW v17 mengambil alih saat perangkat membuka
#   aplikasi ONLINE satu kali setelah deploy (sw.js baru terpasang + shell
#   segar ter-cache). Setelah itu offline selalu membuka build terbaru.
# ============================================================================
mkdir -p /opt/fcam-rebuilt/scripts/r70
(
set -u
W="/opt/fcam-rebuilt"
TD="/tmp/r70dl"; rm -rf "$TD"; mkdir -p "$TD"
SHA_EXPECT=585e85be3b4dd8642ac153d801ae01e815d5ec97496b855d8b4d1d4abffb29f0
URLS="https://h.uguu.se/FVGNlKqu.tgz https://h.uguu.se/BgHAnpbe.tgz"
fatal() {
  echo ""
  echo "FATAL: $1"
  echo "BLOK-R70 BERHENTI JUJUR - tidak ada yang berubah (sesi SSH tetap hidup)"
  exit 1
}

echo "== R70: offline rapi — SW v17 app shell segar (syarat: pasca-R69/v2.67) =="

# ---------- [1] UNDUH (curl -fSL + gerbang sha SEBELUM ekstrak) ----------
echo "== unduh payload ( +-1 menit; mirror hidup +-3 jam ) =="
GOT=""
for U in $URLS; do
  echo "  mencoba: $U"
  rm -f "$TD/r70-payload.tgz"
  if ! curl -fSL --max-time 420 -o "$TD/r70-payload.tgz" "$U" 2>"$TD/curl.err"; then
    echo "  -> unduh GAGAL (link mati/error) - coba mirror berikutnya"
    continue
  fi
  GOT=$(sha256sum "$TD/r70-payload.tgz" 2>/dev/null | cut -d' ' -f1)
  if [ "$GOT" = "$SHA_EXPECT" ]; then
    echo "  -> sha256 COCOK ($(stat -c%s "$TD/r70-payload.tgz") byte)"
    break
  fi
  echo "  -> sha BEDA (dapat ${GOT:-kosong}) - BUKAN payload ini, coba mirror berikutnya"
  GOT=""
done
[ -n "$GOT" ] || fatal "payload tak berhasil diunduh dari mirror manapun (sha tak pernah cocok). Jangan paksa manual - minta mirror baru di chat"

# ---------- [2] VERIFIKASI ISI TAR (sebelum ekstrak) ----------
echo "== verifikasi isi tar =="
tar tzf "$TD/r70-payload.tgz" > "$TD/list.txt" 2>"$TD/tar.err" || fatal "tar tak bisa dibaca (rusak) - kirim laporan ini"
for K in "r70_patch.mjs" "payload/public/sw.js" "payload/src/App.tsx" "payload/src/lib/toast.ts" "payload/src/lib/api.ts" "payload/src/screens/GalleryScreen.tsx" "payload/src/styles/app.css" "payload/src/lib/settings.ts" "payload/tests/toast.test.ts"; do
  grep -qxF "$K" "$TD/list.txt" || fatal "berkas kunci $K tak ada di dalam tar - kirim laporan ini"
done
echo "  isi tar OK (patcher + 8 payload lengkap)"

# ---------- [3] EKSTRAK + JALANKAN PATCHER ----------
echo "== pasang + uji + build + deploy ( +-3-5 menit ) =="
rm -rf "$W/scripts/r70"; mkdir -p "$W/scripts/r70"
tar xzf "$TD/r70-payload.tgz" -C "$W/scripts/r70" || fatal "ekstrak gagal - kirim laporan ini"
cd "$W" || fatal "cd $W gagal"
node scripts/r70/r70_patch.mjs
RC=$?

echo ""
echo "== selesai (exit $RC) - laporan: scripts/r70/r70-patch-report.txt =="
exit $RC
) 2>&1 | tee /opt/fcam-rebuilt/scripts/r70/r70-install-report.txt