#!/usr/bin/env bash
# =====================================================================
#  audit-fcam.sh v1.0 — AUDIT BACA-SAJA untuk repo aplikasi web kita
#
#  Tujuan:
#    1. Verifikasi fitur mana yang SUDAH kita punya (kategori B analisa
#       OCAMI) sebelum menyusun rencana serap R90+.
#    2. Petakan ketergantungan domain focas (untuk runbook cutover
#       ocami.alfurqon.or.id).
#    3. Ambil sumber asli cek "bundel" di script asap (untuk fix R89).
#
#  JAMINAN BACA-SAJA:
#    - Tidak menjalankan deploy, tidak menulis DB, tidak mengubah file.
#    - Satu-satunya akses "produksi" = SELECT sqlite_master ke D1
#      (membaca daftar tabel + CREATE TABLE) — best-effort, gagal pun
#      tidak masalah.
#    - Nilai rahasia (.dev.vars) TIDAK dicetak — hanya nama kuncinya.
#    - String panjang (token/account_id) otomatis disamarkan di laporan.
#
#  PEMAKAIAN   : bash audit-fcam.sh [folder-repo]
#                default: /opt/fcam-rebuilt
#  LAPORAN     : dicetak ke layar + disalin ke /tmp/fcam-audit-*.txt
#                (kirim isi laporan / file-nya kembali ke chat)
# =====================================================================

SRC="${1:-/opt/fcam-rebuilt}"
STAMP="$(date +%Y%m%d-%H%M%S)"
OUT="/tmp/fcam-audit-${STAMP}.txt"
SAMAR='s/[A-Za-z0-9_-]\{30,\}/<nilai-panjang-disamarkan>/g'

msg()   { printf '%s\n' "$*"; }
bagian(){ printf '\n===== %s =====\n' "$*"; }

cek() { # $1=label  $2=pola-regex
  local label="$1" pat="$2" hit
  hit=$(grep -rnE "$pat" src server public functions \
        --include='*.ts' --include='*.tsx' --include='*.js' 2>/dev/null \
        | grep -vE '\.d\.ts' | head -3 | cut -c1-140)
  if [ -n "$hit" ]; then
    printf '  [ADA   ] %s\n' "$label"
    printf '%s\n' "$hit" | sed 's/^/           /'
  else
    printf '  [TIDAK ] %s\n' "$label"
  fi
}

