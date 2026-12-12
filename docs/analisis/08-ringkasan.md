# 08 — Ringkasan Master: Peta Arsitektur, Risiko Lintas-Modul & Rekomendasi

> Analisa menyeluruh FOKAS / sekolah-lens-v2 — Tahap akhir. Ditulis 2026-11-13.
> Sintesis dari 01-fondasi, 02-data-sinkron, 03-kamera-media, 04-server-api,
> 05-ui-screens, 06-ai-admin-rilis. Semua angka hasil pembacaan kode (R78).

## 1. Peta arsitektur satu halaman

```
┌─ PERANGKAT STAF (PWA / APK) ─────────────────────────────────────────────┐
│ main.tsx → App.tsx (boot 3 fase; offline = akun cache)                    │
│   layar: Auth · Camera(1276L, eager) · Gallery(2813L, lazy R78)           │
│          Review · Lists · Settings · ControlRoom (semua lazy R78)         │
│   data:  db.ts IndexedDB 'sekolah-lens' v3 (photos/children/projects/     │
│          folders/checklist/thumbs) + blobstore OPFS (media asli lokal)    │
│   sync:  sync.ts antrean 3 langkah reserve→PUT→finalize + feed            │
│          /api/photos/changes (pull perangkat lain); kick/backoff          │
│   AI (semua on-device, self-host /api/models/* dari R2):                  │
│     cutout(ORT+MODNet/BiRefNet) denoise(DFN3 worklet) OCR(tesseract 7)    │
│     Pintar(e5 q8 384d) pHash(DCT) label pintar(E5) — DB AI terpisah       │
│   keamanan: sesi cookie+hash, kunci layar R43, gerbang R63                │
├─ CLOUDFLARE WORKER (focas.alfurqon.or.id) ────────────────────────────────┤
│ index.ts: 13 modul rute berurutan (sync/copy SEBELUM data /:id)           │
│   auth/gate · data · uploads(3 langkah) · sync(feed+thumb) · folders      │
│   photocopy · share(album publik+PIN) · live(WebRTC/CCTV) · shutter       │
│   admin(+super admin R64) · adminsystem/recovery · branding · models      │
│   D1 (19 migrasi): accounts/sessions/photos/changes(triggers)/folders/    │
│   live/bans/audit… · R2: thumbs + darurat 'emerg:' + model AI             │
│   cron 20:43 UTC: reservasi kedaluwarsa, pangkas feed/shutter/live,       │
│   runRecovery (R2 darurat → gudang VPS)                                   │
├─ VPS (gudang media via tunnel) ───────────────────────────────────────────┤
│   blob foto/video/audio asli; healthcheck; service wrangler dev 8099      │
└───────────────────────────────────────────────────────────────────────────┘
  Halaman admin `/admin` (PC lembaga) — App terpisah, 5 tab, super admin
  punya tab Media lintas workspace (R64).
```

**Alur data utama**: jepret → kompres di perangkat (tier workspace) → draft →
Review → finalize → antrean unggah → reserve/PUT/finalize → D1 photos + trigger
`photo_changes` → perangkat lain pull feed → konsisten lintas perangkat.
Offline total: tetap memotret, antrean menunggu, galeri dari IndexedDB.

## 2. Kekuatan desain (yang layak dipertahankan)

1. **Offline-first sungguhan** — bukan mode tersier: akun cache, OPFS, antrean,
   feed perubahan, thumbnail lokal; aplikasi penuh tanpa jaringan.
2. **Jujur di UI** — semua proses panjang punya progres nyata + pesan jujur
   ("layar harus tetap menyala", "±163 MB unduhan pertama", "video di-re-encode").
3. **Keamanan berlapis sederhana** — token hash SHA-256, PBKDF2 100k + pepper,
   rate limit, audit + login log, gerbang perangkat, album publik PIN+lockout.
4. **Modul AI mandiri** — DB terpisah, gagalnya ditelan, rollback revisi bersih.
5. **Konvensi rilis rXX** — patcher idempoten + gerbang + uji + ASAP; histori
   revisi hidup di kode; 646 uji hijau.
6. **Kompresi di perangkat** — server tidak memikul beban media; kuota atomik
   dengan refund di tiga jalur.

## 3. Risiko lintas-modul (prioritas)

