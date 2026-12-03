#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

echo "==> [1/7] Cek Node.js"
command -v node >/dev/null || { echo "Node.js belum terpasang."; exit 1; }
NODE_MAJOR=$(node -p 'process.versions.node.split(".")[0]')
[ "$NODE_MAJOR" -ge 18 ] || { echo "Node.js minimal versi 18 (sekarang: $(node -v))."; exit 1; }

echo "==> [2/7] Menyiapkan rahasia (.dev.vars)"
if [ ! -f .dev.vars ]; then
  PIN=$(shuf -i 100000-999999 -n 1)
  PEPPER=$(openssl rand -hex 32)
  printf 'BOOTSTRAP_PIN=%s\nPIN_PEPPER=%s\n' "$PIN" "$PEPPER" > .dev.vars
  chmod 600 .dev.vars
  echo "    PIN aktivasi workspace ANDA: $PIN   (catat! juga tersimpan di .dev.vars)"
else
  echo "    .dev.vars sudah ada — TIDAK diubah (PIN_PEPPER tidak boleh berganti)."
fi

echo "==> [3/7] npm install (beberapa menit, sabar)"
npm install --no-audit --no-fund

echo "==> [4/7] Unit test"
npm test

echo "==> [5/7] Build aplikasi + migrasi database"
npm run build
npm run db:migrate

echo "==> [6/7] Layanan systemd (port 8099) + backup harian"
cat > /etc/systemd/system/sekolah-lens-v2.service <<'UNIT'
[Unit]
Description=Sekolah Lens v2 (PWA dokumentasi sekolah)
After=network.target
[Service]
Type=simple
WorkingDirectory=/opt/fcam-rebuilt
ExecStart=/bin/bash -lc 'exec npx wrangler dev --port 8099 --ip 0.0.0.0'
Restart=always
RestartSec=3
[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now sekolah-lens-v2.service

mkdir -p /root/fcam-v2-backup
cat > /usr/local/bin/fcam-v2-backup.sh <<'BK'
#!/bin/bash
# Backup harian database lokal: berhenti sebentar agar salinan SQLite konsisten.
systemctl stop sekolah-lens-v2 || true
tar -czf "/root/fcam-v2-backup/state-$(date +%F).tar.gz" -C /opt/fcam-rebuilt .wrangler/state .dev.vars 2>/dev/null || true
systemctl start sekolah-lens-v2 || true
ls -1t /root/fcam-v2-backup/state-*.tar.gz 2>/dev/null | tail -n +8 | xargs -r rm -f
BK
chmod +x /usr/local/bin/fcam-v2-backup.sh
( crontab -l 2>/dev/null | grep -v fcam-v2-backup ; echo "17 3 * * * /usr/local/bin/fcam-v2-backup.sh" ) | crontab -

echo "==> [7/7] Cek kesehatan"
sleep 5
for i in 1 2 3 4 5; do curl -sf http://localhost:8099/api/health >/dev/null && break || sleep 3; done
curl -sf http://localhost:8099/api/health && echo "  <- server sehat" || { echo "GAGAL: server tidak merespons."; journalctl -u sekolah-lens-v2 -n 40 --no-pager; exit 1; }

IP=$(hostname -I | awk '{print $1}')
echo ""
echo "================ SELESAI ================"
echo " Buka di browser PC : http://$IP:8099"
echo " PIN aktivasi       : $(grep BOOTSTRAP_PIN .dev.vars | cut -d= -f2)"
echo " Data tersimpan di  : /opt/fcam-rebuilt/.wrangler/state"
echo " Backup harian 03:17: /root/fcam-v2-backup (retensi 7 hari)"
echo ""
echo " PENTING (kamera HP butuh HTTPS):"
echo "  Uji cepat  : cloudflared tunnel --url http://localhost:8099"
echo "              -> buka alamat https://....trycloudflare.com di HP."
echo "  Permanen   : arahkan subdomain baru (mis. lens2.alfurqon.or.id)"
echo "              di Cloudflare ke port 8099, seperti domain lama."
echo " JANGAN pernah membagikan isi .dev.vars."
echo "========================================="
