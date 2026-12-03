# 01 — Fondasi, Build & Operasional

> Analisa menyeluruh FOKAS / sekolah-lens-v2 — Tahap 01. Ditulis otomatis, 2026-11-13.
> Sumber: index.html, admin.html, main.tsx, tsconfig.json, vite.config.ts, package.json,
> wrangler.jsonc, install.sh, env.ts, tests/.

## 1. Dua aplikasi dalam satu repo

| Aplikasi | Entry | Siapa pakai |
|---|---|---|
| Staf (PWA/APK) | `index.html` → `src/main.tsx` → `src/App.tsx` | Pengajar/staf di HP & laptop |
| Admin | `admin.html` → `src/admin/main.tsx` → `AdminApp.tsx` | Admin lembaga (PIN 6 digit) |

Keduanya di-build jadi satu `dist/` dan dilayani satu Worker (aset statis via binding `ASSETS`,
dengan `run_worker_first` untuk `/api/*` dan `/s/*`).

## 2. Rantai startup klien (urutan persis)

1. `index.html` — skrip inline membaca `localStorage['sl.settings']` → set tema (dark/light/auto)
   SEBELUM render agar tanpa kedip. Viewport `maximum-scale=1, user-scalable=no` (rasa native, R61).
2. `main.tsx` — `installNativeFeel()` (blok gesture zoom halaman), `installKbd()`
   (keyboard dalam-aplikasi R62), terapkan skala UI `--ui-k`, render `<App/>`,
   daftarkan service worker HANYA di build produksi dan HANYA bukan APK (R74).
3. `App.tsx` — boot 3 fase (`loading → auth → ready`), sinkron status via `useSyncExternalStore`
   (sync, lock, gate, online), cek pembaruan otomatis (R46), peringatan kuota harian (R51).

## 3. Konfigurasi build

- `vite.config.ts`: target ES2022, dua input (main+admin), **R78: code splitting layar + vendor
  chunk** (react/react-dom/lucide-react/idb terpisah untuk cache jangka panjang). Sourcemap mati.
- `tsconfig.json`: strict penuh; `build` menjalankan dua tsc (`src` + `worker`) sebelum vite build
  — type error tidak pernah lolos ke rilis.
- `package.json` scripts: `icons` (generate ikon), `build`, `typecheck`, `db:migrate` (D1 lokal),
  `start` (wrangler dev 8099), `test` (vitest), `deploy` (build + wrangler deploy).

## 4. Topologi produksi (temuan penting)

- **Cloudflare Workers** (deploy via `npm run deploy`) melayani `focas.alfurqon.or.id`
  (custom domain) + `sekolah-lens-v2.lazismualfurqonlampung.workers.dev`.
- **VPS esyer** juga menjalankan `sekolah-lens-v2.service` = `wrangler dev` di port 8099
  (runtime dev dipakai sebagai layanan), bagian dari panel banyak layanan VPS (aria-erapor,
  camsa-omr, cf-registrasi, filebrowser, nginx, dst.).
- **Gudang media di VPS**: layanan `cloudflared-fcam-media` = tunnel khusus media.
  `env.ts` menjelaskan: `MEDIA_SERVER=1` menyalakan gerbang `/media/*` di VPS;
  `MEDIA_BASE_URL` dipakai worker Cloudflare untuk menunjuk gudang; `EMERGENCY_BASE_URL` = R2
  publik sebagai darurat. → **Metadata di D1 Cloudflare, blob media utamanya di VPS**
  (lihat 04-server-api.md untuk detail mediastore).
- `install.sh`: installer mandiri (PIN bootstrap + pepper di `.dev.vars`, systemd, backup
  harian 03:17 dengan retensi 7 hari, cek kesehatan, petunjuk tunnel HTTPS untuk kamera HP).
- Cron worker: `43 20 * * *` (pekerjaan harian server — detail di tahap 04).

## 5. Identitas dinamis (branding)

Manifest & ikon **tidak statis**: `/api/branding/manifest`, `/api/branding/icon` — admin bisa
mengganti nama/ikon aplikasi lewat panel admin; PWA & launcher APK mengikuti. `pwa.ts`
menangani status instalasi (canInstall/standalone/iOS), `update.ts` membandingkan daftar aset
hash lokal vs server untuk mendeteksi build baru (toast sekali per build, sessionStorage).

## 6. Kualitas & pengujian

- TypeScript strict × 2 proyek, lulus 0 error.
- Vitest: 41 file tes aktif (646 tes lulus) — kamera, merge, gate, native-origin, waveform, dll.
- 10 file tes lama di `scripts/rXX/payload/tests` gagal dimuat (sisa patch, bukan aplikasi).
- Konvensi revisi rXX + backup `.rXX` per file; changelog panjang di `APP_VERSION` (settings.ts).

## 7. Risiko & catatan fondasi

1. **Dua salinan runtime**: Worker produksi vs `wrangler dev` di VPS — risiko config/data drift;
   perlu ditegaskan mana sumber kebenaran untuk masing-masing data (metadata vs media).
2. `.dev.vars` berisi PIN bootstrap & pepper — sudah chmod 600, tapi ada di folder aplikasi;
   jangan pernah ikut ter-backup ke tempat lain (install.sh sudah mengingatkan).
3. VPS RAM 1,8 GB dengan banyak layanan — build di VPS sudah dekat batas; pertimbangkan
   build di CI atau mesin lain bila terus bertambah.
4. `maximum-scale=1` mematikan zoom aksesibilitas browser — disengaja (rasa native), tapi
   perlu dipastikan semua teks bisa diperbesar via skala UI internal.