| # | Risiko | Modul | Dampak | Mitigasi ada? |
|---|---|---|---|---|
| 1 | **GalleryScreen 2.813L (~80 useState) + AdminApp 1.112L** satu komponen | UI | re-render berat, rawan regresi, sulit diuji | R78 hanya memecah bundel, bukan komponen |
| 2 | **share.ts kunci media `pc.key \|\| pc.file` = filename** — kemungkinan album publik 404/tile "tidak tersedia" | server | album wali murid gagal tampil foto | perlu verifikasi runtime (kandidat uji #1) |
| 3 | **Subrequest copy/maintenance mendekati batas Worker** (10 item × 3-4 fetch ≈ 30-40) | server | salin besar bisa gagal 1015/429 | hanya bisa diuji saat terjadi |
| 4 | **Pintar: indeks berurutan di utas utama** (1.000 foto = 1.000 forward pass) | AI | HP lemah: menit-an, UI tersendat saat indeks | cache + progres + saklar R35 |
| 5 | **denoise decode penuh → memori** (5 mnt video = ratusan MB PCM) | AI | crash tab di HP RAM kecil | gerbang 300 dtk (tapi decode dulu baru tahu durasi) |
| 6 | **Urutan rute global manual** — rute `/api/photos/xxx` baru bisa tertelan `/:id` | server | bug halus saat menambah rute | terdokumentasi di kode |
| 7 | **live polling D1 per detik** per klien sesi panjang | server | biaya D1 naik linear | hemat (touch 4 dtk, konsum-sekali) |
| 8 | **PATCH version++ per edit kecil** (favorit) memicu pull semua perangkat | sync | benar tapi berat saat batch | batch di sisi klien |
| 9 | **Kisi tabel/detail paginasi 200** di HP tua | UI | DOM berat di mode tabel | kisi VirtualGrid sudah benar |
| 10 | **Kronologi revisi hanya di komentar/folder scripts** | rilis | pengetahuan R55–R77 rawan hilang | dokumen analisa ini kini memetakannya |

## 4. Rekomendasi (urutan dampak/usaha)

### Cepat & murah (lakukan berikutnya)
1. **Verifikasi album publik** (risiko #2): buat album uji, buka `/s/<id>` dari
   jaringan luar, pastikan foto tampil; bila 404 → perbaiki fetchPhotoBytes
   memakai `r2_key` asli (satu baris query D1).
2. **Pecah GalleryScreen** bertahap tanpa mengubah perilaku: Detail modal,
   dialog AI massal (3 dialog ~identik → 1 komponen berparameter), folder-browse.
   Tujuan: file inti < 800L; pola sama sudah dipakai R78 (lazy chunk).
3. **AdminApp ikut pecah per tab** — tiap tab jadi berkas; `confirm/prompt`
   diganti DialogHost (konsistensi + tidak memblokir utas).
4. **Dokumentasikan kronologi revisi** di docs/ (dokumen ini titik awal).

### Menengah
5. **Pintar di Web Worker** (proxy transformers.js) — utas utama bebas saat
   mengindeks; progres tetap jalan. Butuh uji di HP nyata.
6. **Tabel/rincian virtualisasi ringan** — pakai windowing seperti VirtualGrid
   bila data > 2.000; atau sembunyikan mode tabel di HP (pointer coarse).
7. **Batch favorit**: kirim sekali per putaran (satu PATCH multi-id) untuk
   mengurangi feed.
8. **Guard subrequest copy**: kurangi MAX_COPY jadi 6–8 ATAU pecah permintaan
   di klien menjadi 2 batch ≤ 5 item.

### Jauh (bila skala tumbuh)
9. **Durable Objects untuk live view** (ganti polling D1) — biaya & latensi.
10. **APK native** (ditunda sesuai permintaan): jalur sudah disiapkan R74–R76
    (CORS native, NativeCam); lanjutkan saat siap.

## 5. Status R78 (revisi optimasi)

- Startup JS **755 KB → ±382 KB** (main 197 + vendor 185 cacheable; gallery 220
  lazy; kamera/auth eager — jalur memotret tidak tersentuh).
- Ketikan pencarian 10.000 foto: **290 ms → 27 ms** (indeks per pool + cache
  fuzzy per token + editDistance banded).
- Deployed: version `a824f673`; 646 uji lolos; 10 berkas "failed" di
  scripts/rXX/payload/tests adalah sisa usang pre-existing (diabaikan).
- Pengukuran internal (vitest/Node, server 1,8 GB): parse 10k list ±1,8–2 ms;
  pencarian & edit distance terukur langsung — PC browser TIDAK dipakai sebagai
  dasar (sesuai batasan HP).

## 6. Dokumen seri analisa

| Dokumen | Isi |
|---|---|
| 01-fondasi.md | identitas proyek, struktur repo, tooling, konvensi revisi, topologi deploy |
| 02-data-sinkron.md | skema IndexedDB, antrean sync 3 langkah, feed changes, merge, kuota |
| 03-kamera-media.md | kamera, kompresi, audio studio, video editor, live cast, native bridge |
| 04-server-api.md | Worker, 13 modul rute, D1, mediastore smart, share, cron, keamanan |
| 05-ui-screens.md | App shell, galeri lengkap, layar lain, 21 komponen, performa render |
| 06-ai-admin-rilis.md | 7 modul AI on-device, sw.js v17, admin, gerbang, konvensi rilis |
| 08-ringkasan.md | (dokumen ini) peta master, risiko lintas-modul, rekomendasi |
