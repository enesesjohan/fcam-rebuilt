#!/usr/bin/env bash
# up-gh.sh — kemas isi /opt/fcam-rebuilt dan push ke GitHub (tanpa history lama).
# Semua kerja di dalam /opt/fcam-rebuilt saja. Berhenti otomatis kalau ada langkah gagal.
set -euo pipefail

REPO="/opt/fcam-rebuilt"
PACK="$REPO/.gh-pak"

echo "== 1. bersihkan paket lama (kalau ada) =="
rm -rf "$PACK"
mkdir -p "$PACK"

echo "== 2. salin isi repo TANPA history, node_modules, .env, model onnx, kunci pem =="
tar -C "$REPO" -cf - --exclude='./.git' --exclude='*/.git' --exclude='./.gh-pak' --exclude='./node_modules' --exclude='*/node_modules' --exclude='./.env' --exclude='*/.env' --exclude='./.env.*' --exclude='*/.env.*' --exclude='*.onnx' --exclude='*.pem' --exclude='./public/editor' . | tar -C "$PACK" -xf -

echo "== 3. buang file > 20 MB yang lolos, lalu verifikasi =="
find "$PACK" -type f -size +20M -delete
left="$(find "$PACK" -type f -size +50M | wc -l)"
[ "$left" -eq 0 ] || { echo "[GAGAL] masih ada file besar:"; find "$PACK" -type f -size +50M; exit 1; }
echo "    isi paket: $(find "$PACK" -type f | wc -l) file, $(du -sh "$PACK" | cut -f1)"

echo "== 4. scan rahasia — PERIKSA DAFTAR INI DULU DENGAN MATA =="
grep -rniE '(api[_-]?key|secret|token|password|authorization)' --include='*.ts' --include='*.tsx' --include='*.js' --include='*.json' --include='*.toml' --include='*.sql' --include='*.html' "$PACK" | head -30 || true
echo ""
read -rp "Tidak ada rahasia yang berbahaya? Lanjut push? (y/n) " ans
[ "$ans" = "y" ] || { echo "dibatalkan"; exit 0; }

echo "== 5. repo git baru di dalam paket + push =="
git -C "$PACK" init -q -b main
git -C "$PACK" add -A
git -C "$PACK" -c user.name="enesesjohan" -c user.email="enesesjohan@users.noreply.github.com" commit -q -m "source fcam-rebuilt (tanpa history, tanpa aset besar)"
git -C "$PACK" remote add origin git@github.com:enesesjohan/fcam-rebuilt.git
git -C "$PACK" push -f origin main

echo "== 6. jadikan publik agar asisten bisa membaca =="
gh repo edit enesesjohan/fcam-rebuilt --visibility public --accept-visibility-change-consequences

echo ""
echo "[SELESAI] https://github.com/enesesjohan/fcam-rebuilt"
echo "Paket sementara: $PACK (hapus setelah asisten konfirmasi: rm -rf $PACK)"
