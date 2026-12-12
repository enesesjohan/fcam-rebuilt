# ============================================================================
# BLOK-R71: DUAL PANE LUAS (OPSI B) — ambang 800px + galeri lanskap dibebaskan
# PERMINTAAN: "cara ngaktifkan dual pane di mobile dan di PC" — dijawab
#   (dual pane R60 sudah ada & otomatis di PC >=960px); pengguna memilih
#   OPSI B: HP besar dipaksa dual pane saat mendatar.
# PERUBAHAN (7 berkas, klien murni, TANPA ubah worker/migrasi):
#   - ambang dual pane galeri 960 -> 800px (dualpane.ts + blok @media app.css,
#     satu sumber) => HP besar saat mendatar (812-844px) & tablet besar tegak
#     (810-834px) kini dapat panel Detail menempel di Galeri;
#   - kunci lanskap R67 (kartu "putar tegak") dilepas HANYA utk Galeri bila
#     lebar layar >=800px (fungsi murni BARU landBlockActive di orient.ts,
#     dipakai App.tsx via useDualPane — real-time, tanpa reload);
#   - HP kecil lanskap (<800px) tetap kartu R67; layar Daftar/Pengaturan/
#     Ulas/Ruang Kendali & PC tak tersentuh sama sekali;
#   - breakpoint sidebar/bnav PC (960px) TIDAK ikut pindah — hanya zona
#     dual pane; panel tetap bisa digulir di layar pendek.
# BUKTI LAB (Chromium headless, dist R71 + mock API): 14/14 lolos —
#   panel kanan 340px menempel di 844x390 (tinggi penuh), .landlock tetap
#   tampil di 740x360, .modal.dp aktif di 810x1080 & PC 1280x800.
# SYARAT KERAS: pohon HARUS pasca-R70 (v2.68) — jalankan blok R70 dulu
#   bila belum; pra-R70 = patcher STOP jujur sendiri.
# PROSEDUR KERAS (pelajaran insiden halaman-404):
#   - curl -fSL: 404 = gagal keras, TIDAK menyimpan halaman error sebagai file
#   - GERBANG SHA256 SEBELUM ekstrak: sha tak cocok = STOP total
#   - Verifikasi isi tar SEBELUM ekstrak (patcher + 7 payload harus ada)
# Patcher: PASANG -> VITEST (343 uji, +7 baru) -> BUILD -> DEPLOY -> ASAP
#   (backup .r71 otomatis; idempoten; asing-modify = forensik + timpa;
#    GUARD 48 berkas beda = STOP).
# CATATAN PASCA-PASANG: buka aplikasi ONLINE satu kali per perangkat supaya
#   SW v17 (R70) menyegarkan shell ke build R71 — setelah itu dual pane
#   baru aktif di perangkat itu.
# ============================================================================
mkdir -p /opt/fcam-rebuilt/scripts/r71
(
set -u
W="/opt/fcam-rebuilt"
TD="/tmp/r71dl"; rm -rf "$TD"; mkdir -p "$TD"
SHA_EXPECT=fc90f28f47fbb50f9fe30fbccc63f9c23236b3cefd4ccd1a2a1b3de69b570a03
URLS="https://h.uguu.se/gQSOeOJM.tgz https://n.uguu.se/csGfcuPr.tgz"
fatal() {
  echo ""
  echo "FATAL: $1"
  echo "BLOK-R71 BERHENTI JUJUR - tidak ada yang berubah (sesi SSH tetap hidup)"
  exit 1
}

echo "== R71: dual pane luas (OPSI B) — ambang 800px + galeri lanskap dibebaskan (syarat: pasca-R70/v2.68) =="

# ---------- [1] UNDUH (curl -fSL + gerbang sha SEBELUM ekstrak) ----------
echo "== unduh payload ( +-1 menit; mirror hidup +-3 jam ) =="
GOT=""
for U in $URLS; do
  echo "  mencoba: $U"
  rm -f "$TD/r71-payload.tgz"
  if ! curl -fSL --max-time 420 -o "$TD/r71-payload.tgz" "$U" 2>"$TD/curl.err"; then
    echo "  -> unduh GAGAL (link mati/error) - coba mirror berikutnya"
    continue
  fi
  GOT=$(sha256sum "$TD/r71-payload.tgz" 2>/dev/null | cut -d' ' -f1)
  if [ "$GOT" = "$SHA_EXPECT" ]; then
    echo "  -> sha256 COCOK ($(stat -c%s "$TD/r71-payload.tgz") byte)"
    break
  fi
  echo "  -> sha BEDA (dapat ${GOT:-kosong}) - BUKAN payload ini, coba mirror berikutnya"
  GOT=""
done
[ -n "$GOT" ] || fatal "payload tak berhasil diunduh dari mirror manapun (sha tak pernah cocok). Jangan paksa manual - minta mirror baru di chat"

# ---------- [2] VERIFIKASI ISI TAR (sebelum ekstrak) ----------
echo "== verifikasi isi tar =="
tar tzf "$TD/r71-payload.tgz" > "$TD/list.txt" 2>"$TD/tar.err" || fatal "tar tak bisa dibaca (rusak) - kirim laporan ini"
for K in "r71_patch.mjs" "payload/src/lib/dualpane.ts" "payload/src/lib/orient.ts" "payload/src/App.tsx" "payload/src/styles/app.css" "payload/src/lib/settings.ts" "payload/tests/dualpane.test.ts" "payload/tests/orient.test.ts"; do
  grep -qxF "$K" "$TD/list.txt" || fatal "berkas kunci $K tak ada di dalam tar - kirim laporan ini"
done
echo "  isi tar OK (patcher + 7 payload lengkap)"

# ---------- [3] EKSTRAK + JALANKAN PATCHER ----------
echo "== pasang + uji + build + deploy ( +-3-5 menit ) =="
rm -rf "$W/scripts/r71"; mkdir -p "$W/scripts/r71"
tar xzf "$TD/r71-payload.tgz" -C "$W/scripts/r71" || fatal "ekstrak gagal - kirim laporan ini"
cd "$W" || fatal "cd $W gagal"
node scripts/r71/r71_patch.mjs
RC=$?

echo ""
echo "== selesai (exit $RC) - laporan: scripts/r71/r71-patch-report.txt =="
exit $RC
) 2>&1 | tee /opt/fcam-rebuilt/scripts/r71/r71-install-report.txt
