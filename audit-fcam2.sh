#!/usr/bin/env bash
# audit-fcam2.sh v1.0 — AUDIT BACA-SAJA BAGIAN 2: worker/ + inventaris rebrand
# PEMAKAIAN: bash audit-fcam2.sh [folder-repo]   # default /opt/fcam-rebuilt
SRC="${1:-/opt/fcam-rebuilt}"
STAMP="$(date +%Y%m%d-%H%M%S)"; OUT="/tmp/fcam-audit2-${STAMP}.txt"
SAMAR='s/[A-Za-z0-9_-]\{30,\}/<disamarkan>/g'
msg(){ printf '%s\n' "$*"; }; bagian(){ printf '\n===== %s =====\n' "$*"; }
main(){
  [ -d "$SRC" ] || { msg "FOLDER TIDAK ADA: $SRC"; exit 1; }
  cd "$SRC" || exit 1
  msg "AUDIT-2 BACA-SAJA — $(date '+%F %T %Z') — Repo: $SRC"

  bagian "[1] STRUKTUR worker/"
  if [ -d worker ]; then find worker -type f | sort | head -40; echo "--- total: $(find worker -type f | wc -l | tr -d ' ') file ---"; else echo "(tidak ada folder worker/ — LAPORKAN ke saya)"; fi

  bagian "[2] RUTE API worker"
  grep -rhoE '"/(api|s)/[A-Za-z0-9:_/.?*{}-]*"' worker/src --include='*.ts' 2>/dev/null | tr -d '"' | sort -u | head -80
  echo "--- dispatch pathname ---"
  grep -rn 'pathname' worker/src --include='*.ts' 2>/dev/null | head -25 | cut -c1-160

  bagian "[3] SKEMA — isi worker/migrations/*.sql (sumber utama)"
  for f in worker/migrations/*.sql; do [ -f "$f" ] || continue; echo "--- $f ---"; sed "$SAMAR" "$f" | head -220; done
  [ -d worker/migrations ] || find . -maxdepth 3 -name '*.sql' -not -path './node_modules/*' 2>/dev/null | head -10

  bagian "[4] D1 produksi (best-effort, TANPA CI=true)"
  W=""; [ -x node_modules/.bin/wrangler ] && W="node_modules/.bin/wrangler"
  [ -z "$W" ] && command -v wrangler >/dev/null 2>&1 && W="wrangler"
  DB=$(sed -n 's/.*"database_name" *: *"\([^"]*\)".*/\1/p' wrangler.jsonc wrangler.json wrangler.toml 2>/dev/null | sed -n 1p)
  echo "wrangler: ${W:-?} · D1: ${DB:-?}"
  if [ -n "$W" ] && [ -n "$DB" ]; then
    if [ -z "${CLOUDFLARE_API_TOKEN:-}" ] && [ -f /root/.ocami/cf-token ]; then
      CLOUDFLARE_API_TOKEN="$(tr -d '[:space:]' < /root/.ocami/cf-token)"; export CLOUDFLARE_API_TOKEN
      echo "(memakai token /root/.ocami/cf-token — bila beda akun akan gagal wajar)"
    fi
    export WRANGLER_SEND_METRICS=false
    if timeout 90 "$W" d1 execute "$DB" --remote --json \
        --command "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' AND name NOT LIKE '_cf_%' ORDER BY name" \
        > /tmp/fcam2-d1.json 2>/tmp/fcam2-d1.err; then
      echo "--- tabel di D1 produksi ---"; sed "$SAMAR" /tmp/fcam2-d1.json | head -80
    else
      echo "(D1 remote gagal — tidak masalah, seksi [3] sudah memuat skema dari file migrasi)"
    fi
  fi

  bagian "[5] MEDIA_SERVER / MEDIA_TOKEN (nama saja — nilai tak dicetak)"
  grep -rn 'MEDIA_SERVER\|MEDIA_TOKEN\|MEDIA_BASE' worker/src src 2>/dev/null | head -20 | cut -c1-160

  bagian "[6] SHARE nyata: /api/share · pubshare · /s/*"
  grep -rn 'pubshare\|/api/share\|"/s/' worker/src src/lib/albums.ts src/lib/photos.ts 2>/dev/null | head -40 | cut -c1-160

  bagian "[7] RANGE · login_events · audit · soft-delete · 429 server"
  echo "--- Range/206/416 ---";  grep -rn 'Accept-Ranges\|Content-Range\|416' worker/src --include='*.ts' 2>/dev/null | head -10 | cut -c1-160
  echo "--- login_events ---";    grep -rn 'login_events' worker 2>/dev/null | head -5 | cut -c1-160
  echo "--- audit ---";           grep -rn -i 'audit' worker/src worker/migrations 2>/dev/null | head -8 | cut -c1-160
  echo "--- soft delete ---";     grep -rn 'deleted_ms\|deleted_at\|archived' worker/src worker/migrations 2>/dev/null | head -10 | cut -c1-160
  echo "--- 429/rate server ---"; grep -rn '429\|terlalu_banyak\|retryAfter' worker/src --include='*.ts' 2>/dev/null | head -12 | cut -c1-160

  bagian "[8] INVENTARIS REBRAND — kemunculan nama lama (untuk patch R90)"
  echo "--- hitungan per file ---"
  grep -ricE 'sekolah[ _-]?lens' src worker public tests index.html admin.html capacitor.config.ts package.json wrangler.jsonc 2>/dev/null | grep -v ':0$' | head -40
  echo "--- baris (maks 60) ---"
  grep -rinE 'sekolah[ _-]?lens' src worker public index.html admin.html capacitor.config.ts package.json 2>/dev/null | head -60 | cut -c1-170
  echo "--- 'focas' di file runtime (untuk redirect 308) ---"
  grep -rn -i 'focas' src worker public index.html admin.html capacitor.config.ts 2>/dev/null | head -15 | cut -c1-170

  bagian "[9] Excel import + cara galeri refresh"
  grep -rn -i 'xlsx\|excel\|sheetjs\|csv' src worker --include='*.ts' --include='*.tsx' 2>/dev/null | grep -v node_modules | head -12 | cut -c1-160
  echo "--- polling/live ---"
  grep -rn 'setInterval\|/api/live\|live/signal\|poll' src --include='*.ts' --include='*.tsx' 2>/dev/null | head -15 | cut -c1-160

  bagian "[10] RINGKASAN"
  echo "nama lama di runtime : $(grep -rinE 'sekolah[ _-]?lens' src worker public index.html admin.html capacitor.config.ts 2>/dev/null | wc -l | tr -d ' ') baris"
  echo "focas di runtime     : $(grep -rn -i focas src worker public index.html admin.html capacitor.config.ts 2>/dev/null | wc -l | tr -d ' ') baris"
  msg ""; msg "SELESAI — laporan: $OUT"
}
main 2>&1 | tee "$OUT"