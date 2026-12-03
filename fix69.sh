# ============================================================================
# BLOK-R69: GUBERNUR PERFORMA KAMERA — redam pratinjau patah-patah (PWA)
# LAPORAN LAPANGAN yang mendasari: "banyak yang mengeluhkan performa...
#   patah patah, ngelag gitu" saat dipakai tim di acara resmi outdoor.
# Audit kode menemukan EMPAT biang keladi — SEMUA ditambal, tanpa mengubah
# fitur/tampilan yang sudah ada:
#   (1) BADAI RE-RENDER WATERPASS — sensor kemiringan datang +-60Hz dan setTilt
#       me-render ulang SELURUH layar kamera 60x/dtk saat grid "level" aktif.
#       Kini digerbang: >=100ms DAN geser >=0,5 derajat (atau lewat titik
#       datar) — logika murni di lib/perf.ts, 28 uji baru;
#   (2) JAM REKAM ME-RENDER — setState tiap 250ms selama merekam video =
#       re-render penuh 4x/dtk tepat di momen paling berat. Kini RecClock
#       menulis textContent langsung dari ref: NOL re-render;
#   (3) ALOKASI GC ANALISIS FRAME — processFrame membuat canvas +
#       Float32Array BARU tiap 260ms saat histogram/peaking/verifikasi aktif.
#       Kini kanvas & buffer dipakai ulang (alokasi sekali per ukuran);
#   (4) 1080P TANPA AMPUN — HP lemah (RAM <=3GB / core CPU <=4) kini mulai
#       720p (foto tetap upaya resolusi penuh via ImageCapture), PLUS GUBERNUR
#       FPS RUNTIME: fps pratinjau diukur tiap detik -> level 1: analisis
#       bingkai dilambatkan (260->520ms) + toast; level 2: pratinjau
#       diturunkan 720p + toast. DIJEDA selama merekam (resolusi tak diubah
#       di tengah rekaman — rekaman aman) & tab tersembunyi; pemulihan tanpa
#       flip-flop. Perangkat tanpa getVideoPlaybackQuality -> gubernur
#       nonaktif (jujur, tanpa data palsu).
# SYARAT KERAS: pohon HARUS pasca-R68 (v2.66) — R69 membangun di atas rel
#   lanskap R68; pra-R68 = patcher STOP jujur sendiri.
# PROSEDUR KERAS (pelajaran insiden halaman-404):
#   - curl -fSL: 404 = gagal keras, TIDAK menyimpan halaman error sebagai file
#   - GERBANG SHA256 SEBELUM ekstrak: sha tak cocok = STOP total
#   - Verifikasi isi tar SEBELUM ekstrak (patcher + 6 payload harus ada)
# Patcher: PASANG -> VITEST (328 uji, +28 baru) -> BUILD -> DEPLOY -> ASAP
#   (backup .r69 otomatis; idempoten; asing-modify = forensik + timpa;
#    GUARD 46 berkas beda = STOP).
# ============================================================================
mkdir -p /opt/fcam-rebuilt/scripts/r69
(
set -u
W="/opt/fcam-rebuilt"
TD="/tmp/r69dl"; rm -rf "$TD"; mkdir -p "$TD"
SHA_EXPECT=479c17eff630600f039146affa2d02e550cd7547e549392745b43e752cb6b83e
URLS="https://h.uguu.se/MHoRBoaC.tgz https://h.uguu.se/ZHYBGXGK.tgz"
fatal() {
  echo ""
  echo "FATAL: $1"
  echo "BLOK-R69 BERHENTI JUJUR - tidak ada yang berubah (sesi SSH tetap hidup)"
  exit 1
}

echo "== R69: gubernur performa kamera (redam patah-patah; syarat: pasca-R68/v2.66) =="

# ---------- [1] UNDUH (curl -fSL + gerbang sha SEBELUM ekstrak) ----------
echo "== unduh payload ( +-1 menit; mirror hidup +-3 jam ) =="
GOT=""
for U in $URLS; do
  echo "  mencoba: $U"
  rm -f "$TD/r69-payload.tgz"
  if ! curl -fSL --max-time 420 -o "$TD/r69-payload.tgz" "$U" 2>"$TD/curl.err"; then
    echo "  -> unduh GAGAL (link mati/error) - coba mirror berikutnya"
    continue
  fi
  GOT=$(sha256sum "$TD/r69-payload.tgz" 2>/dev/null | cut -d' ' -f1)
  if [ "$GOT" = "$SHA_EXPECT" ]; then
    echo "  -> sha256 COCOK ($(stat -c%s "$TD/r69-payload.tgz") byte)"
    break
  fi
  echo "  -> sha BEDA (dapat ${GOT:-kosong}) - BUKAN payload ini, coba mirror berikutnya"
  GOT=""
done
[ -n "$GOT" ] || fatal "payload tak berhasil diunduh dari mirror manapun (sha tak pernah cocok). Jangan paksa manual - minta mirror baru di chat"

# ---------- [2] VERIFIKASI ISI TAR (sebelum ekstrak) ----------
echo "== verifikasi isi tar =="
tar tzf "$TD/r69-payload.tgz" > "$TD/list.txt" 2>"$TD/tar.err" || fatal "tar tak bisa dibaca (rusak) - kirim laporan ini"
for K in "r69_patch.mjs" "payload/src/screens/CameraScreen.tsx" "payload/src/camera/useCamera.ts" "payload/src/camera/promode.ts" "payload/src/lib/perf.ts" "payload/src/lib/settings.ts" "payload/tests/perf.test.ts"; do
  grep -qxF "$K" "$TD/list.txt" || fatal "berkas kunci $K tak ada di dalam tar - kirim laporan ini"
done
echo "  isi tar OK (patcher + 6 payload lengkap)"

# ---------- [3] EKSTRAK + JALANKAN PATCHER ----------
echo "== pasang + uji + build + deploy ( +-3-5 menit ) =="
rm -rf "$W/scripts/r69"; mkdir -p "$W/scripts/r69"
tar xzf "$TD/r69-payload.tgz" -C "$W/scripts/r69" || fatal "ekstrak gagal - kirim laporan ini"
cd "$W" || fatal "cd $W gagal"
node scripts/r69/r69_patch.mjs
RC=$?

echo ""
echo "== selesai (exit $RC) - laporan: scripts/r69/r69-patch-report.txt =="
exit $RC
) 2>&1 | tee /opt/fcam-rebuilt/scripts/r69/r69-install-report.txt
