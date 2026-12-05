# ============================================================================
# BLOK-R66: lanskap kamera rapi (HP/tablet mendatar <960px) — klien murni.
#   Menambal: (1) BUG R37 — rail kanan lampu/grid/ganti-kamera melebar penuh
#   ke tengah bidangan & menelan ketukan (kini jangkar bawah-kanan dekat
#   rana); (2) kolom kiri PRO/histogram/tombol yang bertumpuk di layar
#   pendek (kini satu kolom rapi); (3) meter puncak, banner, tombol Frame,
#   posisi rana dirapikan. Potret & layar >=960px TAK disentuh.
#   MODIF: src/styles/app.css + src/lib/settings.ts (2.63 -> 2.64).
#   Tanpa migrasi, tanpa ubah worker (GUARD 48 berkas).
# PROSEDUR KERAS (pelajaran insiden halaman-404):
#   - curl -fSL: 404 = gagal keras, TIDAK menyimpan halaman error sebagai file
#   - GERBANG SHA256 SEBELUM ekstrak: sha tak cocok = STOP total
#   - Verifikasi isi tar SEBELUM ekstrak (patcher + 2 payload harus ada)
# Patcher: PASANG -> VITEST -> BUILD -> DEPLOY -> ASAP (backup .r66 otomatis;
#   idempoten; asing-modify = forensik + timpa; GUARD beda = STOP jujur).
# ============================================================================
mkdir -p /opt/fcam-rebuilt/scripts/r66
(
set -u
W="/opt/fcam-rebuilt"
TD="/tmp/r66dl"; rm -rf "$TD"; mkdir -p "$TD"
SHA_EXPECT=d36dbdfa540549fd54ea89b1309ba47c2c0657ca14dedc0aaa9b19c9cb69a966
URLS="https://n.uguu.se/rvJHiCKS.tgz https://h.uguu.se/rluMGZMi.tgz"
fatal() {
  echo ""
  echo "FATAL: $1"
  echo "BLOK-R66 BERHENTI JUJUR - tidak ada yang berubah (sesi SSH tetap hidup)"
  exit 1
}

echo "== R66: lanskap kamera rapi (basis v2.63 pasca-R65) =="

# ---------- [1] UNDUH (curl -fSL + gerbang sha SEBELUM ekstrak) ----------
echo "== unduh payload ( +-1 menit; mirror hidup +-3 jam ) =="
GOT=""
for U in $URLS; do
  echo "  mencoba: $U"
  rm -f "$TD/r66-payload.tgz"
  if ! curl -fSL --max-time 420 -o "$TD/r66-payload.tgz" "$U" 2>"$TD/curl.err"; then
    echo "  -> unduh GAGAL (link mati/error) - coba mirror berikutnya"
    continue
  fi
  GOT=$(sha256sum "$TD/r66-payload.tgz" 2>/dev/null | cut -d' ' -f1)
  if [ "$GOT" = "$SHA_EXPECT" ]; then
    echo "  -> sha256 COCOK ($(stat -c%s "$TD/r66-payload.tgz") byte)"
    break
  fi
  echo "  -> sha BEDA (dapat ${GOT:-kosong}) - BUKAN payload ini, coba mirror berikutnya"
  GOT=""
done
[ -n "$GOT" ] || fatal "payload tak berhasil diunduh dari mirror manapun (sha tak pernah cocok). Jangan paksa manual - minta mirror baru di chat"

# ---------- [2] VERIFIKASI ISI TAR (sebelum ekstrak) ----------
echo "== verifikasi isi tar =="
tar tzf "$TD/r66-payload.tgz" > "$TD/list.txt" 2>"$TD/tar.err" || fatal "tar tak bisa dibaca (rusak) - kirim laporan ini"
for K in "r66_patch.mjs" "payload/src/styles/app.css" "payload/src/lib/settings.ts"; do
  grep -qxF "$K" "$TD/list.txt" || fatal "berkas kunci $K tak ada di dalam tar - kirim laporan ini"
done
echo "  isi tar OK (patcher + 2 payload lengkap)"

# ---------- [3] EKSTRAK + JALANKAN PATCHER ----------
echo "== pasang + uji + build + deploy ( +-3-5 menit ) =="
rm -rf "$W/scripts/r66"; mkdir -p "$W/scripts/r66"
tar xzf "$TD/r66-payload.tgz" -C "$W/scripts/r66" || fatal "ekstrak gagal - kirim laporan ini"
cd "$W" || fatal "cd $W gagal"
node scripts/r66/r66_patch.mjs
RC=$?

echo ""
echo "== selesai (exit $RC) - laporan: scripts/r66/r66-patch-report.txt =="
exit $RC
) 2>&1 | tee /opt/fcam-rebuilt/scripts/r66/r66-install-report.txt