main() {
  [ -d "$SRC" ] || { msg "FOLDER TIDAK ADA: $SRC"; exit 1; }
  cd "$SRC" || exit 1

  msg "AUDIT BACA-SAJA — $(date '+%F %T %Z')"
  msg "Repo : $SRC"
  msg "(tidak ada yang diubah; rahasia disamarkan otomatis)"

  # ---------- [1] identitas & konfigurasi ----------
  bagian "[1] IDENTITAS & KONFIGURASI"
  if [ -f package.json ]; then
    node -e 'const p=require("./package.json");
      console.log("name      :",p.name,"| version:",p.version||"-");
      console.log("scripts   :",Object.keys(p.scripts||{}).join(", "));
      console.log("deps      :",Object.keys(p.dependencies||{}).join(", ")||"-");
      console.log("devDeps   :",Object.keys(p.devDependencies||{}).join(", ")||"-");' 2>/dev/null \
      || head -c 400 package.json
  else
    echo "(tidak ada package.json)"
  fi
  echo
  for f in wrangler.toml wrangler.jsonc wrangler.json; do
    if [ -f "$f" ]; then
      echo "--- $f (nilai panjang disamarkan) ---"
      sed "$SAMAR" "$f" | head -60
    fi
  done
  echo "--- git log (8 terakhir) ---"
  git log --oneline -8 2>/dev/null || echo "(bukan repo git)"

  # ---------- [2] struktur ----------
  bagian "[2] STRUKTUR REPO"
  echo "isi root:"
  ls -1 | head -30
  echo
  echo "jumlah file per folder:"
  for d in src server public migrations test ops scripts functions; do
    [ -d "$d" ] && printf '  %-12s %s file\n' "$d" "$(find "$d" -type f | wc -l | tr -d ' ')"
  done
  echo
  echo "script patch / blok di root:"
  ls -1 *.sh 2>/dev/null | head -20 || echo "(tidak ada)"

  # ---------- [3] rute api ----------
  bagian "[3] RUTE API (string path di kode)"
  grep -rhoE '"/api/[A-Za-z0-9:_/.-]*"' src server functions \
    --include='*.ts' --include='*.tsx' --include='*.js' 2>/dev/null \
    | tr -d '"' | sort -u | head -80
  echo "--- baris registrasi rute (sampel) ---"
  grep -rnE 'route\(|addRoute|router\.(get|post|put|patch|delete)|case "(GET|POST|PATCH|DELETE)"' \
    src --include='*.ts' 2>/dev/null | head -25 | cut -c1-150

  # ---------- [4] skema d1 ----------
  bagian "[4] SKEMA D1"
  echo "--- file migrasi ---"
  ls -1 migrations 2>/dev/null | head -20 || echo "(tidak ada folder migrations)"
  DB=""
  [ -f wrangler.toml ] && DB=$(sed -n 's/.*database_name *= *"\([^"]*\)".*/\1/p' wrangler.toml | sed -n 1p)
  [ -z "$DB" ] && DB=$(sed -n 's/.*"database_name" *: *"\([^"]*\)".*/\1/p' wrangler.jsonc wrangler.json 2>/dev/null | sed -n 1p)
  echo "database D1 (binding): ${DB:-?}"

  W=""
  [ -x node_modules/.bin/wrangler ] && W="node_modules/.bin/wrangler"
  [ -z "$W" ] && command -v wrangler >/dev/null 2>&1 && W="wrangler"

  if [ -n "$W" ] && [ -n "$DB" ]; then
    export CI=true WRANGLER_SEND_METRICS=false
    echo "--- skema PRODUKSI (SELECT sqlite_master — baca-saja, best-effort) ---"
    if timeout 90 "$W" d1 execute "$DB" --remote --json \
        --command "SELECT name, sql FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' AND name NOT LIKE '_cf_%' ORDER BY name" \
        > /tmp/fcam-d1-schema.json 2>/tmp/fcam-d1-err.txt; then
      node -e '
        const fs=require("fs");
        try {
          const d=JSON.parse(fs.readFileSync("/tmp/fcam-d1-schema.json","utf8"));
          const rows=((Array.isArray(d)?d[0]:d)||{}).results||[];
          console.log("jumlah tabel: "+rows.length);
          for (const r of rows) {
            console.log("\n-- "+r.name);
            console.log((r.sql||"").replace(/\s+/g," ").slice(0,400));
          }
        } catch(e) {
          console.log("(JSON tak terbaca — file mentah ada di /tmp/fcam-d1-schema.json)");
        }' | head -140
    else
      echo "(D1 remote tak terbaca: $(head -c 200 /tmp/fcam-d1-err.txt | tr '\n' ' '))"
      echo " TIDAK MASALAH — cukup kirim daftar migrasi di atas."
    fi
  else
    echo "(wrangler tak ketemu di repo/PATH — lewati baca skema produksi)"
  fi

  # ---------- [5] ketergantungan domain ----------
  bagian "[5] KETERGANTUNGAN DOMAIN (untuk cutover ocami)"
  N=$(grep -rn "focas\.alfurqon\.or\.id" . \
      --exclude-dir=node_modules --exclude-dir=.git --exclude-dir=dist --exclude-dir=.wrangler \
      2>/dev/null | wc -l | tr -d ' ')
  echo "kemunculan 'focas.alfurqon.or.id' (di luar node_modules/dist): $N baris"
  [ "$N" != "0" ] && grep -rn "focas\.alfurqon\.or\.id" . \
      --exclude-dir=node_modules --exclude-dir=.git --exclude-dir=dist --exclude-dir=.wrangler \
      2>/dev/null | cut -c1-160 | head -30
  echo "--- referensi workers.dev ---"
  grep -rn "sekolah-lens-v2\.lazismualfurqonlampung" . \
      --exclude-dir=node_modules --exclude-dir=.git --exclude-dir=dist 2>/dev/null \
      | cut -c1-160 | head -10
  echo "(kosong = tidak ada referensi tersimpan)"

  # ---------- [6] fitur kandidat serap ----------
  bagian "[6] CEK FITUR KANDIDAT SERAP (kategori B vs OCAMI)"
  cek "Rate-limit login (429 / coba_lagi / terlalu_banyak)" '429|coba_lagi|terlalu_banyak'
  cek "Tabel login_events"                                   'login_events'
  cek "Soft delete (deleted_ms / archived)"                  'deleted_ms|deleted_at|archived'
  cek "Antre offline IndexedDB"                              'indexedDB|openDB'
  cek "Audit log"                                            'audit_log|catatAudit'
  cek "Share / tautan publik"                                'bagikan|/api/share|share_publik|/s/:'
  cek "Range streaming (Accept-Ranges / Content-Range)"      'Accept-Ranges|Content-Range'
  cek "Ekspor XLSX / ZIP (kode atau dependensi)"             'xlsx|jszip|JSZip|archiver|exceljs'
  cek "WebAuthn / biometrik"                                 'webauthn|WebAuthn'
  cek "Delegasi perangkat"                                   'delegasi'
  cek "Kunci layar idle"                                     'idle_ms|kunci.?layar|screen.?lock'
  cek "Versi sinkron workspace (polling)"                    'naikkanVersi|versi:'

  # ---------- [7] cron ----------
  bagian "[7] CRON & TUGAS TERJADWAL"
  grep -n "cron" wrangler.toml wrangler.jsonc wrangler.json 2>/dev/null | head -5
  echo "--- handler scheduled ---"
  grep -rn "scheduled" src --include='*.ts' 2>/dev/null | head -8 | cut -c1-150

  # ---------- [8] sw, versi, branding ----------
  bagian "[8] SERVICE WORKER, VERSI, BRANDING"
  for f in $(find public dist -maxdepth 2 -name 'sw.js' 2>/dev/null | head -3); do
    echo "--- $f ---"
    grep -nE 'CACHE|VERSION|VERSI' "$f" | head -6
  done
  echo "--- versi main bundle (dist) ---"
  grep -ohE 'const vt="[^"]*"|"version":"2\.[0-9]+"|version:"2\.[0-9]+"' dist/assets/main-*.js 2>/dev/null | head -3
  [ -d dist ] || echo "(dist tidak ada — lewati)"
  echo "--- branding manifest dinamis ---"
  grep -rn "manifest" src --include='*.ts' 2>/dev/null | grep -iE 'branding|dyn|ikon' | head -5 | cut -c1-150

  # ---------- [9] sumber cek bundel asap (untuk R89) ----------
  bagian "[9] SCRIPT ASAP — BLOK CEK 'BUNDEL' (bahan fix R89)"
  B=$(ls -1 *blok*.sh 2>/dev/null | sort -V | tail -1)
  if [ -n "$B" ]; then
    echo "file terpilih: $B"
    echo "--- baris berisi 'realtime' ---"
    grep -n "realtime" "$B" | head -10
    echo "--- konteks blok 'bundel' ---"
    grep -n -B6 -A12 "bundel" "$B" | head -60
  else
    echo "(script *blok*.sh tidak ketemu di root repo)"
  fi

  # ---------- [10] lingkungan ----------
  bagian "[10] LINGKUNGAN & VARIABEL"
  echo "node     : $(node --version 2>/dev/null || echo '?')"
  if [ -n "$W" ]; then echo "wrangler : $("$W" --version 2>/dev/null | head -1)"; else echo "wrangler : (tak ketemu)"; fi
  if [ -f .dev.vars ]; then
    echo ".dev.vars ADA — hanya nama kunci (nilai TIDAK dicetak):"
    sed -E 's/=.*//' .dev.vars | sed 's/^/  /' | head -15
  else
    echo ".dev.vars : tidak ada"
  fi

  msg ""
  msg "SELESAI — laporan lengkap tersimpan di: $OUT"
}

main 2>&1 | tee "$OUT"
