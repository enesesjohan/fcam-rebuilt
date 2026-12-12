# ============================================================================
# BLOK-R68: ALAT LANSKAP KE POJOK KIRI-ATAS + MENU PRO IKON-SAJA
#   Lanjutan keputusan Anda atas tampilan lanskap R67 ("masih kurang enak
#   dilihat"): (1) tombol info, gridline, dan torch DIGESER ke POJOK KIRI ATAS
#   sebagai rel vertikal — biar enak dilihat; (2) di ujung rel ada IKON MODE
#   PRO — bila diklik, menu mode pro muncul tapi HANYA IKON-TANPA-TEKS 3×3
#   (tutup, timer, rasio, histogram, peaking, verifikasi, GPS, watermark,
#   tema) supaya tidak mengganggu UI landscape yang kecil. Nilai tampil
#   sebagai lencana kecil (mis. 3, 4:3), bukan kata;
#   (3) rana bulat besar tetap KANAN-BAWAH, pil Foto/Video tetap ATAS-TENGAH;
#   (4) posisi tegak & PC/laptop TIDAK berubah sama sekali (panel PRO
#       ber-teks penuh tetap di posisi tegak).
#   Patcher MENERIMA pohon apa adanya: v2.62 (pra-R65), v2.63 (pasca-R65),
#   v2.64 (pasca-R66), maupun v2.65 (pasca-R67) — state dilaporkan jujur.
# PROSEDUR KERAS (pelajaran insiden halaman-404):
#   - curl -fSL: 404 = gagal keras, TIDAK menyimpan halaman error sebagai file
#   - GERBANG SHA256 SEBELUM ekstrak: sha tak cocok = STOP total
#   - Verifikasi isi tar SEBELUM ekstrak (patcher + 9 payload harus ada)
# Patcher: PASANG -> VITEST (300 uji) -> BUILD -> DEPLOY -> ASAP (backup .r68
#   otomatis; idempoten; asing-modify = forensik + timpa; GUARD beda = STOP).
# ============================================================================
mkdir -p /opt/fcam-rebuilt/scripts/r68
(
set -u
W="/opt/fcam-rebuilt"
TD="/tmp/r68dl"; rm -rf "$TD"; mkdir -p "$TD"
SHA_EXPECT=7e7e41a912ee5268f8ee20d2514e00302889393818409f456941461a10c92197
URLS="https://d.uguu.se/owEfabbE.tgz https://d.uguu.se/KGEPGHZK.tgz"
fatal() {
  echo ""
  echo "FATAL: $1"
  echo "BLOK-R68 BERHENTI JUJUR - tidak ada yang berubah (sesi SSH tetap hidup)"
  exit 1
}

echo "== R68: alat lanskap ke pojok kiri-atas + menu PRO ikon-saja (terima v2.62/v2.63/v2.64/v2.65) =="

# ---------- [1] UNDUH (curl -fSL + gerbang sha SEBELUM ekstrak) ----------
echo "== unduh payload ( +-1 menit; mirror hidup +-3 jam ) =="
GOT=""
for U in $URLS; do
  echo "  mencoba: $U"
  rm -f "$TD/r68-payload.tgz"
  if ! curl -fSL --max-time 420 -o "$TD/r68-payload.tgz" "$U" 2>"$TD/curl.err"; then
    echo "  -> unduh GAGAL (link mati/error) - coba mirror berikutnya"
    continue
  fi
  GOT=$(sha256sum "$TD/r68-payload.tgz" 2>/dev/null | cut -d' ' -f1)
  if [ "$GOT" = "$SHA_EXPECT" ]; then
    echo "  -> sha256 COCOK ($(stat -c%s "$TD/r68-payload.tgz") byte)"
    break
  fi
  echo "  -> sha BEDA (dapat ${GOT:-kosong}) - BUKAN payload ini, coba mirror berikutnya"
  GOT=""
done
[ -n "$GOT" ] || fatal "payload tak berhasil diunduh dari mirror manapun (sha tak pernah cocok). Jangan paksa manual - minta mirror baru di chat"

# ---------- [2] VERIFIKASI ISI TAR (sebelum ekstrak) ----------
echo "== verifikasi isi tar =="
tar tzf "$TD/r68-payload.tgz" > "$TD/list.txt" 2>"$TD/tar.err" || fatal "tar tak bisa dibaca (rusak) - kirim laporan ini"
for K in "r68_patch.mjs" "payload/src/screens/CameraScreen.tsx" "payload/src/styles/app.css" "payload/src/lib/settings.ts" "payload/src/lib/orient.ts" "payload/tests/orient.test.ts" "payload/src/App.tsx" "payload/src/screens/GalleryScreen.tsx" "payload/src/components/BottomNav.tsx" "payload/src/components/Sidebar.tsx"; do
  grep -qxF "$K" "$TD/list.txt" || fatal "berkas kunci $K tak ada di dalam tar - kirim laporan ini"
done
echo "  isi tar OK (patcher + 9 payload lengkap)"

# ---------- [3] EKSTRAK + JALANKAN PATCHER ----------
echo "== pasang + uji + build + deploy ( +-3-5 menit ) =="
rm -rf "$W/scripts/r68"; mkdir -p "$W/scripts/r68"
tar xzf "$TD/r68-payload.tgz" -C "$W/scripts/r68" || fatal "ekstrak gagal - kirim laporan ini"
cd "$W" || fatal "cd $W gagal"
node scripts/r68/r68_patch.mjs
RC=$?

echo ""
echo "== selesai (exit $RC) - laporan: scripts/r68/r68-patch-report.txt =="
exit $RC
) 2>&1 | tee /opt/fcam-rebuilt/scripts/r68/r68-install-report.txt
