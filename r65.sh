# ============================================================================
# BLOK-R65: kunci orientasi galeri (HP/tablet mendatar) — klien murni.
#   BARU  : src/lib/orient.ts, tests/orient.test.ts (8 uji)
#   MODIF : GalleryScreen (kartu "putar ke tegak" overlay z-85, state utuh),
#           BottomNav + Sidebar (lencana gembok Galeri), app.css, settings.ts
#           (versi 2.62 -> 2.63). Tanpa migrasi, tanpa ubah worker.
#   Perilaku: HANYA galeri terkunci saat perangkat sentuh mendatar; kamera/
#           daftar/lainnya/pengaturan tetap normal; PC/laptop tak terpengaruh.
# PROSEDUR KERAS (pelajaran insiden halaman-404):
#   - curl -fSL: 404 = gagal keras, TIDAK menyimpan halaman error sebagai file
#   - GERBANG SHA256 SEBELUM ekstrak: sha tak cocok = STOP, tak ada yang
#     terekstrak, tak ada yang dijalankan
#   - Verifikasi isi tar SEBELUM ekstrak (patcher + payload harus ada di dalam)
# Patcher: PASANG -> VITEST -> BUILD -> DEPLOY -> ASAP (backup .r65 otomatis;
#   idempoten; asing-create = STOP jujur; asing-modify = forensik + timpa).
# ============================================================================
mkdir -p /opt/fcam-rebuilt/scripts/r65
(
set -u
W="/opt/fcam-rebuilt"
TD="/tmp/r65dl"; rm -rf "$TD"; mkdir -p "$TD"
SHA_EXPECT=73b75a293f48cb18c0cc047a85e72623f17734d9caefde8e833ef20635865a78
URLS="https://h.uguu.se/sFWHmykF.tgz https://h.uguu.se/CnLwqhlh.tgz"
fatal() {
  echo ""
  echo "FATAL: $1"
  echo "BLOK-R65 BERHENTI JUJUR - tidak ada yang berubah (sesi SSH tetap hidup)"
  exit 1
}

echo "== R65: kunci orientasi galeri (basis v2.62, pasca-R64) =="

# ---------- [1] UNDUH (curl -fSL + gerbang sha SEBELUM ekstrak) ----------
echo "== unduh payload ( +-1 menit; mirror hidup +-3 jam ) =="
GOT=""
for U in $URLS; do
  echo "  mencoba: $U"
  rm -f "$TD/r65-payload.tgz"
  if ! curl -fSL --max-time 420 -o "$TD/r65-payload.tgz" "$U" 2>"$TD/curl.err"; then
    echo "  -> unduh GAGAL (link mati/error) - coba mirror berikutnya"
    continue
  fi
  GOT=$(sha256sum "$TD/r65-payload.tgz" 2>/dev/null | cut -d' ' -f1)
  if [ "$GOT" = "$SHA_EXPECT" ]; then
    echo "  -> sha256 COCOK ($(stat -c%s "$TD/r65-payload.tgz") byte)"
    break
  fi
  echo "  -> sha BEDA (dapat ${GOT:-kosong}) - BUKAN payload ini, coba mirror berikutnya"
  GOT=""
done
[ -n "$GOT" ] || fatal "payload tak berhasil diunduh dari mirror manapun (sha tak pernah cocok). Jangan paksa manual - minta mirror baru di chat"

# ---------- [2] VERIFIKASI ISI TAR (sebelum ekstrak) ----------
echo "== verifikasi isi tar =="
tar tzf "$TD/r65-payload.tgz" > "$TD/list.txt" 2>"$TD/tar.err" || fatal "tar tak bisa dibaca (rusak) - kirim laporan ini"
for K in "r65/r65_patch.mjs" "r65/payload/src/lib/orient.ts" "r65/payload/src/screens/GalleryScreen.tsx" "r65/payload/src/lib/settings.ts"; do
  grep -qxF "$K" "$TD/list.txt" || fatal "berkas kunci $K tak ada di dalam tar - kirim laporan ini"
done
echo "  isi tar OK (patcher + payload lengkap)"

# ---------- [3] EKSTRAK + JALANKAN PATCHER ----------
echo "== pasang + uji + build + deploy ( +-3-5 menit ) =="
rm -rf "$W/scripts/r65"; mkdir -p "$W/scripts/r65"
tar xzf "$TD/r65-payload.tgz" -C "$W/scripts/r65" --strip-components=1 || fatal "ekstrak gagal - kirim laporan ini"
cd "$W" || fatal "cd $W gagal"
node scripts/r65/r65_patch.mjs
RC=$?

echo ""
echo "== selesai (exit $RC) - laporan: scripts/r65/r65-patch-report.txt =="
exit $RC
) 2>&1 | tee /opt/fcam-rebuilt/scripts/r65/r65-install-report.txt
